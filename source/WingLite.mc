import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

// Spots hors de France pour les montres ou le service n'a que 32 Ko (voir WingWorld.mc pour les autres).
// Le moins de code possible dans le service (28,5 Ko) : il telecharge la case du site
// (spots/v1/<y>/<x>.json) comme du texte et la renvoie au cadran, qui choisit le spot (WingFg.tileToSpot).
// Un reveil ne fait que ca : la meteo du spot vient au reveil suivant, 5 minutes plus tard.
// La meteo d'un spot etranger est celle de tout spot : une requete par modele (AROME, ARPEGE, ICON),
// ICON couvrant le monde ; hors de leur zone, AROME et ARPEGE ne rendent rien (erreur 400, deja geree).
(:background, :lomem)
class WingLiteService extends WingService {
    function onTemporalEvent() {
        var req = bgProp("tileReq", "");
        if (req.equals("")) {
            WingService.onTemporalEvent();
            return;
        }
        startAt = System.getTimer();
        var q = Background.getBackgroundData();
        if (q instanceof Dictionary) { queued = q; }
        var i = req.find(",");
        Communications.makeWebRequest("https://amau96.github.io/windspot/spots/v1/"
            + Math.floor(req.substring(0, i).toFloat() * 2).toNumber() + "/"
            + Math.floor(req.substring(i + 1, req.length()).toFloat() * 2).toNumber() + ".json", null, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN
        }, method(:onTile));
    }

    // la case est renvoyee telle quelle : le cadran (WingFg.tileToSpot) choisit le spot, hors du service
    function onTile(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 404) {
            finish({ "tile" => [] });
        } else if (code == 200 && data instanceof String) {
            finish({ "txt" => data });
        } else {
            finish({ "err" => code });
        }
    }
}
