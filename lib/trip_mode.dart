import 'dart:async';

import 'package:flutter/material.dart';

import 'drive_logger.dart';
import 'models.dart';
import 'store.dart';

/// Trip mode — one switch that wraps a stretch of driving.
///
/// While it is on, nothing about normal logging changes: a fill-up still lands
/// in the fuel log, a drive still lands in the drive log. Each one is also
/// stamped with the running trip's id, so the trip is a second view over the
/// same real entries. Switching the toggle off closes the trip and shows what
/// it actually cost.

// ---------------------------------------------------------------------------
// The toggle card (top of the Trips tab)
// ---------------------------------------------------------------------------

class TripModeCard extends StatefulWidget {
  const TripModeCard({super.key});

  @override
  State<TripModeCard> createState() => _TripModeCardState();
}

class _TripModeCardState extends State<TripModeCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keeps the elapsed-time readout honest while the trip is running.
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final trip = Store.instance.activeTrip;
    final on = trip != null;

    return Card(
      margin: EdgeInsets.zero,
      color: on ? cs.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(on ? Icons.route : Icons.route_outlined,
                    color: on ? cs.onPrimaryContainer : cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trip mode',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                                color: on ? cs.onPrimaryContainer : null),
                      ),
                      Text(
                        on ? 'Recording · ${trip.label}' : 'Off',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            color: on ? cs.onPrimaryContainer : cs.outline),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: on,
                  onChanged: (want) =>
                      want ? startTripMode(context) : endTripMode(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (on) _running(context, trip) else _idle(context),
          ],
        ),
      ),
    );
  }

  Widget _idle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Flip this on at the start of a road trip. Every fill-up and every '
          'auto-logged drive keeps going into your normal log — and counts '
          'toward the trip as well. Flip it off to end the trip and see how '
          'it went.',
          style: TextStyle(color: cs.outline, fontSize: 13),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => startTripMode(context),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start a trip'),
        ),
      ],
    );
  }

  Widget _running(BuildContext context, TripLog trip) {
    // Fold in the drive that is happening right now, so the tally is live.
    return ListenableBuilder(
      listenable: DriveLogger.instance,
      builder: (context, _) {
        final store = Store.instance;
        final s = store.tripStatsFor(trip);
        final logger = DriveLogger.instance;
        final liveMiles = logger.logging ? logger.miles : 0.0;
        final liveGallons = logger.logging ? logger.gallons : 0.0;

        final miles = s.driveMiles + liveMiles;
        final gallons = s.gallonsBurned + liveGallons;
        final mpg = gallons > 0.01 ? miles / gallons : null;
        final cs = Theme.of(context).colorScheme;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _liveTile(context, 'Elapsed', duration(trip.elapsedHours), ''),
                _liveTile(context, 'Miles',
                    miles > 0 ? miles.toStringAsFixed(1) : '–', 'mi'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _liveTile(context, 'Fuel spend', money(s.fuelSpend), ''),
                _liveTile(context, 'MPG so far', mpg1(mpg), 'mpg'),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${s.fillCount} fill-up${s.fillCount == 1 ? '' : 's'} · '
              '${s.driveCount} drive${s.driveCount == 1 ? '' : 's'}'
              '${logger.logging ? ' · logging a drive now' : ''}',
              style: TextStyle(color: cs.onPrimaryContainer, fontSize: 12),
            ),
            if (trip.startOdometer != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Started at ${trip.startOdometer!.toStringAsFixed(0)} mi',
                  style:
                      TextStyle(color: cs.onPrimaryContainer, fontSize: 12),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => endTripMode(context),
                    icon: const Icon(Icons.stop),
                    label: const Text('End trip'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => _confirmDiscard(context, trip),
                  child: Text('Discard',
                      style: TextStyle(color: cs.onPrimaryContainer)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _liveTile(
      BuildContext context, String label, String value, String unit) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: cs.onPrimaryContainer, fontSize: 12)),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: cs.onPrimaryContainer)),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(unit,
                    style:
                        TextStyle(color: cs.onPrimaryContainer, fontSize: 12)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDiscard(BuildContext context, TripLog trip) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard this trip?'),
        content: const Text(
            'The trip is thrown away. Your fill-ups and drives stay in the '
            'normal log — they just stop belonging to a trip.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep recording')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok == true) Store.instance.discardActiveTrip();
  }
}

// ---------------------------------------------------------------------------
// Start / end
// ---------------------------------------------------------------------------

/// Switch Trip mode on, after asking for a name and (optionally) the odometer.
Future<void> startTripMode(BuildContext context) async {
  final store = Store.instance;
  if (store.tripModeOn) return;

  final label = TextEditingController(text: 'Trip ${fmtDate(DateTime.now())}');
  final odo = TextEditingController();
  final lastFill = store.currentFillups.isNotEmpty
      ? store.currentFillups.first.odometer
      : null;

  final started = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Start trip mode'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: label,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Trip name',
              hintText: 'e.g. Modesto → Tahoe',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: odo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Odometer now (optional)',
              suffixText: 'mi',
              helperText: lastFill != null
                  ? 'Last fill-up was at ${lastFill.toStringAsFixed(0)} mi'
                  : 'Gives exact trip miles',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Everything you log stays in your normal log and also counts '
            'toward this trip.',
            style: TextStyle(
                color: Theme.of(c).colorScheme.outline, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Start')),
      ],
    ),
  );

  if (started != true) return;
  store.startTrip(
    label: label.text,
    startOdometer: _parse(odo.text),
  );
}

