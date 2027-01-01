import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

(:background)
class WingFaceApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    var editMode = false;

    function onStart(state) {
        editMode = (state != null && state[:launchedFromWatchFaceSettingsEditor] == true);
    }

    function getInitialView() {
        return firstView(editMode);
    }

    // Reglages sur la montre : choix du spot
    function getSettingsView() {
        return rootSpotMenu();
    }

    (:himem)
    function getServiceDelegate() {
        return [ new WingWorldService() ];
    }
    (:lomem)
    function getServiceDelegate() {
        return [ new WingLiteService() ];
    }

    function onBackgroundData(data) {
        new WingFg().onBackgroundData(data);
    }

    function onSettingsChanged() {
        new WingFg().onSettingsChanged();
    }
}

// Premier affichage, hors de (:background) comme WingFg
function firstView(editMode as Boolean) {
    var f = new WingFg();
    f.resolveSpot();
    f.resolveModel();
    f.reprendreFond();
    f.noteCrash();
    f.autoSpot();
    f.registerRefresh();
    fillSlots();
    var d = editMode ? editDelegate() : null;
    if (d != null) {
        return [ new WingFaceView(), d ];
    }
    return [ new WingFaceView() ];
}

// Code du cadran, hors de (:background) : charge a chaque reveil dans WingFaceApp, il occupait pres
// de 3 Ko sur les 28,5 Ko du service des montres a 32 Ko (fenix 5, 2026-11 : -403 sur arpege et icon).
class WingFg {

    // Appele quand le service d'arriere-plan renvoie ses donnees
    function onBackgroundData(data) {
        // heure de la derniere reponse du service : sans reponse apres un reveil, le cadran le dit
        Application.Storage.setValue("rx", Time.now().value());
        if (data instanceof Dictionary) {
            if (data.hasKey("cells")) { data = tileToSpot(data); }
            if (data.hasKey("spot")) { skipIgnored(data); }
            if (data.hasKey("tile") || data.hasKey("spot")) {
                var req = bgProp("tileReq", "");
                Application.Properties.setValue("tileReq", "");
                Application.Storage.setValue("spotAt", Time.now().value());
                if (data.hasKey("spot")) { onFound(data, req); } else { noteTile("case vide"); }
                // numero inconnu du site : retour a l'automatique
                if (data.hasKey("tile") && req.find("#") != null && spotMissing()) { releaseSpot(); }
                // endroit deja demande au site (askNear)
                if (req.find(",") != null) {
                    Application.Storage.setValue("nearAt", Application.Storage.getValue("farPos"));
                    Application.Storage.setValue("nearTime", Time.now().value());
                }
                if (data.hasKey("tile") || !(data.hasKey("v") || data.hasKey("s") || data.hasKey("err") || data.hasKey("same"))) {
                    // sans meteo ; la suite note les statistiques envoyees pendant ce reveil
                    registerRefresh();
                }
            }
            if (data.hasKey("ping")) {
                // statistiques envoyees : [jour, version, spot] ; rien de plus avant demain,
                // une nouvelle version ou un autre spot
                var p = data["ping"];
                saveState("pingDay", p[0]);
                saveState("pingVer", p[1]);
                saveState("pingSpot", p[2]);
            }
            if (data.hasKey("errPing")) {
                // fetch_error envoye : [jour, code] ; le meme code n'est pas renvoye avant demain
                saveState("errDay", data["errPing"][0]);
                saveState("errCode", data["errPing"][1]);
            }
            if (data.hasKey("errPend")) {
                // erreur meteo pas encore envoyee (pas de connexion), ou envoyee (texte vide)
                saveState("errPend", data["errPend"]);
            }
            if (data.hasKey("statCode")) {
                // code de la derniere reponse aux statistiques, hors 2xx (0 sinon)
                saveState("statCode", data["statCode"]);
            }
            if (data.hasKey("s")) {
                // previsions en texte (1.0.16) : tableaux comme avant, pour la vue et Storage
                data = unpackWind(data);
            }
            if (data.hasKey("same")) {
                // pas de nouveau run : les donnees restent valables, on note seulement l'heure du controle
                Application.Storage.setValue("chk", Time.now().value());
                Application.Storage.deleteValue("err");
                askPending();
                registerRefresh();
            } else if (data.hasKey("v") && !forCurrentSpot(data)) {
                // reponse pour un ancien spot (spot change pendant la requete) : on redemande
                registerRefresh();
            } else if (data.hasKey("v")) {
                Application.Storage.setValue("wind", data);
                // heure des dernieres previsions recues (age_h de fetch_error)
                saveState("okAt", Time.now().value());
                Application.Storage.deleteValue("err");
                data = null;    // place pour la relecture dans registerRefresh
                askPending();
                registerRefresh();
            } else if (data.hasKey("err")) {
                Application.Storage.setValue("err", data["err"]);
                noteTile("site " + data["err"]);
                // site des spots injoignable : la meteo du spot en cours ne doit pas l'attendre
                if (!bgProp("tileReq", "").equals("") && !spotMissing()) {
                    setTileReq("");
                    Application.Storage.setValue("spotAt", Time.now().value() - 583200);    // relu dans 6 h
                }
                // nouvel essai dans 20 min (le reveil precedent pouvait etre unique)
                Background.registerForTemporalEvent(new Time.Duration(20 * 60));
            }
        }
        WatchUi.requestUpdate();
    }

