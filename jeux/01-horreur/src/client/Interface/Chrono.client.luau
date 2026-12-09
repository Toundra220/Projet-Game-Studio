--!strict
--[[
	Rôle    : chronomètre EN HAUT À GAUCHE (coin libre : HUD en haut à droite, bruit en bas à droite).
	          Petit cartouche de bois sombre à filet d'or terni, une bougie, temps « 04:37 » en Garamond.
	          L'heure de départ vient du serveur (attribut DebutPartie du Player, Partie.server / Vies.server),
	          comparée à workspace:GetServerTimeNow() : pas de dérive, et le client ne décide rien.
	          Caché pendant le lobby (attribut EnJeu pas encore vrai). À la victoire, il se fige sur le temps
	          envoyé par le serveur et passe à l'or ; il repart au prochain DebutPartie.
	          Au delà de 10 min, le cartouche vire au bordeaux (le manoir s'impatiente).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local E = require(script.Parent:WaitForChild("ElementsInterface"))
local Evenements = ReplicatedStorage:WaitForChild("Evenements")

local joueur = Players.LocalPlayer
local SEUIL_LONG = 600 -- secondes : au delà, le filet passe au bordeaux

local ecran = Instance.new("ScreenGui")
ecran.Name = "Chrono"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 5 -- comme le HUD
ecran.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- sous les boutons Roblox du coin haut gauche
ecran.Enabled = false

local cartouche = Instance.new("Frame")
cartouche.Name = "Cartouche"
cartouche.Position = UDim2.fromScale(0.015, 0.02)
cartouche.Size = UDim2.fromScale(0.11, 0.07)
cartouche.BackgroundColor3 = E.FOND
cartouche.BackgroundTransparency = E.TRANSPARENCE_FOND - 0.15
cartouche.Parent = ecran
local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 2.8
proportions.Parent = cartouche
local tailleMini = Instance.new("UISizeConstraint")
tailleMini.MinSize = Vector2.new(112, 40)
tailleMini.Parent = cartouche
local coins = Instance.new("UICorner")
coins.CornerRadius = UDim.new(0.18, 0)
coins.Parent = cartouche
local filet = Instance.new("UIStroke")
filet.Color = E.OR_TERNI
filet.Thickness = 2
filet.Parent = cartouche
-- léger dégradé bois : plus clair en haut, comme une planche vernie
local degrade = Instance.new("UIGradient")
degrade.Rotation = 90
degrade.Color = ColorSequence.new(Color3.fromRGB(70, 48, 34), Color3.fromRGB(24, 16, 11))
degrade.Parent = cartouche

-- Une bougie allumée (même image que les vies) : le temps qui se consume
local bougie = E.image(cartouche, "Bougie", E.IMAGES.bougieAllumee, UDim2.fromScale(0.17, 0.5), UDim2.fromScale(0.2, 0.86))
bougie.ScaleType = Enum.ScaleType.Fit

local temps = Instance.new("TextLabel")
temps.Name = "Temps"
temps.AnchorPoint = Vector2.new(1, 0.5)
temps.Position = UDim2.fromScale(0.93, 0.52)
temps.Size = UDim2.fromScale(0.62, 0.78)
temps.BackgroundTransparency = 1
temps.Font = E.POLICE_TITRE
temps.Text = "00:00"
temps.TextColor3 = E.PAPIER
temps.TextStrokeColor3 = E.NOIR
temps.TextStrokeTransparency = 0.6
temps.TextScaled = true
temps.TextXAlignment = Enum.TextXAlignment.Right
E.limiterTexte(temps, 14, 34)
temps.Parent = cartouche

ecran.Parent = joueur:WaitForChild("PlayerGui")

local function formater(secondes: number): string
	local s = math.max(0, math.floor(secondes))
	if s >= 3600 then
		return ("%d:%02d:%02d"):format(s // 3600, (s // 60) % 60, s % 60)
	end
	return ("%02d:%02d"):format(s // 60, s % 60)
end

local fige: number? = nil -- temps de victoire affiché tant que la partie n'a pas repris

local function majVisibilite()
	ecran.Enabled = joueur:GetAttribute("EnJeu") == true
end
joueur:GetAttributeChangedSignal("EnJeu"):Connect(majVisibilite)
majVisibilite()

-- Nouvelle partie (relance après victoire ou 0 vie) : on repart du nouveau départ
joueur:GetAttributeChangedSignal("DebutPartie"):Connect(function()
	fige = nil
	temps.TextColor3 = E.PAPIER
end)

;(Evenements:WaitForChild("Victoire") :: RemoteEvent).OnClientEvent:Connect(function(duree: number)
	fige = duree
	temps.Text = formater(duree)
	temps.TextColor3 = E.OR_TERNI
end)

-- Mise à jour 4 fois par seconde : assez pour un affichage à la seconde, sans coût
local accumule = 0
RunService.Heartbeat:Connect(function(dt)
	accumule += dt
	if accumule < 0.25 or not ecran.Enabled or fige then
		return
	end
	accumule = 0
	local debut = joueur:GetAttribute("DebutPartie")
	if type(debut) ~= "number" then
		return
	end
	local ecoule = workspace:GetServerTimeNow() - debut
	temps.Text = formater(ecoule)
	filet.Color = if ecoule >= SEUIL_LONG then E.BORDEAUX else E.OR_TERNI
end)
