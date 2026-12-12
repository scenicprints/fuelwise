import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'store.dart';
import 'trip_mode.dart';
import 'google_service.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// Two jobs on one tab: recording the trip you're on (Trip mode), and costing
/// out the one you're thinking about (the planner).
class TripsView extends StatefulWidget {
  const TripsView({super.key});

  @override
  State<TripsView> createState() => _TripsViewState();
}

class _TripsViewState extends State<TripsView> {
  final _distance = TextEditingController();
  final _mpg = TextEditingController();
  final _price = TextEditingController();
  final _speed = TextEditingController(text: '60');
  final _tank = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();

  List<RouteOption>? _routes;
  bool _routeLoading = false;
  String? _routeError;

  @override
  void initState() {
    super.initState();
    _prefillFromVehicle();
    for (final c in [_distance, _mpg, _price, _speed, _tank, _from, _to]) {
      c.addListener(() => setState(() {}));
    }
  }

  void _prefillFromVehicle() {
    final store = Store.instance;
    final v = store.currentVehicle;
    final s = store.statsFor(v.id);
    _mpg.text = (s.avgMpg ?? 44).toStringAsFixed(0);
    _price.text = (s.avgPricePerGallon ?? 3.50).toStringAsFixed(2);
    if (v.tankGallons != null) _tank.text = v.tankGallons!.toStringAsFixed(1);
  }

  @override
  void dispose() {
    for (final c in [_distance, _mpg, _price, _speed, _tank, _from, _to]) {
      c.dispose();
    }
    super.dispose();
  }

