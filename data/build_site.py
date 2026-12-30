#!/usr/bin/env python3
"""Page d'accueil du site (GitHub Pages) : docs/index.html (francais), docs/en/index.html (anglais), docs/sitemap.xml.

  python3 data/build_site.py

Les nombres de spots viennent de data/spots_tree.json, celui des montres de manifest-public.xml."""
import datetime
import hashlib
import html
import json
import math
import os
import re

import france

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SITE = "https://amau96.github.io/windspot/"
APP = "apps/07953a53-9d49-4644-853b-a61e9815b791"
COLORS = ["#3A78D0", "#4FB8F0", "#7BDB4A", "#F2C037", "#F08A24", "#E24B4A"]   # WingFaceView.mc
LIMITS = [8, 12, 16, 20, 25]


def path(*p):
    return os.path.join(ROOT, *p)


def count(node):
    return sum(count(n) for n in node[1]) if isinstance(node[1], list) else 1


TREE = {g[0]: g for g in json.load(open(path("data", "spots_tree.json"), encoding="utf-8"))}


def write_france_spots():
    """docs/spots/france.json : les spots francais de la carte du monde (docs/monde.html)."""
    out = []

    def walk(n):
        if isinstance(n, list):
            if len(n) == 4 and isinstance(n[0], str) and isinstance(n[1], float):
                out.append([n[3], n[0], round(n[1], 3), round(n[2], 3)])
            else:
                for c in n:
                    walk(c)
    walk(list(TREE.values()))
    with open(path("docs", "spots", "france.json"), "w", encoding="utf-8") as f:
        json.dump(sorted(out), f, ensure_ascii=False, separators=(",", ":"))


write_france_spots()
SPOTS = sum(count(g) for g in TREE.values())
WORLD = sum(1 for _ in open(path("data", "spots_monde.csv"), encoding="utf-8")) - 1
TOTAL = SPOTS + WORLD
TOTAL_FR, TOTAL_EN = f"{TOTAL:,}".replace(",", "\u202f"), f"{TOTAL:,}"
WORLD_FR, WORLD_EN = f"{WORLD:,}".replace(",", "\u202f"), f"{WORLD:,}"
WATCHES = len(re.findall(r"<iq:product ", open(path("manifest-public.xml"), encoding="utf-8").read()))


def color(kn):
    return COLORS[sum(kn >= x for x in LIMITS)]


def watch():
    """Le cadran dessine en SVG : anneau 24 h, vent actuel, courbe sur 5 jours (donnees d'exemple)."""
    o = []
    day = [5, 5, 4, 4, 5, 6, 7, 8, 9, 10, 12, 14, 16, 18, 20, 21, 20, 18, 15, 13, 11, 9, 8, 7]
    def arc(d0, d1, col, width):
        a, b = [math.radians(d - 90) for d in (d0, d1)]
        return '<path d="M%.1f %.1fA186 186 0 0 1 %.1f %.1f" stroke="%s" stroke-width="%s"/>' % (
            186 * math.cos(a), 186 * math.sin(a), 186 * math.cos(b), 186 * math.sin(b), col, width)

    def dark(col):
        # heures passees : la couleur du vent a 35 % sur le noir, comme sur la montre
        return "#%02x%02x%02x" % tuple(round(int(col[i:i + 2], 16) * .35) for i in (1, 3, 5))

    tick = 14.4 * 15
    for h, kn in enumerate(day):
        d0, d1 = h * 15 + 1.2, h * 15 + 13.8
        if h < 14:
            o.append(arc(d0, d1, dark(color(kn)), 5))
        elif h == 14:
            # heure en cours : la partie deja passee est fine, jusqu'au trait blanc
            o.append(arc(d0, tick, dark(color(kn)), 5))
            o.append(arc(tick, d1, color(kn), 13))
        else:
            o.append(arc(d0, d1, color(kn), 13))
    ring = '<g fill="none">' + "".join(o) + "</g>"
    a = math.radians(14.4 * 15 - 90)
    ring += '<path d="M%.1f %.1fL%.1f %.1f" stroke="#fff" stroke-width="6" stroke-linecap="round"/>' % (
        174 * math.cos(a), 174 * math.sin(a), 199 * math.cos(a), 199 * math.sin(a))
    # soleil (lever) et lune (coucher) sur l'anneau, comme sur la montre
    for hh, sun in ((8.1, True), (19.8, False)):
        a = math.radians(hh * 15 - 90)
        x, y = 186 * math.cos(a), 186 * math.sin(a)
        ring += '<circle cx="%.1f" cy="%.1f" r="11.7" fill="#000"/>' % (x, y)
        if sun:
            rays = "".join('M%.1f %.1fL%.1f %.1f' % (x + 6 * math.cos(k * math.pi / 4), y + 6 * math.sin(k * math.pi / 4),
                                                    x + 9.2 * math.cos(k * math.pi / 4), y + 9.2 * math.sin(k * math.pi / 4))
                           for k in range(8))
            ring += '<circle cx="%.1f" cy="%.1f" r="3.7" fill="#ffc800"/><path d="%s" stroke="#ffc800" stroke-width="2"/>' % (x, y, rays)
        else:
            ring += ('<circle cx="%.1f" cy="%.1f" r="7.4" fill="#fff"/><circle cx="%.1f" cy="%.1f" r="6.2" fill="#000"/>'
                     % (x, y, x + 3.7, y - 2.7))
    peaks = [21, 14, 9, 17, 26]
    kns = [max(4, 5 + (p - 5) * math.exp(-((h - 15) / 4.2) ** 2) + 1.1 * math.sin(h * 1.3 + d))
           for d, p in enumerate(peaks) for h in range(24)]
    step, base = 240 / len(kns), 112
    bars = "".join('<path d="M%.1f %dV%.1f" stroke="%s"/>' % (-120 + (i + .5) * step, base, base - k * 2.5, color(k))
                   for i, k in enumerate(kns))
    line = "M" + "L".join("%.1f %.1f" % (-120 + (i + .5) * step, base - k * 2.5) for i, k in enumerate(kns))
    return ring, '<g stroke-width="2.4">%s</g><path d="%s" fill="none" stroke="#fff" stroke-width="2.5"/>' \
        '<path d="M-120 82H120" stroke="#fff" stroke-opacity=".55" stroke-dasharray="4 5"/>' % (bars, line)


# Kite et wing : dessines dans le decor sur grand ecran, et en petit dans les coins de la montre sur mobile
KITE = '''<path d="M624 368Q636 480 708 572M764 312Q756 446 714 560" stroke="#eafcff" stroke-opacity=".75" stroke-width="1.6" fill="none"/>
<g transform="translate(0 200)"><path fill="#f2552c" d="M618 176C612 108 676 62 772 100 716 98 662 120 646 180 636 170 626 168 618 176z"/><path fill="#b93616" d="M646 180C662 120 716 98 772 100 722 112 678 132 646 180z"/><path fill="#ffd9a0" d="M662 88l20-10 10 26-16 14z"/></g>'''
RIDER = '''<g fill="#06303f"><path d="M352 596l92-12c8-1 10 6 2 9l-70 14c-12 2-24-4-24-11z"/><path d="M372 590l14-34 12-22 10 4-6 24 16 28-9 4-18-24-8 22z"/><path d="M398 538l26 8 1-6-24-11z"/><circle cx="404" cy="522" r="8"/></g>
<path d="M421 551l8-15" stroke="#06303f" stroke-width="4" stroke-linecap="round" fill="none"/>'''
WING = '''<path fill="#35cfc0" d="M-78-234C-30-246 6-248 22-240C54-204 62-160 58-124L-96-106C-86-150-80-192-78-234z"/>
<path fill="#f4fbfa" d="M-78-234C-30-246 6-248 22-240L34-214-80-198zM-70-99L58-116C54-88 40-64 22-52L-68-52z"/>
<path fill="#35cfc0" d="M-70-99L58-116 54-98-69-82z"/>
<path fill="none" stroke="#f2552c" stroke-width="17" stroke-linecap="round" stroke-linejoin="round" d="M-78-234C-30-246 6-248 22-240C54-214 66-170 63-128C60-92 46-62 22-52L-68-52"/>
<path fill="none" stroke="#06303f" stroke-width="11" stroke-linecap="round" d="M-96-106L60-125"/>
<path d="M-44 6l-3 32" stroke="#06303f" stroke-width="10" fill="none"/>
<path fill="#ff9a70" d="M-68-9C-40-17 48-17 74-11C68 3 40 9-48 9C-64 7-72 0-68-9z"/>
<path fill="none" stroke="#06303f" stroke-width="17" stroke-linecap="round" stroke-linejoin="round" d="M-16-14L-6-46 6-72 24-42 30-14M6-72l6-40"/>
<circle cx="14" cy="-140" r="16" fill="#06303f"/>
<path fill="none" stroke="#06303f" stroke-width="10" stroke-linecap="round" stroke-linejoin="round" d="M10-112L-8-96-20-115M16-112L34-98 42-123"/>'''
# en petit : kitesurfeur eclairci et planche orange, pour ressortir sur la mer
KITE_WAKE = '''<path fill="none" stroke="#d8f6f4" stroke-width="4" stroke-linecap="round" opacity=".8" d="M350 606c-50 10-96 8-150 22M356 614c-36 10-60 10-96 22"/>'''
WING_WAKE = '''<path fill="none" stroke="#d8f6f4" stroke-width="7" stroke-linecap="round" opacity=".8" d="M-60 36c-30 6-70 4-110 16M-42 48c-24 8-50 8-80 18"/>'''
MINI = ('<g class="mini"><g transform="translate(-268 160) scale(.5) translate(-618 -300)">' + KITE +
        '<g transform="translate(286 22)">' + KITE_WAKE + RIDER.replace("#06303f", "#7fbfc8").replace('<path d="M352', '<path fill="#f2552c" d="M352') +
        '</g></g><g transform="translate(180 190) scale(.48) translate(110 250)">' + WING_WAKE + WING + '</g></g>')