/// Switch Trip mode off: close the trip, then show its stats.
Future<void> endTripMode(BuildContext context) async {
  final store = Store.instance;
  final trip = store.activeTrip;
  if (trip == null) return;

  final odo = TextEditingController();
  final askOdo = trip.startOdometer != null;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('End this trip?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(trip.label,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Started ${fmtDateTime(trip.start)}',
              style: TextStyle(
                  color: Theme.of(c).colorScheme.outline, fontSize: 12)),
          const SizedBox(height: 12),
          TextField(
            controller: odo,
            autofocus: askOdo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Odometer now (optional)',
              suffixText: 'mi',
              helperText: askOdo
                  ? 'Started at ${trip.startOdometer!.toStringAsFixed(0)} mi'
                  : 'Only useful if you noted it at the start',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep recording')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('End trip')),
      ],
    ),
  );

  if (confirmed != true) return;

  // A drive still in progress belongs to this trip — bank it before closing.
  DriveLogger.instance.finalizeIfLogging();

  final finished = store.endTrip(endOdometer: _parse(odo.text));
  if (finished == null || !context.mounted) return;
  await showTripSummary(context, finished, justFinished: true);
}

double? _parse(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', ''));
  return (v != null && v > 0) ? v : null;
}

// ---------------------------------------------------------------------------
// The summary
// ---------------------------------------------------------------------------

Future<void> showTripSummary(BuildContext context, TripLog trip,
    {bool justFinished = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TripSummary(trip: trip, justFinished: justFinished),
  );
}

