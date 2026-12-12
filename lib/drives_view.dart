import 'package:flutter/material.dart';

import 'models.dart';
import 'store.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// Drives logged automatically from the OBD dongle: the only place in the app
/// where the MPG is measured rather than worked out from the pump.
class DrivesView extends StatelessWidget {
  const DrivesView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final drives = store.currentDrives;
    final stats = store.driveStatsFor(store.currentVehicleId!);

    if (drives.isEmpty) {
      return const EmptyState(
        icon: Icons.bluetooth_searching,
        title: 'No drives logged yet',
        body: 'Plug in the OBD dongle and drive. FuelWise records each trip '
            'leg and works out what your car really does in town versus out '
            'on the highway.',
        colour: Fw.sky,
      );
    }

    var i = 0;
    return ListView(
      padding: Fw.pagePad,
      children: [
        Stagger(index: i++, child: _realMpg(context, stats)),
        if (stats.mpgSeries.length >= 2) ...[
          const SizedBox(height: Fw.gap),
          Stagger(index: i++, child: _trend(context, stats)),
        ],
        ..._regularSection(context, drives),
        const SectionHeader('Recent drives'),
        for (final d in drives)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _DriveCard(drive: d),
          ),
      ],
    );
  }

  Widget _realMpg(BuildContext context, DriveStats s) {
    return GlassCard(
      glow: Fw.sky,
      gradient: Fw.sheet,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('Your real MPG', style: Fw.title)),
            FwPill('${s.count} drive${s.count == 1 ? '' : 's'}',
                colour: Fw.dim),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            _big('City', s.cityMpg, Icons.location_city, Fw.teal),
            Container(width: 1, height: 46, color: Fw.hairline),
            _big('Highway', s.highwayMpg, Icons.straighten, Fw.violet),
          ]),
          const SizedBox(height: 22),
          SplitBar(
            a: s.cityMiles,
            b: s.highwayMiles,
            labelA: '${s.cityMiles.toStringAsFixed(0)} mi city',
            labelB: '${s.highwayMiles.toStringAsFixed(0)} mi highway',
          ),
          const SizedBox(height: 18),
          Row(children: [
            const Text('Overall', style: Fw.body),
            const Spacer(),
            Text(s.overallMpg == null ? '–' : '${mpg1(s.overallMpg)} mpg',
                style: Fw.display(18, color: Fw.mint)),
          ]),
        ],
      ),
    );
  }

  Widget _big(String label, double? mpg, IconData icon, Color colour) =>
      Expanded(
        child: Column(
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 13, color: colour),
              const SizedBox(width: 6),
              Text(label.toUpperCase(), style: Fw.label),
            ]),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                AnimatedCount(
                  value: mpg,
                  format: (v) => v.toStringAsFixed(1),
                  style: Fw.display(30, color: colour),
                ),
                const SizedBox(width: 4),
                Text('mpg',
                    style: const TextStyle(color: Fw.faint, fontSize: 11.5)),
              ],
            ),
          ],
        ),
      );

  Widget _trend(BuildContext context, DriveStats s) => GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('MPG per drive', style: Fw.title),
            const SizedBox(height: 14),
            AreaChart(
              data: s.mpgSeries,
              from: Fw.cyan,
              to: Fw.violet,
              caption: 'oldest to newest',
            ),
          ],
        ),
      );

  /// Drives that end in the same place, over and over — the raw material for
  /// route suggestions later on.
  List<Widget> _regularSection(BuildContext context, List<Drive> drives) {
    final groups = <String, List<Drive>>{};
    for (final d in drives) {
      if (d.endLat == null || d.endLon == null) continue;
      final key = '${(d.endLat! * 1000).round()}_${(d.endLon! * 1000).round()}';
      groups.putIfAbsent(key, () => []).add(d);
    }
    final regular = groups.values.where((g) => g.length >= 2).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    if (regular.isEmpty) return const [];

    return [
      const SectionHeader('Your regular drives',
          caption: 'Same destination, driven again and again'),
      for (final g in regular)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _regularCard(context, g),
        ),
    ];
  }

  Widget _regularCard(BuildContext context, List<Drive> g) {
    double mi = 0, gal = 0;
    for (final d in g) {
      mi += d.miles;
      gal += d.gallons;
    }
    final avgMi = mi / g.length;
    final mpg = gal > 0.01 ? mi / gal : null;
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Row(
        children: [
          const GlowIcon(Icons.repeat, colour: Fw.violet, size: 42),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Driven ${g.length}×',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text('about ${avgMi.toStringAsFixed(0)} mi each time',
                    style: Fw.small),
              ],
            ),
          ),
          Text(mpg == null ? 'EV ⚡' : '${mpg.toStringAsFixed(1)} mpg',
              style: Fw.display(16, color: Fw.violet)),
        ],
      ),
    );
  }
}

