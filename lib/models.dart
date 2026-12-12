/// Data models + efficiency math for FuelWise.
library;

class Vehicle {
  final String id;
  String name;
  int? year;
  String? make;
  double? tankGallons;

  Vehicle({
    required this.id,
    required this.name,
    this.year,
    this.make,
    this.tankGallons,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'year': year,
        'make': make,
        'tankGallons': tankGallons,
      };

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
        id: j['id'] as String,
        name: j['name'] as String,
        year: (j['year'] as num?)?.toInt(),
        make: j['make'] as String?,
        tankGallons: (j['tankGallons'] as num?)?.toDouble(),
      );
}

class FillUp {
  final String id;
  String vehicleId;
  DateTime date;
  double odometer; // miles
  double gallons;
  double pricePerGallon;
  String? station;
  bool partial;
  String? note;

  /// Set when the fill-up was logged while Trip mode was on. The entry still
  /// lives in the normal log — this only also counts it toward that trip.
  String? tripId;

  /// Where the pump was, if it was captured. Collected now, mapped later.
  double? lat;
  double? lon;
  double? locAccuracy; // metres, as reported by the fix

  FillUp({
    required this.id,
    required this.vehicleId,
    required this.date,
    required this.odometer,
    required this.gallons,
    required this.pricePerGallon,
    this.station,
    this.partial = false,
    this.note,
    this.tripId,
    this.lat,
    this.lon,
    this.locAccuracy,
  });

  double get cost => gallons * pricePerGallon;

  bool get hasLocation => lat != null && lon != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'date': date.toIso8601String(),
        'odometer': odometer,
        'gallons': gallons,
        'pricePerGallon': pricePerGallon,
        'station': station,
        'partial': partial,
        'note': note,
        'tripId': tripId,
        'lat': lat,
        'lon': lon,
        'locAccuracy': locAccuracy,
      };

  factory FillUp.fromJson(Map<String, dynamic> j) => FillUp(
        id: j['id'] as String,
        vehicleId: j['vehicleId'] as String,
        date: DateTime.parse(j['date'] as String),
        odometer: (j['odometer'] as num).toDouble(),
        gallons: (j['gallons'] as num).toDouble(),
        pricePerGallon: (j['pricePerGallon'] as num).toDouble(),
        station: j['station'] as String?,
        partial: (j['partial'] as bool?) ?? false,
        note: j['note'] as String?,
        tripId: j['tripId'] as String?,
        lat: (j['lat'] as num?)?.toDouble(),
        lon: (j['lon'] as num?)?.toDouble(),
        locAccuracy: (j['locAccuracy'] as num?)?.toDouble(),
      );
}

/// Per-fill computed result (MPG is only defined for full fills that close an
/// interval since the previous full fill).
class FillComputed {
  final double? mpg;
  final double? milesInterval;
  const FillComputed(this.mpg, this.milesInterval);
}

class VehicleStats {
  final double? avgMpg;
  final double? costPerMile;
  final double? lastMpg;
  final double totalSpent;
  final double totalMiles;
  final double totalGallonsAll;
  final double? avgPricePerGallon;
  final int count;
  final List<double> mpgSeries; // chronological, one per closed interval
  final Map<String, FillComputed> perFill;

  const VehicleStats({
    required this.avgMpg,
    required this.costPerMile,
    required this.lastMpg,
    required this.totalSpent,
    required this.totalMiles,
    required this.totalGallonsAll,
    required this.avgPricePerGallon,
    required this.count,
    required this.mpgSeries,
    required this.perFill,
  });

  static const empty = VehicleStats(
    avgMpg: null,
    costPerMile: null,
    lastMpg: null,
    totalSpent: 0,
    totalMiles: 0,
    totalGallonsAll: 0,
    avgPricePerGallon: null,
    count: 0,
    mpgSeries: [],
    perFill: {},
  );
}

