--!strict
--[[
	Rôle    : panneau affiché au premier joueur d'un cercle de la cour : combien de joueurs (1 à 4)
	          et quel mode (Facile, Normal, Difficile). Parchemin et boutons de la DA du manoir.
	          Le serveur (LobbyZones) pose les attributs « ChoixJoueurs », « ChoixMode » et
	          « ModeImpose » ; un clic envoie ChoisirJoueurs ou ChoisirMode, revérifiés côté serveur,
	          et le bouton allumé ne suit que sa réponse.
	          Souris, tactile (Activated) et manette (bouton Select pour naviguer dans l'interface).
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local Reglages = require(Partage:WaitForChild("Reglages"))
local Modes = require(Partage:WaitForChild("Modes"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))

local LARGEUR, HAUTEUR = 520, 272 -- pixels de dessin, réduits d'un bloc sur petit écran

local joueur = Players.LocalPlayer

local ecran = Instance.new("ScreenGui")
ecran.Name = "SelecteurGroupe"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 20 -- par-dessus la jauge de sprint, inutile dans la cour
ecran.Enabled = false

local panneau = E.image(ecran, "Panneau", E.IMAGES.panneau, UDim2.new(0.5, 0, 1, -16), UDim2.fromOffset(LARGEUR, HAUTEUR))
panneau.AnchorPoint = Vector2.new(0.5, 1)
panneau.ScaleType = Enum.ScaleType.Slice
panneau.SliceCenter = Rect.new(130, 130, 670, 346)
panneau.SliceScale = 0.36
local echelle = Instance.new("UIScale")
echelle.Parent = panneau

local function ajuster()
	local vue = workspace.CurrentCamera.ViewportSize
	echelle.Scale = math.min(1, vue.X / (LARGEUR + 40), vue.Y / (HAUTEUR * 1.7))
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajuster)
ajuster()

local function titre(nom: string, texte: string, y: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = nom
	t.Position = UDim2.fromOffset(40, y)
	t.Size = UDim2.new(1, -80, 0, 30)
	t.BackgroundTransparency = 1
	t.Font = E.POLICE_TITRE
	t.TextSize = 26
	t.TextColor3 = E.ENCRE
	t.Text = texte
	t.Parent = panneau
	return t
end

-- Rangée de boutons bordeaux de largeur égale
local function rangee(nom: string, y: number, valeurs: { any }, envoyer: (valeur: any) -> ()): { [any]: ImageButton }
	local cadre = Instance.new("Frame")
	cadre.Name = nom
	cadre.Position = UDim2.fromOffset(44, y)
	cadre.Size = UDim2.new(1, -88, 0, 54)
	cadre.BackgroundTransparency = 1
	cadre.Parent = panneau
	local liste = Instance.new("UIListLayout")
	liste.FillDirection = Enum.FillDirection.Horizontal
	liste.HorizontalFlex = Enum.UIFlexAlignment.Fill
	liste.SortOrder = Enum.SortOrder.LayoutOrder
	liste.Padding = UDim.new(0, 10)
	liste.Parent = cadre

	local boutons: { [any]: ImageButton } = {}
	for rang, valeur in valeurs do
		local b = Instance.new("ImageButton")
		b.Name = tostring(valeur)
		b.LayoutOrder = rang
		b.Size = UDim2.new(0, 0, 1, 0)
		b.BackgroundTransparency = 1
		b.Image = E.IMAGES.bouton
		b.ScaleType = Enum.ScaleType.Slice
		b.SliceCenter = Rect.new(60, 22, 233, 48)
		b.SliceScale = 0.6
		local libelle = E.texteCentre(b, "Libelle", 0.5, 0.56, E.POLICE_TITRE, 14, 26)
		libelle.Size = UDim2.fromScale(0.82, 0.56)
		b.Parent = cadre
		b.Activated:Connect(function()
			envoyer(valeur)
		end)
		boutons[valeur] = b
	end
	return boutons
end

local choisirJoueurs = ReplicatedStorage:WaitForChild("ChoisirJoueurs") :: RemoteEvent
local choisirMode = ReplicatedStorage:WaitForChild("ChoisirMode") :: RemoteEvent

local nombres: { number } = {}
for n = 1, Reglages.LOBBY_MAX_JOUEURS do
	table.insert(nombres, n)
end

titre("TitreJoueurs", "Combien de joueurs ?", 30)
local boutonsJoueurs = rangee("Joueurs", 64, nombres, function(n)
	choisirJoueurs:FireServer(n)
end)
local titreMode = titre("TitreMode", "Quel mode ?", 128)
local boutonsMode = rangee("Modes", 162, Modes.ORDRE :: any, function(nom)
	choisirMode:FireServer(nom)
end)

-- Le choix actif se voit à la coche et à l'or, pas seulement à la couleur
local function marquer(boutons: { [any]: ImageButton }, choix: any)
	for valeur, b in boutons do
		local actif = valeur == choix
		b.Image = if actif then E.IMAGES.boutonActif else E.IMAGES.bouton
		b.ImageTransparency = if actif then 0 else 0.25
		local libelle = b:FindFirstChild("Libelle") :: TextLabel
		libelle.Text = if actif then "✓ " .. tostring(valeur) else tostring(valeur)
		libelle.TextColor3 = if actif then Color3.fromRGB(255, 222, 140) else E.PAPIER
	end
end

local function afficher()
	local n = joueur:GetAttribute("ChoixJoueurs")
	ecran.Enabled = n ~= nil
	marquer(boutonsJoueurs, n)
	marquer(boutonsMode, joueur:GetAttribute("ChoixMode"))
	titreMode.Text = if joueur:GetAttribute("ModeImpose") then "Mode de la partie en cours" else "Quel mode ?"
end

for _, attribut in { "ChoixJoueurs", "ChoixMode", "ModeImpose" } do
	joueur:GetAttributeChangedSignal(attribut):Connect(afficher)
end
ecran.Parent = joueur:WaitForChild("PlayerGui")
afficher()
