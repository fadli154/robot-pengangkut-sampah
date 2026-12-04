import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/sensor_data.dart';

class SensorSection extends StatelessWidget {
  const SensorSection({
    super.key,
    required this.isConnected,
    required this.data,
  });

  final bool isConnected;
  final SensorData data;

  String _formatTime(DateTime? dt) {
    if (dt == null) return 'Belum ada data';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return 'Diperbarui $h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final timeText = isConnected ? _formatTime(data.updatedAt) : 'Terputus';

    final turbidityAvailable =
        isConnected && data.hasReceivedPacket && data.turbidityValid;
    final tdsAvailable =
        isConnected && data.hasReceivedPacket && data.tdsValid;
    final tempAvailable =
        isConnected && data.hasReceivedPacket && data.tempValid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Monitoring Sensor',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final useGrid = constraints.maxWidth >= 560;
            final cards = [
              _SensorCard(
                title: 'Turbidity',
                valueText: turbidityAvailable
                    ? '${data.turbidityAdc}'
                    : 'Sensor tidak tersedia',
                unitText: turbidityAvailable
                    ? 'ADC (${data.turbidityVoltage?.toStringAsFixed(2) ?? '0.00'} V · belum kalibrasi NTU)'
                    : '',
                available: turbidityAvailable,
                waitingInitial: isConnected && !data.hasReceivedPacket,
                updatedLabel: timeText,
                icon: Icons.water_drop_outlined,
              ),
              _SensorCard(
                title: 'TDS',
                valueText: tdsAvailable
                    ? data.tdsPpm!.toStringAsFixed(1)
                    : 'Sensor tidak tersedia',
                unitText: tdsAvailable ? 'ppm (estimasi)' : '',
                available: tdsAvailable,
                waitingInitial: isConnected && !data.hasReceivedPacket,
                updatedLabel: timeText,
                icon: Icons.science_outlined,
              ),
              _SensorCard(
                title: 'Temperatur',
                valueText: tempAvailable
                    ? data.temperatureC!.toStringAsFixed(1)
                    : 'Sensor tidak tersedia',
                unitText: tempAvailable ? '°C' : '',
                available: tempAvailable,
                waitingInitial: isConnected && !data.hasReceivedPacket,
                updatedLabel: timeText,
                icon: Icons.thermostat_outlined,
              ),
            ];

            if (useGrid) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[2]),
                ],
              );
            }

            return Column(
              children: [
                cards[0],
                const SizedBox(height: 10),
                cards[1],
                const SizedBox(height: 10),
                cards[2],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SensorCard extends StatelessWidget {
  const _SensorCard({
    required this.title,
    required this.valueText,
    required this.unitText,
    required this.available,
    required this.waitingInitial,
    required this.updatedLabel,
    required this.icon,
  });

  final String title;
  final String valueText;
  final String unitText;
  final bool available;
  final bool waitingInitial;
  final String updatedLabel;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final statusColor = available
        ? AppColors.success
        : waitingInitial
            ? AppColors.textSecondary
            : AppColors.danger;

    final statusLabel = available
        ? 'Valid'
        : waitingInitial
            ? 'Menunggu data'
            : 'Tidak terbaca';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    waitingInitial ? 'Menunggu telemetry...' : valueText,
                    style: TextStyle(
                      fontSize: available ? 22 : 14,
                      fontWeight:
                          available ? FontWeight.w700 : FontWeight.w500,
                      color: available
                          ? AppColors.textPrimary
                          : waitingInitial
                              ? AppColors.textSecondary
                              : AppColors.danger,
                    ),
                  ),
                ),
                if (unitText.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      unitText,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              updatedLabel,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
