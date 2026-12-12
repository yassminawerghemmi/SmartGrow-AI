
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/mqtt_service.dart';
import '../../core/providers/greenhouse_controller_provider.dart';
import '../../data/models/mqtt_config.dart';
import '../../data/models/greenhouse_command.dart';

import '../widgets/connection_status.dart';
import '../widgets/sensor_card.dart';
import '../widgets/energy_card.dart';
import '../widgets/equipment_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  // CALCUL INDICATIF DE LA SANTÉ DE LA SERRE
  int _calculateHealthScore(dynamic sensor) {
    if (sensor == null) return 0;

    int score = 100;

    final temperature = sensor.temperature.toDouble();
    final humidity = sensor.humidity.toDouble();
    final soil = sensor.soilMoisture.toDouble();

    if (temperature < 18 || temperature > 32) {
      score -= 25;
    }

    if (humidity < 40 || humidity > 80) {
      score -= 20;
    }

    if (soil < 35 || soil > 70) {
      score -= 30;
    }

    return score.clamp(0, 100);
  }

  String _healthLabel(int score) {
    if (score >= 80) return 'Excellent';
    if (score >= 60) return 'Bon';
    if (score >= 40) return 'À surveiller';
    return 'Critique';
  }

  Color _healthColor(int score) {
    if (score >= 80) return Colors.green;
    if (score >= 60) return Colors.lightGreen;
    if (score >= 40) return Colors.orange;
    return Colors.red;
  }

  // TITRE DES SECTIONS
  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(
            icon,
            color: const Color(0xFF2E7D32),
            size: 22,
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF263238),
            ),
          ),
        ],
      ),
    );
  }

  // CARTE SANTÉ DE LA SERRE
  Widget _healthCard(dynamic sensor) {
    final score = _calculateHealthScore(sensor);
    final color = _healthColor(score);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            height: 82,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 76,
                  height: 76,
                  child: CircularProgressIndicator(
                    value: sensor == null ? 0 : score / 100,
                    strokeWidth: 8,
                    backgroundColor: const Color(0xFFE8F0E8),
                    valueColor:
                        AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                Text(
                  sensor == null ? '--' : '$score',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 18),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Greenhouse Health Score',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  sensor == null
                      ? 'En attente des mesures'
                      : _healthLabel(score),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: sensor == null ? Colors.grey : color,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Évaluation indicative selon les capteurs',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),

          Icon(
            Icons.eco,
            color: color,
            size: 30,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final greenhouse = ref.watch(greenhouseControllerProvider);
    final controller =
        ref.read(greenhouseControllerProvider.notifier);

    final sensor = greenhouse.sensor;

    // ENVOI DES COMMANDES
    Future<void> sendCommand({
      required String action,
      int? duration,
    }) async {
      try {
        final command = GreenhouseCommand.create(
          action: action,
          durationSeconds: duration,
        );

        await controller.sendConfirmedCommand(command);

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${command.label} : commande envoyée',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur : $error'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }

    final canControl = greenhouse.isConnected &&
        !greenhouse.demoMode &&
        !greenhouse.isSendingCommand;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),

      // APPBAR SUPPRIMÉE :
      // Le titre et la notification sont maintenant
      // uniquement dans la barre supérieure de main.dart.

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // BIENVENUE
            const Text(
              'Bonjour ! 🌱',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: Color(0xFF263238),
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Voici l’état actuel de votre serre intelligente.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 20),

            // CONNEXION MQTT
            ConnectionStatus(
              connected: greenhouse.isConnected,
              demoMode: greenhouse.demoMode,
            ),

            const SizedBox(height: 12),

            if (!greenhouse.demoMode &&
                !greenhouse.isConnected)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: greenhouse.connectionState ==
                          AppMqttState.connecting
                      ? null
                      : () async {
                          try {
                            await controller.connect(
                              const MqttConfig(),
                            );

                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Connexion MQTT réussie.',
                                  ),
                                ),
                              );
                            }
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Erreur MQTT : $error',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  icon: const Icon(Icons.wifi),
                  label: Text(
                    greenhouse.connectionState ==
                            AppMqttState.connecting
                        ? 'Connexion en cours...'
                        : 'Connecter la serre',
                  ),
                ),
              ),

            if (greenhouse.isConnected)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await controller.disconnect();
                  },
                  icon: const Icon(Icons.wifi_off),
                  label: const Text('Déconnecter'),
                ),
              ),

            if (greenhouse.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  greenhouse.errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),

            const SizedBox(height: 24),

            // SANTÉ DE LA SERRE
            _sectionTitle(
              'Santé de la serre',
              Icons.favorite,
            ),

            _healthCard(sensor),

            const SizedBox(height: 24),

            // CAPTEURS
            _sectionTitle(
              'Vue d’ensemble',
              Icons.dashboard_outlined,
            ),

            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.85,
              ),
              children: [
                SensorCard(
                  title: 'Température',
                  value: sensor?.temperature ?? 0,
                  maxValue: 50,
                  unit: '°C',
                  color: Colors.orange,
                  icon: Icons.thermostat,
                ),

                SensorCard(
                  title: 'Humidité air',
                  value: sensor?.humidity ?? 0,
                  maxValue: 100,
                  unit: '%',
                  color: Colors.blue,
                  icon: Icons.water_drop,
                ),

                SensorCard(
                  title: 'Humidité sol',
                  value: sensor?.soilMoisture ?? 0,
                  maxValue: 100,
                  unit: '%',
                  color: Colors.green,
                  icon: Icons.grass,
                ),
              ],
            ),

            if (sensor == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'En attente des premières mesures...',
                  style: TextStyle(color: Colors.grey),
                ),
              ),

            if (sensor != null && greenhouse.isStale)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Attention : les dernières mesures datent de plus de 30 secondes.',
                  style: TextStyle(color: Colors.orange),
                ),
              ),

            const SizedBox(height: 24),

            // BUDGET ÉNERGÉTIQUE
            _sectionTitle(
              'Budget énergétique',
              Icons.bolt,
            ),

            EnergyCard(
              budgetWh: greenhouse.energy?.budgetWh ?? 80,
              maxBudgetWh: 100,
              level: greenhouse.energy?.level.name ?? 'ok',
            ),

            const SizedBox(height: 24),

            // ÉQUIPEMENTS
            _sectionTitle(
              'Équipements',
              Icons.settings_outlined,
            ),

            // POMPE À EAU
            EquipmentCard(
              title: 'Pompe à eau',
              subtitle: sensor == null
                  ? 'En attente des données'
                  : sensor.pumpOn
                      ? 'Pompe activée'
                      : 'Pompe arrêtée',
              icon: Icons.water,
              isActive: sensor?.pumpOn ?? false,
              color: Colors.blue,
            ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canControl
                    ? () {
                        final isOn = sensor?.pumpOn ?? false;

                        sendCommand(
                          action: isOn
                              ? 'pompe_off'
                              : 'pompe_on',
                          duration: isOn ? null : 20,
                        );
                      }
                    : null,
                icon: Icon(
                  sensor?.pumpOn == true
                      ? Icons.power_settings_new
                      : Icons.water_drop,
                ),
                label: Text(
                  sensor?.pumpOn == true
                      ? 'Arrêter la pompe'
                      : 'Activer la pompe (20 s)',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(14),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // VENTILATEUR
            EquipmentCard(
              title: 'Ventilateur',
              subtitle: sensor == null
                  ? 'En attente des données'
                  : sensor.fanOn
                      ? 'Ventilateur actif'
                      : 'Ventilateur arrêté',
              icon: Icons.air,
              isActive: sensor?.fanOn ?? false,
              color: Colors.green,
            ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canControl
                    ? () {
                        final isOn = sensor?.fanOn ?? false;

                        sendCommand(
                          action: isOn
                              ? 'ventilo_off'
                              : 'ventilo_on',
                          duration: isOn ? null : 300,
                        );
                      }
                    : null,
                icon: Icon(
                  sensor?.fanOn == true
                      ? Icons.power_settings_new
                      : Icons.air,
                ),
                label: Text(
                  sensor?.fanOn == true
                      ? 'Arrêter le ventilateur'
                      : 'Activer le ventilateur (5 min)',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(14),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // DERNIÈRE MISE À JOUR
            Center(
              child: Text(
                sensor == null
                    ? 'Aucune mesure reçue'
                    : 'Dernière mise à jour : '
                        '${sensor.receivedAt.hour.toString().padLeft(2, '0')}:'
                        '${sensor.receivedAt.minute.toString().padLeft(2, '0')}:'
                        '${sensor.receivedAt.second.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
