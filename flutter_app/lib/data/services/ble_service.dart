import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import '../../core/constants/ble_uuids.dart';

class BleService {
  BleService({FlutterReactiveBle? ble}) : _ble = ble ?? FlutterReactiveBle();

  final FlutterReactiveBle _ble;

  Stream<BleStatus> get statusStream => _ble.statusStream;
  BleStatus get currentStatus => _ble.status;

  Stream<DiscoveredDevice> scanDevices() {
    return _ble.scanForDevices(
      withServices: const [],
      scanMode: ScanMode.lowLatency,
    );
  }

  Stream<ConnectionStateUpdate> connect(String deviceId) {
    return _ble.connectToDevice(
      id: deviceId,
      connectionTimeout: const Duration(seconds: 10),
    );
  }

  Future<int> requestMtu(String deviceId, int mtu) {
    return _ble.requestMtu(deviceId: deviceId, mtu: mtu);
  }

  Future<void> writeCommand(
    String deviceId,
    List<int> payload, {
    bool withResponse = false,
  }) async {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcControl,
      characteristicId: BleConstants.charCmd,
      deviceId: deviceId,
    );
    if (withResponse) {
      await _ble.writeCharacteristicWithResponse(char, value: payload);
    } else {
      await _ble.writeCharacteristicWithoutResponse(char, value: payload);
    }
  }

  Stream<List<int>> subscribeRobotStatus(String deviceId) {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcControl,
      characteristicId: BleConstants.charStatus,
      deviceId: deviceId,
    );
    return _ble.subscribeToCharacteristic(char);
  }

  Stream<List<int>> subscribeSensors(String deviceId) {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcSensor,
      characteristicId: BleConstants.charSensors,
      deviceId: deviceId,
    );
    return _ble.subscribeToCharacteristic(char);
  }

  Future<List<int>> readDeviceInfo(String deviceId) {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcDevInfo,
      characteristicId: BleConstants.charInfo,
      deviceId: deviceId,
    );
    return _ble.readCharacteristic(char);
  }

  Future<void> writeOtaControl(String deviceId, List<int> payload) {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcOta,
      characteristicId: BleConstants.charOtaCtrl,
      deviceId: deviceId,
    );
    return _ble.writeCharacteristicWithResponse(char, value: payload);
  }

  Future<void> writeOtaData(
    String deviceId,
    List<int> payload, {
    bool withResponse = true,
  }) async {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcOta,
      characteristicId: BleConstants.charOtaData,
      deviceId: deviceId,
    );
    if (withResponse) {
      await _ble.writeCharacteristicWithResponse(char, value: payload);
    } else {
      await _ble.writeCharacteristicWithoutResponse(char, value: payload);
    }
  }

  Stream<List<int>> subscribeOtaStatus(String deviceId) {
    final char = QualifiedCharacteristic(
      serviceId: BleConstants.svcOta,
      characteristicId: BleConstants.charOtaStatus,
      deviceId: deviceId,
    );
    return _ble.subscribeToCharacteristic(char);
  }
}
