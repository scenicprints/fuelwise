import 'package:flutter/material.dart';

import 'location_service.dart';
import 'models.dart';
import 'store.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// The fuel log: every fill-up, newest first, grouped by month so a card can
/// carry just its own detail and the month carries the total.
class LogView extends StatelessWidget {
  const LogView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final fills = store.currentFillups;
    final stats = store.statsFor(store.currentVehicleId!);

    if (fills.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Your fuel log is empty',
        body: 'Tap the pump button and enter your odometer and gallons. From '
            'two full fills onward, FuelWise knows your real MPG.',
        action: GradientButton(
          label: 'Add first fill-up',
          icon: Icons.add,
          expand: false,
          onPressed: () => showFillUpSheet(context),
        ),
      );
    }

    // Group into calendar months, keeping the newest-first order.
    final groups = <String, List<FillUp>>{};
    for (final f in fills) {
      groups.putIfAbsent(_monthKey(f.date), () => []).add(f);
    }

    var i = 0;
    final children = <Widget>[];
    groups.forEach((month, items) {
      final total = items.fold<double>(0, (s, f) => s + f.cost);
      children.add(SectionHeader(
        month,
        trailing: Text(money(total),
            style: const TextStyle(
                color: Fw.amber, fontSize: 14, fontWeight: FontWeight.w800)),
      ));
      for (final f in items) {
        children.add(Stagger(
          index: i++,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _FillCard(fill: f, computed: stats.perFill[f.id]),
          ),
        ));
      }
    });

    return ListView(padding: Fw.pagePad(context), children: children);
  }

  static String _monthKey(DateTime d) {
    const m = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${m[d.month - 1]} ${d.year}';
  }
}

class _FillCard extends StatelessWidget {
  final FillUp fill;
  final FillComputed? computed;
  const _FillCard({required this.fill, required this.computed});

  @override
  Widget build(BuildContext context) {
    final mpg = computed?.mpg;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      radius: 22,
      onTap: () => showFillUpSheet(context, existing: fill),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _mpgBadge(mpg),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(fmtDate(fill.date),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15.5)),
                    ),
                    Text(money(fill.cost),
                        style: Fw.display(17, color: Fw.amber)),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${num1(fill.gallons)} gal · ${money(fill.pricePerGallon)}/gal'
                  ' · ${fill.odometer.toStringAsFixed(0)} mi',
                  style: Fw.small,
                ),
                if ((fill.station ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Row(children: [
                    const Icon(Icons.place_outlined, size: 12, color: Fw.faint),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(fill.station!.trim(),
                          overflow: TextOverflow.ellipsis, style: Fw.small),
                    ),
                  ]),
                ],
                if (fill.partial || fill.tripId != null || fill.hasLocation)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (fill.partial)
                          const FwPill('Partial', colour: Fw.amber),
                        if (fill.tripId != null)
                          const FwPill('On a trip',
                              colour: Fw.mint, icon: Icons.route),
                        if (fill.hasLocation)
                          const FwPill('Pinned',
                              colour: Fw.sky, icon: Icons.my_location),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mpgBadge(double? mpg) {
    final live = mpg != null;
    final text = mpg == null ? '—' : mpg.toStringAsFixed(1);
    return Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: live
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Fw.mint.withValues(alpha: 0.22),
                  Fw.sky.withValues(alpha: 0.12),
                ],
              )
            : null,
        color: live ? null : Fw.glass,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: live ? Fw.mint.withValues(alpha: 0.32) : Fw.hairline),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(text, style: Fw.display(18, color: live ? Fw.mint : Fw.faint)),
          const SizedBox(height: 2),
          Text('MPG',
              style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: live ? Fw.mint.withValues(alpha: 0.8) : Fw.faint)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit
// ---------------------------------------------------------------------------

/// Opens the add/edit sheet. Pass [existing] to edit.
Future<void> showFillUpSheet(BuildContext context, {FillUp? existing}) async {
  await fwSheet<void>(context, _FillForm(existing: existing));
}

