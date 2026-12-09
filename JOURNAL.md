# Journal de bord

Une ligne à la fin de chaque session de travail.

| Date | Durée | Ce que j'ai fait | Résultat / preuve |
|---|---|---|---|
| 2026-10-15 | 1h30 | Création du dépôt GitHub | Idées mises à plat pour le jeu d'horreur
| 2026-10-21 | 40min | comprehension luau | comparaison des différent jeux existants
| 2026-10-23 | 2h | comprehension mecanique jeu horreur | document veille numérique fait et conception du jeu 
| 2026-10-28 | 1h | élaboration du manoir 
| 2026-10-29 | 2h | Exercice 2 (porte) : Part, script, test dans Studio, lecture de la Sortie | `apprentissage/02-porte/`, `preuves/2026-10/preuveporteouverte.png` |
| 2026-10-29 | 1h | Exercice 3 (lampe qui clignote) | `apprentissage/03-lampe/`, `preuves/2026-10/preuvelampe.png` |
| 2026-10-30 | 20 min | Création du Kanban (GitHub Projects) et lien dans le README | `preuves/2026-10/kanban.png` |
| 2026-10-30 | 1h30 | Dessin du plan du manoir (rez-de-chaussée et étage) | `docs/conception/mapjeu1.jpeg` |
| 2026-11-11 | 2h30 | Base du manoir implémenté dans Studio, monstrev1 généré en 3d et présent dans studio |
| 2026-11-12 | 4h |Tentative de cration 3D du monstre (non inachevé produit payant ou trop chère en ressource)|
| 2026-11-17 | 2h10 | IA + premières animations du monstre, nouveaux monstre.obj|
| 2026-11-18 | 2h30 |Améliorations de l'ia et des animations du monstre + redimensions du manoir|
| 2026-11-18 | 30 min | Analyse de sécurité et ajout de 18 skills Claude Code dans .claude/skills/ | CLAUDE.md, CREDITS.md |
| 2026-11-18 | 30min | modification de l'ia et de l'animations du monstre avec les nouveaux skills |
| 2026-11-19 | 2h15 | Decoration du manoir + amelioration de l'ia |
| 2026-11-24 | 5h30 | Balai et aspirateur ramassables avec E (surbrillance seulement si visible, pas à travers les murs), balai gratuit pour tous, aspirateur payant en Robux (ID du game pass à renseigner), nettoyage avec va-et-vient du bras ; refonte de l IA du monstre (états, ouïe, vies) ; objets posés contre la malle dans Studio | `jeux/01-horreur/src/` (Outils, Monstre, Vies) | Debut de la structure Marketing, com.| Etudes de l'app obsidian pour optimiser claude.
| 2026-11-25 | 4h | Taches de ménage (6 au sol, 4 slimes muraux plus longs à nettoyer), nettoyage bruyant et monstre qui écoute puis enquête vers la tache ; monstre déplacé dans la chambre 1 de l'étage et refait d'après le sprite ; sprint (Shift / L3 / mobile) avec jauge d'endurance gérée par le serveur, équilibrée face au monstre (jauge pleine = fuite possible) ; veille sur un coffre Obsidian public | `jeux/01-horreur/src/` (Taches, Sprint, Monstre), `jeux/01-horreur/outils-studio/`, place Studio version 102, `preuves/2026-11/2026-11-25_obsidian-veille-filhao.png` |
| 2026-11-25 | 1h30 | Gouttes animées sur les slimes muraux (elles se forment, tombent et éclaboussent ; s'arrêtent quand la tache est propre) ; début de partie : le balai en surbrillance à travers les murs tant qu'on ne l'a pas, le monstre n'apparaît dans la chambre qu'une fois le balai ramassé (décidé par le serveur), puis part 7 s après | `jeux/01-horreur/src/` (Taches, Outils, MonstreIA), place Studio version 105 |
| 2026-11-25 | 45m | Animation de nettoyage refaite : tout le haut du corps (deux mains sur le manche, buste penché, tête vers la tache), version sol et version mur (frotter le slime), poussière et éclaboussures pendant le nettoyage, tache qui pâlit avec la progression | `jeux/01-horreur/src/client/Outils/` (FormesAnimation, AnimationOutils, EffetsNettoyage), `ServiceUtilisation.luau` |
| 2026-11-25 | 15m | Recherche sur les principes SOLID et ajout du skill `solid-luau` (exemples Luau tirés du manoir : états du monstre, outils de nettoyage, vies) | `.claude/skills/solid-luau/`, CLAUDE.md |
| 2026-11-26 | 1h30 | Niveau de bruit du joueur calculé par le serveur (marche 1, ramasser 2, course 3, nettoyage 4) et indicateur en bas à droite (barres façon wifi, « BRUYANT » qui brille au maximum) ; IA du monstre recodée : plus le bruit est fort, plus il entend loin et vient vite (nettoyage : il réagit en 0,5 s) ; balai remis à l'endroit pendant le nettoyage ; aspirateur vérifié (même défaut corrigé, achat sans game pass géré proprement, mode test Studio) | `jeux/01-horreur/src/` (Bruit, Monstre, Outils), place Studio version 111 |
| 2026-11-28 | à compléter | Mort sans perdre ses outils : screamer plein écran, écran noir avec message, retour au spawn, 3 vies puis écran de fin et tâches remises à zéro ; HUD (bougies pour les vies, compteur de tâches), briefing ; musiques ambiance/poursuite en fondu, pas du monstre audibles de loin, cri et secousse à la détection, sons de nettoyage ; sons générés avec ElevenLabs et images du screamer (à uploader sur Roblox) | `jeux/01-horreur/` (CONTRAT.md, src/server/Vies, src/client/Interface, Audio, Screamer, SonsMonstre), `assets/audio`, `assets/screamer` |
| 2026-12-07 | 2h | Blender connecté à Claude en MCP, plusieurs modèles du monstre générés et le meilleur choisi, nouveau monstre découpé et mis dans Studio ; nombreuses références ajoutées dans le coffre Obsidian et fiches de reprise | `docs/conception/monstre.obj`, `docs/conception/monstre3D/`, `CREDITS.md` |
| 2026-12-07 | 1h15 | Interfaces du manoir refaites avec des images Gemini (briefing, HUD, jauge, bruit, invite de touche, messages, écran de mort, fin) ; écran de victoire avec chrono décidé par le serveur ; nouveau skill `generation-interfaces` | `jeux/01-horreur/assets/interface/`, `src/client/Interface/`, `.claude/skills/generation-interfaces/` |
| 2026-12-08 | 1h | Clé de la porte d'entrée : image Gemini puis modèle 3D, apparition au hasard (chambre 2 ou garage) quand les tâches sont finies, nécessaire pour gagner ; skill `generation-interfaces` : style des références et prompts détaillés | `jeux/01-horreur/src/server/Cle.server.luau`, `.claude/skills/generation-interfaces/`, `CREDITS.md` |
| 2026-12-10 | à compléter | Nuit en autonomie avec Claude : écran titre et tutoriel illustré, chrono, clé au trésor doré, cour d'attente à 3 cercles (15 s, 4 joueurs), vent et craquements, monstre plus rapide avec la clé ; 2 bugs multijoueur corrigés ; testé à 1 et 4 clients. Reste : voir la cour en jeu, écouter les sons, valider la victoire d'équipe, reset sans perte de vie, game pass aspirateur, questionnaire de contenu | `jeux/01-horreur/src/`, `docs/rapport-nuit.md` |
