
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/sensor_data.dart';
import '../../data/models/energy_data.dart';
import '../../data/models/agent_decision.dart';
import '../../data/models/agent_proposal.dart';
import '../../data/models/greenhouse_command.dart';
import '../../data/models/mqtt_config.dart';

import '../../data/repositories/greenhouse_repository.dart';
import '../../data/services/demo_service.dart';
import '../../data/services/mqtt_service.dart';
import '../../data/services/sensor_history_service.dart';

import '../../core/providers/data_providers.dart';

class GreenhouseState {
  final SensorData? sensor;
  final EnergyData? energy;

  // Historique des mesures sauvegardées.
  final List<SensorData> history;

  final List<AgentDecision> decisions;
  final AgentProposal? latestProposal;

  final AppMqttState connectionState;

  final bool demoMode;
  final bool isSendingCommand;

  final String? errorMessage;
  final String? lastAck;

  const GreenhouseState({
    this.sensor,
    this.energy,
    this.history = const [],
    this.decisions = const [],
    this.latestProposal,
    this.connectionState = AppMqttState.disconnected,
    this.demoMode = false,
    this.isSendingCommand = false,
    this.errorMessage,
    this.lastAck,
  });

  bool get isConnected =>
      connectionState == AppMqttState.connected;

  bool get isStale {
    if (sensor == null) return true;

    return DateTime.now()
            .difference(sensor!.receivedAt)
            .inSeconds >
        30;
  }

  GreenhouseState copyWith({
    SensorData? sensor,
    EnergyData? energy,
    List<SensorData>? history,
    List<AgentDecision>? decisions,
    AgentProposal? latestProposal,
    AppMqttState? connectionState,
    bool? demoMode,
    bool? isSendingCommand,
    String? errorMessage,
    String? lastAck,
    bool clearSensor = false,
    bool clearEnergy = false,
    bool clearHistory = false,
    bool clearDecisions = false,
    bool clearProposal = false,
    bool clearError = false,
    bool clearAck = false,
  }) {
    return GreenhouseState(
      sensor: clearSensor ? null : sensor ?? this.sensor,
      energy: clearEnergy ? null : energy ?? this.energy,
      history: clearHistory ? [] : history ?? this.history,
      decisions:
          clearDecisions ? [] : decisions ?? this.decisions,
      latestProposal:
          clearProposal ? null : latestProposal ?? this.latestProposal,
      connectionState:
          connectionState ?? this.connectionState,
      demoMode: demoMode ?? this.demoMode,
      isSendingCommand:
          isSendingCommand ?? this.isSendingCommand,
      errorMessage:
          clearError ? null : errorMessage ?? this.errorMessage,
      lastAck:
          clearAck ? null : lastAck ?? this.lastAck,
    );
  }
}

class GreenhouseController extends Notifier<GreenhouseState> {
  late GreenhouseRepository _repository;
  late DemoService _demoService;

  final SensorHistoryService _historyService =
      SensorHistoryService();

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  DateTime? _lastManualCommand;

  // Empêche plusieurs sauvegardes simultanées.
  bool _savingHistory = false;

  @override
  GreenhouseState build() {
    _repository = ref.read(greenhouseRepositoryProvider);
    _demoService = ref.read(demoServiceProvider);

    _listenToMqtt();

    // Charger les anciennes mesures au démarrage.
    loadHistory();

    ref.onDispose(() {
      for (final subscription in _subscriptions) {
        subscription.cancel();
      }

      _subscriptions.clear();

      _demoService.stop();
      _historyService.close();
    });

    return const GreenhouseState();
  }

  // ==========================================
  // HISTORIQUE DES MESURES
  // ==========================================

  Future<void> loadHistory() async {
    try {
      final history = await _historyService.getHistory();

      if (!state.demoMode) {
        state = state.copyWith(history: history);
      }
    } catch (error) {
      state = state.copyWith(
        errorMessage:
            'Erreur de chargement de l’historique : $error',
      );
    }
  }

  Future<void> saveSensorHistory(SensorData data) async {
    if (state.demoMode || _savingHistory) return;

    _savingHistory = true;

    try {
      final saved =
          await _historyService.saveMeasurement(data);

      if (saved && !state.demoMode) {
        state = state.copyWith(
          history: [...state.history, data],
        );
      }
    } catch (error) {
      state = state.copyWith(
        errorMessage:
            'Erreur de sauvegarde de l’historique : $error',
      );
    } finally {
      _savingHistory = false;
    }
  }

  // ==========================================
  // ÉCOUTE DES FLUX MQTT ET DEMO
  // ==========================================

