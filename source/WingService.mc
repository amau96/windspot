import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.System;
import Toybox.Time;

// Service d'arriere-plan : requete Open-Meteo (vitesse et direction), fusion des modeles par heure.
// Ordre de priorite : AROME HD, ARPEGE, ICON (premier modele qui a une vitesse ; sa direction avec).
// Avant, lecture des metadonnees d'AROME HD : si aucun nouveau run n'est en ligne, on ne retelecharge pas.
// Statistiques Google Analytics (si « Statistiques anonymes » est actif) : une fois par jour, et a
// l'installation, a la mise a jour, au changement de spot ; identifiant anonyme de l'app sur la
// montre, modele, version, nom du spot.
(:background)
class WingService extends System.ServiceDelegate {

    // minuit local + 24 h du jour + horizon de la courbe (113 h)
    const MAX_HOURS = 140;
    // directions envoyees au cadran (seule la fleche du vent actuel s'en sert)
    const DIR_HOURS = 48;
    // resultat trop gros pour Background.exit : heure par heure jusque-la, puis une heure sur deux
    const HOURLY = 48;

    var lastLat = "";
    var lastLon = "";
    // dernier run AROME en ligne : [debut du run, delai de mise en ligne, intervalle entre runs] (s)
    var runInfo = null;
    // statistiques envoyees pendant ce reveil : [jour, version, spot] (null : aucune), remonte au cadran
    var pinged = null;
    // resultat meteo, rendu au cadran une fois les statistiques envoyees
    var result = {};
    // code de la requete des metadonnees (envoye avec fetch_error)
    var metaCode = 0;
    // derniere erreur de requete meteo, pour l'evenement fetch_error : parametres GA
    var errInfo = null;
    // fetch_error envoye pendant ce reveil : [jour, code], remonte au cadran
    var errPinged = null;
    // erreur gardee par le cadran faute de connexion (errPend), envoyee pendant ce reveil
    var pendSent = false;
    // parametres d'une erreur gardee, dans l'ordre (texte separe par « | », heure de l'erreur en tete)
    const ERR_KEYS = ["code", "step", "models", "hours", "mem_free", "mem_total", "phone", "meta", "age_h"];
    // Le systeme arrete le service au bout d'environ 30 s, sans rien rendre au cadran : sur une
    // fenix 5 neuve (1.0.16), meta + 3 modeles + statistiques depassaient, et les statistiques
    // repartaient a chaque reveil (5 min). Passe ces durees (ms depuis le reveil) : plus de nouveau
    // modele (on rend les heures deja recues), puis plus de statistiques (envoyees au reveil suivant).
    const FORECAST_LATE = 15000;
    const STATS_LATE = 20000;
    // System.getTimer() au reveil
    var startAt = 0;
    // Resultat du reveil precedent, pas encore recu par le cadran (Background.getBackgroundData) :
    // le cadran ne recoit que le dernier resultat, et avant Connect IQ 3.2 c'est la seule memoire du
    // service d'un reveil a l'autre. Null : le cadran a tout recu.
    var queued = null;
    // Previsions en attente plus recentes que ca (s) : le cadran ne tourne pas, on ne retelecharge pas
    const QUEUE_FRESH = 14400;
    // Resultats en attente depuis plus longtemps (s) : le cadran ne tourne plus, on arrete les reveils.
    // Il les reprogramme a son prochain lancement ou a la sortie de veille (registerRefresh).
    const QUEUE_GIVE_UP = 172800;

    function initialize() {
        ServiceDelegate.initialize();
    }

    // Millisecondes depuis le reveil
    function elapsed() as Number {
        return System.getTimer() - startAt;
    }

