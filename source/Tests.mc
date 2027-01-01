import Toybox.Application;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.WatchUi;

// Tests au simulateur (tools/test.sh). Les fonctions (:test) sont retirees des versions publiees.

(:test)
function testSpotLePlusProche(logger as Test.Logger) as Boolean {
    var sp = nearestSpot([43.07d, 6.12d]) as Array;
    Test.assertEqual(sp[3], 282);       // L'Almanarre
    sp = nearestSpot([48.777d, 2.451d]) as Array;
    Test.assertEqual(sp[3], 296);       // Créteil
    return true;
}

(:test)
function testSpotParNumero(logger as Test.Logger) as Boolean {
    var sp = findSpot(282) as Array;
    Test.assert(sp[0].equals("L'Almanarre"));
    Test.assert(findSpot(999999) == null);
    return true;
}

(:test)
function testDistance(logger as Test.Logger) as Boolean {
    // un degre de latitude : 111 km
    var km = distanceKm([47.0f, 2.0f], 48.0f, 2.0f);
    Test.assert(km > 110.0 && km < 112.0);
    return true;
}

(:test)
function testPositionInvalide(logger as Test.Logger) as Boolean {
    var zero = new Position.Location({ :latitude => 0.0, :longitude => 0.0, :format => :degrees });
    Test.assert(validPosition(zero) == null);
    Test.assert(validPosition(null) == null);
    return true;
}

// Instinct 3 Solar : le menu « Pres de moi » et les departements depassaient la memoire (1.0.39)
(:test, :mono)
function testMenuReduit(logger as Test.Logger) as Boolean {
    var entries = (rootSpotMenu()[1] as SpotMenuDelegate).entries;
    for (var i = 0; i < entries.size(); i++) {
        var kind = (entries[i] as Array)[2];
        Test.assert(kind != ENTRY_NEAR && kind != ENTRY_FACADE);
    }
    return true;
}

// Montres 32 Ko : la case du site arrive entiere, le cadran garde le spot le plus proche
(:test, :lomem)
function testCaseDuSite(logger as Test.Logger) as Boolean {
    var tile = [[3041, "Balerma", 36.699, -2.842, "p"], [3042, "Almerimar", 36.700, -2.790, "p"]];
    var f = new WingFg();
    Application.Properties.setValue("tileReq", "36.701,-2.791");
    var data = f.tileToSpot({ "cells" => tile });
    Test.assertEqual((data["spot"] as Array)[0], 3042);
    // a plus de 150 km : aucun spot
    Application.Properties.setValue("tileReq", "45.000,2.000");
    data = f.tileToSpot({ "cells" => tile });
    Test.assert(!data.hasKey("spot"));
    Application.Properties.setValue("tileReq", "");
    return true;
}

// ---------- position simulee : choix automatique du spot ----------

(:test)
class FakeFg extends WingFg {
    var here = null;    // [lat, lon] ; null : pas de position

    function initialize() {
        WingFg.initialize();
    }

    function position() as Array? {
        return (here == null) ? null : [here[0], here[1], "gps"];
    }

    // Montre neuve : aucun spot, rien en memoire (dans la classe : une fonction (:test) serait un test)
    static function reset() as Void {
        var props = { "spotId" => 0, "curId" => 0, "curName" => "", "curLat" => "", "curLon" => "", "tileReq" => "", "spotSrc" => "", "errPend" => "" };
        var keys = props.keys();
        for (var i = 0; i < keys.size(); i++) {
            Application.Properties.setValue(keys[i], props[keys[i]]);
        }
        Application.Storage.clearValues();
    }
}

(:test)
function testAutoSansPosition(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    Test.assert(!f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 0);
    return true;
}

(:test)
function testAutoPuisVoyage(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [48.78d, 2.45d];
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 296);     // Créteil
    Test.assert(!f.autoSpot());                                          // rien n'a bouge
    f.here = [43.07d, 6.12d];                                            // la montre part dans le Var
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 282);     // L'Almanarre
    FakeFg.reset();
    return true;
}

