
class MqttConstants {
  MqttConstants._();

  static const String defaultHost = 'broker.hivemq.com';
  static const int defaultPort = 1883;
  static const int securePort = 8883;

  static const String defaultPrefix = 'serre_CHANGEZ_MOI_123';

  static const int keepAliveSeconds = 30;
  static const int staleAfterSeconds = 30;
  static const int reconnectDelaySeconds = 5;

  static const int maxPumpDurationSeconds = 30;
  static const int maxFanDurationSeconds = 600;
  static const int commandCooldownSeconds = 10;

  static const int maxMeasurements = 60;
}