    function onTemporalEvent() {
        startAt = System.getTimer();
        var q = Background.getBackgroundData();
        if (q instanceof Dictionary) { queued = q; }
        if (queued != null) {
            var since = (queued["qs"] != null) ? queued["qs"] : queued["at"];
            if (since != null && Time.now().value() - since > QUEUE_GIVE_UP) {
                Background.deleteTemporalEvent();
            }
        }
        if (queued != null && queued["at"] != null && Time.now().value() - queued["at"] < QUEUE_FRESH) {
            finish(queued);
            return;
        }
        begin();
    }

    // Requetes du reveil ; WingWorld.mc et WingLite.mc cherchent d'abord les spots du site (tileReq)
    function begin() as Void {
        if (spotMissing()) {
            finish({});
            return;
        }
        var lat = bgProp("curLat", "");
        var lon = bgProp("curLon", "");
        if (lat.equals("")) { lat = bgProp("lat", "47.36"); }
        if (lon.equals("")) { lon = bgProp("lon", "-1.51"); }
        lastLat = lat.toString();
        lastLon = lon.toString();

        // la meteo d'abord : les statistiques partent apres, quand le resultat est pret
        fetchMeta();
    }

    function fetchMeta() as Void {
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest("https://api.open-meteo.com/data/meteofrance_arome_france_hd/static/meta.json", null, options, method(:onMeta));
    }