    // Montres 32 Ko : le service renvoie toute la case du site, [[3041, "Balerma", 36.699, -2.842, "p"], ...] ;
    // on garde le spot le plus proche a moins de 150 km, comme WingWorldService.nearestOf
    (:lomem)
    function tileToSpot(data as Dictionary) as Dictionary {
        var cells = data["cells"] as Array;
        data.remove("cells");
        var best = nearestCell(cells, bgProp("tileReq", ""));
        if (best == null) { data["tile"] = []; } else { data["spot"] = best; }
        return data;
    }
    (:himem)
    function tileToSpot(data as Dictionary) as Dictionary {
        return data;
    }

    // Spot de la case le plus proche de la demande (« lat,lon »), a moins de 150 km, hors spots ignores
    function nearestCell(cells as Array, req as String) as Array? {
        var c = req.find(",");
        if (c == null) { return null; }
        var lat = req.substring(0, c).toFloat();
        var lon = req.substring(c + 1, req.length()).toFloat();
        var k = Math.cos(lat * Math.PI / 180.0);
        var bd = 1.83;      // 150 km, en degres, au carre
        var best = null;
        var out = ignoredSpots();
        for (var i = 0; i < cells.size(); i++) {
            var y = cells[i][2] - lat;
            var x = (cells[i][3] - lon) * k;
            if (x * x + y * y < bd && out.indexOf(cells[i][0]) < 0) {
                bd = x * x + y * y;
                best = cells[i];
            }
        }
        return best;
    }

    // Le service a pris le plus proche sans savoir ce qui est ignore : on reprend dans la case. La meteo
    // recue est celle de l'ancien, forCurrentSpot la refuse et la redemande
    function skipIgnored(data as Dictionary) as Void {
        var near = data["near"];
        var req = bgProp("tileReq", "");
        if (near == null || req.find(",") == null || ignoredSpots().indexOf((data["spot"] as Array)[0]) < 0) { return; }
        var best = nearestCell(near as Array, req);
        if (best == null) {
            data.remove("spot");
            data["tile"] = [];
        } else {
            data["spot"] = best;
        }
    }

