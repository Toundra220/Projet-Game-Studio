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
	DUREE_OUVERTURE_PORTE = 1.4,     -- s : la porte tourne sur sa charnière avant l'écran de victoire
	ANGLE_PORTE = 80,                -- degrés d'ouverture
	DELAI_AIDE_TACHE = 90,           -- s avec une seule tache restante avant la flèche d'aide (Normal, Difficile)
	DELAI_RETOUR_LOBBY = 20,         -- s d'écran de félicitations sans clic avant le retour au lobby automatique

	-- Cour d'attente (zones devant le manoir)
	LOBBY_MAX_JOUEURS = 4,           -- joueurs par cercle
	LOBBY_DELAI = 25,                -- secondes de décompte avant le départ

	-- Clé de la porte d'entrée (apparaît quand toutes les taches sont propres)
	POINTS_CLE = table.freeze({ "Etage_Chambre2", "Garage" }), -- noms dans workspace.PointsPatrouille
	HAUTEUR_CLE = 2.5,               -- studs au-dessus du point
	DISTANCE_CLE = 8,                -- studs pour la ramasser

	-- Cinématique d'apparition de la clé (client), secondes. Le serveur fige le monstre pendant DUREE_CINEMATIQUE_CLE.
	CINE_CLE_ALLER = 1,              -- la caméra file vers la clé
	CINE_CLE_DESCENTE = 1.5,         -- la colonne de lumière descend du plafond au sol
	CINE_CLE_POSE = 1.3,             -- flash, la clé apparaît et tourne ; on la regarde
	CINE_CLE_RETOUR = 0.8,           -- retour sur le joueur
	DUREE_CINEMATIQUE_CLE = 4.8,     -- total (somme des quatre) : monstre figé et joueurs protégés
	-- Cinématique « le monstre est là » au premier balai ramassé (client/CinematiqueMonstre), secondes
	CINE_MONSTRE_ALLER = 0.8,        -- la caméra file vers la chambre du monstre
	CINE_MONSTRE_APPROCHE = 1.5,     -- lente avancée vers son visage, les yeux rouges s'allument
	CINE_MONSTRE_CRI = 1,            -- cri et secousse
	CINE_MONSTRE_RETOUR = 0.7,       -- retour sur le joueur, puis « Il t'a entendu… »
	DUREE_CINEMATIQUE_MONSTRE = 4,   -- total : monstre figé et joueurs protégés (CinematiqueFin)

	-- Flèche vers la porte d'entrée quand on a la clé (client)
	FLECHE_HAUTEUR = 3.6,            -- studs au-dessus du centre du personnage

	-- Éclairage du manoir (client, appliqué en entrant dans le manoir ; la cour garde le sien).
	-- Réglé le 2026-12-14 d'après 06-Styles-valides (salle de vie, couloir) : halos chauds, coins noirs, teinte froide.
	ECLAIRAGE_MANOIR = table.freeze({
		Brightness = 1.8,                          -- 1 avant le 14/12 (trop sombre, retour de Romain)
		Ambient = Color3.fromRGB(105, 92, 100),    -- (72, 62, 70) avant
		OutdoorAmbient = Color3.fromRGB(80, 84, 105), -- (55, 58, 78) avant
		EnvironmentDiffuseScale = 0.5,
		EnvironmentSpecularScale = 0.4,
		ExposureCompensation = 0.2,               -- -0.15 avant
	}),
	CORRECTION_MANOIR = table.freeze({ -- ColorCorrectionEffect
		Contrast = 0.1,     -- 0.15 avant
		Saturation = -0.2,
		Brightness = 0.02,  -- -0.03 avant
		TintColor = Color3.fromRGB(242, 238, 255),
	}),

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
