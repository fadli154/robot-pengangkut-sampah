import 'dart:convert';

class SensorData {
  const SensorData({
    this.turbidityAdc,
    this.turbidityVoltage,
    this.turbidityValid = false,
    this.tdsPpm,
    this.tdsValid = false,
    this.temperatureC,
    this.tempValid = false,
    this.updatedAt,
    this.hasReceivedPacket = false,
  });

  final int? turbidityAdc;
  final double? turbidityVoltage;
  final bool turbidityValid;

  final double? tdsPpm;
  final bool tdsValid;

  final double? temperatureC;
  final bool tempValid;

  final DateTime? updatedAt;
  final bool hasReceivedPacket;

  static SensorData? tryParseJson(String rawJson, {DateTime? now}) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;

      final turbOk = decoded['turb_ok'] == true;
      final turbAdc = (decoded['turb_adc'] as num?)?.toInt();
      final turbVolt = (decoded['turb_v'] as num?)?.toDouble();

      final tdsOk = decoded['tds_ok'] == true;
      final tdsPpm = (decoded['tds_ppm'] as num?)?.toDouble();

      final tempOk = decoded['temp_ok'] == true;
      final tempC = (decoded['temp_c'] as num?)?.toDouble();

      return SensorData(
        turbidityAdc: turbOk ? turbAdc : null,
        turbidityVoltage: turbOk ? turbVolt : null,
        turbidityValid: turbOk && turbAdc != null && turbAdc >= 0,
        tdsPpm: tdsOk ? tdsPpm : null,
        tdsValid: tdsOk && tdsPpm != null && tdsPpm >= 0,
        temperatureC: tempOk ? tempC : null,
        tempValid: tempOk && tempC != null && tempC > -55 && tempC < 125,
        updatedAt: now ?? DateTime.now(),
        hasReceivedPacket: true,
      );
    } catch (_) {
      return null;
    }
  }
}
