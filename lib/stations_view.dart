import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'models.dart';
import 'store.dart';
import 'google_service.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

class _StationStat {
  final String name;
  int visits = 0;
  double sumPrice = 0;
  double totalSpent = 0;
  double minPrice = double.infinity;
  double maxPrice = 0;
  double lastPrice = 0;
  DateTime? lastDate;

  _StationStat(this.name);
  double get avgPrice => visits > 0 ? sumPrice / visits : 0;
}

/// Where the fuel comes from: live prices around you, and a ranking of the
/// stations you actually use, by what you actually paid.
class StationsView extends StatefulWidget {
  const StationsView({super.key});

  @override
  State<StationsView> createState() => _StationsViewState();
}

class _StationsViewState extends State<StationsView> {
  final _place = TextEditingController();
  List<GasStation>? _gas;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _place.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loc = await RouteService.instance.geocode(q);
      final stations = await RouteService.instance.gasNear(loc.lat, loc.lon);
      if (!mounted) return;
      setState(() {
        _gas = stations;
        _loading = false;
        _error =
            stations.isEmpty ? 'No stations reporting prices near there.' : null;
      });
    } on RouteException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Something went wrong.';
        _loading = false;
      });
    }
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() {
          _error = 'Turn on location services to use this.';
          _loading = false;
        });
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        setState(() {
          _error = 'Location permission denied — type a place instead.';
          _loading = false;
        });
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final stations =
          await RouteService.instance.gasNear(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _gas = stations;
        _loading = false;
        _error =
            stations.isEmpty ? 'No stations reporting prices near you.' : null;
      });
    } on RouteException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not get your location.';
        _loading = false;
      });
    }
  }

  List<_StationStat> _aggregate(List<FillUp> fills) {
    final map = <String, _StationStat>{};
    for (final f in fills) {
      final name = f.station?.trim();
      if (name == null || name.isEmpty) continue;
      final s = map.putIfAbsent(name, () => _StationStat(name));
      s.visits++;
      s.sumPrice += f.pricePerGallon;
      s.totalSpent += f.cost;
      s.minPrice = f.pricePerGallon < s.minPrice ? f.pricePerGallon : s.minPrice;
      s.maxPrice = f.pricePerGallon > s.maxPrice ? f.pricePerGallon : s.maxPrice;
      if (s.lastDate == null || f.date.isAfter(s.lastDate!)) {
        s.lastDate = f.date;
        s.lastPrice = f.pricePerGallon;
      }
    }
    return map.values.toList()
      ..sort((a, b) => a.avgPrice.compareTo(b.avgPrice));
  }

  @override
  Widget build(BuildContext context) {
    final logged = _aggregate(Store.instance.fillups);
    var i = 0;
    return ListView(
      padding: Fw.pagePad(context),
      children: [
        Stagger(index: i++, child: _liveCard(context)),
        const SectionHeader('Your stations',
            caption: 'Ranked by the price you actually paid'),
        if (logged.isEmpty)
          GlassCard(
            child: Row(children: [
              const GlowIcon(Icons.storefront_outlined, colour: Fw.dim),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Add a station name when you log a fill-up and your '
                  'stations get ranked here.',
                  style: Fw.body,
                ),
              ),
            ]),
          )
        else
          for (var k = 0; k < logged.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _loggedCard(context, logged[k], k,
                  best: k == 0 && logged.length > 1),
            ),
      ],
    );
  }

  // ---- live prices ----------------------------------------------------------

  Widget _liveCard(BuildContext context) {
    final connected = RouteService.instance.connected;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const GlowIcon(Icons.local_gas_station, colour: Fw.amber),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Live gas prices', style: Fw.title),
                  SizedBox(height: 2),
                  Text('Current pump prices around a place', style: Fw.small),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 16),
          if (!connected)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Fw.amber.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Fw.amber.withValues(alpha: 0.22)),
              ),
              child: Row(children: [
                const Icon(Icons.key_outlined, size: 18, color: Fw.amber),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Add a Google Maps key under the … menu to see current '
                    'gas prices near any place.',
                    style: Fw.body,
                  ),
                ),
              ]),
            )
          else ...[
            TextField(
              controller: _place,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                labelText: 'City, ZIP, or area',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: GradientButton(
                  label: 'Find prices',
                  icon: Icons.search,
                  busy: _loading,
                  gradient: Fw.warm,
                  onPressed: _loading ? null : _search,
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'Use my location',
                onPressed: _loading ? null : _useMyLocation,
                icon: const Icon(Icons.my_location),
                style: IconButton.styleFrom(
                  backgroundColor: Fw.glass,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Fw.radiusSm),
                      side: const BorderSide(color: Fw.hairline)),
                  minimumSize: const Size(50, 50),
                ),
              ),
            ]),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.info_outline, size: 15, color: Fw.amber),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(_error!,
                      style: const TextStyle(color: Fw.amber, fontSize: 12.5)),
                ),
              ]),
            ],
            if (_gas != null && _gas!.isNotEmpty) ...[
              const SizedBox(height: 16),
              for (var i = 0; i < _gas!.length; i++)
                _gasTile(context, _gas![i],
                    cheapest: i == 0 && _gas![i].regular != null),
            ],
          ],
        ],
      ),
    );
  }

  Widget _gasTile(BuildContext context, GasStation s, {bool cheapest = false}) {
    final others = s.prices.entries
        .where((e) => e.value != s.regular)
        .map((e) => '${_fuelLabel(e.key)} ${money(e.value)}')
        .take(3)
        .join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cheapest ? Fw.mint.withValues(alpha: 0.10) : Fw.glass,
        border: Border.all(
            color: cheapest ? Fw.mint.withValues(alpha: 0.32) : Fw.hairline),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(s.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14.5)),
                  ),
                  if (cheapest) ...[
                    const SizedBox(width: 8),
                    const FwPill('Cheapest', colour: Fw.mint, solid: true),
                  ],
                ]),
                if (s.address.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(s.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Fw.small),
                ],
                if (others.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(others, style: Fw.small),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(s.regular != null ? money(s.regular!) : '—',
                  style: Fw.display(21,
                      color: cheapest ? Fw.mint : Fw.text)),
              const SizedBox(height: 2),
              Text(s.regular != null ? 'regular' : 'no price',
                  style: const TextStyle(color: Fw.faint, fontSize: 10.5)),
            ],
          ),
        ],
      ),
    );
  }

  String _fuelLabel(String type) {
    switch (type) {
      case 'MIDGRADE':
        return 'Mid';
      case 'PREMIUM':
        return 'Prem';
      case 'DIESEL':
        return 'Diesel';
      default:
        return type
            .toLowerCase()
            .replaceAll('_', ' ')
            .replaceFirst('regular unleaded', 'Reg');
    }
  }

  // ---- your stations --------------------------------------------------------

  Widget _loggedCard(BuildContext context, _StationStat s, int rank,
      {bool best = false}) {
    return GlassCard(
      radius: 22,
      glow: best ? Fw.mint : null,
      border: best ? Fw.mint.withValues(alpha: 0.3) : null,
      gradient: best
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Fw.mint.withValues(alpha: 0.14),
                Fw.mint.withValues(alpha: 0.03),
              ],
            )
          : null,
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: best ? Fw.mint.withValues(alpha: 0.2) : Fw.glass,
              shape: BoxShape.circle,
              border: Border.all(
                  color: best
                      ? Fw.mint.withValues(alpha: 0.4)
                      : Fw.hairline),
            ),
            child: Text('${rank + 1}',
                style: Fw.display(14, color: best ? Fw.mint : Fw.dim)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(s.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  if (best) ...[
                    const SizedBox(width: 8),
                    const FwPill('Best value', colour: Fw.mint),
                  ],
                ]),
                const SizedBox(height: 5),
                Text(
                  '${s.visits} visit${s.visits == 1 ? '' : 's'} · last '
                  '${money(s.lastPrice)} · ${money(s.totalSpent)} total',
                  style: Fw.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(s.avgPrice),
                  style: Fw.display(20, color: best ? Fw.mint : Fw.amber)),
              const SizedBox(height: 2),
              const Text('avg/gal',
                  style: TextStyle(color: Fw.faint, fontSize: 10.5)),
            ],
          ),
        ],
      ),
    );
  }
}
