import 'dart:async';

import 'package:flutter/material.dart';

import 'drive_logger.dart';
import 'models.dart';
import 'store.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// Trip mode — one switch that wraps a stretch of driving.
///
/// While it is on, nothing about normal logging changes: a fill-up still lands
/// in the fuel log, a drive still lands in the drive log. Each one is also
/// stamped with the running trip's id, so the trip is a second view over the
/// same real entries. Switching the toggle off closes the trip and shows what
/// it actually cost.

// ---------------------------------------------------------------------------
// The toggle card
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
    // Keeps the elapsed readout honest while the trip is running.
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
    final trip = Store.instance.activeTrip;
    return trip == null ? _idle(context) : _running(context, trip);
  }

  // ---- off ----

  Widget _idle(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlowIcon(Icons.route_outlined),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Trip mode', style: Fw.title),
                    SizedBox(height: 2),
                    Text('Off', style: Fw.small),
                  ],
                ),
              ),
              Switch(value: false, onChanged: (_) => startTripMode(context)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Flip this on at the start of a road trip. Every fill-up and every '
            'auto-logged drive keeps going into your normal log — and counts '
            'toward the trip as well. Flip it off to end the trip and see how '
            'it went.',
            style: Fw.body,
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Start a trip',
            icon: Icons.play_arrow_rounded,
            onPressed: () => startTripMode(context),
          ),
        ],
      ),
    );
  }

  // ---- recording ----

  Widget _running(BuildContext context, TripLog trip) {
    // Fold in the drive happening right now, so the tally is actually live.
    return ListenableBuilder(
      listenable: DriveLogger.instance,
      builder: (context, _) {
        final s = Store.instance.tripStatsFor(trip);
        final logger = DriveLogger.instance;
        final liveMiles = logger.logging ? logger.miles : 0.0;
        final liveGallons = logger.logging ? logger.gallons : 0.0;

        final miles = (s.miles ?? s.driveMiles) + liveMiles;
        final gallons = s.gallonsBurned + liveGallons;
        final mpg = gallons > 0.01 ? miles / gallons : null;

        return GlassCard(
          glow: Fw.mint,
          border: Fw.mint.withValues(alpha: 0.32),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Fw.mint.withValues(alpha: 0.17),
              Fw.sky.withValues(alpha: 0.05),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const _RecDot(),
                  const SizedBox(width: 9),
                  const Text('RECORDING',
                      style: TextStyle(
                          color: Fw.mint,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2)),
                  const Spacer(),
                  Switch(
                      value: true, onChanged: (_) => endTripMode(context)),
                ],
              ),
              const SizedBox(height: 4),
              Text(trip.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 18),
              Row(
                children: [
                  _live('Elapsed', duration(trip.elapsedHours), ''),
                  _live('Distance',
                      miles > 0.05 ? miles.toStringAsFixed(1) : '0', 'mi'),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _live('Fuel spend', money(s.fuelSpend), ''),
                  _live('MPG so far', mpg1(mpg), 'mpg'),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  FwPill(
                      '${s.fillCount} fill-up${s.fillCount == 1 ? '' : 's'}',
                      colour: Fw.amber,
                      icon: Icons.local_gas_station),
                  FwPill('${s.driveCount} drive${s.driveCount == 1 ? '' : 's'}',
                      colour: Fw.sky, icon: Icons.navigation_outlined),
                  if (logger.logging)
                    const FwPill('Logging a drive now',
                        colour: Fw.mint, icon: Icons.fiber_manual_record),
                  if (trip.startOdometer != null)
                    FwPill('From ${trip.startOdometer!.toStringAsFixed(0)} mi',
                        colour: Fw.dim, icon: Icons.straighten),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: GradientButton(
                      label: 'End trip',
                      icon: Icons.stop_rounded,
                      onPressed: () => endTripMode(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: () => _confirmDiscard(context, trip),
                    style: TextButton.styleFrom(foregroundColor: Fw.dim),
                    child: const Text('Discard'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _live(String label, String value, String unit) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: Fw.label),
            const SizedBox(height: 7),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(value,
                      overflow: TextOverflow.ellipsis, style: Fw.display(25)),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(unit,
                      style: const TextStyle(color: Fw.faint, fontSize: 11.5)),
                ],
              ],
            ),
          ],
        ),
      );

  Future<void> _confirmDiscard(BuildContext context, TripLog trip) async {
    final ok = await fwConfirm(
      context,
      title: 'Discard this trip?',
      body: 'The trip is thrown away. Your fill-ups and drives stay in the '
          'normal log — they just stop belonging to a trip.',
      confirm: 'Discard',
      cancel: 'Keep recording',
      destructive: true,
    );
    if (ok) Store.instance.discardActiveTrip();
  }
}

