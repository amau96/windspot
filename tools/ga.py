#!/usr/bin/env python3
"""Lit les statistiques de Windspot dans Google Analytics (API Data, lecture seule).

  tools/ga.py                  controle : evenements par montre, erreurs meteo, durees de reveil
  tools/ga.py installs         installations par jour, montre et version, avec le spot
  tools/ga.py spots            spots par montre, et changements de spot
  tools/ga.py users            utilisateurs actifs par jour
  tools/ga.py champs           dimensions personnalisees connues de GA
Options : --jours N (7 par defaut, hier inclus), --aujourdhui (ajoute la journee en cours, incomplete)

Cle : fichier JSON d'un compte de service Google, dans ~/.windspot_ga_key.json (ou $WINDSPOT_GA_KEY).
Ce compte doit etre « Lecteur » de la propriete GA. Ne jamais mettre la cle dans ce depot public.
Aucune dependance : Python et openssl (signature de la demande d'acces).
"""
import argparse
import base64
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

PROPERTY = "559368289"
KEY = os.path.expanduser(os.environ.get("WINDSPOT_GA_KEY", "~/.windspot_ga_key.json"))
SCOPE = "https://www.googleapis.com/auth/analytics.readonly"
TOKEN_URL = "https://oauth2.googleapis.com/token"
API = f"https://analyticsdata.googleapis.com/v1beta/properties/{PROPERTY}"
PAGE = 10000

# nom court -> nom dans l'API (parametres envoyes par WingService.mc)
DIM = {"date": "date", "evenement": "eventName"}
DIM.update({k: "customEvent:" + v for k, v in {
    "montre": "model", "version": "app_version", "spot": "spot", "origine": "spot_src", "attente": "queued", "reglages": "reglages",
    "code": "code", "modeles": "models", "retard": "delay_h", "duree": "dur_s",
    "ancien": "previous_spot"}.items()})


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=")


def sign(message, pem):
    # openssl lit la cle dans un fichier : temporaire, lisible par l'utilisateur seul, puis efface
    fd, path = tempfile.mkstemp()
    try:
        with os.fdopen(fd, "w") as f:
            f.write(pem)
        return subprocess.run(["openssl", "dgst", "-sha256", "-sign", path], input=message,
                              stdout=subprocess.PIPE, check=True).stdout
    finally:
        os.unlink(path)


def assertion(key, now):
    head = b64(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claims = {"iss": key["client_email"], "scope": SCOPE, "aud": TOKEN_URL, "iat": now, "exp": now + 3600}
    message = head + b"." + b64(json.dumps(claims).encode())
    return (message + b"." + b64(sign(message, key["private_key"]))).decode()


def call(url, data=None, headers=None):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data, headers or {}), timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        text = e.read().decode(errors="replace")
        try:
            j = json.loads(text)
            err = j.get("error")
            text = err["message"] if isinstance(err, dict) else j.get("error_description", text)
        except ValueError:
            pass
        raise SystemExit(f"Google a refuse (HTTP {e.code}) : {text}")
    except urllib.error.URLError as e:
        raise SystemExit(f"Google injoignable : {e.reason}")


def connect():
    if not os.path.exists(KEY):
        raise SystemExit(f"Cle absente : {KEY} (voir l'aide : tools/ga.py --help)")
    if stat.S_IMODE(os.stat(KEY).st_mode) & 0o077:
        raise SystemExit(f"Cle lisible par d'autres comptes du Mac : chmod 600 {KEY}")
    key = json.load(open(KEY, encoding="utf-8"))
    if key.get("type") != "service_account":
        raise SystemExit(f"{KEY} n'est pas la cle d'un compte de service")
    body = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                                   "assertion": assertion(key, int(time.time()))}).encode()
    token = call(TOKEN_URL, body)["access_token"]
    return {"Authorization": "Bearer " + token, "Content-Type": "application/json"}


def report(auth, args, dims, metrics=("eventCount", "activeUsers"), events=None):
    body = {"dateRanges": [{"startDate": f"{args.jours}daysAgo",
                            "endDate": "today" if args.aujourdhui else "yesterday"}],
            "dimensions": [{"name": DIM[d]} for d in dims],
            "metrics": [{"name": m} for m in metrics], "limit": PAGE}
    if events:
        body["dimensionFilter"] = {"filter": {"fieldName": "eventName", "inListFilter": {"values": events}}}
    rows = []
    while True:
        body["offset"] = len(rows)
        j = call(API + ":runReport", json.dumps(body).encode(), auth)
        page = j.get("rows", [])
        rows += [[v["value"] for v in r.get("dimensionValues", [])] +
                 [int(v["value"]) for v in r["metricValues"]] for r in page]
        if not page or len(rows) >= j.get("rowCount", 0):
            return rows


def show(title, heads, rows):
    print(f"\n## {title}")
    if not rows:
        print("(rien)")
        return
    rows = [["-" if c == "(not set)" else str(c) for c in r] for r in rows]
    w = [max(len(r[i]) for r in [heads] + rows) for i in range(len(heads))]
    for r in [heads] + rows:
        print("  ".join(c.ljust(w[i]) for i, c in enumerate(r)).rstrip())


def number(s):
    try:
        return float(s)
    except ValueError:
        return -1


