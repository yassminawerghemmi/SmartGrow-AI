
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart' as mqtt;
import 'package:mqtt_client/mqtt_server_client.dart';

import '../../core/constants/mqtt_constants.dart';
import '../models/agent_decision.dart';
import '../models/agent_proposal.dart';
import '../models/energy_data.dart';
import '../models/greenhouse_command.dart';
import '../models/mqtt_config.dart';
import '../models/sensor_data.dart';

enum AppMqttState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

class MqttService {
  MqttServerClient? _client;
  MqttConfig? _config;

  StreamSubscription<
      List<mqtt.MqttReceivedMessage<mqtt.MqttMessage>>>?
      _updatesSubscription;

  final _connectionController =
      StreamController<AppMqttState>.broadcast();

  final _sensorController =
      StreamController<SensorData>.broadcast();

  final _energyController =
      StreamController<EnergyData>.broadcast();

  final _decisionController =
      StreamController<AgentDecision>.broadcast();

  final _proposalController =
      StreamController<AgentProposal>.broadcast();

  final _ackController =
      StreamController<String>.broadcast();

  DateTime? _lastCommandAt;

  bool _disposed = false;

  AppMqttState _connectionState = AppMqttState.disconnected;

  AppMqttState get connectionState => _connectionState;

  bool get isConnected =>
      _connectionState == AppMqttState.connected &&
      _client?.connectionStatus?.state ==
          mqtt.MqttConnectionState.connected;

  Stream<AppMqttState> get connectionStream =>
      _connectionController.stream;

  Stream<SensorData> get sensorStream =>
      _sensorController.stream;

  Stream<EnergyData> get energyStream =>
      _energyController.stream;

  Stream<AgentDecision> get decisionStream =>
      _decisionController.stream;

  Stream<AgentProposal> get proposalStream =>
      _proposalController.stream;

  Stream<String> get ackStream => _ackController.stream;

  void _setConnectionState(AppMqttState state) {
    if (_disposed) return;

    _connectionState = state;

    if (!_connectionController.isClosed) {
      _connectionController.add(state);
    }
  }

  Future<void> connect(MqttConfig config) async {
    if (_disposed) {
      throw StateError('Service MQTT déjà fermé.');
    }

    if (!config.isValid) {
      _setConnectionState(AppMqttState.error);
      throw Exception('Configuration MQTT invalide.');
    }

    if (_client != null) {
      await disconnect();
    }

    _config = config;
    _setConnectionState(AppMqttState.connecting);

    final client = MqttServerClient.withPort(
      config.host,
      'serre_ia_${DateTime.now().microsecondsSinceEpoch}',
      config.port,
    );

    _client = client;

    client
      ..secure = config.useTls
      ..keepAlivePeriod = MqttConstants.keepAliveSeconds
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      ..logging(on: false)
      ..connectionMessage = mqtt.MqttConnectMessage()
          .withClientIdentifier(client.clientIdentifier)
          .startClean();

    client.onAutoReconnect = () {
      _setConnectionState(AppMqttState.reconnecting);
    };

    client.onAutoReconnected = () {
      _setConnectionState(AppMqttState.connected);
    };

    try {
      final status = await client.connect().timeout(
        const Duration(seconds: 15),
      );

      if (_disposed || _client != client) return;

      if (status?.state != mqtt.MqttConnectionState.connected) {
        _setConnectionState(AppMqttState.error);
        client.disconnect();

        throw Exception(
          'Connexion MQTT refusée par le broker.',
        );
      }

      _setConnectionState(AppMqttState.connected);

      _subscribeToTopics(client, config);

      await _updatesSubscription?.cancel();

      _updatesSubscription = client.updates?.listen(
        _handleMessages,
        onError: (Object error) {
          debugPrint('Erreur flux MQTT : $error');
        },
      );
    } on TimeoutException {
      if (identical(_client, client)) {
        _client = null;
      }

      _setConnectionState(AppMqttState.error);
      client.disconnect();

      throw Exception(
        'Délai dépassé : broker MQTT inaccessible.',
      );
    } catch (error) {
      if (identical(_client, client)) {
        _client = null;
      }

      if (!_disposed) {
        _setConnectionState(AppMqttState.error);
      }

      client.disconnect();
      rethrow;
    }
  }

