# Windspot

Cadran Garmin Connect IQ (Monkey C) qui affiche le vent d'un spot. SDK 9.3.0. Dépôt public :
aucune clé, aucune donnée personnelle dans les fichiers ni les commits.

Détails du fonctionnement : `README.md`.

## Où est quoi

| Fichier | Rôle |
|---|---|
| `source/WingFaceApp.mc` | démarrage, réglages, choix automatique du spot, réception des données (`WingFg`) |
| `source/WingFaceView.mc` | dessin ; `drawMono` pour l'Instinct 3 Solar |
| `source/WingService.mc` | service d'arrière-plan : météo Open-Meteo, statistiques GA |
| `source/WingWorld.mc`, `WingLite.mc` | spots hors de France (service 64 Ko / 32 Ko) |
| `source/NearSpot.mc`, `SpotMenu.mc` | position, spot le plus proche, menu sur la montre |
| `public.jungle`, `monkey.jungle` | réglages par montre ; toute modification se fait dans les deux |
| `docs/` | site GitHub Pages et cases de spots lues par les montres |

Générés, à ne pas modifier à la main : `resources/jsonData/`, `source/SpotIndex.mc`, `settings/` (listes),
`docs/index.html`, `docs/en/`, `source/BuildInfo.mc`. Les scripts sont dans `data/` et `tools/`.

## Mémoire : la contrainte principale

- Service d'arrière-plan : 32 Ko sur les anciennes montres. Y mettre le moins de code possible, le reste dans le cadran.
- Instinct 3 Solar : 64 Ko pour le cadran. Pas de grosse liste, pas de grosse table.
- Annotations des jungles : `mono`/`nomono` (Instinct 3 Solar), `himem`/`lomem`, `spotmenu`/`nospotmenu`, `cfg`/`nocfg`.
- Mesurer avant et après (`System.getSystemStats().freeMemory`) toute modification qui charge des données
  ou ajoute du code au service.
- Recherche d'un spot étranger : un échec s'ajoute à `spotSrc` (« > site -400 », « > case vide »), envoyé à GA au
  prochain envoi quotidien ; si le service ne répond pas du tout, rien n'est noté.

## Travailler sur le code

1. Lire le code concerné et ses appelants avant de modifier ; vérifier à quelles montres il s'applique.
2. Faire le plus petit changement qui règle la cause, dans le style du fichier. Commentaires en français.
3. Une nouvelle propriété se lit de façon protégée (absente juste après une mise à jour).
4. Un changement visible sur le cadran se propose d'abord, puis attend l'accord.
5. Un texte affiché existe en français et en anglais, et doit tenir sur chaque montre (`tools/textwidth.py`).
6. Mettre à jour `README.md` quand le fonctionnement change.
7. Enrichir ce fichier sans attendre qu'on le demande, dès qu'on apprend une chose utile pour la suite (règle,
   piège, commande, contrainte d'une montre) : une ligne courte, au bon endroit, en corrigeant ce qui est
   périmé plutôt qu'en ajoutant à côté. Jamais de donnée personnelle ni de clé. Dire ce qui a été ajouté.

## Vérifier

- Compiler les montres touchées : `tools/check.sh instinct3solar45mm fr970`
- Lancer les tests après tout changement du choix du spot, des listes ou du menu : `tools/test.sh`
  (`source/Tests.mc` ; `FakeFg` simule la position). Ils ne couvrent ni le réseau, ni l'aspect du dessin
  (seulement qu'il ne plante pas), ni la mémoire en conditions réelles.
- Toutes les montres (avant une publication, pas pour un essai) : `tools/check.sh`
- Essayer au simulateur la montre concernée, sur tout le parcours : démarrage sans données, avec position,
  avec prévisions, menu. Une compilation réussie ne prouve pas que ça marche.
- Les essais (position forcée, mesures, `println`) se font sur une copie hors du dépôt,
  avec `python3 tools/make_buildinfo.py --no-stats` pour ne rien envoyer à GA.
- Simulateur : tuer `monkeydo` ne vide pas la montre simulée ; redémarrer le simulateur pour repartir de zéro.
  Le premier réveil d'arrière-plan d'un programme jamais lancé (nouveau nom de `.prg`) part tout seul ; les suivants
  se déclenchent à la main (Simulation > Background Events).
- Dire ce qui n'a pas été testé.
- Simulateur : lire les `println` avec `script -q journal.log monkeydo ...` (une simple redirection les perd quand
  monkeydo est coupé).

- Dans `source/Tests.mc`, toute fonction `(:test)` hors classe est lancée comme un test : une aide va en
  `static` dans une classe `(:test)`.
- Plantage pendant la recherche du spot : `fetch_error` code 2000 dans GA, mémoire libre avant la recherche dans
  `models` (témoin `crumb`, `noteCrash`).
- En test (`--unit-test`), la montre simulée a 8 Mo : mesurer la mémoire dans l'app lancée normalement.

## Publier et surveiller

- Publication : skill `publier`. Commit et publication seulement sur demande.
- Messages de commit en français sans accents, `Windspot X.Y.Z : ...` pour une version.
- Terrain : skill `controle` (plantages ERA, statistiques GA).
