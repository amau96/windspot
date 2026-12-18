#!/usr/bin/env python3
"""Recoupe a_confirmer.csv avec Google Places (New) : confirme si un lieu « kitesurf » est a moins de 3 km.
Cle dans ~/.windspot_google_key (jamais dans ce depot). Reponses gardees dans google.json : relancer ne refait
pas les recherches deja faites. Plafond MAX appels au total (5000 gratuits par mois)."""
import csv, json, math, os, sys, threading, time, urllib.request, urllib.error
from concurrent.futures import ThreadPoolExecutor
D = os.path.dirname(os.path.abspath(__file__))
KEY = open(os.path.expanduser('~/.windspot_google_key')).read().strip()
MAX = 4500
def km(a, b, c, d):
    x = ((d - b + 180) % 360 - 180) * math.cos(math.radians((a + c) / 2))
    return 111.2 * math.hypot(x, c - a)
rows = list(csv.DictReader(open(f'{D}/a_confirmer.csv')))
pts = [(float(r['lat']), float(r['lon'])) for r in rows]
centres = []
for p in sorted(pts):
    if not any(km(*p, *q) < 42 for q in centres): centres.append(p)
cache_f = f'{D}/google.json'
cache = json.load(open(cache_f)) if os.path.exists(cache_f) else {'appels': 0, 'zones': {}}
lock, last = threading.Lock(), [0.0]
def call(req):
    for t in range(6):
        with lock:
            time.sleep(max(0, last[0] + 0.2 - time.time())); last[0] = time.time()
        try: return json.load(urllib.request.urlopen(req, timeout=30))
        except urllib.error.HTTPError as e:
            if e.code != 429 or t == 5: raise
            time.sleep(20)
def search(c):
    lat, lon = c
    dy, dx = 45 / 111.2, 45 / (111.2 * max(0.2, math.cos(math.radians(lat))))
    w = lambda v: (v + 180) % 360 - 180
    body = {'textQuery': 'kitesurf', 'pageSize': 20, 'locationRestriction': {'rectangle': {
        'low': {'latitude': lat - dy, 'longitude': w(lon - dx)}, 'high': {'latitude': lat + dy, 'longitude': w(lon + dx)}}}}
    out, n = [], 0
    for _ in range(3):
        req = urllib.request.Request('https://places.googleapis.com/v1/places:searchText', json.dumps(body).encode(),
              {'Content-Type': 'application/json', 'X-Goog-Api-Key': KEY, 'X-Goog-FieldMask': 'places.location,nextPageToken'})
        n += 1
        d = call(req)
        out += [[p['location']['latitude'], p['location']['longitude']] for p in d.get('places', [])]
        if not d.get('nextPageToken'): break
        body['pageToken'] = d['nextPageToken']
    return out, n
todo = [c for c in centres if '%.3f,%.3f' % c not in cache['zones']]
if '--test' in sys.argv: todo = [(36.05, -5.65)]
print(len(centres), 'zones,', len(todo), 'a faire')
def one(c):
    try: return c, search(c), None
    except urllib.error.HTTPError as e: return c, None, f'{e.code} {e.read()[:400].decode()}'
    except Exception as e: return c, None, repr(e)
errs = 0
with ThreadPoolExecutor(5) as ex:
    for i in range(0, len(todo), 50):
        if cache['appels'] > MAX: print('plafond atteint'); break
        for c, res, err in ex.map(one, todo[i:i + 50]):
            if err:
                errs += 1
                if errs <= 3: print('erreur', err)
            else:
                cache['zones']['%.3f,%.3f' % c] = res[0]; cache['appels'] += res[1]
        json.dump(cache, open(cache_f, 'w'))
        if errs > 40: print('trop d erreurs, arret'); break
places = [p for z in cache['zones'].values() for p in z]
ok = sum(1 for a, b in pts if any(abs(p[0] - a) < .03 and km(a, b, *p) < 3 for p in places))
print('appels', cache['appels'], '| lieux', len(places), '| confirmes', ok, '/', len(pts), '| erreurs', errs)