  void _subscribeToTopics(
    MqttServerClient client,
    MqttConfig config,
  ) {
    final topics = [
      config.measurementsTopic,
      config.energyTopic,
      config.decisionsTopic,
      config.proposalsTopic,
      config.ackTopic,
    ];

    for (final topic in topics) {
      client.subscribe(topic, mqtt.MqttQos.atLeastOnce);
    }
  }

  void _handleMessages(
    List<mqtt.MqttReceivedMessage<mqtt.MqttMessage>> messages,
  ) {
    for (final received in messages) {
      try {
        final publishMessage =
            received.payload as mqtt.MqttPublishMessage;

        final payload =
            mqtt.MqttPublishPayload.bytesToStringAsString(
          publishMessage.payload.message,
        );

        _processMessage(received.topic, payload);
      } catch (error) {
        debugPrint('Message MQTT ignoré : $error');
      }
    }
  }

  void _processMessage(String topic, String payload) {
    final config = _config;

    if (config == null) return;

    // ACK : texte brut ou JSON, conservé comme texte.
    if (topic == config.ackTopic) {
      if (!_ackController.isClosed) {
        _ackController.add(payload.trim());
      }
      return;
    }

    try {
      final decoded = jsonDecode(payload);

      if (decoded is! Map) return;

      final json = Map<String, dynamic>.from(decoded);

      if (topic == config.measurementsTopic) {
        final data = SensorData.fromJson(json);

        if (data.isValid && !_sensorController.isClosed) {
          _sensorController.add(data);
        }
      } else if (topic == config.energyTopic) {
        final data = EnergyData.fromJson(json);

        if (!_energyController.isClosed) {
          _energyController.add(data);
        }
      } else if (topic == config.decisionsTopic) {
        final decision = AgentDecision.fromJson(json);

        if (!_decisionController.isClosed) {
          _decisionController.add(decision);
        }
      } else if (topic == config.proposalsTopic) {
        final proposal = AgentProposal.fromJson(json);

        if (!_proposalController.isClosed) {
          _proposalController.add(proposal);
        }
      }
    } on FormatException {
      debugPrint('JSON MQTT invalide ignoré.');
    } catch (error) {
      debugPrint('Données MQTT invalides : $error');
    }
  }

  Future<void> publishCommand(
    GreenhouseCommand command,
  ) async {
    if (!isConnected) {
      throw Exception(
        'Impossible de commander : MQTT déconnecté.',
      );
    }

    final now = DateTime.now();

    if (_lastCommandAt != null) {
      final elapsed = now.difference(_lastCommandAt!);

      if (elapsed <
          const Duration(
            seconds: MqttConstants.commandCooldownSeconds,
          )) {
        throw Exception(
          'Veuillez attendre 10 secondes entre deux commandes.',
        );
      }
    }

    final builder = mqtt.MqttClientPayloadBuilder();
    builder.addString(jsonEncode(command.toJson()));

    final payload = builder.payload;

    if (payload == null) {
      throw Exception(
        'Impossible de créer le message MQTT.',
      );
    }

    try {
      _client!.publishMessage(
        _config!.commandTopic,
        mqtt.MqttQos.atLeastOnce,
        payload,
      );

      _lastCommandAt = now;
    } catch (_) {
      throw Exception(
        'Erreur lors de l’envoi de la commande MQTT.',
      );
    }
  }

  Future<void> disconnect() async {
    await _updatesSubscription?.cancel();
    _updatesSubscription = null;

    final client = _client;
    _client = null;

    client?.disconnect();

    _setConnectionState(AppMqttState.disconnected);
  }

  Future<void> dispose() async {
    if (_disposed) return;

    await disconnect();

    _disposed = true;

    await _connectionController.close();
    await _sensorController.close();
    await _energyController.close();
    await _decisionController.close();
    await _proposalController.close();
    await _ackController.close();
  }
}
