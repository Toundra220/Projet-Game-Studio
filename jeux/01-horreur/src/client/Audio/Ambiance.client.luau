--!strict
--[[
	Rôle    : sons d'ambiance, côté joueur seulement : de temps en temps un souffle de vent (rare), et pendant
	          la partie des craquements, chacun à son rythme. Aucun effet sur le jeu : le monstre ne les entend pas.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local Lecteur = require(script.Parent:WaitForChild("Lecteur") :: ModuleScript) :: any

local VENT = { "VENT_1", "VENT_2" }
local CRAQUEMENTS = { "CRAQUEMENT_1", "CRAQUEMENT_2" }
local PAUSE_VENT_MIN, PAUSE_VENT_MAX = 70, 130 -- secondes entre deux souffles de vent
local PAUSE_CRAQUEMENT_MIN, PAUSE_CRAQUEMENT_MAX = 35, 65 -- secondes entre deux craquements
local VOLUME = 0.35

local sons: { [string]: Sound } = {}
for _, liste in { VENT, CRAQUEMENTS } do
	for _, cle in liste do
		sons[cle] = Lecteur.creer(cle, Lecteur.Effets, SoundService, { Volume = VOLUME })
	end
end

local function boucle(liste: { string }, pauseMin: number, pauseMax: number, seulementEnJeu: boolean)
	while true do
		task.wait(math.random(pauseMin, pauseMax))
		local son = sons[liste[math.random(#liste)]]
		if son and (not seulementEnJeu or Players.LocalPlayer:GetAttribute("EnJeu") == true) then
			son.PlaybackSpeed = 0.9 + math.random() * 0.2 -- évite d'entendre deux fois exactement le même
			son:Play()
		end
	end
end

task.spawn(boucle, CRAQUEMENTS, PAUSE_CRAQUEMENT_MIN, PAUSE_CRAQUEMENT_MAX, true)
boucle(VENT, PAUSE_VENT_MIN, PAUSE_VENT_MAX, false)
