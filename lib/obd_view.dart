import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'obd_service.dart';
import 'drive_logger.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// The live link to the car. Everything on this screen is coming off the OBD
/// port in real time; nothing here is derived from the fuel log.
class ObdScreen extends StatefulWidget {
  const ObdScreen({super.key});

  @override
  State<ObdScreen> createState() => _ObdScreenState();
}

class _ObdScreenState extends State<ObdScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ObdService.instance.autoConnect();
      // Location powers drive-route logging; ask once when this screen opens.
      Geolocator.requestPermission();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ObdService.instance,
      builder: (context, _) {
        final obd = ObdService.instance;
        final live = obd.status == ObdStatus.connected;
        return Scaffold(
          backgroundColor: Fw.ink,
          body: AmbientBackground(
            tint: live ? Fw.mint : Fw.sky,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _header(context, live),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      children: [
                        if (live) ..._connected(context, obd)
                        else ..._disconnected(context, obd),
                        const SizedBox(height: Fw.gap),
                        _logCard(context, obd),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, bool live) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 16, 10),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('LIVE DATA', style: Fw.label),
                  const SizedBox(height: 3),
                  Text(live ? 'Connected' : 'Not connected',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Fw.text,
                          letterSpacing: -0.4)),
                ],
              ),
            ),
            FwPill(live ? 'OBD ON' : 'OFFLINE',
                colour: live ? Fw.mint : Fw.faint,
                icon: live ? Icons.bluetooth_connected : Icons.bluetooth),
          ],
        ),
      );

  // ---- not connected --------------------------------------------------------

  List<Widget> _disconnected(BuildContext context, ObdService obd) {
    final scanning = obd.status == ObdStatus.scanning;
    return [
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const GlowIcon(Icons.cable, colour: Fw.sky),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Find your dongle', style: Fw.title),
                    SizedBox(height: 2),
                    Text('Ignition on, dongle plugged in', style: Fw.small),
                  ],
                ),
              ),
            ]),
            if (obd.message != null) ...[
              const SizedBox(height: 14),
              Row(children: [
                const Icon(Icons.info_outline, size: 15, color: Fw.amber),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(obd.message!,
                      style: const TextStyle(color: Fw.amber, fontSize: 12.5)),
                ),
              ]),
            ],
            const SizedBox(height: 16),
            GradientButton(
              label: scanning ? 'Scanning…' : 'Scan for dongle',
              icon: Icons.bluetooth_searching,
              busy: scanning,
              gradient: const LinearGradient(colors: [Fw.cyan, Fw.sky]),
              onPressed: scanning ? null : () => obd.scan(),
            ),
          ],
        ),
      ),
      if (obd.found.isEmpty && !scanning) ...[
        const SizedBox(height: Fw.gap),
        Text('Nothing found yet — tap Scan with the dongle powered.',
            style: Fw.body),
      ],
      if (obd.found.isNotEmpty) const SectionHeader('Found nearby'),
      for (final r in obd.found)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              const GlowIcon(Icons.bluetooth, colour: Fw.sky, size: 40),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.device.platformName.isNotEmpty
                          ? r.device.platformName
                          : (r.advertisementData.advName.isNotEmpty
                              ? r.advertisementData.advName
                              : 'Unnamed device'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(r.device.remoteId.str, style: Fw.small),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => obd.connect(r.device),
                child: const Text('Connect'),
              ),
            ]),
          ),
        ),
      const SizedBox(height: Fw.gap),
      _beta(context),
    ];
  }

  // ---- connected ------------------------------------------------------------

  List<Widget> _connected(BuildContext context, ObdService obd) {
    final logger = DriveLogger.instance;
    return [
      // speed, front and centre
      GlassCard(
        glow: Fw.mint,
        gradient: Fw.sheet,
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
        child: Column(
          children: [
            Center(
              child: GaugeRing(
                value: obd.speedMph,
                max: 100,
                unit: 'mph',
                caption: 'speed',
                size: 220,
                format: (v) => v.toStringAsFixed(0),
              ),
            ),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: _mini(
                    'Instant',
                    obd.evMode
                        ? 'EV'
                        : (obd.instantMpg == null
                            ? '–'
                            : obd.instantMpg!.toStringAsFixed(1)),
                    obd.evMode ? '' : 'mpg',
                    colour: obd.evMode ? Fw.violet : Fw.mint),
              ),
              Container(width: 1, height: 36, color: Fw.hairline),
              Expanded(
                child: _mini('RPM', obd.rpm?.toString() ?? '–', ''),
              ),
            ]),
          ],
        ),
      ),
      const SizedBox(height: Fw.gap),
      Row(children: [
        Expanded(
          child: StatTile(
            label: 'Fuel level',
            value: obd.fuelLevelPct,
            format: (v) => v.toStringAsFixed(0),
            unit: '%',
            icon: Icons.local_gas_station_outlined,
            colour: Fw.amber,
          ),
        ),
        const SizedBox(width: Fw.gap),
        Expanded(
          child: StatTile(
            label: 'Battery',
            value: obd.batteryLifePct,
            format: (v) => v.toStringAsFixed(0),
            unit: '%',
            icon: Icons.battery_charging_full,
            colour: Fw.violet,
          ),
        ),
      ]),
      if (logger.logging) ...[
        const SizedBox(height: Fw.gap),
        ListenableBuilder(
          listenable: logger,
          builder: (context, _) => GlassCard(
            glow: Fw.mint,
            border: Fw.mint.withValues(alpha: 0.3),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(children: [
              const Icon(Icons.fiber_manual_record, color: Fw.mint, size: 13),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Logging this drive · ${logger.miles.toStringAsFixed(1)} mi'
                  '${logger.mpg != null ? ' · ${logger.mpg!.toStringAsFixed(1)} mpg' : ''}',
                  style: const TextStyle(
                      color: Fw.text, fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
        ),
      ],
      const SizedBox(height: Fw.gap),
      _healthCard(context, obd),
      const SizedBox(height: Fw.gap),
      OutlinedButton.icon(
        onPressed: () => obd.disconnect(),
        icon: const Icon(Icons.bluetooth_disabled, size: 19),
        label: const Text('Disconnect'),
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            foregroundColor: Fw.dim),
      ),
    ];
  }

  Widget _mini(String label, String value, String unit,
          {Color colour = Fw.text}) =>
      Column(
        children: [
          Text(label.toUpperCase(), style: Fw.label),
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: Fw.display(21, color: colour)),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(unit,
                    style: const TextStyle(color: Fw.faint, fontSize: 11)),
              ],
            ],
          ),
        ],
      );

  Widget _healthCard(BuildContext context, ObdService obd) {
    final clean = obd.dtcCodes.isEmpty;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            GlowIcon(Icons.health_and_safety_outlined,
                colour: clean ? Fw.teal : Fw.rose),
            const SizedBox(width: 14),
            const Expanded(child: Text('Health check', style: Fw.title)),
            TextButton(
                onPressed: () => obd.readDtcs(),
                child: const Text('Read codes')),
          ]),
          const SizedBox(height: 10),
          if (clean)
            Text('Tap "Read codes" to ask the car for stored trouble codes.',
                style: Fw.body)
          else
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final c in obd.dtcCodes)
                  FwPill(c, colour: Fw.rose, icon: Icons.warning_amber_rounded),
              ],
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => obd.probeBattery(),
            icon: const Icon(Icons.biotech_outlined, size: 18),
            label: const Text('Probe battery sensors'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                foregroundColor: Fw.dim),
          ),
          const SizedBox(height: 8),
          Text(
            'Reads candidate sensors into the diagnostics log below — share it '
            'and the real battery-health meter can be built from it.',
            style: Fw.small,
          ),
        ],
      ),
    );
  }

  Widget _beta(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Fw.violet.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Fw.violet.withValues(alpha: 0.22)),
        ),
        child: Row(children: [
          const Icon(Icons.science_outlined, color: Fw.violet, size: 19),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'Beta. If the dongle misbehaves, screenshot the diagnostics '
              'below and send it over.',
              style: Fw.small,
            ),
          ),
        ]),
      );

  Widget _logCard(BuildContext context, ObdService obd) => GlassCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: const Icon(Icons.terminal, color: Fw.dim),
            title: const Text('Diagnostics', style: Fw.title),
            subtitle: Text('${obd.log.length} lines', style: Fw.small),
            iconColor: Fw.dim,
            collapsedIconColor: Fw.dim,
            shape: const Border(),
            collapsedShape: const Border(),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              if (obd.log.isEmpty)
                Text('Nothing yet.', style: Fw.body)
              else
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 280),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Fw.hairline),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      obd.log.join('\n'),
                      style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          height: 1.5,
                          color: Fw.mint),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
