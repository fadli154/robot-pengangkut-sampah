import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/ota_state.dart';
import '../../connection/logic/connection_controller.dart';
import '../logic/ota_controller.dart';

class OtaScreen extends ConsumerWidget {
  const OtaScreen({super.key});

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '-';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB ($bytes byte)';
    return '${(kb / 1024).toStringAsFixed(2)} MB ($bytes byte)';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conn = ref.watch(connectionControllerProvider);
    final devInfo = ref.watch(deviceInfoProvider);
    final ota = ref.watch(otaControllerProvider);
    final otaNotifier = ref.read(otaControllerProvider.notifier);

    final isBusy = ota.stage.isBusy;
    final canStart =
        conn.isConnected && !isBusy && ota.fileSizeBytes > 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Firmware OTA'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.4),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Jangan mematikan daya ESP32 atau menutup aplikasi selama pembaruan firmware berlangsung. Motor roda otomatis dikunci saat OTA aktif.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Informasi Perangkat',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _InfoRow(
                    label: 'Status BLE',
                    value: conn.isConnected
                        ? 'Terhubung (${conn.connectedDeviceName ?? '-'})'
                        : 'Terputus',
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Versi Firmware Saat Ini',
                    value: devInfo?.firmwareVersion ??
                        (conn.isConnected ? 'Memuat...' : 'Belum terhubung'),
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Kapasitas Partisi OTA',
                    value: devInfo != null && devInfo.otaMaxBytes > 0
                        ? _formatBytes(devInfo.otaMaxBytes)
                        : '-',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'File Firmware (.bin)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _InfoRow(
                    label: 'Nama File',
                    value: ota.fileName ?? 'Belum dipilih',
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Ukuran File',
                    value: _formatBytes(ota.fileSizeBytes),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: isBusy ? null : otaNotifier.pickFirmwareFile,
                    icon: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Pilih File Firmware (.bin)'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Status Pembaruan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        ota.stage.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ota.stage == OtaStage.failed
                              ? AppColors.danger
                              : ota.stage == OtaStage.success
                                  ? AppColors.success
                                  : AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: ota.stage == OtaStage.success
                        ? 1.0
                        : (isBusy ? ota.progress : 0.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ota.stage == OtaStage.sendingFirmware
                        ? '${(ota.progress * 100).toStringAsFixed(1)}% · ${ota.statusDetail ?? ''}'
                        : (ota.errorMessage ??
                            ota.statusDetail ??
                            'Pilih file hasil kompilasi Arduino IDE untuk memulai.'),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: ota.stage == OtaStage.failed
                          ? AppColors.danger
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: canStart ? otaNotifier.startUpdate : null,
                          child: const Text('Mulai Pembaruan OTA'),
                        ),
                      ),
                      if (isBusy) ...[
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: otaNotifier.abortUpdate,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: AppColors.danger),
                          ),
                          child: const Text('Batalkan'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 155,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
