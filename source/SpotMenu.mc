import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.WatchUi;

// Menu de choix du spot sur la montre (reglages du cadran) :
// Recents / Automatique / Pres de moi / Facade > Departement > (Secteur) > Spot.
// Les listes de spots sont des ressources JSON (une par departement), chargees a l'ouverture.

const MAX_RECENT = 3;
const NEAR_COUNT = 10;

// Entree de menu : [libelle, sous-libelle, type, donnees]
enum {
    ENTRY_SPOT,     // donnees : [nom, lat, lon, numero]
    ENTRY_LIST,     // donnees : liste d'elements JSON (spots ou secteurs)
    ENTRY_GROUP,    // donnees : numero de ressource du departement
    ENTRY_FACADE,   // donnees : [[departement, numero], ...]
    ENTRY_RECENT,   // donnees : liste de spots recents
    ENTRY_NEAR,     // donnees : position [lat, lon]
    ENTRY_AUTO,     // retour au choix automatique, sans donnees
    ENTRY_DATA,     // menu « Donnees affichees » (montres sans editeur natif)
    ENTRY_IGNORE,   // ecarter le spot affiche du choix automatique
    ENTRY_RESTORE,  // reprendre tous les spots ignores
    ENTRY_VERSION   // numero de version, pour information
}

function rootSpotMenu() as [WatchUi.Views, WatchUi.InputDelegates] {
    var entries = [];
    var data = dataMenuEntry();
    if (data != null) { entries.add(data); }
    var recent = Application.Storage.getValue("recent");
    if (recent instanceof Array && recent.size() > 0) {
        entries.add([tr("Récents", "Recent"), recentNames(recent), ENTRY_RECENT, recent]);
    }
    addPlaces(entries);
    entries.add(["Version", APP_VERSION, ENTRY_VERSION, null]);
    var cur = Application.Properties.getValue("curName");
    return spotMenu(tr("Spot : ", "Spot: ") + (cur == null || cur.toString().equals("") ? tr("à choisir", "none") : cur.toString()), entries, 1);
}

// « Automatique », « Pres de moi » et les departements
(:nomono)
function addPlaces(entries as Array) as Void {
    var here = lastPosition();
    if (here != null) {
        // seul moyen d'y revenir sur les montres sans liste des spots dans les reglages du telephone
        entries.add(autoEntry());
        var id = Application.Properties.getValue("curId");
        if (Application.Properties.getValue("spotId") == 0 && id != null && id > 0) {
            entries.add([tr("Ignorer ce spot", "Ignore this spot"), Application.Properties.getValue("curName"), ENTRY_IGNORE, null]);
        }
        if (boxKm(here) <= AUTO_KM || worldNear(here) != null) {
            entries.add([tr("Près de moi", "Near me"), tr("10 spots les plus proches", "10 nearest spots"), ENTRY_NEAR, here]);
        }
    }
    var n = ignoredSpots().size();
    if (n > 0) {
        entries.add([tr("Réactiver les spots", "Restore spots"), n.toString() + tr(" ignoré(s)", " ignored"), ENTRY_RESTORE, null]);
    }
    var index = WatchUi.loadResource(Rez.JsonData.SpotIndex) as Array;
    for (var i = 0; i < index.size(); i++) {
        var f = index[i] as Array;
        entries.add([facadeName(f[0] as String), (f[1] as Array).size().toString() + tr(" zones", " areas"), ENTRY_FACADE, f[1]]);
    }
}

// Instinct 3 Solar : « Pres de moi » et les departements depassent la memoire (64 Ko) ; restent
// « Recents » et « Automatique », et le numero du spot sur le telephone
(:mono)
function addPlaces(entries as Array) as Void {
    entries.add(autoEntry());
}

function autoEntry() as Array {
    var auto = Application.Properties.getValue("spotId") == 0;
    return [tr("Automatique", "Automatic"), auto ? tr("Activé", "On") : tr("Le plus proche", "Nearest spot"), ENTRY_AUTO, null];
}

