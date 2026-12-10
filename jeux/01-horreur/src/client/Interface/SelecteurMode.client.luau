--!strict
--[[
	Rôle    : sélecteur Facile / Normal / Difficile, affiché en bas de l'écran au premier joueur d'un
	          cercle de la cour (attribut « ChoixMode » posé par le serveur, LobbyZones). Un clic envoie
	          ChoisirMode ; le serveur décide, le bouton allumé ne suit que sa réponse.
	          Souris, tactile (Activated) et manette (bouton Select pour naviguer dans l'interface).
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modes"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))

local joueur = Players.LocalPlayer

local ecran = Instance.new("ScreenGui")
ecran.Name = "SelecteurMode"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 6
ecran.Enabled = false

local cadre = Instance.new("Frame")
cadre.Name = "Cadre"
cadre.AnchorPoint = Vector2.new(0.5, 1)
cadre.Position = UDim2.new(0.5, 0, 1, -150) -- au-dessus de la jauge de sprint
cadre.Size = UDim2.new(0.9, 0, 0, 96)
cadre.BackgroundColor3 = E.FOND
cadre.BackgroundTransparency = 0.2
cadre.Parent = ecran
local largeur = Instance.new("UISizeConstraint")
largeur.MaxSize = Vector2.new(460, 96)
largeur.Parent = cadre
Instance.new("UICorner").Parent = cadre
local filet = Instance.new("UIStroke")
filet.Color = E.OR_TERNI
filet.Parent = cadre

local titre = Instance.new("TextLabel")
titre.Name = "Titre"
titre.Position = UDim2.new(0, 0, 0, 6)
titre.Size = UDim2.new(1, 0, 0, 26)
titre.BackgroundTransparency = 1
titre.Font = E.POLICE_TITRE
titre.TextSize = 22
titre.TextColor3 = E.PAPIER
titre.Text = "Choisis le mode"
titre.Parent = cadre

local rangee = Instance.new("Frame")
rangee.Name = "Boutons"
rangee.Position = UDim2.new(0, 10, 0, 40)
rangee.Size = UDim2.new(1, -20, 0, 46)
rangee.BackgroundTransparency = 1
rangee.Parent = cadre
local liste = Instance.new("UIListLayout")
liste.FillDirection = Enum.FillDirection.Horizontal
liste.HorizontalFlex = Enum.UIFlexAlignment.Fill
liste.SortOrder = Enum.SortOrder.LayoutOrder
liste.Padding = UDim.new(0, 8)
liste.Parent = rangee

local choisir = ReplicatedStorage:WaitForChild("ChoisirMode") :: RemoteEvent
local boutons: { [string]: TextButton } = {}
for rang, nom in Modes.ORDRE do
	local bouton = Instance.new("TextButton")
	bouton.Name = nom
	bouton.LayoutOrder = rang
	bouton.Size = UDim2.new(0, 0, 1, 0)
	bouton.Font = E.POLICE_TITRE
	bouton.TextSize = 22
	bouton.Text = nom
	bouton.Parent = rangee
	Instance.new("UICorner").Parent = bouton
	bouton.Activated:Connect(function()
		choisir:FireServer(nom)
	end)
	boutons[nom] = bouton
end

local function afficher()
	local choix = joueur:GetAttribute("ChoixMode")
	ecran.Enabled = choix ~= nil
	for nom, bouton in boutons do
		local actif = nom == choix
		bouton.BackgroundColor3 = if actif then E.OR_TERNI else E.BORDEAUX
		bouton.TextColor3 = if actif then E.FOND else E.PAPIER
		bouton.Text = if actif then "✓ " .. nom else nom -- pas seulement une couleur
	end
end

joueur:GetAttributeChangedSignal("ChoixMode"):Connect(afficher)
ecran.Parent = joueur:WaitForChild("PlayerGui")
afficher()
