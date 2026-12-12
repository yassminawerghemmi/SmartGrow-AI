#!/usr/bin/env python3
"""
Simulateur de serre : se comporte comme l'ESP32 (mêmes topics MQTT, même JSON).
Les agents, Mosquitto et Node-RED ne voient aucune différence avec le vrai matériel.

Topics :
  publie   serre/mesures   {"ts","temp","hum","sol","pompe","ventilo"}
  publie   serre/energie   {"ts","budget_wh"}          (énergie simulée)
  publie   serre/ack       {"ts","info"}               (confirmation / refus d'un ordre)
  écoute   serre/cmd       {"pompe":"on","duree_s":30} ou {"ventilo":"on","duree_s":300}

Lancement :  python sim_serre.py --scenario canicule --accel 60
"""
import argparse
import json
import math
import queue
import random
import time

MAX_POMPE_S = 30          # sécurité "firmware" : jamais plus de 30 s d'un coup
DUREE_POMPE_DEFAUT = 30
DUREE_VENTILO_DEFAUT = 300


class Serre:
    """Modèle physique très simple (unités : secondes simulées)."""

    def __init__(self, scenario="normal"):
        self.scenario = scenario
        self.heure = 8.0            # heure simulée (0-24)
        self.temp = 24.0
        self.sol = 45.0             # humidité du sol en %
        self.hum = 65.0             # humidité de l'air en %
        self.budget_wh = 80.0       # énergie simulée (0-100 Wh)
        self.pompe_restant = 0.0    # secondes simulées restantes
        self.ventilo_restant = 0.0
        self.canicule = 0.0
        if scenario == "canicule":
            self.heure, self.canicule, self.temp = 12.0, 10.0, 33.0
        elif scenario == "sol_sec":
            self.sol = 15.0
        elif scenario == "energie_basse":
            self.budget_wh = 12.0

    # --- environnement -------------------------------------------------
    def lumiere(self):
        """0..1 : jour de 6 h à 18 h."""
        return max(0.0, math.sin(math.pi * (self.heure - 6) / 12))

    def temp_exterieure(self):
        return 20 + 6 * math.sin(2 * math.pi * (self.heure - 9) / 24) + self.canicule

    # --- ordres reçus --------------------------------------------------
    def commande(self, cmd):
        infos = []
        if "pompe" in cmd:
            if str(cmd["pompe"]).lower() == "on":
                duree = float(cmd.get("duree_s", DUREE_POMPE_DEFAUT))
                if duree > MAX_POMPE_S:
                    infos.append(f"pompe limitée à {MAX_POMPE_S} s (demandé {duree:.0f} s)")
                    duree = MAX_POMPE_S
                self.pompe_restant = duree
                infos.append(f"pompe ON {duree:.0f} s")
            else:
                self.pompe_restant = 0
                infos.append("pompe OFF")
        if "ventilo" in cmd:
            if str(cmd["ventilo"]).lower() == "on":
                duree = float(cmd.get("duree_s", DUREE_VENTILO_DEFAUT))
                self.ventilo_restant = duree
                infos.append(f"ventilateur ON {duree:.0f} s")
            else:
                self.ventilo_restant = 0
                infos.append("ventilateur OFF")
        return infos

    # --- avancement du temps (pas de 1 s simulée) ------------------------
    def avancer(self, secondes):
        for _ in range(int(secondes)):
            lum = self.lumiere()
            pompe, ventilo = self.pompe_restant > 0, self.ventilo_restant > 0

            # température : tend vers un équilibre (plus vite si ventilateur)
            if ventilo:
                t_eq, tau = self.temp_exterieure() + 1, 300
            else:
                t_eq, tau = self.temp_exterieure() + 6 * lum, 1200
            self.temp += (t_eq - self.temp) / tau

            # sol : évaporation (plus forte s'il fait chaud) + arrosage
            evap = 0.0006 * (1 + max(0.0, self.temp - 20) / 10)
            self.sol += (0.35 if pompe else 0.0) - evap
            self.sol = min(100.0, max(0.0, self.sol))

            # humidité de l'air
            hum_eq = min(95.0, max(20.0, 90 - 2.0 * (self.temp - 15) + 0.15 * self.sol))
            self.hum += (hum_eq - self.hum) / 600

            # énergie : panneau solaire (jour) - consommation actionneurs
            prod_w = 10 * lum
            conso_w = 0.5 + (5 if pompe else 0) + (2 if ventilo else 0)
            self.budget_wh = min(100.0, max(0.0, self.budget_wh + (prod_w - conso_w) / 3600))

            self.pompe_restant = max(0.0, self.pompe_restant - 1)
            self.ventilo_restant = max(0.0, self.ventilo_restant - 1)
            self.heure = (self.heure + 1 / 3600) % 24

    # --- mesures (avec un peu de bruit capteur) --------------------------
    def mesures(self, nb_publication):
        sol = self.sol + random.gauss(0, 0.3)
        if self.scenario == "capteur_bloque" and nb_publication > 10:
            sol = 0.0   # capteur en panne : lit 0 % alors que le sol est réel
        return {
            "ts": time.strftime("%Y-%m-%dT%H:%M:%S"),
            "heure_sim": round(self.heure, 2),
            "temp": round(self.temp + random.gauss(0, 0.2), 1),
            "hum": round(self.hum + random.gauss(0, 0.5), 1),
            "sol": round(min(100, max(0, sol)), 1),
            "pompe": int(self.pompe_restant > 0),
            "ventilo": int(self.ventilo_restant > 0),
        }