// statistiques parties avec « aucun » puis spot arrive : un reveil de rattrapage, une seule fois
(:test)
function testSpotAEnvoyer(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new WingFg();
    Test.assert(!f.spotAEnvoyer());                                      // rien n'a ete envoye
    Application.Storage.setValue("pingSpot", "aucun");
    Test.assert(!f.spotAEnvoyer());                                      // toujours pas de spot
    Application.Properties.setValue("curName", "Kaliningrad - Baie");
    Test.assert(f.spotAEnvoyer());
    Test.assert(f.spotAEnvoyer());                                       // encore dans le quart d'heure
    Application.Storage.setValue("rattrapeAt", Time.now().value() - 1000);
    Test.assert(!f.spotAEnvoyer());                                      // pas de boucle sans telephone
    Application.Storage.deleteValue("rattrapeAt");
    Application.Storage.setValue("pingSpot", "Kaliningrad - Baie");
    Test.assert(!f.spotAEnvoyer());                                      // deja envoye
    FakeFg.reset();
    return true;
}

// ancien choix « Halo et wing » (background 3) : halo bleu et dessin wing apres la mise a jour
(:test)
function testRepriseDuFond(logger as Test.Logger) as Boolean {
    var f = new WingFg();
    Application.Properties.setValue("figure", 0);
    Application.Properties.setValue("background", 3);
    f.reprendreFond();
    Test.assertEqual(Application.Properties.getValue("background"), 1);
    Test.assertEqual(Application.Properties.getValue("figure"), 2);
    Application.Properties.setValue("background", 4);
    f.reprendreFond();                                                   // rien a reprendre
    Test.assertEqual(Application.Properties.getValue("background"), 4);
    Test.assertEqual(Application.Properties.getValue("figure"), 2);
    Application.Properties.setValue("background", 0);
    Application.Properties.setValue("figure", 0);
    return true;
}

// « Ignorer ce spot » : Miribel-Jonage (469) laisse la place au Grand Large (492), puis revient
(:test, :nomono)
function testIgnorerUnSpot(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [45.812d, 4.955d];
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 469);
    ignoreSpot(f);
    Test.assertEqual(Application.Properties.getValue("curId"), 492);
    Application.Storage.deleteValue("farAt");
    Test.assert(!f.autoSpot());                                          // il ne revient pas
    restoreSpots(f);
    Test.assertEqual(Application.Properties.getValue("curId"), 469);
    FakeFg.reset();
    return true;
}

// hors de France : la case gardee donne le suivant tout de suite, sans demande au site
(:test, :nomono)
function testIgnorerHorsDeFrance(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var near = [[3041, "Balerma", 36.699, -2.842, "p"], [3042, "Almerimar", 36.700, -2.790, "p"]];
    var f = new FakeFg();
    f.here = [36.701d, -2.791d];
    Test.assert(f.autoSpot());
    f.onBackgroundData({ "spot" => near[1], "near" => near });
    Test.assertEqual(Application.Properties.getValue("curId"), 3042);
    ignoreSpot(f);
    Test.assertEqual(Application.Properties.getValue("curId"), 3041);
    Test.assertEqual(Application.Properties.getValue("curModel"), "p");
    Test.assert((Application.Properties.getValue("tileReq") as String).equals(""));
    // tout est ignore : plus de spot, la montre redemande au site
    ignoreSpot(f);
    Test.assertEqual(Application.Properties.getValue("curId"), 0);
    Test.assert((Application.Properties.getValue("tileReq") as String).find("36.701,") == 0);
    // le service rend encore un spot ignore : refuse
    f.onBackgroundData({ "spot" => near[1], "near" => near });
    Test.assertEqual(Application.Properties.getValue("curId"), 0);
    restoreSpots(f);
    Test.assertEqual(Application.Properties.getValue("curId"), 3042);
    // choisi a la main, un spot ignore s'affiche et ne bouge pas
    Application.Storage.setValue("ignored", [3042]);
    setCurrentSpot(3042, "Almerimar", 36.700, -2.790);
    Application.Properties.setValue("spotId", 3042);
    Application.Storage.deleteValue("farAt");
    Test.assert(!f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 3042);
    FakeFg.reset();
    return true;
}

// hors de France : un spot ignore de la case est saute
(:test)
function testIgnorerSpotDuSite(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var near = [[3041, "Balerma", 36.699, -2.842, "p"], [3042, "Almerimar", 36.700, -2.790, "p"]];
    var f = new WingFg();
    Application.Storage.setValue("ignored", [3042]);
    Application.Properties.setValue("tileReq", "36.701,-2.791");
    var data = { "spot" => near[1], "near" => near };
    f.skipIgnored(data);
    Test.assertEqual((data["spot"] as Array)[0], 3041);
    Application.Storage.setValue("ignored", [3041, 3042]);
    data = { "spot" => near[1], "near" => near };
    f.skipIgnored(data);
    Test.assert(!data.hasKey("spot"));
    FakeFg.reset();
    return true;
}

