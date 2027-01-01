#!/usr/bin/env python3
"""Spots hors de France : une liste (data/spots_monde.csv), des petits fichiers par case pour la montre.

  tools/spots_monde.py init           cree le CSV depuis data/spots_monde_a_valider/ (une seule fois)
  tools/spots_monde.py build [DOSSIER]  verifie le CSV et ecrit DOSSIER/spots/v1/<y>/<x>.json
                                        (defaut : bin/spots-test, non publie)

Ajouter un spot : une ligne en bas du CSV, avec le numero suivant. Un numero ne change jamais et
n'est jamais reutilise, meme si le spot est supprime.
"""
import csv, glob, json, math, os, re, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CSV = os.path.join(ROOT, 'data', 'spots_monde.csv')
COLS = ['id', 'nom', 'lat', 'lon', 'pays', 'pratique', 'modele']
FIRST_ID = 1001
CELL = 0.5          # degres
MAX_KM = 150        # AUTO_KM de la montre
MAX_SPOTS = 12      # par fichier : au-dela les fichiers grossissent sans changer le spot choisi


def km(a, b, c, d):
    p, q = math.radians(a), math.radians(c)
    h = math.sin((q - p) / 2) ** 2 + math.cos(p) * math.cos(q) * math.sin(math.radians(d - b) / 2) ** 2
    return 12742 * math.asin(math.sqrt(h))


def model(lat, lon):
    """'' : AROME, ARPEGE, ICON ; p : ARPEGE puis ICON (hors zone AROME) ; c : ARPEGE puis GFS ; g : GFS seul"""
    if 27 <= lat <= 29.6 and -19 <= lon <= -13:
        return 'c'
    if 29.6 < lat <= 72 and -19 <= lon <= 35:
        return '' if 37.5 <= lat <= 55.4 and -12 <= lon <= 16 else 'p'
    return 'g'


def init():
    if os.path.exists(CSV):
        sys.exit(f'{CSV} existe deja : les numeros sont attribues, on ne le recree pas')
    rows, n = [], FIRST_ID
    for f in sorted(glob.glob(os.path.join(ROOT, 'data', 'spots_monde_a_valider', '*.md'))):
        pays = os.path.basename(f)[:-3]
        for line in open(f):
            m = re.match(r'\| \d+ \| (.+?) \| \[(-?[\d.]+), (-?[\d.]+)\].*\| ([^|]+) \| [^|]+ \|$', line.rstrip())
            if m:
                rows.append([n, m[1], m[2], m[3], pays, m[4].strip(), ''])
                n += 1
            elif re.match(r'\| \d+ \|', line):
                print('sans position, ignore :', pays, line.strip())
    with open(CSV, 'w', newline='') as out:
        w = csv.writer(out)
        w.writerow(COLS)
        w.writerows(rows)
    print(len(rows), 'spots ->', os.path.relpath(CSV, ROOT))


def load():
    spots, errors, ids = [], [], set()
    for i, r in enumerate(csv.DictReader(open(CSV)), 2):
        try:
            s = (int(r['id']), r['nom'].strip(), float(r['lat']), float(r['lon']),
                 r['modele'].strip() or model(float(r['lat']), float(r['lon'])))
        except (ValueError, TypeError, AttributeError):
            errors.append(f'ligne {i} : illisible'); continue
        if s[0] in ids: errors.append(f'ligne {i} : numero {s[0]} deja pris')
        if s[0] < FIRST_ID: errors.append(f'ligne {i} : les numeros commencent a {FIRST_ID}')
        if not s[1]: errors.append(f'ligne {i} : nom vide')
        if not (-90 < s[2] < 90 and -180 <= s[3] <= 180) or (s[2] == 0 and s[3] == 0):
            errors.append(f'ligne {i} : position absurde')
        ids.add(s[0]); spots.append(s)
    by_lat = sorted(spots, key=lambda s: s[2])
    for j, a in enumerate(by_lat):
        for b in by_lat[j + 1:]:
            if b[2] - a[2] > 0.003: break
            if km(a[2], a[3], b[2], b[3]) < 0.3:
                errors.append(f'{a[0]} {a[1]} et {b[0]} {b[1]} : a moins de 300 m, doublon ?')
    return spots, errors


def tiles(spots):
    reach = {}                              # case -> spots a portee
    for s in spots:
        dy = MAX_KM / 111 + CELL
        dx = dy / max(math.cos(math.radians(s[2])), 0.2)
        for y in range(math.floor((s[2] - dy) / CELL), math.floor((s[2] + dy) / CELL) + 1):
            for x in range(math.floor((s[3] - dx) / CELL), math.floor((s[3] + dx) / CELL) + 1):
                wx = (x + 360) % 720 - 360
                reach.setdefault((y, wx), []).append(s)
    out = {}
    for (y, x), near in reach.items():
        hits = {}
        for i in range(17):
            for j in range(17):
                la, lo = (y + i / 16) * CELL, (x + j / 16) * CELL
                d, s = min((km(la, lo, s[2], s[3]), s) for s in near)
                if d <= MAX_KM: hits[s] = hits.get(s, 0) + 1
        if not hits: continue
        c = sorted(near, key=lambda s: km((y + .5) * CELL, (x + .5) * CELL, s[2], s[3]))
        keep = sorted(hits, key=lambda s: -hits[s])[:MAX_SPOTS]
        for s in c:                          # on complete avec les voisins, pour « Pres de moi »
            if len(keep) >= 10: break
            if s not in keep: keep.append(s)
        out[y, x] = keep
    return out


def build(dest):
    spots, errors = load()
    if errors:
        sys.exit('\n'.join(errors) + f'\n{len(errors)} probleme(s), rien n\'a ete ecrit')
    t = tiles(spots)
    base = os.path.join(dest, 'spots', 'v1')
    shutil.rmtree(base, ignore_errors=True)
    sizes = []
    for (y, x), ss in t.items():
        os.makedirs(os.path.join(base, str(y)), exist_ok=True)
        txt = json.dumps({'s': [[s[0], s[1], round(s[2], 3), round(s[3], 3), s[4]] for s in ss]},
                         ensure_ascii=False, separators=(',', ':'))
        open(os.path.join(base, str(y), f'{x}.json'), 'w').write(txt)
        sizes.append(len(txt.encode()))
    os.makedirs(os.path.join(base, 'id'))     # un spot par son numero (reglage « Numero du spot »)
    for s in spots:
        with open(os.path.join(base, 'id', f'{s[0]}.json'), 'w') as f:
            json.dump({'s': [[s[0], s[1], round(s[2], 3), round(s[3], 3), s[4]]]}, f,
                      ensure_ascii=False, separators=(',', ':'))
    pays = {int(r['id']): r['pays'] for r in csv.DictReader(open(CSV))}
    with open(os.path.join(dest, 'spots', 'monde.json'), 'w') as f:   # carte du site (docs/monde.html), avec le pays pour sa recherche
        json.dump([[s[0], s[1], round(s[2], 3), round(s[3], 3), pays[s[0]]] for s in spots], f, ensure_ascii=False, separators=(',', ':'))
    print(f'{len(spots)} spots -> {len(t)} fichiers dans {base}')
    print(f'taille : {sum(sizes) // len(sizes)} octets en moyenne, {max(sizes)} au maximum')


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else ''
    if cmd == 'init': init()
    elif cmd == 'build': build(sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, 'bin', 'spots-test'))
    else: sys.exit(__doc__)