    // Statistiques (Google Analytics, Measurement Protocol), en une seule requete, apres la meteo.
    //  - install        : premier envoi depuis cette montre (installation, ou premiere version avec statistiques)
    //  - version_update : version differente de celle du dernier envoi (previous_version)
    //  - spot_change    : spot different de celui du dernier envoi
    //  - daily_active   : une fois par jour
    //  - fetch_error    : requete meteo en echec (une fois par jour et par code), avec de quoi chercher
    //                     la cause : etape, modeles, heures deja recues, memoire, telephone connecte
    //                     ; sans connexion, gardee par le cadran et envoyee au retour (delay_h)
    // Chaque evenement porte dur_s : secondes ecoulees depuis le reveil (voir STATS_LATE).
    // Renvoie false si rien n'est a envoyer (deja fait, desactive ou pas de cle).
    // Etat des envois dans Storage et dans les proprietes (pingDay, pingVer, pingSpot), voir pingValue.
    function sendStats() as Boolean {
        var uid = System.getDeviceSettings().uniqueIdentifier;
        if (GA_ID.equals("") || bgProp("stats", true) == false || uid == null) {
            return false;
        }
        var day = (Time.now().value() + System.getClockTime().timeZoneOffset) / 86400;
        var qp = (queued != null) ? queued["ping"] : null;
        var lastDay = (qp != null) ? qp[0] : pingValue("pingDay", 0);
        var lastVer = (qp != null) ? qp[1] : pingValue("pingVer", "");
        var lastSpot = (qp != null) ? qp[2] : pingValue("pingSpot", "");
        var model = bgProp("model", "");
        if (model.equals("")) { model = System.getDeviceSettings().partNumber; }
        var spot = bgProp("curName", "").toString();     // nom du spot (« Mazerolles »)
        if (spot.equals("")) { spot = "aucun"; }

        var events = [];
        if (lastVer.equals("")) {
            events.add(statEvent("install", model, spot, day, null));
        } else if (!lastVer.equals(APP_VERSION)) {
            events.add(statEvent("version_update", model, spot, day, lastVer));
        }
        if (!lastSpot.equals("") && !spot.equals("") && !lastSpot.equals(spot)) {
            // previous_spot : le spot d'avant (qui l'a change se lit dans spot_src : choisi, suivi, auto)
            var sev = statEvent("spot_change", model, spot, day, null);
            var sevp = sev["params"] as Dictionary;
            sevp["previous_spot"] = lastSpot;
            events.add(sev);
        }
        if (day != lastDay) {
            events.add(statEvent("daily_active", model, spot, day, null));
        }
        var qe = (queued != null) ? queued["errPing"] : null;
        var errDay = (qe != null) ? qe[0] : pingValue("errDay", 0);
        var errCode = (qe != null) ? qe[1] : pingValue("errCode", 0);
        if (errInfo != null && !(errDay == day && errCode == errInfo["code"])) {
            var ev = statEvent("fetch_error", model, spot, day, null);
            var params = ev["params"] as Dictionary;
            var keys = errInfo.keys();
            for (var i = 0; i < keys.size(); i++) { params[keys[i]] = errInfo[keys[i]]; }
            events.add(ev);
            errPinged = [day, errInfo["code"]];
        }
        // erreur d'un reveil precedent qui n'a pas pu partir (pas de connexion) : delay_h = heures
        // entre l'erreur et cet envoi, soit la duree de la coupure vue par la montre
        var qd = (queued != null) ? queued["errPend"] : null;
        var pend = ((qd != null) ? qd : pingValue("errPend", "")).toString();
        if (!pend.equals("")) {
            var f = splitPend(pend);
            if (f.size() == ERR_KEYS.size() + 1) {
                var pev = statEvent("fetch_error", model, spot, day, null);
                var pp = pev["params"] as Dictionary;
                for (var j = 0; j < ERR_KEYS.size(); j++) { pp[ERR_KEYS[j]] = f[j + 1]; }
                var at = f[0].toNumber();
                pp["delay_h"] = (at != null) ? (Time.now().value() - at) / 3600 : -1;
                events.add(pev);
            }
            pendSent = true;
        }
        if (events.size() == 0) {
            return false;
        }
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN
        };
        // remonte au cadran ce qui a ete envoye (jour, version, spot) pour ne pas le renvoyer
        pinged = [(day != lastDay) ? day : lastDay, APP_VERSION, spot.equals("") ? lastSpot : spot];
        Communications.makeWebRequest("https://www.google-analytics.com/mp/collect?measurement_id=" + GA_ID
            + "&api_secret=" + GA_SECRET, { "client_id" => uid, "events" => events }, options, method(:onStat));
        return true;
    }

    function statEvent(name as String, model, spot as String, day as Number, previous) as Dictionary {
        var params = {
            "model" => model,
            "app_version" => APP_VERSION,
            "spot" => spot,
            "spot_src" => bgProp("spotSrc", ""),
            "session_id" => day.toString(),
            "dur_s" => elapsed() / 1000,
            "engagement_time_msec" => 1000
        };
        if (previous != null) { params["previous_version"] = previous; }
        var qs = (queued != null) ? queued["statCode"] : null;
        var sc = (qs != null) ? qs : pingValue("statCode", 0);
        if (sc != 0) { params["stat_code"] = sc; }
        // le cadran n'avait pas recu le resultat precedent (cadran arrete ?)
        if (queued != null) { params["queued"] = 1; }
        return { "name" => name, "params" => params };
    }

    // Le serveur a repondu : l'envoi est parti, meme si la montre n'a pas su lire la reponse (GA
    // repond 204 sans contenu ; fenix 5X en 1.0.18 : 23 envois en une matinee, code encore a confirmer)
    function answered(code as Number) as Boolean {
        return (code >= 200 && code < 300) || code == -400 || code == -401 || code == -402
            || code == -403 || code == -1002;
    }

    // Envoi parti : le cadran note ce qui est parti. Echec (pas de connexion) : rien n'est note,
    // tout repart au reveil suivant, et une erreur meteo est gardee par le cadran (errPend) pour
    // ne pas la perdre ; on garde la premiere, debut de la coupure. Un code hors 2xx est joint aux
    // envois suivants (stat_code). Puis on rend le resultat meteo.
    function onStat(code as Number, data as Dictionary or String or Null) as Void {
        result["statCode"] = (code >= 200 && code < 300) ? 0 : code;
        if (answered(code)) {
            if (pinged != null) { result["ping"] = pinged; }
            if (errPinged != null) { result["errPing"] = errPinged; }
            if (pendSent) { result["errPend"] = ""; }
        } else if (errPinged != null && !pendSent) {
            var s = Time.now().value().toString();
            for (var i = 0; i < ERR_KEYS.size(); i++) { s += "|" + errInfo[ERR_KEYS[i]]; }
            result["errPend"] = s;
        }
        keepState();
        exitWith(result);
    }

    // Depuis Connect IQ 3.2, le service note lui-meme ce qui est parti : quand le cadran n'est pas
    // actif, il ne recoit le resultat qu'a son prochain lancement, et tout repartait a chaque
    // reveil en attendant (1.0.17, Venu 4 : 19 envois de la meme erreur en une matinee).
    function keepState() as Void {
        if (!storageShared()) { return; }
        try {
            if (result.hasKey("ping")) {
                Application.Storage.setValue("pingDay", result["ping"][0]);
                Application.Storage.setValue("pingVer", result["ping"][1]);
                Application.Storage.setValue("pingSpot", result["ping"][2]);
            }
            if (result.hasKey("errPing")) {
                Application.Storage.setValue("errDay", result["errPing"][0]);
                Application.Storage.setValue("errCode", result["errPing"][1]);
            }
            if (result.hasKey("errPend")) {
                Application.Storage.setValue("errPend", result["errPend"]);
            }
            if (result.hasKey("statCode")) {
                Application.Storage.setValue("statCode", result["statCode"]);
            }
        } catch (e) {
        }
    }

    // « a|b|c » -> ["a", "b", "c"]
    function splitPend(s as String) as Array {
        var out = [];
        var i = s.find("|");
        while (i != null) {
            out.add(s.substring(0, i));
            s = s.substring(i + 1, s.length());
            i = s.find("|");
        }
        out.add(s);
        return out;
    }

    // Fin de la meteo : statistiques s'il y en a a envoyer, puis fin du service. Une erreur dans
    // les statistiques ne doit jamais bloquer la meteo (1.0.10 : propriete absente apres une mise
    // a jour depuis la 1.0.8, le service plantait avant la requete et le cadran restait sans donnees).
    function finish(res as Dictionary) as Void {
        if (res != queued) {
            // ce resultat remplace celui en attente : on garde ce que le cadran doit encore noter
            res["at"] = Time.now().value();
            if (queued != null) {
                // depuis quand le cadran ne recoit plus rien
                res["qs"] = (queued["qs"] != null) ? queued["qs"] : queued["at"];
                var keep = ["ping", "errPing", "errPend", "statCode"];
                for (var i = 0; i < keep.size(); i++) {
                    if (queued[keep[i]] != null) { res[keep[i]] = queued[keep[i]]; }
                }
            }
        }
        result = res;
        var sent = false;
        try {
            sent = (elapsed() < STATS_LATE) && sendStats();
        } catch (e) {
            pinged = null;
            errPinged = null;
            pendSent = false;
        }
        if (!sent) {
            exitWith(res);
        }
    }

    // Rend le resultat au cadran. Background.exit refuse les donnees trop grosses (environ 8 Ko,
    // emballage compris, parfois bien moins sur montre : fenix 6 Pro, 1.0.15) : on reessaie avec
    // une heure sur deux apres HOURLY heures (« h2 »), puis sans les previsions (erreur 1005)
    function exitWith(res as Dictionary) as Void {
        try {
            Background.exit(res);
            return;
        } catch (e instanceof Background.ExitDataSizeLimitException) {
        }
        if (res.hasKey("s") && !res.hasKey("h2")) {
            res["s"] = halve(res["s"] as String, HOURLY);
            res["h2"] = HOURLY;
            try {
                Background.exit(res);
                return;
            } catch (e instanceof Background.ExitDataSizeLimitException) {
            }
        }
        var small = { "err" => 1005 };
        var keys = ["ping", "errPing", "errPend", "statCode"];
        for (var i = 0; i < keys.size(); i++) {
            if (res.hasKey(keys[i])) { small[keys[i]] = res[keys[i]]; }
        }
        Background.exit(small);
    }

    // Garde les « from » premiers caracteres, puis un sur deux
    function halve(s as String, from as Number) as String {
        var c = s.toCharArray();
        if (c.size() <= from) { return s; }
        var out = c.slice(0, from);
        for (var i = from; i < c.size(); i += 2) { out.add(c[i]); }
        return StringUtil.charArrayToString(out);
    }

    // Metadonnees du modele : meme run que les donnees de la montre -> on s'arrete la ;
    // sinon (ou metadonnees indisponibles) on telecharge les previsions
    function onMeta(code as Number, data as Dictionary or String or Null) as Void {
        metaCode = code;
        if (code == 200 && data instanceof Dictionary) {
            var run = data["last_run_initialisation_time"];
            var avail = data["last_run_availability_time"];
            var iv = data["update_interval_seconds"];
            if (run != null && avail != null && iv != null) {
                runInfo = [run, avail - run, iv];
                var known = bgProp("runAt", 0);
                if (known == run) {
                    finish({ "same" => runInfo });
                    return;
                }
            }
        }
        fetchForecast();
    }

    // Une requete pour les trois modeles ; sur les montres ou le service n'a que 32 Ko (fenix 6,
    // vivoactive 3...), la reponse ne tient pas en memoire (-403) : une requete par modele,
    // enchainees dans le meme reveil, chacune ne remplissant que les heures encore vides.
    (:himem) const MODELS = ["meteofrance_arome_france_hd", "meteofrance_arpege_europe", "icon_seamless", "gfs_seamless"];
    (:himem) const SHORT = ["arome", "arpege", "icon", "gfs"];
    (:lomem) const MODELS = ["meteofrance_arome_france_hd", "meteofrance_arpege_europe", "icon_seamless"];
    (:lomem) const SHORT = ["arome", "arpege", "icon"];
    var groups = null;  // modeles de chaque requete
    var step = 0;       // requete en cours
    var t0 = 0;         // debut des donnees (minuit local, s)
    // Tableaux d'octets : 5 fois moins de memoire que des tableaux de nombres, pour les requetes suivantes.
    var outV = null;    // vitesses fusionnees (noeuds entiers + 1), 0 : heure encore vide
    var outD = null;    // directions sur DIR_HOURS heures (dizaines de degres + 1), 0 : absente

    // Exactement les heures utiles : depuis minuit (heure locale) jusqu'a MAX_HOURS
    function fetchForecast() as Void {
        if (groups == null) {
            groups = (System.getSystemStats().totalMemory < 48 * 1024) ? [[MODELS[0]], [MODELS[1]], [MODELS[2]]] : [MODELS];
        }
        var models = groups[step] as Array;
        var list = "";
        for (var k = 0; k < models.size(); k++) {
            list += (k > 0 ? "," : "") + models[k];
        }
        var now = Time.now().value();
        var tz = System.getClockTime().timeZoneOffset;
        var midnight = ((now + tz) / 86400) * 86400 - tz;
        var past = (now - midnight) / 3600;
        var params = {
            "latitude" => lastLat,
            "longitude" => lastLon,
            // les directions ne servent que sur DIR_HOURS heures : inutile de les redemander au-dela
            "hourly" => (outV != null && outV.indexOf(0) >= DIR_HOURS) ? "wind_speed_10m" : "wind_speed_10m,wind_direction_10m",
            "models" => list,
            "wind_speed_unit" => "kn",
            "past_hours" => past,
            "forecast_hours" => MAX_HOURS - past,
            "timeformat" => "unixtime",
            "timezone" => "GMT"
        };
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_URL_ENCODED },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest("https://api.open-meteo.com/v1/forecast", params, options, method(:onReceive));
    }

    // Erreurs : code Garmin/HTTP de la requete, ou 1001-1004 si la reponse est inexploitable.
    // Erreur sur une requete suivante : on garde les heures deja remplies.
    function onReceive(code as Number, data as Dictionary or String or Null) as Void {
        var err = 0;
        if (code != 200 || !(data instanceof Dictionary)) {
            err = code;
        } else {
            err = merge(data);
        }
        data = null;
        // 400 : le lieu est hors de la zone du modele demande (AROME hors de France et ses voisins),
        // on passe au suivant
        if (err == 400 && step + 1 < groups.size() && elapsed() < FORECAST_LATE) {
            step++;
            fetchForecast();
            return;
        }
        if (err != 0) { noteError(err); }
        if (err != 0 && step == 0) {
            finish({ "err" => err });
            return;
        }
        step++;
        if (err == 0 && step < groups.size() && outV.indexOf(0) >= 0 && elapsed() < FORECAST_LATE) {
            fetchForecast();
            return;
        }
        done();
    }

    // Erreur de requete : etat au moment de l'echec, pour fetch_error (memoire mesuree ici :
    // -403 = reponse trop grosse pour la memoire du service)
    function noteError(code as Number) as Void {
        var st = System.getSystemStats();
        var i = (step < groups.size()) ? step : groups.size() - 1;
        var models = groups[i] as Array;
        var names = "";
        for (var k = 0; k < models.size(); k++) {
            names += (k > 0 ? "," : "") + SHORT[MODELS.indexOf(models[k])];
        }
        var okAt = pingValue("okAt", 0);
        errInfo = {
            "code" => code,
            "step" => (i + 1).toString() + "/" + groups.size(),
            "models" => names,
            "hours" => (outV == null) ? 0 : (outV.indexOf(0) < 0 ? outV.size() : outV.indexOf(0)),
            "mem_free" => st.freeMemory,
            "mem_total" => st.totalMemory,
            "phone" => System.getDeviceSettings().phoneConnected ? 1 : 0,
            "meta" => metaCode,
            "age_h" => (okAt > 0) ? (Time.now().value() - okAt) / 3600 : -1
        };
    }

    // Remplit les heures encore vides avec les modeles de la reponse, dans l'ordre de priorite
    // (premier modele qui a une vitesse ; sa direction avec). Renvoie 0, ou 1001-1003.
    function merge(data as Dictionary) as Number {
        var hourly = data["hourly"];
        if (!(hourly instanceof Dictionary)) {
            return 1001;
        }
        var times = hourly["time"];
        if (times == null || times.size() == 0) {
            return 1002;
        }
        var start = times[0];
        if (outV == null) {
            // on garde les donnees depuis minuit (heure locale) pour le pic de la journee
            var now = Time.now().value();
            var tz = System.getClockTime().timeZoneOffset;
            var midnight = ((now + tz) / 86400) * 86400 - tz;
            var off = (midnight - start) / 3600;
            if (off < 0) { off = 0; }
            t0 = start + off * 3600;
            var total = times.size() - off;
            if (total > MAX_HOURS) { total = MAX_HOURS; }
            if (total < 0) { total = 0; }
            outV = new [total]b;
            outD = new [(total < DIR_HOURS) ? total : DIR_HOURS]b;
        }
        var models = groups[step] as Array;
        var found = false;
        for (var k = 0; k < models.size(); k++) {
            // cles sans suffixe (« wind_speed_10m ») quand un seul modele est demande, ou quand un seul
            // des modeles demandes couvre le lieu (ICON hors d'Europe)
            var suffix = (models.size() == 1 || hourly.hasKey("wind_speed_10m")) ? "" : "_" + models[k];
            var s = hourly["wind_speed_10m" + suffix];
            if (s == null) { continue; }
            found = true;
            var ds = hourly["wind_direction_10m" + suffix];
            for (var i = 0; i < outV.size(); i++) {
                var j = (t0 - start) / 3600 + i;
                if (outV[i] != 0 || j < 0 || j >= s.size() || s[j] == null) { continue; }
                // noeuds entiers, jusqu'a 93 nd ; direction d'ou vient le vent, par dizaines de degres
                var kn = (s[j].toFloat() + 0.5).toNumber();
                if (kn > 93) { kn = 93; }
                if (kn < 0) { kn = 0; }
                outV[i] = kn + 1;
                if (i < DIR_HOURS && ds != null && j < ds.size() && ds[j] != null) {
                    outD[i] = (ds[j].toNumber() + 5) / 10 % 36 + 1;
                }
            }
        }
        return found ? 0 : 1003;
    }

    // Resultat : heures remplies sans trou depuis minuit
    function done() as Void {
        var n = (outV == null) ? -1 : outV.indexOf(0);
        if (n < 0) { n = (outV == null) ? 0 : outV.size(); }
        if (n == 0) {
            noteError(1004);
            finish({ "err" => 1004 });
            return;
        }
        // previsions en texte, un caractere par heure (unpackWind dans le cadran) : un tableau de
        // nombres depassait parfois la limite de Background.exit. Coordonnees demandees : le cadran
        // ignore la reponse si le spot a change entre-temps
        var res = { "t0" => t0, "n" => n, "s" => packSpeeds(n), "dir" => packDirs(n), "f" => Time.now().value(), "lat" => lastLat, "lon" => lastLon };
        if (runInfo != null) { res["run"] = runInfo; }
        outV = null;
        outD = null;
        finish(res);
    }

    // Vitesses en noeuds entiers (le cadran les affiche ainsi) : « ! » = 0 nd, jusqu'a 93 nd
    function packSpeeds(n as Number) as String {
        var c = new [n];
        for (var i = 0; i < n; i++) {
            c[i] = (32 + outV[i]).toChar();
        }
        return StringUtil.charArrayToString(c);
    }

    // Directions par dizaines de degres sur DIR_HOURS heures, espace : inconnue
    function packDirs(n as Number) as String {
        var m = (n < DIR_HOURS) ? n : DIR_HOURS;
        var c = new [m];
        for (var i = 0; i < m; i++) {
            var d = outD[i];
            c[i] = (d == 0) ? ' ' : (32 + d).toChar();
        }
        return StringUtil.charArrayToString(c);
    }
}

