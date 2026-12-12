
#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
SUPERVISEUR MULTI-AGENTS - SERRE IA

Reçoit :
    <PREFIX>/mesures
    <PREFIX>/agents/energie
    <PREFIX>/agents/propositions

Publie :
    <PREFIX>/cmd
    <PREFIX>/agents/decisions

Règles :
1. Liste blanche des actions.
2. Pompe : 30 secondes maximum.
3. Maximum 3 arrosages par jour.
4. Délai minimum entre deux arrosages.
5. Protection contre les chutes suspectes du capteur de sol.
6. Protection énergétique.
7. Les arrêts restent toujours autorisés.
8. Le LLM explique uniquement les décisions.
"""

import argparse
import json
import threading
import time
import urllib.request

from outils import (
    ajouter_args_mqtt,
    creer_client,
    ecrire_journal,
)


ACTIONS = {
    "ventilo_on",
    "ventilo_off",
    "pompe_on",
    "pompe_off",
}

DUREE_MAX = {
    "pompe": 30,
    "ventilo": 600,
}

DUREE_DEFAUT = {
    "pompe": 20,
    "ventilo": 300,
}

ORDRE_AGENT = {
    "climat": 0,
    "irrigation": 1,
}


class Superviseur:

    def __init__(
        self,
        max_arrosages_jour=3,
        delai_arrosage_s=300,
        sol_max=80.0,
        saut_suspect=40.0,
    ):

        self.max_arrosages_jour = max_arrosages_jour
        self.delai_arrosage_s = delai_arrosage_s
        self.sol_max = sol_max
        self.saut_suspect = saut_suspect

        self.mesure = {}
        self.sol_precedent = None
        self.suspect_jusqua = 0.0

        # Energie inconnue au démarrage : sécurité activée.
        self.niveau_energie = "inconnu"
        self.budget_wh = None
        self.energie_recue = False

        self.arrosages = []

    # --------------------------------------------------
    # MISE A JOUR DES MESURES
    # --------------------------------------------------

    def maj_mesure(self, m, maintenant):

        sol = m.get("sol")

        if isinstance(sol, (int, float)) and 0 <= sol <= 100:

            if self.sol_precedent is not None:

                chute = self.sol_precedent - sol

                if chute > self.saut_suspect:

                    self.suspect_jusqua = maintenant + 60

                    print(
                        "[superviseur] ATTENTION : chute brutale "
                        f"du sol ({self.sol_precedent:.1f} -> "
                        f"{sol:.1f} %). Arrosage bloqué 60 secondes.",
                        flush=True,
                    )

            self.sol_precedent = sol

        self.mesure = m.copy()

    # --------------------------------------------------
    # MISE A JOUR ENERGIE
    # --------------------------------------------------

    def maj_energie(self, e):

        niveau = e.get("niveau")
        budget = e.get("budget_wh")

        if niveau not in ("ok", "bas", "critique"):
            return

        if not isinstance(budget, (int, float)):
            return

        if budget < 0:
            return

        self.niveau_energie = niveau
        self.budget_wh = float(budget)
        self.energie_recue = True

    # --------------------------------------------------
    # HISTORIQUE DES ARROSAGES
    # --------------------------------------------------

    def arrosages_aujourdhui(self, maintenant):

        jour = time.strftime(
            "%Y-%m-%d",
            time.localtime(maintenant),
        )

        return sum(
            1
            for t in self.arrosages
            if time.strftime(
                "%Y-%m-%d",
                time.localtime(t),
            ) == jour
        )

    # --------------------------------------------------
    # CREATION COMMANDE
    # --------------------------------------------------

    def commande(self, proposition):

        equipement, etat = proposition["action"].split("_")

        if etat == "off":
            return {
                equipement: "off"
            }

        duree = proposition.get(
            "duree_s",
            DUREE_DEFAUT[equipement],
        )

        if (
            not isinstance(duree, (int, float))
            or isinstance(duree, bool)
            or duree <= 0
        ):
            duree = DUREE_DEFAUT[equipement]

        duree = int(
            min(duree, DUREE_MAX[equipement])
        )

        return {
            equipement: "on",
            "duree_s": duree,
        }

    # --------------------------------------------------
    # ARBITRAGE DES PROPOSITIONS
    # --------------------------------------------------

    def arbitrer(self, batch, maintenant):

        acceptees = []
        refusees = []
        candidates = []

        for p in batch:

            if not isinstance(p, dict):
                continue

            action = p.get("action")
            agent = p.get("agent")

            # Vérification de la liste blanche.
            if action not in ACTIONS:

                refusees.append({
                    "proposition": p,
                    "raison": "Action non autorisée",
                })

                continue

            if agent not in ORDRE_AGENT:

                refusees.append({
                    "proposition": p,
                    "raison": "Agent non autorisé",
                })

                continue

            # Les arrêts sont toujours autorisés.
            if action.endswith("_off"):

                acceptees.append({
                    "proposition": p,
                    "commande": self.commande(p),
                })

                continue

            # ------------------------------------------
            # SECURITE IRRIGATION
            # ------------------------------------------

            if action == "pompe_on":

                sol = self.mesure.get("sol")

                if maintenant < self.suspect_jusqua:

                    refusees.append({
                        "proposition": p,
                        "raison": "Capteur sol suspect",
                    })

                    continue

                if not isinstance(sol, (int, float)) or not 0 <= sol <= 100:

                    refusees.append({
                        "proposition": p,
                        "raison": "Mesure du sol indisponible ou invalide",
                    })

                    continue

                if self.arrosages_aujourdhui(maintenant) >= self.max_arrosages_jour:

                    refusees.append({
                        "proposition": p,
                        "raison": "Limite quotidienne atteinte",
                    })

                    continue

                dernier = (
                    self.arrosages[-1]
                    if self.arrosages
                    else -1e9
                )

                if maintenant - dernier < self.delai_arrosage_s:

                    refusees.append({
                        "proposition": p,
                        "raison": "Délai entre deux arrosages non respecté",
                    })

                    continue

                if sol > self.sol_max:

                    refusees.append({
                        "proposition": p,
                        "raison": f"Sol déjà humide ({sol:.1f} %)",
                    })

                    continue

            candidates.append(p)

        # ----------------------------------------------
        # ARBITRAGE ENERGETIQUE
        # ----------------------------------------------

        temp = self.mesure.get("temp")

        # Energie inconnue : aucun démarrage autorisé.
        if not self.energie_recue:

            for p in candidates:

                refusees.append({
                    "proposition": p,
                    "raison": "État énergétique non reçu",
                })

            candidates = []

        elif self.niveau_energie == "critique":

            restantes = []

            for p in candidates:

                urgence = (
                    p["action"] == "ventilo_on"
                    and isinstance(temp, (int, float))
                    and temp >= 38
                )

                if urgence:

                    acceptees.append({
                        "proposition": p,
                        "commande": self.commande(p),
                        "note": "Urgence thermique",
                    })

                else:

                    refusees.append({
                        "proposition": p,
                        "raison": "Budget énergétique critique",
                    })

            candidates = restantes

        elif self.niveau_energie == "bas" and candidates:

            candidates.sort(
                key=lambda p: (
                    -(p.get("priorite", 0)),
                    ORDRE_AGENT.get(p.get("agent"), 9),
                )
            )

            acceptees.append({
                "proposition": candidates[0],
                "commande": self.commande(candidates[0]),
            })

            for p in candidates[1:]:

                refusees.append({
                    "proposition": p,
                    "raison": "Reporté : énergie basse",
                })

            candidates = []

        # Energie OK : toutes les propositions valides.
        for p in candidates:

            acceptees.append({
                "proposition": p,
                "commande": self.commande(p),
            })

        # Mise à jour du compteur d'arrosage.
        for a in acceptees:

            if a["proposition"].get("action") == "pompe_on":

                self.arrosages.append(maintenant)

        return {
            "acceptees": acceptees,
            "refusees": refusees,
        }

    # --------------------------------------------------
    # EXPLICATION SIMPLE
    # --------------------------------------------------

    def explication_simple(self, resultat):

        morceaux = []

        for a in resultat["acceptees"]:

            p = a["proposition"]

            morceaux.append(
                f"{p.get('agent')} : "
                f"{p.get('action')} accepté. "
                f"{p.get('justification', '')}"
            )

        for r in resultat["refusees"]:

            p = r["proposition"]

            morceaux.append(
                f"{p.get('agent')} : "
                f"{p.get('action')} refusé. "
                f"{r['raison']}"
            )

        return (
            " | ".join(morceaux)
            + f" | Énergie : {self.niveau_energie}"
        )

    # --------------------------------------------------
    # EXPLICATION PAR OLLAMA
    # --------------------------------------------------

    def explication_llm(
        self,
        modele,
        url,
        resultat,
    ):

        contexte = {
            "mesures": self.mesure,
            "energie": self.niveau_energie,
            "budget_wh": self.budget_wh,
            "acceptees": resultat["acceptees"],
            "refusees": resultat["refusees"],
        }

        prompt = (
            "Tu es un assistant d'une serre intelligente. "
            "Explique en deux phrases courtes et en français "
            "les décisions suivantes. "
            "N'invente aucune donnée. "
            "Ne propose aucune nouvelle commande.\n"
            + json.dumps(contexte, ensure_ascii=False)
        )

        debut = time.time()

        requete = urllib.request.Request(
            url.rstrip("/") + "/api/generate",
            data=json.dumps({
                "model": modele,
                "prompt": prompt,
                "stream": False,
            }).encode("utf-8"),
            headers={
                "Content-Type": "application/json",
            },
        )

        with urllib.request.urlopen(
            requete,
            timeout=60,
        ) as response:

            texte = json.loads(
                response.read().decode("utf-8")
            ).get("response", "").strip()

        return texte, round(time.time() - debut, 2)


# ==================================================
# PROGRAMME PRINCIPAL
# ==================================================

def main():

    parser = argparse.ArgumentParser(
        description="Superviseur multi-agents Serre IA"
    )

    ajouter_args_mqtt(parser)

    parser.add_argument("--fenetre-s", type=float, default=3.0)
    parser.add_argument("--max-arrosages-jour", type=int, default=3)
    parser.add_argument("--delai-arrosage-s", type=float, default=300)

    parser.add_argument(
        "--llm",
        help="Modèle Ollama facultatif, exemple qwen2.5:3b",
    )

    parser.add_argument(
        "--ollama-url",
        default="http://localhost:11434",
    )

    args = parser.parse_args()

    superviseur = Superviseur(
        args.max_arrosages_jour,
        args.delai_arrosage_s,
    )

    t_mes = f"{args.prefix}/mesures"
    t_en = f"{args.prefix}/agents/energie"
    t_prop = f"{args.prefix}/agents/propositions"

    t_dec = f"{args.prefix}/agents/decisions"
    t_cmd = f"{args.prefix}/cmd"

    verrou = threading.Lock()
    en_attente = []

    # ----------------------------------------------
    # RECEPTION MQTT
    # ----------------------------------------------

    def sur_message(topic, data):

        maintenant = time.time()

        with verrou:

            if topic == t_mes:

                superviseur.maj_mesure(
                    data,
                    maintenant,
                )

            elif topic == t_en:

                superviseur.maj_energie(data)

            elif topic == t_prop:

                en_attente.append(
                    (maintenant, data)
                )

    client = creer_client(
        args,
        "superviseur",
        [t_mes, t_en, t_prop],
        sur_message,
    )

    client.loop_start()

    print(
        "[superviseur] Démarré. "
        f"Fenêtre de collecte : {args.fenetre_s}s",
        flush=True,
    )

    try:

        while True:

            time.sleep(0.2)

            batch = None

            with verrou:

                if (
                    en_attente
                    and time.time() - en_attente[0][0]
                    >= args.fenetre_s
                ):

                    batch = [
                        proposition
                        for _, proposition in en_attente
                    ]

                    en_attente.clear()

            if batch is None:
                continue

            debut = time.time()

            resultat = superviseur.arbitrer(
                batch,
                debut,
            )

            # --------------------------------------
            # ENVOI DES COMMANDES
            # --------------------------------------

            for decision in resultat["acceptees"]:

                commande = decision["commande"]

                client.publish(
                    t_cmd,
                    json.dumps(commande),
                    qos=1,
                )

                print(
                    "[superviseur] COMMANDE :",
                    commande,
                    flush=True,
                )

            # --------------------------------------
            # EXPLICATION
            # --------------------------------------

            texte = superviseur.explication_simple(
                resultat
            )

            latence_llm = None

            if args.llm:

                try:

                    texte, latence_llm = superviseur.explication_llm(
                        args.llm,
                        args.ollama_url,
                        resultat,
                    )

                except Exception as erreur:

                    print(
                        "[superviseur] Ollama indisponible :",
                        erreur,
                        flush=True,
                    )

            latence = round(
                time.time() - debut,
                3,
            )

            sortie = {
                "nb_propositions": len(batch),
                "acceptees": resultat["acceptees"],
                "refusees": resultat["refusees"],
                "explication": texte,
                "latence_decision_s": latence,
                "latence_llm_s": latence_llm,
                "energie": {
                    "niveau": superviseur.niveau_energie,
                    "budget_wh": superviseur.budget_wh,
                },
            }

            # --------------------------------------
            # PUBLICATION MQTT POUR FLUTTER
            # --------------------------------------

            client.publish(
                t_dec,
                json.dumps(sortie, ensure_ascii=False),
                qos=1,
            )

            # --------------------------------------
            # JOURNAL
            # --------------------------------------

            ecrire_journal(
                "journal_superviseur.jsonl",
                sortie,
            )

            print(
                f"[superviseur] {len(batch)} proposition(s) : "
                f"{len(resultat['acceptees'])} acceptée(s), "
                f"{len(resultat['refusees'])} refusée(s)",
                flush=True,
            )

            print(
                texte,
                flush=True,
            )

    except KeyboardInterrupt:

        print(
            "\n[superviseur] Arrêt demandé.",
            flush=True,
        )

    finally:

        client.loop_stop()
        client.disconnect()


if __name__ == "__main__":
    main()
