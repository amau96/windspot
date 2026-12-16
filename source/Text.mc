import Toybox.Lang;
import Toybox.System;

// Textes du cadran : francais sur une montre en francais, anglais sur toutes les autres.
var gFrench as Boolean? = null;

function isFrench() as Boolean {
    if (gFrench == null) {
        var ds = System.getDeviceSettings();
        gFrench = !(ds has :systemLanguage) || ds.systemLanguage == System.LANGUAGE_FRE;
    }
    return gFrench as Boolean;
}

function tr(fr as String, en as String) as String {
    return isFrench() ? fr : en;
}

// « 15h », ou « 3pm » en anglais sur une montre reglee sur 12 heures
function hourText(h as Number) as String {
    if (isFrench() || System.getDeviceSettings().is24Hour) { return h.toString() + "h"; }
    var d = h % 12;
    return (d == 0 ? 12 : d).toString() + ((h % 24) < 12 ? "am" : "pm");
}
