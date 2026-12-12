import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'roost_sync.dart';
import 'store.dart';
import 'models.dart';
import 'log_view.dart';
import 'dashboard_view.dart';
import 'trips_view.dart';
import 'trip_mode.dart';
import 'stations_view.dart';
import 'drives_view.dart';
import 'settings_view.dart';
import 'obd_view.dart';
import 'obd_service.dart';
import 'github_sync.dart';
import 'google_service.dart';
import 'update_checker.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars — the ambient background is
  // the point, and a grey system bar cutting across it isn't.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await Store.instance.load();
  await SyncState.instance.init();
  await RoostSync.instance.init();
  await RouteService.instance.init();
  runApp(const FuelWiseApp());
}

class FuelWiseApp extends StatelessWidget {
  const FuelWiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FuelWise',
      debugShowCheckedModeBanner: false,
      theme: Fw.theme(),
      darkTheme: Fw.theme(),
      themeMode: ThemeMode.dark,
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  bool _checkedUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_checkedUpdate) {
        _checkedUpdate = true;
        autoCheck(context);
      }
      ObdService.instance.autoConnect();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ObdService.instance.autoConnect();
    }
  }

  void _go(int i) {
    if (i != _index) setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final onTrip = store.tripModeOn;
          return Scaffold(
            extendBody: true,
            backgroundColor: Fw.ink,
            body: AmbientBackground(
              tint: onTrip ? Fw.mint : Fw.teal,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _TopBar(index: _index, onGo: _go),
                    Expanded(
                      // Fresh (non-const) instances each build so every tab
                      // rebuilds when the Store changes.
                      child: IndexedStack(
                        index: _index,
                        children: [
                          DashboardView(onGo: _go),
                          LogView(),
                          TripsView(),
                          StationsView(),
                          DrivesView(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            floatingActionButton: _index == 0 || _index == 1
                ? _FuelFab(onTap: () => showFillUpSheet(context))
                : null,
            bottomNavigationBar: FwNavBar(
              index: _index,
              onTap: _go,
              items: [
                const FwNavItem(
                    Icons.speed_outlined, Icons.speed, 'Home'),
                const FwNavItem(Icons.local_gas_station_outlined,
                    Icons.local_gas_station, 'Log'),
                FwNavItem(Icons.route_outlined, Icons.route, 'Trips',
                    dot: onTrip),
                const FwNavItem(Icons.sell_outlined, Icons.sell, 'Gas'),
                const FwNavItem(
                    Icons.insights_outlined, Icons.insights, 'Drives'),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The gradient pump button. Deliberately the loudest thing on the screen —
/// logging a fill-up is the one action the whole app exists for.
class _FuelFab extends StatelessWidget {
  final VoidCallback onTap;
  const _FuelFab({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: Fw.glow(Fw.cyan, 1.4),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
                gradient: Fw.accent, shape: BoxShape.circle),
            child: InkWell(
              onTap: onTap,
              child: const SizedBox(
                width: 62,
                height: 62,
                child: Icon(Icons.local_gas_station,
                    color: Fw.ink, size: 27),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar
// ---------------------------------------------------------------------------

class _TopBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onGo;
  const _TopBar({required this.index, required this.onGo});

  static const _titles = [
    'Dashboard',
    'Fuel log',
    'Trips',
    'Stations',
    'Drives',
  ];

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_titles[index].toUpperCase(), style: Fw.label),
                const SizedBox(height: 5),
                const _VehicleSwitcher(),
              ],
            ),
          ),
          if (store.tripModeOn)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _LiveTripChip(onTap: () => onGo(2)),
            ),
          _ObdButton(),
          IconButton(
            tooltip: 'About & updates',
            icon: const Icon(Icons.more_horiz),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pulses while a trip is recording, so it is obvious from any tab.
class _LiveTripChip extends StatefulWidget {
  final VoidCallback onTap;
  const _LiveTripChip({required this.onTap});

  @override
  State<_LiveTripChip> createState() => _LiveTripChipState();
}

class _LiveTripChipState extends State<_LiveTripChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(100),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
        decoration: BoxDecoration(
          color: Fw.mint.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: Fw.mint.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: Tween<double>(begin: 0.35, end: 1).animate(_c),
              child: Container(
                width: 8,
                height: 8,
                decoration:
                    const BoxDecoration(color: Fw.mint, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 7),
            const Text('ON TRIP',
                style: TextStyle(
                    color: Fw.mint,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8)),
          ],
        ),
      ),
    );
  }
}

/// Bluetooth button that carries the dongle's state in its colour.
class _ObdButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ObdService.instance,
      builder: (context, _) {
        final s = ObdService.instance.status;
        final live = s == ObdStatus.connected;
        return IconButton(
          tooltip: live ? 'OBD connected' : 'Live data (OBD)',
          icon: Icon(
            live ? Icons.bluetooth_connected : Icons.bluetooth,
            color: live ? Fw.mint : Fw.dim,
          ),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ObdScreen()),
          ),
        );
      },
    );
  }
}

