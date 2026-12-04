import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

class SpeedSliderCard extends StatelessWidget {
  const SpeedSliderCard({
    super.key,
    required this.enabled,
    required this.speedPct,
    required this.onChanged,
  });

  final bool enabled;
  final int speedPct;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Kecepatan Motor Roda',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '$speedPct%',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: enabled ? AppColors.accent : AppColors.textMuted,
                  ),
                ),
              ],
            ),
            Slider(
              value: speedPct.toDouble(),
              min: 0,
              max: 100,
              divisions: 20,
              onChanged: enabled ? (val) => onChanged(val.round()) : null,
            ),
          ],
        ),
      ),
    );
  }
}
