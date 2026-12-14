--!strict
--[[
	Rôle    : écran de victoire : panneau de planches de bois clouées (dégradés, clous, entrée avec rebond),
	          « Bravo ! Tu as survécu au manoir », temps, vies restantes, mode, boutons « Rejouer » et « Quitter ».
	          Affiché à la réception de Victoire (durée, mode, vies), retiré au Respawn suivant.
	          Il ne décide rien : le serveur (Vies.server) constate la victoire, mesure le temps et revérifie le
	          choix envoyé par ChoixFin (sans clic, il relance tout seul après Reglages.DELAI_CHOIX_FIN).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-07 (modifié : 2026-12-14, panneau en planches, Rejouer / Quitter)
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))
local Evenements = ReplicatedStorage:WaitForChild("Evenements")

local BOIS_CLAIR = Color3.fromRGB(124, 82, 48)
local BOIS_FONCE = Color3.fromRGB(70, 42, 24)
local CLOU = Color3.fromRGB(150, 150, 150)
local NB_PLANCHES = 5

local plein = E.pleinEcran("Victoire", 110)
plein.groupe.BackgroundTransparency = 0.25

local panneau = Instance.new("Frame")
panneau.Name = "Panneau"
panneau.AnchorPoint = Vector2.new(0.5, 0.5)
panneau.Position = UDim2.fromScale(0.5, 0.5)
panneau.Size = UDim2.fromScale(0.86, 0.7)
panneau.BackgroundTransparency = 1
panneau.Parent = plein.groupe
local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 1.25
proportions.Parent = panneau
local echelle = Instance.new("UIScale")
echelle.Parent = panneau

local function arrondi(parent: Instance, rayon: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = rayon
	c.Parent = parent
end

-- Planches horizontales, chacune un peu décalée et de teinte différente, deux clous à chaque bout
for i = 1, NB_PLANCHES do
	local planche = Instance.new("Frame")
	planche.Name = "Planche" .. i
	planche.AnchorPoint = Vector2.new(0.5, 0)
	planche.Position = UDim2.fromScale(0.5 + (if i % 2 == 0 then 0.008 else -0.006), (i - 1) / NB_PLANCHES)
	planche.Size = UDim2.new(1, 0, 1 / NB_PLANCHES, -3)
	planche.BackgroundColor3 = Color3.new(1, 1, 1)
	planche.BorderSizePixel = 0
	planche.Rotation = if i == 2 then -0.6 elseif i == 4 then 0.5 else 0
	planche.Parent = panneau
	arrondi(planche, UDim.new(0.08, 0))
	local veines = Instance.new("UIGradient")
	local t = (i * 37) % 10 / 40
	veines.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, BOIS_FONCE),
		ColorSequenceKeypoint.new(0.3 + t, BOIS_CLAIR),
		ColorSequenceKeypoint.new(0.55, BOIS_FONCE:Lerp(BOIS_CLAIR, 0.6)),
		ColorSequenceKeypoint.new(0.8 - t, BOIS_CLAIR),
		ColorSequenceKeypoint.new(1, BOIS_FONCE),
	})
	veines.Rotation = 2
	veines.Parent = planche
	for _, x in { 0.03, 0.97 } do
		local clou = Instance.new("Frame")
		clou.Name = "Clou"
		clou.AnchorPoint = Vector2.new(0.5, 0.5)
		clou.Position = UDim2.fromScale(x, 0.5)
		clou.Size = UDim2.fromScale(0.018, 0.018 * 5 * 1.25) -- rond malgré la planche allongée
		clou.BackgroundColor3 = CLOU
		clou.BorderSizePixel = 0
		clou.Parent = planche
		arrondi(clou, UDim.new(0.5, 0))
		local reflet = Instance.new("UIGradient")
		reflet.Color = ColorSequence.new(Color3.fromRGB(230, 230, 230), Color3.fromRGB(70, 70, 70))
		reflet.Rotation = 45
		reflet.Parent = clou
	end
end

local function texte(nom: string, y: number, h: number, police: Enum.Font, couleur: Color3, mini: number, maxi: number): TextLabel
	local t = E.texteCentre(panneau, nom, y, h, police, mini, maxi)
	t.TextColor3 = couleur
	t.TextStrokeColor3 = Color3.fromRGB(25, 14, 8)
	t.TextStrokeTransparency = 0.4
	t.ZIndex = 3
	return t
end
texte("Titre", 0.1, 0.14, E.POLICE_TITRE, E.PAPIER, 20, 64).Text = "Bravo ! Tu as survécu au manoir"
local temps = texte("Temps", 0.3, 0.1, E.POLICE_TITRE, E.PAPIER, 14, 40)
local vies = texte("Vies", 0.5, 0.1, E.POLICE_TITRE, E.PAPIER, 14, 40)
local mode = texte("Mode", 0.7, 0.1, E.POLICE_TITRE, E.OR_TERNI, 14, 40)

local choixFin = Evenements:WaitForChild("ChoixFin") :: RemoteEvent
local choisi = false

local function bouton(nom: string, x: number, fond: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = nom
	b.Text = nom
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(x, 0.9)
	b.Size = UDim2.fromScale(0.34, 0.15)
	b.BackgroundColor3 = fond
	b.AutoButtonColor = true
	b.Font = E.POLICE_TITRE
	b.TextColor3 = E.PAPIER
	b.TextScaled = true
	b.ZIndex = 3
	b.Parent = panneau
	E.limiterTexte(b, 16, 40)
	arrondi(b, UDim.new(0.2, 0))
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = E.OR_TERNI
	bord.Thickness = 2
	bord.Parent = b
	local marge = Instance.new("UIPadding")
	marge.PaddingTop = UDim.new(0.18, 0)
	marge.PaddingBottom = UDim.new(0.18, 0)
	marge.Parent = b
	b.Activated:Connect(function()
		if not choisi then
			choisi = true
			choixFin:FireServer(nom) -- le serveur revérifie que ce joueur est bien sur l'écran de victoire
		end
	end)
	return b
end
local rejouer = bouton("Rejouer", 0.29, E.BORDEAUX)
bouton("Quitter", 0.71, Color3.fromRGB(45, 30, 20))

local victoire = Evenements:WaitForChild("Victoire") :: RemoteEvent
local respawn = Evenements:WaitForChild("Respawn") :: RemoteEvent
victoire.OnClientEvent:Connect(function(duree: number, nomMode: string, viesRestantes: number?)
	choisi = false
	temps.Text = ("Temps : %d min %02d s"):format(duree // 60, math.floor(duree % 60))
	vies.Text = ("Vies restantes : %d"):format(viesRestantes or 0)
	mode.Text = "Mode " .. nomMode
	plein.montrer()
	if GuiService.ReducedMotionEnabled or Reglages.REDUIRE_EFFETS then
		echelle.Scale = 1
	else
		echelle.Scale = 0.2
		TweenService:Create(echelle, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	GuiService.SelectedObject = rejouer -- manette : Rejouer sélectionné d'office
end)
respawn.OnClientEvent:Connect(function()
	if plein.ecran.Enabled then
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(plein.ecran) then
			GuiService.SelectedObject = nil
		end
		plein.cacher(Reglages.DUREE_FONDU_SORTIE)
	end
end)
