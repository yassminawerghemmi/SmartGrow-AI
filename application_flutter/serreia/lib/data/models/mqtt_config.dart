
import '../../core/constants/mqtt_constants.dart';

class MqttConfig {
  final String host;
  final int port;
  final bool useTls;
  final String prefix;

  const MqttConfig({
    this.host = MqttConstants.defaultHost,
    this.port = MqttConstants.defaultPort,
    this.useTls = false,
    this.prefix = MqttConstants.defaultPrefix,
  });

  MqttConfig copyWith({
    String? host,
    int? port,
    bool? useTls,
    String? prefix,
  }) {
    return MqttConfig(
      host: host ?? this.host,
      port: port ?? this.port,
      useTls: useTls ?? this.useTls,
      prefix: prefix ?? this.prefix,
    );
  }

  bool get isValid {
    return host.trim().isNotEmpty &&
        port >= 1 &&
        port <= 65535 &&
        RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(prefix);
  }

  String get measurementsTopic => '$prefix/mesures';
  String get energyTopic => '$prefix/agents/energie';
  String get decisionsTopic => '$prefix/agents/decisions';
  String get proposalsTopic => '$prefix/agents/propositions';
  String get ackTopic => '$prefix/ack';
  String get commandTopic => '$prefix/cmd';

  Map<String, dynamic> toJson() => {
    'host': host,
    'port': port,
    'useTls': useTls,
    'prefix': prefix,
  };

  factory MqttConfig.fromJson(Map<String, dynamic> json) {
    final tls = json['useTls'] == true;

    final config = MqttConfig(
      host: json['host'] is String
          ? json['host'] as String
          : MqttConstants.defaultHost,
      port: json['port'] is int
          ? json['port'] as int
          : (tls
              ? MqttConstants.securePort
              : MqttConstants.defaultPort),
      useTls: tls,
      prefix: json['prefix'] is String
          ? json['prefix'] as String
          : MqttConstants.defaultPrefix,
    );

    return config;
  }
}