class _FillForm extends StatefulWidget {
  final FillUp? existing;
  const _FillForm({this.existing});

  @override
  State<_FillForm> createState() => _FillFormState();
}

class _FillFormState extends State<_FillForm> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _date;
  late TextEditingController _odo;
  late TextEditingController _gal;
  late TextEditingController _price;
  late TextEditingController _station;
  bool _partial = false;

  // location capture
  double? _lat, _lon, _acc;
  bool _locating = false;
  String? _locError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _date = e?.date ?? DateTime.now();
    _odo = TextEditingController(text: e != null ? _trim(e.odometer) : '');
    _gal = TextEditingController(text: e != null ? _trim(e.gallons) : '');
    _price =
        TextEditingController(text: e != null ? _trim(e.pricePerGallon) : '');
    _station = TextEditingController(text: e?.station ?? '');
    _partial = e?.partial ?? false;
    _lat = e?.lat;
    _lon = e?.lon;
    _acc = e?.locAccuracy;
    for (final c in [_gal, _price]) {
      c.addListener(() => setState(() {}));
    }
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    for (final c in [_odo, _gal, _price, _station]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', ''));

  double get _total => (_parse(_gal.text) ?? 0) * (_parse(_price.text) ?? 0);

  Future<void> _grabLocation() async {
    setState(() {
      _locating = true;
      _locError = null;
    });
    final spot = await grabSpot();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (spot.ok) {
        _lat = spot.lat;
        _lon = spot.lon;
        _acc = spot.accuracy;
      } else {
        _locError = spot.error;
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = Store.instance;
    final e = widget.existing;
    final f = FillUp(
      id: e?.id ?? store.newId(),
      vehicleId: e?.vehicleId ?? store.currentVehicleId!,
      date: _date,
      odometer: _parse(_odo.text)!,
      gallons: _parse(_gal.text)!,
      pricePerGallon: _parse(_price.text)!,
      station: _station.text.trim().isEmpty ? null : _station.text.trim(),
      partial: _partial,
      tripId: e?.tripId,
      lat: _lat,
      lon: _lon,
      locAccuracy: _acc,
    );
    if (e == null) {
      store.addFillUp(f);
    } else {
      store.updateFillUp(f);
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await fwConfirm(
      context,
      title: 'Delete this fill-up?',
      body: 'It comes out of your log, your MPG maths and your spending.',
      confirm: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    Store.instance.deleteFillUp(widget.existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final editing = widget.existing != null;
    final onTrip = Store.instance.tripModeOn && !editing;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + mq.viewInsets.bottom),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const GlowIcon(Icons.local_gas_station),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(editing ? 'Edit fill-up' : 'New fill-up',
                          style: Theme.of(context).textTheme.titleLarge),
                      if (onTrip)
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Text('Also counts toward your trip',
                              style: TextStyle(
                                  color: Fw.mint,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // running total, the number you can check against the pump
            GlassCard(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              gradient: Fw.sheet,
              child: Row(
                children: [
                  const Expanded(child: Text('Pump total', style: Fw.label)),
                  Text(money(_total),
                      style: Fw.display(30, color: Fw.amber)),
                ],
              ),
            ),
            const SizedBox(height: 18),

            _dateField(context),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: _num(_odo, 'Odometer', 'mi', icon: Icons.straighten)),
              const SizedBox(width: 12),
              Expanded(
                  child: _num(_gal, 'Gallons', 'gal',
                      icon: Icons.water_drop_outlined)),
            ]),
            const SizedBox(height: 12),
            _num(_price, 'Price per gallon', '/gal',
                icon: Icons.attach_money),
            const SizedBox(height: 12),
            TextFormField(
              controller: _station,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Station (optional)',
                hintText: 'e.g. Costco — Modesto',
                prefixIcon: Icon(Icons.storefront_outlined, size: 20),
              ),
            ),
            _recentStations(),
            const SizedBox(height: 16),

            _locationBlock(context),
            const SizedBox(height: 14),

            GlassCard(
              padding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
              radius: 18,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _partial,
                onChanged: (v) => setState(() => _partial = v),
                title: const Text('Partial fill',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    "Didn't fill the tank — its gallons roll into the next "
                    'full fill instead of faking an MPG',
                    style: Fw.small),
              ),
            ),
            const SizedBox(height: 22),

            GradientButton(
              label: editing ? 'Save changes' : 'Add fill-up',
              icon: Icons.check,
              onPressed: _save,
            ),
            if (editing) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline, size: 19),
                label: const Text('Delete fill-up'),
                style: TextButton.styleFrom(foregroundColor: Fw.rose),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---- pieces ---------------------------------------------------------------

  Widget _dateField(BuildContext context) => InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(Fw.radiusSm),
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Date',
            prefixIcon: Icon(Icons.event, size: 20),
          ),
          child: Text(fmtDate(_date),
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: Fw.text)),
        ),
      );

  Widget _num(TextEditingController c, String label, String suffix,
      {IconData? icon, String? prefix}) {
    return TextFormField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(
          fontSize: 17, fontWeight: FontWeight.w700, color: Fw.text),
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        prefixText: prefix,
        prefixIcon: icon == null ? null : Icon(icon, size: 20),
      ),
      validator: (v) {
        final n = _parse(v ?? '');
        if (n == null) return 'Enter a number';
        if (n <= 0) return 'Must be > 0';
        return null;
      },
    );
  }

  /// Tap a station you've used before rather than typing it again.
  Widget _recentStations() {
    final known = Store.instance.knownStations;
    if (known.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 32,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: known.length > 8 ? 8 : known.length,
          separatorBuilder: (_, __) => const SizedBox(width: 7),
          itemBuilder: (context, i) => InkWell(
            borderRadius: BorderRadius.circular(100),
            onTap: () => setState(() => _station.text = known[i]),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: Fw.glass,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: Fw.hairline),
              ),
              child: Text(known[i],
                  style: const TextStyle(color: Fw.dim, fontSize: 12.5)),
            ),
          ),
        ),
      ),
    );
  }

  /// Grab my location. Collected now; the map that reads it comes later.
  Widget _locationBlock(BuildContext context) {
    final pinned = _lat != null && _lon != null;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      radius: 20,
      border: pinned ? Fw.sky.withValues(alpha: 0.3) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(pinned ? Icons.place : Icons.place_outlined,
                  size: 17, color: pinned ? Fw.sky : Fw.dim),
              const SizedBox(width: 8),
              const Expanded(child: Text('WHERE', style: Fw.label)),
              if (pinned)
                IconButton(
                  tooltip: 'Remove location',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _lat = null;
                    _lon = null;
                    _acc = null;
                    _locError = null;
                  }),
                  icon: const Icon(Icons.close, size: 18, color: Fw.faint),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (pinned) ...[
            Text(fmtCoords(_lat!, _lon!),
                style: Fw.display(17, color: Fw.sky)),
            const SizedBox(height: 5),
            Text(
              _acc == null
                  ? 'Saved with this fill-up.'
                  : 'Accurate to about ${_acc!.toStringAsFixed(0)} m.',
              style: Fw.small,
            ),
          ] else ...[
            Text(
              'Pin where you filled up. FuelWise just stores it for now — the '
              'map of your stations is next.',
              style: Fw.body,
            ),
            const SizedBox(height: 12),
            GradientButton(
              label: _locating ? 'Getting a fix…' : 'Grab my location',
              icon: Icons.my_location,
              busy: _locating,
              expand: false,
              gradient: const LinearGradient(colors: [Fw.cyan, Fw.sky]),
              onPressed: _locating ? null : _grabLocation,
            ),
            if (_locError != null) ...[
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.info_outline, size: 15, color: Fw.amber),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(_locError!,
                      style: const TextStyle(color: Fw.amber, fontSize: 12.5)),
                ),
              ]),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }
}
