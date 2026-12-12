#!/usr/bin/env python3
"""
Agent ÉNERGIE (simulé) : tient un budget énergétique virtuel et publie son niveau.
  production : mini-panneau solaire simulé (jour 6 h-18 h, 10 W au maximum)
  consommation : 0,5 W de base + 5 W pompe + 2 W ventilateur
Niveaux : ok (>= 25 Wh), bas (< 25 Wh), critique (< 10 Wh)

  lit      <PREFIX>/mesures
  publie   <PREFIX>/agents/energie
"""
import argparse
import json
import math
import time

from outils import ajouter_args_mqtt, creer_client


class AgentEnergie:
    def __init__(self, budget_initial=80.0, capacite=100.0, accel=60.0, heure_debut=8.0,
                 seuil_bas=25.0, seuil_critique=10.0):
        self.budget = budget_initial
        self.capacite = capacite
        self.accel = accel              # 60 : 1 s réelle = 1 min simulée
        self.heure = heure_debut
        self.seuil_bas, self.seuil_critique = seuil_bas, seuil_critique
        self.dernier_t = None

    def mise_a_jour(self, mesure, maintenant):
        if self.dernier_t is not None:
            dt_sim = min(maintenant - self.dernier_t, 30) * self.accel      # secondes simulées
            prod_w = 10 * max(0.0, math.sin(math.pi * (self.heure - 6) / 12))
            conso_w = 0.5 + (5 if mesure.get("pompe") else 0) + (2 if mesure.get("ventilo") else 0)
            self.budget = min(self.capacite, max(0.0, self.budget + (prod_w - conso_w) * dt_sim / 3600))
            self.heure = (self.heure + dt_sim / 3600) % 24
        self.dernier_t = maintenant
        return self.etat()

    def niveau(self):
        if self.budget < self.seuil_critique:
            return "critique"
        return "bas" if self.budget < self.seuil_bas else "ok"

    def etat(self):
        return {"budget_wh": round(self.budget, 1), "niveau": self.niveau(),
                "heure_sim": round(self.heure, 2)}


def main():
    ap = argparse.ArgumentParser(description="Agent énergie (simulé)")
    ajouter_args_mqtt(ap)
    ap.add_argument("--budget-initial", type=float, default=80.0, help="Wh (essayer 8 pour tester)")
    ap.add_argument("--accel", type=float, default=60.0)
    ap.add_argument("--heure-debut", type=float, default=8.0)
    args = ap.parse_args()

    agent = AgentEnergie(args.budget_initial, accel=args.accel, heure_debut=args.heure_debut)
    t_mes, t_en = f"{args.prefix}/mesures", f"{args.prefix}/agents/energie"
    dernier_niveau = [None]

    def sur_message(topic, m):
        etat = agent.mise_a_jour(m, time.time())
        client.publish(t_en, json.dumps(etat))
        if etat["niveau"] != dernier_niveau[0]:
            print(f"[energie] budget {etat['budget_wh']} Wh -> niveau {etat['niveau'].upper()}", flush=True)
            dernier_niveau[0] = etat["niveau"]

    client = creer_client(args, "energie", [t_mes], sur_message)
    try:
        client.loop_forever()
    except KeyboardInterrupt:
        print("\n[energie] arrêté")


if __name__ == "__main__":
    main()