class _VehicleSwitcher extends StatelessWidget {
  const _VehicleSwitcher();

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return PopupMenuButton<String>(
      color: const Color(0xFF111A23),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == '__add__') {
          _addVehicleDialog(context);
        } else if (value == '__edit__') {
          _editVehicleDialog(context, store.currentVehicle);
        } else {
          store.selectVehicle(value);
        }
      },
      itemBuilder: (context) => [
        for (final v in store.vehicles)
          PopupMenuItem(
            value: v.id,
            child: Row(
              children: [
                Icon(
                  v.id == store.currentVehicleId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: v.id == store.currentVehicleId ? Fw.teal : Fw.faint,
                ),
                const SizedBox(width: 10),
                Text(v.name, style: const TextStyle(color: Fw.text)),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: '__edit__',
          child: Row(children: [
            Icon(Icons.tune, size: 18, color: Fw.dim),
            SizedBox(width: 10),
            Text('Edit this vehicle…', style: TextStyle(color: Fw.text)),
          ]),
        ),
        const PopupMenuItem(
          value: '__add__',
          child: Row(children: [
            Icon(Icons.add, size: 18, color: Fw.dim),
            SizedBox(width: 10),
            Text('Add vehicle…', style: TextStyle(color: Fw.text)),
          ]),
        ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              store.currentVehicle.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: Fw.text,
                  letterSpacing: -0.4),
            ),
          ),
          const Icon(Icons.expand_more, size: 20, color: Fw.dim),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Vehicle add / edit
// ---------------------------------------------------------------------------

Future<void> _addVehicleDialog(BuildContext context) async {
  final name = TextEditingController();
  final tank = TextEditingController();
  final formKey = GlobalKey<FormState>();

  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF111A23),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('Add vehicle'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Name', hintText: 'e.g. 2018 Civic'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: tank,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Tank size (optional)', suffixText: 'gal'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Fw.dim),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Store.instance.addVehicle(
              name: name.text.trim(),
              tankGallons: double.tryParse(tank.text.trim()),
            );
            Navigator.of(context).pop();
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

Future<void> _editVehicleDialog(BuildContext context, Vehicle v) async {
  final name = TextEditingController(text: v.name);
  final tank = TextEditingController(
      text: v.tankGallons != null ? v.tankGallons.toString() : '');
  final formKey = GlobalKey<FormState>();

  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF111A23),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('Edit vehicle'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (x) =>
                  (x == null || x.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: tank,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Tank size (optional)', suffixText: 'gal'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final ok = await fwConfirm(
              context,
              title: 'Delete vehicle?',
              body:
                  'Removes "${v.name}" along with its fill-ups, drives and trips.',
              confirm: 'Delete',
              destructive: true,
            );
            if (ok) {
              Store.instance.deleteVehicle(v.id);
              if (context.mounted) Navigator.of(context).pop();
            }
          },
          style: TextButton.styleFrom(foregroundColor: Fw.rose),
          child: const Text('Delete'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Fw.dim),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            v.name = name.text.trim();
            v.tankGallons = double.tryParse(tank.text.trim());
            Store.instance.updateVehicle(v);
            Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