def main():
    ap = argparse.ArgumentParser(description="Simulateur de serre MQTT")
    ap.add_argument("--prefix", default="serre", help="préfixe des topics MQTT (comme dans les agents)")
    ap.add_argument("--host", default="localhost")
    ap.add_argument("--port", type=int, default=1883)
    ap.add_argument("--user")
    ap.add_argument("--password")
    ap.add_argument("--scenario", default="normal",
                    choices=["normal", "canicule", "sol_sec", "energie_basse", "capteur_bloque"])
    ap.add_argument("--period", type=float, default=5.0, help="secondes réelles entre deux mesures")
    ap.add_argument("--accel", type=float, default=60.0,
                    help="accélération : 60 = 1 minute réelle correspond à 1 heure simulée")
    ap.add_argument("--iterations", type=int, default=0, help="0 = infini")
    ap.add_argument("--no-mqtt", action="store_true", help="test sans broker (affichage seulement)")
    args = ap.parse_args()

    serre = Serre(args.scenario)
    ordres = queue.Queue()
    client = None

    if not args.no_mqtt:
        import paho.mqtt.client as mqtt
        try:
            client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)   # paho-mqtt >= 2
        except AttributeError:
            client = mqtt.Client()                                    # paho-mqtt 1.x
        if args.user:
            client.username_pw_set(args.user, args.password)

        def on_connect(c, userdata, flags, rc, *extra):
            print(f"Connecté au broker MQTT, écoute de {args.prefix}/cmd")
            c.subscribe(f"{args.prefix}/cmd")

        def on_message(c, userdata, msg):
            try:
                ordres.put(json.loads(msg.payload.decode()))
            except ValueError:
                print("Ordre ignoré (JSON invalide) :", msg.payload)

        client.on_connect, client.on_message = on_connect, on_message
        client.connect(args.host, args.port, 60)
        client.loop_start()

    print(f"Simulateur démarré : scénario={args.scenario}, accélération x{args.accel:g}")
    n = 0
    try:
        while args.iterations == 0 or n < args.iterations:
            # 1) appliquer les ordres reçus
            while not ordres.empty():
                infos = serre.commande(ordres.get())
                print("  ordre :", ", ".join(infos))
                if client:
                    client.publish(f"{args.prefix}/ack", json.dumps(
                        {"ts": time.strftime("%Y-%m-%dT%H:%M:%S"), "info": infos}, ensure_ascii=False))
            # 2) faire avancer la serre
            serre.avancer(args.period * args.accel)
            n += 1
            # 3) publier
            m = serre.mesures(n)
            print(f"[{m['heure_sim']:5.2f} h] T={m['temp']}°C  air={m['hum']}%  sol={m['sol']}%  "
                  f"pompe={m['pompe']}  ventilo={m['ventilo']}  "
                  f"énergie={serre.budget_wh:.1f} Wh")
            if client:
                client.publish(f"{args.prefix}/mesures", json.dumps(m))
                client.publish(f"{args.prefix}/sim_energie", json.dumps(
                    {"ts": m["ts"], "budget_wh": round(serre.budget_wh, 1)}))
            time.sleep(args.period)
    except KeyboardInterrupt:
        print("\nArrêt du simulateur.")
    finally:
        if client:
            client.loop_stop()
            client.disconnect()


if __name__ == "__main__":
    main()
