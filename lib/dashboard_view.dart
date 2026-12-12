import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'store.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// The instrument panel. One big number you can read at arm's length, then
/// everything else in descending order of how often it actually gets looked at.
class DashboardView extends StatefulWidget {
  final ValueChanged<int>? onGo;
  const DashboardView({super.key, this.onGo});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int _statSeed = DateTime.now().millisecondsSinceEpoch;

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final vehicle = store.currentVehicle;
    final fills = store.currentFillups;
    final stats = store.statsFor(vehicle.id);
    final trip = store.activeTrip;

    if (fills.isEmpty) {
      return EmptyState(
        icon: Icons.local_gas_station_outlined,
        title: 'Nothing to measure yet',
        body: 'Log your first fill-up and FuelWise starts working out your real '
            'MPG, what a mile costs you, and where your money goes.',
        action: GradientButton(
          label: 'Log a fill-up',
          icon: Icons.add,
          expand: false,
          onPressed: () => widget.onGo?.call(1),
        ),
      );
    }

    var i = 0;
    return ListView(
      padding: Fw.pagePad(context),
      children: [
        if (trip != null)
          Stagger(index: i++, child: _TripStrip(trip: trip, onGo: widget.onGo)),
        if (trip != null) const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _hero(context, vehicle, stats)),
        const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _tiles(context, stats)),
        const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _trend(context, stats)),
        const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _spend(context, fills)),
        const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _fact(context, vehicle, fills, stats)),
        const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _numbers(context, stats)),
      ],
    );
  }

  // ---- hero gauge -----------------------------------------------------------

  Widget _hero(BuildContext context, Vehicle v, VehicleStats s) {
    final avg = s.avgMpg;
    // Scale the dial to the car rather than to a fixed 60 — a hybrid at 48 and
    // a truck at 17 should both use most of the sweep.
    final ceiling = avg == null
        ? 60.0
        : math.max(20.0, (avg * 1.45 / 10).ceilToDouble() * 10);
    final range = (avg != null && v.tankGallons != null)
        ? avg * v.tankGallons!
        : null;

    return GlassCard(
      glow: Fw.teal,
      gradient: Fw.sheet,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        children: [
          Center(
            child: GaugeRing(
              value: avg,
              max: ceiling,
              caption: 'average mpg',
              size: 244,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _mini(
                  'Last tank',
                  mpg1(s.lastMpg),
                  'mpg',
                  trend: _trendPill(s),
                ),
              ),
              Container(width: 1, height: 38, color: Fw.hairline),
              Expanded(
                child: _mini(
                  'Range on a tank',
                  range == null ? '–' : range.toStringAsFixed(0),
                  'mi',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String label, String value, String unit, {Widget? trend}) =>
      Column(
        children: [
          Text(label.toUpperCase(), style: Fw.label),
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: Fw.display(21)),
              const SizedBox(width: 3),
              Text(unit, style: const TextStyle(color: Fw.faint, fontSize: 11)),
              if (trend != null) ...[const SizedBox(width: 7), trend],
            ],
          ),
        ],
      );

  /// Last tank against the running average — the number people actually argue
  /// with themselves about at the pump.
  Widget? _trendPill(VehicleStats s) {
    final last = s.lastMpg, avg = s.avgMpg;
    if (last == null || avg == null || avg <= 0 || s.mpgSeries.length < 2) {
      return null;
    }
    final pct = (last - avg) / avg * 100;
    if (pct.abs() < 1) return null;
    final up = pct > 0;
    return FwPill(
      '${up ? '+' : ''}${pct.toStringAsFixed(0)}%',
      colour: up ? Fw.mint : Fw.amber,
      icon: up ? Icons.trending_up : Icons.trending_down,
    );
  }

  // ---- stat tiles -----------------------------------------------------------

  Widget _tiles(BuildContext context, VehicleStats s) {
    return Column(
      children: [
        Row(children: [
          Expanded(
            child: StatTile(
              label: 'Cost / mile',
              value: s.costPerMile,
              format: (v) => '\$${v.toStringAsFixed(2)}',
              icon: Icons.attach_money,
              colour: Fw.amber,
            ),
          ),
          const SizedBox(width: Fw.gap),
          Expanded(
            child: StatTile(
              label: 'Avg price',
              value: s.avgPricePerGallon,
              format: (v) => '\$${v.toStringAsFixed(2)}',
              unit: '/gal',
              icon: Icons.local_offer_outlined,
              colour: Fw.amber,
            ),
          ),
        ]),
        const SizedBox(height: Fw.gap),
        Row(children: [
          Expanded(
            child: StatTile(
              label: 'Total spent',
              value: s.totalSpent,
              format: (v) => '\$${v.toStringAsFixed(0)}',
              icon: Icons.account_balance_wallet_outlined,
              colour: Fw.mint,
            ),
          ),
          const SizedBox(width: Fw.gap),
          Expanded(
            child: StatTile(
              label: 'Distance',
              value: s.totalMiles,
              format: (v) => v.toStringAsFixed(0),
              unit: 'mi',
              icon: Icons.straighten,
              colour: Fw.mint,
            ),
          ),
        ]),
      ],
    );
  }

  // ---- trend ----------------------------------------------------------------

  Widget _trend(BuildContext context, VehicleStats s) {
    final series = s.mpgSeries;
    Widget? badge;
    if (series.length >= 2 && series.first > 0) {
      final pct = (series.last - series.first) / series.first * 100;
      final up = pct >= 0;
      badge = FwPill(
        '${up ? '+' : ''}${pct.toStringAsFixed(0)}% overall',
        colour: up ? Fw.mint : Fw.amber,
        icon: up ? Icons.north_east : Icons.south_east,
      );
    }

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
                child: Text('Efficiency trend', style: Fw.title)),
            if (badge != null) badge,
          ]),
          const SizedBox(height: 14),
          AreaChart(
            data: series,
            caption: series.length < 2
                ? null
                : 'mpg per full tank · oldest to newest',
          ),
        ],
      ),
    );
  }

  // ---- monthly spend --------------------------------------------------------

  Widget _spend(BuildContext context, List<FillUp> fills) {
    final months = _lastMonths(fills, 6);
    final peak = months.fold<double>(
        0, (m, e) => e.total > m ? e.total : m);
    final spent = months.fold<double>(0, (m, e) => m + e.total);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('Fuel spending', style: Fw.title)),
            Text('${money(spent)} / 6 mo',
                style: const TextStyle(
                    color: Fw.dim, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 112,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < months.length; i++)
                  Expanded(
                    child: _bar(
                      months[i],
                      peak <= 0 ? 0 : months[i].total / peak,
                      i == months.length - 1,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(_Month m, double frac, bool current) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(m.total <= 0 ? '' : money(m.total).replaceAll('.00', ''),
              style: TextStyle(
                  color: current ? Fw.mint : Fw.faint,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: frac),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, f, _) => Container(
              height: math.max(4, 68 * f),
              decoration: BoxDecoration(
                gradient: current
                    ? Fw.accent
                    : LinearGradient(colors: [
                        Fw.teal.withValues(alpha: 0.45),
                        Fw.sky.withValues(alpha: 0.30),
                      ]),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(m.label,
              style: TextStyle(
                  color: current ? Fw.text : Fw.faint,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  List<_Month> _lastMonths(List<FillUp> fills, int count) {
    final now = DateTime.now();
    final out = <_Month>[];
    for (var k = count - 1; k >= 0; k--) {
      final m = DateTime(now.year, now.month - k);
      final total = fills
          .where((f) => f.date.year == m.year && f.date.month == m.month)
          .fold<double>(0, (sum, f) => sum + f.cost);
      out.add(_Month(_monthLabel(m), total));
    }
    return out;
  }

  static String _monthLabel(DateTime d) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ][d.month - 1];

  // ---- fun fact -------------------------------------------------------------

  Widget _fact(BuildContext context, Vehicle vehicle, List<FillUp> fills,
      VehicleStats s) {
    final facts = _funFacts(vehicle, fills, s);
    final fact = facts.isEmpty
        ? 'Keep logging — the odd stats show up as your history grows.'
        : facts[math.Random(_statSeed).nextInt(facts.length)];

    return GlassCard(
      glow: Fw.violet,
      border: Fw.violet.withValues(alpha: 0.25),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Fw.violet.withValues(alpha: 0.16),
          Fw.violet.withValues(alpha: 0.04),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GlowIcon(Icons.auto_awesome, colour: Fw.violet),
          const SizedBox(width: 14),
          Expanded(
            child: Text(fact,
                style: const TextStyle(
                    color: Fw.text, fontSize: 14.5, height: 1.4)),
          ),
          IconButton(
            tooltip: 'Another one',
            onPressed: () => setState(
                () => _statSeed = DateTime.now().microsecondsSinceEpoch),
            icon: const Icon(Icons.refresh, color: Fw.violet, size: 20),
          ),
        ],
      ),
    );
  }

  List<String> _funFacts(Vehicle v, List<FillUp> fills, VehicleStats s) {
    final facts = <String>[];
    final tank = v.tankGallons;

    if (s.totalGallonsAll > 0) {
      facts.add(
          "You've pumped ${s.totalGallonsAll.toStringAsFixed(0)} gallons into ${v.name}.");
      if (tank != null && tank > 0) {
        facts.add(
            'That fuel is about ${(s.totalGallonsAll / tank).toStringAsFixed(0)} full tanks.');
      }
    }
    if (s.totalMiles > 0) {
      facts.add(
          'Total distance logged: ${s.totalMiles.toStringAsFixed(0)} miles.');
      final aroundEarth = s.totalMiles / 24901.0 * 100;
      if (aroundEarth >= 1) {
        facts.add(
            "That's ${aroundEarth.toStringAsFixed(1)}% of the way around the Earth.");
      }
    }
    if (s.avgMpg != null && tank != null && tank > 0) {
      facts.add(
          'At ${mpg1(s.avgMpg)} mpg, a full tank takes you about ${(s.avgMpg! * tank).toStringAsFixed(0)} miles.');
    }
    if (s.costPerMile != null) {
      facts.add(
          'A 100-mile trip costs you roughly ${money(s.costPerMile! * 100)} in fuel.');
    }
    if (s.avgPricePerGallon != null) {
      facts.add(
          "You've averaged ${money(s.avgPricePerGallon!)} per gallon so far.");
    }
    if (s.mpgSeries.isNotEmpty) {
      final best = s.mpgSeries.reduce(math.max);
      final worst = s.mpgSeries.reduce(math.min);
      facts.add('Your best tank hit ${best.toStringAsFixed(1)} mpg.');
      if (s.mpgSeries.length > 1) {
        facts.add('Thirstiest tank: ${worst.toStringAsFixed(1)} mpg.');
      }
    }
    if (fills.length >= 2) {
      final prices = fills.map((f) => f.pricePerGallon).toList();
      facts.add(
          'Cheapest gas you found: ${money(prices.reduce(math.min))}/gal. Priciest: ${money(prices.reduce(math.max))}/gal.');
    }
    if (fills.length >= 2 && s.totalSpent > 0) {
      final dates = fills.map((f) => f.date).toList()..sort();
      final days = dates.last.difference(dates.first).inDays;
      if (days >= 20) {
        facts.add(
            'You spend about ${money(s.totalSpent / (days / 30.0))} a month on fuel.');
      }
    }
    return facts;
  }

  // ---- quick numbers --------------------------------------------------------

  Widget _numbers(BuildContext context, VehicleStats s) => GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Quick numbers', style: Fw.title),
            const SizedBox(height: 8),
            KV('Total distance', '${s.totalMiles.toStringAsFixed(0)} mi'),
            KV('Total fuel', '${s.totalGallonsAll.toStringAsFixed(1)} gal'),
            KV('Average price',
                s.avgPricePerGallon == null
                    ? '–'
                    : '${money(s.avgPricePerGallon!)}/gal'),
            KV('Fill-ups logged', '${s.count}'),
          ],
        ),
      );
}

class _Month {
  final String label;
  final double total;
  const _Month(this.label, this.total);
}

/// Live trip banner — only on screen while Trip mode is recording.
class _TripStrip extends StatelessWidget {
  final TripLog trip;
  final ValueChanged<int>? onGo;
  const _TripStrip({required this.trip, this.onGo});

  @override
  Widget build(BuildContext context) {
    final s = Store.instance.tripStatsFor(trip);
    return GlassCard(
      onTap: () => onGo?.call(2),
      glow: Fw.mint,
      border: Fw.mint.withValues(alpha: 0.3),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Fw.mint.withValues(alpha: 0.18),
          Fw.sky.withValues(alpha: 0.05),
        ],
      ),
      child: Row(
        children: [
          const GlowIcon(Icons.route, colour: Fw.mint),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trip.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Fw.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  '${duration(s.elapsedHours)} · '
                  '${s.miles == null ? '0' : s.miles!.toStringAsFixed(0)} mi · '
                  '${money(s.fuelSpend)}',
                  style: Fw.small,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Fw.dim),
        ],
      ),
    );
  }
}
