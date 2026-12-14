---
name: generation-interfaces
description: >
  Rédige un prompt prêt à coller dans une IA (Gemini / nano banana, Claude ou autre) pour créer
  l'interface d'un jeu Roblox à partir de sa direction artistique et des styles validés du coffre :
  maquette d'écran, ou planche d'éléments découpables (panneaux, boutons, icônes). À utiliser pour
  « un prompt pour Gemini », une maquette de menu, HUD, boutique ou écran de fin. N'appelle aucune
  API. Pas pour coder l'interface (`roblox-ui`) ni pour les règles d'ergonomie (`game-ui-ux`).
---

<!--
	Rôle    : skill Claude Code qui rédige des prompts de génération d'interfaces
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-07
-->

# Génération d'interfaces : du style du jeu au prompt

Le livrable est **un prompt**, pas une image : aucun appel d'API, aucune clé. Suivre les étapes
dans l'ordre. Si l'écran voulu, le type de prompt ou l'IA visée manquent, le demander.

**Règle d'or : le prompt doit être précis au maximum.** L'IA visée (Nano Banana / Gemini, Claude
Design…) ne voit ni le dépôt ni le coffre et ne devine rien : tout ce qui n'est pas écrit sera
inventé, donc faux. Un prompt court ou vague est un prompt raté ; voir la checklist de précision
(étape 3) avant de rendre quoi que ce soit.

## 0. Relire d'abord les styles validés (obligatoire, avant tout le reste)

Les styles validés du coffre (`06-Styles-valides/`) sont **ce qui est repris dans Roblox** : c'est la
source de vérité visuelle. Avant d'écrire un seul mot du prompt :

1. Lire `06-Styles-valides/DA-Manoir.md` en entier (phrase de DA, palette, matières, planches de
   prompts déjà validées, section « Ce qui marche »), ainsi que `07-Methode/Regles-de-prompt.md`.
2. **Ouvrir réellement les images** citées par la fiche, pas seulement les lister : références
   (`da-mobilier-manoir`, `portrait-toile`), captures Studio validées (`spawn-corrige`,
   `couloir-rdc`, `porte-entree`, `salle-de-vie`, `chambre1-plafond`, `chambre2`, `salle-de-jeux2`,
   `stockage-rdc-outils`, `stockage-etage`, `portrait`) et le monstre (`monstrev1`) si l'écran le
   montre. Noter pour chacune les couleurs, matières, usure, éclairage et ornements visibles.
3. Choisir les images pertinentes pour l'écran demandé et les **joindre** au prompt.
4. Dans la réponse, citer les fiches et images relues. Si elles n'ont pas pu être ouvertes, le dire
   et ne pas prétendre s'en être servi.

