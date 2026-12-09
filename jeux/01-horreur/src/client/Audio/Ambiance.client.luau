--!strict
--[[
	Rôle    : sons d'ambiance, côté joueur seulement : de temps en temps un souffle de vent, et pendant
	          la partie des craquements. Aucun effet sur le jeu : le monstre ne les entend pas.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local Lecteur = require(script.Parent:WaitForChild("Lecteur") :: ModuleScript) :: any

local VENT = { "VENT_1", "VENT_2" }
local TOUS = { "VENT_1", "VENT_2", "CRAQUEMENT_1", "CRAQUEMENT_2" }
local PAUSE_MIN, PAUSE_MAX = 15, 35 -- secondes entre deux sons
local VOLUME = 0.35

local sons: { [string]: Sound } = {}
for _, cle in TOUS do
	sons[cle] = Lecteur.creer(cle, Lecteur.Effets, SoundService, { Volume = VOLUME })
end

while true do
	task.wait(math.random(PAUSE_MIN, PAUSE_MAX))
	local liste = if Players.LocalPlayer:GetAttribute("EnJeu") == true then TOUS else VENT
	local son = sons[liste[math.random(#liste)]]
	if son then
		son.PlaybackSpeed = 0.9 + math.random() * 0.2 -- évite d'entendre deux fois exactement le même
		son:Play()
	end
end