/// The blinking record light.
class _RecDot extends StatefulWidget {
  const _RecDot();

  @override
  State<_RecDot> createState() => _RecDotState();
}

class _RecDotState extends State<_RecDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween<double>(begin: 0.3, end: 1).animate(_c),
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: Fw.mint,
            shape: BoxShape.circle,
            boxShadow: Fw.glow(Fw.mint, 0.6),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Start / end
// ---------------------------------------------------------------------------

class _StartData {
  final String label;
  final double? odometer;
  const _StartData(this.label, this.odometer);
}

/// Switch Trip mode on, after asking for a name and (optionally) the odometer.
Future<void> startTripMode(BuildContext context) async {
  final store = Store.instance;
  if (store.tripModeOn) return;

  final data = await fwSheet<_StartData>(context, const _StartTripSheet());
  if (data == null) return;
  store.startTrip(label: data.label, startOdometer: data.odometer);
}

class _StartTripSheet extends StatefulWidget {
  const _StartTripSheet();

  @override
  State<_StartTripSheet> createState() => _StartTripSheetState();
}

class _StartTripSheetState extends State<_StartTripSheet> {
  late final TextEditingController _label =
      TextEditingController(text: 'Trip ${fmtDate(DateTime.now())}');
  final _odo = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    _odo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final lastFill =
        store.currentFillups.isNotEmpty ? store.currentFillups.first.odometer : null;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const GlowIcon(Icons.route),
            const SizedBox(width: 14),
            Expanded(
              child: Text('Start trip mode',
                  style: Theme.of(context).textTheme.titleLarge),
            ),
          ]),
          const SizedBox(height: 18),
          Text(
            'From now until you switch it off, every fill-up and every drive '
            'lands in your normal log and counts toward this trip.',
            style: Fw.body,
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _label,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Trip name',
              hintText: 'e.g. Modesto → Tahoe',
              prefixIcon: Icon(Icons.edit_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _odo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Odometer now (optional)',
              suffixText: 'mi',
              prefixIcon: const Icon(Icons.straighten, size: 20),
              helperText: lastFill != null
                  ? 'Last fill-up was at ${lastFill.toStringAsFixed(0)} mi'
                  : 'Noting it at both ends gives exact trip miles',
            ),
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: 'Start recording',
            icon: Icons.play_arrow_rounded,
            onPressed: () => Navigator.pop(
              context,
              _StartData(
                _label.text,
                _parsePositive(_odo.text),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Fw.dim),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

/// Switch Trip mode off: close the trip, then show its stats.
Future<void> endTripMode(BuildContext context) async {
  final store = Store.instance;
  final trip = store.activeTrip;
  if (trip == null) return;

  final odo = await fwSheet<_EndResult>(context, _EndTripSheet(trip: trip));
  if (odo == null || !context.mounted) return;

  // A drive still in progress belongs to this trip — bank it before closing.
  DriveLogger.instance.finalizeIfLogging();

  final finished = store.endTrip(endOdometer: odo.odometer);
  if (finished == null || !context.mounted) return;
  await showTripSummary(context, finished, justFinished: true);
}

class _EndResult {
  final double? odometer;
  const _EndResult(this.odometer);
}

class _EndTripSheet extends StatefulWidget {
  final TripLog trip;
  const _EndTripSheet({required this.trip});

  @override
  State<_EndTripSheet> createState() => _EndTripSheetState();
}

class _EndTripSheetState extends State<_EndTripSheet> {
  final _odo = TextEditingController();

  @override
  void dispose() {
    _odo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final askOdo = trip.startOdometer != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const GlowIcon(Icons.flag_outlined, colour: Fw.mint),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('End this trip?',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 3),
                  Text(trip.label,
                      overflow: TextOverflow.ellipsis, style: Fw.small),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 18),
          Text('Started ${fmtDateTime(trip.start)}', style: Fw.body),
          const SizedBox(height: 18),
          TextField(
            controller: _odo,
            autofocus: askOdo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Odometer now (optional)',
              suffixText: 'mi',
              prefixIcon: const Icon(Icons.straighten, size: 20),
              helperText: askOdo
                  ? 'You started at ${trip.startOdometer!.toStringAsFixed(0)} mi'
                  : 'Only useful if you noted it at the start',
            ),
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: 'End trip & see stats',
            icon: Icons.stop_rounded,
            onPressed: () => Navigator.pop(
                context, _EndResult(_parsePositive(_odo.text))),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Fw.dim),
            child: const Text('Keep recording'),
          ),
        ],
      ),
    );
  }
}