**Copier est autorisé et même conseillé** : réutiliser tel quel un élément validé (cadre de portrait,
toile, bois sombre, or terni, papier peint bordeaux passé, forme d'un meuble, style du monstre…)
évite de réinventer la DA. Mais **chaque élément copié est ré-habillé avec la touche de la DA du
manoir** (hand-painted semi-réaliste, poussière, toiles d'araignée, bordeaux passé, bois sombre, or
terni, usure XVIIIe) : on adapte à l'interface (lisibilité, découpe, 9-slice), on ne colle pas une
image hors contexte. Écrire dans le prompt ce qui est repris et ce qui est adapté.

## 1. La direction artistique du jeu en cours (dépôt)

1. **Identifier le jeu** : celui de la demande, sinon `jeux/`, la fin de `JOURNAL.md` et
   `00-Accueil.md` du coffre. En cas de doute, demander.
2. **Lire l'interface existante** : chercher `Color3`, `Enum.Font` et `Font.new` dans
   `jeux/<jeu>/src/` (d'abord le module commun s'il existe). Noter couleurs (en hexadécimal),
   polices, formes (coins, contours, transparences) et ce qui occupe déjà l'écran.
3. **Ouvrir des captures** : `preuves/`, `docs/conception/`, ou Studio s'il est ouvert.
## 2. Les styles du coffre Obsidian

Chemin du coffre : voir `CLAUDE.md`. Lire les fiches de `06-Styles-valides/` et
`06-Styles-valides/images/Index-images.md`, puis ouvrir les seules images utiles.

| Statut | Comment le reconnaître | Usage |
|---|---|---|
| **Validé** | fiche `type: style-valide` avec `valide_le`, et les images qu'elle cite | impose le style, images joignables |
| **En test** | fiche `statut: en-test` ou sans validation | ne pas présenter comme acquis |
| **Référence** | toute autre image, même rangée dans `06-Styles-valides/images/` | idées de mise en page seulement |

- Vérifier que la fiche concerne **ce** jeu. Sans style validé pour lui, le dire et partir du code
  et des captures, sans emprunter la DA d'un autre jeu.
- Référence tierce (capture web, kit vendu, image à filigrane) : vérifier sa licence, ne pas la
  joindre au prompt, ne pas la faire copier. Décrire en mots le principe retenu.
- Contradiction entre coffre, code et Studio : la signaler au lieu de choisir seul.

## Style attendu : comme les références, ce qui marche sur Roblox

Le rendu doit avoir le niveau et la lisibilité des interfaces de référence du coffre (images de
référence listées dans `Index-images.md`), c'est-à-dire de ce qui marche sur Roblox. Les ouvrir et
**traduire en mots** ce qui les fait fonctionner (taille des éléments, contours épais, contraste,
volume des boutons, hiérarchie, densité), puis l'écrire dans le prompt. La palette et la matière
restent celles du style validé du jeu ; on reprend les principes, on ne copie pas l'image.

## 3. Écrire le prompt

Prompt en anglais, textes affichés en français. Il doit se suffire à lui-même (l'IA visée ne voit
ni le dépôt ni le coffre) : remplacer tous les `{...}`, aucune info personnelle.

**Le prompt final est le plus détaillé possible** : les gabarits ci-dessous sont un minimum, pas
la longueur visée. Décrire un par un chaque élément (forme, proportions, position, taille
relative), matière et texture, couleurs en hexadécimal par partie, épaisseur des contours,
lumière et ombrage, états, usage en jeu et taille d'affichage, format et résolution de sortie,
et la liste de ce qui est interdit. Aucun adjectif vague (« beau », « stylé ») à la place d'une
description, pour que l'IA génératrice sorte un contenu fiable et reproductible. Vaut aussi pour
les planches d'objets destinés à un modèle 3D (vues face, profil, trois quarts, fond uni).

### Checklist de précision (tout doit figurer dans le prompt final)

Parcourir chaque ligne ; une ligne sans réponse = soit la compléter à partir des styles validés ou
du code, soit la poser en question à Romain, soit la marquer `(non vérifié)`. Jamais l'omettre.

1. **Support et dimensions** : type de livrable (maquette ou planche), ratio, résolution de sortie
   en pixels, orientation, taille d'affichage réelle en jeu, zones de sécurité (bords, encoche,
   joystick et saut en bas).