/// Standard "full-tank" MPG method: miles between two full fills divided by the
/// fuel added to get there. Partial fills don't close an interval — their
/// gallons roll into the next full fill so the math stays honest.
VehicleStats computeStats(List<FillUp> input) {
  if (input.isEmpty) return VehicleStats.empty;

  final fills = [...input]..sort((a, b) {
      final c = a.odometer.compareTo(b.odometer);
      return c != 0 ? c : a.date.compareTo(b.date);
    });

  double? lastFullOdo;
  double accGal = 0;
  double totalMiles = 0;
  double totalGalIntervals = 0;
  double totalCostIntervals = 0;
  double totalSpent = 0;
  double totalGalAll = 0;
  double accCost = 0;
  double? lastMpg;
  final series = <double>[];
  final perFill = <String, FillComputed>{};

  for (final f in fills) {
    totalSpent += f.cost;
    totalGalAll += f.gallons;
    accGal += f.gallons;
    accCost += f.cost;

    if (!f.partial) {
      if (lastFullOdo != null) {
        final miles = f.odometer - lastFullOdo;
        if (miles > 0 && accGal > 0) {
          final mpg = miles / accGal;
          series.add(mpg);
          lastMpg = mpg;
          totalMiles += miles;
          totalGalIntervals += accGal;
          totalCostIntervals += accCost;
          perFill[f.id] = FillComputed(mpg, miles);
        }
      }
      lastFullOdo = f.odometer;
      accGal = 0;
      accCost = 0;
    }
  }

  return VehicleStats(
    avgMpg: totalGalIntervals > 0 ? totalMiles / totalGalIntervals : null,
    costPerMile: totalMiles > 0 ? totalCostIntervals / totalMiles : null,
    lastMpg: lastMpg,
    totalSpent: totalSpent,
    totalMiles: totalMiles,
    totalGallonsAll: totalGalAll,
    avgPricePerGallon: totalGalAll > 0 ? totalSpent / totalGalAll : null,
    count: fills.length,
    mpgSeries: series,
    perFill: perFill,
  );
}

// ---- lightweight formatting helpers (avoids an intl dependency for now) ----

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String fmtDate(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';

String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '$h:${d.minute.toString().padLeft(2, '0')} $ap';
}

/// "Dec 11, 2026 · 4:05 PM"
String fmtDateTime(DateTime d) => '${fmtDate(d)} · ${fmtTime(d)}';

String money(num v) => '\$${v.toStringAsFixed(2)}';

String mpg1(num? v) => v == null ? '–' : v.toStringAsFixed(1);

String num1(num? v) => v == null ? '–' : v.toStringAsFixed(1);

String duration(double hours) {
  if (hours <= 0) return '–';
  final total = (hours * 60).round();
  final h = total ~/ 60;
  final m = total % 60;
  if (h <= 0) return '${m}m';
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}

/// A saved trip estimate. Fuel/cost/time/stops are derived from the inputs.
class Trip {
  final String id;
  String label;
  double distance; // miles
  double mpg;
  double pricePerGallon;
  double speedMph;
  double? tankGallons;
  DateTime createdAt;

  Trip({
    required this.id,
    required this.label,
    required this.distance,
    required this.mpg,
    required this.pricePerGallon,
    required this.speedMph,
    this.tankGallons,
    required this.createdAt,
  });

  double get gallons => mpg > 0 ? distance / mpg : 0;
  double get fuelCost => gallons * pricePerGallon;
  double get hours => speedMph > 0 ? distance / speedMph : 0;

