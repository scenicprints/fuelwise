import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'github_sync.dart';
import 'roost_sync.dart';
import 'store.dart';
import 'google_service.dart';
import 'update_checker.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

enum _UpdateState { idle, checking, upToDate, available, error }

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '…';
  _UpdateState _state = _UpdateState.idle;
  UpdateInfo? _info;

  bool _downloading = false;
  double? _dlProgress;
  String _dlStatus = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final v = await currentVersion();
    if (!mounted) return;
    setState(() => _version = v);
    _check();
  }

  Future<void> _check() async {
    setState(() => _state = _UpdateState.checking);
    try {
      final latest = await fetchLatestRelease();
      if (!mounted) return;
      if (latest == null) {
        setState(() => _state = _UpdateState.error);
        return;
      }
      final newer = compareVersions(latest.version, _version) > 0;
      setState(() {
        _info = latest;
        _state = newer ? _UpdateState.available : _UpdateState.upToDate;
      });
    } catch (_) {
      if (mounted) setState(() => _state = _UpdateState.error);
    }
  }

  Future<void> _install(UpdateInfo info) async {
    setState(() {
      _downloading = true;
      _dlProgress = null;
      _dlStatus = 'Starting…';
    });
    try {
      await downloadAndInstall(info, onStatus: (p, s) {
        if (mounted) {
          setState(() {
            _dlProgress = p;
            _dlStatus = s;
          });
        }
      });
    } catch (_) {
      if (mounted) setState(() => _dlStatus = 'Download failed — try again.');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Fw.ink,
      body: AmbientBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 4),
                child: Row(children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text('Settings',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                      16, 8, 16, 36 + Fw.bottomInset(context)),
                  children: [
                    _identity(context),
                    const SizedBox(height: 24),
                    _updateCard(context),
                    const SectionHeader('Backup & sync'),
                    const _CloudSection(),
                    const SectionHeader('Maps & prices'),
                    const _GoogleSection(),
                    const SectionHeader('Spending'),
                    const _RoostSection(),
                    const SizedBox(height: 28),
                    Center(
                      child: Text(
                        'Built and signed from GitHub Actions.',
                        style: Fw.small,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _identity(BuildContext context) => Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: Fw.glow(Fw.teal, 1.1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Image.asset('assets/icon/icon_square.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Fw.inkTop,
                        child: Icon(Icons.local_gas_station,
                            size: 44, color: Fw.teal),
                      )),
            ),
          ),
          const SizedBox(height: 16),
          const Text('FuelWise',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Fw.text,
                  letterSpacing: -0.6)),
          const SizedBox(height: 4),
          Text('Version $_version', style: Fw.small),
        ],
      );

  Widget _updateCard(BuildContext context) {
    switch (_state) {
      case _UpdateState.idle:
      case _UpdateState.checking:
        return GlassCard(
          child: Row(children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            const SizedBox(width: 16),
            Text('Checking for updates…', style: Fw.body),
          ]),
        );

      case _UpdateState.upToDate:
        return GlassCard(
          child: Row(children: [
            const GlowIcon(Icons.verified_outlined),
            const SizedBox(width: 14),
            const Expanded(
              child: Text("You're on the latest version.",
                  style: TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w600)),
            ),
            IconButton(
              tooltip: 'Check again',
              onPressed: _check,
              icon: const Icon(Icons.refresh, size: 20),
            ),
          ]),
        );

      case _UpdateState.error:
        return GlassCard(
          child: Row(children: [
            const GlowIcon(Icons.cloud_off, colour: Fw.amber),
            const SizedBox(width: 14),
            Expanded(
              child: Text('Could not reach GitHub. Check your connection.',
                  style: Fw.body),
            ),
            IconButton(
              tooltip: 'Try again',
              onPressed: _check,
              icon: const Icon(Icons.refresh, size: 20),
            ),
          ]),
        );

      case _UpdateState.available:
        final info = _info!;
        return GlassCard(
          glow: Fw.mint,
          border: Fw.mint.withValues(alpha: 0.3),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Fw.mint.withValues(alpha: 0.16),
              Fw.sky.withValues(alpha: 0.04),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const GlowIcon(Icons.system_update, colour: Fw.mint),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Update available', style: Fw.label),
                      const SizedBox(height: 3),
                      Text(info.tag,
                          style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Fw.text)),
                    ],
                  ),
                ),
              ]),
              if ((info.notes ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 170),
                  child: SingleChildScrollView(
                    child: Text(info.notes!.trim(), style: Fw.body),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (_downloading) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: LinearProgressIndicator(
                      value: _dlProgress, minHeight: 7),
                ),
                const SizedBox(height: 10),
                Text(_dlStatus, style: Fw.small),
              ] else ...[
                GradientButton(
                  label: 'Update now',
                  icon: Icons.download,
                  onPressed: () => _install(info),
                ),
                const SizedBox(height: 8),
                Text(
                  'Downloads here, then Android asks you to confirm the install.',
                  style: Fw.small,
                ),
              ],
            ],
          ),
        );
    }
  }
}

