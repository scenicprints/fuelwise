import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Mirrors fill-ups into Roost's weekly spend log.
///
/// Roost (the money app) keeps a hand-entered weekly tally in Firestore
/// `spend_log`, separate from its bank ledger. Gas is the one charge this phone
/// already knows about the moment it happens, so logging a fill-up here writes
/// the charge there and he never types it twice.
///
/// Shape of the deal:
///  - The doc id is `fw_<fillUpId>`, derived, never random. Re-sending the same
///    fill-up overwrites its own row instead of adding a second one, an edit
///    updates it, and a delete removes it.
///  - Only fill-ups logged from now on. Editing a fill-up from before this
///    existed does NOT push it, because `_sent` only holds ids we actually sent.
///  - Failures queue. A fill-up logged at a pump with no signal goes out on the
///    next app start, because the alternative is a charge that silently never
///    lands in the budget.
///
/// Credentials come from --dart-define at build time (GitHub Actions secrets);
/// with none compiled in, this whole thing stays dormant and the app behaves
/// exactly as it did before.
const String kRoostEmail = String.fromEnvironment('ROOST_EMAIL');
const String kRoostPassword = String.fromEnvironment('ROOST_PASSWORD');

/// Not a secret: a Firebase web API key is public by design (it is already in
/// the roost-view page source). The Firestore rules, locked to one UID, are what
/// actually protect the data.
const String kRoostApiKey =
    String.fromEnvironment('ROOST_API_KEY', defaultValue: 'AIzaSyCYUzGLKGVUe13t5L1NBfBLHryKuc2_FYk');
const String kRoostProject =
    String.fromEnvironment('ROOST_PROJECT', defaultValue: 'roost-d123c');

/// The category Roost files these under. It exists in Roost's seeded list.
const String kRoostCategory = 'Fuel';

enum RoostStatus { off, idle, busy, ok, error }

class RoostSync extends ChangeNotifier {
  RoostSync._();
  static final RoostSync instance = RoostSync._();

  static const _sentKey = 'fuelwise.roost.sent';
  static const _queueKey = 'fuelwise.roost.queue';

  SharedPreferences? _prefs;

  /// Ids of fill-ups this app has pushed. Also the guard that keeps history out:
  /// an edit or delete only reaches Roost if the fill-up went there in the first
  /// place.
  final Set<String> _sent = {};

  /// Writes that could not be delivered yet, oldest first.
  final List<Map<String, dynamic>> _queue = [];

  String? _idToken;
  DateTime? _tokenExpires;

  RoostStatus status = RoostStatus.off;
  DateTime? lastPush;
  String? message;
  bool get configured => kRoostEmail.isNotEmpty && kRoostPassword.isNotEmpty;
  int get pending => _queue.length;

  Future<void> init() async {
    if (!configured) {
      status = RoostStatus.off;
      return;
    }
    _prefs = await SharedPreferences.getInstance();
    _sent.addAll(_prefs!.getStringList(_sentKey) ?? const []);
    for (final raw in _prefs!.getStringList(_queueKey) ?? const []) {
      try {
        _queue.add(json.decode(raw) as Map<String, dynamic>);
      } catch (_) {
        // A malformed row must not wedge the queue forever.
      }
    }
    status = RoostStatus.idle;
    notifyListeners();
    if (_queue.isNotEmpty) unawaited(_flush());
  }

  // ---- what the store calls ------------------------------------------------

  void onAdded(FillUp f) {
    if (!configured) return;
    _sent.add(f.id);
    _persistSent();
    _enqueue({'op': 'set', 'id': f.id, 'doc': _docFor(f)});
  }

  void onUpdated(FillUp f) {
    if (!configured || !_sent.contains(f.id)) return;
    _enqueue({'op': 'set', 'id': f.id, 'doc': _docFor(f)});
  }

  void onDeleted(String id) {
    if (!configured || !_sent.contains(id)) return;
    _sent.remove(id);
    _persistSent();
    _enqueue({'op': 'delete', 'id': id});
  }