(:test)
function testSpotChoisiNeBougePas(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var sp = findSpot(282) as Array;
    setCurrentSpot(sp[3], sp[0], sp[1], sp[2]);
    Application.Properties.setValue("spotId", 282);
    var f = new FakeFg();
    f.here = [48.78d, 2.45d];
    Test.assert(!f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 282);
    FakeFg.reset();
    return true;
}

// hors de France : le cadran demande au service les spots autour de la montre
(:test)
function testAutoHorsDeFrance(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [36.70d, -2.79d];
    Test.assert(f.autoSpot());
    Test.assert((Application.Properties.getValue("tileReq") as String).find("36.700,") == 0);
    FakeFg.reset();
    return true;
}

// pres d'une frontiere : le spot etranger plus proche remplace le spot francais, et reste
(:test)
function testFrontiere(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [43.8d, 10.4d];                                             // Toscane
    Test.assert(f.autoSpot());
    var french = Application.Properties.getValue("curId") as Number;
    Test.assert(french > 0 && french <= 1000);                           // Barcaggio, en attendant
    Test.assert((Application.Properties.getValue("tileReq") as String).equals(""));    // la meteo d'abord
    f.onBackgroundData({ "same" => true });
    Test.assert((Application.Properties.getValue("tileReq") as String).find("43.800,") == 0);
    f.onBackgroundData({ "spot" => [3001, "Viareggio", 43.865d, 10.235d, "p"] });
    Test.assertEqual(Application.Properties.getValue("curId"), 3001);
    Test.assertEqual(Application.Properties.getValue("spotSrc"), "auto");
    // a plus de MARGE_KM du spot : pas de retour au spot francais, et une nouvelle demande
    Application.Storage.deleteValue("farAt");
    f.here = [43.8d, 10.9d];
    Test.assert(!f.autoSpot());
    f.onBackgroundData({ "same" => true });
    Test.assertEqual(Application.Properties.getValue("curId"), 3001);
    f.onBackgroundData({ "spot" => [3002, "Plus loin", 44.5d, 9.0d, "p"] });
    Test.assertEqual(Application.Properties.getValue("curId"), 3001);
    Application.Storage.deleteValue("farAt");
    Test.assert(!f.autoSpot());                                          // endroit deja demande
    // plus de 12 heures apres : des spots ont pu etre ajoutes au site, la montre redemande
    Application.Storage.setValue("nearTime", Time.now().value() - 45000);
    Application.Storage.deleteValue("farAt");
    Test.assert(!f.autoSpot());
    f.onBackgroundData({ "same" => true });
    Test.assert((Application.Properties.getValue("tileReq") as String).find("43.800,") == 0);
    Application.Properties.setValue("tileReq", "");
    f.here = [48.78d, 2.45d];                                            // retour en region parisienne
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 296);
    Test.assert((Application.Properties.getValue("tileReq") as String).equals(""));
    FakeFg.reset();
    return true;
}

// spot francais a plus de ASK_KM : la montre demande aussi ceux du site ; plus pres, rien
(:test)
function testSeuilDemandeSite(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.askNear([48.78d, 2.45d], 14.0);
    f.askPending();
    Test.assert((Application.Properties.getValue("tileReq") as String).equals(""));
    f.askNear([48.78d, 2.45d], 16.0);
    // pas avant les previsions
    Test.assert((Application.Properties.getValue("tileReq") as String).equals(""));
    f.onBackgroundData({ "same" => true });
    Test.assert((Application.Properties.getValue("tileReq") as String).find("48.780,") == 0);
    FakeFg.reset();
    return true;
}

