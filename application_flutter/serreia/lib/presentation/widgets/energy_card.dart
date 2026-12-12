
import 'package:flutter/material.dart';

class EnergyCard extends StatelessWidget {
  final double budgetWh;
  final double maxBudgetWh;
  final String level;

  const EnergyCard({
    super.key,
    required this.budgetWh,
    required this.maxBudgetWh,
    required this.level,
  });

  @override
  Widget build(BuildContext context) {
    final double progress = maxBudgetWh > 0
        ? (budgetWh / maxBudgetWh).clamp(0.0, 1.0)
        : 0.0;

    final Color progressColor =
        level.toLowerCase() == 'ok'
            ? Colors.green
            : Colors.orange;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.battery_charging_full,
                color: Colors.green,
                size: 28,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Énergie disponible',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                level.toUpperCase(),
                style: TextStyle(
                  color: progressColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '${budgetWh.toStringAsFixed(0)} Wh / ${maxBudgetWh.toStringAsFixed(0)} Wh',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: Colors.grey.shade200,
              valueColor:
                  AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
        ],
      ),
    );
  }
}
