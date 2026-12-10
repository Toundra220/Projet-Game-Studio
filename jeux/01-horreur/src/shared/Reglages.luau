--!strict
--[[
	Rôle    : chiffres partagés des vies, du screamer, de l'écran noir, de l'audio et de l'interface
	          (règle 9 de Regles-de-prompt : tous les chiffres dans un module de réglages).
	          Lu par le serveur ET par le client : le serveur impose les durées (blocage du joueur),
	          le client s'en sert seulement pour caler l'affichage.
	          Les chiffres du monstre restent dans Server/Monstre/Reglages ; ceux des taches dans
	          Shared/Taches/ReglagesTaches.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

return table.freeze({
	-- Vies
	VIES_DEPART = 3,

	-- Enchaînement d'une prise (secondes, à partir de l'envoi de JoueurAttrape)
	DUREE_SCREAMER = 2.2,            -- image plein écran + cri d'attrapage
	DUREE_ECRAN_NOIR = 2.5,          -- écran noir avec le message de mort (après le screamer)
	DELAI_TELEPORTATION = 0.4,       -- après le début de l'écran noir : le serveur téléporte au spawn (caché par le noir)
	DUREE_FONDU_SORTIE = 0.8,        -- fondu du noir vers le jeu, après Respawn
	INVINCIBILITE_APRES_RETOUR = 4,  -- le monstre ignore le joueur ce temps après qu'il a repris la main
	DUREE_GAME_OVER = 6,             -- écran de fin avant la relance de la partie

	-- Victoire : toutes les taches propres et la clé ramassée, puis sortir par la porte d'entrée
	DUREE_VICTOIRE = 8,              -- écran de victoire avant la relance
	DISTANCE_PORTE = 7,              -- studs devant la porte d'entrée pour être « sorti »

	-- Cour d'attente (zones devant le manoir)
	LOBBY_MAX_JOUEURS = 4,           -- joueurs par cercle
	LOBBY_DELAI = 25,                -- secondes de décompte avant le départ

	-- Clé de la porte d'entrée (apparaît quand toutes les taches sont propres)
	POINTS_CLE = table.freeze({ "Etage_Chambre2", "Garage" }), -- noms dans workspace.PointsPatrouille
	HAUTEUR_CLE = 2.5,               -- studs au-dessus du point
	DISTANCE_CLE = 8,                -- studs pour la ramasser

	-- Screamer (client)
	SCREAMER_ZOOM_DEPART = 0.85,     -- échelle de l'image à l'apparition...
	SCREAMER_ZOOM_FIN = 1.25,        -- ... et à la fin (zoom rapide vers le joueur)
	SCREAMER_PERIODE_BOUCHE = 0.2,  -- secondes entre deux images visage / bouche ; pas moins : au-delà de 3 cycles/s, risque épileptique (WCAG 2.3.1)
	SCREAMER_TRAUMA = 1,             -- force du tremblement pendant le screamer (0 à 1)

	-- Tremblement de caméra à la détection (client)
	DETECTION_TRAUMA = 0.55,
	TREMBLEMENT_DECROISSANCE = 1.6,  -- « trauma » perdu par seconde
	TREMBLEMENT_ANGLE_MAX_DEG = 2.5,

	-- Accessibilité : vrai = flash et tremblements fortement réduits (option proposée, pas obligatoire)
	REDUIRE_EFFETS = false,
	FACTEUR_EFFETS_REDUITS = 0.25,

	-- Audio (volumes de 0 à 1 ; fondus en secondes)
	FONDU_MUSIQUE = 1.5,             -- fondu enchaîné ambiance <-> poursuite
	FONDU_BOUCLE = 2,                -- fondu de raccord si une musique ne boucle pas proprement
	VOLUME_MUSIQUE = 0.5,            -- SoundGroup Musique
	VOLUME_EFFETS = 0.8,             -- SoundGroup Effets
	VOLUME_AMBIANCE = 0.35,
	VOLUME_POURSUITE = 0.6,
	VOLUME_CRI_DETECTION = 1,
	VOLUME_CRI_ATTRAPAGE = 1,
	VOLUME_PAS = 0.9,
	VOLUME_PAS_COURSE = 1,
	PAS_DISTANCE_MIN = 12,           -- en dessous, le pas est à plein volume (studs)
	PAS_DISTANCE_MAX = 140,          -- au delà, on ne l'entend plus : audible de loin dans le couloir
	PAS_VARIATION_PITCH = 0.08,      -- pitch tiré au hasard dans 1 ± 0,08
	CRI_DISTANCE_MIN = 20,           -- cris entendus pour un AUTRE joueur, en 3D depuis le monstre :
	CRI_DISTANCE_MAX = 250,          -- plein volume sous le min, silence au delà du max (manoir : ~300 studs)

	-- Messages de mort (écran noir). Le premier est utilisé ; à valider par Romain.
	MESSAGES_MORT = table.freeze({
		"Il t'a trouvé.",
		"La maison garde ce qu'elle attrape.",
		"Tu n'aurais pas dû faire de bruit.",
	}),
	MESSAGE_GAME_OVER = "Le manoir t'a gardé.",
})