double? _parsePositive(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', ''));
  return (v != null && v > 0) ? v : null;
}

// ---------------------------------------------------------------------------
// The summary
// ---------------------------------------------------------------------------

Future<void> showTripSummary(BuildContext context, TripLog trip,
    {bool justFinished = false}) async {
  await fwSheet<void>(
      context, _TripSummary(trip: trip, justFinished: justFinished));
}

class _TripSummary extends StatelessWidget {
  final TripLog trip;
  final bool justFinished;
  const _TripSummary({required this.trip, required this.justFinished});

  @override
  Widget build(BuildContext context) {
    final s = Store.instance.tripStatsFor(trip);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (justFinished)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FwPill('TRIP COMPLETE',
                    colour: Fw.mint, icon: Icons.check_circle),
              ),
            ),
          Text(trip.label, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 5),
          Text(
            trip.end == null
                ? 'Started ${fmtDateTime(trip.start)} · still recording'
                : '${fmtDateTime(trip.start)}  →  ${fmtDateTime(trip.end!)}',
            style: Fw.small,
          ),
          const SizedBox(height: 20),

          // the four numbers that answer "how did that go"
          GlassCard(
            glow: Fw.teal,
            gradient: Fw.sheet,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              children: [
                Row(children: [
                  _hero(
                      'Distance',
                      s.miles == null ? '–' : s.miles!.toStringAsFixed(0),
                      'mi'),
                  _hero('Fuel spend', money(s.fuelSpend), ''),
                ]),
                const SizedBox(height: 22),
                Row(children: [
                  _hero('Trip MPG', mpg1(s.pumpMpg ?? s.driveMpg), 'mpg'),
                  _hero('Time out', duration(s.elapsedHours), ''),
                ]),
              ],
            ),
          ),

          if (s.isEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Nothing was logged during this trip. Trip mode counts the '
              'fill-ups you enter and the drives the OBD dongle records.',
              style: Fw.body,
            ),
          ],

          if (s.driveMiles > 0.05) ...[
            const SizedBox(height: 16),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('City vs highway', style: Fw.title),
                  const SizedBox(height: 16),
                  SplitBar(
                    a: s.cityMiles,
                    b: s.highwayMiles,
                    labelA: '${s.cityMiles.toStringAsFixed(0)} mi city'
                        '${s.cityMpg == null ? '' : ' · ${mpg1(s.cityMpg)} mpg'}',
                    labelB: '${s.highwayMiles.toStringAsFixed(0)} mi hwy'
                        '${s.highwayMpg == null ? '' : ' · ${mpg1(s.highwayMpg)} mpg'}',
                  ),
                ],
              ),
            ),
          ],

          ..._block(context, 'Distance', _distance(s)),
          ..._block(context, 'Fuel', _fuel(s)),
          ..._block(context, 'Driving', _driving(s)),

          const SizedBox(height: 18),
          Text(
            '${s.driveCount} drive${s.driveCount == 1 ? '' : 's'} and '
            '${s.fillCount} fill-up${s.fillCount == 1 ? '' : 's'} counted '
            'toward this trip. All of them are still in your normal log.',
            style: Fw.small,
          ),
          const SizedBox(height: 22),
          GradientButton(
            label: 'Done',
            onPressed: () => Navigator.of(context).pop(),
          ),
          if (!trip.active) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () async {
                final ok = await fwConfirm(
                  context,
                  title: 'Delete this trip?',
                  body: 'Removes "${trip.label}". The fill-ups and drives it '
                      'counted stay in your normal log.',
                  confirm: 'Delete',
                  destructive: true,
                );
                if (ok) {
                  Store.instance.deleteTripLog(trip.id);
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.delete_outline, size: 19),
              label: const Text('Delete trip'),
              style: TextButton.styleFrom(foregroundColor: Fw.rose),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hero(String label, String value, String unit) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: Fw.label),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(value,
                      overflow: TextOverflow.ellipsis,
                      style: Fw.display(28)),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(unit,
                      style: const TextStyle(color: Fw.faint, fontSize: 12)),
                ],
              ],
            ),
          ],
        ),
      );

  List<Widget> _block(BuildContext context, String title, List<Widget> rows) {
    if (rows.isEmpty) return const [];
    return [
      SectionHeader(title),
      GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Column(children: rows)),
    ];
  }

  List<Widget> _distance(TripStats s) {
    if (s.miles == null && s.drives.isEmpty) return const [];
    return [
      if (s.miles != null)
        KV('Trip distance', '${s.miles!.toStringAsFixed(1)} mi',
            caption: s.milesFromOdometer
                ? 'from your odometer readings'
                : 'added up from logged drives'),
      if (s.milesFromOdometer && s.driveMiles > 0.05)
        KV('Logged by OBD', '${s.driveMiles.toStringAsFixed(1)} mi'),
      if (trip.startOdometer != null)
        KV(
            'Odometer',
            trip.endOdometer != null
                ? '${trip.startOdometer!.toStringAsFixed(0)} → '
                    '${trip.endOdometer!.toStringAsFixed(0)} mi'
                : 'from ${trip.startOdometer!.toStringAsFixed(0)} mi'),
    ];
  }

  List<Widget> _fuel(TripStats s) {
    if (s.fills.isEmpty && s.gallonsBurned <= 0.01) return const [];
    return [
      if (s.fills.isNotEmpty) ...[
        KV('Pumped',
            '${num1(s.fillGallons)} gal over ${s.fillCount} stop${s.fillCount == 1 ? '' : 's'}'),
        KV('Spent', money(s.fuelSpend), valueColour: Fw.amber),
        if (s.avgPricePerGallon != null)
          KV('Average price', '${money(s.avgPricePerGallon!)}/gal'),
        if (s.pumpMpg != null)
          KV('Pump MPG', '${mpg1(s.pumpMpg)} mpg',
              caption: 'trip miles ÷ gallons pumped'),
        if (s.costPerMile != null)
          KV('Fuel cost per mile', '${money(s.costPerMile!)}/mi'),
      ],
      if (s.gallonsBurned > 0.01) ...[
        KV('Burned (OBD)', '${s.gallonsBurned.toStringAsFixed(2)} gal'),
        if (s.driveMpg != null)
          KV('Measured MPG', '${mpg1(s.driveMpg)} mpg'),
      ],
    ];
  }

  List<Widget> _driving(TripStats s) {
    if (s.drives.isEmpty) return const [];
    return [
      KV('Drives', '${s.driveCount}'),
      KV('Time moving', duration(s.movingHours)),
      if (s.stoppedHours > 0.05) KV('Time stopped', duration(s.stoppedHours)),
      if (s.avgMovingMph != null)
        KV('Average speed', '${s.avgMovingMph!.toStringAsFixed(0)} mph'),
      if (s.longestDriveMiles > 0.05)
        KV('Longest leg', '${s.longestDriveMiles.toStringAsFixed(1)} mi'),
      if (s.bestDriveMpg != null)
        KV('Best leg', '${mpg1(s.bestDriveMpg)} mpg', valueColour: Fw.mint),
      if (s.minBattery != null && s.maxBattery != null)
        KV('Battery charge',
            '${s.minBattery!.toStringAsFixed(0)}–${s.maxBattery!.toStringAsFixed(0)}%'),
    ];
  }
}

