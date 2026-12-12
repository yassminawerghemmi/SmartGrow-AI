#!/usr/bin/env python3
"""
Agent IRRIGATION : surveille l'humidité du sol et PROPOSE un arrosage.
Il ne décide pas seul : le superviseur accepte ou refuse (limites, énergie, sécurité).

  lit      <PREFIX>/mesures
  publie   <PREFIX>/agents/propositions
  (--direct : envoie aussi l'ordre sur <PREFIX>/cmd, pour tester l'agent seul)
"""
import argparse
import json
import time

from outils import ajouter_args_mqtt, creer_client, ecrire_journal


class AgentIrrigation:
    def __init__(self, seuil_bas=35.0, duree_s=20, delai_min_s=60):
        self.seuil_bas = seuil_bas        # sol plus sec que ce seuil : on propose d'arroser
        self.duree_s = duree_s
        self.delai_min_s = delai_min_s    # pas deux propositions trop rapprochées
        self.derniere = -1e9

    def decider(self, mesure, maintenant):
        """Retourne (proposition, commande) ou None."""
        sol = mesure.get("sol")
        if not isinstance(sol, (int, float)) or not 0 <= sol <= 100:
            print(f"  ! mesure de sol aberrante ignorée : {sol}", flush=True)
            return None
        if mesure.get("pompe"):                       # déjà en train d'arroser
            return None
        if maintenant - self.derniere < self.delai_min_s:
            return None
        if sol < self.seuil_bas:
            self.derniere = maintenant
            return (
                {"agent": "irrigation", "action": "pompe_on", "duree_s": self.duree_s,
                 "priorite": 3 if sol < 20 else 2,
                 "justification": f"Sol à {sol:.0f} % < seuil {self.seuil_bas:.0f} %"},
                {"pompe": "on", "duree_s": self.duree_s},
            )
        return None


def main():
    ap = argparse.ArgumentParser(description="Agent irrigation")
    ajouter_args_mqtt(ap)
    ap.add_argument("--seuil-bas", type=float, default=35.0)
    ap.add_argument("--duree", type=int, default=20)
    ap.add_argument("--delai-min-s", type=float, default=60.0, help="délai minimal entre deux propositions")
    ap.add_argument("--direct", action="store_true", help="envoyer l'ordre sans superviseur (test)")
    args = ap.parse_args()

    agent = AgentIrrigation(args.seuil_bas, args.duree, args.delai_min_s)
    t_mes, t_prop, t_cmd = (f"{args.prefix}/mesures", f"{args.prefix}/agents/propositions",
                            f"{args.prefix}/cmd")

    def sur_message(topic, m):
        resultat = agent.decider(m, time.time())
        if not resultat:
            return
        proposition, commande = resultat
        print(f"[irrigation] PROPOSE : {proposition['justification']}", flush=True)
        client.publish(t_prop, json.dumps(proposition, ensure_ascii=False))
        if args.direct:
            client.publish(t_cmd, json.dumps(commande))
        ecrire_journal("journal_irrigation.jsonl", proposition)

    client = creer_client(args, "irrigation", [t_mes], sur_message)
    try:
        client.loop_forever()
    except KeyboardInterrupt:
        print("\n[irrigation] arrêté")


if __name__ == "__main__":
    main()
