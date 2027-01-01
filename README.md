# Windspot, cadran Garmin de prévisions de vent

<img src="docs/img/windspot.png" width="240" alt="Cadran Windspot sur une montre Garmin Forerunner 970" align="right">

**Le vent de ton spot sur ta montre Garmin**, pour le kitesurf, le wingfoil et le windsurf.

- Vent de la journée heure par heure sur l'anneau, vent actuel avec sa direction, maximum du jour et courbe sur 5 jours.
- Vent moyen à 10 m, en nœuds : modèles AROME HD, ARPEGE et ICON combinés, via Open-Meteo.
- 3 901 spots, dont 490 en France : le plus proche est choisi automatiquement et te suit en voyage.
- Gratuit, 118 modèles compatibles : fēnix, Forerunner, Venu, vívoactive, epix, Instinct 3, Enduro, MARQ…

**[Installer depuis le Connect IQ Store](https://apps.garmin.com/fr-FR/apps/07953a53-9d49-4644-853b-a61e9815b791)** · [Site](https://amau96.github.io/windspot/) · [Confidentialité](https://amau96.github.io/windspot/privacy)

## In English

**Windspot is a free wind forecast watch face for Garmin watches**, made for kitesurfing, wing foiling and windsurfing.
It shows today's wind hour by hour on a 24-hour ring, the current wind with its direction, the day's maximum and a 5-day chart,
in knots, from the AROME HD, ARPEGE and ICON models via Open-Meteo. It covers 3,901 spots, 490 of them in France (the nearest
one is picked automatically), and 118 watch models. The text on the watch is in English, or French on watches set to French.

**[Get it on the Connect IQ Store](https://apps.garmin.com/en-US/apps/07953a53-9d49-4644-853b-a61e9815b791)** · [Website](https://amau96.github.io/windspot/en/)

Windspot est un projet indépendant, sans lien avec Garmin. / Independent project, not affiliated with Garmin.

---

# Documentation technique

## Affichage

- Anneau sur la lunette : aujourd'hui en 24 h (minuit en haut, 6 h a droite, midi en bas, 18 h a gauche),
  heures passees eteintes, trait blanc = heure actuelle (l'heure en cours est coupee au trait : la partie ecoulee passe tout de suite en style « passe »).
  Couleurs a 55 % de luminosite sur ecran AMOLED (`RING_LEVEL`), pleines sur ecran MIP (fenix 6).
- Mini soleil (lever) et mini lune (coucher) sur l'anneau, a l'heure exacte au spot courant (`drawSunMoon`, formules de `Sun.mc`). Réglage « Soleil et lune » du téléphone (`showSun`) pour les retirer.
- Fond : noir par défaut ; sur écran AMOLED, deux réglages du téléphone : « Halo » (`background` : aucun, bleu ou couleur du vent en cours, bleu si la prévision est périmée ; `drawHalo`) et « Dessin » (`figure` : aucun, kite ou wing ; formes de `resources/figures.xml`, générées par `tools/make_figures.py` depuis les dessins du site). Rien de tout cela en veille.
  Seulement sur les ecrans de plus de 240 px (pas sur les petits ecrans ni sur l'Instinct 3 Solar). Une icone qui tombe sur un repere
  (0, 6, 12, 18) ou sur le trait de l'heure actuelle est poussee vers l'interieur du cadran, sans changer son heure.
- Mode matin (avant l'heure réglée, 10 h par défaut) : heure, date, vent actuel et max de la journée sur une ligne (« 5 nd · max 8 nd à 15h », minuit à minuit),
  courbe sur 5 jours colorée par tranche, ligne pointillée au seuil de vent (12 nd par défaut), séparations de jours, curseur.
- Reste de la journée : heure en grand, date, vent actuel, anneau.
- Veille (always-on) : heure et anneau atténués, léger décalage anti marquage.
- Données anciennes : « MAJ 5h » en haut et vent en gris ; après 12 h sans prévision, le vent et la courbe
  laissent place à « Pas de prévision depuis 38 h · ouvre Garmin Connect sur ton tél. » (en jours au-delà de 48 h) et l'anneau passe en gris.

Seuils (nœuds) : moins de 8 bleu, 8 à 12 vert d'eau (léger), 12 à 16 vert, 16 à 20 jaune, 20 à 25 orange, plus de 25 rouge.
Le 12 suit le réglage « Seuil de vent » : bleu ciel jusqu'au seuil, couleurs habituelles à partir de lui.
Pour les changer : couleurs `COLORS`, `DIM_COLORS` (et `MIP_COLORS` pour les écrans 64 couleurs comme la fenix 6)
en haut de `source/WingFaceView.mc`,
et la fonction `band()`.

## Montres compatibles

118 modèles (liste dans `manifest-public.xml`) : écran rond, au moins 64 couleurs (sauf Instinct 3 Solar, noir et blanc),
API Connect IQ 3.1 ou plus. L'aspect s'adapte tout seul : polices vectorielles et couleurs atténuées sur les écrans AMOLED
récents (look 970), polices système et palette 64 couleurs sur les écrans MIP (look fenix 6).

Réglages du téléphone, selon la montre (voir `public.jungle`) :
- `settings/phone` : liste des spots français et champ « Numéro du spot » ;
- `settings/basic` : « Numéro du spot » seul, pour les montres limitées à 254 textes et l'Instinct 3 Solar (mémoire) ;
  le choix se fait aussi au menu de la montre ;
- `settings/lite` : 14 anciens modèles sans menu sur la montre, avec une liste réduite et le numéro (`docs/spots.md`).

L'Instinct 3 Solar n'a que 64 Ko pour le cadran : son menu propose seulement « Récents » et « Automatique ».

## Valeurs par défaut par montre

Les valeurs par défaut des réglages sont dans `props/`, choisies par montre dans `monkey.jungle` :
- `props/default/` : spot automatique (`spotId` 0), toutes les montres.

## Choix du spot

490 spots en France, numérotés (les spots de `REMOVED`, dans `build_tree.py`, gardent leur numéro) dans
`data/spots_tree.json`, générés par `python3 data/build_tree.py` à partir de `data/spots_clean.csv` (nettoyé par
`data/clean_spots.py`) et `data/spots_extra.csv`. Le script génère aussi `resources/jsonData/`, `source/SpotIndex.mc`
et `settings/` : ne pas les modifier à la main.

Les 3 411 spots hors de France (`data/spots_monde.csv`, généré par `tools/spots_monde.py`) sont sur le site, par petites
cases que la montre télécharge quand aucun spot français n'est à moins de 150 km, ou quand le plus proche
est à plus de 15 km (près d'une frontière) : elle garde alors le plus proche des deux (`askNear`).
Au même endroit, elle redemande au bout de 12 heures : des spots s'ajoutent au site.
Choisir un spot hors de France par son numéro ne marche pas sur les montres dont le service n'a que 32 Ko
(fenix 5 et 6, vivoactive 3...) : la saisie est ignorée, le spot en cours reste (`spotByNumber`).
Un numéro qui ne correspond à aucun spot remet le choix automatique (`releaseSpot`).

- Automatique (défaut) : le spot le plus proche de la dernière position connue (GPS ou météo Garmin),
  à moins de 150 km. Il suit la montre : revérifié une fois par heure au plus, il change si un autre spot est plus
  proche d'au moins 5 km. Un spot choisi ne bouge pas. Sans position, le cadran explique comment choisir. Voir `source/NearSpot.mc` et `autoSpot()`.
- Mise à jour depuis la 1.0.24 ou avant : Mazerolles (ancien défaut) est gardé si la montre en est à moins
  de 25 km ou s'il a été choisi au menu de la montre, sinon remplacé par le spot le plus proche.
- Sur la montre (API 3.2 et plus, Forerunner 970 compris) : maintenir UP > Windspot > Personnaliser :
  Récents, Automatique, Près de moi, Façade > Département > Secteur > Spot.
- « Ignorer ce spot » (même menu, en automatique) : le spot affiché sort du choix automatique et le suivant
  prend sa place ; « Réactiver les spots » les reprend tous. Un spot ignoré reste choisissable à la main. Pas sur
  l'Instinct 3 Solar ni les montres sans menu ; la liste reste sur la montre.
- Dernière ligne de ce menu : le numéro de version.
- Données (éditeur Garmin, montres récentes) : deux emplacements et la place de la date. Une donnée choisie deux
  fois ne s'affiche qu'une fois : l'autre emplacement reprend celle d'origine (batterie, pas ou date).
- Sur le téléphone : réglage « Spot » dans l'app Connect IQ (version Store/bêta uniquement).
- Le spot effectif est recopié dans les propriétés internes `curName/curLat/curLon`, lues par le service.

## Site

`docs/` est publié par GitHub Pages sur https://amau96.github.io/windspot/. L'accueil (français et anglais) et le sitemap
sont générés par `python3 data/build_site.py` (nombres de spots et de montres compris) : ne pas les modifier à la main.

## Réglages (app Connect IQ du téléphone)

- Spot (liste rangée par département, de 01 à 95, selon la montre) ou « Numéro du spot »
- Seuil de vent (`windMin`, 8 à 20 nd, 12 par défaut) : ligne pointillée de la courbe, début du vert, et colonnes pleines sur
  l'Instinct 3 Solar
- Soleil et lune sur l'anneau (`showSun`, activés par défaut)
- Statistiques anonymes (activées par défaut)

## Compiler et tester

SDK Connect IQ 9.3.1, clé développeur dans `~/Applications/developer_key`.

- `tools/check.sh [montre...]` : compile en parallèle, sans publier (sans argument : toutes les montres).
- `tools/test.sh [montre...]` : tests de `source/Tests.mc` au simulateur.
- Pour voir le cadran : compiler une montre puis `monkeydo`, ou F5 dans VS Code (extension Monkey C). Les prévisions
  arrivent après un événement d'arrière-plan (Simulation > Background Events).

Règles de travail sur le code : `CLAUDE.md`.