function facadeName(name as String) as String {
    if (isFrench()) { return name; }
    if (name.equals("Atlantique")) { return "Atlantic"; }
    if (name.equals("Manche")) { return "Channel"; }
    if (name.equals("Méditerranée")) { return "Mediterranean"; }
    if (name.equals("Lacs")) { return "Lakes"; }
    return name;
}

function recentNames(recent as Array) as String {
    var s = "";
    for (var i = 0; i < recent.size(); i++) {
        var name = (recent[i] as Array)[0] as String;
        s += (i > 0 ? ", " : "") + (name.length() > 22 ? spotLabels(name)[0] as String : name);
    }
    return s;
}

function spotMenu(title as String, entries as Array, depth as Number) as [WatchUi.Views, WatchUi.InputDelegates] {
    var menu = new WatchUi.Menu2({ :title => title });
    for (var i = 0; i < entries.size(); i++) {
        var e = entries[i] as Array;
        menu.addItem(new WatchUi.MenuItem(e[0] as String, e[1] as String?, i, {}));
    }
    return [menu, new SpotMenuDelegate(entries, depth)];
}

// Libelle d'un spot : les noms longs sont coupes en titre / sous-titre sur « - » ou « , »
function spotLabels(name as String) as Array {
    if (name.length() <= 18) {
        return [name, null];
    }
    var sep = name.find(" - ");
    var len = 3;
    if (sep == null) {
        sep = name.find(", ");
        len = 2;
    }
    if (sep == null) {
        return [name, null];
    }
    return [name.substring(0, sep), name.substring(sep + len, name.length())];
}

// Elements JSON d'un departement ou d'un secteur -> entrees de menu
function listEntries(items as Array) as Array {
    var entries = [];
    for (var i = 0; i < items.size(); i++) {
        var it = items[i] as Array;
        if (it[1] instanceof Array) {
            entries.add([it[0], (it[1] as Array).size().toString() + " spots", ENTRY_LIST, it[1]]);
        } else {
            var l = spotLabels(it[0] as String);
            entries.add([l[0], l[1], ENTRY_SPOT, it]);
        }
    }
    return entries;
}

function distanceKm(a as Array, lat as Float, lon as Float) as Float {
    var k = Math.PI / 180.0;
    var x = (lon - (a[1] as Float)) * k * Math.cos(((a[0] as Float) + lat) * k / 2.0);
    var y = (lat - (a[0] as Float)) * k;
    return (Math.sqrt(x * x + y * y) * 6371.0).toFloat();
}

// Spots du site gardes par onFound, s'il y en a un a moins de AUTO_KM (sinon ils datent d'un autre endroit)
function worldNear(here as Array) as Array? {
    var world = Application.Storage.getValue("near");
    if (!(world instanceof Array)) { return null; }
    for (var i = 0; i < world.size(); i++) {
        var w = world[i] as Array;
        if (distanceKm(here, (w[2] as Number or Float).toFloat(), (w[3] as Number or Float).toFloat()) <= AUTO_KM) { return world; }
    }
    return null;
}

// Les NEAR_COUNT spots les plus proches : un departement charge a la fois (memoire), rien loin de France
function nearEntries(here as Array) as Array {
    var best = [[]];   // best[0] : liste [distance, spot] triee par distance
    for (var n = 0; n < SPOT_GROUP_COUNT && boxKm(here) <= AUTO_KM; n++) {
        collectNear(WatchUi.loadResource(spotGroupResource(n)) as Array, here, best);
    }
    var world = worldNear(here);
    if (world != null) {
        var items = [];
        for (var i = 0; i < world.size(); i++) {
            var w = world[i] as Array;
            items.add([w[1], w[2], w[3], w[0], w[4]]);
        }
        collectNear(items, here, best);
    }
    var entries = [];
    var list = best[0] as Array;
    for (var i = 0; i < list.size(); i++) {
        var b = list[i] as Array;
        var sp = b[1] as Array;
        entries.add([spotLabels(sp[0] as String)[0], (b[0] as Float).format("%.0f") + " km", ENTRY_SPOT, sp]);
    }
    // deux spots coupes au meme nom (« Tarifa - Los Lances », « Tarifa - Valdevaqueros ») : la suite du nom
    var same = [];
    for (var i = 0; i < entries.size(); i++) {
        for (var j = 0; j < entries.size(); j++) {
            if (i != j && ((entries[i] as Array)[0] as String).equals((entries[j] as Array)[0])) {
                same.add(i);
                break;
            }
        }
    }
    for (var i = 0; i < same.size(); i++) {
        var e = entries[same[i] as Number] as Array;
        var rest = spotLabels((e[3] as Array)[0] as String)[1];
        if (rest != null) { e[0] = rest; }
    }
    return entries;
}

