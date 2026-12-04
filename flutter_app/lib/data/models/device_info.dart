import 'dart:convert';

class DeviceInfo {
  const DeviceInfo({
    required this.firmwareVersion,
    required this.hardware,
    required this.board,
    required this.otaMaxBytes,
  });

  final String firmwareVersion;
  final String hardware;
  final String board;
  final int otaMaxBytes;

  static DeviceInfo? tryParseJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;
      return DeviceInfo(
        firmwareVersion: decoded['fw']?.toString() ?? '-',
        hardware: decoded['hw']?.toString() ?? '-',
        board: decoded['board']?.toString() ?? '-',
        otaMaxBytes: (decoded['ota_max'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}