def hero(t):
    ring, curve = watch()
    days = "".join('<text x="%d" y="137">%s</text>' % (-72 + i * 48, d) for i, d in enumerate(t["days"]))
    return f'''<svg class="scene" viewBox="0 0 1440 760" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#0c6f8c"/><stop offset="1" stop-color="#3fb0bd"/></linearGradient>
<linearGradient id="sea" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#12798c"/><stop offset="1" stop-color="#07485e"/></linearGradient></defs>
<path fill="url(#sky)" d="M0 0h1440v760H0z"/>
<path fill="#62c0c6" opacity=".55" d="M0 470c150-50 260-64 420-30 130 28 250-34 420-30 220 6 380 52 600 10v140H0z"/>
<g class="kite">{KITE}</g>
<path fill="url(#sea)" d="M0 548c120-22 230 16 360 4s220-34 380-8 250 18 360-4 230-10 340 6v214H0z"/>
<g class="kite" transform="translate(286 22)">{RIDER}
{KITE_WAKE}</g>
<path fill="#0b5a70" d="M0 640c170-34 300 24 480 8s300-40 470-8 320 26 490-10v130H0z"/><path fill="#073f53" d="M0 700c200-28 330 22 560 6s420-30 880 2v52H0z"/>
<g class="kite" transform="translate(448 706) scale(.62)">
<path fill="none" stroke="#d8f6f4" stroke-width="4" stroke-linecap="round" opacity=".8" d="M-56 2c-34 6-66 4-104 14M-50 10c-24 8-42 8-66 16"/>
<path fill="#f4fbfa" d="M2-4L-14-150C-58-132-88-92-86-40-58-30-28-18 2-4z"/><path fill="#f2552c" d="M-6-78l-78 4c-2 8-3 16-3 24l84-6z"/>
<path fill="none" stroke="#06303f" stroke-width="4" stroke-linecap="round" d="M4-2L-14-150"/>
<path fill="none" stroke="#06303f" stroke-width="5" stroke-linecap="round" d="M-6-62L-84-44"/>
<path fill="#06303f" d="M-62-2l110-8c14 0 18 5 4 9l-94 11c-12 1-26-6-20-12z"/>
<path fill="none" stroke="#06303f" stroke-width="10" stroke-linecap="round" stroke-linejoin="round" d="M-46-6l-2-28 14-10 18 16 6 22M-34-44l-4-28"/>
<circle cx="-36" cy="-86" r="10" fill="#06303f"/>
<path fill="none" stroke="#06303f" stroke-width="6" stroke-linecap="round" d="M-38-68l16 14 10-8M-38-68l-6 16"/></g>
<g class="kite" transform="translate(238 724) scale(.47)">
{WING_WAKE}
{WING}</g>
</svg>
<div class="first"><div class="say"><h1>{t["h1"]}</h1><p>{t["lead"]}</p><a class="go" href="{t["store"]}">{t["cta"]}</a><small>{t["free"]}</small></div>
<figure><svg class="watch" viewBox="-260 -330 520 660" role="img" aria-label="{html.escape(t["alt"])}">
<path fill="#17272e" d="M-120-330h240l26 160h-292zM-120 330h240l26-160h-292z"/><path fill="#24383f" d="M-120-330h60v150h-82zM-120 330h60v-150h-82z"/>
<g fill="#3c4d53"><rect x="222" y="-22" width="33" height="44" rx="7" transform="rotate(150)"/><rect x="222" y="-22" width="33" height="44" rx="7" transform="rotate(180)"/><rect x="222" y="-22" width="33" height="44" rx="7" transform="rotate(210)"/><rect x="222" y="-22" width="33" height="44" rx="7" transform="rotate(-30)"/><rect x="222" y="-22" width="33" height="44" rx="7" transform="rotate(30)"/></g>
<circle r="238" fill="#57686e"/><circle r="230" fill="#26343a"/><circle r="212" fill="#0d1417"/><circle r="205" fill="#000"/><radialGradient id="halo" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="188" fx="-90" fy="68"><stop stop-color="#19396f"/><stop offset="1" stop-color="#000"/></radialGradient><circle r="188" fill="url(#halo)"/><path id="bezel" fill="none" d="M-160.5 160.5A227 227 0 0 0 160.5 160.5"/><text font-size="17" font-weight="700" letter-spacing="4" fill="#aebbc0" text-anchor="middle"><textPath href="#bezel" startOffset="50%">GARMIN</textPath></text>
{ring}<g text-anchor="middle" fill="#fff" font-weight="700" font-size="17"><text y="-162">0</text><text x="166" y="6">6</text><text y="174">12</text><text x="-164" y="6">18</text></g>
<g text-anchor="middle" fill="#e6e4dc" font-size="25"><text y="-112">{t["date"]}</text><text y="-82" font-size="22" fill="#c8c6be">76 %&#160;&#160; {t["count"]} {t["steps"]}</text></g>
<g font-weight="800" font-size="92"><text x="-118" y="6" textLength="102" lengthAdjust="spacingAndGlyphs" fill="#e3dcf7">14</text><text x="-8" y="0" text-anchor="middle" font-size="80" fill="#e3dcf7">:</text><text x="12" y="6" textLength="104" lengthAdjust="spacingAndGlyphs" fill="#35cfc0">23</text></g>
<text text-anchor="middle" y="38" font-size="21" fill="#b8b6ae"><tspan fill="#f08a24" font-weight="700">20 {t["kn"]} &#8600;</tspan> · max 21 {t["kn"]} {t["at"]}</text>
{curve}<g text-anchor="middle" fill="#d0cec6" font-size="19">{days}</g><g fill="#b8b6ae"><path d="M-49 146.500a5.500 5.500 0 1 1 11 0c0 4.200-5.500 9.500-5.500 9.500s-5.500-5.300-5.500-9.500z"/><circle cx="-43.500" cy="146.500" r="2" fill="#000"/></g><text x="-31" y="155" font-size="15" font-weight="700" fill="#d0cec6">L'Almanarre</text>{MINI}</svg></figure></div>'''


def scale(t):
    names = ["< 8", "8–12", "12–16", "16–20", "20–25", "> 25"]
    return "".join(f'<li style="background:{c}"><b>{n}</b>{w}</li>' for c, n, w in zip(COLORS, names, t["winds"]))


def leaves(node):
    return [x for n in node[1] for x in leaves(n)] if isinstance(node[1], list) else [node]


def xy(lon, lat):
    """Carte de 720 x 700 : 70 unites par degre de latitude, longitudes resserrees comme a 46,5 degres nord."""
    return round((lon + 5.3) * 48.2, 1), round((51.2 - lat) * 70, 1)


ROWS = sorted(((count(g), n) for n, g in TREE.items()), reverse=True)


def view(pts, least=0):
    """Cadre carre autour d'une cote, avec une marge."""
    xs, ys = zip(*pts)
    side = max(max(max(xs) - min(xs), max(ys) - min(ys)) * 1.14 + 24, least)
    return "%.0f %.0f %.0f %.0f" % ((min(xs) + max(xs) - side) / 2, (min(ys) + max(ys) - side) / 2, side, side)


# Zones cliquables de la carte, dans l'ordre de t["zones"], avec la place de leur etiquette (lon, lat) :
# Manche, Bretagne, Atlantique, Mediterranee ouest, Mediterranee est, Corse, lacs
ZONES = [(0.0, 50.15), (-3.6, 46.85), (-3.1, 45.0), (3.7, 42.55), (6.5, 42.45), (7.6, 41.6), (2.3, 46.7)]
LAKES = len(ZONES) - 1


