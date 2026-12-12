# Système multi-agents de la serre : mode d'emploi

## Les fichiers (à mettre TOUS dans le même dossier, par exemple `projet_serre`)

| Fichier | Rôle |
|---|---|
| `agent_climat.py` | Surveille la température, **propose** d'allumer/éteindre le ventilateur |
| `agent_irrigation.py` | Surveille l'humidité du sol, **propose** d'arroser |
| `agent_energie.py` | Budget d'énergie **simulé** (panneau solaire virtuel), publie le niveau : ok / bas / critique |
| `superviseur.py` | Reçoit les propositions, **arbitre les conflits**, applique les garde-fous, envoie les ordres et explique |
| `outils.py` | Fonctions communes (connexion MQTT, journal) |
| `lancer_tout.py` | Lance les 4 agents d'un coup |
| `sim_serre.py` | (fichier fourni avant) Simulateur de serre en Python, pour les tests longs. **Remplacez l'ancienne version par la nouvelle** (elle accepte maintenant `--prefix`) |

Aucune modification de `sketch.ino` n'est nécessaire.

## Schéma de fonctionnement
```
ESP32 / Wokwi ──mesures──► climat ─────┐
                          irrigation ──┼─propositions─► SUPERVISEUR ──cmd──► ESP32 / Wokwi
                          énergie ─────┘ (niveau)           │
                                                            └─► decisions (explication) + journal
```
Les agents ne commandent jamais directement : **seul le superviseur envoie les ordres.**

## Installation (une seule fois)
```
py -m pip install paho-mqtt
```
(Utilisez `python` à la place de `py` si cela fonctionne chez vous.)

## Lancement avec Wokwi (le plus simple)
1. Wokwi tourne (**Play**, avec `MQTT connecte`).
2. Dans le terminal de VS Code, dans le dossier du projet, lancez **avec votre PREFIX** (le même que dans `sketch.ino`) :
```
py lancer_tout.py --prefix serre_CHANGEZ_MOI_123
```
3. Vous voyez des lignes préfixées `[climat]`, `[irrigation]`, `[energie]`, `[superviseur]`. `Ctrl+C` arrête tout.

## Tests à faire dans Wokwi

| Action dans Wokwi | Ce que vous devez voir |
|---|---|
| Régler le DHT22 à **35 °C** | `climat` propose, `superviseur` accorde, **LED bleue** allumée |
| Remettre à **22 °C** | Le ventilateur est arrêté par l'agent climat |
| Potentiomètre vers **sec** (sol < 35 %) | `irrigation` propose, `superviseur` accorde, **LED rouge** allumée 20 s |
| Rester en sol sec | `irrigation` repropose : refus « dernier arrosage trop récent », puis après 3 arrosages « limite de 3 arrosages par jour atteinte » |
| Potentiomètre de humide à sec **très vite** (chute de plus de 40 points) | « capteur de sol suspect » : arrosage bloqué 60 s (c'est le test du faux message) |
| 35 °C **et** sol sec en même temps | Deux propositions arrivent ensemble : c'est un conflit, le superviseur les traite dans la même décision |
| Relancer avec `--budget-initial 20`, puis 35 °C et sol sec | Budget « bas » : **un seul** actionneur accordé (priorité la plus haute), l'autre « reporté » |
| Relancer avec `--budget-initial 5` | Budget « critique » : tout démarrage est refusé (sauf ventilateur si température ≥ 38 °C) |

Pour voir les décisions expliquées, ouvrez le client web HiveMQ et abonnez-vous à `VOTRE_PREFIX/#` : le topic `.../agents/decisions` contient l'explication de chaque décision.

## Lancement avec le simulateur Python (scénarios longs, évaluation)
Il faut un broker sur votre PC (Mosquitto installé et lancé). Deux terminaux :
```
py sim_serre.py --prefix serre --scenario canicule --accel 120 --period 1
py lancer_tout.py --prefix serre --host localhost --accel 120 --delai-arrosage-s 15 --delai-agents 4
```
Scénarios : `normal`, `canicule`, `sol_sec`, `energie_basse`, `capteur_bloque`.
Le temps du simulateur est accéléré : `--delai-agents` et `--delai-arrosage-s` doivent être réduits en conséquence (sinon ils correspondent à des heures simulées).

## Journaux (pour le rapport)
Créés dans le dossier où vous lancez les agents :
- `journal_superviseur.jsonl` : chaque décision (propositions, acceptées, refusées avec la raison, explication, **latence de décision**)
- `journal_irrigation.jsonl`, `journal_decisions.jsonl` : propositions de chaque agent

## Option : explications par un LLM local (Ollama)
1. Installez Ollama (ollama.com), puis `ollama pull qwen2.5:3b`.
2. Lancez : `py lancer_tout.py --prefix VOTRE_PREFIX --llm qwen2.5:3b`
3. Le superviseur demande au LLM d'**expliquer** chaque décision en 2 phrases (la durée est notée dans `latence_llm_s`). Si Ollama est absent, il utilise l'explication simple.

**Important pour la section Sécurité :** le LLM n'a aucun contrôle sur les actionneurs. Il ne fait qu'expliquer. Les décisions sont prises par des règles vérifiables (liste blanche, limites, énergie). Cette partie LLM n'a pas pu être testée avec un vrai Ollama : essayez-la en dernier.

## Règles du superviseur (à citer dans le rapport)
1. Liste blanche : seules les actions `ventilo_on/off` et `pompe_on/off` sont acceptées.
2. Limites : pompe 30 s maximum, 3 arrosages par jour, délai minimal entre deux arrosages, pas d'arrosage si le sol est déjà humide (> 80 %).
3. Capteur suspect : chute brutale du sol (> 40 points) : arrosage bloqué 60 s.
4. Énergie : critique = tout démarrage refusé (sauf urgence thermique ≥ 38 °C) ; bas = un seul actionneur (priorité la plus haute, à égalité : climat d'abord).
5. Arrêter un actionneur est toujours autorisé.

## Si ça ne marche pas
- **« IMPOSSIBLE de se connecter au broker »** : le broker n'est pas joignable. Avec Wokwi, vérifiez votre connexion Internet ; avec le simulateur Python, lancez Mosquitto.
- **Aucune ligne `temp=...`** : le PREFIX n'est pas identique à celui du sketch, ou Wokwi/simulateur n'est pas lancé.
- **Le ventilateur ne s'allume qu'après longtemps** : l'agent attend 60 s entre deux ordres. Réduisez avec `--delai-agents 10` pour les tests.

## Limites actuelles (à mentionner dans le rapport)
- Les agents décident par **règles** : le LLM n'intervient que pour l'explication. C'est volontaire (sûr et testable).
- L'énergie est **simulée** (aucun capteur réel).
- Le broker public HiveMQ n'est pas sécurisé : il est utilisé uniquement pour la simulation.
- Le superviseur arbitre les propositions reçues dans une fenêtre de 3 s.

## Comparaison demandée dans la fiche (à faire ensuite)
Mêmes scénarios avec : (1) seuils fixes, (2) un seul agent, (3) équipe de 4 agents. Mesurer : eau utilisée, temps dans la plage de confort, conflits résolus, temps de décision. Les journaux et `sim_serre.py` fournissent ces données.