    // Spot hors de France recu du service : choisi par son numero (« #1149 »), ou le plus proche
    function onFound(data as Dictionary, req as String) as Void {
        var sp = data["spot"] as Array;
        if (req.equals("")) { return; }
        var byId = req.find(",") == null;
        if (!byId && data["near"] != null) { Application.Storage.setValue("near", data["near"]); }
        var cur = bgProp("curId", 0);
        var lat = bgProp("curLat", "").toFloat();
        var lon = bgProp("curLon", "").toFloat();
        var here = (lat != null && lon != null && cur > 0);
        if (byId) {
            if (bgProp("spotId", 0) != sp[0]) { return; }
            if (here && cur == sp[0] && bgProp("curLat", "").equals(sp[2].format("%.3f"))
                    && bgProp("curLon", "").equals(sp[3].format("%.3f"))) {
                Application.Properties.setValue("curName", sp[1]);
                return;
            }
            if (bgProp("spotSrc", "").toString().find("choisi") != 0) { setSpotSource("choisi : numéro"); }
        } else {
            if (bgProp("spotId", 0) != 0) { return; }
            var french = here && cur <= 1000;
            var p = Application.Storage.getValue("farPos");
            // seulement s'il est plus proche de la montre que celui en cours, d'au moins MARGE_KM
            if (here && p instanceof Array && distanceKm(p as Array, sp[2].toFloat(), sp[3].toFloat())
                    > distanceKm(p as Array, lat, lon) - MARGE_KM) { return; }
            // spot francais remplace au premier choix : toujours « auto »
            var first = !here || (french && bgProp("spotSrc", "").toString().find("auto") == 0);
            // tres grand saut : le spot d'avant n'a pas forcement ete envoye a GA
            var saut = (!first && distanceKm([lat, lon], sp[2].toFloat(), sp[3].toFloat()) > SAUT_KM)
                    ? " < " + bgProp("curName", "") : "";
            setSpotSource((first ? "auto" : "suivi") + saut);
            Application.Storage.setValue("autoAt", Time.now().value());
        }
        setCurrentSpot(sp[0], sp[1], sp[2], sp[3]);
        Application.Properties.setValue("curModel", sp[4]);
    }

    // Etat lu par le service : Storage (proprietes ajoutees par une mise a jour parfois absentes)
    // et proprietes (seules lisibles par le service avant Connect IQ 3.2 : fenix 5, vivoactive 3...).
    // Avant 3.2, les proprietes ne seraient ecrites qu'a la fermeture du cadran : le service relisait
    // une ancienne copie et renvoyait les memes statistiques a chaque reveil (1.0.17, fenix 5S) ;
    // saveProperties les ecrit tout de suite.
    function saveState(key as String, value) as Void {
        Application.Storage.setValue(key, value);
        try {
            Application.Properties.setValue(key, value);
            var app = Application.getApp();
            if (!storageShared() && (app has :saveProperties)) {
                app.saveProperties();
            }
        } catch (e) {
        }
    }

    function onSettingsChanged() {
        reprendreFond();
        resolveSpot();
        autoSpot();
        registerRefresh();
        WatchUi.requestUpdate();
    }

    // Prochaine requete calee sur les runs d'AROME HD : quelques minutes apres la mise en ligne
    // attendue du run suivant. Si les donnees sont perimees ou ne partent pas de minuit
    // (ancien format), des requetes repetees toutes les 5 min jusqu'a la prochaine reponse.
    function registerRefresh() {
        if (!bgProp("tileReq", "").equals("")) {
            Background.registerForTemporalEvent(new Time.Duration(5 * 60));
            return;
        }
        if (spotMissing()) {
            // rien a telecharger sans spot : un reveil par heure, pour les statistiques
            Background.registerForTemporalEvent(new Time.Duration(3600));
            return;
        }
        var d = Application.Storage.getValue("wind");
        var run = (d instanceof Dictionary) ? d["run"] : null;
        // le service compare ce run aux metadonnees pour eviter un telechargement inutile
        Application.Properties.setValue("runAt", (run instanceof Array) ? run[0] : 0);
        var minutes = refreshMinutes();
        if (needsFetch(d, run instanceof Array ? staleAfter() : minutes * 60) || spotAEnvoyer()) {
            // reveil repete toutes les 5 min (immediat si le dernier date de plus de 5 min)
            // jusqu'a la prochaine reponse : un reveil unique restait sans suite si le service
            // n'aboutissait pas sans erreur, et le cadran ne se mettait plus a jour
            Background.registerForTemporalEvent(new Time.Duration(5 * 60));
        } else {
            Background.registerForTemporalEvent(new Time.Duration(nextDelay(run, minutes)));
        }
    }

    // Statistiques parties sans spot (premier reveil hors de France) et spot arrive depuis : un reveil 5 min
    // apres, plutot que dans plusieurs heures. Une seule fois par montre, demande pendant un quart d'heure au plus
    // (les autres appels de registerRefresh ne doivent pas l'annuler, et sans telephone il ne boucle pas)
    function spotAEnvoyer() as Boolean {
        var envoye = Application.Storage.getValue("pingSpot");
        if (envoye == null || !envoye.equals("aucun") || bgProp("curName", "").equals("")
                || bgProp("stats", true) == false) {
            return false;
        }
        var now = Time.now().value();
        var at = Application.Storage.getValue("rattrapeAt");
        if (at == null) {
            Application.Storage.setValue("rattrapeAt", now);
            return true;
        }
        return now - at < 900;
    }