class _TripSummary extends StatelessWidget {
  final TripLog trip;
  final bool justFinished;
  const _TripSummary({required this.trip, required this.justFinished});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = Store.instance.tripStatsFor(trip);
    final h = MediaQuery.of(context).size.height;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: h * 0.9),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (justFinished)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('Trip ended',
                    style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
            Text(trip.label, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              trip.end == null
                  ? 'Started ${fmtDateTime(trip.start)} · still recording'
                  : '${fmtDateTime(trip.start)} → ${fmtDateTime(trip.end!)}',
              style: TextStyle(color: cs.outline, fontSize: 13),
            ),
            const SizedBox(height: 16),
            _hero(context, s),
            if (s.isEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Nothing was logged during this trip. Trip mode only counts '
                'fill-ups you enter and drives the OBD dongle records.',
                style: TextStyle(color: cs.outline, fontSize: 13),
              ),
            ],
            const SizedBox(height: 8),
            ..._distance(context, s),
            ..._fuel(context, s),
            ..._driving(context, s),
            const SizedBox(height: 16),
            Text(
              '${s.driveCount} drive${s.driveCount == 1 ? '' : 's'} and '
              '${s.fillCount} fill-up${s.fillCount == 1 ? '' : 's'} counted '
              'toward this trip. All of them are still in your normal log.',
              style: TextStyle(color: cs.outline, fontSize: 12),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
              child: const Text('Done'),
            ),
            if (!trip.active) ...[
              const SizedBox(height: 4),
              Center(
                child: TextButton.icon(
                  onPressed: () async {
                    final ok = await _confirmDelete(context, trip);
                    if (ok && context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete trip'),
                  style: TextButton.styleFrom(foregroundColor: cs.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, TripStats s) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: cs.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(children: [
              _heroTile(context, 'Distance',
                  s.miles == null ? '–' : s.miles!.toStringAsFixed(1), 'mi'),
              _heroTile(context, 'Fuel spend', money(s.fuelSpend), ''),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              _heroTile(context, 'Trip MPG',
                  mpg1(s.pumpMpg ?? s.driveMpg), 'mpg'),
              _heroTile(context, 'Time out', duration(s.elapsedHours), ''),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _heroTile(
      BuildContext context, String label, String value, String unit) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: cs.onPrimaryContainer, fontSize: 12)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: cs.onPrimaryContainer)),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(unit,
                    style:
                        TextStyle(color: cs.onPrimaryContainer, fontSize: 12)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _distance(BuildContext context, TripStats s) {
    if (s.miles == null && s.drives.isEmpty) return const [];
    return [
      _section(context, 'Distance'),
      if (s.miles != null)
        _row(
            context,
            'Trip distance',
            '${s.miles!.toStringAsFixed(1)} mi',
            s.milesFromOdometer
                ? 'from your odometer readings'
                : 'added up from logged drives'),
      if (s.milesFromOdometer && s.driveMiles > 0.05)
        _row(context, 'Logged by OBD',
            '${s.driveMiles.toStringAsFixed(1)} mi', null),
      if (s.driveMiles > 0.05)
        _row(
            context,
            'City / highway',
            '${s.cityMiles.toStringAsFixed(0)} / '
                '${s.highwayMiles.toStringAsFixed(0)} mi',
            null),
      if (trip.startOdometer != null)
        _row(
            context,
            'Odometer',
            trip.endOdometer != null
                ? '${trip.startOdometer!.toStringAsFixed(0)} → '
                    '${trip.endOdometer!.toStringAsFixed(0)} mi'
                : 'started at ${trip.startOdometer!.toStringAsFixed(0)} mi',
            null),
    ];
  }

  List<Widget> _fuel(BuildContext context, TripStats s) {
    if (s.fills.isEmpty && s.gallonsBurned <= 0.01) return const [];
    return [
      _section(context, 'Fuel'),
      if (s.fills.isNotEmpty) ...[
        _row(context, 'Pumped',
            '${num1(s.fillGallons)} gal over ${s.fillCount} stop${s.fillCount == 1 ? '' : 's'}', null),
        _row(context, 'Spent', money(s.fuelSpend), null),
        if (s.avgPricePerGallon != null)
          _row(context, 'Average price',
              '${money(s.avgPricePerGallon!)}/gal', null),
        if (s.pumpMpg != null)
          _row(context, 'Pump MPG', '${mpg1(s.pumpMpg)} mpg',
              'trip miles ÷ gallons pumped'),
        if (s.costPerMile != null)
          _row(context, 'Fuel cost per mile',
              '${money(s.costPerMile!)}/mi', null),
      ],
      if (s.gallonsBurned > 0.01) ...[
        _row(context, 'Burned (OBD)',
            '${s.gallonsBurned.toStringAsFixed(2)} gal', null),
        if (s.driveMpg != null)
          _row(context, 'Measured MPG', '${mpg1(s.driveMpg)} mpg', null),
      ],
    ];
  }

  List<Widget> _driving(BuildContext context, TripStats s) {
    if (s.drives.isEmpty) return const [];
    return [
      _section(context, 'Driving'),
      _row(context, 'Drives', '${s.driveCount}', null),
      _row(context, 'Time moving', duration(s.movingHours), null),
      if (s.stoppedHours > 0.05)
        _row(context, 'Time stopped', duration(s.stoppedHours), null),
      if (s.avgMovingMph != null)
        _row(context, 'Average speed',
            '${s.avgMovingMph!.toStringAsFixed(0)} mph', null),
      if (s.longestDriveMiles > 0.05)
        _row(context, 'Longest leg',
            '${s.longestDriveMiles.toStringAsFixed(1)} mi', null),
      if (s.cityMpg != null)
        _row(context, 'City MPG', '${mpg1(s.cityMpg)} mpg', null),
      if (s.highwayMpg != null)
        _row(context, 'Highway MPG', '${mpg1(s.highwayMpg)} mpg', null),
      if (s.bestDriveMpg != null)
        _row(context, 'Best leg', '${mpg1(s.bestDriveMpg)} mpg', null),
      if (s.minBattery != null && s.maxBattery != null)
        _row(
            context,
            'Battery charge',
            '${s.minBattery!.toStringAsFixed(0)}–'
                '${s.maxBattery!.toStringAsFixed(0)}%',
            null),
    ];
  }

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Text(title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700)),
      );

  Widget _row(
      BuildContext context, String key, String value, String? caption) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(key, style: TextStyle(color: cs.outline)),
              const SizedBox(width: 12),
              Flexible(
                child: Text(value,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          if (caption != null)
            Text(caption,
                style: TextStyle(color: cs.outline, fontSize: 11)),
        ],
      ),
    );
  }
}

Future<bool> _confirmDelete(BuildContext context, TripLog trip) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete this trip?'),
      content: Text(
          'Removes "${trip.label}". The fill-ups and drives it counted stay '
          'in your normal log.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: Theme.of(c).colorScheme.error),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true) {
    Store.instance.deleteTripLog(trip.id);
    return true;
  }
  return false;
}

// ---------------------------------------------------------------------------
// Past trips
// ---------------------------------------------------------------------------

/// The list of finished trips, for the Trips tab. Empty when there are none.
List<Widget> tripLogSection(BuildContext context) {
  final store = Store.instance;
  final trips = store.finishedTrips
      .where((t) => t.vehicleId == store.currentVehicleId)
      .toList();
  if (trips.isEmpty) return const [];

  return [
    const SizedBox(height: 16),
    Text('Your trips', style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 8),
    for (final t in trips) _TripLogTile(trip: t),
  ];
}

class _TripLogTile extends StatelessWidget {
  final TripLog trip;
  const _TripLogTile({required this.trip});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = Store.instance.tripStatsFor(trip);
    final bits = <String>[
      if (s.miles != null) '${s.miles!.toStringAsFixed(0)} mi',
      if (s.fuelSpend > 0) money(s.fuelSpend),
      if (s.pumpMpg != null || s.driveMpg != null)
        '${mpg1(s.pumpMpg ?? s.driveMpg)} mpg',
      duration(s.elapsedHours),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.route),
        title: Text(trip.label, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${fmtDate(trip.start)} · ${bits.join(' · ')}',
          style: TextStyle(color: cs.outline, fontSize: 13),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showTripSummary(context, trip),
      ),
    );
  }
}
