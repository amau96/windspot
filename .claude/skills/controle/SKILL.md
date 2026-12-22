---
name: controle
description: Controle du matin de Windspot sur le terrain (plantages ERA, erreurs meteo fetch_error et evenements dans GA, dur_s, version en ligne). A utiliser quand l'utilisateur demande de regarder ce matin, s'il y a des erreurs, ou comment se comporte une version.
---

# Controle de Windspot

Lecture seule : aucune modification de code, rien a publier. Tout ce qui est independant part dans le meme message.

## 1. Dans le meme message

- ERA :
  ```bash
  era=$(ls -d ~/Library/Application\ Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-*/bin/era | tail -1); PATH=~/Applications/jdk-21.0.12.1+1/Contents/Home/bin:$PATH "$era" -a 07953a53-9d49-4644-853b-a61e9815b791
  ```
  `[]` veut dire aucun plantage. Sur `NumberFormatException` dans getServerFromConfigFile, voir la note `era-crash-reports` de la memoire.
- Version en ligne : navigateur integre sur `https://apps.garmin.com/apps/07953a53-9d49-4644-853b-a61e9815b791`, chercher `Version X.Y.Z` dans le texte par le DOM.
- GA : `tools/ga.py` (API Google Analytics, lecture seule, sans navigateur), 7 jours, hier inclus :
  ```bash
  python3 tools/ga.py controle; python3 tools/ga.py installs; python3 tools/ga.py spots
  ```

## 2. Lire GA

Aujourd'hui est exclu : GA a du retard le matin, et la veille peut encore bouger un peu. `--jours N` change la periode, `--aujourdhui` ajoute la journee en cours (incomplete).

- `controle` : utilisateurs actifs par jour, evenements par montre (lire surtout la veille ; `attente` = `queued`), repetitions (plus d'envois que d'utilisateurs = au moins une montre qui renvoie), erreurs meteo (code, modeles, retard, montre, version), durees de reveil (`dur_s`) de 10 s et plus.
- `installs` : installations par jour, montre et version, avec le spot au moment de l'installation.
- `spots` : spots par montre, et changements de spot. Jusqu'a la 1.0.24, Mazerolles etait le spot par defaut : y etre ne veut pas dire l'avoir choisi. Origine du spot (1.0.25) : auto, choisi, aucun, et suivi (1.0.26 : la montre a voyage, le spot a change tout seul).

Pour creuser un point precis (une montre, une date, un croisement que le script ne fait pas) : MCP `google-analytics`, outil `run_report`, propriete 559368289, dimensions `customEvent:model`, `customEvent:app_version`, `customEvent:spot`, etc. (liste : `python3 tools/ga.py champs`).

### Secours : Chrome

Seulement si le script et le MCP echouent, ou pour suivre une montre evenement par evenement. Claude in Chrome sur `https://analytics.google.com/analytics/web/?authuser=1#/analysis/a412329189p559368289` (`authuser=1` : le compte Google par defaut de Chrome n'a pas acces a GA). `get_page_text` echoue sur GA : utiliser `find`, `read_page` ou une capture.

- Exploration « Windspot - controle » : onglets « Événements par montre », « Erreurs météo », « Réveil », « Montres une par une ». **Ne jamais changer sa periode ni ses colonnes.** Ne pas toucher a « Windspot - erreurs et stats » (28 jours).
- Dans un onglet « User activity », ne jamais cliquer sur la corbeille en haut a droite : elle supprime les donnees de l'utilisateur dans GA.

Si GA n'a pu etre lu d'aucune facon, le dire clairement et donner l'erreur.

## 3. Interpreter

- Normal : un `daily_active` par montre et par jour, un seul `install` ou `version_update` a la mise a jour.
- Boucle : le meme evenement plusieurs fois par jour sur une montre. Verifier la colonne `utilisateurs` avant de conclure qu'il s'agit d'une seule montre.
- Une erreur qui revient avec un retard (`delay_h`) qui monte : elle est renvoyee sans etre effacee.
- Codes vus : -104 pas de telephone, -300 delai depasse, -5 requete annulee (Bluetooth), -403 memoire, 503 Open-Meteo en panne, 2000 plantage pendant la recherche du spot (temoin ; memoire libre avant, dans « modeles »).
- `dur_s` : seuils de 15 s (plus de nouveau modele) et 20 s (plus de statistiques), arret du systeme vers 30 s.
- Comparer aux notes de version de `windspot-distribution` dans la memoire : chaque version y dit quoi verifier. Distinguer ce que la derniere version corrige de ce qui reste sur les anciennes versions, que seule une mise a jour peut arreter.
- Ne jamais conclure qu'un correctif marche sans donnees d'une montre concernee par ce correctif.

## 4. Compte rendu

En francais, et dans cet ordre :

1. Une phrase de bilan : y a-t-il un probleme nouveau ?
2. Plantages (ERA).
3. Erreurs meteo (GA), avec le code et la montre.
4. `dur_s`.
5. Comportement de la derniere version, et si on peut deja conclure.
6. Nouvelles installations de la veille (montre, version) et changements de spot.
7. Tableau des boucles sur les anciennes versions : montre, version, envois.

Si un point demande une action, proposer le correctif et attendre le feu vert. Dire ce qui n'a pas pu etre lu.