    // 1.0.51 et 1.1.0 : kite et wing etaient des valeurs du reglage background (2 et 3, sur halo bleu).
    // Ils ont maintenant leur reglage (figure) : le choix deja fait est repris tel quel.
    function reprendreFond() as Void {
        var f = bgProp("background", 0);
        if (f == 2 || f == 3) {
            // propriete neuve, parfois absente juste apres une mise a jour : on reessaiera au lancement suivant
            try {
                Application.Properties.setValue("figure", f - 1);
                Application.Properties.setValue("background", 1);
            } catch (e) {
            }
        }
    }

    function refreshMinutes() {
        var minutes = Application.Properties.getValue("refreshMin");
        if (minutes == null || minutes < 5) {
            minutes = 60;
        }
        return minutes;
    }

    // Delai (s) depuis le dernier reveil jusqu'au prochain : run suivant = debut du dernier run
    // + intervalle + delai de mise en ligne observe + 10 min de marge ; run en retard -> 20 min.
    // La nuit (23 h - 5 h), on saute les runs : le premier du matin suffit.
    // Sans metadonnees : intervalle de secours (reglage, 60 min par defaut).
    function nextDelay(run, minutes) {
        if (!(run instanceof Array)) {
            return minutes * 60;
        }
        var now = Time.now().value();
        var cycle = run[2] + run[1] + 600;
        var next = run[0] + cycle;
        if (next - now < 300) {
            next = now + 1200;
        } else if (next - now > cycle) {
            next = now + run[2];
        }
        while (isNight(next)) {
            next += run[2];
        }
        var last = Background.getLastTemporalEventTime();
        var delay = next - (last != null ? last.value() : now);
        return delay < 300 ? 300 : delay;
    }

    // Nom du modele pour les statistiques (« fr970 »), d'apres le numero de piece Garmin ;
    // lu une seule fois, le service d'arriere-plan envoie le numero de piece si le modele est inconnu
    (:nomono)
    function resolveModel() {
        var part = System.getDeviceSettings().partNumber;
        var known = Application.Properties.getValue("model");
        if (known != null && !known.equals("") && part.equals(Application.Storage.getValue("modelPart"))) { return; }
        // table decoupee en 8 fichiers (tools/make_models.py) : on ne charge que celui du numero de piece
        var sum = 0;
        var chars = part.toCharArray();
        for (var i = 0; i < chars.size(); i++) { sum += chars[i].toNumber(); }
        var ids = [Rez.JsonData.Models0, Rez.JsonData.Models1, Rez.JsonData.Models2, Rez.JsonData.Models3,
            Rez.JsonData.Models4, Rez.JsonData.Models5, Rez.JsonData.Models6, Rez.JsonData.Models7];
        var table = WatchUi.loadResource(ids[sum % 8]) as Dictionary;
        var name = table[part];
        Application.Properties.setValue("model", name == null ? part : name);
        Application.Storage.setValue("modelPart", part);
    }

    // Instinct 3 Solar : un seul modele, pas de table a charger (memoire)
    (:mono)
    function resolveModel() {
        Application.Properties.setValue("model", "instinct3solar45mm");
    }

    // Le numero enregistre ne correspond a aucun spot : retour au choix automatique. Sans ca, le spot
    // trouve ensuite ne suivait plus la montre, et hors de France aucun n'etait accepte (onFound)
    function releaseSpot() as Void {
        Application.Properties.setValue("spotId", 0);
        Application.Storage.setValue("seenId", 0);
        Application.Storage.deleteValue("farAt");
    }

