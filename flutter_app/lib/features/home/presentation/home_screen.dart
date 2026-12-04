import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/ble_uuids.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/ble_connection_state.dart';
import '../../connection/logic/connection_controller.dart';
import '../../connection/presentation/device_scan_sheet.dart';
import '../../controller/logic/motor_controller_notifier.dart';
import '../../controller/presentation/control_pad.dart';
import '../../controller/presentation/speed_slider.dart';
import '../../firmware/logic/ota_controller.dart';
import '../../firmware/presentation/ota_screen.dart';
import '../../sensors/logic/sensor_notifier.dart';
import '../../sensors/presentation/sensor_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      ref.read(motorControlProvider.notifier).stop();
      ref
          .read(connectionControllerProvider.notifier)
          .sendEmergencyStopOnBackground();
    } else if (state == AppLifecycleState.resumed) {
      ref.read(connectionControllerProvider.notifier).refreshDeviceInfo();
    }
  }

  @override
  Widget build(BuildContext context) {
    final conn = ref.watch(connectionControllerProvider);
    final devInfo = ref.watch(deviceInfoProvider);
    final motor = ref.watch(motorControlProvider);
    final sensorData = ref.watch(sensorNotifierProvider);
    final ota = ref.watch(otaControllerProvider);

    final motorNotifier = ref.read(motorControlProvider.notifier);
    final connNotifier = ref.read(connectionControllerProvider.notifier);

    final controlsEnabled = conn.isConnected && !ota.stage.isBusy;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ROBOT SAMPAH CONTROLLER'),
        actions: [
          IconButton(
            tooltip: 'Firmware OTA',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const OtaScreen()),
              );
            },
            icon: const Icon(Icons.system_update_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ConnectionHeaderCard(
                    conn: conn,
                    firmwareVersion: devInfo?.firmwareVersion,
                    robotCondition: _describeRobotCondition(
                      isConnected: conn.isConnected,
                      otaBusy: ota.stage.isBusy,
                      robotState: motor.robotReportedState,
                      speedPct: motor.speedPct,
                    ),
                    onConnectPressed: () => showDeviceScanSheet(context),
                    onDisconnectPressed: connNotifier.disconnect,
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Kendali Motor Roda',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                controlsEnabled
                                    ? 'Tahan tombol untuk bergerak'
                                    : 'Hubungkan BLE untuk mengendalikan',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ControlPad(
                            enabled: controlsEnabled,
                            activeDirection: motor.activeDirection,
                            onMove: motorNotifier.move,
                            onStop: motorNotifier.stop,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SpeedSliderCard(
                    enabled: controlsEnabled,
                    speedPct: motor.speedPct,
                    onChanged: motorNotifier.updateSpeed,
                  ),
                  const SizedBox(height: 18),
                  SensorSection(
                    isConnected: conn.isConnected,
                    data: sensorData,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const OtaScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.system_update_rounded, size: 18),
                    label: const Text('Pembaruan Firmware OTA'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _describeRobotCondition({
    required bool isConnected,
    required bool otaBusy,
    required String robotState,
    required int speedPct,
  }) {
    if (!isConnected) return 'Siaga · Menunggu koneksi BLE';
    if (otaBusy) return 'Pembaruan OTA aktif · Motor dikunci';
    if (robotState == 'STOP') return 'Motor berhenti · Kecepatan $speedPct%';
    return 'Bergerak ($robotState) · Kecepatan $speedPct%';
  }
}

class _ConnectionHeaderCard extends StatelessWidget {
  const _ConnectionHeaderCard({
    required this.conn,
    required this.firmwareVersion,
    required this.robotCondition,
    required this.onConnectPressed,
    required this.onDisconnectPressed,
  });

  final BleConnectionStateModel conn;
  final String? firmwareVersion;
  final String robotCondition;
  final VoidCallback onConnectPressed;
  final VoidCallback onDisconnectPressed;

  Color _dotColor(BleConnectionPhase phase) {
    switch (phase) {
      case BleConnectionPhase.connected:
        return AppColors.success;
      case BleConnectionPhase.scanning:
      case BleConnectionPhase.connecting:
        return AppColors.warning;
      case BleConnectionPhase.failed:
        return AppColors.danger;
      case BleConnectionPhase.disconnected:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = conn.phase == BleConnectionPhase.scanning ||
        conn.phase == BleConnectionPhase.connecting;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _dotColor(conn.phase),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    conn.phase.label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (conn.isConnected)
                  OutlinedButton(
                    onPressed: onDisconnectPressed,
                    child: const Text('Putuskan'),
                  )
                else
                  FilledButton(
                    onPressed: isBusy ? null : onConnectPressed,
                    child: Text(isBusy ? 'Menghubungkan...' : 'Scan & Hubungkan'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 10),
            Text(
              'Perangkat: ${conn.connectedDeviceName ?? BleConstants.targetDeviceName}'
              '${firmwareVersion != null ? ' · FW v$firmwareVersion' : ''}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              robotCondition,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            if (conn.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                conn.errorMessage!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.danger,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
