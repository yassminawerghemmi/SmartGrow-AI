
import 'dart:async';
import 'dart:math';

import '../models/sensor_data.dart';
import '../models/energy_data.dart';
import '../models/agent_decision.dart';
import '../models/agent_proposal.dart';

class DemoService {
  final Random _random = Random();

  Timer? _timer;

  final _sensorController =
      StreamController<SensorData>.broadcast();

  final _energyController =
      StreamController<EnergyData>.broadcast();

  final _decisionController =
      StreamController<AgentDecision>.broadcast();

  final _proposalController =
      StreamController<AgentProposal>.broadcast();

  double _temperature = 24;
  double _humidity = 55;
  double _soil = 48;
  double _energy = 100;

  bool _pumpOn = false;
  bool _fanOn = false;

  int _counter = 0;

  Stream<SensorData> get sensorStream =>
      _sensorController.stream;

  Stream<EnergyData> get energyStream =>
      _energyController.stream;

  Stream<AgentDecision> get decisionStream =>
      _decisionController.stream;

  Stream<AgentProposal> get proposalStream =>
      _proposalController.stream;

  bool get isRunning => _timer?.isActive ?? false;

  void start() {
    if (isRunning) return;

    // Générer immédiatement les premières données.
    _generateData();

    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _generateData(),
    );
  }

  void _generateData() {
    if (_sensorController.isClosed) return;

    _counter++;

 _temperature = (
  _temperature +
  (_random.nextDouble() - 0.5) * 1.5
).clamp(18.0, 34.0).toDouble();

_humidity = (
  _humidity +
  (_random.nextDouble() - 0.5) * 4
).clamp(25.0, 90.0).toDouble();

_soil = (
  _soil - _random.nextDouble() * 2 + 0.5
).clamp(10.0, 90.0).toDouble();

_energy = max(
  0.0,
  _energy - _random.nextDouble() * 0.8,
).toDouble();

    // Simulation des équipements.
    _fanOn = _temperature > 29;
    _pumpOn = _soil < 30 && _energy > 15;

    _sensorController.add(
      SensorData.fromJson({
        'temp': _temperature,
        'hum': _humidity,
        'sol': _soil,
        'pompe': _pumpOn ? 1 : 0,
        'ventilo': _fanOn ? 1 : 0,
      }),
    );

    final energyLevel = _energy < 15
        ? 'critique'
        : _energy < 35
            ? 'bas'
            : 'ok';

    _energyController.add(
      EnergyData.fromJson({
        'budget_wh': _energy,
        'niveau': energyLevel,
        'heure_sim': 8 + (_counter * 5 / 3600),
      }),
    );

    _generateDecision();
  }

  void _generateDecision() {
    final shouldGenerate = _random.nextInt(3) == 0;

    if (!shouldGenerate) return;

    final fanAction = _temperature > 29;
    final pumpAction = _soil < 30;

    final agent = fanAction ? 'climat' : 'irrigation';

    final action = fanAction
        ? 'ventilo_on'
        : pumpAction
            ? 'pompe_on'
            : 'ventilo_off';

    final duration = fanAction ? 300 : 20;

    final proposalJson = {
      'agent': agent,
      'action': action,
      'duree_s': duration,
      'priorite': 2,
      'justification': fanAction
          ? 'Température élevée détectée.'
          : 'Humidité du sol insuffisante.',
    };

    _proposalController.add(
      AgentProposal.fromJson(proposalJson),
    );

    _decisionController.add(
      AgentDecision.fromJson({
        'nb_propositions': 1,
        'acceptees': [
          {
            'proposition': proposalJson,
            'commande': {
              fanAction ? 'ventilo' : 'pompe': 'on',
              'duree_s': duration,
            },
          }
        ],
        'refusees': [],
        'explication':
            'Décision simulée par le système multi-agents.',
        'latence_decision_s': 1.2,
      }),
    );
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> dispose() async {
    stop();

    await _sensorController.close();
    await _energyController.close();
    await _decisionController.close();
    await _proposalController.close();
  }
}
