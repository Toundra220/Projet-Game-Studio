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

local Sons = {
	-- Musiques (boucles)
	AMBIANCE = nil,          -- ex. "rbxassetid://123456789"
	POURSUITE = nil,

	-- Monstre
	PAS_1 = nil,
	PAS_2 = nil,
	PAS_3 = nil,
	PAS_COURSE = nil,
	CRI_DETECTION = nil,
	CRI_ATTRAPAGE = nil,

	-- Nettoyage
	NETTOYAGE_SLIME = nil,
	NETTOYAGE_SEC = nil,
	TACHE_TERMINEE = nil,

	-- Ambiances ponctuelles (facultatives)
	VENT_1 = nil,
	VENT_2 = nil,
	CRAQUEMENT_1 = nil,
	CRAQUEMENT_2 = nil,
}

return Sons