  double _p(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '')) ?? 0;

  Trip _currentTrip({String label = 'Trip'}) => Trip(
        id: Store.instance.newId(),
        label: label,
        distance: _p(_distance),
        mpg: _p(_mpg),
        pricePerGallon: _p(_price),
        speedMph: _p(_speed),
        tankGallons: _tank.text.trim().isEmpty ? null : _p(_tank),
        createdAt: DateTime.now(),
      );

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final hasDistance = _p(_distance) > 0;
    final trip = _currentTrip();
    final saved = store.savedTrips;

    var i = 0;
    return ListView(
      padding: Fw.pagePad(context),
      children: [
        Stagger(index: i++, child: const TripModeCard()),
        ...tripLogSection(context),
        const SectionHeader('Plan ahead',
            caption: 'Costed with your own numbers'),
        Stagger(index: i++, child: _routeCard(context)),
        const SizedBox(height: Fw.gap),
        Stagger(index: i++, child: _plannerCard(context)),
        if (hasDistance) ...[
          const SizedBox(height: Fw.gap),
          _estimateCard(context, trip),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: GradientButton(
              label: 'Save estimate',
              icon: Icons.bookmark_add_outlined,
              expand: false,
              gradient: const LinearGradient(colors: [Fw.cyan, Fw.sky]),
              onPressed: () => _saveTrip(context),
            ),
          ),
        ],
        if (saved.isNotEmpty) ...[
          const SectionHeader('Saved estimates'),
          for (final t in saved)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _savedTile(context, t),
            ),
        ],
      ],
    );
  }

  // ---- route lookup ---------------------------------------------------------

  Widget _routeCard(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const GlowIcon(Icons.alt_route, colour: Fw.sky),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Look up a route', style: Fw.title),
                  SizedBox(height: 2),
                  Text('Free OpenStreetMap routing, no key needed',
                      style: Fw.small),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _PlaceField(
              controller: _from, label: 'From', icon: Icons.my_location),
          const SizedBox(height: 10),
          _PlaceField(
              controller: _to, label: 'To', icon: Icons.place_outlined),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: GradientButton(
                label: _routeLoading ? 'Finding routes…' : 'Find routes',
                icon: Icons.search,
                busy: _routeLoading,
                gradient: const LinearGradient(colors: [Fw.cyan, Fw.sky]),
                onPressed: _routeLoading ? null : _lookupRoute,
              ),
            ),
            if (_from.text.trim().isNotEmpty && _to.text.trim().isNotEmpty) ...[
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'Open in Google Maps',
                onPressed: _openInMaps,
                icon: const Icon(Icons.map_outlined),
                style: IconButton.styleFrom(
                  backgroundColor: Fw.glass,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Fw.radiusSm),
                      side: const BorderSide(color: Fw.hairline)),
                  minimumSize: const Size(50, 50),
                ),
              ),
            ],
          ]),
          if (_routeError != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.info_outline, size: 15, color: Fw.amber),
              const SizedBox(width: 7),
              Expanded(
                child: Text(_routeError!,
                    style: const TextStyle(color: Fw.amber, fontSize: 12.5)),
              ),
            ]),
          ],
          if (_routes != null && _routes!.isNotEmpty) ...[
            const SizedBox(height: 16),
            ..._routeResults(context),
          ],
        ],
      ),
    );
  }

  List<Widget> _routeResults(BuildContext context) {
    final routes = _routes!;
    final mpg = _p(_mpg), price = _p(_price);
    double fuelCost(RouteOption r) => mpg > 0 ? (r.miles / mpg) * price : 0;
    final fastest = routes.reduce((a, b) => a.minutes <= b.minutes ? a : b);
    final cheapest = routes.reduce((a, b) => a.miles <= b.miles ? a : b);

    return [
      for (final r in routes)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          decoration: BoxDecoration(
            color: Fw.glass,
            border: Border.all(color: Fw.hairline),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text('via ${r.summary}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                ),
                if (identical(r, fastest))
                  const FwPill('Fastest', colour: Fw.violet),
                if (identical(r, cheapest)) ...[
                  const SizedBox(width: 5),
                  const FwPill('Cheapest', colour: Fw.mint),
                ],
              ]),
              const SizedBox(height: 7),
              Text(
                '${r.miles.toStringAsFixed(0)} mi · ${duration(r.minutes / 60)} '
                '· about ${money(fuelCost(r))} of fuel',
                style: Fw.small,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    _distance.text = r.miles.toStringAsFixed(0);
                    setState(() {});
                  },
                  child: const Text('Use this distance'),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Future<void> _lookupRoute() async {
    final from = _from.text.trim(), to = _to.text.trim();
    if (from.isEmpty || to.isEmpty) {
      setState(() => _routeError = 'Enter both a start and a destination.');
      return;
    }
    setState(() {
      _routeLoading = true;
      _routeError = null;
    });
    try {
      final routes = await RouteService.instance.route(from, to);
      if (!mounted) return;
      setState(() {
        _routes = routes;
        _routeLoading = false;
      });
    } on RouteException catch (e) {
      if (!mounted) return;
      setState(() {
        _routeError = e.message;
        _routeLoading = false;
        _routes = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _routeError = 'Something went wrong.';
        _routeLoading = false;
      });
    }
  }

  Future<void> _openInMaps() async {
    final from = Uri.encodeComponent(_from.text.trim());
    final to = Uri.encodeComponent(_to.text.trim());
    final url = 'https://www.google.com/maps/dir/?api=1'
        '&origin=$from&destination=$to&travelmode=driving';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  // ---- planner --------------------------------------------------------------

  Widget _plannerCard(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const GlowIcon(Icons.calculate_outlined),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('What will it cost?', style: Fw.title),
                  SizedBox(height: 2),
                  Text('Pre-filled from your own log — change anything',
                      style: Fw.small),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _field(_distance, 'Trip distance', 'mi', icon: Icons.straighten),
          const SizedBox(height: 11),
          Row(children: [
            Expanded(
                child: _field(_mpg, 'Efficiency', 'mpg', icon: Icons.speed)),
            const SizedBox(width: 11),
            Expanded(
                child: _field(_price, 'Fuel price', '\$/gal',
                    icon: Icons.attach_money)),
          ]),
          const SizedBox(height: 11),
          Row(children: [
            Expanded(
                child: _field(_speed, 'Avg speed', 'mph',
                    icon: Icons.schedule)),
            const SizedBox(width: 11),
            Expanded(
                child: _field(_tank, 'Tank size', 'gal',
                    icon: Icons.local_gas_station_outlined)),
          ]),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String suffix,
      {IconData? icon}) {
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.w700, color: Fw.text),
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        prefixIcon: icon == null ? null : Icon(icon, size: 19),
      ),
    );
  }

  Widget _estimateCard(BuildContext context, Trip t) {
    Widget tile(String label, String value, String unit) => Expanded(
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
                        style: Fw.display(26)),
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

    return GlassCard(
      glow: Fw.cyan,
      gradient: Fw.sheet,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Text('ESTIMATE', style: Fw.label),
            const Spacer(),
            Text('${t.distance.toStringAsFixed(0)} mi',
                style: const TextStyle(
                    color: Fw.dim, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            tile('Fuel cost', money(t.fuelCost), ''),
            tile('Fuel needed', num1(t.gallons), 'gal'),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            tile('Drive time', duration(t.hours), ''),
            tile('Fuel stops', '${t.stops}',
                t.tankGallons == null ? '(set tank)' : ''),
          ]),
        ],
      ),
    );
  }

  Widget _savedTile(BuildContext context, Trip t) {
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      onTap: () => _loadTrip(t),
      child: Row(
        children: [
          const GlowIcon(Icons.bookmark_outline, colour: Fw.violet, size: 42),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  '${t.distance.toStringAsFixed(0)} mi · ${num1(t.gallons)} gal '
                  '· ${money(t.fuelCost)} · ${duration(t.hours)}',
                  style: Fw.small,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 20),
            color: Fw.faint,
            onPressed: () => Store.instance.deleteTrip(t.id),
          ),
        ],
      ),
    );
  }

  void _loadTrip(Trip t) {
    _distance.text = t.distance.toStringAsFixed(0);
    _mpg.text = t.mpg.toStringAsFixed(0);
    _price.text = t.pricePerGallon.toStringAsFixed(2);
    _speed.text = t.speedMph.toStringAsFixed(0);
    _tank.text = t.tankGallons?.toStringAsFixed(1) ?? '';
    setState(() {});
  }

  Future<void> _saveTrip(BuildContext context) async {
    final label =
        TextEditingController(text: '${_distance.text.trim()} mi trip');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF111A23),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Save estimate'),
        content: TextField(
          controller: label,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: Fw.dim),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, label.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      Store.instance.addTrip(_currentTrip(label: name));
    }
  }
}

/// A text field with Google Places autocomplete suggestions (when a key is set).
class _PlaceField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  const _PlaceField(
      {required this.controller, required this.label, required this.icon});

  @override
  State<_PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<_PlaceField> {
  List<String> _sug = const [];
  Timer? _debounce;

  void _onChanged(String v) {
    _debounce?.cancel();
    if (v.trim().length < 3 || !RouteService.instance.connected) {
      if (_sug.isNotEmpty) setState(() => _sug = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final s = await RouteService.instance.autocomplete(v);
      if (mounted) setState(() => _sug = s);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: widget.controller,
          onChanged: _onChanged,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon: Icon(widget.icon, size: 19),
          ),
        ),
        if (_sug.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: Fw.glass,
              border: Border.all(color: Fw.hairline),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final s in _sug.take(5))
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading:
                        const Icon(Icons.place_outlined, size: 17),
                    title: Text(s, style: const TextStyle(fontSize: 13)),
                    onTap: () {
                      widget.controller.text = s;
                      setState(() => _sug = const []);
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
