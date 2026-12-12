
enum GreenhouseAction {
  pumpOn,
  pumpOff,
  fanOn,
  fanOff,
}

class GreenhouseCommand {
  final GreenhouseAction action;
  final int? durationSeconds;

  const GreenhouseCommand._({
    required this.action,
    this.durationSeconds,
  });

  factory GreenhouseCommand.create({
    required String action,
    int? durationSeconds,
  }) {
    final parsedAction = switch (action) {
      'pompe_on' => GreenhouseAction.pumpOn,
      'pompe_off' => GreenhouseAction.pumpOff,
      'ventilo_on' => GreenhouseAction.fanOn,
      'ventilo_off' => GreenhouseAction.fanOff,
      _ => throw ArgumentError('Action non autorisée.'),
    };

    final requiresDuration =
        parsedAction == GreenhouseAction.pumpOn ||
        parsedAction == GreenhouseAction.fanOn;

    if (requiresDuration) {
      final maxDuration =
          parsedAction == GreenhouseAction.pumpOn ? 30 : 600;

      if (durationSeconds == null ||
          durationSeconds < 1 ||
          durationSeconds > maxDuration) {
        throw ArgumentError(
          'Durée invalide. Maximum : $maxDuration secondes.',
        );
      }
    }

    return GreenhouseCommand._(
      action: parsedAction,
      durationSeconds: requiresDuration ? durationSeconds : null,
    );
  }

  Map<String, dynamic> toJson() {
    switch (action) {
      case GreenhouseAction.pumpOn:
        return {
          'pompe': 'on',
          'duree_s': durationSeconds,
        };

      case GreenhouseAction.pumpOff:
        return {'pompe': 'off'};

      case GreenhouseAction.fanOn:
        return {
          'ventilo': 'on',
          'duree_s': durationSeconds,
        };

      case GreenhouseAction.fanOff:
        return {'ventilo': 'off'};
    }
  }

  String get label {
    switch (action) {
      case GreenhouseAction.pumpOn:
        return 'Activer la pompe';
      case GreenhouseAction.pumpOff:
        return 'Arrêter la pompe';
      case GreenhouseAction.fanOn:
        return 'Activer le ventilateur';
      case GreenhouseAction.fanOff:
        return 'Arrêter le ventilateur';
    }
  }
}
