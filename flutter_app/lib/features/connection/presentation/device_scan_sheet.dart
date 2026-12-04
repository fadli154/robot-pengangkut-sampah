import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/ble_uuids.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/ble_connection_state.dart';
import '../logic/connection_controller.dart';

Future<void> showDeviceScanSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => const _DeviceScanSheet(),
  );
}

class _DeviceScanSheet extends ConsumerStatefulWidget {
  const _DeviceScanSheet();

  @override
  ConsumerState<_DeviceScanSheet> createState() => _DeviceScanSheetState();
}

class _DeviceScanSheetState extends ConsumerState<_DeviceScanSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(connectionControllerProvider.notifier).startScan();
    });
  }

  @override
  Widget build(BuildContext context) {
    final conn = ref.watch(connectionControllerProvider);
    final notifier = ref.read(connectionControllerProvider.notifier);
    final isScanning = conn.phase == BleConnectionPhase.scanning;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Cari Perangkat Robot',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (isScanning)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  TextButton(
                    onPressed: notifier.startScan,
                    child: const Text('Pindai Ulang'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Target perangkat: ${BleConstants.targetDeviceName}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            if (conn.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conn.errorMessage!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.danger,
                      ),
                    ),
                    if (conn.errorMessage!.contains('Pengaturan')) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          ref.read(permissionServiceProvider).openSettings();
                        },
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 32),
                        ),
                        child: const Text('Buka Pengaturan Aplikasi'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: conn.discoveredDevices.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        isScanning
                            ? 'Sedang memindai sinyal BLE di sekitar...'
                            : 'Belum ada perangkat ditemukan.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: conn.discoveredDevices.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, index) {
                        final dev = conn.discoveredDevices[index];
                        final isTarget =
                            dev.name == BleConstants.targetDeviceName;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          leading: Icon(
                            Icons.bluetooth_rounded,
                            color: isTarget
                                ? AppColors.accent
                                : AppColors.textSecondary,
                          ),
                          title: Text(
                            dev.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isTarget ? FontWeight.w600 : FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${dev.id} · RSSI ${dev.rssi} dBm',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: FilledButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              notifier.connectToDevice(dev);
                            },
                            child: const Text('Hubungkan'),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