(:test)
function testPlusProche(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    setCurrentSpot(100, "A dix km", 48.87d, 2.45d);
    f.here = [48.78d, 2.45d];
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 296);
    // a l'etranger : La Gi (32 km) remplace Khe Ga (48 km), pas un spot plus proche d'un seul km
    FakeFg.reset();
    setCurrentSpot(2168, "Khe Ga", 10.703d, 107.988d);
    f.here = [10.9d, 107.6d];
    Test.assert(f.autoSpot());
    f.onBackgroundData({ "spot" => [3000, "Presque pareil", 10.72d, 107.99d, "g"] });
    Test.assertEqual(Application.Properties.getValue("curId"), 2168);
    Application.Storage.deleteValue("farAt");
    Application.Storage.deleteValue("nearAt");
    Test.assert(f.autoSpot());
    f.onBackgroundData({ "spot" => [3891, "La Gi", 10.632d, 107.721d, "g"] });
    Test.assertEqual(Application.Properties.getValue("curId"), 3891);
    FakeFg.reset();
    return true;
}

// spot etranger pris depuis plus d'une semaine : la montre le suit toujours (32 Ko : sans relecture)
(:test)
function testVieuxSpotEtranger(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    setCurrentSpot(3001, "Viareggio", 43.865d, 10.235d);
    Application.Storage.setValue("spotAt", Time.now().value() - 700000);
    var f = new FakeFg();
    f.here = [48.78d, 2.45d];
    Test.assert(f.autoSpot());
    if (spotByNumber()) {    // la relecture part d'abord ; sa reponse rend la main a la recherche
        Test.assertEqual(Application.Properties.getValue("tileReq"), "#3001");
        f.onBackgroundData({ "spot" => [3001, "Viareggio", 43.865d, 10.235d, "p"] });
        Application.Storage.deleteValue("farAt");
        Test.assert(f.autoSpot());
    }
    Test.assertEqual(Application.Properties.getValue("curId"), 296);
    FakeFg.reset();
    return true;
}

// numero hors de France saisi sur le telephone : sur 32 Ko, le spot en cours reste
(:test)
function testNumeroHorsDeFrance(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [48.78d, 2.45d];
    f.resolveSpot();
    f.autoSpot();
    Application.Properties.setValue("spotNum", 3001);
    f.resolveSpot();
    if (spotByNumber()) {
        Test.assertEqual(Application.Properties.getValue("tileReq"), "#3001");
        // chemin note pour les statistiques, garde a la relecture hebdomadaire
        f.onBackgroundData({ "spot" => [3001, "Essai", 10.95d, 107.7d, "g"] });
        Test.assertEqual(Application.Properties.getValue("spotSrc"), "choisi : numéro");
        setSpotSource("choisi : près de moi");
        Application.Properties.setValue("tileReq", "#3001");
        f.onBackgroundData({ "spot" => [3001, "Essai", 10.96d, 107.7d, "g"] });
        Test.assertEqual(Application.Properties.getValue("spotSrc"), "choisi : près de moi");
    } else {
        Test.assertEqual(Application.Properties.getValue("curId"), 296);
        Test.assertEqual(Application.Properties.getValue("spotId"), 0);
        // montre deja bloquee par une ancienne saisie : retour a l'automatique
        Application.Properties.setValue("spotId", 3001);
        setCurrentSpot(0, "", "", "");
        f.resolveSpot();
        Test.assertEqual(Application.Properties.getValue("spotId"), 0);
        Application.Storage.deleteValue("farAt");
        Test.assert(f.autoSpot());
        Test.assertEqual(Application.Properties.getValue("curId"), 296);
    }
    Application.Properties.setValue("spotNum", 0);
    FakeFg.reset();
    return true;
}

// numero d'un spot retire : retour a l'automatique, et le spot suit toujours la montre
(:test)
function testNumeroRetire(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [48.78d, 2.45d];
    Application.Properties.setValue("spotNum", 75);
    f.resolveSpot();
    Test.assertEqual(Application.Properties.getValue("spotId"), 0);
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 296);
    f.resolveSpot();    // prochain lancement : rien ne bouge
    Test.assertEqual(Application.Properties.getValue("curId"), 296);
    // montre deja bloquee par une version <= 1.0.41
    Application.Properties.setValue("spotId", 75);
    Application.Storage.setValue("seenId", 75);
    f.resolveSpot();
    Test.assertEqual(Application.Properties.getValue("spotId"), 0);
    Test.assertEqual(Application.Properties.getValue("curId"), 296);
    f.here = [43.07d, 6.12d];
    Test.assert(f.autoSpot());
    Test.assertEqual(Application.Properties.getValue("curId"), 282);
    Application.Properties.setValue("spotNum", 0);
    FakeFg.reset();
    return true;
}

