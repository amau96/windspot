import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Time;
import Toybox.WatchUi;

// Position de la montre et spot le plus proche (choix automatique, menu « Pres de moi »).

const DEFAULT_SPOT = 76;        // Mazerolles, spot par defaut jusqu'a la 1.0.24
const DEFAULT_LAT = 47.36;
const DEFAULT_LON = -1.51;
const KEEP_KM = 25;             // Mazerolles par defaut est garde si la montre en est a moins de 25 km
const AUTO_KM = 150;            // au-dela, pas de choix automatique
const FAR_KM = 40;              // spot automatique plus loin que ca : la position part dans les statistiques (spots manquants)
const ASK_KM = 15;              // spot francais plus loin que ca : on demande aussi ceux du site (askNear)
const NEW_KM = 15;              // la montre a bouge de plus de 15 km depuis la derniere recherche : on cherche sans attendre l'heure
const MOVE_KM = 50;             // la position meteo remplace un point GPS plus ancien a partir de cet ecart
const SAUT_KM = 1000;           // changement automatique de plus de 1000 km : le spot quitte part dans les statistiques
const MARGE_KM = 5;             // en automatique, le spot change si un autre est plus proche d'au moins 5 km

// Derniere position connue [lat, lon], sans allumer le GPS (un cadran n'en a pas le droit) :
// dernier point GPS, sinon position de la meteo Garmin (API 3.2), sinon activite.
// Le point GPS peut dater d'avant un voyage : la meteo le remplace si elle est plus recente et a plus
// de MOVE_KM ; plus pres, le GPS reste plus precis.
// Forerunner 970, 2026-12-13 : GPS et meteo repondent, l'activite non.
function lastPosition() as Array? {
    var p = null;
    var at = 0;
    var src = "gps";    // d'ou vient la position, ajoute en 3e element : « gps 30h » (age en heures)
    var autre = "";     // position meteo ecartee car pas plus recente, pour les statistiques
    try {
        var i = Position.getInfo();
        if (i != null) {
            p = validPosition(i.position);
            if (i.when != null) { at = (i.when as Time.Moment).value(); }
        }
    } catch (e) {
    }
    try {
        if (Toybox has :Weather) {
            var c = Toybox.Weather.getCurrentConditions();
            var w = (c != null) ? validPosition(c.observationLocationPosition) : null;
            if (w != null) {
                var vu = (c.observationTime != null) ? (c.observationTime as Time.Moment).value() : 0;
                var loin = p != null && distanceKm(p, w[0].toFloat(), w[1].toFloat()) > MOVE_KM;
                if (p == null || (loin && c.observationTime != null && vu > at)) {
                    p = w;
                    src = "meteo";
                    at = vu;
                } else if (loin) {
                    autre = " + meteo " + w[0].format("%.1f") + "/" + w[1].format("%.1f")
                            + ((vu > 0) ? " " + (Time.now().value() - vu) / 3600 + "h" : "");
                }
            }
        }
    } catch (e) {
    }
    if (p == null) {
        var a = Activity.getActivityInfo();
        p = (a != null) ? validPosition(a.currentLocation) : null;
        src = "act";
        at = 0;
    }
    if (p != null) { p.add(((at > 0) ? src + " " + (Time.now().value() - at) / 3600 + "h" : src) + autre); }
    return p;
}

function validPosition(loc) as Array? {
    if (loc == null) { return null; }
    var d = (loc as Position.Location).toDegrees();
    if (d[0] == 0.0 && d[1] == 0.0) { return null; }
    if (d[0] > 89.0 || d[0] < -89.0 || d[1] >= 179.9 || d[1] <= -179.9) { return null; }
    return d;
}

// Distance au rectangle des spots francais (0 dedans) : aucun spot n'est plus pres que ca. Loin de
// France, on ne charge pas les listes (fenix 9 Pro au Vietnam : plantage pendant la recherche, 1.0.39)
function boxKm(here as Array) as Float {
    var lat = here[0].toFloat();
    var lon = here[1].toFloat();
    var y = (lat < SPOT_BOX[0]) ? SPOT_BOX[0] : ((lat > SPOT_BOX[1]) ? SPOT_BOX[1] : lat);
    var x = (lon < SPOT_BOX[2]) ? SPOT_BOX[2] : ((lon > SPOT_BOX[3]) ? SPOT_BOX[3] : lon);
    return distanceKm([lat, lon], y, x);
}

// Spot le plus proche [nom, lat, lon, numero], quelle que soit la distance. Distances comparees au
// carre, en degres de latitude : un seul cosinus, la recherche tient dans le temps de calcul permis
function nearestSpot(here as Array) as Array? {
    var best = [null, 1000000.0, ignoredSpots()];
    var k = Math.cos((here[0] as Double or Float) * Math.PI / 180.0);
    for (var n = 0; n < SPOT_GROUP_COUNT; n++) {
        var list = WatchUi.loadResource(spotGroupResource(n));
        // mise a jour installee pendant que l'ancien cadran tourne encore : il lit le nouveau fichier et
        // peut recevoir autre chose qu'une liste (fr970, 1.0.44 -> 1.0.45). Le spot reste, essai plus tard.
        if (!(list instanceof Array)) { return null; }
        nearestIn(list, here, k, best);
        list = null;    // place pour la suivante
    }
    return best[0] as Array?;
}

function nearestIn(items as Array, here as Array, k, best as Array) as Void {
    for (var i = 0; i < items.size(); i++) {
        var it = items[i] as Array;
        if (it[1] instanceof Array) {
            nearestIn(it[1] as Array, here, k, best);
            continue;
        }
        var y = it[1] - here[0];
        var x = (it[2] - here[1]) * k;
        var d = x * x + y * y;
        if (d < best[1] && (best[2] as Array).indexOf(it[3]) < 0) {
            best[0] = it;
            best[1] = d;
        }
    }
}

// Spots ecartes du choix automatique (menu « Ignorer ce spot ») ; choisis a la main, ils restent possibles
function ignoredSpots() as Array {
    var l = Application.Storage.getValue("ignored");
    return (l instanceof Array) ? l : [];
}

// Le spot a-t-il ete choisi au menu de la montre ?
function inRecent(id as Number) as Boolean {
    var r = Application.Storage.getValue("recent");
    if (!(r instanceof Array)) { return false; }
    for (var i = 0; i < r.size(); i++) {
        var e = r[i] as Array;
        if (e.size() >= 4 && e[3] == id) { return true; }
    }
    return false;
}

// Spot trouve automatiquement depuis moins de 24 h : les petits ecrans, sans nom de spot,
// l'affichent a la place de la date
function autoIsNew() as Boolean {
    var t = Application.Storage.getValue("autoAt");
    return t != null && Time.now().value() - (t as Number) < 86400;
}