    // Spot effectif : menu montre ou liste « Spot » du telephone (spotId, 0 = automatique), ou champ
    // « Numero du spot » du telephone (spotNum, montres sans menu ni liste complete).
    // Recopie dans curName/curLat/curLon, lus par le cadran et le service d'arriere-plan.
    // Automatique : le spot le plus proche, cherche par autoSpot ; curId = 0 en attendant.
    function resolveSpot() {
        var id = Application.Properties.getValue("spotId");
        if (id == null) { id = 0; }
        var seenId = Application.Storage.getValue("seenId");
        var cur = Application.Properties.getValue("curId");
        // montres 32 Ko : pas de spot par numero hors de France ; une telle saisie (jusqu'a la 1.0.41)
        // effacait le spot sans en trouver d'autre : retour a l'automatique
        if (id > 1000 && !spotByNumber()) {
            id = 0;
            Application.Properties.setValue("spotId", id);
        }
        var num = bgProp("spotNum", 0);
        var src = "choisi : réglage du téléphone";
        var seenNum = Application.Storage.getValue("seenNum");
        if (num != (seenNum == null ? 0 : seenNum)) {
            Application.Storage.setValue("seenNum", num);
            if ((num > 0 && num <= SPOT_COUNT) || (num > 1000 && spotByNumber())) {
                id = num;
                src = "choisi : numéro";
                Application.Properties.setValue("spotId", id);
            }
        }
        if (Application.Storage.getValue("autoInit") == null) {
            Application.Storage.setValue("autoInit", true);
            // mise a jour depuis une version ou Mazerolles etait le spot par defaut (<= 1.0.24) :
            // on ne sait pas s'il a ete choisi (sauf au menu de la montre, garde dans « recent »).
            // Il reste en place, et autoSpot le remplace si la montre en est loin.
            if (seenId != null && seenId == DEFAULT_SPOT && (id == DEFAULT_SPOT || id == 0)) {
                if (id == 0) {
                    id = DEFAULT_SPOT;
                    Application.Properties.setValue("spotId", id);
                }
                if (!inRecent(DEFAULT_SPOT)) { Application.Storage.setValue("legacy", true); }
            }
        }
        // numero sans spot (faute de frappe, spot retire) garde par une version <= 1.0.41
        if (id > 0 && id == seenId && cur != null && cur >= 0 && cur != id && bgProp("tileReq", "").equals("")) {
            releaseSpot();
            id = 0;
            if (cur > 0) { return; }
        }
        var newVer = !APP_VERSION.equals(Application.Storage.getValue("nameVer"));
        if (newVer) { Application.Storage.setValue("nameVer", APP_VERSION); }
        if (id == seenId && cur != null && cur >= 0) {
            // nouvelle version : le nom du spot a pu changer dans la liste (1.0.12 : « Ville - Spot »)
            if (newVer && cur > 0) {
                var known = findSpot(cur);
                if (known != null) { Application.Properties.setValue("curName", known[0].toString()); }
            }
            return;
        }
        if (id == seenId) { src = "choisi"; }     // relu sans changement : chemin inconnu
        Application.Storage.setValue("seenId", id);
        Application.Storage.deleteValue("legacy");
        Application.Storage.deleteValue("farAt");
        var sp = (id > 0) ? findSpot(id) : null;
        if (sp == null) {
            setCurrentSpot(0, "", "", "");
            setSpotSource("aucun");
            // numero hors de France : le service va le chercher sur le site
            if (id > 1000) { setTileReq("#" + id); } else if (id > 0) { releaseSpot(); }
        } else {
            setCurrentSpot(sp[3], sp[0], sp[1], sp[2]);
            setSpotSource(src);
        }
    }

    // Choix automatique : spot le plus proche de la derniere position connue, s'il est a moins de
    // AUTO_KM. Ensuite, une fois par heure au plus, le spot suit la montre : il change si un autre est plus
    // proche d'au moins MARGE_KM (pas d'aller-retour entre deux spots a egale distance). Un spot choisi ne bouge pas.
    // Plantage pendant la derniere recherche : envoye a GA avec les erreurs gardees (errPend, champs de
    // WingService.errKeys) : code 2000, la memoire libre avant la recherche dans le nom des modeles
    function noteCrash() as Void {
        var c = Application.Storage.getValue("crumb");
        if (!(c instanceof Array)) { return; }
        Application.Storage.deleteValue("crumb");
        if (!bgProp("errPend", "").toString().equals("")) { return; }    // une erreur attend deja
        var st = System.getSystemStats();
        saveState("errPend", c[1] + "|2000|1/1|recherche " + (c[0] / 1024) + " Ko|0|" + c[0] + "|" + st.totalMemory
                + "|1|0|-1");
    }