// numero inconnu du site, montre a l'etranger : elle prend le spot le plus proche
(:test, :himem)
function testNumeroInconnuDuSite(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [10.9d, 107.6d];
    Application.Properties.setValue("spotNum", 9999);
    f.resolveSpot();
    Test.assertEqual(Application.Properties.getValue("tileReq"), "#9999");
    f.resolveSpot();    // en attente de la reponse : la demande reste
    Test.assertEqual(Application.Properties.getValue("tileReq"), "#9999");
    f.onBackgroundData({ "tile" => [] });
    Test.assertEqual(Application.Properties.getValue("spotId"), 0);
    Test.assert(f.autoSpot());
    f.onBackgroundData({ "spot" => [2001, "Mui Ne", 10.95d, 107.7d, "g"] });
    Test.assertEqual(Application.Properties.getValue("curId"), 2001);
    Application.Properties.setValue("spotNum", 0);
    FakeFg.reset();
    return true;
}

// un spot repris dans « Recents » garde son nom complet
(:test, :nomono)
function testRecentsNomComplet(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    chooseSpot(["Audierne - La grande plage", 48.0, -4.5, 60]);
    var recent = Application.Storage.getValue("recent") as Array;
    Test.assert(recentNames(recent).equals("Audierne"));
    chooseSpot(recent[0] as Array);
    Test.assert(bgProp("curName", "").equals("Audierne - La grande plage"));
    FakeFg.reset();
    return true;
}

// « Pres de moi » : rien de France au bout du monde, ni les spots du site d'un ancien voyage
(:test, :nomono)
function testPresDeMoi(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var here = [10.9d, 107.6d];
    Application.Storage.setValue("near", [[1213, "Cabo de Palos", 37.632, -0.692, ""]]);
    Test.assertEqual(nearEntries(here).size(), 0);
    Application.Storage.setValue("near", [[2001, "Mui Ne", 10.95, 107.7, "g"]]);
    Test.assertEqual(nearEntries(here).size(), 1);
    Test.assertEqual(nearEntries([48.78d, 2.45d]).size(), 10);
    FakeFg.reset();
    return true;
}

// ---------- donnees meteo (sans reseau) ----------

// fuseau a la demi-heure : des previsions qui commencent a 0 h 30 sont bien celles du jour
(:test)
function testDemiHeure(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    var f = new WingFg();
    var d = { "f" => now, "t0" => Time.today().value() + 1800 };
    Test.assert(!f.needsFetch(d, 3600));
    d["t0"] = Time.today().value() + 7200;
    Test.assert(f.needsFetch(d, 3600));
    return true;
}

// reponse d'Open-Meteo -> texte du service -> previsions rangees par le cadran
(:test)
function testPrevisionsRecues(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var sp = findSpot(282) as Array;
    setCurrentSpot(sp[3], sp[0], sp[1], sp[2]);
    var t0 = Time.today().value();
    var times = new [48];
    var speeds = new [48];
    var dirs = new [48];
    for (var i = 0; i < 48; i++) {
        times[i] = t0 + i * 3600;
        speeds[i] = 15.4;
        dirs[i] = 270;
    }
    var s = new WingService();
    s.groups = [["arome"]];
    s.step = 0;
    Test.assertEqual(s.merge({ "hourly" => { "time" => times, "wind_speed_10m" => speeds, "wind_direction_10m" => dirs } }), 0);
    var n = s.outV.size();
    new WingFg().onBackgroundData({ "t0" => s.t0, "n" => n, "s" => s.pack(s.outV, n), "dir" => s.pack(s.outD, (n < 48) ? n : 48),
            "f" => Time.now().value(), "lat" => Application.Properties.getValue("curLat"),
            "lon" => Application.Properties.getValue("curLon") });
    var wind = Application.Storage.getValue("wind") as Dictionary;
    Test.assertEqual((wind["v"] as Array)[0], 150);     // 15 nd, en dixiemes
    Test.assertEqual((wind["d"] as Array)[0], 270);
    FakeFg.reset();
    return true;
}

(:test)
function testErreurGardee(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    new WingFg().onBackgroundData({ "err" => -104 });
    Test.assertEqual(Application.Storage.getValue("err"), -104);
    FakeFg.reset();
    return true;
}

