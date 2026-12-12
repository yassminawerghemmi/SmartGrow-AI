
class AgentProposal {
  final String agent;
  final String action;
  final int durationSeconds;
  final int priority;
  final String justification;

  const AgentProposal({
    required this.agent,
    required this.action,
    required this.durationSeconds,
    required this.priority,
    required this.justification,
  });

  factory AgentProposal.fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentProposal(
      agent: _safeText(json['agent'], 'inconnu'),
      action: _safeText(json['action'], 'inconnue'),
      durationSeconds: _safeInt(json['duree_s']),
      priority: _safeInt(json['priorite']),
      justification: _safeText(
        json['justification'],
        'Aucune justification',
      ),
    );
  }

  static String _safeText(
    dynamic value,
    String fallback,
  ) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return fallback;
  }

  static int _safeInt(dynamic value) {
    if (value is num && value.isFinite) {
      return value.toInt();
    }
    return 0;
  }
}