  int get stops {
    final tank = tankGallons;
    if (tank == null || tank <= 0 || mpg <= 0) return 0;
    final range = tank * mpg;
    if (range <= 0) return 0;
    final s = (distance / range).ceil() - 1;
    return s < 0 ? 0 : s;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'distance': distance,
        'mpg': mpg,
        'pricePerGallon': pricePerGallon,
        'speedMph': speedMph,
        'tankGallons': tankGallons,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
        id: j['id'] as String,
        label: (j['label'] as String?) ?? 'Trip',
        distance: (j['distance'] as num).toDouble(),
        mpg: (j['mpg'] as num).toDouble(),
        pricePerGallon: (j['pricePerGallon'] as num).toDouble(),
        speedMph: (j['speedMph'] as num?)?.toDouble() ?? 60,
        tankGallons: (j['tankGallons'] as num?)?.toDouble(),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

/// An automatically-logged drive, split into city vs highway from the OBD
/// speed trace. Fuel is integrated from the airflow sensor (0 in pure EV).
class Drive {
  final String id;
  String vehicleId;
  DateTime start;
  DateTime end;
  double cityMiles;
  double highwayMiles;
  double cityGallons;
  double highwayGallons;
  double? minBattery; // % (battery charge / SOC)
  double? maxBattery;
  double? startLat;
  double? startLon;
  double? endLat;
  double? endLon;
  List<List<double>> route; // downsampled GPS path: [[lat,lon], ...]

  /// Set when the drive was logged while Trip mode was on (see [TripLog]).
  String? tripId;

  Drive({
    required this.id,
    required this.vehicleId,
    required this.start,
    required this.end,
    this.cityMiles = 0,
    this.highwayMiles = 0,
    this.cityGallons = 0,
    this.highwayGallons = 0,
    this.minBattery,
    this.maxBattery,
    this.startLat,
    this.startLon,
    this.endLat,
    this.endLon,
    this.route = const [],
    this.tripId,
  });

  double get miles => cityMiles + highwayMiles;
  double get gallons => cityGallons + highwayGallons;
  double get minutes => end.difference(start).inSeconds / 60.0;
  double get avgMph => minutes > 0 ? miles / (minutes / 60.0) : 0;

  // MPG getters return null when effectively electric (negligible fuel burned).
  double? get mpg => gallons > 0.01 ? miles / gallons : null;
  double? get cityMpg => cityGallons > 0.01 ? cityMiles / cityGallons : null;
  double? get highwayMpg =>
      highwayGallons > 0.01 ? highwayMiles / highwayGallons : null;

  /// Share of miles driven on electric (no fuel) — a nice hybrid stat.
  double get evShare {
    if (miles <= 0) return 0;
    // Approximate: miles where fuel was ~0. We don't track per-segment EV, so
    // estimate from overall burn vs a nominal gas-only baseline is unreliable;
    // instead report 0 here and rely on per-drive mpg. Kept for future use.
    return 0;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'cityMiles': cityMiles,
        'highwayMiles': highwayMiles,
        'cityGallons': cityGallons,
        'highwayGallons': highwayGallons,
        'minBattery': minBattery,
        'maxBattery': maxBattery,
        'startLat': startLat,
        'startLon': startLon,
        'endLat': endLat,
        'endLon': endLon,
        'route': route,
        'tripId': tripId,
      };

  factory Drive.fromJson(Map<String, dynamic> j) => Drive(
        id: j['id'] as String,
        vehicleId: j['vehicleId'] as String,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.parse(j['end'] as String),
        cityMiles: (j['cityMiles'] as num?)?.toDouble() ?? 0,
        highwayMiles: (j['highwayMiles'] as num?)?.toDouble() ?? 0,
        cityGallons: (j['cityGallons'] as num?)?.toDouble() ?? 0,
        highwayGallons: (j['highwayGallons'] as num?)?.toDouble() ?? 0,
        minBattery: (j['minBattery'] as num?)?.toDouble(),
        maxBattery: (j['maxBattery'] as num?)?.toDouble(),
        startLat: (j['startLat'] as num?)?.toDouble(),
        startLon: (j['startLon'] as num?)?.toDouble(),
        endLat: (j['endLat'] as num?)?.toDouble(),
        endLon: (j['endLon'] as num?)?.toDouble(),
        route: ((j['route'] as List?) ?? const [])
            .map((p) =>
                (p as List).map((n) => (n as num).toDouble()).toList())
            .toList(),
        tripId: j['tripId'] as String?,
      );
}

/// Aggregate city/highway stats across drives.
class DriveStats {
  final double cityMiles;
  final double highwayMiles;
  final double? cityMpg;
  final double? highwayMpg;
  final double? overallMpg;
  final int count;
  final List<double> mpgSeries; // per-drive overall mpg, oldest -> newest

  const DriveStats({
    required this.cityMiles,
    required this.highwayMiles,
    required this.cityMpg,
    required this.highwayMpg,
    required this.overallMpg,
    required this.count,
    required this.mpgSeries,
  });

  static const empty = DriveStats(
    cityMiles: 0,
    highwayMiles: 0,
    cityMpg: null,
    highwayMpg: null,
    overallMpg: null,
    count: 0,
    mpgSeries: [],
  );
}

DriveStats computeDriveStats(List<Drive> drives) {
  if (drives.isEmpty) return DriveStats.empty;
  double cMi = 0, hMi = 0, cGal = 0, hGal = 0;
  final ordered = [...drives]..sort((a, b) => a.start.compareTo(b.start));
  final series = <double>[];
  for (final d in ordered) {
    cMi += d.cityMiles;
    hMi += d.highwayMiles;
    cGal += d.cityGallons;
    hGal += d.highwayGallons;
    final m = d.mpg;
    if (m != null) series.add(m);
  }
  final totMi = cMi + hMi, totGal = cGal + hGal;
  return DriveStats(
    cityMiles: cMi,
    highwayMiles: hMi,
    cityMpg: cGal > 0.01 ? cMi / cGal : null,
    highwayMpg: hGal > 0.01 ? hMi / hGal : null,
    overallMpg: totGal > 0.01 ? totMi / totGal : null,
    count: drives.length,
    mpgSeries: series,
  );
}

// ---------------------------------------------------------------------------
// Trip mode
// ---------------------------------------------------------------------------

/// A recorded trip. Trip mode is a switch, not a separate log: while a
/// [TripLog] is active every new fill-up and every auto-logged drive is written
/// to the normal log exactly as before *and* stamped with this trip's id. The
/// trip is therefore a view over real entries — deleting a trip never deletes
/// the fill-ups and drives it contained.
class TripLog {
  final String id;
  String label;
  String vehicleId;
  DateTime start;

  /// null while the trip is still running.
  DateTime? end;

  /// Optional odometer readings. When both are present they give the trip's
  /// exact distance, which beats integrating OBD speed.
  double? startOdometer;
  double? endOdometer;
  String? note;

  TripLog({
    required this.id,
    required this.label,
    required this.vehicleId,
    required this.start,
    this.end,
    this.startOdometer,
    this.endOdometer,
    this.note,
  });

  bool get active => end == null;

  Duration get elapsed => (end ?? DateTime.now()).difference(start);

  double get elapsedHours {
    final s = elapsed.inSeconds;
    return s > 0 ? s / 3600.0 : 0.0;
  }

  /// Miles from the odometer, when both ends were entered.
  double? get odometerMiles {
    final a = startOdometer, b = endOdometer;
    if (a == null || b == null) return null;
    final d = b - a;
    return d > 0 ? d : null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'vehicleId': vehicleId,
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'startOdometer': startOdometer,
        'endOdometer': endOdometer,
        'note': note,
      };

  factory TripLog.fromJson(Map<String, dynamic> j) => TripLog(
        id: j['id'] as String,
        label: (j['label'] as String?) ?? 'Trip',
        vehicleId: j['vehicleId'] as String,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.tryParse(j['end'] as String? ?? ''),
        startOdometer: (j['startOdometer'] as num?)?.toDouble(),
        endOdometer: (j['endOdometer'] as num?)?.toDouble(),
        note: j['note'] as String?,
      );
}

/// Everything worth showing when Trip mode is switched off.
class TripStats {
  final TripLog trip;
  final List<Drive> drives;
  final List<FillUp> fills;

  // --- from the auto-logged drives (OBD) ---
  final double driveMiles;
  final double cityMiles;
  final double highwayMiles;
  final double gallonsBurned;
  final double? driveMpg;
  final double? cityMpg;
  final double? highwayMpg;
  final double movingHours;
  final double? avgMovingMph;
  final double? bestDriveMpg;
  final double longestDriveMiles;
  final double? minBattery;
  final double? maxBattery;

  // --- from the fill-ups ---
  final double fillGallons;
  final double fuelSpend;
  final double? avgPricePerGallon;

  // --- combined ---
  /// Best distance available: odometer if both readings were entered,
  /// otherwise the distance integrated from the drives.
  final double? miles;
  final bool milesFromOdometer;

  /// Trip miles per gallon actually pumped. Only honest when the tank was in a
  /// comparable state at both ends, so it is labelled as a pump figure.
  final double? pumpMpg;
  final double? costPerMile;

  const TripStats({
    required this.trip,
    required this.drives,
    required this.fills,
    required this.driveMiles,
    required this.cityMiles,
    required this.highwayMiles,
    required this.gallonsBurned,
    required this.driveMpg,
    required this.cityMpg,
    required this.highwayMpg,
    required this.movingHours,
    required this.avgMovingMph,
    required this.bestDriveMpg,
    required this.longestDriveMiles,
    required this.minBattery,
    required this.maxBattery,
    required this.fillGallons,
    required this.fuelSpend,
    required this.avgPricePerGallon,
    required this.miles,
    required this.milesFromOdometer,
    required this.pumpMpg,
    required this.costPerMile,
  });

  int get driveCount => drives.length;
  int get fillCount => fills.length;
  double get elapsedHours => trip.elapsedHours;
  double get stoppedHours {
    final h = elapsedHours - movingHours;
    return h > 0 ? h : 0.0;
  }

  /// True when there is nothing at all to report.
  bool get isEmpty => drives.isEmpty && fills.isEmpty && miles == null;
}

/// Gathers a trip's numbers out of the normal log, by tripId.
TripStats computeTripStats(
  TripLog trip,
  List<Drive> allDrives,
  List<FillUp> allFills,
) {
  final drives = allDrives.where((d) => d.tripId == trip.id).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final fills = allFills.where((f) => f.tripId == trip.id).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  double cityMi = 0, hwyMi = 0, cityGal = 0, hwyGal = 0, movingMin = 0;
  double longest = 0;
  double? best, minBatt, maxBatt;
  for (final d in drives) {
    cityMi += d.cityMiles;
    hwyMi += d.highwayMiles;
    cityGal += d.cityGallons;
    hwyGal += d.highwayGallons;
    movingMin += d.minutes;
    if (d.miles > longest) longest = d.miles;
    final m = d.mpg;
    if (m != null && (best == null || m > best)) best = m;
    final lo = d.minBattery, hi = d.maxBattery;
    if (lo != null && (minBatt == null || lo < minBatt)) minBatt = lo;
    if (hi != null && (maxBatt == null || hi > maxBatt)) maxBatt = hi;
  }

  final driveMiles = cityMi + hwyMi;
  final gallonsBurned = cityGal + hwyGal;
  final movingHours = movingMin / 60.0;

  double fillGal = 0, spend = 0;
  for (final f in fills) {
    fillGal += f.gallons;
    spend += f.cost;
  }

  final odoMiles = trip.odometerMiles;
  final double? miles =
      odoMiles ?? (driveMiles > 0.05 ? driveMiles : null);

  return TripStats(
    trip: trip,
    drives: drives,
    fills: fills,
    driveMiles: driveMiles,
    cityMiles: cityMi,
    highwayMiles: hwyMi,
    gallonsBurned: gallonsBurned,
    driveMpg: gallonsBurned > 0.01 ? driveMiles / gallonsBurned : null,
    cityMpg: cityGal > 0.01 ? cityMi / cityGal : null,
    highwayMpg: hwyGal > 0.01 ? hwyMi / hwyGal : null,
    movingHours: movingHours,
    avgMovingMph:
        movingHours > 0.01 && driveMiles > 0 ? driveMiles / movingHours : null,
    bestDriveMpg: best,
    longestDriveMiles: longest,
    minBattery: minBatt,
    maxBattery: maxBatt,
    fillGallons: fillGal,
    fuelSpend: spend,
    avgPricePerGallon: fillGal > 0.01 ? spend / fillGal : null,
    miles: miles,
    milesFromOdometer: odoMiles != null,
    pumpMpg: (miles != null && fillGal > 0.01) ? miles / fillGal : null,
    costPerMile: (miles != null && miles > 0 && spend > 0) ? spend / miles : null,
  );
}