// la recherche de spot qui echoue se lit dans les statistiques (montres 32 Ko comprises)
(:test)
function testEchecRechercheNote(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    Application.Properties.setValue("spotSrc", "aucun : 300-1000 km");
    Application.Properties.setValue("tileReq", "38.000,-1.100");
    new WingFg().onBackgroundData({ "err" => -400 });
    Test.assertEqual(Application.Properties.getValue("spotSrc"), "aucun : 300-1000 km > site -400");
    FakeFg.reset();
    return true;
}

// loin de France : les listes ne sont pas chargees
(:test)
function testDistanceFrance(logger as Test.Logger) as Boolean {
    Test.assert(boxKm([48.78d, 2.45d]) == 0.0);      // Créteil
    Test.assert(boxKm([11.0d, 108.0d]) > 150.0);     // Vietnam
    Test.assert(boxKm([37.98d, -1.1d]) > 150.0);     // Murcie
    return true;
}

// un temoin reste apres un plantage : il part avec les erreurs gardees, une seule fois
(:test)
function testTemoinPlantage(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var f = new FakeFg();
    f.here = [48.78d, 2.45d];
    f.autoSpot();
    Test.assert(Application.Storage.getValue("crumb") == null);    // recherche reussie
    Application.Storage.setValue("crumb", [55000, 1000]);
    f.noteCrash();
    var pend = Application.Storage.getValue("errPend") as String;
    var fields = new WingService().splitPend(pend);
    Test.assertEqual(fields.size(), 10);
    Test.assert((fields[1] as String).equals("2000"));
    Test.assert((fields[3] as String).equals("recherche 53 Ko"));
    Test.assert(Application.Storage.getValue("crumb") == null);
    Application.Properties.setValue("errPend", "");
    FakeFg.reset();
    return true;
}

// la note reste quand la montre cherche de nouveau : sinon elle n'arrivait pas dans GA
(:test)
function testNoteGardee(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    Application.Properties.setValue("spotSrc", "aucun : plus de 1000 km, 55.7/37.5, gps > case vide");
    var f = new FakeFg();
    f.here = [55.7d, 37.5d];
    f.autoSpot();
    var src = Application.Properties.getValue("spotSrc") as String;
    Test.assert(src.find(" > case vide") != null);
    FakeFg.reset();
    return true;
}

// ---------- dessin : ne plante pas (l'image n'est pas verifiee) ----------

(:test)
function testDessin(logger as Test.Logger) as Boolean {
    FakeFg.reset();
    var settings = System.getDeviceSettings();
    var options = { :width => settings.screenWidth, :height => settings.screenHeight };
    var bitmap = (Graphics has :createBufferedBitmap)
            ? Graphics.createBufferedBitmap(options).get() : new Graphics.BufferedBitmap(options);
    var dc = (bitmap as Graphics.BufferedBitmap).getDc();
    var view = new WingFaceView();
    view.onLayout(dc);
    view.onUpdate(dc);                                          // sans spot
    var sp = findSpot(282) as Array;
    setCurrentSpot(sp[3], sp[0], sp[1], sp[2]);
    view.onUpdate(dc);                                          // sans prevision
    var v = new [140];
    var d = new [140];
    for (var i = 0; i < 140; i++) {
        v[i] = (i % 30) * 10;
        d[i] = 270;
    }
    var wind = { "t0" => Time.today().value(), "v" => v, "d" => d, "f" => Time.now().value() };
    Application.Storage.setValue("wind", wind);
    view.onUpdate(dc);                                          // avec previsions
    wind["f"] = Time.now().value() - 172800;
    Application.Storage.setValue("wind", wind);
    view.onUpdate(dc);                                          // previsions vieilles de 2 jours
    FakeFg.reset();
    return true;
}

// seuil de la courbe : regle au telephone, borne, 12 si la valeur est inutilisable
(:test)
function testSeuil(logger as Test.Logger) as Boolean {
    var v = new WingFaceView();
    var before = Application.Properties.getValue("windMin");
    Test.assertEqual(before, 12);
    var cases = [[9, 9], [20, 20], [3, 8], [50, 20], [12, 12]];
    for (var i = 0; i < cases.size(); i++) {
        Application.Properties.setValue("windMin", cases[i][0]);
        Test.assertEqual(v.windMin(), cases[i][1]);
    }
    // couleurs : bleu sous le seuil, tranches habituelles a partir de lui (vent en dixiemes)
    var bands = [[9, 70, 0], [9, 80, 1], [9, 90, 2], [9, 160, 3], [12, 110, 1], [12, 120, 2], [12, 250, 5],
        [8, 70, 0], [8, 80, 2], [18, 170, 1], [18, 180, 3]];
    for (var i = 0; i < bands.size(); i++) {
        Application.Properties.setValue("windMin", bands[i][0]);
        v.loadData();
        Test.assertEqual(v.band(bands[i][1]), bands[i][2]);
    }
    Application.Properties.setValue("windMin", 12);
    return true;
}