2. **Composition et cadrage** : vue (face, 3/4, dessus), distance, cadrage, grille ou
   alignement, position de chaque élément (en % de l'écran ou en zones), marges, ordre de lecture,
   hiérarchie (ce qui est le plus gros, le plus contrasté, le premier regardé).
3. **Éléments un par un** : pour chacun, nom, forme, proportions, taille relative, position,
   ornements, rôle en jeu. Pas de « etc. », pas de « des éléments décoratifs ».
4. **Palette exacte** : une couleur en hexadécimal par rôle et par partie (fond, cadre, ornement,
   texte, contour, ombre, états), reprise de la DA validée ou du code. Aucun « sombre »,
   « rouge » ou « doré » seul.
5. **Matériaux et textures** : matière de chaque partie (bois sombre veiné, or terni patiné,
   papier peint bordeaux passé écaillé, tissu, métal rouillé…), grain, usure, poussière, toiles
   d'araignée, fissures : où, combien, quelle intensité.
6. **Typographie** : famille ou style de police (empattements, gothique, manuscrite…), graisse,
   casse, taille relative, couleur hex, contour ou ombre, alignement, espacement. Textes visibles
   **exacts**, entre guillemets, en français. Ou « aucun texte » pour une planche.
7. **Éclairage et profondeur** : direction, couleur et intensité de la lumière, ombres portées,
   lueur (bougie, lampe), vignettage, contours (épaisseur en px, couleur), relief des boutons.
8. **États et variantes** : normal / survol / appuyé / désactivé / sélectionné, plein / vide,
   allumé / éteint, variantes de taille ; chaque état décrit (ce qui change, et ce qui ne change pas).
9. **Contraintes techniques** : fond uni de découpe (couleur absente de la palette), éléments
   espacés, même échelle et même lumière, 9-slice (ornements aux coins seulement, bords droits,
   centre uni), icônes lisibles à 32 px, aucune ombre ni lueur qui déborde sur le fond.
10. **Exclusions explicites** : liste de ce qui est interdit (texte parasite, logo, filigrane,
    personnages réels, copie d'un jeu ou kit existant, style cartoon / néon / futuriste, couleurs
    hors palette, perspective déformée, éléments collés ou coupés par le bord).
11. **Références jointes** : pour chaque image jointe, dire à quoi elle sert (« style des
    matières », « forme du cadre », « ambiance de lumière ») et ce qu'il ne faut **pas** en
    reprendre.
12. **Cohérence entre écrans** : même palette, mêmes matières, mêmes polices et même épaisseur de
    contour que les écrans et assets déjà faits (`assets/interface/`, code d'interface).

Relire le prompt final avec cette liste, comme un testeur : si deux IA différentes pouvaient le lire
et sortir deux images très différentes, il n'est pas encore assez précis.

### A. Maquette d'écran

```text
UI mockup for a Roblox game. Screen: {écran and its purpose}.
Art style: {phrase de DA}. Palette, use only these: {role #hex, ...}.
Fonts: {titres} for titles, {texte} for numbers and body.
Layout: {each element, position, hierarchy}. Exact visible text, in French: {textes}.
Landscape 16:9, must stay readable on a phone: large text, strong contrast, big touch targets,
safe margins around edges and notch. For an in-game HUD, keep the bottom-left and bottom-right
corners free (touch joystick and jump button).
Attached images show the art style only. Original design: do not copy any existing game or logo.
```

### B. Planche d'éléments découpables pour Roblox

```text
Sheet of separate UI elements for a Roblox game: {liste, with normal / pressed / disabled states}.
Art style: {phrase de DA}. Palette: {#hex}.
NO text, letters or numbers anywhere (text is added by the game engine).
Flat solid {#FF00FF, or another colour absent from the palette} background: no gradient, no
texture, no checkerboard, no shadow or glow spilling onto it.
Front view, elements well spaced and not touching, same scale and lighting.
Panels and buttons must be 9-slice friendly: ornaments only in the four corners, straight uniform
edges, plain centre with no motif or gradient.
Icons: bold simple silhouettes, still readable at 32 px on a phone.
Original design: do not copy any existing game or UI kit.
```

### Adapter à l'IA visée

- **Génère des images** (Gemini / nano banana) : envoyer tel quel, avec les images validées.
- **N'en génère pas** (ex. Claude) : ajouter en tête le format attendu.
  - SVG : un `<g id>` par élément, fond transparent à la place du fond uni. Exporter en PNG avant
    import (Roblox n'importe pas le SVG).
  - Code d'interface : Luau `ScreenGui`, tailles en `UDim2.fromScale`, en-tête de `CONVENTIONS.md`
    (à recopier dans le prompt), aucun ID d'asset inventé, affichage seul (le serveur décide).

## 4. Rendre

1. Le prompt dans un bloc de code, prêt à copier.
2. Les images à joindre (chemins complets) : validées ou captures du jeu, jamais de référence tierce.
3. En une ou deux lignes : ce qui vient d'un style validé (fiches et images relues, éléments
   copiés puis ré-habillés à la DA du manoir), ce qui est supposé `(non vérifié)`.
4. Si une ligne de la checklist de précision a été laissée en question, la lister en tête de réponse.

Après génération (à dire à l'utilisateur) : détourer et découper la planche en PNG séparés, régler
`ScaleType = Enum.ScaleType.Slice` et `SliceCenter` sur les panneaux, tester sur un écran de
téléphone (Device Simulator), noter la source dans `CREDITS.md`. Si Romain valide le résultat,
proposer une fiche dans `06-Styles-valides/` (prompt exact, réglages, capture).
