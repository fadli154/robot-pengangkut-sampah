import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

abstract final class BleConstants {
  static const String targetDeviceName = 'ROBOT-SAMPAH-ESP32';
  static const int defaultSpeedPct = 50;
  static const int heartbeatIntervalMs = 1500;
  static const int scanTimeoutSec = 10;
  static const int preferredMtu = 247;
  static const int defaultOtaChunkSize = 200;

  // A. Robot Control Service
  static final Uuid svcControl =
      Uuid.parse('7e570001-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charCmd =
      Uuid.parse('7e570002-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charStatus =
      Uuid.parse('7e570003-4c4f-4b41-8a10-726f626f7400');

  // B. Sensor Telemetry Service
  static final Uuid svcSensor =
      Uuid.parse('7e570010-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charSensors =
      Uuid.parse('7e570011-4c4f-4b41-8a10-726f626f7400');

  // C. Device Information Service
  static final Uuid svcDevInfo =
      Uuid.parse('7e570020-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charInfo =
      Uuid.parse('7e570021-4c4f-4b41-8a10-726f626f7400');

  // D. Firmware OTA Service
  static final Uuid svcOta =
      Uuid.parse('7e570030-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charOtaCtrl =
      Uuid.parse('7e570031-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charOtaData =
      Uuid.parse('7e570032-4c4f-4b41-8a10-726f626f7400');
  static final Uuid charOtaStatus =
      Uuid.parse('7e570033-4c4f-4b41-8a10-726f626f7400');
}
