import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;

// Spots hors de France pour les montres ou le service n'a que 32 Ko (voir WingWorld.mc pour les autres).
// Le moins de code possible dans le service (28,5 Ko) : il telecharge la case du site
// (spots/v1/<y>/<x>.json) et la renvoie au cadran, qui choisit le spot (WingFg.tileToSpot).
// Reponse demandee en JSON, comme le site l'annonce : demandee en texte (1.0.38 a 1.0.41), elle passait au
// simulateur mais de vraies montres peuvent la refuser (-400).
// Un reveil ne fait que ca : la meteo du spot vient au reveil suivant, 5 minutes plus tard.
// La meteo d'un spot etranger est celle de tout spot : une requete par modele (AROME, ARPEGE, ICON),
// ICON couvrant le monde ; hors de leur zone, AROME et ARPEGE ne rendent rien (erreur 400, deja geree).
(:background, :lomem)
class WingLiteService extends WingService {
    function begin() as Void {
        var req = bgProp("tileReq", "");
        if (req.equals("")) {
            WingService.begin();
            return;
        }
        var i = req.find(",");
        Communications.makeWebRequest("https://amau96.github.io/windspot/spots/v1/"
            + Math.floor(req.substring(0, i).toFloat() * 2).toNumber() + "/"
            + Math.floor(req.substring(i + 1, req.length()).toFloat() * 2).toNumber() + ".json", null, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:onTile));
    }

    // la case est renvoyee telle quelle : le cadran (WingFg.tileToSpot) choisit le spot, hors du service
    function onTile(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data instanceof Dictionary && data["s"] instanceof Array) {
            finish({ "cells" => data["s"] });
        } else if (code == 404 || code == -400) {
            // pas de fichier pour cette case : 404, ou la page d'erreur du site que la montre ne sait pas lire
            finish({ "tile" => [] });
        } else {
            finish({ "err" => code });
        }
    }
}
