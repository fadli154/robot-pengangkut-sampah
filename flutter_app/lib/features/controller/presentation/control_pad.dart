import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/robot_command.dart';

class ControlPad extends StatelessWidget {
  const ControlPad({
    super.key,
    required this.enabled,
    required this.activeDirection,
    required this.onMove,
    required this.onStop,
  });

  final bool enabled;
  final RobotDirection activeDirection;
  final ValueChanged<RobotDirection> onMove;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _HoldDirectionButton(
              label: 'MAJU',
              icon: Icons.keyboard_arrow_up_rounded,
              enabled: enabled,
              active: activeDirection == RobotDirection.forward,
              onPressStart: () => onMove(RobotDirection.forward),
              onPressEnd: onStop,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _HoldDirectionButton(
              label: 'KIRI',
              icon: Icons.keyboard_arrow_left_rounded,
              enabled: enabled,
              active: activeDirection == RobotDirection.left,
              onPressStart: () => onMove(RobotDirection.left),
              onPressEnd: onStop,
            ),
            const SizedBox(width: 12),
            _StopButton(
              enabled: enabled,
              onPressed: onStop,
            ),
            const SizedBox(width: 12),
            _HoldDirectionButton(
              label: 'KANAN',
              icon: Icons.keyboard_arrow_right_rounded,
              enabled: enabled,
              active: activeDirection == RobotDirection.right,
              onPressStart: () => onMove(RobotDirection.right),
              onPressEnd: onStop,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _HoldDirectionButton(
              label: 'MUNDUR',
              icon: Icons.keyboard_arrow_down_rounded,
              enabled: enabled,
              active: activeDirection == RobotDirection.backward,
              onPressStart: () => onMove(RobotDirection.backward),
              onPressEnd: onStop,
            ),
          ],
        ),
      ],
    );
  }
}

class _HoldDirectionButton extends StatelessWidget {
  const _HoldDirectionButton({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.active,
    required this.onPressStart,
    required this.onPressEnd,
  });

  final String label;
  final IconData icon;
  final bool enabled;
  final bool active;
  final VoidCallback onPressStart;
  final VoidCallback onPressEnd;

  @override
  Widget build(BuildContext context) {
    final bgColor = !enabled
        ? AppColors.background
        : active
            ? AppColors.accent
            : AppColors.surface;
    final fgColor = !enabled
        ? AppColors.textMuted
        : active
            ? Colors.white
            : AppColors.textPrimary;
    final borderColor = active ? AppColors.accent : AppColors.border;

    return Listener(
      onPointerDown: enabled ? (_) => onPressStart() : null,
      onPointerUp: enabled ? (_) => onPressEnd() : null,
      onPointerCancel: enabled ? (_) => onPressEnd() : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: 96,
        height: 76,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: fgColor),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StopButton extends StatelessWidget {
  const _StopButton({
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 76,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.danger,
          disabledBackgroundColor: AppColors.border,
          foregroundColor: Colors.white,
          disabledForegroundColor: AppColors.textMuted,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.stop_rounded, size: 28),
            SizedBox(height: 2),
            Text(
              'STOP',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