    // Position de la montre ; a part pour que les tests la remplacent (source/Tests.mc)
    function position() as Array? {
        return lastPosition();
    }

    // Spot francais a plus de ASK_KM : de l'autre cote d'une frontiere il y en a peut-etre un plus pres
    // (Toscane : Barcaggio a 120 km, Viareggio a 15 km). La montre demande au site les spots autour
    // d'elle, une fois par 12 heures et par endroit (NEW_KM) : des spots s'ajoutent au site. onFound garde le plus
    // proche. La demande attend les previsions du spot en cours (askPending) : posee avant, elle
    // prenait le reveil de la meteo, qui arrivait 5 minutes plus tard.
    function askNear(here as Array, km) as Void {
        if (km <= ASK_KM) { return; }
        var p = Application.Storage.getValue("nearAt");
        var at = Application.Storage.getValue("nearTime");
        if (p instanceof Array && at != null && Time.now().value() - at < 43200
                && distanceKm(here, (p[0] as Float), (p[1] as Float)) <= NEW_KM) { return; }
        Application.Storage.setValue("ask", here[0].format("%.3f") + "," + here[1].format("%.3f"));
    }

    // previsions recues : la demande en attente part au reveil suivant, ou rien n'etait a telecharger
    function askPending() as Void {
        var req = Application.Storage.getValue("ask");
        if (req == null) { return; }
        Application.Storage.deleteValue("ask");
        setTileReq(req);
    }

    // Renvoie true si le spot a change, ou si une demande au site est posee. Hors de l'affichage : la recherche parcourt les 300 spots.
    function autoSpot() as Boolean {
        var legacy = Application.Storage.getValue("legacy") == true;
        var id = Application.Properties.getValue("curId");
        var follow = !legacy && id != null && id > 0 && Application.Properties.getValue("spotId") == 0;
        var now = Time.now().value();
        // spot du site : relu une fois par semaine (position corrigee, nom change)
        if (id != null && id > 1000 && bgProp("tileReq", "").equals("")) {
            var at = Application.Storage.getValue("spotAt");
            if (at == null || now - at > 604800) {
                setTileReq("#" + id);
                // montres 32 Ko : pas de relecture possible, la recherche continue (sinon le spot ne
                // suivait plus jamais la montre)
                if (spotByNumber()) { return true; }
            }
        }
        if (bgProp("tileReq", "").find("#") != null) { return false; }
        if (!legacy && !follow && id != 0) { return false; }
        // derniere recherche ; plus tard que maintenant : la montre a change d'heure
        var far = Application.Storage.getValue("farAt");
        var here = position();
        // une recherche par heure au plus, sauf si la montre a bouge de plus de NEW_KM depuis la derniere
        if (far != null && now >= far && now - far < 3600 && !movedFar(here)) { return false; }
        if (here == null) {
            if (spotMissing()) { setSpotSource("aucun : pas de position"); }
            return false;
        }
        Application.Storage.setValue("farPos", [here[0].toFloat(), here[1].toFloat()]);
        if (legacy && distanceKm(here, DEFAULT_LAT, DEFAULT_LON) <= KEEP_KM) {
            Application.Storage.deleteValue("legacy");
            return false;
        }
        var lat = follow ? bgProp("curLat", "").toFloat() : null;
        var lon = follow ? bgProp("curLon", "").toFloat() : null;
        // a moins de MARGE_KM du spot, aucun autre ne peut etre plus proche d'autant
        if (lat != null && lon != null && distanceKm(here, lat, lon) <= MARGE_KM) {
            Application.Storage.setValue("farAt", now);
            return false;
        }
        var sp = null;
        var km = boxKm(here);
        if (km <= AUTO_KM) {
            // temoin : s'il reste au demarrage suivant, la recherche a plante (noteCrash)
            Application.Storage.setValue("crumb", [System.getSystemStats().freeMemory, now]);
            sp = nearestSpot(here);
            Application.Storage.deleteValue("crumb");
            km = (sp == null) ? null : distanceKm(here, (sp[1] as Number or Float).toFloat(),
                    (sp[2] as Number or Float).toFloat());
        }
        if (km == null || km > AUTO_KM) {
            // pour les statistiques : de combien la montre est hors de la zone couverte, par tranche,
            // et ou elle est a 0,1 degre pres (environ 10 km), pour savoir ou ajouter des spots
            if (km != null && spotMissing()) {
                // le resultat de la demande precedente (« > case vide ») est garde jusqu'a l'envoi quotidien
                var before = bgProp("spotSrc", "").toString();
                var i = before.find(" > ");
                setSpotSource("aucun : " + (km <= 300 ? "150-300 km" : (km <= 1000 ? "300-1000 km" : "plus de 1000 km"))
                        + ", " + here[0].format("%.1f") + "/" + here[1].format("%.1f") + ", " + here[2]
                        + ((i != null) ? before.substring(i, before.length()) : ""));
            }
            Application.Storage.setValue("farAt", now);
            // hors de France : le service va chercher les spots autour de la montre
            if (km != null && (spotMissing() || follow)) {
                setTileReq(here[0].format("%.3f") + "," + here[1].format("%.3f"));
                return true;
            }
            return false;
        }
        // le spot en cours reste si le francais trouve n'est pas plus proche d'au moins MARGE_KM (c'est aussi
        // le cas d'un spot etranger pres d'une frontiere)
        var cur = (lat != null && lon != null) ? distanceKm(here, lat, lon) : null;
        if (cur != null && km > cur - MARGE_KM) {
            Application.Storage.setValue("farAt", now);
            askNear(here, cur < km ? cur : km);
            return false;
        }
        if (legacy) {
            Application.Properties.setValue("spotId", 0);
            Application.Storage.setValue("seenId", 0);
            Application.Storage.deleteValue("legacy");
        }
        // tres grand saut : spot quitte et source de la position (avant que curName change)
        var saut = (cur != null && cur > SAUT_KM) ? " < " + bgProp("curName", "") + ", " + here[2] : "";
        setCurrentSpot(sp[3], sp[0], sp[1], sp[2]);
        // spot trouve mais loin : tranche de distance et position a 0,1 degre pres (environ 10 km),
        // pour savoir ou il manque des spots
        setSpotSource((follow ? "suivi" : "auto") + (km > FAR_KM
                ? " : " + (km <= 100 ? "40-100 km" : "100-150 km") + ", " + here[0].format("%.1f") + "/" + here[1].format("%.1f") + ", " + here[2]
                : "") + saut);
        Application.Storage.setValue("farAt", now);
        Application.Storage.setValue("autoAt", now);
        askNear(here, km);    // apres setCurrentSpot, qui efface la demande
        return true;
    }