String _clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '$h:${d.minute.toString().padLeft(2, '0')} $ap';
}

// ---------------------------------------------------------------------------
// Cloud backup + the Upkeep hand-off
// ---------------------------------------------------------------------------

class _CloudSection extends StatefulWidget {
  const _CloudSection();

  @override
  State<_CloudSection> createState() => _CloudSectionState();
}

class _CloudSectionState extends State<_CloudSection> {
  final _token = TextEditingController();

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SyncState.instance,
      builder: (context, _) {
        final sync = SyncState.instance;
        return Column(
          children: [
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    GlowIcon(sync.connected
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_outlined),
                    const SizedBox(width: 14),
                    const Expanded(
                        child: Text('Cloud backup', style: Fw.title)),
                    if (sync.status == SyncStatus.busy)
                      const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                  ]),
                  const SizedBox(height: 14),
                  if (!sync.connected)
                    ..._disconnected(context, sync)
                  else
                    ..._connected(context, sync),
                ],
              ),
            ),
            const SizedBox(height: Fw.gap),
            _upkeepCard(context),
          ],
        );
      },
    );
  }

  List<Widget> _disconnected(BuildContext context, SyncState sync) => [
        Text(
          'Back up your log to your private $kDataRepo repo — versioned '
          'history, and restore on any device.',
          style: Fw.body,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _token,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Paste a GitHub token',
            prefixIcon: Icon(Icons.key_outlined, size: 20),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(
                  'https://github.com/settings/personal-access-tokens/new'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new, size: 17),
            label: const Text('Create one on GitHub'),
          ),
        ),
        if (sync.message != null) ...[
          const SizedBox(height: 6),
          Text(sync.message!,
              style: const TextStyle(color: Fw.rose, fontSize: 12.5)),
        ],
        const SizedBox(height: 12),
        GradientButton(
          label: 'Connect & back up',
          icon: Icons.cloud_upload_outlined,
          onPressed: sync.status == SyncStatus.busy
              ? null
              : () {
                  final t = _token.text.trim();
                  if (t.isNotEmpty) SyncState.instance.connect(t);
                },
        ),
      ];

  List<Widget> _connected(BuildContext context, SyncState sync) {
    final busy = sync.status == SyncStatus.busy;
    return [
      Row(children: [
        const FwPill('Connected', colour: Fw.mint, icon: Icons.check),
        const Spacer(),
        Flexible(
          child: Text(
            sync.message ??
                (sync.lastSync != null
                    ? 'Last backup ${_clock(sync.lastSync!)}'
                    : 'Backs up when data changes'),
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: sync.status == SyncStatus.error ? Fw.rose : Fw.faint,
                fontSize: 12),
          ),
        ),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : () => SyncState.instance.push(),
            icon: const Icon(Icons.cloud_upload_outlined, size: 18),
            label: const Text('Back up'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : () => _confirmRestore(context),
            icon: const Icon(Icons.cloud_download_outlined, size: 18),
            label: const Text('Restore'),
          ),
        ),
      ]),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => SyncState.instance.disconnect(),
          style: TextButton.styleFrom(foregroundColor: Fw.rose),
          child: const Text('Disconnect'),
        ),
      ),
    ];
  }

  /// Both apps sit on the same phone, so the shortest route between them is
  /// the clipboard — no token, no expiry, no network.
  Widget _upkeepCard(BuildContext context) => GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const GlowIcon(Icons.handyman_outlined, colour: Fw.violet),
              const SizedBox(width: 14),
              const Expanded(child: Text('Upkeep', style: Fw.title)),
            ]),
            const SizedBox(height: 12),
            Text(
              'Upkeep tracks maintenance and can read your fill-up mileage '
              'instead of asking for it. Copy the log here, then in Upkeep: '
              'Settings → FuelWise → Paste FuelWise log.',
              style: Fw.body,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _copyForUpkeep(context),
              icon: const Icon(Icons.copy_all_outlined, size: 18),
              label: const Text('Copy log for Upkeep'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      );

  Future<void> _copyForUpkeep(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final payload = json.encode(Store.instance.toStateJson());
    await Clipboard.setData(ClipboardData(text: payload));
    final fills = Store.instance.fillups.length;
    messenger.showSnackBar(SnackBar(
      content: Text('Copied $fills fill-ups. Open Upkeep → Settings '
          '→ FuelWise → Paste.'),
    ));
  }

  Future<void> _confirmRestore(BuildContext context) async {
    final ok = await fwConfirm(
      context,
      title: 'Restore from cloud?',
      body: 'This replaces the data on this device with the latest cloud '
          'backup. Anything logged here since then is lost.',
      confirm: 'Restore',
      destructive: true,
    );
    if (ok) SyncState.instance.pull();
  }
}

