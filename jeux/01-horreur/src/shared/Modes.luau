--!strict
--[[
	Rôle    : réglages des trois modes de difficulté, une table par mode. C'est ICI qu'on les ajuste.
	          Facile garde le monstre tel qu'il est (Server/Monstre/Reglages) : toutes ses valeurs
	          sont neutres. Le mode du manoir est l'attribut « Mode » de workspace, écrit par le serveur
	          (LobbyZones) au départ d'un groupe ; sans attribut, c'est Facile.
	          Pour tester sans la cour : poser workspace « Mode » = "Normal" ou "Difficile".
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-10
]]

export type Mode = {
	nom: string,
	rayonEcouteTache: number, -- studs : un bruit de NETTOYAGE est entendu jusque-là, même hors de sa portée normale (0 = non)
	tempsReaction: number,    -- secondes figé avant de partir, pour un bruit de nettoyage hors de sa portée normale
	vitesseAppel: number,     -- studs/s pour s'y rendre (marche du joueur : 16)
	vitesse: number,          -- multiplie TOUTES les vitesses du monstre (sprint du joueur : 32)
	rayonRode: number,        -- studs : ses points de patrouille sont pris autour d'un joueur (0 = tout le manoir)
	aideDerniereTache: boolean, -- flèche vers la dernière tache après Reglages.DELAI_AIDE_TACHE (Taches/AideDerniereTache)
}

local MODES: { [string]: Mode } = {
	Facile = table.freeze({
		nom = "Facile",
		rayonEcouteTache = 0,
		tempsReaction = 0,
		vitesseAppel = 0,
		vitesse = 1,
		rayonRode = 0,
		aideDerniereTache = false, -- Facile inchangé (à décider par Romain)
	}),
	Normal = table.freeze({
		nom = "Normal",
		rayonEcouteTache = math.huge, -- quelle que soit la distance
		tempsReaction = 6,            -- 6 s + trajet à 9 studs/s depuis au moins 40 studs : on a le temps de finir
		vitesseAppel = 9,
		vitesse = 1,
		rayonRode = 0,
		aideDerniereTache = true,
	}),
	Difficile = table.freeze({
		nom = "Difficile",
		rayonEcouteTache = math.huge,
		tempsReaction = 6,
		vitesseAppel = 9,
		vitesse = 1.15,               -- poursuite 24 -> 27,6 : le sprint (32) le sème encore
		rayonRode = 100,              -- le manoir fait environ 300 studs de large
		aideDerniereTache = true,
	}),
}

local DEFAUT = "Facile"

local Modes = {
	ORDRE = table.freeze({ "Facile", "Normal", "Difficile" }),
	DEFAUT = DEFAUT,
	ATTRIBUT = "Mode", -- sur workspace
}

function Modes.existe(nom: unknown): boolean
	return type(nom) == "string" and MODES[nom] ~= nil
end

function Modes.courant(): Mode
	local nom = workspace:GetAttribute(Modes.ATTRIBUT)
	return if type(nom) == "string" and MODES[nom] then MODES[nom] else MODES[DEFAUT]
end

return table.freeze(Modes)