// Propriete lue depuis le service : une propriete ajoutee par une mise a jour peut manquer
// (exception a la lecture) ; valeur par defaut si absente, nulle ou d'un autre type
(:background)
function bgProp(key as String, def) {
    var v = def;
    try {
        var p = Application.Properties.getValue(key);
        if (p != null) { v = p; }
    } catch (e) {
        return def;
    }
    if (def instanceof Lang.String) { return v.toString(); }
    if ((def instanceof Lang.Number) && !(v instanceof Lang.Number)) { return def; }
    if ((def instanceof Lang.Boolean) && !(v instanceof Lang.Boolean)) { return def; }
    return v;
}

// Etat des statistiques, ecrit par le cadran dans Storage et dans les proprietes (et par le service
// dans Storage depuis Connect IQ 3.2, voir keepState). Avant Connect IQ
// 3.2 (fenix 5/5S/5X, vivoactive 3...), Storage lu ici est une ancienne copie, pas vide : proprietes
// seulement (1.0.11-1.0.14 : statistiques renvoyees a chaque reveil). Sinon Storage, puis proprietes.
(:background)
function pingValue(key as String, def) {
    var v = null;
    if (storageShared()) {
        try {
            v = Application.Storage.getValue(key);
        } catch (e) {
            v = null;
        }
    }
    return (v != null) ? v : bgProp(key, def);
}

// Storage a jour dans le service d'arriere-plan (Connect IQ 3.2 et plus)
(:background)
function storageShared() as Boolean {
    var mv = System.getDeviceSettings().monkeyVersion;
    if (mv == null || mv.size() < 2) { return true; }
    return mv[0] > 3 || (mv[0] == 3 && mv[1] >= 2);
}
