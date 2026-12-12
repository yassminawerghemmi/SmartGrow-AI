#!/usr/bin/env python3
"""
Lance les 4 agents en une seule commande : climat, irrigation, énergie, superviseur.
Exemple :  python lancer_tout.py --prefix serre_CHANGEZ_MOI_123
Arrêt : Ctrl+C
"""
import argparse
import subprocess
import sys
import threading

from outils import ajouter_args_mqtt


def lire(processus, nom):
    for ligne in processus.stdout:
        print(ligne.rstrip(), flush=True)


def main():
    ap = argparse.ArgumentParser(description="Lance tous les agents")
    ajouter_args_mqtt(ap)
    ap.add_argument("--llm", help="modèle Ollama pour les explications du superviseur")
    ap.add_argument("--accel", default="60", help="accélération de l'agent énergie (60 avec sim_serre.py)")
    ap.add_argument("--budget-initial", default="80")
    ap.add_argument("--delai-arrosage-s", default="300", help="délai minimal entre deux arrosages (superviseur)")
    ap.add_argument("--delai-agents", default="60", help="délai minimal entre deux propositions d'un agent")
    args = ap.parse_args()

    base = ["--prefix", args.prefix, "--host", args.host, "--port", str(args.port)]
    if args.user:
        base += ["--user", args.user, "--password", args.password or ""]

    commandes = {
        "climat": ["agent_climat.py", *base, "--proposer-seulement", "--delai-min-s", args.delai_agents],
        "irrigation": ["agent_irrigation.py", *base, "--delai-min-s", args.delai_agents],
        "energie": ["agent_energie.py", *base, "--accel", args.accel, "--budget-initial", args.budget_initial],
        "superviseur": ["superviseur.py", *base, "--delai-arrosage-s", args.delai_arrosage_s]
                       + (["--llm", args.llm] if args.llm else []),
    }
    procs = []
    for nom, cmd in commandes.items():
        p = subprocess.Popen([sys.executable, "-u", *cmd], stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True, encoding="utf-8")
        threading.Thread(target=lire, args=(p, nom), daemon=True).start()
        procs.append(p)
    print("Agents lancés (climat, irrigation, énergie, superviseur). Ctrl+C pour arrêter.", flush=True)
    try:
        for p in procs:
            p.wait()
    except KeyboardInterrupt:
        pass
    finally:
        for p in procs:
            p.terminate()
        print("Agents arrêtés.")


if __name__ == "__main__":
    main()