class _DriveCard extends StatelessWidget {
  final Drive drive;
  const _DriveCard({required this.drive});

  @override
  Widget build(BuildContext context) {
    final d = drive;
    final mpgText =
        d.mpg == null ? 'electric' : '${d.mpg!.toStringAsFixed(1)} mpg';
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      onTap: () => _showDriveDetail(context, d),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${fmtDate(d.start)} · ${fmtTime(d.start)}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              if (d.tripId != null) ...[
                const Icon(Icons.route, size: 15, color: Fw.mint),
                const SizedBox(width: 8),
              ],
              Text('${d.miles.toStringAsFixed(1)} mi',
                  style: Fw.display(17, color: Fw.sky)),
            ],
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Text(
                '${d.cityMiles.toStringAsFixed(0)} city · '
                '${d.highwayMiles.toStringAsFixed(0)} hwy · $mpgText',
                style: Fw.small,
              ),
            ),
            Text(duration(d.minutes / 60),
                style: const TextStyle(color: Fw.faint, fontSize: 12)),
          ]),
        ],
      ),
    );
  }
}

void _showDriveDetail(BuildContext context, Drive d) {
  fwSheet<void>(
    context,
    SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const GlowIcon(Icons.navigation_outlined, colour: Fw.sky),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fmtDate(d.start),
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 3),
                  Text(
                      '${fmtTime(d.start)} → ${fmtTime(d.end)}'
                      '${d.tripId != null ? ' · part of a trip' : ''}',
                      style: Fw.small),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 20),
          GlassCard(
            gradient: Fw.sheet,
            glow: Fw.sky,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Row(children: [
              _detailHero('Distance', d.miles.toStringAsFixed(1), 'mi'),
              _detailHero(
                  'Efficiency',
                  d.mpg == null ? 'EV' : d.mpg!.toStringAsFixed(1),
                  d.mpg == null ? '' : 'mpg'),
              _detailHero('Time', duration(d.minutes / 60), ''),
            ]),
          ),
          if (d.miles > 0.05) ...[
            const SizedBox(height: Fw.gap),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('How it split', style: Fw.title),
                  const SizedBox(height: 16),
                  SplitBar(
                    a: d.cityMiles,
                    b: d.highwayMiles,
                    labelA: '${d.cityMiles.toStringAsFixed(1)} mi city'
                        '${d.cityMpg == null ? '' : ' · ${mpg1(d.cityMpg)} mpg'}',
                    labelB: '${d.highwayMiles.toStringAsFixed(1)} mi hwy'
                        '${d.highwayMpg == null ? '' : ' · ${mpg1(d.highwayMpg)} mpg'}',
                  ),
                ],
              ),
            ),
          ],
          const SectionHeader('Detail'),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(children: [
              KV('Average speed', '${d.avgMph.toStringAsFixed(0)} mph'),
              KV('Fuel used', '${d.gallons.toStringAsFixed(2)} gal'),
              if (d.route.isNotEmpty)
                KV('Route recorded', '${d.route.length} GPS points'),
              if (d.minBattery != null && d.maxBattery != null)
                KV('Battery charge',
                    '${d.minBattery!.toStringAsFixed(0)}–${d.maxBattery!.toStringAsFixed(0)}%'),
            ]),
          ),
          const SizedBox(height: 22),
          GradientButton(
            label: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: () async {
              final ok = await fwConfirm(
                context,
                title: 'Delete this drive?',
                body: 'It comes out of your city and highway MPG, and out of '
                    'any trip it counted toward.',
                confirm: 'Delete',
                destructive: true,
              );
              if (ok) {
                Store.instance.deleteDrive(d.id);
                if (context.mounted) Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.delete_outline, size: 19),
            label: const Text('Delete drive'),
            style: TextButton.styleFrom(foregroundColor: Fw.rose),
          ),
        ],
      ),
    ),
  );
}

Widget _detailHero(String label, String value, String unit) => Expanded(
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
                    overflow: TextOverflow.ellipsis, style: Fw.display(22)),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(unit,
                    style: const TextStyle(color: Fw.faint, fontSize: 11)),
              ],
            ],
          ),
        ],
      ),
    );
