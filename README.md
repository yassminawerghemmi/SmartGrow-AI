# 🌱 SmartGrow AI – Intelligent Multi-Agent Greenhouse

## Présentation

SmartGrow AI est une solution intelligente de gestion de serre agricole basée sur l'Internet des objets (IoT), l'intelligence artificielle et les systèmes multi-agents.

Elle permet de surveiller les conditions environnementales, d'automatiser l'irrigation et la ventilation et d'interagir avec la serre à travers un assistant intelligent vocal et textuel.

**Tagline :** L'intelligence multi-agents au service de l'agriculture intelligente.

## Architecture du projet

- **Application mobile :** Flutter et Dart.
- **Système embarqué :** ESP32.
- **Communication IoT :** MQTT avec HiveMQ.
- **Backend intelligent :** Python.
- **Système multi-agents :** agents Climat, Irrigation, Énergie et Superviseur.
- **Assistant IA :** Groq API.
- **Stockage historique :** SQLite.
- **Visualisation :** tableaux de bord et graphiques.

## Agents intelligents

- **Agent Climat :** surveille la température et contrôle la ventilation.
- **Agent Irrigation :** analyse l'humidité du sol et propose l'arrosage.
- **Agent Énergie :** surveille le budget énergétique disponible.
- **Agent Superviseur :** coordonne les propositions et valide les commandes selon les règles de sécurité.

## Fonctionnalités

- Surveillance des capteurs en temps réel.
- Contrôle intelligent de la pompe et du ventilateur.
- Système multi-agents avec superviseur.
- Assistant conversationnel et vocal.
- Détection et analyse des maladies des plantes à partir d'images.
- Historique des mesures et tableaux de bord.

## Organisation

- `application_flutter/` : application mobile.
- `agents_python/` : agents intelligents et superviseur.
- `firmware_esp32/` : programme embarqué.
- `documentation/` : documentation technique.

## Objectif

Développer une serre agricole intelligente, autonome et optimisée grâce à l'intelligence artificielle et à la coopération entre agents.
