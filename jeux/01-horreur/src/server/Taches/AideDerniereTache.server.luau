--!strict
--[[
	Rôle    : aide quand il ne reste qu'une tache. Si le compteur Workspace.Taches.Restantes reste à 1
	          pendant Reglages.DELAI_AIDE_TACHE secondes et que le mode le permet (Modes.aideDerniereTache :
	          Normal et Difficile, pas Facile), le serveur pose l'attribut « PositionDerniereTache » (Vector3)
	          sur workspace ; le client (Taches/VisibiliteTaches) montre alors la flèche dorée.
	          Retiré dès que le compteur change (tache nettoyée, partie relancée).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local Reglages = require(Partage:WaitForChild("Reglages"))
local Modes = require(Partage:WaitForChild("Modes"))
local ReglagesTaches = require(Partage:WaitForChild("Taches"):WaitForChild("ReglagesTaches"))
local DefinitionsOutils = require(Partage:WaitForChild("Outils"):WaitForChild("DefinitionsOutils"))

local ATTRIBUT = "PositionDerniereTache"
local taches = workspace:WaitForChild(ReglagesTaches.NOM_DOSSIER)
local generation = 0

local function surCompteur()
	generation += 1
	local moi = generation
	workspace:SetAttribute(ATTRIBUT, nil)
	if taches:GetAttribute(ReglagesTaches.ATTRIBUT_RESTANTES) ~= 1 then
		return
	end
	task.delay(Reglages.DELAI_AIDE_TACHE, function()
		if moi ~= generation or not Modes.courant().aideDerniereTache then
			return
		end
		for _, tache in CollectionService:GetTagged(DefinitionsOutils.Reglages.TAG_NETTOYABLE) do
			if tache:IsA("Model") and tache:IsDescendantOf(taches) then
				workspace:SetAttribute(ATTRIBUT, tache:GetPivot().Position)
				return
			end
		end
	end)
end

taches:GetAttributeChangedSignal(ReglagesTaches.ATTRIBUT_RESTANTES):Connect(surCompteur)
surCompteur()
