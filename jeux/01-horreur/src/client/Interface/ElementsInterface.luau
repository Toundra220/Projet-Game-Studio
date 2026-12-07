--!strict
--[[
	Rôle    : petites pièces communes à l'interface du manoir (HUD, écran noir, écran de fin,
	          briefing) : couleurs de la DA (bois sombre, or terni, papier vieilli, bordeaux passé),
	          polices, une bougie dessinée avec des Frames (une vie = une bougie) et un écran
	          plein écran qui sait faire un fondu. Images de l'interface dans E.IMAGES (2026-12-07).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local E = {}

-- Couleurs : les mêmes bruns que Notification et IndicateurBruit, plus l'or terni et le papier
E.FOND = Color3.fromRGB(20, 14, 10)          -- brun très sombre (comme Notification)
E.TRANSPARENCE_FOND = 0.45                   -- comme IndicateurBruit
E.OR_TERNI = Color3.fromRGB(176, 140, 72)
E.PAPIER = Color3.fromRGB(236, 224, 198)     -- texte : papier vieilli, très contrasté sur le noir
E.BORDEAUX = Color3.fromRGB(92, 22, 28)
E.NOIR = Color3.new(0, 0, 0)
E.ENCRE = Color3.fromRGB(48, 30, 22)         -- texte sur le parchemin

-- Images de l'interface (sources : jeux/01-horreur/assets/interface, générées avec Gemini)
E.IMAGES = table.freeze({
	panneau = "rbxassetid://126577999161551",
	bouton = "rbxassetid://99405975008750",
	boutonActif = "rbxassetid://139254587759566",
	bougieAllumee = "rbxassetid://128363451135723",
	bougieEteinte = "rbxassetid://130704981100043",
	jauge = "rbxassetid://88225273522167",
	toile = "rbxassetid://136043929542618",
	table = "rbxassetid://73516883611553",
	fumee = "rbxassetid://88306773801697",
	panneauHaut = "rbxassetid://116255989212081",
	cle = "rbxassetid://99227905869409",
})

-- Polices : Garamond (sérif, ancienne) pour les titres, comme RetourMonstre ; Gotham pour les chiffres
E.POLICE_TITRE = Enum.Font.Garamond
E.POLICE_TEXTE = Enum.Font.GothamMedium

-- Où mettre l'interface : PlayerGui en jeu, StarterGui pour un aperçu en Edit
function E.parent(): Instance
	local joueur = Players.LocalPlayer
	if joueur then
		return joueur:WaitForChild("PlayerGui")
	end
	return StarterGui
end

-- Limite la taille du texte (TextScaled seul devient illisible sur petit écran ou énorme sur 4K)
function E.limiterTexte(texte: TextLabel | TextButton, mini: number, maxi: number)
	local limite = Instance.new("UITextSizeConstraint")
	limite.MinTextSize = mini
	limite.MaxTextSize = maxi
	limite.Parent = texte
end

export type Bougie = {
	cadre: Frame,
	allumer: (allumee: boolean, anime: boolean) -> (),
}

-- Une image posée dans « parent » (étirée sur « taille », centrée sur « position »)
function E.image(parent: Instance, nom: string, id: string, position: UDim2, taille: UDim2): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = nom
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = position
	image.Size = taille
	image.BackgroundTransparency = 1
	image.Image = id
	image.Parent = parent
	return image
end

-- Toiles d'araignée dans les deux coins du haut (la droite est le miroir de la gauche)
function E.toiles(parent: Instance, largeur: number)
	for _, droite in { false, true } do
		local toile = E.image(parent, "Toile", E.IMAGES.toile, UDim2.fromScale(if droite then 1 else 0, 0), UDim2.fromScale(largeur, largeur))
		toile.AnchorPoint = Vector2.new(if droite then 1 else 0, 0)
		toile.SizeConstraint = Enum.SizeConstraint.RelativeXX
		toile.Size = UDim2.fromScale(largeur, largeur * 0.64)
		if droite then
			toile.ImageRectSize = Vector2.new(-124, 79) -- miroir
			toile.ImageRectOffset = Vector2.new(124, 0)
		end
	end
end

-- Une bougie (image). Éteinte = plus de flamme : la différence se voit à la forme,
-- pas seulement à la couleur (lisible pour les daltoniens).
function E.bougie(parent: Instance, ordre: number): Bougie
	local cadre = Instance.new("Frame")
	cadre.Name = "Bougie" .. ordre
	cadre.LayoutOrder = ordre
	cadre.Size = UDim2.fromScale(1, 1)
	cadre.BackgroundTransparency = 1
	local proportions = Instance.new("UIAspectRatioConstraint")
	proportions.AspectRatio = 60 / 130
	proportions.Parent = cadre

	local centre, plein = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	local eteinte = E.image(cadre, "Eteinte", E.IMAGES.bougieEteinte, centre, plein)
	local allumeeImage = E.image(cadre, "Allumee", E.IMAGES.bougieAllumee, centre, plein)
	cadre.Parent = parent

	local tween: Tween? = nil
	local function allumer(allumee: boolean, anime: boolean)
		if tween then
			tween:Cancel()
			tween = nil
		end
		eteinte.Visible = true
		local cible = if allumee then 0 else 1
		eteinte.ImageTransparency = if allumee then 1 else 0
		if anime and not GuiService.ReducedMotionEnabled then
			local t = TweenService:Create(allumeeImage, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = cible })
			tween = t
			t:Play()
		else
			allumeeImage.ImageTransparency = cible
		end
	end

	return { cadre = cadre, allumer = allumer }
