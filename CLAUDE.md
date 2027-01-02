# Windspot

Cadran Garmin Connect IQ (Monkey C) qui affiche le vent d'un spot. SDK 9.3.1. Dépôt public :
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
| `source/Text.mc` | textes français / anglais (`tr`) |
| `source/Info.mc`, `InfoCfg.mc`, `Sun.mc` | ligne d'infos (sans / avec complications), lever et coucher du soleil |
| `public.jungle`, `monkey.jungle` | réglages par montre ; toute modification se fait dans les deux |
| `docs/` | site GitHub Pages et cases de spots lues par les montres |

Générés, à ne pas modifier à la main : `resources/jsonData/`, `source/SpotIndex.mc`, `settings/` (listes),
`docs/index.html`, `docs/en/`, `docs/llms.txt`, `docs/sitemap.xml`, `docs/spots.md`, `docs/spots/`,
`data/spots_tree.*`, `data/spot_numbers.json`, `source/BuildInfo.mc`. Les scripts sont dans `data/` et `tools/`.

## Ajouter des spots

- Lieux où l'on navigue (plage, mise à l'eau, lac), pas des clubs ni des écoles ; position vérifiée sur une carte.
- Pas d'ajout sans une source qui cite le windsurf, la wing ou le kite à cet endroit (un grand lac seul ne suffit pas).
- Hors de France : une ligne en bas de `data/spots_monde.csv` (numéro suivant, jamais réutilisé ; refus à moins de
  300 m d'un autre), puis `python3 tools/spots_monde.py build docs` et `python3 data/build_site.py`, et les nombres
  du `README.md`. Le push suffit : les montres les lisent sur le site, sans nouvelle version.
- Un numéro de spot est enregistré par les montres : ne jamais supprimer une ligne de `spots_clean.csv` (retrait
  par `REMOVED` dans `build_tree.py`).
- En France : `data/spots_extra.csv`, puis `python3 data/build_tree.py` et `python3 data/build_site.py`. Les listes
  sont dans l'app : il faut publier une version.
- Choix automatique : à plus de 15 km du spot français trouvé (`ASK_KM`), la montre demande aussi ceux du site et garde le
  plus proche (`askNear`) ; tester une frontière après tout changement de ce choix.
- Spots ignorés (menu) : le service ne les connaît pas, le cadran les retire (`nearestIn`, `skipIgnored`) ; tout nouveau
  choix automatique doit les exclure.

## Mémoire : la contrainte principale

- Service d'arrière-plan : 32 Ko sur les anciennes montres. Y mettre le moins de code possible, le reste dans le cadran.
- Instinct 3 Solar : 64 Ko pour le cadran. Pas de grosse liste, pas de grosse table.
- Nouvelle montre avec complications (API 4.2 et plus) : ajouter sa ligne `nocfg;...` dans les deux jungles, sinon
  l'éditeur Garmin propose des données que le cadran ignore.
- Éditeur Garmin (Données) : à son ouverture, il peut mettre la batterie partout (vu sur 970, pas au simulateur),
  sans doute dans les emplacements jamais choisis. Le cadran les remplit au démarrage, répare trois batteries (`fillSlots`) et remplace un
  doublon par la donnée d'origine (`secondInfo`, `thirdInfo`).
- Fenix 5 : 254 textes au plus à la compilation, 253 pris (la liste des spots du téléphone en fait 242). Un texte
  propre aux AMOLED va dans `settings/amoled/` ; sinon la compilation échoue (`Rez.Strings`).
- Nouvelle montre AMOLED : ajouter `;settings/amoled` à son `resourcePath` dans les deux jungles (réglage « Fond »).
- Des points dessinés un par un en fond prennent 81 % du temps permis (Watchdog) ; le halo seulement quelques %.
- Kite et wing du fond : modifier `tools/make_figures.py` puis le lancer (`resources/figures.xml`) ; dessin en `himem`
  seulement (toutes les AMOLED le sont).
- Annotations des jungles : `mono`/`nomono` (Instinct 3 Solar), `himem`/`lomem`, `spotmenu`/`nospotmenu`, `cfg`/`nocfg`.
- Mesurer avant et après (`System.getSystemStats().freeMemory`) toute modification qui charge des données
  ou ajoute du code au service.
- Recherche d'un spot étranger : un échec s'ajoute à `spotSrc` (« > site -400 », « > case vide »), envoyé à GA au
  prochain envoi quotidien ; si le service ne répond pas du tout, rien n'est noté.

## Service d'arrière-plan : pièges déjà rencontrés

Ils ne se voient pas au simulateur.

- Hors de France, `install` part avec « aucun » : le service envoie au réveil qui trouve le spot, avant que le cadran
  l'ait enregistré ; un réveil de rattrapage (`spotAEnvoyer`) envoie le `spot_change` 5 min après (1.1.0).
- Avant Connect IQ 3.2 (fenix 5, vivoactive 3...), le service ne voit pas `Storage` à jour : un état qu'il doit
  relire passe par `saveState` (Storage et propriétés).
- `Background.exit` refuse au-delà d'environ 8 Ko : les prévisions passent en texte compact.
- Le système arrête le service vers 30 s : plus de nouveau modèle après 15 s, plus de statistiques après 20 s.
- Le cadran peut ne pas recevoir un résultat : le service le relit (`Background.getBackgroundData`).
- Google Analytics répond sans contenu : les codes -400 à -403 et -1002 valent « envoyé », sinon envois en boucle.
  `first_open` et `app_update` sont des noms d'événements réservés.
- Demander le `responseType` que le serveur annonce (cases du site : JSON). En texte (1.0.38 à 1.0.41), les petites
  montres ne recevaient sans doute rien : cause probable, à confirmer sur montre.
- Une erreur dans les statistiques ne doit jamais bloquer la météo : météo d'abord.
- Une requête se lance dans `begin()`, jamais dans `onTemporalEvent` : c'est lui qui rend un résultat en attente et
  arrête les réveils quand le cadran ne tourne plus.
- Sur 32 Ko, `setTileReq` ignore une demande par numéro (« #3001 ») : tester `spotByNumber()` avant de compter
  sur la réponse (1.0.38 à 1.0.41 : le spot étranger ne suivait plus la montre après une semaine).

## Travailler sur le code

1. Lire le code concerné et ses appelants avant de modifier ; vérifier à quelles montres il s'applique.
2. Faire le plus petit changement qui règle la cause, dans le style du fichier. Commentaires en français.
3. Une nouvelle propriété se lit de façon protégée (absente juste après une mise à jour).
4. Un changement visible sur le cadran se propose d'abord, puis attend l'accord.
5. Un texte affiché existe en français et en anglais, et doit tenir sur chaque montre (`tools/textwidth.py`).
6. Mettre à jour `README.md` quand le fonctionnement change, et `docs/privacy.md` quand une donnée envoyée (GA,
   site, Open-Meteo) ou le moment de l'envoi change.
7. Enrichir ce fichier sans attendre qu'on le demande, dès qu'on apprend une chose utile pour la suite (règle,
   piège, commande, contrainte d'une montre) : une ligne courte, au bon endroit, en corrigeant ce qui est
   périmé plutôt qu'en ajoutant à côté. Jamais de donnée personnelle ni de clé. Dire ce qui a été ajouté.

## Vérifier

- Compiler les montres touchées : `tools/check.sh instinct3solar45mm fr970`
- VM Linux (ARM, 1 processeur, 2 Go) : `JOBS=2 tools/check.sh ...` ; SDK et clé de compilation dans `~/connectiq`, montres
  dans `~/.Garmin/ConnectIQ/Devices` (`connect-iq-sdk-manager`). Pas de simulateur ni de `tools/test.sh` ; publier depuis le Mac.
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
- Simulateur : il accepte une réponse dont le `Content-Type` ne correspond pas au `responseType` demandé ; de vraies
  montres la refusent (-400). Vérifier l'en-tête du serveur avec `curl -I`.
- Simulateur : fenêtre vide ou journal vide = il est bloqué ; le fermer et le relancer avant de conclure.
- Simulateur : lire les `println` avec `script -q journal.log monkeydo ...` (une simple redirection les perd quand
  monkeydo est coupé). Sans terminal (Claude en arrière-plan), ce journal reste vide : lancer `monkeydo` depuis
  Python avec `pty.fork`.
- Simulateur : la montre garde spot et `Storage` d'un essai à l'autre, même avec un nouvel identifiant d'app : la
  copie d'essai les efface au démarrage. Position forcée : remplacer `lastPosition()` dans `WingFg.position`.
- Mémoire du service en 1.0.50 (fenix6xpro, trois prévisions reçues) : 9 408 octets libres au réveil, 4 784 au plus bas
  (avant la 2e prévision) ; avant l'allègement, 8 120 et 3 496.
- Taille du code du service sans simulateur : `monkeyc -r --build-stats 0` (« Background »). `-O` n'y change rien
  (déjà au maximum) et les constantes nombres ne coûtent rien ; un tableau en `const` de classe reste en mémoire tout
  le réveil : le créer dans la fonction qui s'en sert.
- Fuseaux à la demi-heure (Inde, Adélaïde) : les prévisions commencent à 0 h 30, ne pas les comparer à minuit ni à
  la minute de la montre.
- Dire ce qui n'a pas été testé.

- Dans `source/Tests.mc`, toute fonction `(:test)` hors classe est lancée comme un test : une aide va en
  `static` dans une classe `(:test)`.
- Plantage pendant la recherche du spot : `fetch_error` code 2000 dans GA, mémoire libre avant la recherche dans
  `models` (témoin `crumb`, `noteCrash`).
- Mise à jour installée : l'ancien cadran continue de tourner en mémoire pendant que le service est déjà le nouveau.
  Ses `loadResource` lisent alors le nouveau fichier et peuvent rendre autre chose qu'une liste (fr970, 27/12/2026).
  Trace ERA incohérente juste après une version : ERA traduit les adresses avec la nouvelle version ; les relire
  dans le `.prg.debug.xml` de la version précédente.
- En test (`--unit-test`), la montre simulée a 8 Mo : mesurer la mémoire dans l'app lancée normalement.

## Publier et surveiller

- Publication : skill `publier`. Commit et publication seulement sur demande.
- Le `.iq` public (11,7 Mo) dépasse les 10 Mo d'envoi depuis Chrome : le fichier se choisit à la main dans la page.
- Messages de commit en français sans accents, `Windspot X.Y.Z : ...` pour une version.
- Terrain : skill `controle` (plantages ERA, statistiques GA).
