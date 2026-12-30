#!/usr/bin/env python3
"""Kite et wing du fond AMOLED, repris des dessins du site : ecrit resources/figures.xml.

Forme : [0, couleur, x, y, ...] polygone plein ; [1, couleur, epaisseur, x, y, ...] trait ;
[2, couleur, x, y, rayon] disque. Longueurs en dixiemes d'unite du cadran (largeur / 340), depuis le centre.
Les couleurs sont celles du site a 55 %, pour rester derriere le texte.
"""
import json, os


def bez(p, c1, c2, q, n):
    return [tuple((1 - t) ** 3 * p[i] + 3 * (1 - t) ** 2 * t * c1[i] + 3 * (1 - t) * t * t * c2[i] + t ** 3 * q[i]
                  for i in (0, 1)) for t in [k / n for k in range(1, n + 1)]]


def quad(p, c, q, n=8):
    return [tuple((1 - t) ** 2 * p[i] + 2 * (1 - t) * t * c[i] + t * t * q[i] for i in (0, 1))
            for t in [k / n for k in range(1, n + 1)]]


def path(*s, n=6):
    """Point de depart, puis des segments (un point) ou des courbes (trois points)."""
    pts = [s[0]]
    for e in s[1:]:
        if isinstance(e[0], tuple):
            pts += bez(pts[-1], *e, n)
        else:
            pts.append(e)
    return pts


class Figure:
    def __init__(self, cx, cy, ox, oy, k):
        """Le point (ox, oy) du dessin du site tombe en (cx, cy) du cadran, a l'echelle k."""
        self.c, self.o, self.k, self.out = (cx, cy), (ox, oy), k, []

    def xy(self, pts, d=(0, 0)):
        return [round((self.c[i] + (p[i] + d[i] - self.o[i]) * self.k) * 10) for p in pts for i in (0, 1)]

    def poly(self, col, pts, d=(0, 0)):
        self.out.append([0, col] + self.xy(pts, d))

    def line(self, col, w, pts, d=(0, 0)):
        self.out.append([1, col, round(w * self.k * 10)] + self.xy(pts, d))

    def dot(self, col, x, y, r, d=(0, 0)):
        self.out.append([2, col] + self.xy([(x, y)], d) + [round(r * self.k * 10)])


def wing():
    f = Figure(131, -31, -11, -103.5, 0.259)
    teal, white, orange, navy, board, wake = 0x1D7269, 0x868A89, 0x852F18, 0x1A4658, 0x8C553E, 0x5F6C6B
    f.line(wake, 7, path((-60, 36), ((-90, 42), (-130, 40), (-170, 52))))
    f.line(wake, 7, path((-42, 48), ((-66, 56), (-92, 56), (-122, 66))))
    f.poly(teal, path((-78, -234), ((-30, -246), (6, -248), (22, -240)), ((54, -204), (62, -160), (58, -124)),
                      (-96, -106), ((-86, -150), (-80, -192), (-78, -234))))
    f.poly(white, path((-78, -234), ((-30, -246), (6, -248), (22, -240)), (34, -214), (-80, -198)))
    f.poly(white, path((-70, -99), (58, -116), ((54, -88), (40, -64), (22, -52)), (-68, -52)))
    f.poly(teal, [(-70, -99), (58, -116), (54, -98), (-69, -82)])
    f.line(orange, 17, path((-78, -234), ((-30, -246), (6, -248), (22, -240)), ((54, -214), (66, -170), (63, -128)),
                            ((60, -92), (46, -62), (22, -52)), (-68, -52)))
    f.line(navy, 10, [(-44, 6), (-47, 38)])
    f.poly(board, path((-68, -9), ((-40, -17), (48, -17), (74, -11)), ((68, 3), (40, 9), (-48, 9)),
                       ((-64, 7), (-72, 0), (-68, -9))))
    f.line(navy, 11, [(-96, -106), (60, -125)])
    f.line(navy, 17, [(-16, -14), (-6, -46), (6, -72), (24, -42), (30, -14)])
    f.line(navy, 17, [(6, -72), (12, -112)])
    f.dot(navy, 14, -140, 16)
    f.line(navy, 10, [(10, -112), (-8, -96), (-20, -115)])
    f.line(navy, 10, [(16, -112), (34, -98), (42, -123)])
    return f.out


def kite():
    f = Figure(119.4, -42.8, 695, 453.5, 0.2825)
    rider, aile = (286, 22), (0, 200)  # decalages du dessin du site
    teal, wake, board = 0x46696E, 0x5F6C6B, 0x852F18
    for s, c, e in (((624, 368), (636, 480), (708, 572)), ((764, 312), (756, 446), (714, 560))):
        f.line(0x66767C, 3.5, [s] + quad(s, c, e))
    f.poly(0x852F18, path((618, 176), ((612, 108), (676, 62), (772, 100)), ((716, 98), (662, 120), (646, 180)),
                          ((636, 170), (626, 168), (618, 176)), n=8), aile)
    f.poly(0x661F0C, path((646, 180), ((662, 120), (716, 98), (772, 100)), ((722, 112), (678, 132), (646, 180)), n=8), aile)
    f.poly(0x8C775A, [(662, 88), (682, 78), (692, 104), (676, 118)], aile)
    f.line(wake, 4.5, path((350, 606), ((300, 616), (254, 614), (200, 628))), rider)
    f.line(wake, 4.5, path((356, 614), ((320, 624), (296, 624), (260, 636))), rider)
    f.poly(board, path((352, 596), (444, 584), ((452, 583), (454, 590), (446, 593)), (376, 607),
                       ((364, 609), (352, 603), (352, 596))), rider)
    f.poly(teal, [(372, 590), (386, 556), (398, 534), (408, 538), (402, 562), (418, 590), (409, 594), (391, 570),
                  (383, 592)], rider)
    f.poly(teal, [(398, 538), (424, 546), (425, 540), (401, 529)], rider)
    f.dot(teal, 404, 522, 8.5, rider)
    f.line(teal, 4, [(421, 551), (429, 536)], rider)
    return f.out


if __name__ == "__main__":
    lignes = ["<!-- Genere par tools/make_figures.py : ne pas modifier a la main -->", "<resources>"]
    for nom, formes in (("FigKite", kite()), ("FigWing", wing())):
        lignes.append('    <jsonData id="%s">%s</jsonData>' % (nom, json.dumps(formes, separators=(",", ":"))))
    lignes.append("</resources>")
    racine = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    open(os.path.join(racine, "resources", "figures.xml"), "w").write("\n".join(lignes) + "\n")
