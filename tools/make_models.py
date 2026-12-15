#!/usr/bin/env python3
"""Genere resources/models/models.json : numero de piece Garmin -> identifiant de montre (fr970...).

La montre ne connait que son numero de piece (DeviceSettings.partNumber, ex. 006-B4315-00) ;
cette table permet d'envoyer un nom lisible dans les statistiques. A relancer quand on ajoute
des montres (data/devices.txt) ou qu'on change de SDK.
"""
import json
import os

BUCKETS = 8
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEVICES = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/Devices")


def bucket(part):
    return sum(ord(c) for c in part) % BUCKETS


def main():
    ids = [l.split()[0] for l in open(os.path.join(ROOT, "data", "devices.txt"))
           if l.strip() and not l.startswith("#")]
    table = {}
    for dev in ids:
        j = json.load(open(os.path.join(DEVICES, dev, "compiler.json"), encoding="utf-8"))
        for p in j.get("partNumbers", []):
            if p.get("number"):
                table[p["number"]] = dev
    # 8 petits fichiers au lieu d'un gros : la montre ne charge que celui de son numero de piece
    # (bucket = somme des codes des caracteres modulo 8, meme calcul dans WingFaceApp.resolveModel)
    for folder, only in (("resources", None), ("resources-mono", "instinct3solar")):
        out = os.path.join(ROOT, folder, "models")
        os.makedirs(out, exist_ok=True)
        for f in os.listdir(out):
            os.remove(os.path.join(out, f))
        buckets = [{} for _ in range(BUCKETS)]
        for part, dev in table.items():
            if only is None or dev.startswith(only):
                buckets[bucket(part)][part] = dev
        for i, d in enumerate(buckets):
            with open(os.path.join(out, f"models{i}.json"), "w", encoding="utf-8") as f:
                json.dump(d, f, sort_keys=True, separators=(",", ":"))
        with open(os.path.join(out, "models.xml"), "w", encoding="utf-8") as f:
            f.write("<resources>\n")
            for i in range(BUCKETS):
                f.write(f'    <jsonData id="Models{i}" filename="models{i}.json"/>\n')
            f.write("</resources>\n")
        print(f"{folder}: {sum(len(d) for d in buckets)} numeros de piece, tailles {[len(d) for d in buckets]}")


if __name__ == "__main__":
    main()