  /// What Roost's phone tab reads. `source` marks the row as arriving from here,
  /// so a gas charge is never logged by hand on top of this one.
  Map<String, dynamic> _docFor(FillUp f) {
    final gal = f.gallons.toStringAsFixed(2);
    final where = (f.station ?? '').trim();
    final note = [
      if (where.isNotEmpty) where,
      '$gal gal',
      if (f.partial) 'partial',
    ].join(' · ');
    return {
      'date': _isoDay(f.date),
      'amount': double.parse(f.cost.toStringAsFixed(2)),
      'category': kRoostCategory,
      'note': note,
      'created': DateTime.now().toIso8601String(),
      'source': 'fuelwise',
    };
  }

  static String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  // ---- delivery ------------------------------------------------------------

  void _enqueue(Map<String, dynamic> op) {
    _queue.removeWhere((q) => q['id'] == op['id']);   // last word on a fill-up wins
    _queue.add(op);
    _persistQueue();
    notifyListeners();
    unawaited(_flush());
  }

  bool _flushing = false;

  Future<void> _flush() async {
    if (_flushing || _queue.isEmpty || !configured) return;
    _flushing = true;
    status = RoostStatus.busy;
    notifyListeners();
    try {
      final token = await _token();
      while (_queue.isNotEmpty) {
        final op = _queue.first;
        await _send(token, op);
        _queue.removeAt(0);
        _persistQueue();
      }
      status = RoostStatus.ok;
      lastPush = DateTime.now();
      message = null;
    } catch (e) {
      // Left in the queue on purpose: init() and the next fill-up both retry.
      status = RoostStatus.error;
      message = _short(e);
    } finally {
      _flushing = false;
      notifyListeners();
    }
  }

  /// Manual retry, for the Settings card.
  Future<void> retry() async {
    _idToken = null;                 // a stale token is a plausible cause
    await _flush();
  }

  Future<void> _send(String token, Map<String, dynamic> op) async {
    final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$kRoostProject'
        '/databases/(default)/documents/spend_log/fw_${op['id']}');
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    final res = op['op'] == 'delete'
        ? await http.delete(url, headers: headers)
        : await http.patch(url,
            headers: headers,
            body: json.encode({'fields': _fields(op['doc'] as Map<String, dynamic>)}));

    // A delete of something already gone is a success, not a failure.
    if (res.statusCode == 404 && op['op'] == 'delete') return;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw 'Roost said ${res.statusCode}';
    }
  }

  /// Firestore's REST body wants every value tagged with its type.
  Map<String, dynamic> _fields(Map<String, dynamic> doc) {
    final out = <String, dynamic>{};
    doc.forEach((k, v) {
      if (v is num) {
        out[k] = {'doubleValue': v.toDouble()};
      } else if (v is bool) {
        out[k] = {'booleanValue': v};
      } else {
        out[k] = {'stringValue': '$v'};
      }
    });
    return out;
  }

  Future<String> _token() async {
    final t = _idToken;
    final exp = _tokenExpires;
    if (t != null && exp != null && DateTime.now().isBefore(exp)) return t;

    final res = await http.post(
      Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts'
          ':signInWithPassword?key=$kRoostApiKey'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'email': kRoostEmail,
        'password': kRoostPassword,
        'returnSecureToken': true,
      }),
    );
    if (res.statusCode != 200) {
      throw 'sign-in failed (${res.statusCode})';
    }
    final body = json.decode(res.body) as Map<String, dynamic>;
    final token = body['idToken'] as String?;
    if (token == null) throw 'sign-in returned no token';
    final secs = int.tryParse('${body['expiresIn'] ?? 3600}') ?? 3600;
    _idToken = token;
    // A minute of headroom so a long flush can't expire mid-run.
    _tokenExpires = DateTime.now().add(Duration(seconds: secs - 60));
    return token;
  }

  String _short(Object e) {
    final s = e.toString();
    return s.length > 90 ? '${s.substring(0, 90)}…' : s;
  }

  void _persistSent() {
    // Only ids still worth remembering: enough to recognise our own rows.
    _prefs?.setStringList(_sentKey, _sent.toList());
  }

  void _persistQueue() {
    _prefs?.setStringList(_queueKey, _queue.map(json.encode).toList());
  }
}