// ---------------------------------------------------------------------------
// Google key
// ---------------------------------------------------------------------------

class _GoogleSection extends StatefulWidget {
  const _GoogleSection();

  @override
  State<_GoogleSection> createState() => _GoogleSectionState();
}

class _GoogleSectionState extends State<_GoogleSection> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RouteService.instance,
      builder: (context, _) {
        final g = RouteService.instance;
        return GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const GlowIcon(Icons.map_outlined, colour: Fw.sky),
                const SizedBox(width: 14),
                const Expanded(child: Text('Google Maps', style: Fw.title)),
              ]),
              const SizedBox(height: 14),
              if (!g.connected) ...[
                Text(
                  'Basic routing works without this. A key adds place search '
                  'and live gas prices — it needs Routes API and Places API '
                  '(New) enabled.',
                  style: Fw.body,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _key,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Paste API key',
                    prefixIcon: Icon(Icons.vpn_key_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                GradientButton(
                  label: 'Save key',
                  icon: Icons.check,
                  gradient: const LinearGradient(colors: [Fw.cyan, Fw.sky]),
                  onPressed: () {
                    final k = _key.text.trim();
                    if (k.isNotEmpty) RouteService.instance.connect(k);
                  },
                ),
              ] else ...[
                Row(children: [
                  const FwPill('Key saved', colour: Fw.mint, icon: Icons.check),
                  const Spacer(),
                  TextButton(
                    onPressed: () => RouteService.instance.disconnect(),
                    style: TextButton.styleFrom(foregroundColor: Fw.rose),
                    child: const Text('Remove'),
                  ),
                ]),
                const SizedBox(height: 8),
                Text('Autocomplete, Google routing and gas prices are on.',
                    style: Fw.small),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Roost bridge
// ---------------------------------------------------------------------------

/// Fill-ups mirrored into Roost's weekly spend log. Nothing to set up — the
/// section exists so a push that is failing says so, instead of a gas charge
/// quietly never reaching the budget.
class _RoostSection extends StatelessWidget {
  const _RoostSection();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RoostSync.instance,
      builder: (context, _) {
        final r = RoostSync.instance;
        final line = switch (r.status) {
          RoostStatus.off => 'Not enabled in this build.',
          RoostStatus.busy => 'Sending…',
          RoostStatus.error =>
            'Waiting to retry: ${r.message ?? 'no connection'}',
          _ => r.lastPush == null
              ? 'Every fill-up you log is added to this week as a Fuel charge.'
              : 'Last sent ${_ago(r.lastPush!)}.',
        };
        final bad = r.status == RoostStatus.error;
        return GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                GlowIcon(Icons.savings_outlined,
                    colour: bad ? Fw.rose : Fw.amber),
                const SizedBox(width: 14),
                const Expanded(
                    child: Text('Roost spending', style: Fw.title)),
                if (r.pending > 0)
                  FwPill('${r.pending} queued', colour: Fw.amber),
              ]),
              const SizedBox(height: 12),
              Text(line,
                  style: bad
                      ? const TextStyle(color: Fw.rose, fontSize: 13.5)
                      : Fw.body),
              if (bad) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => RoostSync.instance.retry(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Try now'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}
