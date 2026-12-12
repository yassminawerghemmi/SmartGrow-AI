
enum EnergyLevel {
  ok,
  bas,
  critique,
  inconnu;

  static EnergyLevel fromString(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'ok':
        return EnergyLevel.ok;
      case 'bas':
        return EnergyLevel.bas;
      case 'critique':
        return EnergyLevel.critique;
      default:
        return EnergyLevel.inconnu;
    }
  }

  String get label {
    switch (this) {
      case EnergyLevel.ok:
        return 'Énergie suffisante';
      case EnergyLevel.bas:
        return 'Énergie basse';
      case EnergyLevel.critique:
        return 'Énergie critique';
      case EnergyLevel.inconnu:
        return 'Inconnu';
    }
  }
}

class EnergyData {
  final double budgetWh;
  final EnergyLevel level;
  final double simulatedHour;
  final DateTime receivedAt;

  const EnergyData({
    required this.budgetWh,
    required this.level,
    required this.simulatedHour,
    required this.receivedAt,
  });

  factory EnergyData.fromJson(
    Map<String, dynamic> json,
  ) {
    return EnergyData(
      budgetWh: _number(json['budget_wh']),
      level: EnergyLevel.fromString(json['niveau']),
      simulatedHour: _number(json['heure_sim']),
      receivedAt: DateTime.now(),
    );
  }

  static double _number(dynamic value) {
    if (value is num && value.isFinite) {
      return value.toDouble();
    }
    return 0.0;
  }
}