  void _listenToMqtt() {
    // Mesures des capteurs MQTT.
    _subscriptions.add(
      _repository.sensorStream.listen((data) {
        if (!state.demoMode) {
          state = state.copyWith(sensor: data);

          // Sauvegarde automatique dans SQLite.
          saveSensorHistory(data);
        }
      }),
    );

    // Données énergétiques MQTT.
    _subscriptions.add(
      _repository.energyStream.listen((data) {
        if (!state.demoMode) {
          state = state.copyWith(energy: data);
        }
      }),
    );

    // Décisions des agents MQTT.
    _subscriptions.add(
      _repository.decisionStream.listen((decision) {
        if (!state.demoMode) {
          final updated = [
            decision,
            ...state.decisions,
          ].take(100).toList();

          state = state.copyWith(decisions: updated);
        }
      }),
    );

    // Propositions des agents MQTT.
    _subscriptions.add(
      _repository.proposalStream.listen((proposal) {
        if (!state.demoMode) {
          state = state.copyWith(
            latestProposal: proposal,
          );
        }
      }),
    );

    // Connexion MQTT.
    _subscriptions.add(
      _repository.connectionStream.listen((connection) {
        state = state.copyWith(
          connectionState: connection,
        );
      }),
    );

    // Accusé de réception MQTT.
    _subscriptions.add(
      _repository.ackStream.listen((ack) {
        state = state.copyWith(lastAck: ack);
      }),
    );

    // ========================================
    // MODE DEMO
    // ========================================

    _subscriptions.add(
      _demoService.sensorStream.listen((data) {
        if (state.demoMode) {
          state = state.copyWith(sensor: data);
        }
      }),
    );

    _subscriptions.add(
      _demoService.energyStream.listen((data) {
        if (state.demoMode) {
          state = state.copyWith(energy: data);
        }
      }),
    );

    _subscriptions.add(
      _demoService.decisionStream.listen((decision) {
        if (state.demoMode) {
          state = state.copyWith(
            decisions: [
              decision,
              ...state.decisions,
            ].take(100).toList(),
          );
        }
      }),
    );

    _subscriptions.add(
      _demoService.proposalStream.listen((proposal) {
        if (state.demoMode) {
          state = state.copyWith(
            latestProposal: proposal,
          );
        }
      }),
    );
  }

  // ==========================================
  // GESTION DU MODE DEMO
  // ==========================================

  void setDemoMode(bool enabled) {
    if (enabled == state.demoMode) return;

    if (enabled) {
      state = state.copyWith(
        demoMode: true,
        clearSensor: true,
        clearEnergy: true,
        clearDecisions: true,
        clearProposal: true,
        clearError: true,
      );

      _demoService.start();
    } else {
      _demoService.stop();

      state = state.copyWith(
        demoMode: false,
        clearSensor: true,
        clearEnergy: true,
        clearDecisions: true,
        clearProposal: true,
        clearError: true,
      );
    }
  }

  // ==========================================
  // CONNEXION MQTT
  // ==========================================

  Future<void> connect(MqttConfig config) async {
    if (state.demoMode) {
      throw Exception(
        'Désactivez le mode démo avant de connecter MQTT.',
      );
    }

    try {
      state = state.copyWith(
        connectionState: AppMqttState.connecting,
        clearError: true,
      );

      await _repository.connect(config);
    } catch (error) {
      state = state.copyWith(
        connectionState: AppMqttState.error,
        errorMessage: error.toString(),
      );

      rethrow;
    }
  }

  Future<void> disconnect() async {
    await _repository.disconnect();

    state = state.copyWith(
      connectionState: AppMqttState.disconnected,
    );
  }

  // ==========================================
  // COMMANDES DES EQUIPEMENTS
  // ==========================================

  // À appeler exclusivement après confirmation
  // explicite de l'utilisateur dans l'interface.

  Future<void> sendConfirmedCommand(
    GreenhouseCommand command,
  ) async {
    if (state.demoMode) {
      throw Exception(
        'Les commandes physiques sont désactivées en mode démo.',
      );
    }

    if (!state.isConnected) {
      throw Exception('MQTT est déconnecté.');
    }

    final action = command.action;
    final duration = command.durationSeconds;

    final isPump = action == 'pompe_on';
    final isFan = action == 'ventilo_on';

    if (!isPump &&
        !isFan &&
        action != 'pompe_off' &&
        action != 'ventilo_off') {
      throw Exception('Action non autorisée.');
    }

    if (isPump &&
        (duration == null ||
            duration < 1 ||
            duration > 30)) {
      throw Exception(
        'La pompe est limitée à 30 secondes.',
      );
    }

    if (isFan &&
        (duration == null ||
            duration < 1 ||
            duration > 600)) {
      throw Exception(
        'Le ventilateur est limité à 600 secondes.',
      );
    }

    final now = DateTime.now();

    if (_lastManualCommand != null &&
        now.difference(_lastManualCommand!) <
            const Duration(seconds: 10)) {
      throw Exception(
        'Attendez 10 secondes avant la prochaine commande.',
      );
    }

    state = state.copyWith(
      isSendingCommand: true,
      clearError: true,
    );

    try {
      await _repository.sendCommand(command);

      _lastManualCommand = now;
    } catch (error) {
      state = state.copyWith(
        errorMessage: error.toString(),
      );

      rethrow;
    } finally {
      state = state.copyWith(
        isSendingCommand: false,
      );
    }
  }
}
