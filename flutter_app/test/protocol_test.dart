import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:robot_sampah_controller/core/constants/ble_uuids.dart';
import 'package:robot_sampah_controller/core/utils/crc32.dart';
import 'package:robot_sampah_controller/data/models/device_info.dart';
import 'package:robot_sampah_controller/data/models/robot_command.dart';
import 'package:robot_sampah_controller/data/models/sensor_data.dart';

void main() {
  group('CRC32 IEEE 802.3', () {
    test('menghitung CRC32 standar dengan benar untuk 123456789', () {
      final bytes = Uint8List.fromList(utf8.encode('123456789'));
      expect(Crc32.compute(bytes), 0xCBF43926);
    });

    test('menghitung CRC32 untuk data kosong', () {
      expect(Crc32.compute(Uint8List(0)), 0x00000000);
    });
  });

  group('RobotCommand encoding', () {
    test('encodeMove menghasilkan JSON FORWARD dan melakukan clamp kecepatan', () {
      final bytes = RobotCommand.encodeMove(RobotDirection.forward, 150);
      final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      expect(map['cmd'], 'FORWARD');
      expect(map['speed'], 100);
    });

    test('encodeMove STOP tidak mengirim field speed', () {
      final bytes = RobotCommand.encodeMove(RobotDirection.stop, 50);
      final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      expect(map['cmd'], 'STOP');
      expect(map.containsKey('speed'), isFalse);
    });

    test('encodeSetSpeed dan encodePing sesuai protokol', () {
      final speedMap = jsonDecode(utf8.decode(RobotCommand.encodeSetSpeed(-10)))
          as Map<String, dynamic>;
      expect(speedMap['cmd'], 'SET_SPEED');
      expect(speedMap['value'], 0);

      final pingMap =
          jsonDecode(utf8.decode(RobotCommand.encodePing())) as Map<String, dynamic>;
      expect(pingMap['cmd'], 'PING');
    });
  });

  group('SensorData parsing', () {
    test('mem-parsing JSON sensor valid dengan benar', () {
      const json =
          '{"turb_adc":2150,"turb_v":1.73,"turb_ok":true,"tds_ppm":245.5,"tds_ok":true,"temp_c":27.25,"temp_ok":true,"ts":18420}';
      final data = SensorData.tryParseJson(json);
      expect(data, isNotNull);
      expect(data!.turbidityValid, isTrue);
      expect(data.turbidityAdc, 2150);
      expect(data.turbidityVoltage, closeTo(1.73, 0.01));
      expect(data.tdsValid, isTrue);
      expect(data.tdsPpm, closeTo(245.5, 0.01));
      expect(data.tempValid, isTrue);
      expect(data.temperatureC, closeTo(27.25, 0.01));
    });

    test('menandai sensor tidak valid jika *_ok bernilai false', () {
      const json =
          '{"turb_adc":-1,"turb_v":0.00,"turb_ok":false,"tds_ppm":0.0,"tds_ok":false,"temp_c":0.00,"temp_ok":false,"ts":500}';
      final data = SensorData.tryParseJson(json);
      expect(data, isNotNull);
      expect(data!.turbidityValid, isFalse);
      expect(data.turbidityAdc, isNull);
      expect(data.tdsValid, isFalse);
      expect(data.tdsPpm, isNull);
      expect(data.tempValid, isFalse);
      expect(data.temperatureC, isNull);
    });

    test('mengembalikan null untuk JSON rusak', () {
      expect(SensorData.tryParseJson('not-json'), isNull);
    });
  });

  group('DeviceInfo & BleConstants', () {
    test('mem-parsing DeviceInfo JSON ESP32', () {
      const json =
          '{"fw":"1.0.0","hw":"ESP32-WROOM-32","board":"NodeMCU-32S","ota_max":1966080}';
      final info = DeviceInfo.tryParseJson(json);
      expect(info, isNotNull);
      expect(info!.firmwareVersion, '1.0.0');
      expect(info.otaMaxBytes, 1966080);
    });

    test('UUID layanan kontrol dan OTA berbeda dan valid', () {
      expect(BleConstants.svcControl, isNot(equals(BleConstants.svcOta)));
      expect(BleConstants.targetDeviceName, 'ROBOT-SAMPAH-ESP32');
    });
  });
}