// ---------------------------------------------------------------------------
// Past trips
// ---------------------------------------------------------------------------

/// Finished trips for the current vehicle. Empty when there are none.
List<Widget> tripLogSection(BuildContext context) {
  final store = Store.instance;
  final trips = store.finishedTrips
      .where((t) => t.vehicleId == store.currentVehicleId)
      .toList();
  if (trips.isEmpty) return const [];

  return [
    SectionHeader('Your trips',
        caption: '${trips.length} recorded'),
    for (var i = 0; i < trips.length; i++)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _TripLogTile(trip: trips[i]),
      ),
  ];
}

class _TripLogTile extends StatelessWidget {
  final TripLog trip;
  const _TripLogTile({required this.trip});

  @override
  Widget build(BuildContext context) {
    final s = Store.instance.tripStatsFor(trip);
    final mpg = s.pumpMpg ?? s.driveMpg;
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      onTap: () => showTripSummary(context, trip),
      child: Row(
        children: [
          const GlowIcon(Icons.route, colour: Fw.sky, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trip.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  '${fmtDate(trip.start)} · ${duration(s.elapsedHours)}'
                  '${s.miles == null ? '' : ' · ${s.miles!.toStringAsFixed(0)} mi'}',
                  style: Fw.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(s.fuelSpend), style: Fw.display(17, color: Fw.amber)),
              const SizedBox(height: 3),
              Text(mpg == null ? '–' : '${mpg1(mpg)} mpg',
                  style: const TextStyle(color: Fw.faint, fontSize: 11.5)),
            ],
          ),
        ],
      ),
    );
  }
}
