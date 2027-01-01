---
title: Windspot – Confidentialité / Privacy
---

# Windspot – Confidentialité

*Dernière mise à jour : 1er janvier 2027*

Windspot est un cadran Garmin de prévisions de vent. Il ne collecte **aucune donnée personnelle** : ni nom, ni adresse e-mail, ni position précise, ni donnée de santé ou d'activité.

## Position

Pour proposer le spot le plus proche, le cadran lit la **dernière position connue de la montre** (GPS ou météo Garmin). Elle est comparée à la liste des spots **sur la montre** ; Quand un spot est trouvé, seul ce spot est utilisé, comme décrit ci-dessous : il peut indiquer la région où se trouvait la montre. **Si aucun spot n'est assez près, ou si le spot trouvé est à plus de 40 km**, une position approximative, à environ 10 km près, est jointe aux statistiques anonymes, pour savoir où ajouter des spots. La position précise n'est jamais envoyée. En réglage « Automatique », cette vérification est refaite au plus une fois par heure : le spot change si la montre s'est éloignée. Choisir un spot dans la liste arrête ce suivi.

**Hors de France**, ou quand le spot français le plus proche est à plus de 15 km, la liste des spots est aussi lue sur ce site : le cadran y télécharge le fichier des spots de sa zone (une case d'environ 50 km). Le site, hébergé par GitHub Pages, reçoit donc cette zone et l'adresse IP de la connexion, comme pour toute page web.

## Prévisions météo

Pour afficher les prévisions, le cadran envoie à [Open-Meteo](https://open-meteo.com) les **coordonnées du spot choisi** (celles du spot, pas la position de l'utilisateur). La requête passe par le téléphone via l'application Garmin Connect.

## Statistiques anonymes

Une fois par jour, ainsi qu'à l'installation, lors d'une mise à jour et lors d'un changement de spot, si le réglage **« Statistiques anonymes »** est activé (il l'est par défaut et peut être désactivé dans les réglages du cadran), le cadran envoie à Google Analytics (quand le premier spot arrive juste après l'installation, il est envoyé quelques minutes plus tard) :

- un identifiant anonyme fourni par Garmin, propre à l'application sur cette montre (il ne permet pas d'identifier la personne) ;
- le modèle de montre ;
- la version de l'application (et la précédente lors d'une mise à jour) ;
- le seuil de vent choisi au téléphone, et si le soleil et la lune ont été retirés de l'anneau, et le halo (bleu ou couleur du vent) et le dessin (kite ou wing) choisis pour le fond ;
- le nom du spot, et s'il a été choisi à la main (et comment : « Près de moi », récents, liste de la montre, numéro ou réglage du téléphone), automatiquement, ou changé automatiquement après un déplacement ;
- si aucun spot n'a été trouvé, la raison : pas de position connue, ou la distance du spot le plus proche par grande tranche (150 à 300 km, 300 à 1000 km, plus de 1000 km), avec dans ce dernier cas la position de la montre arrondie à 0,1 degré (environ 10 km). La même position approximative est jointe quand le spot choisi automatiquement est à plus de 40 km (tranches 40 à 100 km et 100 à 150 km). Quand la position météo de la montre diffère de plus de 50 km de son dernier point GPS et n'est pas retenue, elle est jointe aussi, arrondie de la même façon. Après un changement automatique de plus de 1000 km, le nom du spot quitté et la source de la position sont ajoutés.

Ces données servent uniquement à savoir combien de montres utilisent Windspot et à améliorer l'application. Elles ne sont ni vendues ni partagées, et sont conservées selon la durée de conservation de Google Analytics (2 mois pour les données détaillées).

## Ce site web

Ce site utilise Google Analytics pour compter ses visites. Des cookies peuvent être déposés dès ton arrivée. Google reçoit l'adresse IP de la connexion, le type d'appareil et les pages vues.

La page « carte du monde » charge en plus ses fonds de carte chez OpenStreetMap et la bibliothèque Leaflet chez unpkg, qui reçoivent l'adresse IP de la connexion.

## Contact

amau96@gmail.com

---

# Windspot – Privacy

*Last updated: January 1, 2027*

Windspot is a Garmin wind forecast watch face. It collects **no personal data**: no name, no email address, no precise location, no health or activity data.

## Location

To suggest the nearest spot, the watch face reads the **watch's last known location** (GPS or Garmin weather). It is compared with the list of spots **on the watch**; When a spot is found, only that spot is used, as described below: it may hint at the region where the watch was. **If no spot is close enough, or if the spot found is more than 40 km away**, an approximate location, to within about 10 km, is added to the anonymous statistics, to know where to add spots. The precise location is never sent. With the "Automatique" setting, this check is repeated at most once an hour: the spot changes if the watch has moved far away. Choosing a spot in the list stops this.

**Outside France**, or when the nearest French spot is more than 15 km away, the spot list is also read from this website: the watch face downloads the spot file for its area (a cell about 50 km wide). The website, hosted by GitHub Pages, therefore receives that area and the connection's IP address, as for any web page.

## Weather forecasts

To show forecasts, the watch face sends the **coordinates of the selected spot** (the spot, not the user's location) to [Open-Meteo](https://open-meteo.com), through the phone and the Garmin Connect app.

## Anonymous statistics

Once a day, as well as on install, on update and when the spot is changed, if the **"Statistiques anonymes"** setting is on (on by default, it can be turned off in the watch face settings), the watch face sends to Google Analytics (when the first spot arrives just after install, it is sent a few minutes later):

- an anonymous identifier provided by Garmin, specific to the app on this watch (it does not identify the person);
- the watch model;
- the app version (and the previous one on update);
- the wind threshold set on the phone, and whether the sun and moon were removed from the ring, and the halo (blue or wind color) and drawing (kite or wing) selected for the background;
- the name of the spot, and whether it was chosen manually (and how: "Near me", recent spots, watch list, spot number or phone setting), automatically, or changed automatically after the watch moved;
- if no spot was found, the reason: no known location, or the distance to the nearest spot in broad ranges (150 to 300 km, 300 to 1000 km, over 1000 km), along with the watch's location rounded to 0.1 degree (about 10 km). The same approximate location is added when the automatically chosen spot is more than 40 km away (ranges 40 to 100 km and 100 to 150 km). When the location from the watch's weather differs by more than 50 km from its last GPS point and is not used, it is added too, rounded the same way. After an automatic change of more than 1000 km, the name of the previous spot and the source of the location are added.

This data is only used to know how many watches use Windspot and to improve the app. It is neither sold nor shared, and is kept according to Google Analytics data retention (2 months for detailed data).

## This website

This website uses Google Analytics to count its visits. Cookies may be set as soon as you arrive. Google receives the connection's IP address, your device type and the pages viewed.

The "world map" page also loads its map tiles from OpenStreetMap and the Leaflet library from unpkg, which receive the connection's IP address.

## Contact

amau96@gmail.com
