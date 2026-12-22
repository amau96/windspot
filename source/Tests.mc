import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Test;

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

// Montres 32 Ko : la case du site arrive en texte, le cadran garde le spot le plus proche
(:test, :lomem)
function testCaseDuSite(logger as Test.Logger) as Boolean {
    var tile = "{\"s\":[[3041,\"Balerma\",36.699,-2.842,\"p\"],[3042,\"Almerimar\",36.700,-2.790,\"p\"]]}";
    var f = new WingFg();
    Application.Properties.setValue("tileReq", "36.701,-2.791");
    var data = f.tileToSpot({ "txt" => tile });
    Test.assertEqual((data["spot"] as Array)[0], 3042);
    // a plus de 150 km : aucun spot
    Application.Properties.setValue("tileReq", "45.000,2.000");
    data = f.tileToSpot({ "txt" => tile });
    Test.assert(!data.hasKey("spot"));
    Application.Properties.setValue("tileReq", "");
    return true;
}
