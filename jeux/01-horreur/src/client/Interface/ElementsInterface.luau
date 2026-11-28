--!strict
--[[
	Rôle    : petites pièces communes à l'interface du manoir (HUD, écran noir, écran de fin,
	          briefing) : couleurs de la DA (bois sombre, or terni, papier vieilli, bordeaux passé),
	          polices, une bougie dessinée avec des Frames (une vie = une bougie) et un écran
	          plein écran qui sait faire un fondu. Aucune image, aucun ID d'asset.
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

-- Une bougie : bougeoir d'or terni, cire ivoire, mèche, flamme et halo. Éteinte = plus de flamme
-- (la différence se voit à la forme, pas seulement à la couleur : lisible pour les daltoniens).
function E.bougie(parent: Instance, ordre: number): Bougie
	local cadre = Instance.new("Frame")
	cadre.Name = "Bougie" .. ordre
	cadre.LayoutOrder = ordre
	cadre.Size = UDim2.fromScale(1, 1)
	cadre.BackgroundTransparency = 1
	local proportions = Instance.new("UIAspectRatioConstraint")
	proportions.AspectRatio = 0.5 -- deux fois plus haute que large
	proportions.Parent = cadre

	-- halo chaud derrière la flamme
	local halo = Instance.new("Frame")
	halo.Name = "Halo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.24)
	halo.Size = UDim2.fromScale(1, 0.5)
	halo.BackgroundColor3 = Color3.fromRGB(255, 170, 80)
	halo.BackgroundTransparency = 0.85
	halo.BorderSizePixel = 0
	local rond = Instance.new("UICorner")
	rond.CornerRadius = UDim.new(0.5, 0)
	rond.Parent = halo
	halo.Parent = cadre

	-- flamme : ovale, blanc chaud en bas, orangé en haut
	local flamme = Instance.new("Frame")
	flamme.Name = "Flamme"
	flamme.AnchorPoint = Vector2.new(0.5, 1)
	flamme.Position = UDim2.fromScale(0.5, 0.38)
	flamme.Size = UDim2.fromScale(0.36, 0.3)
	flamme.BackgroundColor3 = Color3.new(1, 1, 1)
	flamme.BorderSizePixel = 0
	local rondFlamme = Instance.new("UICorner")
	rondFlamme.CornerRadius = UDim.new(0.5, 0)
	rondFlamme.Parent = flamme
	local degrade = Instance.new("UIGradient")
	degrade.Rotation = -90 -- du bas (0) vers le haut (1)
	degrade.Color = ColorSequence.new(Color3.fromRGB(255, 244, 210), Color3.fromRGB(240, 130, 40))
	degrade.Transparency = NumberSequence.new(0, 0.25)
	degrade.Parent = flamme
	flamme.Parent = cadre

	-- mèche
	local meche = Instance.new("Frame")
	meche.Name = "Meche"
	meche.AnchorPoint = Vector2.new(0.5, 1)
	meche.Position = UDim2.fromScale(0.5, 0.42)
	meche.Size = UDim2.fromScale(0.06, 0.06)
	meche.BackgroundColor3 = Color3.fromRGB(30, 22, 18)
	meche.BorderSizePixel = 0
	meche.Parent = cadre

	-- cire : ivoire jauni, ombrée sur les côtés
	local cire = Instance.new("Frame")
	cire.Name = "Cire"
	cire.AnchorPoint = Vector2.new(0.5, 1)
	cire.Position = UDim2.fromScale(0.5, 0.9)
	cire.Size = UDim2.fromScale(0.42, 0.48)
	cire.BackgroundColor3 = Color3.fromRGB(232, 218, 182)
	cire.BorderSizePixel = 0
	local ombre = Instance.new("UIGradient")
	ombre.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 135, 105)),
		ColorSequenceKeypoint.new(0.4, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 135, 105)),
	})
	ombre.Parent = cire
	local coinsCire = Instance.new("UICorner")
	coinsCire.CornerRadius = UDim.new(0.15, 0)
	coinsCire.Parent = cire
	cire.Parent = cadre

	-- bougeoir : coupelle d'or terni
	local bougeoir = Instance.new("Frame")
	bougeoir.Name = "Bougeoir"
	bougeoir.AnchorPoint = Vector2.new(0.5, 1)
	bougeoir.Position = UDim2.fromScale(0.5, 1)
	bougeoir.Size = UDim2.fromScale(0.9, 0.12)
	bougeoir.BackgroundColor3 = E.OR_TERNI
	bougeoir.BorderSizePixel = 0
	local coinsBougeoir = Instance.new("UICorner")
	coinsBougeoir.CornerRadius = UDim.new(0.5, 0)
	coinsBougeoir.Parent = bougeoir
	local contour = Instance.new("UIStroke")
	contour.Color = E.NOIR
	contour.Transparency = 0.5
	contour.Parent = bougeoir
	bougeoir.Parent = cadre

	cadre.Parent = parent

	local tailleFlamme = flamme.Size
	local tweens: { Tween } = {}

	local function allumer(allumee: boolean, anime: boolean)
		for _, tw in tweens do
			tw:Cancel()
		end
		table.clear(tweens)
		-- éteinte : la cire devient grise et terne
		cire.BackgroundColor3 = if allumee then Color3.fromRGB(232, 218, 182) else Color3.fromRGB(120, 112, 100)
		meche.BackgroundColor3 = if allumee then Color3.fromRGB(30, 22, 18) else Color3.fromRGB(60, 55, 50)
		local cibleFlamme = if allumee then tailleFlamme else UDim2.fromScale(0.04, 0.04)
		local cibleTransparence = if allumee then 0 else 1
		local cibleHalo = if allumee then 0.85 else 1
		if anime and not GuiService.ReducedMotionEnabled then
			-- la flamme rétrécit et disparaît (ou renaît) en un instant
			local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			table.insert(tweens, TweenService:Create(flamme, info, { Size = cibleFlamme, BackgroundTransparency = cibleTransparence }))
			table.insert(tweens, TweenService:Create(halo, info, { BackgroundTransparency = cibleHalo }))
			for _, tw in tweens do
				tw:Play()
			end
		else
			flamme.Size = cibleFlamme
			flamme.BackgroundTransparency = cibleTransparence
			halo.BackgroundTransparency = cibleHalo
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
