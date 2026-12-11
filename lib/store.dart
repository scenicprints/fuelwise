import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'roost_sync.dart';

/// App state + local persistence. Phase 1 persists to SharedPreferences as a
/// single JSON blob; a later phase layers GitHub sync on top of this same store.
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  static const _key = 'fuelwise.state.v1';

  final List<Vehicle> vehicles = [];
  final List<FillUp> fillups = [];
  final List<Trip> trips = [];
  final List<Drive> drives = [];
  final List<TripLog> tripLogs = [];
  String? currentVehicleId;

  /// The trip currently being recorded, if Trip mode is on.
  String? activeTripId;

  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        _applyState(json.decode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Corrupt/older payload — fall through to seeding.
      }
    }
    _ensureInvariants();
    notifyListeners();
  }

  /// Full serializable snapshot — used for local save and cloud sync.
  Map<String, dynamic> toStateJson() => {
        'vehicles': vehicles.map((v) => v.toJson()).toList(),
        'fillups': fillups.map((f) => f.toJson()).toList(),
        'trips': trips.map((t) => t.toJson()).toList(),
        'drives': drives.map((d) => d.toJson()).toList(),
        'tripLogs': tripLogs.map((t) => t.toJson()).toList(),
        'currentVehicleId': currentVehicleId,
        'activeTripId': activeTripId,
      };

  void _applyState(Map<String, dynamic> data) {
    vehicles
      ..clear()
      ..addAll((data['vehicles'] as List? ?? const [])
          .map((e) => Vehicle.fromJson(e as Map<String, dynamic>)));
    fillups
      ..clear()
      ..addAll((data['fillups'] as List? ?? const [])
          .map((e) => FillUp.fromJson(e as Map<String, dynamic>)));
    trips
      ..clear()
      ..addAll((data['trips'] as List? ?? const [])
          .map((e) => Trip.fromJson(e as Map<String, dynamic>)));
    drives
      ..clear()
      ..addAll((data['drives'] as List? ?? const [])
          .map((e) => Drive.fromJson(e as Map<String, dynamic>)));
    tripLogs
      ..clear()
      ..addAll((data['tripLogs'] as List? ?? const [])
          .map((e) => TripLog.fromJson(e as Map<String, dynamic>)));
    currentVehicleId = data['currentVehicleId'] as String?;
    activeTripId = data['activeTripId'] as String?;
  }

  void _ensureInvariants() {
    if (vehicles.isEmpty) _seed();
    if (currentVehicleId == null ||
        !vehicles.any((v) => v.id == currentVehicleId)) {
      currentVehicleId = vehicles.first.id;
    }
    // Trip mode is only "on" if the trip it points at exists and is open.
    if (activeTripId != null &&
        !tripLogs.any((t) => t.id == activeTripId && t.active)) {
      activeTripId = null;
    }
  }

  /// Replace local state with a snapshot (e.g. restored from the cloud).
  void loadFromJson(Map<String, dynamic> data) {
    _applyState(data);
    _ensureInvariants();
    _save();
    notifyListeners();
  }

  void _seed() {
    vehicles.add(Vehicle(
      id: _newId(),
      name: '2023 Accord Hybrid',
      year: 2023,
      make: 'Honda',
      tankGallons: 12.8,
    ));
  }

  Future<void> _save() async {
    await _prefs?.setString(_key, json.encode(toStateJson()));
  }

  // ---- vehicles ----

  Vehicle get currentVehicle => vehicles.firstWhere(
      (v) => v.id == currentVehicleId,
      orElse: () => vehicles.first);

  void selectVehicle(String id) {
    currentVehicleId = id;
    _save();
    notifyListeners();
  }

  Vehicle addVehicle({
    required String name,
    int? year,
    String? make,
    double? tankGallons,
  }) {
    final v = Vehicle(
        id: _newId(),
        name: name,
        year: year,
        make: make,
        tankGallons: tankGallons);
    vehicles.add(v);
    currentVehicleId = v.id;
    _save();
    notifyListeners();
    return v;
  }

  /// The passed vehicle is the stored instance edited in place; just persist.
  void updateVehicle(Vehicle v) {
    _save();
    notifyListeners();
  }

  void deleteVehicle(String id) {
    vehicles.removeWhere((v) => v.id == id);
    fillups.removeWhere((f) => f.vehicleId == id);
    drives.removeWhere((d) => d.vehicleId == id);
    tripLogs.removeWhere((t) => t.vehicleId == id);
    if (activeTripId != null && !tripLogs.any((t) => t.id == activeTripId)) {
      activeTripId = null;
    }
    if (vehicles.isEmpty) _seed();
    if (currentVehicleId == id) currentVehicleId = vehicles.first.id;
    _save();
    notifyListeners();
  }

  // ---- fill-ups ----

  List<FillUp> fillupsFor(String vehicleId) =>
      fillups.where((f) => f.vehicleId == vehicleId).toList()
        ..sort((a, b) {
          final c = b.date.compareTo(a.date); // newest first
          return c != 0 ? c : b.odometer.compareTo(a.odometer);
        });

  List<FillUp> get currentFillups => fillupsFor(currentVehicleId!);

  VehicleStats statsFor(String vehicleId) =>
      computeStats(fillups.where((f) => f.vehicleId == vehicleId).toList());

  void addFillUp(FillUp f) {
    // Trip mode logs in both places: the fill-up goes into the normal log as
    // always, and carries the active trip's id so the trip can count it too.
    f.tripId ??= activeTripId;
    fillups.add(f);
    _save();
    // Gas is money spent, and Roost's weekly tally wants it the day it happens.
    RoostSync.instance.onAdded(f);
    notifyListeners();
  }

  void updateFillUp(FillUp f) {
    final i = fillups.indexWhere((x) => x.id == f.id);
    if (i >= 0) fillups[i] = f;
    _save();
    RoostSync.instance.onUpdated(f);
    notifyListeners();
  }

  void deleteFillUp(String id) {
    fillups.removeWhere((f) => f.id == id);
    _save();
    RoostSync.instance.onDeleted(id);
    notifyListeners();
  }

  List<String> get knownStations {
    final s = <String>{};
    for (final f in fillups) {
      final name = f.station?.trim();
      if (name != null && name.isNotEmpty) s.add(name);
    }
    final list = s.toList()..sort();
    return list;
  }

  // ---- trips ----

  List<Trip> get savedTrips =>
      trips.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  void addTrip(Trip t) {
    trips.add(t);
    _save();
    notifyListeners();
  }

  void deleteTrip(String id) {
    trips.removeWhere((t) => t.id == id);
    _save();
    notifyListeners();
  }

  // ---- drives (auto-logged from OBD) ----

  List<Drive> drivesFor(String vehicleId) =>
      drives.where((d) => d.vehicleId == vehicleId).toList()
        ..sort((a, b) => b.start.compareTo(a.start));

  List<Drive> get currentDrives => drivesFor(currentVehicleId!);

  DriveStats driveStatsFor(String vehicleId) =>
      computeDriveStats(drives.where((d) => d.vehicleId == vehicleId).toList());

  void addDrive(Drive d) {
    d.tripId ??= activeTripId;
    drives.add(d);
    _save();
    notifyListeners();
  }

  void deleteDrive(String id) {
    drives.removeWhere((d) => d.id == id);
    _save();
    notifyListeners();
  }

  // ---- trip mode (recorded trips) ----

  TripLog? get activeTrip {
    final id = activeTripId;
    if (id == null) return null;
    for (final t in tripLogs) {
      if (t.id == id) return t;
    }
    return null;
  }

  bool get tripModeOn => activeTrip != null;

  /// Closed trips, newest first.
  List<TripLog> get finishedTrips =>
      tripLogs.where((t) => !t.active).toList()
        ..sort((a, b) => b.start.compareTo(a.start));

  /// Switch Trip mode on. Everything logged from here until [endTrip] lands in
  /// the normal log and in this trip.
  TripLog startTrip({String? label, double? startOdometer}) {
    final existing = activeTrip;
    if (existing != null) return existing;
    final now = DateTime.now();
    final t = TripLog(
      id: _newId(),
      label: (label == null || label.trim().isEmpty)
          ? 'Trip ${fmtDate(now)}'
          : label.trim(),
      vehicleId: currentVehicleId!,
      start: now,
      startOdometer: startOdometer,
    );
    tripLogs.add(t);
    activeTripId = t.id;
    _save();
    notifyListeners();
    return t;
  }

  /// Switch Trip mode off and close the trip. Returns the finished trip, or
  /// null if nothing was running.
  TripLog? endTrip({double? endOdometer}) {
    final t = activeTrip;
    if (t == null) return null;
    t.end = DateTime.now();
    if (endOdometer != null) t.endOdometer = endOdometer;
    activeTripId = null;
    _save();
    notifyListeners();
    return t;
  }

  /// Throw the running trip away. The fill-ups and drives it collected stay in
  /// the normal log; they simply stop belonging to a trip.
  void discardActiveTrip() {
    final t = activeTrip;
    if (t == null) return;
    activeTripId = null;
    _untag(t.id);
    tripLogs.removeWhere((x) => x.id == t.id);
    _save();
    notifyListeners();
  }

  /// Delete a recorded trip. Its entries stay in the normal log.
  void deleteTripLog(String id) {
    if (activeTripId == id) activeTripId = null;
    _untag(id);
    tripLogs.removeWhere((t) => t.id == id);
    _save();
    notifyListeners();
  }

  void renameTripLog(String id, String label) {
    for (final t in tripLogs) {
      if (t.id == id) t.label = label.trim();
    }
    _save();
    notifyListeners();
  }

  void _untag(String tripId) {
    for (final f in fillups) {
      if (f.tripId == tripId) f.tripId = null;
    }
    for (final d in drives) {
      if (d.tripId == tripId) d.tripId = null;
    }
  }

  List<Drive> drivesForTrip(String tripId) =>
      drives.where((d) => d.tripId == tripId).toList()
        ..sort((a, b) => b.start.compareTo(a.start));

  List<FillUp> fillupsForTrip(String tripId) =>
      fillups.where((f) => f.tripId == tripId).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  TripStats tripStatsFor(TripLog t) => computeTripStats(t, drives, fillups);

  String newId() => _newId();

  static int _counter = 0;
  static String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';
}
