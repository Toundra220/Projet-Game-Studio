--!strict
--[[
	Rôle    : écran de victoire (parchemin, clé, temps de la partie et mode). Affiché à la réception de
	          Victoire, retiré au Respawn suivant. Il ne décide rien : le serveur (Vies.server)
	          constate la victoire et mesure le temps.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-07
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))
local Evenements = ReplicatedStorage:WaitForChild("Evenements")

local plein = E.pleinEcran("Victoire", 110)

local feuille = E.image(plein.groupe, "Parchemin", E.IMAGES.panneauHaut, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.86))
local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 327 / 480
proportions.Parent = feuille

local cle = E.image(feuille, "Cle", E.IMAGES.cle, UDim2.fromScale(0.5, 0.27), UDim2.fromScale(0.4, 0.28))
cle.ScaleType = Enum.ScaleType.Fit

local function ligne(nom: string, y: number, h: number, couleur: Color3): TextLabel
	local t = E.texteCentre(feuille, nom, y, h, E.POLICE_TITRE, 14, 48)
	t.Size = UDim2.fromScale(0.74, h)
	t.TextColor3 = couleur
	return t
end
ligne("Titre", 0.52, 0.18, E.ENCRE).Text = "Le manoir est propre."
ligne("Sortie", 0.67, 0.07, E.BORDEAUX).Text = "Tu peux enfin sortir."
local temps = ligne("Temps", 0.8, 0.09, E.ENCRE)

local victoire = Evenements:WaitForChild("Victoire") :: RemoteEvent
local respawn = Evenements:WaitForChild("Respawn") :: RemoteEvent
victoire.OnClientEvent:Connect(function(duree: number, mode: string)
	temps.Text = ("Temps : %d min %02d s · %s"):format(duree // 60, math.floor(duree % 60), mode)
	plein.montrer()
end)
respawn.OnClientEvent:Connect(function()
	if plein.ecran.Enabled then
		plein.cacher(Reglages.DUREE_FONDU_SORTIE)
	end
end)
