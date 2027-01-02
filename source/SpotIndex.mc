// Genere par data/build_tree.py : ne pas modifier a la main.
import Toybox.Lang;
import Toybox.WatchUi;

// Liste des spots d'un departement (index n du fichier spots_index.json)
function spotGroupResource(n as Number) as ResourceId {
    var all = [
        Rez.JsonData.Spots0,
        Rez.JsonData.Spots1,
        Rez.JsonData.Spots2,
        Rez.JsonData.Spots3,
        Rez.JsonData.Spots4,
        Rez.JsonData.Spots5,
        Rez.JsonData.Spots6,
        Rez.JsonData.Spots7,
        Rez.JsonData.Spots8,
        Rez.JsonData.Spots9,
        Rez.JsonData.Spots10,
        Rez.JsonData.Spots11,
        Rez.JsonData.Spots12,
        Rez.JsonData.Spots13,
        Rez.JsonData.Spots14,
        Rez.JsonData.Spots15,
        Rez.JsonData.Spots16,
        Rez.JsonData.Spots17,
        Rez.JsonData.Spots18,
        Rez.JsonData.Spots19,
        Rez.JsonData.Spots20,
        Rez.JsonData.Spots21,
        Rez.JsonData.Spots22,
        Rez.JsonData.Spots23,
        Rez.JsonData.Spots24,
        Rez.JsonData.Spots25,
        Rez.JsonData.Spots26,
        Rez.JsonData.Spots27,
        Rez.JsonData.Spots28,
        Rez.JsonData.Spots29,
        Rez.JsonData.Spots30,
        Rez.JsonData.Spots31,
        Rez.JsonData.Spots32,
        Rez.JsonData.Spots33,
        Rez.JsonData.Spots34,
        Rez.JsonData.Spots35,
        Rez.JsonData.Spots36,
        Rez.JsonData.Spots37,
        Rez.JsonData.Spots38,
        Rez.JsonData.Spots39,
        Rez.JsonData.Spots40,
        Rez.JsonData.Spots41,
        Rez.JsonData.Spots42,
        Rez.JsonData.Spots43,
        Rez.JsonData.Spots44,
        Rez.JsonData.Spots45,
        Rez.JsonData.Spots46,
        Rez.JsonData.Spots47,
        Rez.JsonData.Spots48,
        Rez.JsonData.Spots49,
        Rez.JsonData.Spots50,
        Rez.JsonData.Spots51,
        Rez.JsonData.Spots52,
        Rez.JsonData.Spots53,
        Rez.JsonData.Spots54,
        Rez.JsonData.Spots55,
        Rez.JsonData.Spots56,
        Rez.JsonData.Spots57
    ];
    return all[n];
}

const SPOT_GROUP_COUNT = 58;
const SPOT_COUNT = 496;  // plus grand numero de spot (certains sont retires)
const SPOT_BOX = [41.368f, 51.082f, -4.766f, 9.55f];  // rectangle des spots : latitude min, max, longitude min, max
