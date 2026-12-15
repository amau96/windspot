# Windspot, cadran Garmin de prévisions de vent

<img src="docs/img/windspot.png" width="240" alt="Cadran Windspot sur une montre Garmin Forerunner 970" align="right">

**Le vent de ton spot sur ta montre Garmin**, pour le kitesurf, le wingfoil et le windsurf.

- Vent de la journée heure par heure sur l'anneau, vent actuel avec sa direction, maximum du jour et courbe sur 5 jours.
- Vent moyen à 10 m, en nœuds : modèles AROME HD, ARPEGE et ICON combinés, via Open-Meteo.
- 441 spots en France : le plus proche est choisi automatiquement et te suit en voyage.
- Gratuit, 118 modèles compatibles : fēnix, Forerunner, Venu, vívoactive, epix, Instinct 3, Enduro, MARQ…

**[Installer depuis le Connect IQ Store](https://apps.garmin.com/fr-FR/apps/07953a53-9d49-4644-853b-a61e9815b791)** · [Site](https://amau96.github.io/windspot/) · [Confidentialité](https://amau96.github.io/windspot/privacy)

## In English

**Windspot is a free wind forecast watch face for Garmin watches**, made for kitesurfing, wing foiling and windsurfing in France.
It shows today's wind hour by hour on a 24-hour ring, the current wind with its direction, the day's maximum and a 5-day chart,
in knots, from the AROME HD, ARPEGE and ICON models via Open-Meteo. It covers 441 spots in France (the nearest one is picked
automatically) and 118 watch models. The text on the watch is in French.

**[Get it on the Connect IQ Store](https://apps.garmin.com/en-US/apps/07953a53-9d49-4644-853b-a61e9815b791)** · [Website](https://amau96.github.io/windspot/en/)

Windspot est un projet indépendant, sans lien avec Garmin. / Independent project, not affiliated with Garmin.

---

# Documentation technique

## Affichage

- Anneau sur la lunette : aujourd'hui en 24 h (minuit en haut, 6 h a droite, midi en bas, 18 h a gauche),
  heures passees eteintes, trait blanc = heure actuelle (l'heure en cours est coupee au trait : la partie ecoulee passe tout de suite en style « passe »).
  Couleurs a 55 % de luminosite sur ecran AMOLED (`RING_LEVEL`), pleines sur ecran MIP (fenix 6).
- Mini soleil (lever) et mini lune (coucher) sur l'anneau, a l'heure exacte au spot courant (`drawSunMoon`, formules de `Sun.mc`).
  Seulement sur les ecrans de plus de 240 px (pas sur les petits ecrans ni sur l'Instinct 3 Solar). Une icone qui tombe sur un repere
  (0, 6, 12, 18) ou sur le trait de l'heure actuelle est poussee vers l'interieur du cadran, sans changer son heure.
- Mode matin (avant l'heure réglée, 10 h par défaut) : heure, date, vent actuel et max de la journée sur une ligne (« 5 nd · max 8 nd à 15h », minuit à minuit),
  courbe sur 5 jours colorée par tranche, ligne pointillée à 12 nd, séparations de jours, curseur.
- Reste de la journée : heure en grand, date, vent actuel, anneau.
- Veille (always-on) : heure et anneau atténués, léger décalage anti marquage.
- Données anciennes : « MAJ 5h » en haut et vent en gris ; après 12 h sans prévision, le vent et la courbe
  laissent place à « Pas de prévision depuis 38 h · ouvre Garmin Connect sur ton tél. » (en jours au-delà de 48 h) et l'anneau passe en gris.

Seuils (nœuds) : moins de 8 bleu, 8 à 12 vert d'eau (léger), 12 à 16 vert, 16 à 20 jaune, 20 à 25 orange, plus de 25 rouge.
Pour les changer : couleurs `COLORS`, `DIM_COLORS` (et `MIP_COLORS` pour les écrans 64 couleurs comme la fenix 6)
en haut de `source/WingFaceView.mc`,
et la fonction `band()`.

## Montres compatibles

118 modèles (liste dans `data/devices.txt`) : écran rond, au moins 64 couleurs (sauf Instinct 3 Solar, noir et blanc), API Connect IQ 3.1 ou plus.
L'aspect s'adapte tout seul : polices vectorielles et couleurs atténuées sur les écrans AMOLED récents (look 970),
polices système et palette 64 couleurs sur les écrans MIP (look fenix 6).
Les montres en API 3.x sont limitées à 254 textes (47) : pas de liste complète dans les réglages du téléphone.
33 utilisent le menu sur la montre (`settings/basic`) ; 14 anciens modèles n'ont pas ce menu et reçoivent
une liste réduite et un champ « Numéro du spot » (`settings/lite`, numéros dans `docs/spots.md`).

## Valeurs par défaut par montre

Les valeurs par défaut des réglages sont dans `props/`, choisies par montre dans `monkey.jungle` :
- `props/default/` : spot automatique (`spotId` 0), toutes les montres.

## Choix du spot

482 spots (France), numérotés de 1 à 483 (les spots de `REMOVED`, dans `build_tree.py`, gardent leur numéro) dans `data/spots_tree.json`, générés par `python3 data/build_tree.py`
à partir de `data/spots_clean.csv` (nettoyé par `data/clean_spots.py`) et `data/spots_extra.csv`.
Le script génère aussi `resources/jsonData/`, `source/SpotIndex.mc` et `settings/` : ne pas les modifier à la main.

- Automatique (défaut) : le spot le plus proche de la dernière position connue (GPS ou météo Garmin),
  à moins de 150 km. Il suit la montre : revérifié une fois par heure au plus, il change si le plus proche est
  à plus de 50 km du spot actuel. Un spot choisi ne bouge pas. Sans position, le cadran explique comment choisir. Voir `source/NearSpot.mc` et `autoSpot()`.
- Mise à jour depuis la 1.0.24 ou avant : Mazerolles (ancien défaut) est gardé si la montre en est à moins
  de 25 km ou s'il a été choisi au menu de la montre, sinon remplacé par le spot le plus proche.
- Sur la montre (API 3.2 et plus, Forerunner 970 compris) : maintenir UP > Windspot > Personnaliser :
  Récents, Automatique, Près de moi, Façade > Département > Secteur > Spot.
- Sur le téléphone : réglage « Spot » dans l'app Connect IQ (version Store/bêta uniquement).
- Le spot effectif est recopié dans les propriétés internes `curName/curLat/curLon`, lues par le service.

## Site

`docs/` est publié par GitHub Pages sur https://amau96.github.io/windspot/. L'accueil (français et anglais) et le sitemap
sont générés par `python3 data/build_site.py` (nombres de spots et de montres compris) : ne pas les modifier à la main.

## Réglages (app Garmin Connect, sans recompiler)

- Nom du spot (affiché sous la courbe, défaut : Mazerolles)
- Latitude et longitude du spot (défaut : plaine de Mazerolles, 47.46 / -1.46, approximatif)
- Rafraîchissement : 15, 30, 60 minutes ou 2 heures (défaut : 1 heure)
- Mode matin jusqu'à l'heure (24 = toujours en mode matin)
- Mode test : fausses données de vent, sans réseau

## Compiler et tester

1. VS Code, extension Monkey C, SDK Connect IQ et fichiers du Forerunner 970 installés.
2. Cmd+Maj+P, "Monkey C: Generate a Developer Key" (une seule fois).
3. Ouvrir le dossier `wing-face` dans VS Code.
4. Activer le mode test : dans `props/default/properties.xml`, mettre `testMode` à `true`
   pour voir le rendu sans réseau (ou le changer dans les réglages du simulateur).
5. F5 (Run Without Debugging), cible Forerunner 970.
6. Simulateur, menu Simulation, "Background Events" / "Trigger Background Time Event" pour déclencher
   l'appel API à la main (libellé variable selon la version).
7. Version finale : Cmd+Maj+P, "Monkey C: Build for Device", puis copier le `.prg` dans `GARMIN/Apps`.

## Points à vérifier au premier lancement

- `manifest.xml` : l'identifiant du produit est `fr970`. Si la compilation signale un produit inconnu,
  prendre l'identifiant exact dans le SDK Manager ou la liste proposée par l'extension.
- `minApiLevel` est à 5.0.0. Si le SDK refuse, le monter selon ton niveau d'API.
- Permission `Background` : si elle est refusée à la compilation, la retirer du manifest.
- Icône de lancement : 80 x 80 px, le compilateur peut demander une autre taille pour le 970 (simple avertissement).
- Positions et polices du cadran : réglées sans simulateur, à ajuster après le premier rendu.
- Clés JSON d'Open-Meteo (`wind_speed_10m_<modèle>`) : à contrôler avec cette URL dans le navigateur :
  https://api.open-meteo.com/v1/forecast?latitude=47.46&longitude=-1.46&hourly=wind_speed_10m&models=meteofrance_arome_france_hd,meteofrance_arpege_europe,icon_seamless,gfs_seamless&wind_speed_unit=kn&forecast_days=6&past_days=1&timeformat=unixtime&timezone=GMT
- Mémoire du service d'arrière-plan : la réponse (4 modèles, 144 heures) est volumineuse. Si le service plante
  sur la montre, réduire `forecast_days`, retirer `past_days` ou réduire le nombre de modèles dans `source/WingService.mc`.
- Les premières données arrivent après le premier événement d'arrière-plan (au plus l'intervalle choisi).