function collectNear(items as Array, here as Array, best as Array) as Void {
    for (var i = 0; i < items.size(); i++) {
        var it = items[i] as Array;
        if (it[1] instanceof Array) {
            collectNear(it[1] as Array, here, best);
            continue;
        }
        var d = distanceKm(here, (it[1] as Number or Float).toFloat(), (it[2] as Number or Float).toFloat());
        var list = best[0] as Array;
        var pos = list.size();
        while (pos > 0 && ((list[pos - 1] as Array)[0] as Float) > d) {
            pos--;
        }
        if (pos >= NEAR_COUNT) {
            continue;
        }
        var next = list.slice(0, pos);
        next.add([d, it]);
        next.addAll(list.slice(pos, NEAR_COUNT - 1));
        best[0] = next;
    }
}

// Enregistre le spot choisi (numero), efface les donnees de l'ancien spot et relance une prevision
function chooseSpot(sp as Array) as Void {
    var id = sp[3] as Number;
    Application.Properties.setValue("spotId", id);
    Application.Storage.setValue("seenId", id);
    Application.Storage.setValue("autoInit", true);
    Application.Storage.deleteValue("legacy");
    Application.Storage.deleteValue("autoAt");
    setSpotSource("choisi");
    // nom complet, aussi dans les recents : il redevient le nom du spot quand on l'y reprend
    setCurrentSpot(id, sp[0], (sp[1] as Number or Float).toFloat(), (sp[2] as Number or Float).toFloat());

    var recent = Application.Storage.getValue("recent");
    var list = [[sp[0], sp[1], sp[2], id]];
    if (sp.size() > 4) {
        (list[0] as Array).add(sp[4]);
        Application.Properties.setValue("curModel", sp[4]);
        Application.Storage.setValue("spotAt", Time.now().value());
    }
    if (recent instanceof Array) {
        for (var i = 0; i < recent.size() && list.size() < MAX_RECENT; i++) {
            var r = recent[i] as Array;
            if (r.size() >= 4 && (r[3] as Number) != id) {
                list.add(r);
            }
        }
    }
    Application.Storage.setValue("recent", list);

    new WingFg().registerRefresh();
    WatchUi.requestUpdate();
}

// Retour au choix automatique : le spot le plus proche tout de suite, puis il suit la montre
function chooseAuto() as Void {
    var cur = Application.Properties.getValue("curId");
    if (Application.Properties.getValue("spotId") == 0 && cur != null && cur > 0
            && Application.Storage.getValue("legacy") != true) {
        return;
    }
    Application.Properties.setValue("spotId", 0);
    Application.Storage.setValue("autoInit", true);
    Application.Storage.setValue("seenId", -1);     // force resolveSpot a relire spotId
    var f = new WingFg();
    f.resolveSpot();
    searchNow(f);
    f.registerRefresh();
    WatchUi.requestUpdate();
}

// « Ignorer ce spot » (en automatique) : il sort du choix, le suivant prend sa place
(:nomono)
function ignoreSpot(f as WingFg) as Void {
    var id = Application.Properties.getValue("curId");
    if (id == null || id <= 0) { return; }
    var list = ignoredSpots();
    if (list.indexOf(id) < 0) { list.add(id); }
    Application.Storage.setValue("ignored", list);
    restartAuto(f);
}

(:nomono)
function restoreSpots(f as WingFg) as Void {
    Application.Storage.deleteValue("ignored");
    if (Application.Properties.getValue("spotId") == 0) { restartAuto(f); }
}

