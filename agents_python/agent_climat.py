#!/usr/bin/env python3
"""
Agent CLIMAT (étape 1 : règles simples, sans IA).

- lit   <PREFIX>/mesures                (envoyées par l'ESP32 / Wokwi)
- décide si le ventilateur doit être allumé ou éteint
- publie une PROPOSITION sur <PREFIX>/agents/propositions   (lue plus tard par le superviseur)
- envoie l'ORDRE sur <PREFIX>/cmd   (sauf avec --proposer-seulement)
- écrit chaque décision dans journal_decisions.jsonl

Lancement :  python agent_climat.py --prefix serre_CHANGEZ_MOI_123
"""
import argparse
import json
import time


class AgentClimat:
    def __init__(self, seuil_haut=28.0, seuil_bas=26.0, duree_s=300, delai_min_s=60):
        self.seuil_haut = seuil_haut      # au-dessus : on ventile
        self.seuil_bas = seuil_bas        # en dessous : on arrête (hystérésis)
        self.duree_s = duree_s
        self.delai_min_s = delai_min_s    # pas deux ordres trop rapprochés
        self.dernier_ordre = -1e9

    def decider(self, mesure, maintenant):
        """Retourne (proposition, commande) ou None si aucune action."""
        temp = mesure.get("temp")
        if not isinstance(temp, (int, float)) or not -10 <= temp <= 60:
            print(f"  ! mesure aberrante ignorée : temp={temp}")
            return None
        if maintenant - self.dernier_ordre < self.delai_min_s:
            return None
        ventilo = bool(mesure.get("ventilo"))

        if temp > self.seuil_haut and not ventilo:
            self.dernier_ordre = maintenant
            return (
                {"agent": "climat", "action": "ventilo_on", "duree_s": self.duree_s, "priorite": 2,
                 "justification": f"Température {temp:.1f} °C > seuil {self.seuil_haut:.0f} °C"},
                {"ventilo": "on", "duree_s": self.duree_s},
            )
        if temp < self.seuil_bas and ventilo:
            self.dernier_ordre = maintenant
            return (
                {"agent": "climat", "action": "ventilo_off", "duree_s": 0, "priorite": 1,
                 "justification": f"Température {temp:.1f} °C < seuil bas {self.seuil_bas:.0f} °C"},
                {"ventilo": "off"},
            )
        return None


def main():
    ap = argparse.ArgumentParser(description="Agent climat")
    ap.add_argument("--prefix", required=True, help="le même PREFIX que dans sketch.ino")
    ap.add_argument("--host", default="broker.hivemq.com")
    ap.add_argument("--port", type=int, default=1883)
    ap.add_argument("--user")
    ap.add_argument("--password")
    ap.add_argument("--seuil-haut", type=float, default=28.0)
    ap.add_argument("--seuil-bas", type=float, default=26.0)
    ap.add_argument("--delai-min-s", type=float, default=60.0, help="délai minimal entre deux ordres")
    ap.add_argument("--proposer-seulement", action="store_true",
                    help="ne pas envoyer d'ordre (mode futur avec superviseur)")
    args = ap.parse_args()

    import paho.mqtt.client as mqtt
    agent = AgentClimat(args.seuil_haut, args.seuil_bas, delai_min_s=args.delai_min_s)
    t_mes, t_prop, t_cmd = (f"{args.prefix}/mesures", f"{args.prefix}/agents/propositions",
                            f"{args.prefix}/cmd")

    try:
        client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)   # paho-mqtt >= 2
    except AttributeError:
        client = mqtt.Client()                                    # paho-mqtt 1.x
    if args.user:
        client.username_pw_set(args.user, args.password)

    def on_connect(c, userdata, flags, rc, *extra):
        print(f"Agent climat connecté ({args.host}), écoute {t_mes}")
        c.subscribe(t_mes)

    def on_message(c, userdata, msg):
        try:
            m = json.loads(msg.payload.decode())
        except ValueError:
            print("  ! message ignoré (JSON invalide)")
            return
        print(f"[{time.strftime('%H:%M:%S')}] temp={m.get('temp')} °C  sol={m.get('sol')} %  "
              f"ventilo={m.get('ventilo')}")
        resultat = agent.decider(m, time.time())
        if not resultat:
            return
        proposition, commande = resultat
        print("  → DÉCISION :", proposition["justification"], "->", proposition["action"])
        c.publish(t_prop, json.dumps(proposition, ensure_ascii=False))
        if not args.proposer_seulement:
            c.publish(t_cmd, json.dumps(commande))
        with open("journal_decisions.jsonl", "a", encoding="utf-8") as f:
            f.write(json.dumps({"heure": time.strftime("%Y-%m-%d %H:%M:%S"), **proposition},
                               ensure_ascii=False) + "\n")

    client.on_connect, client.on_message = on_connect, on_message
    client.connect(args.host, args.port, 60)
    try:
        client.loop_forever()
    except KeyboardInterrupt:
        print("\nAgent arrêté.")


if __name__ == "__main__":
    main()
