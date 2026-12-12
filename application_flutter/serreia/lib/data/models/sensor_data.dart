
class SensorData {
  final double temperature;
  final double humidity;
  final double soilMoisture;
  final bool pumpOn;
  final bool fanOn;
  final DateTime receivedAt;

  const SensorData({
    required this.temperature,
    required this.humidity,
    required this.soilMoisture,
    required this.pumpOn,
    required this.fanOn,
    required this.receivedAt,
  });

  factory SensorData.fromJson(
    Map<String, dynamic> json,
  ) {
    return SensorData(
      temperature: _toDouble(json['temp']),
      humidity: _toDouble(json['hum']),
      soilMoisture: _toDouble(json['sol']),
      pumpOn: _toBool(json['pompe']),
      fanOn: _toBool(json['ventilo']),
      receivedAt: DateTime.now(),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num && value.isFinite) {
      return value.toDouble();
    }

    return 0.0;
  }

  static bool _toBool(dynamic value) {
    if (value is bool) return value;

    if (value is num) return value != 0;

    if (value is String) {
      return value.toLowerCase() == 'on' ||
          value == '1' ||
          value.toLowerCase() == 'true';
    }

    return false;
  }

  bool get isValid {
    return temperature >= -50 &&
        temperature <= 100 &&
        humidity >= 0 &&
        humidity <= 100 &&
        soilMoisture >= 0 &&
        soilMoisture <= 100;
  }

  Map<String, dynamic> toJson() {
    return {
      'temp': temperature,
      'hum': humidity,
      'sol': soilMoisture,
      'pompe': pumpOn ? 1 : 0,
      'ventilo': fanOn ? 1 : 0,
    };
  }
}
