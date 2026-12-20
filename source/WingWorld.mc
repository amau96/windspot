import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

// Spots hors de France : ils sont sur le site (tools/spots_monde.py). Exclu des montres ou le
// service n'a que 32 Ko (avec ce code, la meteo francaise n'y tient plus en memoire, -403) : elles
// ont WingLite.mc.
(:background, :himem)
class WingWorldService extends WingService {
    // modeles du spot : « » AROME, ARPEGE, ICON ; « p » ARPEGE, ICON (hors zone AROME) ;
    // « c » ARPEGE, GFS (Canaries) ; « g » GFS (hors d'Europe)
    var mdl = "";
    var found = null;   // [numero, nom, lat, lon, modele], remonte au cadran
    var near = null;    // spots de la case, pour le menu « Pres de moi »

    function initialize() {
        WingService.initialize();
    }

    // tileReq, pose par le cadran : « lat,lon » pour les spots de la case, « #1149 » pour un numero
    function onTemporalEvent() {
        var req = bgProp("tileReq", "");
        if (req.equals("")) {
            mdl = bgProp("curModel", "");
            WingService.onTemporalEvent();
            return;
        }
        startAt = System.getTimer();
        var q = Background.getBackgroundData();
        if (q instanceof Dictionary) { queued = q; }
        var path;
        var i = req.find(",");
        if (i == null) {
            path = "id/" + req.substring(1, req.length());
        } else {
            path = Math.floor(req.substring(0, i).toFloat() * 2).toNumber() + "/"
                + Math.floor(req.substring(i + 1, req.length()).toFloat() * 2).toNumber();
        }
        Communications.makeWebRequest("https://amau96.github.io/windspot/spots/v1/" + path + ".json", null, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:onSpots));
    }

    function onSpots(code as Number, data as Dictionary or String or Null) as Void {
        // pas de fichier pour cette case : 404, ou la page d'erreur du site que la montre ne sait pas lire
        if (code == 404 || code == -400 || code == -402 || code == -403) {
            finish({ "tile" => [] });
            return;
        }
        if (code != 200 || !(data instanceof Dictionary) || !(data["s"] instanceof Array)) {
            finish({ "err" => code });
            return;
        }
        near = data["s"];
        found = nearestOf(bgProp("tileReq", ""));
        if (found == null) {
            finish({ "tile" => [] });
            return;
        }
        lastLat = found[2].format("%.3f");
        lastLon = found[3].format("%.3f");
        mdl = found[4];
        fetchMeta();
    }

    function nearestOf(req as String) as Array? {
        var i = req.find(",");
        if (i == null) { return near.size() > 0 ? near[0] : null; }
        var lat = req.substring(0, i).toFloat();
        var lon = req.substring(i + 1, req.length()).toFloat();
        var k = Math.cos(lat * Math.PI / 180.0);
        var best = null;
        var bd = 1.83;      // 150 km, en degres, au carre
        for (var n = 0; n < near.size(); n++) {
            var y = near[n][2] - lat;
            var x = (near[n][3] - lon) * k;
            if (x * x + y * y < bd) {
                bd = x * x + y * y;
                best = near[n];
            }
        }
        return best;
    }

    // les metadonnees sont celles d'AROME, et d'un spot deja suivi
    function fetchMeta() as Void {
        if (mdl.equals("") && found == null) {
            WingService.fetchMeta();
        } else {
            fetchForecast();
        }
    }

    function fetchForecast() as Void {
        if (groups == null) {
            groups = [mdl.equals("g") ? [MODELS[3]]
                : (mdl.equals("c") ? [MODELS[1], MODELS[3]] : MODELS.slice(mdl.equals("p") ? 1 : 0, 3))];
        }
        WingService.fetchForecast();
    }

    function finish(res as Dictionary) as Void {
        if (found != null) {
            res["spot"] = found;
            res["near"] = near;
        }
        WingService.finish(res);
    }
}
