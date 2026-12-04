import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/ble_uuids.dart';
import '../../../core/providers/app_providers.dart';
import '../../../data/models/ble_connection_state.dart';
import '../../../data/models/robot_command.dart';
import '../../connection/logic/connection_controller.dart';
import '../../firmware/logic/ota_controller.dart';

class MotorControlState {
  const MotorControlState({
    this.activeDirection = RobotDirection.stop,
    this.speedPct = BleConstants.defaultSpeedPct,
    this.robotReportedState = 'STOP',
    this.heartbeatTimedOut = false,
  });

  final RobotDirection activeDirection;
  final int speedPct;
  final String robotReportedState;
  final bool heartbeatTimedOut;

  MotorControlState copyWith({
    RobotDirection? activeDirection,
    int? speedPct,
    String? robotReportedState,
    bool? heartbeatTimedOut,
  }) {
    return MotorControlState(
      activeDirection: activeDirection ?? this.activeDirection,
      speedPct: speedPct ?? this.speedPct,
      robotReportedState: robotReportedState ?? this.robotReportedState,
      heartbeatTimedOut: heartbeatTimedOut ?? this.heartbeatTimedOut,
    );
  }
}

final motorControlProvider =
    NotifierProvider<MotorControllerNotifier, MotorControlState>(
  MotorControllerNotifier.new,
);

class MotorControllerNotifier extends Notifier<MotorControlState> {
  StreamSubscription<List<int>>? _statusSub;
  Timer? _speedDebounce;

  @override
  MotorControlState build() {
    ref.listen<BleConnectionStateModel>(connectionControllerProvider, (prev, next) {
      if (next.isConnected && next.connectedDeviceId != null) {
        if (prev?.connectedDeviceId != next.connectedDeviceId ||
            prev?.isConnected != true) {
          _subscribeStatus(next.connectedDeviceId!);
        }
      } else {
        _statusSub?.cancel();
        _statusSub = null;
        state = state.copyWith(
          activeDirection: RobotDirection.stop,
          robotReportedState: 'STOP',
          heartbeatTimedOut: false,
        );
      }
    });

    ref.onDispose(() {
      _speedDebounce?.cancel();
      _statusSub?.cancel();
    });

    return const MotorControlState();
  }

  void _subscribeStatus(String deviceId) {
    _statusSub?.cancel();
    _statusSub = ref.read(bleServiceProvider).subscribeRobotStatus(deviceId).listen(
      (bytes) {
        try {
          final map = jsonDecode(utf8.decode(bytes));
          if (map is Map<String, dynamic>) {
            state = state.copyWith(
              robotReportedState: map['state']?.toString() ?? 'STOP',
              heartbeatTimedOut: map['hb_timeout'] == true,
            );
          }
        } catch (_) {}
      },
      onError: (_) {},
    );
  }

  bool get _canSendMove {
    final conn = ref.read(connectionControllerProvider);
    final ota = ref.read(otaControllerProvider);
    return conn.isConnected && conn.connectedDeviceId != null && !ota.stage.isBusy;
  }

  Future<void> move(RobotDirection direction) async {
    if (!_canSendMove) return;
    if (state.activeDirection == direction && direction != RobotDirection.stop) {
      return;
    }

    state = state.copyWith(activeDirection: direction);
    final deviceId = ref.read(connectionControllerProvider).connectedDeviceId!;
    try {
      await ref.read(bleServiceProvider).writeCommand(
            deviceId,
            RobotCommand.encodeMove(direction, state.speedPct),
            withResponse: direction == RobotDirection.stop,
          );
    } catch (_) {
      if (direction != RobotDirection.stop) {
        state = state.copyWith(activeDirection: RobotDirection.stop);
      }
    }
  }

  Future<void> stop() => move(RobotDirection.stop);

  void updateSpeed(int newSpeedPct) {
    final clamped = newSpeedPct.clamp(0, 100);
    if (clamped == state.speedPct) return;
    state = state.copyWith(speedPct: clamped);

    _speedDebounce?.cancel();
    _speedDebounce = Timer(const Duration(milliseconds: 140), () async {
      if (!_canSendMove) return;
      final deviceId =
          ref.read(connectionControllerProvider).connectedDeviceId!;
      try {
        await ref.read(bleServiceProvider).writeCommand(
              deviceId,
              RobotCommand.encodeSetSpeed(clamped),
            );
      } catch (_) {}
    });
  }
}
