---
name: lobby-roblox
description: >
  Construire un lobby Roblox comme celui du manoir : zone d'attente à part, cercles avec décompte,
  choix du nombre de joueurs et du mode par le créateur, mur transparent quand le groupe est complet,
  un serveur réservé par groupe (TeleportService), arrivée dans la partie, tableaux des meilleurs
  temps. À utiliser pour créer ou modifier un lobby, un matchmaking par zones, des serveurs de partie
  ou l'interface de la cour. Pas pour les écrans en cours de partie (`roblox-ui`) ni pour les
  RemoteEvent en général (`roblox-networking`).
---

<!--
	Rôle    : skill Claude Code, la logique de lobby mise au point sur le jeu d'horreur (jeux/01-horreur)
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
-->

# Lobby : zones d'attente et un serveur par groupe

## Avant de commencer
- Lire le coffre : `00-Accueil.md`, `01-Conception/Etat-du-jeu.md`, `06-Styles-valides/DA-Manoir.md` et
  `Interface-Manoir.md` (regarder les images). Pour un autre jeu, sa propre direction artistique.
- Référence qui marche, à relire et réutiliser avant d'écrire (dans `jeux/01-horreur/`) :

| Fichier | Rôle |
|---|---|
| `src/server/LobbyZones.server.luau` | cercles, créateur, mur, départ, arrivée |
| `src/client/Interface/SelecteurGroupe.client.luau` | panneau « combien de joueurs, quel mode » |
| `src/server/Classement.server.luau` | meilleurs temps (OrderedDataStore) |
| `src/shared/Modes.luau`, `Reglages.luau` | modes, `LOBBY_MAX_JOUEURS`, `LOBBY_DELAI` |
| `outils-studio/ConstruireLobby.luau`, `ConstruireTableaux.luau` | décor de la cour, tableaux |

## Principe
Une seule place, deux sortes de serveurs :
- **public** : seulement la cour. Les joueurs apparaissent dans une zone à part, jamais dans une partie.
- **réservé** : un par groupe, avec son monde, ses tâches et son monstre. Les parties sont simultanées.

## Règles de jeu retenues (les changer seulement si Romain le demande)
- Le **premier entré** dans un cercle est le créateur : lui seul choisit la taille (1 à 4) et le mode.
- Son nom s'affiche sur le cercle (« Groupe de … ») et c'est lui qui figure au classement pour le groupe.
- Départ 15 s après la première entrée.
- Cercle complet : mur transparent, personne n'entre ni ne sort jusqu'au départ.

## Le serveur décide de tout
1. Le serveur regarde lui-même qui est dans chaque cercle (position, vivant), toutes les 0,25 s. Pas de `Touched`.
2. Le client envoie seulement une intention (`ChoisirJoueurs`, `ChoisirMode`). Le serveur vérifie que
   c'est le créateur et que la valeur est permise (entier dans les bornes, mode existant).
3. Le serveur répond par des attributs du Player ; le bouton ne s'allume que sur sa réponse.
4. Les temps du classement partent d'un `BindableEvent` serveur, jamais d'un RemoteEvent.

## Départ et arrivée
```lua
-- départ (serveur public) : un identifiant neuf = un serveur neuf
local options = Instance.new("TeleportOptions")
options.ReservedServerId = HttpService:GenerateGUID(false)
options:SetTeleportData({ partie = true, mode = mode, chef = ids[1], membres = ids })
local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, membres, options)

-- arrivée (serveur réservé)
local donnees = joueur:GetJoinData().TeleportData -- à valider champ par champ
-- dans le jeu publié, serveur réservé :
local reserve = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
```
- Marquer le joueur pendant la téléportation (`Depart`) pour qu'aucun cercle ne le reprenne ; l'enlever
  sur échec du `pcall` **et** sur `TeleportInitFailed`.
- Les données de téléportation sont lisibles par le client : rien de secret, pas d'argent ni d'objets.
- Un serveur privé payant a un propriétaire : il doit garder la cour.
- `ReserveServer` / `ReserveServerAsync` sont dépréciés : utiliser `ReservedServerId`.

## Interface
- Panneau et boutons de la DA (`ElementsInterface.IMAGES`), jamais le style Roblox par défaut.
- `Activated` (souris, tactile, manette), `UIScale` pour les petits écrans, choix actif marqué par une
  coche et pas seulement par la couleur.
- Panneau flottant au-dessus du cercle : créateur, « n / max joueurs – mode », état du décompte.
- Tableaux dans la cour : un par mode ; rang, nom, photo (`rbxthumb://type=AvatarHeadShot&…`), temps.

## Pièges déjà rencontrés
| Piège | Parade |
|---|---|
| Un mur de 14 studs s'escalade en sautant contre | 24 studs, et le serveur ramène les membres dedans |
| Le mur tombe quand un membre passe le bord | marge de tolérance pour les membres tant que le mur est levé |
| Le cercle suivant hérite de la taille et du mode | les remettre par défaut quand le cercle se vide ou part |
| Les bruits ou actions depuis la cour atteignent la partie | exiger `EnJeu` côté serveur |
| Arrivant en cours de partie = temps record | il prend le chrono de l'équipe |
| DataStore refusé en Studio | repli en mémoire, et le dire sur le tableau |
| Test de téléportation sur l'ancien code | **enregistrer la place avant** : le serveur d'arrivée charge la version enregistrée |
| Test à plusieurs fenêtres : `Cannot Teleport in the current Studio context` | dans `TeleportInitFailed`, en Studio seulement, lancer la partie dans le serveur de test |

## Tester
1. Solo : entrer dans un cercle, choisir par un vrai clic, attendre le départ ; à l'arrivée, lire côté
   **Client** `DansLeManoir`, `ChefGroupe`, `workspace.Mode`. Le datamodel serveur d'arrivée n'a pas
   répondu aux outils MCP lors de nos essais : passer par le client et la console.
2. À plusieurs (cercles, mur, intrus) : `StudioTestService:ExecuteMultiplayerTestAsync(4, …)` avec des
   scripts temporaires, attendre au moins 12 s que les clients chargent, puis les détruire.
3. Courir et sauter contre le mur avec le vrai personnage ; capture d'écran du mur et du panneau.
4. Jeu publié (non vérifié à ce jour) : groupe de 2 et plus, sauvegarde des temps entre deux lancements.

Ensuite : mettre à jour le coffre (`Etat-du-jeu`, `Problemes-rencontres`) et `JOURNAL.md`.
