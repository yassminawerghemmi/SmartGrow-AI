
import 'dart:async';

import '../models/agent_decision.dart';
import '../models/agent_proposal.dart';
import '../models/energy_data.dart';
import '../models/greenhouse_command.dart';
import '../models/mqtt_config.dart';
import '../models/sensor_data.dart';
import '../services/mqtt_service.dart';

class GreenhouseRepository {
  final MqttService mqttService;

  GreenhouseRepository({
    required this.mqttService,
  }) {
    _listenToMqtt();
  }

  SensorData? _latestSensor;
  EnergyData? _latestEnergy;
  AgentProposal? _latestProposal;

  final List<SensorData> _measurements = [];
  final List<AgentDecision> _decisions = [];

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  final _measurementHistoryController =
      StreamController<List<SensorData>>.broadcast();

  SensorData? get latestSensor => _latestSensor;

  EnergyData? get latestEnergy => _latestEnergy;

  AgentProposal? get latestProposal => _latestProposal;

  List<SensorData> get measurements =>
      List.unmodifiable(_measurements);

  List<AgentDecision> get decisions =>
      List.unmodifiable(_decisions);

  List<AgentDecision> get lastFiveDecisions {
    return List.unmodifiable(
      _decisions.take(5),
    );
  }

  Stream<List<SensorData>> get measurementHistoryStream =>
      _measurementHistoryController.stream;

  Stream<SensorData> get sensorStream =>
      mqttService.sensorStream;

  Stream<EnergyData> get energyStream =>
      mqttService.energyStream;

  Stream<AgentDecision> get decisionStream =>
      mqttService.decisionStream;

  Stream<AgentProposal> get proposalStream =>
      mqttService.proposalStream;

  Stream<String> get ackStream =>
      mqttService.ackStream;

  Stream<AppMqttState> get connectionStream =>
      mqttService.connectionStream;

  AppMqttState get connectionState =>
      mqttService.connectionState;

  bool get isConnected => mqttService.isConnected;

  bool get isMeasurementStale {
    if (_latestSensor == null) return true;

    return DateTime.now()
            .difference(_latestSensor!.receivedAt)
            .inSeconds >
        30;
  }

  void _listenToMqtt() {
    _subscriptions.add(
      mqttService.sensorStream.listen((data) {
        _latestSensor = data;

        _measurements.add(data);

        if (_measurements.length > 60) {
          _measurements.removeAt(0);
        }

        if (!_measurementHistoryController.isClosed) {
          _measurementHistoryController.add(
            List.unmodifiable(_measurements),
          );
        }
      }),
    );

    _subscriptions.add(
      mqttService.energyStream.listen((data) {
        _latestEnergy = data;
      }),
    );

    _subscriptions.add(
      mqttService.decisionStream.listen((decision) {
        _decisions.insert(0, decision);

        if (_decisions.length > 100) {
          _decisions.removeLast();
        }
      }),
    );

    _subscriptions.add(
      mqttService.proposalStream.listen((proposal) {
        _latestProposal = proposal;
      }),
    );
  }

  Future<void> connect(MqttConfig config) {
    return mqttService.connect(config);
  }

  Future<void> disconnect() {
    return mqttService.disconnect();
  }

  Future<void> sendCommand(GreenhouseCommand command) {
    return mqttService.publishCommand(command);
  }

  Map<String, dynamic> buildAiContext() {
    return {
      'mesures': _latestSensor?.toJson(),
      'mesures_obsoletes': isMeasurementStale,
      'energie': _latestEnergy == null
          ? null
          : {
              'budget_wh': _latestEnergy!.budgetWh,
              'niveau': _latestEnergy!.level.name,
              'heure_sim': _latestEnergy!.simulatedHour,
            },
      'dernieres_decisions': _decisions
          .take(5)
          .map((decision) => {
                'explication': decision.explanation,
                'acceptees': decision.accepted
                    .map((item) => {
                          'agent': item.proposal.agent,
                          'action': item.proposal.action,
                          'justification':
                              item.proposal.justification,
                        })
                    .toList(),
                'refusees': decision.refused
                    .map((item) => {
                          'agent': item.proposal.agent,
                          'action': item.proposal.action,
                          'raison': item.reason,
                        })
                    .toList(),
              })
          .toList(),
    };
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }

    await _measurementHistoryController.close();
    await mqttService.dispose();
  }
}
