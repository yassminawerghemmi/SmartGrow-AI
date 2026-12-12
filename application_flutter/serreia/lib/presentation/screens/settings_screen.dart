
import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool demoMode = true;
  bool notificationsEnabled = true;
  bool soundEnabled = false;
  bool automaticControl = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
  body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Configuration',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          _buildSetting(
            icon: Icons.science_outlined,
            title: 'Mode démonstration',
            subtitle: 'Utiliser des données simulées',
            value: demoMode,
            onChanged: (value) {
              setState(() => demoMode = value);
            },
          ),

          _buildSetting(
            icon: Icons.notifications_outlined,
            title: 'Notifications',
            subtitle: 'Recevoir les alertes de la serre',
            value: notificationsEnabled,
            onChanged: (value) {
              setState(() => notificationsEnabled = value);
            },
          ),

          _buildSetting(
            icon: Icons.volume_up_outlined,
            title: 'Alertes sonores',
            subtitle: 'Activer le son des notifications',
            value: soundEnabled,
            onChanged: (value) {
              setState(() => soundEnabled = value);
            },
          ),

          const SizedBox(height: 24),

          const Text(
            'Gestion intelligente',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          _buildSetting(
            icon: Icons.auto_mode,
            title: 'Contrôle automatique',
            subtitle: 'Autoriser les décisions automatiques',
            value: automaticControl,
            onChanged: (value) {
              setState(() => automaticControl = value);
            },
          ),

          const SizedBox(height: 24),

          const Text(
            'À propos',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          Card(
            color: Colors.white,
            elevation: 0,
            child: const ListTile(
              leading: Icon(Icons.eco, color: Colors.green, size: 30),
              title: Text(
                'Serre IA',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('Application intelligente de gestion de serre\nVersion 1.0.0'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetting({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: SwitchListTile(
        secondary: Icon(icon, color: Colors.green, size: 26),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        value: value,
        activeThumbColor: Colors.green,
        onChanged: onChanged,
      ),
    );
  }
}
