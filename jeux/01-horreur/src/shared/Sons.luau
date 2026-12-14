--[[
	Rôle    : identifiants Roblox des sons du jeu 1, au même endroit.
	          Chaque valeur est un rbxassetid obtenu APRÈS l'upload du fichier de
	          jeux/01-horreur/assets/audio/ (Asset Manager de Studio ou Open Cloud).
	          nil = son pas encore uploadé : le code ne joue rien et écrit un warn, sans planter.
	          Ne jamais inventer un identifiant.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

-- Uploadés le 2026-11-29. Variante _a choisie par défaut ; l'ID de la _b est en commentaire pour l'essayer.
local Sons = {
	-- Musiques (boucles)
	AMBIANCE = "rbxassetid://96055543161916",       -- musique_ambiance
	POURSUITE = "rbxassetid://103581807703088",     -- musique_poursuite

	-- Monstre
	PAS_1 = "rbxassetid://91118681936013",          -- pas_monstre_1
	PAS_2 = "rbxassetid://79081940858296",          -- pas_monstre_2
	PAS_3 = "rbxassetid://90993555047126",          -- pas_monstre_3
	PAS_COURSE = "rbxassetid://91328245071352",     -- pas_monstre_course
	CRI_DETECTION = "rbxassetid://89365746308170",  -- cri_detection_a (b : 133931168153418)
	CRI_ATTRAPAGE = "rbxassetid://139968257873273", -- cri_attrapage_a (b : 137366340129525)

	-- Nettoyage
	NETTOYAGE_SLIME = "rbxassetid://82529878339252", -- nettoyage_slime_a (b : 85207309266590)
	NETTOYAGE_SEC = "rbxassetid://87423624542883",   -- nettoyage_sec_a (b : 139115109717832)
	TACHE_TERMINEE = "rbxassetid://86006113057568",  -- tache_terminee_a (b : 100311083976135)

	-- Ambiances ponctuelles (facultatives, pas encore jouées par un script)
	VENT_1 = "rbxassetid://125185717989930",        -- vent_a
	VENT_2 = "rbxassetid://112489004167181",        -- vent_b
	CRAQUEMENT_1 = "rbxassetid://104707248410101",  -- craquement_a
	CRAQUEMENT_2 = "rbxassetid://129336180253243",  -- craquement_b

	-- Cinématique de la clé (2026-12-14). À REMPLIR par Romain : son court et mystérieux (< 2 s)
	APPARITION_CLE = nil, -- "rbxassetid://A_REMPLIR"

	-- Cinématique d'arrivée (2026-12-14). À REMPLIR par Romain : grincement de la porte d'entrée qui s'ouvre (1 à 2 s)
	PORTE_ARRIVEE = nil, -- "rbxassetid://A_REMPLIR"
	-- Suite de la cinématique d'arrivée (décor extérieur, 2026-12-14). À REMPLIR par Romain :
	CORBEAU = nil, -- "rbxassetid://A_REMPLIR" un cri de corbeau lointain (1 à 2 s)
	PAS_GRAVIER = nil, -- "rbxassetid://A_REMPLIR" pas lents sur du gravier (boucle de 2 s environ)
	NOTE_GRAVE = nil, -- "rbxassetid://A_REMPLIR" note grave tenue, inquiétante (2 à 3 s)
	PORTE_CLAQUE = nil, -- "rbxassetid://A_REMPLIR" porte massive qui claque, bruit sourd (1 s)
	TONNERRE = nil, -- "rbxassetid://A_REMPLIR" tonnerre lointain qui roule (2 à 4 s)
	PLUIE = nil, -- "rbxassetid://A_REMPLIR" pluie fine (boucle)

	-- Lobby (petit manoir, 2026-12-14). À REMPLIR par Romain : boucles discrètes, jouées bas et en 3D
	GOUTTE_SLIME = nil, -- "rbxassetid://A_REMPLIR" « ploc » très court d'une goutte de slime qui touche le sol (lot 8)
	PORTE_SERRURE = nil, -- "rbxassetid://A_REMPLIR" clé qui tourne dans la serrure puis grincement (lot 3)
	LOBBY_FEU = nil, -- "rbxassetid://A_REMPLIR" crépitement de cheminée (boucle)
	LOBBY_HORLOGE = nil, -- "rbxassetid://A_REMPLIR" tic-tac d'horloge comtoise (boucle)
}

return Sons