def table(auth, args, title, dims, events=None, key=None, reverse=False, keep=None):
    rows = [r for r in report(auth, args, dims, events=events) if keep is None or keep(r)]
    rows.sort(key=key or (lambda r: r[:len(dims)]), reverse=reverse)
    show(title, dims + ["envois", "utilisateurs"], rows)


def controle(auth, args):
    users(auth, args)
    table(auth, args, "Evenements par montre", ["date", "evenement", "montre", "version", "attente"],
          key=lambda r: (-int(r[0]), r[1:5]))
    table(auth, args, "Repetitions (plus d'envois que d'utilisateurs)", ["date", "evenement", "montre", "version"],
          key=lambda r: (-int(r[0]), -r[4]), keep=lambda r: r[4] > r[5])
    table(auth, args, "Erreurs meteo", ["code", "modeles", "retard", "montre", "version"], ["fetch_error"])
    table(auth, args, "Durees de reveil, les plus longues (seuils : 15 et 20 s)",
          ["duree", "montre", "version", "date"], key=lambda r: -number(r[0]), keep=lambda r: number(r[0]) >= 10)


def installs(auth, args):
    table(auth, args, "Installations", ["date", "montre", "version", "spot"], ["install"], reverse=True)


def spots(auth, args):
    # origine : auto (le plus proche), suivi (a suivi la montre, 1.0.26), choisi (+ chemin, apres la 1.0.44), aucun (+ raison : pas de position ou distance, 1.0.30) ; envoyee depuis la 1.0.25
    # origine sans la position (1.0.36 : « auto : 40-100 km, 50.2/15.8 ») pour ne pas eclater le tableau
    groups = {}
    for src, version, sends, users_ in report(auth, args, ["origine", "version"], events=["daily_active"]):
        key = (re.sub(r", -?[\d.]+/-?[\d.]+(?:, (?:gps|meteo|act)(?: \d+h)?(?: \+ meteo -?[\d.]+/-?[\d.]+(?: \d+h)?)?)?", "", src), version)
        g = groups.setdefault(key, [0, 0])
        g[0] += sends
        g[1] += users_
    show("Origine du spot", ["origine", "version", "envois", "utilisateurs"],
         sorted([k[0], k[1], v[0], v[1]] for k, v in groups.items()))
    table(auth, args, "Spots par montre", ["spot", "montre", "version"], ["daily_active"])
    # « ancien spot » (1.0.36) : seulement si la dimension existe dans GA (champs personnalises)
    known = {d["apiName"] for d in call(API + "/metadata", None, auth)["dimensions"]}
    cols = ["date", "origine", "spot", "montre", "version"]
    if DIM["ancien"] in known:
        cols.insert(2, "ancien")
    table(auth, args, "Changements de spot", cols, ["spot_change"], reverse=True)
    rows = []
    for src, model, version, _, users_ in report(auth, args, ["origine", "montre", "version"], events=["daily_active"]):
        # 1.0.36 : « aucun : plus de 1000 km, 10.9/107.6 » ; suite : « , gps 30h » (source et age de la position,
        # gps, meteo ou act) et « > case vide » ou « > site -104 » (resultat de la demande au site des spots)
        m = re.fullmatch(r"(aucun|auto|suivi) : (.+?), (-?[\d.]+)/(-?[\d.]+)(?:, ((?:gps|meteo|act)(?: \d+h)?(?: \+ meteo -?[\d.]+/-?[\d.]+(?: \d+h)?)?))?(?: < [^>]+)?(?: > (.+))?", src)
        if m:
            kind, km, lat, lon, pos, site = m.groups()
            rows.append([model, version, kind, km, pos or "-", site or "-",
                         f"https://www.openstreetmap.org/?mlat={lat}&mlon={lon}#map=9/{lat}/{lon}"])
    show("Montres sans spot ou loin d'un spot, position a 10 km pres (aucun : 1.0.33 ; auto et suivi : 1.0.36)",
         ["montre", "version", "cas", "spot le plus proche", "position", "site", "carte"], sorted(rows))


def users(auth, args):
    show("Utilisateurs actifs par jour", ["date", "utilisateurs"],
         sorted(report(auth, args, ["date"], ("activeUsers",)), reverse=True))
    total = report(auth, args, [], ("activeUsers",))
    print(f"Sur la periode : {total[0][0] if total else 0} utilisateurs")


def champs(auth, args):
    found = {d["apiName"]: d["uiName"] for d in call(API + "/metadata", None, auth)["dimensions"]
             if d.get("customDefinition")}
    show("Dimensions personnalisees", ["api", "nom"], sorted(found.items()))
    missing = [v for v in DIM.values() if v.startswith("customEvent:") and v not in found]
    print("Absentes de GA : " + ", ".join(missing) if missing else "Toutes celles du script existent.")


COMMANDS = {f.__name__: f for f in (controle, installs, spots, users, champs)}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("commande", nargs="?", default="controle", choices=COMMANDS)
    p.add_argument("--jours", type=int, default=7)
    p.add_argument("--aujourdhui", action="store_true")
    args = p.parse_args()
    if args.jours < 1:
        p.error("--jours doit valoir au moins 1")
    COMMANDS[args.commande](connect(), args)


if __name__ == "__main__":
    main()
