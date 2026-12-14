# Contrat commun : vies, screamer, audio, interface (28/11/2026)

**Chiffres** : `src/shared/Reglages.luau` (vies, durées, volumes, tremblements, messages). Les chiffres du monstre restent dans `server/Monstre/Reglages.luau`. Les sous-agents ne modifient pas `Reglages.luau` : ils demandent une valeur à l'orchestrateur.
**Sons** : `src/shared/Sons.luau`, une clé par son, `nil` tant que le son n'est pas uploadé (le code ne joue rien et écrit un `warn`).

**Ce qui existe déjà et ne change pas de nom**
- Attributs du monstre `workspace.MonstreRodin` écrits par le serveur : `Etat` (attente, patrouille, soupcon, enquete, alerte, poursuite, recherche, attaque), `Allure` (repos, marche, course), `CibleId`, `Present`, `Regard`. « En chasse » = `Etat` vaut alerte, poursuite ou attaque.
- Attributs du joueur (Player) écrits par `Vies.server` : `Vies` (nombre, la seule source pour le HUD, remplace l'événement ViesChangees), `Invulnerable` (booléen).
- Attribut du joueur `Cle` (écrit par `Cle.server` seulement) : vrai quand il porte la clé de la porte d'entrée.
- La clé posée porte le tag `CleManoir` (posé par `Cle.server`) : `client/EffetCle` y ajoute les effets dorés.
- Taches : attributs `Total` et `Restantes` sur `workspace.Taches`.
- Attributs de `workspace` écrits par le serveur (14/12/2026) : `CinematiqueFin` (`GetServerTimeNow()` de fin de la cinématique de la clé, posé par `Cle.server` ; MonstreIA est figé jusque-là, personne ne peut être attrapé) et `PositionPorte` (Vector3 de la porte d'entrée, posé par `Vies.server`, visé par la flèche `client/Interface/FlecheGuide`) ; `PorteOuverte` (vrai pendant l'ouverture de la porte d'entrée, `Vies.server` ; le client joue `PORTE_SERRURE`). `PositionDerniereTache` (Vector3, posé par `Taches/AideDerniereTache` quand une seule tache reste depuis DELAI_AIDE_TACHE s en Normal et Difficile ; flèche d'aide du client).
- `ReplicatedStorage.MonstreContact` (BindableEvent, serveur) : MonstreIA -> Vies.

- Attributs du joueur `EnJeu` (vrai après le lobby) et `DebutPartie` (`GetServerTimeNow()` du départ), écrits par `Partie.server` ; `Vies.server` remet `DebutPartie` à chaque relance ; rejoindre une partie en cours donne le `DebutPartie` de l'équipe. Un groupe qui entre dans un manoir vide le retrouve sale. Tant que `EnJeu` n'est pas vrai : le monstre ignore le joueur, qui ne peut ni ramasser ni nettoyer.

- Attribut du joueur `DansLeManoir` (écrit par `LobbyZones.server`) : vrai après le décompte d'un cercle de la cour. `CommencerPartie` n'est accepté qu'ensuite.

- Mode de difficulté : attribut `Mode` de `workspace` (Facile, Normal, Difficile ; absent = Facile), écrit par `LobbyZones.server` à l'arrivée du groupe dans son serveur réservé (un serveur par groupe, données de téléportation `partie`, `mode`, `chef`, `membres`). Réglages : `src/shared/Modes.luau`. Attributs du premier joueur d'un cercle : `ChoixJoueurs` (taille du groupe, 1 à 4), `ChoixMode` ; `Depart` pendant la téléportation. À l'arrivée chaque membre reçoit `ChefGroupe` (UserId du créateur) : au classement, un groupe est inscrit une fois, au nom du créateur.

- `ServerStorage.TempsVictoire` (BindableEvent, serveur : userId, mode, secondes) : Vies -> Classement.server, qui tient les OrderedDataStore `Temps_<mode>` (suffixe `_Studio` en Studio) et remplit `Workspace.Lobby.Tableaux`.

**RemoteEvent client -> serveur** : `ReplicatedStorage.CommencerPartie` (aucun argument), envoyé par le lobby, sans effet après la première fois. `ReplicatedStorage.ChoisirMode` (nom du mode) et `ChoisirJoueurs` (1 à 4), acceptés seulement du premier joueur d'un cercle (le mode : manoir vide).

**RemoteEvents serveur -> client** : `ReplicatedStorage.Evenements`, créés par `server/Evenements.luau`. Aucun n'est écouté côté serveur.
| Nom | Envoyé à | Arguments | Quand |
|---|---|---|---|
| MonstreVuJoueur | le joueur vu | aucun | une fois au début d'une poursuite (entrée en `alerte`) |
| JoueurAttrape | le joueur pris | viesRestantes | au contact, s'il n'est pas invulnérable |
| CriLointain | tous les autres joueurs | clé du son (CRI_DETECTION ou CRI_ATTRAPAGE) | quand le monstre repère ou attrape quelqu'un d'autre |
| Respawn | ce joueur | aucun | fin de l'écran noir : il a été téléporté et reprend la main |
| PartieTerminee | ce joueur | aucun | après le screamer quand il n'a plus de vie |
| CleApparue | chaque joueur `EnJeu` | position de la clé (Vector3, vérifiée côté client) | la clé vient d'apparaître : cinématique `client/EffetCle` |
| Victoire | chaque joueur `EnJeu` (victoire d'équipe) | durée de la partie (s), nom du mode, vies restantes | toutes les taches propres et un joueur ouvre `PorteEntree` (invite « Ouvrir la porte ») avec l'outil `CleManoir` EN MAIN ; écran jusqu'à `ChoixFin` ou DELAI_CHOIX_FIN, puis relance (`Respawn`) |
| MonstreApparu | chaque joueur `EnJeu` | position de la tête (Vector3), regard (Vector3) | premier balai ramassé : le monstre apparaît dans sa chambre ; cinématique `client/CinematiqueMonstre` ; `CinematiqueFin` le fige DUREE_CINEMATIQUE_MONSTRE s |
| PorteRefusee | le joueur qui a essayé | message (texte) | porte essayée sans la clé (« La porte est fermée à clé. ») ou clé pas en main (« Il te faut la clé en main. ») |
| ChoixFin (client -> serveur) | — | « Rejouer » ou « Quitter » | accepté seulement d'un joueur sur l'écran de victoire ; Quitter = retour au lobby (TeleportAsync vers un serveur public), dans Studio = Rejouer |

**Chronologie d'une prise (t = envoi de JoueurAttrape)** : le serveur fige le joueur et met `Invulnerable` = true. De t à t + DUREE_SCREAMER : screamer. Ensuite, écran noir avec message. À + DELAI_TELEPORTATION dans le noir : PivotTo au `workspace.SpawnLocation`. À t + DUREE_SCREAMER + DUREE_ECRAN_NOIR : le joueur reprend la main, envoi de `Respawn`, fondu de sortie, `Invulnerable` reste vrai encore INVINCIBILITE_APRES_RETOUR. Pas de mort du Humanoid : le joueur garde ses outils et la progression.
**0 vie** : `PartieTerminee` à la place de l'écran noir, écran de fin DUREE_GAME_OVER, puis relance : 3 vies, plus de clé, spawn, `Respawn`. Les taches ne sont remises à zéro (`ServerStorage.ReinitialiserTaches`, BindableEvent écouté par Taches.server) que si aucun autre joueur n'est `EnJeu`, ou après une victoire.
**MonstreIA** ignore (ni vue, ni contact) un joueur dont l'attribut `Invulnerable` est vrai.

**Propriété des fichiers** (un seul auteur par fichier)
- A2 : `server/Vies.server.luau`, `server/Taches/Taches.server.luau` (remise à zéro), `server/MonstreIA.server.luau` + `server/Monstre/Perception.luau` (ignorer Invulnerable). En phase B, B2 reprend MonstreIA.
- A4 : `client/Interface/*` (API : `EcranNoir.afficher(message, vies)`, `EcranNoir.masquer(fondu)`, `EcranFin.afficher()`, `EcranFin.masquer(fondu)`). B1 : `client/Audio/*` sauf `Lecteur.luau`, branchement des sons de nettoyage. B2 : `client/SonsMonstre.client.luau`, `client/RetourMonstre.client.luau`, MonstreIA (envoi de MonstreVuJoueur). B3 : `client/Screamer/*` (dont le cri d'attrapage).
- Orchestrateur : `shared/Reglages.luau`, `shared/Sons.luau`, `server/Evenements.luau`, `client/Audio/Lecteur.luau` (création des sons, `nil` + warn si l'ID est vide), ce fichier.
