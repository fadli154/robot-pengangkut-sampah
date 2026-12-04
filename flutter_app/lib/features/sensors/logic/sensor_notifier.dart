import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/ble_connection_state.dart';
import '../../../data/models/sensor_data.dart';
import '../../connection/logic/connection_controller.dart';

final sensorNotifierProvider =
    NotifierProvider<SensorNotifier, SensorData>(SensorNotifier.new);

class SensorNotifier extends Notifier<SensorData> {
  StreamSubscription<List<int>>? _sub;

  @override
  SensorData build() {
    ref.listen<BleConnectionStateModel>(connectionControllerProvider, (prev, next) {
      if (next.isConnected && next.connectedDeviceId != null) {
        if (prev?.connectedDeviceId != next.connectedDeviceId ||
            prev?.isConnected != true) {
          _subscribe(next.connectedDeviceId!);
        }
      } else {
        _sub?.cancel();
        _sub = null;
        state = const SensorData();
      }
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    return const SensorData();
  }

  void _subscribe(String deviceId) {
    _sub?.cancel();
    _sub = ref.read(bleServiceProvider).subscribeSensors(deviceId).listen(
      (bytes) {
        final parsed = SensorData.tryParseJson(utf8.decode(bytes));
        if (parsed != null) {
          state = parsed;
        }
      },
      onError: (_) {},
    );
  }
}
