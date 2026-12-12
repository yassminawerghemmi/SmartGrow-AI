
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'presentation/screens/dashboard_screen.dart';
import 'presentation/screens/analytics_screen.dart';
import 'presentation/screens/chat_screen.dart';
import 'presentation/screens/voice_screen.dart';
import 'presentation/screens/decisions_screen.dart';
import 'presentation/screens/settings_screen.dart';

void main() {
  runApp(
    const ProviderScope(
      child: SerreIAApp(),
    ),
  );
}

class SerreIAApp extends StatelessWidget {
  const SerreIAApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Serre IA',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
        colorSchemeSeed: Colors.green,
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  bool _menuVisible = false;

  // LES PAGES DE L'APPLICATION
  final List<Widget> _screens = const [
    DashboardScreen(),
    AnalyticsScreen(),
    ChatScreen(),
    VoiceScreen(),
    DecisionsScreen(),
    SettingsScreen(),
  ];

  // LES ÉLÉMENTS DU MENU
  final List<_MenuItem> _menuItems = const [
    _MenuItem('Accueil', Icons.dashboard_outlined),
    _MenuItem('Analyse', Icons.show_chart),
    _MenuItem('Chat IA', Icons.smart_toy_outlined),
    _MenuItem('Assistant vocal', Icons.mic_none),
    _MenuItem('Décisions des agents', Icons.psychology_outlined),
    _MenuItem('Paramètres', Icons.settings_outlined),
  ];

  // TITRE DYNAMIQUE SELON LA PAGE
  String get _currentPageTitle {
    switch (_selectedIndex) {
      case 0:
        return 'Accueil';
      case 1:
        return 'Analyse';
      case 2:
        return 'Chat IA';
      case 3:
        return 'Assistant vocal';
      case 4:
        return 'Décisions des agents';
      case 5:
        return 'Paramètres';
      default:
        return 'Accueil';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        child: Column(
          children: [
            // BARRE SUPÉRIEURE
            Container(
              height: 62,
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  // BOUTON MENU
                  IconButton(
                    tooltip: _menuVisible
                        ? 'Fermer le menu'
                        : 'Ouvrir le menu',
                    onPressed: () {
                      setState(() {
                        _menuVisible = !_menuVisible;
                      });
                    },
                    icon: Icon(
                      _menuVisible ? Icons.close : Icons.menu,
                      color: Colors.green,
                      size: 27,
                    ),
                  ),

                  const SizedBox(width: 5),

                  // TITRE DYNAMIQUE
                  Expanded(
                    child: Text(
                      _currentPageTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  ),

                  // NOTIFICATIONS
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Notifications bientôt disponibles',
                          ),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: Colors.green,
                      size: 27,
                    ),
                  ),
                ],
              ),
            ),

            // CONTENU PRINCIPAL
            Expanded(
              child: Stack(
                children: [
                  // ÉCRAN ACTUEL : DIMENSIONS INCHANGÉES
                  Positioned.fill(
                    child: IndexedStack(
                      index: _selectedIndex,
                      children: _screens,
                    ),
                  ),

                  // FOND SOMBRE DERRIÈRE LE MENU
                  if (_menuVisible)
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _menuVisible = false;
                          });
                        },
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.25),
                        ),
                      ),
                    ),

                  // MENU LATÉRAL EN SUPERPOSITION
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOut,
                    top: 0,
                    bottom: 0,
                    left: _menuVisible ? 0 : -250,
                    width: 250,
                    child: Material(
                      color: Colors.white,
                      elevation: 12,
                      child: _buildSideMenu(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // CONSTRUCTION DU MENU LATÉRAL
  Widget _buildSideMenu() {
    return Column(
      children: [
        const SizedBox(height: 20),

        // EN-TÊTE DU MENU
        const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 12,
          ),
          child: Row(
            children: [
              Icon(
                Icons.eco_outlined,
                color: Colors.green,
                size: 25,
              ),
              SizedBox(width: 10),
              Text(
                'Navigation',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),

        const Divider(),

        // RUBRIQUES
        ...List.generate(_menuItems.length, (index) {
          final item = _menuItems[index];
          final selected = _selectedIndex == index;

          return Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 5,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                setState(() {
                  _selectedIndex = index;
                  _menuVisible = false;
                });
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFE8F5E9)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      item.icon,
                      color: selected
                          ? Colors.green
                          : Colors.grey.shade600,
                      size: 22,
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: selected
                              ? Colors.green.shade800
                              : Colors.black87,
                        ),
                      ),
                    ),

                    if (selected)
                      const Icon(
                        Icons.circle,
                        color: Colors.green,
                        size: 8,
                      ),
                  ],
                ),
              ),
            ),
          );
        }),

        const Spacer(),

        const Divider(),

        const Padding(
          padding: EdgeInsets.all(15),
          child: Text(
            'Smart Greenhouse',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey,
            ),
          ),
        ),
      ],
    );
  }
}

// MODÈLE DES ÉLÉMENTS DU MENU
class _MenuItem {
  final String title;
  final IconData icon;

  const _MenuItem(this.title, this.icon);
}