end

-- Une rangée de bougies centrée dans « parent » (une par vie de départ)
function E.rangeeBougies(parent: Instance, nombre: number): { Bougie }
	local liste = Instance.new("UIListLayout")
	liste.FillDirection = Enum.FillDirection.Horizontal
	liste.HorizontalAlignment = Enum.HorizontalAlignment.Center
	liste.VerticalAlignment = Enum.VerticalAlignment.Center
	liste.SortOrder = Enum.SortOrder.LayoutOrder
	liste.Padding = UDim.new(0.04, 0)
	liste.Parent = parent
	local bougies = {}
	for i = 1, nombre do
		bougies[i] = E.bougie(parent, i)
	end
	return bougies
end

export type PleinEcran = {
	ecran: ScreenGui,
	groupe: CanvasGroup,
	montrer: () -> (),                 -- instantané
	cacher: (dureeFondu: number) -> (), -- fondu de sortie, puis désactivé
}

-- Un écran noir qui couvre TOUT (encoche et barre du haut compris), au dessus du reste
function E.pleinEcran(nom: string, ordre: number): PleinEcran
	local ecran = Instance.new("ScreenGui")
	ecran.Name = nom
	ecran.ResetOnSpawn = false
	ecran.DisplayOrder = ordre
	ecran.ScreenInsets = Enum.ScreenInsets.None -- le noir déborde sous l'encoche et la barre du haut
	ecran.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None -- pas de bande non couverte (vérifié : la propriété existe)
	ecran.Enabled = false

	-- CanvasGroup : un seul fondu pour le fond et tout le texte
	local groupe = Instance.new("CanvasGroup")
	groupe.Name = "Contenu"
	groupe.Size = UDim2.fromScale(1, 1)
	groupe.BackgroundColor3 = E.NOIR
	groupe.BorderSizePixel = 0
	groupe.Active = true -- absorbe les clics : rien ne passe à travers le noir
	groupe.Parent = ecran

	ecran.Parent = E.parent()

	local tween: Tween? = nil
	local generation = 0

	local function montrer()
		generation += 1
		if tween then
			tween:Cancel()
			tween = nil
		end
		if not ecran.Parent then
			ecran.Parent = E.parent()
		end
		groupe.GroupTransparency = 0
		ecran.Enabled = true
	end

	local function cacher(dureeFondu: number)
		generation += 1
		local maGeneration = generation
		if tween then
			tween:Cancel()
			tween = nil
		end
		if dureeFondu <= 0 then
			ecran.Enabled = false
			return
		end
		local t = TweenService:Create(groupe, TweenInfo.new(dureeFondu, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 1 })
		tween = t
		t.Completed:Once(function(etat)
			-- un nouvel « afficher » pendant le fondu : on ne coupe rien
			if etat == Enum.PlaybackState.Completed and maGeneration == generation then
				ecran.Enabled = false
			end
		end)
		t:Play()
	end

	return { ecran = ecran, groupe = groupe, montrer = montrer, cacher = cacher }
end

-- Un texte centré (titre ou message) dans un écran plein
function E.texteCentre(parent: Instance, nom: string, hautY: number, hauteur: number, police: Enum.Font, mini: number, maxi: number): TextLabel
	local texte = Instance.new("TextLabel")
	texte.Name = nom
	texte.AnchorPoint = Vector2.new(0.5, 0.5)
	texte.Position = UDim2.fromScale(0.5, hautY)
	texte.Size = UDim2.fromScale(0.86, hauteur)
	texte.BackgroundTransparency = 1
	texte.Font = police
	texte.TextColor3 = E.PAPIER
	texte.TextScaled = true
	texte.TextWrapped = true
	texte.Text = ""
	E.limiterTexte(texte, mini, maxi)
	texte.Parent = parent
	return texte
end

return E