    // La montre est-elle a plus de NEW_KM de sa position a la derniere recherche de spot ?
    function movedFar(here as Array?) as Boolean {
        var p = Application.Storage.getValue("farPos");
        return here != null && p instanceof Array
            && distanceKm(here, (p[0] as Float), (p[1] as Float)) > NEW_KM;
    }

    // Les donnees recues concernent-elles le spot actuel ? (anciennes versions : pas de coordonnees -> oui)
    function forCurrentSpot(data) {
        if (!data.hasKey("lat")) { return true; }
        var lat = Application.Properties.getValue("curLat");
        var lon = Application.Properties.getValue("curLon");
        if (lat == null || lat.equals("")) { lat = Application.Properties.getValue("lat"); }
        if (lon == null || lon.equals("")) { lon = Application.Properties.getValue("lon"); }
        return lat != null && lon != null && lat.toString().equals(data["lat"]) && lon.toString().equals(data["lon"]);
    }

    function isNight(t) {
        var h = Gregorian.info(new Time.Moment(t), Time.FORMAT_SHORT).hour;
        return h >= 23 || h < 5;
    }

    // d : previsions deja lues par registerRefresh ; les relire ici en gardait deux copies en memoire
    // (Instinct 3 Solar, 64 Ko : Out Of Memory au simulateur le 2026-12-13)
    function needsFetch(d, maxAge) {
        if (!(d instanceof Dictionary) || d["f"] == null || d["t0"] == null) {
            return true;
        }
        if (Time.now().value() - lastContact(d["f"]) > maxAge) {
            return true;
        }
        // premiere heure apres minuit : previsions d'un autre fuseau. Une heure de marge : dans un fuseau a la
        // demi-heure (Inde, Adelaide), elles commencent a 0 h 30
        return d["t0"] > Time.today().value() + 3600;
    }
}

