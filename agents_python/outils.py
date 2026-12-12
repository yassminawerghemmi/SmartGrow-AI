"""Fonctions communes aux agents (connexion MQTT, journal)."""
import json
import time


def ajouter_args_mqtt(ap):
    ap.add_argument("--prefix", required=True, help="le même PREFIX que dans sketch.ino")
    ap.add_argument("--host", default="broker.hivemq.com")
    ap.add_argument("--port", type=int, default=1883)
    ap.add_argument("--user")
    ap.add_argument("--password")


def creer_client(args, nom, abonnements, sur_message):
    """Crée le client MQTT, s'abonne aux topics et appelle sur_message(topic, dict)."""
    import paho.mqtt.client as mqtt
    try:
        client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)   # paho-mqtt >= 2
    except AttributeError:
        client = mqtt.Client()                                    # paho-mqtt 1.x
    if args.user:
        client.username_pw_set(args.user, args.password)

    def on_connect(c, userdata, flags, rc, *extra):
        print(f"[{nom}] connecté à {args.host}", flush=True)
        for t in abonnements:
            c.subscribe(t)

    def on_message(c, userdata, msg):
        try:
            data = json.loads(msg.payload.decode())
        except ValueError:
            print(f"[{nom}] message ignoré (JSON invalide) sur {msg.topic}", flush=True)
            return
        if isinstance(data, dict):
            sur_message(msg.topic, data)

    client.on_connect, client.on_message = on_connect, on_message
    try:
        client.connect(args.host, args.port, 60)
    except OSError as e:
        print(f"[{nom}] IMPOSSIBLE de se connecter au broker {args.host}:{args.port} ({e}).\n"
              "          Vérifiez que Mosquitto est lancé (ou utilisez --host broker.hivemq.com) "
              "et que le PREFIX/host/port sont corrects.", flush=True)
        raise SystemExit(1)
    return client


def ecrire_journal(fichier, enregistrement):
    with open(fichier, "a", encoding="utf-8") as f:
        f.write(json.dumps({"heure": time.strftime("%Y-%m-%d %H:%M:%S"), **enregistrement},
                           ensure_ascii=False) + "\n")