def zone(coast, department):
    code = department.rsplit("(", 1)[-1].rstrip(")")
    if coast == "Lacs":
        return LAKES
    if code in ("2A", "2B"):
        return 5
    if code in ("22", "29", "35", "56"):
        return 1
    if coast == "Manche":
        return 0
    if coast == "Atlantique":
        return 2
    return 4 if code in ("83", "06") else 3


def contour():
    """Contour precis des departements, charge par la carte au premier zoom (docs/contour.js).
    data/departements.geojson : IGN Admin Express simplifie, github.com/gregoiredavid/france-geojson."""
    deps = {}
    for f in json.load(open(path("data", "departements.geojson"), encoding="utf-8"))["features"]:
        g = f["geometry"]
        deps[f["properties"]["code"]] = "".join(
            "M" + "L".join("%.2f %.2f" % ((lon + 5.3) * 48.2, (51.2 - lat) * 70) for lon, lat in ring) + "Z"
            for polygon in (g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]) for ring in polygon)
    return "window.CONTOUR=%s;\n" % json.dumps(deps, separators=(",", ":"))


def contour_url(up):
    """Le numero change avec le contenu : un navigateur ne melange pas une page neuve et un ancien fichier garde en cache."""
    return "%scontour.js?v=%s" % (up, hashlib.md5(contour().encode()).hexdigest()[:8])