// Enregistre le spot effectif et efface les donnees de l'ancien spot
function setCurrentSpot(id, name, lat, lon) {
    Application.Properties.setValue("curId", id);
    Application.Properties.setValue("curName", name == null ? "" : name.toString());
    Application.Properties.setValue("curLat", lat == null ? "" : (lat instanceof Lang.String ? lat : lat.format("%.3f")));
    Application.Properties.setValue("curLon", lon == null ? "" : (lon instanceof Lang.String ? lon : lon.format("%.3f")));
    Application.Storage.deleteValue("wind");
    Application.Storage.deleteValue("chk");
    Application.Storage.deleteValue("err");
    Application.Storage.deleteValue("ask");
    Application.Properties.setValue("runAt", 0);
    Application.Properties.setValue("curModel", "");
    Application.Properties.setValue("tileReq", "");
}

// Aucun spot : ni choisi, ni trouve automatiquement (curId 0 avec des coordonnees : ancien spot personnalise)
(:background)
function spotMissing() as Boolean {
    return bgProp("curId", -1) == 0 && bgProp("curLat", "").equals("");
}

// Origine du spot pour les statistiques : « choisi » (suivi du chemin : près de moi, récents, liste de la
// montre, numéro, réglage du téléphone), « auto » (premier choix),
// « suivi » (la montre a voyage, le spot a change tout seul) ou « aucun », suivi de la raison quand le
// choix automatique n'a rien donne (pas de position, ou distance du spot le plus proche par tranche
// et position de la montre a 0,1 degre pres)
function setSpotSource(src as String) as Void {
    try {
        Application.Properties.setValue("spotSrc", src);
    } catch (e) {
        // propriete absente juste apres une mise a jour
    }
}

// Dernier contact reussi avec Open-Meteo : donnees recues (f) ou controle « meme run » (chk)
function lastContact(f) {
    var chk = Application.Storage.getValue("chk");
    return (chk != null && chk > f) ? chk : f;
}

// Age (s) au-dela duquel les donnees sont perimees : un run toutes les 3 h le jour,
// rien entre 23 h et 6 h (pause de nuit)
function staleAfter() {
    var h = System.getClockTime().hour;
    return (h >= 23 || h < 7) ? 36000 : 14400;
}

// Cherche un spot par son numero dans les listes par departement
function findSpot(id) {
    for (var n = 0; n < SPOT_GROUP_COUNT; n++) {
        var sp = findIn(WatchUi.loadResource(spotGroupResource(n)), id);
        if (sp != null) { return sp; }
    }
    return null;
}

function findIn(items, id) {
    for (var i = 0; i < items.size(); i++) {
        var it = items[i];
        if (it[1] instanceof Lang.Array) {
            var sp = findIn(it[1], id);
            if (sp != null) { return sp; }
        } else if (it[3] == id) {
            return it;
        }
    }
    return null;
}

// Resultat de la demande des spots au site, ajoute a la raison du spot (« ... > case vide ») pour GA :
// seulement tant qu'il n'y a pas de spot, la demande etant refaite toutes les 20 min en cas d'echec
function noteTile(res as String) as Void {
    if (!spotMissing()) { return; }
    var s = bgProp("spotSrc", "").toString();
    var i = s.find(" > ");
    setSpotSource((i != null ? s.substring(0, i) : s) + " > " + res);
}

// La montre sait-elle demander au site un spot par son numero ? Pas avec un service de 32 Ko (WingLite.mc)
(:himem)
function spotByNumber() as Boolean { return true; }
(:lomem)
function spotByNumber() as Boolean { return false; }

// Demande un spot au site (« lat,lon » ou « #numero ») ; montres 32 Ko : « lat,lon » seulement
(:himem)
function setTileReq(req as String) as Void {
    Application.Properties.setValue("tileReq", req);
}
(:lomem)
function setTileReq(req as String) as Void {
    // montres 32 Ko : un spot par ses coordonnees seulement, voir spotByNumber
    if (req.find("#") == null) { Application.Properties.setValue("tileReq", req); }
}
