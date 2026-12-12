
import 'agent_proposal.dart';

class AcceptedProposal {
  final AgentProposal proposal;
  final Map<String, dynamic> command;

  const AcceptedProposal({
    required this.proposal,
    required this.command,
  });

  factory AcceptedProposal.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawProposal = json['proposition'];
    final rawCommand = json['commande'];

    return AcceptedProposal(
      proposal: AgentProposal.fromJson(
        rawProposal is Map
            ? Map<String, dynamic>.from(rawProposal)
            : <String, dynamic>{},
      ),
      command: rawCommand is Map
          ? Map<String, dynamic>.from(rawCommand)
          : <String, dynamic>{},
    );
  }
}

class RefusedProposal {
  final AgentProposal proposal;
  final String reason;

  const RefusedProposal({
    required this.proposal,
    required this.reason,
  });

  factory RefusedProposal.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawProposal = json['proposition'];

    return RefusedProposal(
      proposal: AgentProposal.fromJson(
        rawProposal is Map
            ? Map<String, dynamic>.from(rawProposal)
            : <String, dynamic>{},
      ),
      reason: json['raison'] is String
          ? json['raison'] as String
          : 'Motif non précisé',
    );
  }
}

class AgentDecision {
  final int proposalCount;
  final List<AcceptedProposal> accepted;
  final List<RefusedProposal> refused;
  final String explanation;
  final double latencySeconds;
  final DateTime receivedAt;

  const AgentDecision({
    required this.proposalCount,
    required this.accepted,
    required this.refused,
    required this.explanation,
    required this.latencySeconds,
    required this.receivedAt,
  });

  factory AgentDecision.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawAccepted = json['acceptees'];
    final rawRefused = json['refusees'];

    return AgentDecision(
      proposalCount: _toInt(json['nb_propositions']),
      accepted: _parseList<AcceptedProposal>(
        rawAccepted,
        AcceptedProposal.fromJson,
      ),
      refused: _parseList<RefusedProposal>(
        rawRefused,
        RefusedProposal.fromJson,
      ),
      explanation: json['explication'] is String
          ? json['explication'] as String
          : '',
      latencySeconds: _toDouble(
        json['latence_decision_s'],
      ),
      receivedAt: DateTime.now(),
    );
  }

  static List<T> _parseList<T>(
    dynamic value,
    T Function(Map<String, dynamic>) parser,
  ) {
    if (value is! List) return [];

    final result = <T>[];

    for (final item in value) {
      if (item is Map) {
        try {
          result.add(
            parser(Map<String, dynamic>.from(item)),
          );
        } catch (_) {
          // Ignorer uniquement l'élément invalide.
        }
      }
    }

    return result;
  }

  static int _toInt(dynamic value) {
    return value is num && value.isFinite
        ? value.toInt()
        : 0;
  }

  static double _toDouble(dynamic value) {
    return value is num && value.isFinite
        ? value.toDouble()
        : 0.0;
  }
}
