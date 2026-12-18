#!/usr/bin/env python3
"""Dedoublonne les spots trouves (../ajouts/*.csv) et les recoupe : un spot est « confirme » si deux
sites differents le donnent, ou si OpenStreetMap a un lieu de kite ou de windsurf a moins de 2 km."""
import csv, glob, json, math, os, urllib.parse, urllib.request
from collections import Counter, defaultdict
D = os.path.dirname(os.path.abspath(__file__))

def km(a, b, c, d):
    x = ((d - b + 180) % 360 - 180) * math.cos(math.radians((a + c) / 2))
    return 111.2 * math.hypot(x, c - a)

def osm():
    cache = os.path.join(D, 'osm.json')
    if not os.path.exists(cache):
        q = '[out:json][timeout:120];(' + ''.join(f'nwr["sport"="{v}"];' for v in
            ('kitesurfing', 'windsurfing', 'kiteboarding', 'kitesurf', 'windsurf', 'wingfoil')) + ');out center;'
        d = None
        for url in ('https://overpass-api.de/api/interpreter', 'https://overpass.private.coffee/api/interpreter',
                    'https://overpass.kumi.systems/api/interpreter'):
            try:
                r = urllib.request.Request(url, urllib.parse.urlencode({'data': q}).encode(), {'User-Agent': 'spot-research'})
                d = json.load(urllib.request.urlopen(r, timeout=90)); break
            except Exception as e:
                print(url, e)
        if d is None:
            print('OpenStreetMap injoignable : recoupement entre sites seulement')
            return []
        pts = []
        for e in d['elements']:
            c = e.get('center', e)
            if 'lat' in c: pts.append([c['lat'], c['lon']])
        json.dump(pts, open(cache, 'w'))
    return json.load(open(cache))

def grid(points):
    g = defaultdict(list)
    for p in points: g[(math.floor(p[0] * 10), math.floor(p[1] * 10))].append(p)
    return g

def near(g, lat, lon, r):
    y, x = math.floor(lat * 10), math.floor(lon * 10)
    w = 1 + int(r / 11 / max(0.2, math.cos(math.radians(lat))))
    return [p for i in range(y - 1, y + 2) for j in range(x - w, x + w + 1)
            for p in g.get((i, j), ()) if km(lat, lon, p[0], p[1]) <= r]

old = grid([[float(r['lat']), float(r['lon'])] for r in csv.DictReader(open(f'{D}/../../spots_monde.csv'))])
rows, out = [], Counter()
for f in sorted(glob.glob(f'{D}/../ajouts/*.csv')):
    for r in csv.DictReader(open(f)):
        try: lat, lon = float(r['lat']), float(r['lon'])
        except (TypeError, ValueError): out['illisible'] += 1; continue
        if not (-90 < lat < 90 and -180 <= lon <= 180) or (lat == 0 and lon == 0) or not r['nom']:
            out['position impossible'] += 1; continue
        if near(old, lat, lon, 1.5): out['deja dans la liste'] += 1; continue
        site = urllib.parse.urlparse(r.get('source') or '').netloc.lower().removeprefix('www.')
        rows.append([lat, lon, r['nom'], r['pays'], r['pratique'], r.get('source') or '', site])

groups, g = [], defaultdict(list)
for row in rows:
    hit = near(g, row[0], row[1], 1.0)
    if hit:
        groups[hit[0][2]].append(row); out['doublon'] += 1
    else:
        g[(math.floor(row[0] * 10), math.floor(row[1] * 10))].append([row[0], row[1], len(groups)])
        groups.append([row])

og = grid(osm())
res = {'confirmes': [], 'a_confirmer': []}
for grp in groups:
    grp.sort(key=lambda r: 'lets-kite' in r[6])
    b = grp[0]
    sites = sorted({r[6] for r in grp if r[6] and 'nominatim' not in r[6] and 'openstreetmap' not in r[6]})
    why = '2 sites' if len(sites) >= 2 else ('openstreetmap' if near(og, b[0], b[1], 2) else '')
    res['confirmes' if why else 'a_confirmer'].append([b[2], b[0], b[1], b[3], b[4], b[5], why or ', '.join(sites)])
for k, v in res.items():
    with open(f'{D}/{k}.csv', 'w', newline='') as f:
        w = csv.writer(f); w.writerow(['nom', 'lat', 'lon', 'pays', 'pratique', 'source', 'preuve']); w.writerows(v)
    print(k, len(v))
print(dict(out))
print('a confirmer, par site :', Counter(x[6] for x in res['a_confirmer']).most_common(8))