def carte(t):
    """Tous les spots sur le contour de data/france.py. Un trait de longueur nulle par spot : sa taille ne change pas au zoom.
    Les zones du littoral sont un halo autour de leurs spots, les lacs l'interieur des terres."""
    land = "".join("M" + "L".join("%g %g" % xy(*p) for p in ring) + "Z" for ring in france.rings())
    dots, groups, coast_views, names, dep_views = "", [], [], [], []
    spots = [[] for _ in ZONES]
    for i, (_, name) in enumerate(ROWS):
        coast_points = []
        for dep in TREE[name][1]:
            z = zone(name, dep[0])
            pts = [(*xy(x[2], x[1]), x[0]) for x in leaves(dep)]
            dots += '<path class="dots" d="%s"/>' % "".join("M%g %gh0" % p[:2] for p in pts)
            groups.append({"c": i, "z": z, "d": len(names), "s": pts})
            names.append(dep[0])
            dep_views.append(view([p[:2] for p in pts], 60))
            spots[z] += pts
            coast_points += pts
        coast_views.append(view([p[:2] for p in coast_points]))
    halos = "".join('<path class="zone" data-z="%d" d="%s"/>' % (z, "".join("M%g %gh0" % p[:2] for p in pts))
                    for z, pts in enumerate(spots[:LAKES]))
    tags = ""
    for z, (lon, lat) in enumerate(ZONES):
        x, y = xy(lon, lat)
        w = len(t["zones"][z]) * 11
        tags += '<g class="tag" data-z="%d" tabindex="0" role="button"><path d="M%g %gh%d"/><text x="%g" y="%g">%s</text></g>' % (
            z, x - w / 2, y, w, x, y, t["zones"][z])
    js = json.dumps({"g": groups, "n": names, "d": dep_views, "c": coast_views, "z": [view([p[:2] for p in pts]) for pts in spots]},
                    ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    return f"""<div class="map" data-contour="{contour_url(t["up"])}"><svg viewBox="-5 -5 730 710" role="group" aria-label="{html.escape(t["map_alt"])}"><path class="land" d="{land}"/>{halos}{dots}<path class="on" d=""/>{tags}</svg><button type="button" class="back" data-all="{t["all"]}" hidden></button><p class="dname" hidden></p><output hidden></output><ul class="names" hidden></ul></div><script type="application/json" id="spots-data">{js}</script>"""


def coasts(t):
    out = ""
    for i, (n, name) in enumerate(ROWS):
        zones = ", ".join(re.sub(r" \(\d+\)", "", z[0]) for z in TREE[name][1])
        out += f'<li><button type="button" aria-pressed="false" data-c="{i}"><b>{n}</b><span>{t["coast"][name]}</span></button><p>{zones}</p></li>'
    return out


# La carte : cote choisie mise en avant et agrandie, nom du spot le plus proche du doigt ou de la souris
SCRIPT = """<script>
(function(){
var D=JSON.parse(document.getElementById("spots-data").textContent),box=document.querySelector(".map"),svg=box.querySelector("svg"),
dots=svg.querySelectorAll(".dots"),land=svg.querySelector(".land"),rough=land.getAttribute("d"),loading=false,deps=null,on=svg.querySelector(".on"),tip=box.querySelector("output"),btn=document.querySelectorAll(".coasts button"),
areas=svg.querySelectorAll("[data-z]"),back=box.querySelector(".back"),dname=box.querySelector(".dname"),list=box.querySelector(".names"),
full=svg.getAttribute("viewBox"),cur=full.split(" ").map(Number),sel=null,run=0,calm=matchMedia("(prefers-reduced-motion:reduce)").matches;
function hide(){tip.hidden=true;on.setAttribute("d","")}
function go(v){var a=cur.slice(),b=v.split(" ").map(Number),t0=performance.now(),id=++run;
(function f(t){if(id!==run)return;var k=calm?1:Math.min(1,Math.max(0,(t-t0)/450)),e=1-Math.pow(1-k,3);cur=a.map(function(x,i){return x+(b[i]-x)*e});
svg.setAttribute("viewBox",cur.join(" "));if(k<1)requestAnimationFrame(f)})(t0)}
function shown(g){return !sel||g[sel.k]===sel.i}
// Trois niveaux : la France, une cote ("c", boutons de la liste) ou une zone ("z", carte), un departement ("d")
function label(v){return v.k==="c"?btn[v.i].querySelector("span").textContent:svg.querySelector(".tag[data-z='"+v.i+"']").textContent}
function mark(x,y){on.setAttribute("d","M"+x+" "+y+"h0")}
function bubble(s,text){var m=svg.getScreenCTM(),r=box.getBoundingClientRect();tip.textContent=text;tip.hidden=false;
var x=m.a*s[0]+m.e-r.left,y=m.d*s[1]+m.f-r.top,w=tip.offsetWidth,h=tip.offsetHeight;
tip.style.left=Math.max(0,Math.min(r.width-w,x-w/2))+"px";tip.style.top=(y-h-14<0?y+14:y-h-14)+"px"}
function dim(test){dots.forEach(function(d,n){d.classList.toggle("off",!test(D.g[n]))})}
// liste des spots du departement, sous la carte
function names(){list.textContent="";list.hidden=!sel||sel.k!=="d";if(list.hidden)return;
D.g.filter(shown).reduce(function(a,g){return a.concat(g.s)},[]).sort(function(a,b){return a[2].localeCompare(b[2])}).forEach(function(s){
var li=document.createElement("li"),b=document.createElement("button");b.type="button";b.textContent=s[2];
["pointerenter","focus","click"].forEach(function(t){b.addEventListener(t,function(){mark(s[0],s[1]);bubble(s,s[2])})});
["pointerleave","blur"].forEach(function(t){b.addEventListener(t,hide)});li.appendChild(b);list.appendChild(li)})}
// contour precis des departements des qu'on zoome, contour simplifie pour la France entiere
function outline(){if(sel&&!window.CONTOUR&&!loading){loading=true;var j=document.createElement("script");j.src=box.dataset.contour;
j.onload=outline;j.onerror=function(){loading=false};document.head.appendChild(j)}
if(window.CONTOUR&&!deps){var ns="http://www.w3.org/2000/svg";deps=document.createElementNS(ns,"g");
Object.keys(window.CONTOUR).forEach(function(c){var p=document.createElementNS(ns,"path");p.setAttribute("class","dep");p.setAttribute("data-code",c);p.setAttribute("d",window.CONTOUR[c]);deps.appendChild(p)});
svg.insertBefore(deps,land.nextSibling)}
if(deps){deps.style.display=sel?"":"none";land.style.display=sel?"none":""}light()}
// departement d'apres son contour : le meme numero que dans son nom (« Vendee (85) »), Paris et sa couronne pour la region
function matches(d,code){var n=/\((\w+)\)$/.exec(D.n[d]);return n?n[1]===code:/^(75|77|78|91|92|93|94|95)$/.test(code)}
// eclaire le departement pointe, ou celui qui est ouvert
function light(d){if(!deps)return;if(d===undefined)d=sel&&sel.k==="d"?sel.i:-1;
[].forEach.call(deps.children,function(p){p.classList.remove("next");p.classList.toggle("lit",d>=0&&matches(d,p.dataset.code))})}
// au niveau departement : un voisin qui a des spots, sauf si le pointeur est sur un point du departement ouvert.
// Un departement present dans deux cotes (Var, Aude) : d'abord celui de la zone d'ou l'on vient
function neighbour(e){var code=e.target.dataset&&e.target.dataset.code;if(!code||matches(sel.i,code))return -1;
var m=svg.getScreenCTM(),found=-1,rank=0,coast=D.g.filter(shown)[0].c;
if(D.g.some(function(g){return shown(g)&&g.s.some(function(s){return Math.hypot(m.a*s[0]+m.e-e.clientX,m.d*s[1]+m.f-e.clientY)<18})}))return -1;
D.g.forEach(function(g){if(!matches(g.d,code))return;var r=sel.from&&g[sel.from.k]===sel.from.i?3:(g.c===coast?2:1);if(r>rank){rank=r;found=g.d}});return found}
// niveau d'ou l'on vient pour un voisin : le meme s'il le contient, sinon sa zone
function parent(d){var g=D.g.filter(function(g){return g.d===d})[0];return sel.from&&g[sel.from.k]===sel.from.i?sel.from:{k:"z",i:g.z}}
// departement sous le pointeur, dans une cote ou une zone : un point tout proche, sinon la surface, sinon un point voisin
function depAt(e){var m=svg.getScreenCTM(),best=30,dep=-1,spot=null,code=e.target.dataset&&e.target.dataset.code,area=-1;
D.g.forEach(function(g){if(!shown(g))return;if(code&&matches(g.d,code))area=g.d;
g.s.forEach(function(s){var d=Math.hypot(m.a*s[0]+m.e-e.clientX,m.d*s[1]+m.f-e.clientY);if(d<best){best=d;dep=g.d;spot=s}})});
if(best>=10&&area>=0){dep=area;spot=null}
return {d:dep,at:spot||[(e.clientX-m.e)/m.a,(e.clientY-m.f)/m.d]}}
function show(v){sel=v;hide();hot(-1);
btn.forEach(function(b){b.setAttribute("aria-pressed",!!sel&&sel.k==="c"&&+b.dataset.c===sel.i)});
dim(shown);svg.classList.toggle("zoomed",!!sel);svg.classList.toggle("deep",!!sel&&sel.k==="d");back.hidden=!sel;
dname.hidden=!sel||sel.k!=="d";if(!dname.hidden)dname.textContent=D.n[sel.i];
if(sel)back.textContent="\u2190 "+(sel.from?label(sel.from):back.dataset.all);
names();outline();go(sel?D[sel.k][sel.i]:full);
if(box.getBoundingClientRect().top<0)box.scrollIntoView({behavior:calm?"auto":"smooth",block:"start"})}
// une cote ou une zone ; le meme choix une seconde fois revient a la France
function pick(k,i){show(sel&&sel.k===k&&sel.i===i?null:{k:k,i:i})}
btn.forEach(function(b){b.addEventListener("click",function(){pick("c",+b.dataset.c)})});
back.addEventListener("click",function(){show(sel.from||null)});
function hot(z){areas.forEach(function(a){a.classList.toggle("hot",+a.getAttribute("data-z")===z)});
if(!sel)dim(function(g){return z<0||g.z===z})}
// zone sous le pointeur : etiquette, sinon spot le plus proche, sinon halo du littoral, sinon terres (lacs)
function under(e,hit){var a=e.target.closest("[data-z]");if(a&&a.classList.contains("tag"))return +a.getAttribute("data-z");
if(hit)return hit.z;if(a)return +a.getAttribute("data-z");return e.target.classList.contains("land")?D.z.length-1:-1}
function near(e){
// dans une cote ou une zone : tout le departement reagit
if(sel&&sel.k!=="d"){var t=depAt(e);light(t.d);dim(function(g){return shown(g)&&(t.d<0||g.d===t.d)});on.setAttribute("d","");
if(t.d<0)tip.hidden=true;else bubble(t.at,D.n[t.d]);return}
if(sel&&sel.k==="d"&&deps){var n=neighbour(e),c=svg.getScreenCTM();
[].forEach.call(deps.children,function(p){p.classList.toggle("next",n>=0&&matches(n,p.dataset.code))});
if(n>=0){on.setAttribute("d","");bubble([(e.clientX-c.e)/c.a,(e.clientY-c.f)/c.d],D.n[n]);return}}
var m=svg.getScreenCTM(),best=e.pointerType==="touch"?30:18,hit=null;
var z=-1,dep=-1;
D.g.forEach(function(g){if(!shown(g))return;g.s.forEach(function(s){var d=Math.hypot(m.a*s[0]+m.e-e.clientX,m.d*s[1]+m.f-e.clientY);if(d<best){best=d;hit=s;z=g.z;dep=g.d}})});
if(!sel)hot(under(e,hit&&{z:z}));
if(!hit||e.target.closest(".tag"))return hide();
mark(hit[0],hit[1]);bubble(hit,hit[2])}
svg.addEventListener("pointermove",near);svg.addEventListener("pointerdown",near);
svg.addEventListener("pointerleave",function(e){if(e.pointerType!=="touch"){hide();hot(-1);light();if(sel)dim(shown)}});
svg.addEventListener("click",function(e){var m=svg.getScreenCTM(),best=18,z=-1;
if(sel){if(sel.k==="d"){var n=deps?neighbour(e):-1;if(n>=0)show({k:"d",i:n,from:parent(n)});return}var t=depAt(e);if(t.d>=0)show({k:"d",i:t.d,from:sel});return}
D.g.forEach(function(g){g.s.forEach(function(s){var d=Math.hypot(m.a*s[0]+m.e-e.clientX,m.d*s[1]+m.f-e.clientY);if(d<best){best=d;z=g.z}})});
z=under(e,z<0?null:{z:z});if(z>=0)pick("z",z)});
svg.addEventListener("keydown",function(e){var a=e.target.closest(".tag");if(a&&(e.key==="Enter"||e.key===" ")){e.preventDefault();pick("z",+a.getAttribute("data-z"))}});
})();
</script>"""



TRACKER = """
<script async src="https://www.googletagmanager.com/gtm.js?id=GTM-PDPX7L2J"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag(){dataLayer.push(arguments);}
gtag('js', new Date());
</script>
"""

# Fiche pour les moteurs de recherche (JSON-LD) : description, fonctions, mots-cles
LD = {
    "fr": (f"Cadran gratuit pour montre Garmin qui affiche le vent de ton spot : force en nœuds, direction et prévisions à 5 jours. Pour le wingfoil (wing), le kitesurf et la planche à voile (windsurf), sur {TOTAL_FR} spots en France.",
           ["Vent actuel en nœuds avec sa direction", "Vent maximum de la journée et son heure", "Prévisions de vent sur 5 jours",
            "Vent heure par heure autour du cadran", f"{TOTAL_FR} spots, le plus proche choisi automatiquement",
            "Modèles météo AROME HD, ARPEGE et ICON", f"{WATCHES} modèles de montres Garmin compatibles"],
           "Garmin, Connect IQ, cadran, vent, prévisions de vent, wingfoil, wing, kitesurf, planche à voile, windsurf"),
    "en": (f"Free watch face for Garmin watches showing the wind at your spot: speed in knots, direction and a 5-day forecast. For wing foiling, kitesurfing and windsurfing, with {TOTAL_EN} spots in France and worldwide.",
           ["Current wind in knots with its direction", "Day's maximum wind and when it comes", "5-day wind forecast",
            "Hour-by-hour wind around the dial", f"{TOTAL_EN} spots, nearest one picked automatically",
            "AROME HD, ARPEGE and ICON weather models", f"{WATCHES} compatible Garmin watch models"],
           "Garmin, Connect IQ, watch face, wind, wind forecast, wing foil, wingfoil, kitesurfing, windsurfing"),
}


def page(t):
    ld = {"@context": "https://schema.org", "@type": "SoftwareApplication", "name": "Windspot", "url": t["url"],
          "description": LD[t["lang"]][0], "featureList": LD[t["lang"]][1], "keywords": LD[t["lang"]][2],
          "screenshot": [SITE + "img/" + f for f, _, _ in t["shots"]], "applicationCategory": "SportsApplication", "operatingSystem": "Garmin Connect IQ",
          "image": SITE + "img/windspot.png", "installUrl": t["store"], "inLanguage": "fr",
          "sameAs": ["https://apps.garmin.com/" + APP, "https://github.com/amau96/windspot"],
          "offers": {"@type": "Offer", "price": "0", "priceCurrency": "EUR"}}
    ld["author"] = {"@type": "Person", "name": "Amau96", "url": "https://github.com/amau96"}
    plain = lambda x: html.unescape(re.sub(r"<[^>]+>", "", x)).strip()
    # memes questions que la FAQ visible, sans les liens
    ld_faq = {"@context": "https://schema.org", "@type": "FAQPage", "inLanguage": t["lang"],
              "mainEntity": [{"@type": "Question", "name": q, "acceptedAnswer": {"@type": "Answer", "text": plain(a)}}
                             for q, a in t["faq"]]}
    faq = "".join(f"<div><h3>{q}</h3><p>{a}</p></div>" for q, a in t["faq"])
    shots = "".join(f'<figure><img src="{t["up"]}img/{f}" width="400" height="400" loading="lazy" alt="{html.escape(a)}"><figcaption>{c}</figcaption></figure>'
                    for f, a, c in t["shots"])
    how = "".join(f"<div><h3>{h}</h3>{p}</div>" for h, p in t["how"])
    reads = "".join(f"<div><h3>{h}</h3><p>{p}</p></div>" for h, p in t["reads"])
    fams = "".join(f"<div><dt>{a}</dt><dd>{b}</dd></div>" for a, b in t["fams"])
    return f'''<!DOCTYPE html>
<!-- Genere par data/build_site.py : ne pas modifier a la main -->
<html lang="{t["lang"]}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{t["title"]}</title>
<meta name="description" content="{html.escape(t["desc"])}">
<meta name="msvalidate.01" content="48052B8503CEB04032A7326DDC48E6E0">
<link rel="canonical" href="{t["url"]}">
<link rel="alternate" hreflang="fr" href="{SITE}">
<link rel="alternate" hreflang="en" href="{SITE}en/">
<link rel="alternate" hreflang="x-default" href="{SITE}">
<meta property="og:type" content="website">
<meta property="og:title" content="{t["title"]}">
<meta property="og:description" content="{html.escape(t["desc"])}">
<meta property="og:url" content="{t["url"]}">
<meta property="og:image" content="{SITE}img/windspot.png">
<meta property="og:site_name" content="Windspot">
<meta property="og:locale" content="{"fr_FR" if t["lang"] == "fr" else "en_US"}">
<meta name="twitter:card" content="summary">
<link rel="icon" href="{t["up"]}img/windspot.png">
<script type="application/ld+json">{json.dumps(ld, ensure_ascii=False)}</script>
<script type="application/ld+json">{json.dumps(ld_faq, ensure_ascii=False)}</script>
<style>
:root{{color-scheme:light;--deep:#073f53;--ink:#0c2a35;--sand:#fff;--kite:#d9431c}}
*{{box-sizing:border-box;min-width:0}}
body{{margin:0;background:#fff;color:var(--ink);font:17px/1.55 "Avenir Next","Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;overflow-x:clip}}
a{{color:inherit;text-underline-offset:3px}}a:focus-visible{{outline:3px solid #ffd9a0;outline-offset:3px}}
h1,h2,h3,p,ul,dl,dd,figure{{margin:0;padding:0}}ul{{list-style:none}}
h1{{font-size:clamp(34px,4.6vw,52px);line-height:1.05;font-weight:800;text-wrap:balance}}
h2{{font-size:clamp(28px,3.4vw,42px);line-height:1.08;font-weight:800;text-wrap:balance;margin-bottom:14px}}
h3{{font-size:20px;line-height:1.25;margin-bottom:6px}}p{{max-width:66ch}}
.band{{padding:clamp(44px,6vw,88px) max(5vw,16px)}}.band>*{{max-width:1240px;margin-inline:auto}}
header{{position:relative;color:#fff;background:var(--deep);overflow:hidden}}
.scene{{position:absolute;inset:0;width:100%;height:100%}}
nav{{position:relative;display:flex;flex-wrap:wrap;gap:4px 24px;align-items:center;max-width:calc(1240px + 2*max(5vw,16px));margin:auto;padding:14px max(5vw,16px);font-weight:600}}
nav b{{font-size:22px;font-weight:800;margin-right:auto}}nav a{{padding:10px 0;text-decoration:none}}nav a:hover{{text-decoration:underline}}
nav{{z-index:5;padding-right:calc(max(5vw,16px) + 56px)}}.burger{{position:absolute;top:16px;right:max(5vw,16px)}}.burger summary{{display:block;width:44px;height:44px;border:1px solid #fff9;border-radius:8px;font-size:24px;line-height:42px;text-align:center;list-style:none;cursor:pointer}}.burger summary::-webkit-details-marker{{display:none}}.burger summary:focus-visible{{outline:3px solid #ffd9a0;outline-offset:3px}}
.burger div{{position:absolute;top:52px;right:0;display:grid;width:max-content;padding:8px 20px;border-radius:12px;background:#052f3f;box-shadow:0 8px 24px #0006}}
.first{{position:relative;display:grid;grid-template-columns:minmax(0,1fr) minmax(0,.9fr);gap:32px;align-items:center;max-width:calc(1240px + 2*max(5vw,16px));margin:auto;padding:8px max(5vw,16px) 36px;min-height:600px}}
.say{{align-self:start;padding-top:56px;max-width:480px}}.say p{{font-size:20px;margin:18px 0 26px;max-width:34ch}}.say small{{display:block;margin-top:12px;font-size:15px}}
.go{{display:inline-block;background:var(--kite);color:#fff;font-weight:700;font-size:18px;padding:14px 24px;border-radius:8px;text-decoration:none}}.go:hover{{background:#b93616}}
.watch{{display:block;width:min(100%,490px);margin:auto;font-family:"Roboto Condensed","Avenir Next Condensed","Arial Narrow",Arial,sans-serif}}
.three{{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:36px;margin-top:34px}}
.scale{{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));margin-top:44px;border-radius:10px;overflow:hidden}}
.scale li{{padding:20px 14px;color:#06202a;font-size:15px;line-height:1.3}}.scale li:first-child{{color:#fff}}.scale b{{display:block;font-size:24px}}
.note{{margin-top:12px;font-size:15px}}
#changer-de-spot .note{{margin-top:22px;max-width:1240px}}#changer-de-spot ol+p,#changer-de-spot p+p{{margin-top:10px}}ol{{margin:0;padding-left:20px}}li+li{{margin-top:4px}}.scale li+li{{margin-top:0}}
.sea{{background:var(--deep);color:#fff}}.two{{display:grid;grid-template-columns:minmax(0,.8fr) minmax(0,1fr);gap:clamp(32px,6vw,90px)}}.two p+p{{margin-top:14px}}
.spots{{row-gap:26px;grid-template-rows:auto 1fr}}.spots .map{{grid-column:2;grid-row:1/3}}.coasts li{{padding:6px 0}}.coasts p{{font-size:15px;padding-left:112px}}
.coasts button{{display:grid;grid-template-columns:86px minmax(0,1fr);gap:14px;align-items:center;width:100%;padding:6px 12px;border:1px solid #3d7f93;border-radius:8px;background:none;color:inherit;font:inherit;text-align:left;cursor:pointer}}
.coasts b{{font-size:38px;line-height:1;font-weight:800}}.coasts span{{font-size:20px;font-weight:700;text-decoration:underline;text-decoration-thickness:1px;text-underline-offset:5px}}
.coasts button:hover{{background:#0f5a72}}.coasts button[aria-pressed=true]{{background:#ffd9a0;color:#06202a}}.coasts button:focus-visible{{outline:3px solid #ffd9a0;outline-offset:3px}}
.map{{position:sticky;top:20px;align-self:start}}.map svg{{display:block;background:#0a5269;border-radius:12px;width:100%;aspect-ratio:73/71;touch-action:pan-y;cursor:crosshair}}
.land{{fill:#2a7f95;stroke:#8fd3d6;stroke-width:1;stroke-linejoin:round;vector-effect:non-scaling-stroke}}
.dots,.on{{fill:none;stroke:#ff9a70;stroke-width:7;stroke-linecap:round;vector-effect:non-scaling-stroke;transition:opacity .3s}}.dots.off{{opacity:.15}}.on{{stroke:#fff;stroke-width:14}}
.zone{{fill:none;stroke:#ffd9a0;stroke-width:30;stroke-linecap:round;opacity:.16;cursor:pointer;transition:opacity .2s}}.zone.hot{{opacity:.45}}
.tag{{cursor:pointer;outline:none}}.tag path{{stroke:#fff;stroke-width:32;stroke-linecap:round}}.tag text{{fill:#06202a;font-size:20px;font-weight:700;text-anchor:middle;dominant-baseline:central}}.tag.hot path,.tag:focus-visible path{{stroke:#ffd9a0}}
.zoomed .zone,.zoomed .tag{{display:none}}.map svg:not(.deep) .land,.map svg.zoomed:not(.deep){{cursor:pointer}}.map svg.deep{{cursor:default}}
.dep{{fill:#2a7f95;stroke:#8fd3d6;stroke-width:1;stroke-linejoin:round;vector-effect:non-scaling-stroke}}.dep.lit{{fill:#43a0b5}}.dep.next{{fill:#358da3;cursor:pointer}}\n.names{{display:flex;flex-wrap:wrap;gap:6px;margin:10px 0 0;padding:0;list-style:none;max-height:30vh;overflow:auto}}.names[hidden]{{display:none}}.names button{{padding:4px 10px;border:1px solid #3d7f93;border-radius:16px;background:none;color:inherit;font:inherit;font-size:15px;cursor:pointer}}.names button:hover,.names button:focus-visible{{background:#ffd9a0;color:#06202a}}\n.map .back{{position:absolute;top:10px;left:10px;padding:8px 14px;border:0;border-radius:20px;background:#fff;color:#06202a;font:inherit;font-size:15px;font-weight:700;cursor:pointer}}.map .back[hidden]{{display:none}}.map .dname{{position:absolute;top:10px;right:10px;margin:0;max-width:calc(100% - 170px);padding:8px 14px;border:1px solid #8fd3d6;border-radius:20px;background:#052f3f;color:#fff;font-size:15px;font-weight:700;line-height:1.2;pointer-events:none}}.map .dname[hidden]{{display:none}}
.map output{{position:absolute;max-width:100%;padding:5px 11px;border-radius:6px;background:#fff;color:#06202a;font-size:15px;font-weight:700;pointer-events:none}}.map output[hidden]{{display:none}}
.shots img{{display:block;width:100%;height:auto;border-radius:12px}}figcaption{{margin-top:10px;font-size:15px}}
.sun{{background:#ffd9a0}}dl{{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:20px 48px;margin-top:28px}}dt{{font-weight:800;font-size:20px}}
.faq{{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:30px 56px;margin-top:26px}}
footer{{background:#052f3f;color:#fff;font-size:15px}}footer .links{{display:flex;flex-wrap:wrap;gap:4px 26px;margin-bottom:14px}}footer .links a{{padding:8px 0}}footer .go{{margin-bottom:28px}}
.mini{{display:none}}
@media(max-width:1180px){{.kite{{display:none}}}}
@media(max-width:800px){{.say{{max-width:none}}.go{{font-size:16px;padding:14px 18px}}.first,.two,.three,.faq,dl{{grid-template-columns:minmax(0,1fr)}}.say{{padding-top:20px}}.say p{{max-width:none}}.watch{{width:min(84%,360px);overflow:visible}}.mini{{display:inline}}.dots{{stroke-width:5}}.spots .map{{position:relative;top:0;grid-column:1;grid-row:auto}}.spots{{grid-template-rows:none}}.scale{{grid-template-columns:repeat(3,minmax(0,1fr))}}.first{{padding-bottom:20px}}}}
</style>
</head>
<body>
<header>
{hero(t).split('<div class="first">')[0]}<nav><b>Windspot</b><a href="#spots">{t["nav"][0]}</a><a href="{t["world"][0]}">{t["world"][1]}</a><a href="#montres">{t["nav"][1]}</a><a href="{t["other"][0]}" hreflang="{t["other"][2]}" lang="{t["other"][2]}">{t["other"][1]}</a><details class="burger"><summary aria-label="Menu">☰</summary><div onclick="this.parentNode.open=false"><a href="#faq">{t["h_faq"]}</a><a href="#changer-de-spot">{t["h_how"]}</a>{t["links"]}</div></details></nav>
<div class="first">{hero(t).split('<div class="first">')[1]}
</header>
<main>
<section class="band"><h2>{t["h_read"]}</h2><div class="three">{reads}</div><ul class="scale">{scale(t)}</ul><p class="note">{t["scale_note"]}</p></section>
<section class="band sea" id="spots"><div class="two spots"><div><h2>{t["h_spots"]}</h2>{t["spots"]}</div>{carte(t)}<ul class="coasts">{coasts(t)}</ul></div></section>
<section class="band"><h2>{t["h_shots"]}</h2><div class="three shots">{shots}</div></section>
<section class="band sun" id="montres"><h2>{t["h_watch"]}</h2><p>{t["watch"]}</p><dl>{fams}</dl></section>
<section class="band" id="changer-de-spot"><h2>{t["h_how"]}</h2><p>{t["how_lead"]}</p><div class="three">{how}</div><p class="note">{t["how_note"]}</p></section>
<section class="band" id="faq"><h2>{t["h_faq"]}</h2><div class="faq">{faq}</div></section>
</main>
<footer class="band"><div><a class="go" href="{t["store"]}">{t["cta"]}</a><div class="links">{t["links"]}</div><p>{t["legal"]}</p><p>{t["map_credit"]}</p></div></footer>
{SCRIPT}
{TRACKER}
</body>
</html>
'''


FAMS = [("fēnix", "5, 6, 7, 8, 9, E, Chronos"), ("Forerunner", "70, 165, 170, 245, 255, 265, 570, 645, 745, 935, 945, 955, 965, 970"),
        ("Venu &amp; vívoactive", "Venu, Venu 2, 3, 4 · vívoactive 3, 4, 5, 6"), ("epix &amp; Enduro", "epix (Gen 2), epix Pro · Enduro, Enduro 2, 3, 4"),
        ("Instinct", "Instinct 3 AMOLED, Instinct 3 Solar, Crossover AMOLED"), ("quatix, tactix, MARQ", "quatix 5, 6, 7, 8 · tactix Charlie, Delta, 7, 8 · MARQ"),
        ("Descent", "Mk1, Mk2, Mk3, G2"), ("Approach &amp; D2", "Approach S50, S70, S72 · D2 Air, Delta, Mach 1, Mach 2")]
SOFT = 'Garmin, Connect IQ'
FR = dict(
    lang="fr", up="", url=SITE, store="https://apps.garmin.com/fr-FR/" + APP, other=("en/", "English", "en"),
    title="Windspot : cadran Garmin de prévisions de vent (kite, wing, windsurf)",
    desc=f"Cadran gratuit pour montres Garmin : le vent de ton spot en nœuds, heure par heure et sur 5 jours. Kitesurf, wingfoil, windsurf. {TOTAL_FR} spots en France et dans le monde, {WATCHES} modèles de montres.",
    world=("monde.html?fr", "Spots monde"), nav=("Spots France", "Montres"), h1="Le vent de ton spot, sur ta montre Garmin",
    lead="Windspot est un cadran de prévisions de vent pour le kitesurf, le wingfoil et le windsurf.",
    cta="Installer depuis le Connect IQ Store", free=f"Gratuit · {TOTAL_FR} spots · {WATCHES} modèles de montres",
    alt="Le cadran Windspot (exemple) : 14 h 23, vent actuel 20 nœuds, maximum 21 nœuds à 15 h, anneau de 24 heures, courbe sur 5 jours, spot L'Almanarre",
    date="sam. 3 oct.", steps="pas", kn="nd", at="à 15h", days=["di", "lu", "ma", "me"], count="6 240",
    h_read="Tu regardes l'heure, tu sais si ça souffle",
    reads=[("L'anneau : ta journée", "Le vent d'aujourd'hui heure par heure, de minuit à minuit. Chaque couleur est une force de vent, le trait blanc marque l'heure actuelle, et le soleil et la lune marquent le lever et le coucher du soleil. À partir de la version 1.0.50, un réglage du téléphone permet de les retirer."),
           ("Le chiffre : maintenant", "Le vent actuel en nœuds avec sa direction, puis le maximum de la journée et son heure. Avant le coucher du soleil, il passe au lendemain."),
           ("La courbe : 5 jours", "Les prochains jours d'un coup d'œil, pour repérer les créneaux. La ligne pointillée marque 12 nœuds, ou le seuil que tu choisis dans les réglages du téléphone.")],
    winds=["très faible", "léger", "modéré", "soutenu", "fort", "très fort"],
    scale_note="En nœuds. Vent moyen à 10 m : les rafales ne sont pas affichées. Le vert commence à 12 nœuds, ou au seuil que tu choisis.",
    h_spots=f"{TOTAL_FR} spots, et le plus proche choisi tout seul",
    spots=f"<p><b>{SPOTS} en France</b>, sur la carte, et <b>{WORLD_FR} ailleurs dans le monde</b> : <a href=\"monde.html?fr\">voir la carte du monde</a>.</p><p>En réglage « Automatique », Windspot prend le spot le plus proche de la dernière position connue de ta montre. Tu pars en vacances ? Il change dès qu'un autre spot est plus proche d'au moins 5 km.</p><p>Tu préfères toujours le même ? Choisis-le dans la liste, il ne bougera plus.</p>",
    coast={"Atlantique": "Atlantique", "Méditerranée": "Méditerranée", "Manche": "Manche", "Lacs": "Lacs et plans d'eau"},
    map_alt=f"Carte de France des {SPOTS} spots de Windspot",
    map_credit="Contours de la carte zoomée : IGN Admin Express, via france-geojson.",
    all="Toute la France", zones=["Manche", "Bretagne", "Atlantique", "Méd. ouest", "Méd. est", "Corse", "Lacs"],
    h_shots="Sur la montre",
    shots=[("cadran-forerunner-970.jpg", "Cadran Windspot sur Garmin Forerunner 970", "Forerunner 970, écran AMOLED (données d'essai)"), ("cadran-fenix-6.jpg", "Cadran Windspot sur Garmin fenix 6", "fēnix 6, écran toujours allumé (données d'essai)"), ("choix-spot.jpg", "Choix du spot sur la montre : Atlantique, Manche, Méditerranée", "Choix du spot, par côte et département")],
    h_watch=f"{WATCHES} modèles Garmin compatibles", watch="Les principales gammes sont ci-dessous. La liste exacte, taille par taille, est sur la fiche du Connect IQ Store.", fams=FAMS,
    h_how="Changer de spot", how_lead="Au départ, Windspot prend le spot le plus proche (à moins de 150 km). Tu peux en choisir un autre depuis la montre ou le téléphone.",
    how=[("Sur la montre", "<ol><li>Depuis le cadran, maintiens le bouton UP pendant 2 secondes.</li><li>Va sur Cadran de montre › Windspot.</li><li>Appuie sur START › Personnaliser.</li><li>Choisis le spot, puis Sauvegarder.</li></ol>"),
         ("Sur le téléphone", "<ol><li>Ouvre l'app Connect IQ et touche <b>Appareil</b>, en bas.</li><li>Ouvre <b>Mes cadrans de montre</b>, puis <b>Windspot</b>.</li><li>Touche <b>Paramètres</b> et choisis dans la liste <b>Spot</b>.</li><li>Touche <b>Enregistrer</b>.</li></ol><p>« Automatique (le plus proche) » revient au choix automatique.</p>"),
         ("Selon ta montre", "<p><b>Montre seulement</b> : fēnix 5 Plus et 6, Forerunner 245, 745 et 945, la première Venu, vívoactive 4… La liste n'apparaît pas sur le téléphone.</p><p><b>Téléphone seulement</b> : fēnix 5, Forerunner 645 et 935, vívoactive 3… Si ton spot n'est pas dans la liste, tape son <a href=\"spots\">numéro</a> dans « Numéro du spot ».</p>")],
    how_note="Les boutons décrits sont ceux de la Forerunner 970 : sur une autre montre, leur nom ou leur place change.",
    h_faq="Questions fréquentes",
    faq=[("D'où viennent les prévisions ?", "Des modèles AROME HD et ARPEGE de Météo-France et ICON du service météo allemand, combinés heure par heure et reçus via Open-Meteo."),
         ("Faut-il avoir son téléphone ?", "Oui, pour recevoir les nouvelles prévisions : la montre passe par l'app Garmin Connect. Celles déjà reçues restent affichées sans lui."),
         ("Aucune prévision ne s'affiche ?", "Ouvre Garmin Connect sur ton téléphone. Sur Android, règle aussi sa batterie sur « Non restreinte » pour qu'elle ne soit pas fermée en arrière-plan."),
         ("Comment changer de spot ?", "Depuis la montre ou l'app Connect IQ, selon le modèle. <a href=\"#changer-de-spot\">Voir les étapes</a>"),
         ("Quand le spot automatique change-t-il ?", "Quand tu regardes ta montre, Windspot compare sa position avec celle de la dernière recherche : au-delà de 15 km, il cherche tout de suite, sinon au plus une fois par heure. Il change seulement si un autre spot est au moins 5 km plus près, et jamais vers un spot ignoré. Près d'une frontière ou hors de France, cela peut prendre un peu plus de temps, car la montre va chercher les spots sur le site via ton téléphone. Un spot choisi à la main ne bouge jamais."),
         ("Le spot ne suit pas après un trajet ?", "Un cadran n'a pas le droit de demander à la montre de calculer sa position GPS : Garmin ne le permet pas. Windspot lit seulement la dernière position connue, celle de ta dernière activité GPS ou de la météo Garmin, par exemple. Lance une activité en extérieur, attends que le GPS accroche, puis reviens sur le cadran."),
         ("Le spot choisi en automatique ne m'intéresse pas ?", "Tu peux l'ignorer depuis la montre : quand il est affiché, maintiens le bouton UP, va sur Cadran de montre › Windspot › Personnaliser, puis touche « Ignorer ce spot ». Le suivant prend sa place et le mode automatique continue. « Réactiver les spots », dans le même menu, annule. À partir de la version 1.0.47, sur les montres qui ont ce menu (pas l'Instinct 3 Solar)."),
         ("Tu navigues dès 9 ou 10 nœuds ?", "Change le seuil de vent, réglé sur 12 nœuds au départ. Sur le téléphone, ouvre l'app Connect IQ, touche Appareil › Mes cadrans de montre › Windspot › Paramètres, puis règle « Seuil de vent » entre 8 et 20 nœuds et enregistre. La ligne pointillée se place à ce seuil et le vert commence à partir de lui ; en dessous, le vent reste en bleu. À partir de la version 1.0.48."),
         ("Changer le fond du cadran (écran AMOLED) ?", "Sur les montres à écran AMOLED, le fond est noir au départ. Sur le téléphone, ouvre l'app Connect IQ, touche Appareil › Mes cadrans de montre › Windspot › Paramètres, puis choisis « Fond du cadran » : Noir, Halo bleu, Halo et kite ou Halo et wing, et enregistre. Le fond ne s'affiche pas en veille. Halo bleu à partir de la version 1.0.50, kite et wing à partir de la 1.0.51."),
         ("Ma position est-elle envoyée ?", "Elle est comparée à la liste des spots sur la montre. Seulement si aucun spot n'est assez près (ou si le plus proche est à plus de 40 km), une position approximative (à 10 km près) est jointe aux statistiques anonymes, pour savoir où ajouter des spots. <a href=\"privacy\">Confidentialité</a>"),
         ("Et hors de France ?", f"Oui, avec {WORLD_FR} spots, à partir de la version 1.0.34 et sauf sur les montres les plus anciennes (fēnix 5, fēnix 6…). <a href=\"monde.html?fr\">Carte et numéros des spots</a>"),
         ("Quelle application Garmin pour le wingfoil ?", "Windspot est un cadran qui montre le vent de ton spot sans ouvrir d'application : vent actuel, maximum de la journée et 5 jours de prévisions. Il sert aussi au kitesurf et au windsurf."),
         ("Comment voir le vent en nœuds sur une Garmin ?", "Installe Windspot depuis le Connect IQ Store et choisis-le comme cadran : le vent est affiché en nœuds, rien à régler."),
         ("Existe-t-il un cadran Garmin gratuit pour le kitesurf ?", "Oui, Windspot est gratuit, sans compte ni abonnement."),
         ("Comment voir les prévisions AROME sur une Garmin fēnix ?", "Windspot utilise le modèle AROME HD de Météo-France, complété par ARPEGE et ICON au-delà de son échéance. La liste des fēnix compatibles est sur la fiche du Connect IQ Store.")],
    links=f'<a href="https://apps.garmin.com/fr-FR/{APP}">Donner mon avis</a>'
          '<a href="spots">Numéros des spots</a><a href="privacy">Confidentialité</a><a href="https://github.com/amau96/windspot">Code source</a>',
    legal=f"Données météo : <a href=\"https://open-meteo.com\">Open-Meteo.com</a> (CC BY 4.0). Windspot est un projet indépendant, sans lien avec Garmin. {SOFT} et les noms de montres sont des marques de Garmin.")
EN = dict(
    lang="en", up="../", url=SITE + "en/", store="https://apps.garmin.com/en-US/" + APP, other=("../", "Français", "fr"),
    title="Windspot: wind forecast watch face for Garmin (kite, wing, windsurf)",
    desc=f"Free Garmin watch face showing the wind at your spot in knots, hour by hour and over 5 days. For kitesurfing, wing foiling and windsurfing. {TOTAL_EN} spots in France and worldwide, {WATCHES} watch models.",
    world=("../monde.html?en", "World spots"), nav=("France spots", "Watches"), h1="The wind at your spot, on your Garmin watch",
    lead="Windspot is a wind forecast watch face for kitesurfing, wing foiling and windsurfing.",
    cta="Get it on the Connect IQ Store", free=f"Free · {TOTAL_EN} spots · {WATCHES} watch models",
    alt="The Windspot watch face (example): 14:23, current wind 20 knots, maximum 21 knots at 15:00, 24-hour ring, 5-day chart, spot L'Almanarre",
    date="Sat 3 Oct", steps="steps", kn="kn", at="3pm", days=["Su", "Mo", "Tu", "We"], count="6,240",
    h_read="Check the time, know if it's windy",
    reads=[("The ring: your day", "Today's wind hour by hour, midnight to midnight. Each colour is a wind strength, the white mark is the current time, and the sun and moon mark sunrise and sunset. From version 1.0.50, a phone setting lets you hide them."),
           ("The number: right now", "Current wind in knots with its direction, then the day's maximum and when it comes. Before sunset it switches to tomorrow."),
           ("The chart: 5 days", "The days ahead at a glance, to spot your next session. The dashed line marks 12 knots, or the threshold you set in the phone settings.")],
    winds=["very light", "light", "moderate", "fresh", "strong", "very strong"],
    scale_note="In knots. Average wind at 10 m: gusts are not shown. Green starts at 12 knots, or at the threshold you choose.",
    h_spots=f"{TOTAL_EN} spots, with the nearest picked for you",
    spots=f"<p><b>{SPOTS} in France</b>, on this map, and <b>{WORLD_EN} around the world</b>: <a href=\"../monde.html?en\">see the world map</a>.</p><p>On the “Automatique” setting, Windspot uses the spot nearest to your watch's last known location. Going on a trip? It switches as soon as another spot is at least 5 km closer.</p><p>Always ride the same place? Pick it in the list and it stays put.</p>",
    coast={"Atlantique": "Atlantic coast", "Méditerranée": "Mediterranean coast", "Manche": "English Channel", "Lacs": "Lakes"},
    map_alt=f"Map of France showing the {SPOTS} Windspot spots",
    map_credit="Zoomed map outlines: IGN Admin Express, via france-geojson.",
    all="All of France", zones=["Channel", "Brittany", "Atlantic", "West Med", "East Med", "Corsica", "Lakes"],
    h_shots="On the watch",
    shots=[("cadran-forerunner-970.jpg", "Windspot watch face on a Garmin Forerunner 970", "Forerunner 970, AMOLED screen (test data)"), ("cadran-fenix-6.jpg", "Windspot watch face on a Garmin fenix 6", "fēnix 6, always-on screen (test data)"), ("choix-spot.jpg", "Choosing a spot on the watch by coast", "Choosing a spot, by coast and area")],
    h_watch=f"{WATCHES} compatible Garmin models", watch="The main ranges are below. The exact list, size by size, is on the Connect IQ Store page.", fams=FAMS,
    h_how="Changing spot", how_lead="Out of the box, Windspot uses the nearest spot (within 150 km). You can pick another one on the watch or on your phone.",
    how=[("On the watch", "<ol><li>From the watch face, hold the UP button for 2 seconds.</li><li>Go to Watch Face › Windspot.</li><li>Press START › Customize.</li><li>Pick your spot, then save.</li></ol>"),
         ("On your phone", "<ol><li>Open the Connect IQ app and tap <b>Device</b>, at the bottom.</li><li>Open <b>My Watch Faces</b>, then <b>Windspot</b>.</li><li>Tap <b>Settings</b> and choose from the <b>Spot</b> list.</li><li>Tap <b>Save</b>.</li></ol><p>“Automatique (le plus proche)” goes back to the nearest spot.</p>"),
         ("Depending on your watch", "<p><b>Watch only</b>: fēnix 5 Plus and 6, Forerunner 245, 745 and 945, the first Venu, vívoactive 4… The list does not show up on the phone.</p><p><b>Phone only</b>: fēnix 5, Forerunner 645 and 935, vívoactive 3… If your spot is not in the list, enter its <a href=\"../spots\">number</a> in “Numéro du spot”.</p>")],
    how_note="Button names are those of the Forerunner 970: on other watches, their name or position differs.",
    h_faq="Common questions",
    faq=[("Where do the forecasts come from?", "From Météo-France's AROME HD and ARPEGE models and the German weather service's ICON model, combined hour by hour and received through Open-Meteo."),
         ("Do I need my phone?", "Yes, to receive new forecasts: the watch goes through the Garmin Connect app. Forecasts already received stay on screen without it."),
         ("No forecast showing?", "Open Garmin Connect on your phone. On Android, also set its battery usage to “Unrestricted” so it isn't closed in the background."),
         ("Is the watch face in English?", "Yes. It is in English, and switches to French on watches set to French."),
         ("How do I change spot?", "On the watch or in the Connect IQ app, depending on the model. <a href=\"#changer-de-spot\">See the steps</a>"),
         ("When does the automatic spot change?", "When you look at your watch, Windspot compares its position with the one from the previous search: beyond 15 km it searches right away, otherwise at most once an hour. It switches only if another spot is at least 5 km closer, and never to an ignored spot. Near a border or outside France it can take a bit longer, as the watch fetches the spots from the website through your phone. A spot you picked yourself never moves."),
         ("The spot doesn't follow after a trip?", "A watch face is not allowed to ask the watch to work out its GPS position: Garmin doesn't permit it. Windspot only reads the last known position, from your last GPS activity or from Garmin Weather, for instance. Start an activity outdoors, wait for the GPS fix, then return to the watch face."),
         ("Not interested in the spot picked automatically?", "You can ignore it on the watch: while it is shown, hold the UP button, go to Watch Face › Windspot › Customize, then choose “Ignore this spot”. The next one takes its place and automatic mode carries on. “Restore spots”, in the same menu, undoes it. From version 1.0.47, on watches that have this menu (not the Instinct 3 Solar)."),
         ("Do you ride from 9 or 10 knots?", "Change the wind threshold, set to 12 knots by default. On your phone, open the Connect IQ app, tap Device › My Watch Faces › Windspot › Settings, then set “Wind threshold” between 8 and 20 knots and save. The dashed line moves to that threshold and green starts from it; below it, the wind stays blue. From version 1.0.48."),
         ("Can I change the background (AMOLED screens)?", "On watches with an AMOLED screen, the background is black by default. On your phone, open the Connect IQ app, tap Device › My Watch Faces › Windspot › Settings, then pick “Watch face background”: Black, Blue halo, Halo and kite or Halo and wing, and save. The background is not shown in always-on mode. Blue halo from version 1.0.50, kite and wing from 1.0.51."),
         ("Is my location sent anywhere?", "It is compared with the list of spots on the watch. Only if no spot is close enough (or the nearest one is over 40 km away), an approximate location (within 10 km) is added to the anonymous statistics, to know where to add spots. <a href=\"../privacy\">Privacy</a>"),
         ("Does it work outside France?", f"Yes, with {WORLD_EN} spots, from version 1.0.34 and except on the oldest watches (fēnix 5, fēnix 6…). <a href=\"../monde.html?en\">Map and spot numbers</a>"),
         ("Which Garmin app is there for wing foiling?", "Windspot is a watch face showing the wind at your spot without opening any app: current wind, the day's maximum and a 5-day forecast. It works for kitesurfing and windsurfing too."),
         ("How do I see the wind in knots on a Garmin watch?", "Install Windspot from the Connect IQ Store and select it as your watch face: wind is shown in knots, with nothing to set up."),
         ("Is there a free Garmin watch face for kitesurfing?", "Yes, Windspot is free, with no account or subscription."),
         ("How do I get AROME forecasts on a Garmin fēnix?", "Windspot uses Météo-France's AROME HD model, extended with ARPEGE and ICON beyond its range. The compatible fēnix models are listed on the Connect IQ Store page.")],
    links=f'<a href="https://apps.garmin.com/en-US/{APP}">Send feedback</a>'
          '<a href="../spots">Spot numbers</a><a href="../privacy">Privacy</a><a href="https://github.com/amau96/windspot">Source code</a>',
    legal=f"Weather data: <a href=\"https://open-meteo.com\">Open-Meteo.com</a> (CC BY 4.0). Windspot is an independent project, not affiliated with Garmin. {SOFT} and watch names are Garmin trademarks.")

if __name__ == "__main__":
    for t, f in ((FR, "index.html"), (EN, "en/index.html")):
        open(path("docs", f), "w", encoding="utf-8").write(page(t))
    open(path("docs", "contour.js"), "w").write(contour())
    today = datetime.date.today().isoformat()
    alt = "".join(f'<xhtml:link rel="alternate" hreflang="{l}" href="{SITE}{u}"/>' for l, u in (("fr", ""), ("en", "en/")))
    urls = "".join(f"<url><loc>{SITE}{u}</loc><lastmod>{today}</lastmod>{alt if u in ('', 'en/') else ''}</url>"
                   for u in ("", "en/", "monde.html", "spots.html", "privacy.html"))
    open(path("docs", "sitemap.xml"), "w").write(
        '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" '
        f'xmlns:xhtml="http://www.w3.org/1999/xhtml">{urls}</urlset>\n')
    # resume en texte brut pour les assistants IA (llmstxt.org)
    qa = "\n\n".join(f"### {q}\n{html.unescape(re.sub(r'<[^>]+>', '', a))}" for q, a in EN["faq"])
    open(path("docs", "llms.txt"), "w", encoding="utf-8").write(
        f"# Windspot\n\n> {LD['en'][0]}\n\n"
        "Windspot is a free Garmin Connect IQ watch face. The words shown on the watch are in French.\n\n"
        "## Features\n" + "".join(f"- {x}\n" for x in LD["en"][1]) +
        f"\n## Links\n- [Website (French)]({SITE})\n- [Website (English)]({SITE}en/)\n- [Install on the Connect IQ Store]({EN['store']})\n"
        f"- [List of spots]({SITE}spots.html)\n- [Source code](https://github.com/amau96/windspot)\n\n## Questions\n\n{qa}\n")
    print(f"docs/ : accueil FR et EN, {SPOTS} spots, {WATCHES} montres")