// Choix automatique repris de zero : sans spot en cours, sinon la marge de 5 km le garderait ; le site
// est redemande sans attendre les 12 heures (nearAt)
(:nomono)
function restartAuto(f as WingFg) as Void {
    setCurrentSpot(0, "", "", "");
    setSpotSource("aucun");
    Application.Storage.setValue("autoInit", true);
    Application.Storage.setValue("seenId", 0);
    Application.Storage.deleteValue("farAt");
    Application.Storage.deleteValue("nearAt");
    Application.Storage.deleteValue("legacy");
    f.autoSpot();
    // hors de France : la case deja recue suffit, sans attendre le site (10 minutes, ou le telephone)
    var req = bgProp("tileReq", "");
    var near = Application.Storage.getValue("near");
    if (spotMissing() && near instanceof Array) {
        var sp = f.nearestCell(near, req);
        if (sp != null) { f.onFound({ "spot" => sp }, req); }
    }
    f.registerRefresh();
    WatchUi.requestUpdate();
}

(:nomono)
function changeIgnored(add as Boolean) as Void {
    if (add) { ignoreSpot(new WingFg()); } else { restoreSpots(new WingFg()); }
}

// Instinct 3 Solar : entrees absentes du menu (addPlaces), pas de code pour rien
(:mono)
function changeIgnored(add as Boolean) as Void {
}

(:nomono)
function searchNow(f as WingFg) as Void {
    f.autoSpot();
}

// menu encore ouvert, la recherche n'a pas la place : elle part au retour sur le cadran (onShow)
(:mono)
function searchNow(f as WingFg) as Void {
}

class SpotMenuDelegate extends WatchUi.Menu2InputDelegate {
    var entries as Array;
    var depth as Number;
    var via as String = "liste de la montre";    // chemin suivi, pour les statistiques

    function initialize(e as Array, d as Number) {
        Menu2InputDelegate.initialize();
        entries = e;
        depth = d;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var e = entries[item.getId() as Number] as Array;
        var kind = e[2];
        var title = e[0] as String;
        var sub = null;
        if (kind == ENTRY_VERSION) { return; }
        if (kind == ENTRY_SPOT || kind == ENTRY_AUTO || kind == ENTRY_IGNORE || kind == ENTRY_RESTORE) {
            if (kind == ENTRY_IGNORE || kind == ENTRY_RESTORE) {
                changeIgnored(kind == ENTRY_IGNORE);
            } else if (kind == ENTRY_AUTO) {
                chooseAuto();
            } else {
                chooseSpot(e[3] as Array);
                setSpotSource("choisi : " + via);
            }
            for (var i = 0; i < depth; i++) {
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            }
            return;
        } else if (kind == ENTRY_LIST) {
            sub = listEntries(e[3] as Array);
        } else if (kind == ENTRY_GROUP) {
            sub = listEntries(WatchUi.loadResource(spotGroupResource(e[3] as Number)) as Array);
        } else if (kind == ENTRY_FACADE) {
            sub = [];
            var depts = e[3] as Array;
            for (var i = 0; i < depts.size(); i++) {
                var d = depts[i] as Array;
                sub.add([d[0], null, ENTRY_GROUP, d[1]]);
            }
        } else if (kind == ENTRY_RECENT) {
            sub = [];
            var r = e[3] as Array;
            for (var i = 0; i < r.size(); i++) {
                var l = spotLabels((r[i] as Array)[0] as String);
                sub.add([l[0], l[1], ENTRY_SPOT, r[i]]);
            }
        } else if (kind == ENTRY_DATA) {
            openDataMenu();
            return;
        } else if (kind == ENTRY_NEAR) {
            sub = nearEntries(e[3] as Array);
        }
        var v = spotMenu(title, sub, depth + 1);
        var child = v[1] as SpotMenuDelegate;
        child.via = (kind == ENTRY_NEAR) ? "près de moi" : ((kind == ENTRY_RECENT) ? "récents" : via);
        WatchUi.pushView(v[0], v[1], WatchUi.SLIDE_LEFT);
    }
}
