
import 'package:flutter/material.dart';

class DecisionsScreen extends StatelessWidget {
  const DecisionsScreen({super.key});

  static const List<Map<String, dynamic>> decisions = [
    {
      'agent': 'Agent Climat',
      'action': 'Activation du ventilateur',
      'description':
          'La température est élevée. Le ventilateur a été activé pendant 5 minutes.',
      'time': '14:02',
      'status': 'Approuvée',
      'icon': Icons.air,
      'color': Colors.orange,
    },
    {
      'agent': 'Agent Irrigation',
      'action': 'Arrosage reporté',
      'description':
          'L’humidité du sol est suffisante. Aucun arrosage nécessaire.',
      'time': '13:55',
      'status': 'Reportée',
      'icon': Icons.water_drop,
      'color': Colors.blue,
    },
    {
      'agent': 'Agent Énergie',
      'action': 'Analyse énergétique',
      'description':
          'Le budget énergétique est de 80 Wh. Consommation surveillée.',
      'time': '13:45',
      'status': 'Terminée',
      'icon': Icons.battery_charging_full,
      'color': Colors.green,
    },
    {
      'agent': 'Agent Superviseur',
      'action': 'Validation des actions',
      'description':
          'Les actions proposées ont été vérifiées selon les règles de sécurité.',
      'time': '13:40',
      'status': 'Validée',
      'icon': Icons.psychology,
      'color': Colors.purple,
    },
  ];

  Color getStatusColor(String status) {
    switch (status) {
      case 'Approuvée':
      case 'Validée':
      case 'Terminée':
        return Colors.green;
      case 'Reportée':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Décisions IA',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Résumé
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activité des agents',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 16),
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceAround,
                    children: [
                      _SummaryItem(
                        number: '4',
                        label: 'Agents',
                        color: Colors.blue,
                      ),
                      _SummaryItem(
                        number: '3',
                        label: 'Actions',
                        color: Colors.green,
                      ),
                      _SummaryItem(
                        number: '1',
                        label: 'Reportée',
                        color: Colors.orange,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Historique des décisions',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 15),

            ...decisions.map((decision) {
              final color = decision['color'] as Color;
              final status = decision['status'] as String;

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              color.withValues(alpha: 0.12),
                          child: Icon(
                            decision['icon'] as IconData,
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            decision['agent'] as String,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          decision['time'] as String,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    Text(
                      decision['action'] as String,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Text(
                      decision['description'] as String,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.grey,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 14),

                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: getStatusColor(status)
                              .withValues(alpha: 0.12),
                          borderRadius:
                              BorderRadius.circular(20),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            color: getStatusColor(status),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String number;
  final String label;
  final Color color;

  const _SummaryItem({
    required this.number,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          number,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
