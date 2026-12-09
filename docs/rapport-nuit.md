# Rapport de nuit : jeu d'horreur du manoir (2026-12-10)

## À faire en premier dans Studio
1. **Redémarrer Studio** (message « Assistant plugin version changed »).
2. **Regarder la cour en jouant** : je n'ai pas pu la voir. Mes captures de la vue 3D sortaient en gris uni (les menus, eux, s'affichaient). La logique est testée, pas l'apparence : sol, grilles, lanternes, brume, panneaux, colonne de lumière de la clé.
3. **Écouter** le carillon de la clé, le vent et les craquements (volumes jamais entendus).
4. Relire le choix « victoire d'équipe » ci-dessous.

La place a été enregistrée, pas publiée. Rien n'a été poussé sur GitHub.

## Ce qui a été testé
| Quoi | Comment | Résultat |
|---|---|---|
| Cour : entrer, sortir, décompte 15 s, téléportation | solo, personnage déplacé par script | OK |
| 4 joueurs : deux cercles à « 2 / 4 », départ des deux groupes | `StudioTestService`, 4 clients | OK |
| 4 joueurs : un joueur à 0 vie, puis victoire à la porte | idem (ménage et clé posés par script) | OK après correction |
| Écran titre, Commencer, tutoriel, Passer | vrais clics | OK |
| Balai ramassé (touche E), le monstre apparaît | vraie touche | OK |
| Une tache nettoyée au clic maintenu (10 → 9) | vrai clic | OK |
| Prise par le monstre ×3 : vies, retour au hall, balai gardé, remise à neuf à 0 vie | joueur posé sur le monstre | OK |
| Reset du personnage en partie | script | retour au hall, balai gardé |
| Clé, effet doré, porte, écran de victoire avec le temps | solo (ménage forcé) | OK |
| Sons d'ambiance chargés ; monstre à 14 au lieu de 10 avec la clé | script | OK |

## Bugs corrigés (un commit chacun)
- Le monstre entendait les joueurs encore dans la cour ou le tutoriel.
- À plusieurs, un joueur à 0 vie ou victorieux remettait les taches à zéro pour tout le monde.

**Choix de jeu à valider :** quand un joueur atteint la porte avec la clé, **toute l'équipe en jeu gagne**. Un joueur à 0 vie récupère 3 vies et continue, le ménage reste fait tant qu'un équipier joue. En solo, rien ne change. Pour revenir en arrière : annuler le commit `fix(horreur): à plusieurs, victoire d'équipe…`.

## Petits ajouts faits
- Vent et craquements d'ambiance (sons déjà uploadés, jamais joués jusqu'ici).
- Le monstre rôde plus vite quand quelqu'un tient la clé (`VITESSE_PATROUILLE_CLE`). La poursuite ne change pas.

## Ce qui reste cassé ou non vérifié
- `ServerScriptService.Script` (dans la place, pas dans le dépôt) : erreurs « Porte / Lampe is not a valid member » à chaque lancement. Je ne l'ai pas supprimé.
- `rbxassetid://203785492` : « Asset type does not match requested type » (antérieur, origine non cherchée).
- Faire un reset en pleine poursuite renvoie au hall **sans perdre de vie**.
- Tous les groupes partagent le même manoir : un second groupe arrive dans une partie déjà commencée.
- L'aspirateur payant n'est pas vendable : `idGamePass = 0`.
- Non testés : téléphone et manette, un 5e joueur dans un cercle (seule l'auto-vérification du code), victoire pendant qu'un équipier est en screamer, messages d'erreur côté clients pendant le test à 4, le message « La porte est fermée à clé » (jamais vu à l'écran).

## Comparaison avec ce qui marche ailleurs
- **DOORS** : couloirs à découvrir en mourant, objets, entités variées, modificateurs après une victoire, succès affichés ([liste des jeux Roblox](https://en.wikipedia.org/wiki/List_of_Roblox_games)). Résurrections payantes, environ 40 Robux à l'unité, une seule par partie ([wiki DOORS](https://doorsgame.wiki/wiki/Revive)).
- **99 Nights in the Forest** et **Forsaken** : la coopération ou l'affrontement entre joueurs fait la tension ([classement](https://bloxlarper.com/roblox-horror-games), source non officielle).
- **Notre jeu** a déjà un bon cœur (nettoyer fait du bruit, le monstre écoute). Il lui manque surtout une raison de revenir : rien n'est sauvegardé, un seul manoir, un seul monstre.
- **Roblox recommande** un tutoriel court, un moment de joie après la première boucle et des objectifs visibles ([rétention](https://create.roblox.com/docs/production/analytics/retention), [accueil des nouveaux](https://create.roblox.com/docs/production/game-design/onboarding)).

## Idées classées (non implémentées)
| Rang | Idée | Impact | Difficulté | Source |
|---|---|---|---|---|
| 1 | Remplir le questionnaire de contenu avant de publier (jumpscares = « horrifying ») ; sans note, le jeu est bloqué | Obligatoire | Faible | [Content ratings](https://create.roblox.com/docs/production/promotion/content-ratings) |
| 2 | Petite récompense à la 1re tache nettoyée (son, message) | Fort | Faible | [Rétention](https://create.roblox.com/docs/production/analytics/retention) |
| 3 | Mesurer l'entonnoir : cour, tutoriel, balai, 1re tache, clé, victoire | Fort | Faible | [Onboarding](https://create.roblox.com/docs/production/game-design/onboarding), [Analytics](https://create.roblox.com/docs/production/analytics) |
| 4 | Dire à l'équipe « X a la clé » | Moyen | Faible | observation du test à 4 |
| 5 | Un reset en partie coûte une vie | Moyen | Faible | observation |
| 6 | Sauvegarder le meilleur temps, classement | Fort | Moyenne | [Rétention](https://create.roblox.com/docs/production/analytics/retention) |
| 7 | Cachettes (armoires, lits) | Fort | Moyenne | genre DOORS (non vérifié sur source officielle) |
| 8 | Un serveur réservé par groupe | Fort à plusieurs | Moyenne | [Teleport](https://create.roblox.com/docs/projects/teleport) |
| 9 | Game pass aspirateur (créer le pass, mettre son ID) | Revenus | Faible | [Passes](https://create.roblox.com/docs/production/monetization/passes) |
| 10 | Résurrection payante (developer product) | Revenus | Moyenne à élevée : `ProcessReceipt` et sauvegarde | [Developer products](https://create.roblox.com/docs/production/monetization/developer-products) |
| 11 | Modes difficiles après une victoire, 2e monstre | Fort | Élevée | genre DOORS |

## Prochaines étapes conseillées
1. Jouer une partie complète toi-même, puis à 2 avec un ami, et noter ce qui ne va pas à l'œil et à l'oreille.
2. Idées 2 à 5 (une soirée).
3. Questionnaire de contenu, puis publication à un petit groupe.
4. Idée 8 avant d'ouvrir au public, puis 6 et 9.
