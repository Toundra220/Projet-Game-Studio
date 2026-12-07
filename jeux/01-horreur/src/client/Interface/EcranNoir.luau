--!strict
--[[
	Rôle    : écran noir après le screamer : coupe l'image au noir d'un coup, montre le message de
	          mort et les vies restantes (des bougies, les vies perdues sont éteintes), puis fait le
	          fondu de sortie quand on le lui demande. Il ne décide rien : la séquence screamer
	          (Client/Screamer, agent B3) l'appelle avec le message et les vies reçus du serveur.
	          Aucune durée ici : la durée du fondu vient de l'appelant (ex. Reglages.DUREE_FONDU_SORTIE).
	          Utilisation :
	            local EcranNoir = require(chemin.Interface.EcranNoir)
	            EcranNoir.afficher(Reglages.MESSAGES_MORT[1], viesRestantes)
	            EcranNoir.masquer(Reglages.DUREE_FONDU_SORTIE)
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))

local DISPLAY_ORDER = 100 -- au dessus de tout le HUD (5 à 10) ; l'écran de fin est à 110

local EcranNoir = {}

-- Créé au premier appel (pas de coût tant qu'on n'est pas attrapé)
local plein: E.PleinEcran? = nil
local message: TextLabel? = nil
local sousTitre: TextLabel? = nil
local bougies: { E.Bougie } = {}
local fumee: ImageLabel? = nil

local function creer(): E.PleinEcran
	local p = E.pleinEcran("EcranNoir", DISPLAY_ORDER)
	message = E.texteCentre(p.groupe, "Message", 0.42, 0.12, E.POLICE_TITRE, 22, 64)

	-- rangée de bougies sous le message
	local zone = Instance.new("Frame")
	zone.Name = "Vies"
	zone.AnchorPoint = Vector2.new(0.5, 0.5)
	zone.Position = UDim2.fromScale(0.5, 0.57)
	zone.Size = UDim2.fromScale(0.5, 0.16)
	zone.BackgroundTransparency = 1
	zone.Parent = p.groupe
	bougies = E.rangeeBougies(zone, Reglages.VIES_DEPART)

	-- la table sous les bougies, et la fumée de celle qui vient de s'éteindre
	local meuble = E.image(p.groupe, "Table", E.IMAGES.table, UDim2.fromScale(0.5, 0.646), UDim2.fromScale(0.5, 0.12))
	meuble.AnchorPoint = Vector2.new(0.5, 0)
	meuble.ScaleType = Enum.ScaleType.Fit
	local volute = E.image(p.groupe, "Fumee", E.IMAGES.fumee, UDim2.fromScale(0.5, 0), UDim2.fromScale(0.7, 0.8))
	volute.AnchorPoint = Vector2.new(0.5, 1)
	volute.Position = UDim2.fromScale(0.5, 0.25)
	volute.ScaleType = Enum.ScaleType.Fit
	fumee = volute

	sousTitre = E.texteCentre(p.groupe, "ViesRestantes", 0.81, 0.05, E.POLICE_TITRE, 16, 30)
	;(sousTitre :: TextLabel).TextColor3 = E.OR_TERNI
	return p
end

-- Texte des vies restantes (en toutes lettres : lisible même sans voir les bougies)
local function texteVies(vies: number): string
	if vies <= 0 then
		return "Plus aucune bougie."
	elseif vies == 1 then
		return "Dernière bougie."
	end
	return ("Il reste %d bougies."):format(vies)
end

-- Noir immédiat + message + vies restantes
function EcranNoir.afficher(texte: string, viesRestantes: number)
	if not plein or not plein.ecran.Parent then
		plein = creer()
	end
	local vies = math.max(0, math.floor(viesRestantes))
	;(message :: TextLabel).Text = texte
	;(sousTitre :: TextLabel).Text = texteVies(vies)
	for i, bougie in bougies do
		bougie.allumer(i <= vies, false)
	end
	local eteinte = bougies[vies + 1]
	;(fumee :: ImageLabel).Visible = eteinte ~= nil
	if eteinte then
		(fumee :: ImageLabel).Parent = eteinte.cadre
	end
	;(plein :: E.PleinEcran).montrer()
end

-- Fondu du noir vers le jeu (dureeFondu en secondes, 0 = disparition immédiate)
function EcranNoir.masquer(dureeFondu: number)
	if plein then
		plein.cacher(dureeFondu)
	end
end

return EcranNoir