// la version ferme le menu de la montre, et la toucher ne fait rien
(:test)
function testVersionAuMenu(logger as Test.Logger) as Boolean {
    var d = rootSpotMenu()[1] as SpotMenuDelegate;
    var i = d.entries.size() - 1;
    var e = d.entries[i] as Array;
    Test.assertEqual(e[2], ENTRY_VERSION);
    Test.assert((e[1] as String).equals(APP_VERSION));
    d.onSelect(new WatchUi.MenuItem("Version", null, i, {}));
    return true;
}

// l'editeur de Garmin met la batterie dans les trois emplacements : on affiche batterie, pas, date
(:test, :cfg)
function testDonneesEnDouble(logger as Test.Logger) as Boolean {
    var bat = Complications.COMPLICATION_TYPE_BATTERY;
    var pas = Complications.COMPLICATION_TYPE_STEPS;
    var fc = Complications.COMPLICATION_TYPE_HEART_RATE;
    var alt = Complications.COMPLICATION_TYPE_ALTITUDE;
    // choix 1, 2, 3 -> affiches 1, 2, 3 (null : notre date)
    var cases = [[bat, bat, bat, bat, pas, null], [pas, pas, pas, pas, bat, null], [fc, bat, bat, fc, bat, null],
        [bat, fc, alt, bat, fc, alt], [fc, fc, alt, fc, pas, alt], [bat, bat, pas, bat, pas, null],
        [bat, pas, null, bat, pas, null], [fc, alt, Complications.COMPLICATION_TYPE_DATE, fc, alt, null]];
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i] as Array;
        var a = new Complications.Id(c[0]);
        var b = secondInfo(a, new Complications.Id(c[1]));
        var d = thirdInfo([a, b], c[2] == null ? null : new Complications.Id(c[2]));
        Test.assertEqual(b.getType(), c[4]);
        Test.assert((d == null) ? c[5] == null : d.getType() == c[5]);
    }
    return true;
}

(:test, :cfg)
class SlotHelp {
    // enregistre trois choix, passe par fillSlots, rend ce qui est enregistre ensuite
    static function after(types as Array) as Array {
        var st = Application.WatchFaceConfig.getSettings(null);
        var cs = st.complicationSettings;
        for (var i = 0; i < 3; i++) { cs[i].complicationId = new Complications.Id(types[cs[i].uniqueIdentifier - 1]); }
        Application.WatchFaceConfig.setSettings(null, st);
        fillSlots();
        return saved();
    }
    static function saved() as Array {
        var cs = Application.WatchFaceConfig.getSettings(null).complicationSettings;
        var out = [null, null, null];
        for (var i = 0; i < 3; i++) {
            var c = cs[i].complicationId;
            out[cs[i].uniqueIdentifier - 1] = (c == null) ? null : c.getType();
        }
        return out;
    }
}

// au demarrage : emplacements vides remplis, trois batteries reparees, choix de l'utilisateur gardes
(:test, :cfg)
function testEmplacements(logger as Test.Logger) as Boolean {
    if (!(Application has :WatchFaceConfig)) { return true; }
    var bat = Complications.COMPLICATION_TYPE_BATTERY;
    var def = [bat, Complications.COMPLICATION_TYPE_STEPS, Complications.COMPLICATION_TYPE_DATE];
    var fc = Complications.COMPLICATION_TYPE_HEART_RATE;
    fillSlots();
    Test.assert(SlotHelp.saved().indexOf(null) == -1);
    Test.assertEqual(SlotHelp.after([fc, bat, bat]).toString(), [fc, bat, bat].toString());
    Test.assertEqual(SlotHelp.after([bat, bat, bat]).toString(), def.toString());
    Test.assert(dateSlotId() == null);
    return infoIds()[0].getType() == bat && infoIds()[1].getType() == Complications.COMPLICATION_TYPE_STEPS;
}
