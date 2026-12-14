--!strict
--[[
	Rôle    : écran de félicitations à la victoire, dans la DA du manoir (06-Styles-valides/Interface-Manoir) :
	          noir avec une lueur dorée qui monte, les bougies s'allument une à une (une par vie restante),
	          le parchemin se déroule (« Félicitations », temps, vies, mode, rang au classement s'il arrive),
	          un sceau de cire tombe, de la poussière d'or flotte, puis le bouton « Retour au lobby » et
	          un décompte. Au clic : ChoixFin « Lobby » et fondu au noir.
	          Il ne décide rien : le serveur (Vies.server) constate la victoire, mesure le temps, renvoie au
	          lobby au clic ou après Reglages.DELAI_RETOUR_LOBBY (téléportation, ou nouveau personnage dans
	          la cour sous Studio : l'écran se ferme alors au Respawn). Le rang vient de Classement.server
	          (RangClassement). Mouvement réduit : tout apparaît d'un coup, sans poussière.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-07 (modifié : 2026-12-14, félicitations en parchemin et bougies, retour au lobby)
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))
local Evenements = ReplicatedStorage:WaitForChild("Evenements")

-- ===== Réglages de l'animation (secondes) =====
local FONDU_ENTREE = 0.6
local PAS_BOUGIE = 0.45          -- entre deux bougies qui s'allument
local DUREE_DEROULE = 0.9        -- le parchemin s'ouvre depuis le milieu
local PAS_TEXTE = 0.15           -- entre deux lignes qui apparaissent
local NB_POUSSIERES = 28
local TEXTE_DEPART = "Retour au lobby..."
local LUEUR = Color3.fromRGB(70, 48, 20) -- or terni assombri, en bas de l'écran

local function tween(objet: Instance, duree: number, proprietes: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(objet, TweenInfo.new(duree, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), proprietes)
	t:Play()
	return t
end

local plein = E.pleinEcran("Victoire", 110) -- au dessus de l'écran noir (100) et de l'intro (60)

-- Lueur dorée qui monte du bas : la couleur reste, c'est la transparence qui s'efface vers le haut
local voile = Instance.new("Frame")
voile.Name = "Lueur"
voile.Size = UDim2.fromScale(1, 1)
voile.BackgroundColor3 = LUEUR
voile.BorderSizePixel = 0
local degrade = Instance.new("UIGradient")
degrade.Rotation = -90
degrade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.65, 1),
	NumberSequenceKeypoint.new(1, 1),
})
degrade.Parent = voile
voile.Parent = plein.groupe
E.toiles(plein.groupe, 0.16)

-- ===== Poussière d'or (sous le parchemin) =====
type Grain = { cadre: Frame, x: number, y: number, vitesse: number, phase: number }
local grains: { Grain } = {}
local alea = Random.new()
for i = 1, NB_POUSSIERES do
	local g = Instance.new("Frame")
	g.Name = "Poussiere"
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	local taille = alea:NextInteger(2, 5)
	g.Size = UDim2.fromOffset(taille, taille)
	g.BackgroundColor3 = E.OR_TERNI
	g.BackgroundTransparency = alea:NextNumber(0.2, 0.6)
	g.BorderSizePixel = 0
	local rond = Instance.new("UICorner")
	rond.CornerRadius = UDim.new(0.5, 0)
	rond.Parent = g
	g.Parent = plein.groupe
	grains[i] = { cadre = g, x = alea:NextNumber(), y = alea:NextNumber(), vitesse = alea:NextNumber(0.02, 0.06), phase = alea:NextNumber(0, 6.28) }
end

-- ===== Bougies : une par vie de départ =====
local zoneBougies = Instance.new("Frame")
zoneBougies.Name = "Bougies"
zoneBougies.AnchorPoint = Vector2.new(0.5, 0.5)
zoneBougies.Position = UDim2.fromScale(0.5, 0.1)
zoneBougies.Size = UDim2.fromScale(0.3, 0.12)
zoneBougies.BackgroundTransparency = 1
zoneBougies.ZIndex = 2
zoneBougies.Parent = plein.groupe
local bougies = E.rangeeBougies(zoneBougies, Reglages.VIES_DEPART)

-- ===== Parchemin : le masque s'ouvre depuis le milieu, la feuille garde sa taille =====
local fenetre = Instance.new("Frame")
fenetre.Name = "Parchemin"
fenetre.AnchorPoint = Vector2.new(0.5, 0.5)
fenetre.Position = UDim2.fromScale(0.5, 0.5)
fenetre.Size = UDim2.fromScale(0.72, 0.6)
fenetre.BackgroundTransparency = 1
fenetre.ZIndex = 2
fenetre.Parent = plein.groupe
local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 800 / 476 -- panneau.png
proportions.Parent = fenetre

local masque = Instance.new("Frame")
masque.Name = "Masque"
masque.AnchorPoint = Vector2.new(0.5, 0.5)
masque.Position = UDim2.fromScale(0.5, 0.5)
masque.Size = UDim2.fromScale(1, 1)
masque.BackgroundTransparency = 1
masque.ClipsDescendants = true
masque.Parent = fenetre

local feuille = E.image(masque, "Feuille", E.IMAGES.panneau, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
local function caler()
	feuille.Size = UDim2.new(1, 0, 0, fenetre.AbsoluteSize.Y) -- hauteur fixe : le masque découpe sans écraser
end
fenetre:GetPropertyChangedSignal("AbsoluteSize"):Connect(caler)
caler()

local function ligne(nom: string, y: number, h: number, couleur: Color3, mini: number, maxi: number): TextLabel
	local t = E.texteCentre(feuille, nom, y, h, E.POLICE_TITRE, mini, maxi)
	t.Size = UDim2.fromScale(0.7, h)
	t.TextColor3 = couleur
	return t
end
local titre = ligne("Titre", 0.22, 0.16, E.BORDEAUX, 26, 76)
titre.Text = "Félicitations"
local sousTitre = ligne("SousTitre", 0.35, 0.07, E.ENCRE, 14, 32)
sousTitre.Text = "Tu as survécu au manoir"
local filet = Instance.new("Frame")
filet.Name = "Filet"
filet.AnchorPoint = Vector2.new(0.5, 0.5)
filet.Position = UDim2.fromScale(0.5, 0.42)
filet.Size = UDim2.fromScale(0.36, 0.006)
filet.BackgroundColor3 = E.OR_TERNI
filet.BorderSizePixel = 0
filet.Parent = feuille
local temps = ligne("Temps", 0.51, 0.075, E.ENCRE, 13, 30)
local vies = ligne("Vies", 0.6, 0.075, E.ENCRE, 13, 30)
local mode = ligne("Mode", 0.69, 0.075, E.ENCRE, 13, 30)
local rang = ligne("Rang", 0.78, 0.07, E.BORDEAUX, 13, 28)
local lignes = { titre, sousTitre, temps, vies, mode }

-- Sceau de cire bordeaux, initiale du manoir
local sceau = Instance.new("Frame")
sceau.Name = "Sceau"
sceau.AnchorPoint = Vector2.new(0.5, 0.5)
sceau.Position = UDim2.fromScale(0.82, 0.76)
sceau.Size = UDim2.fromScale(0.11, 0.11)
sceau.SizeConstraint = Enum.SizeConstraint.RelativeXX
sceau.BackgroundColor3 = E.BORDEAUX
sceau.BorderSizePixel = 0
sceau.Parent = feuille
local rondSceau = Instance.new("UICorner")
rondSceau.CornerRadius = UDim.new(0.5, 0)
rondSceau.Parent = sceau
local bordSceau = Instance.new("UIStroke")
bordSceau.Color = Color3.fromRGB(58, 12, 16)
bordSceau.Thickness = 3
bordSceau.Parent = sceau
local initiale = E.texteCentre(sceau, "Initiale", 0.5, 0.7, E.POLICE_TITRE, 12, 48)
initiale.Size = UDim2.fromScale(0.7, 0.7)
initiale.TextColor3 = E.OR_TERNI
initiale.Text = "M"
local echelleSceau = Instance.new("UIScale")
echelleSceau.Parent = sceau

-- ===== Bouton et décompte =====
local boutonLobby = Instance.new("ImageButton")
boutonLobby.Name = "RetourLobby"
boutonLobby.AnchorPoint = Vector2.new(0.5, 0.5)
boutonLobby.Position = UDim2.fromScale(0.5, 0.87)
boutonLobby.Size = UDim2.fromScale(0.3, 0.1)
boutonLobby.BackgroundTransparency = 1
boutonLobby.Image = E.IMAGES.bouton
boutonLobby.HoverImage = E.IMAGES.boutonActif
boutonLobby.PressedImage = E.IMAGES.boutonActif
boutonLobby.ScaleType = Enum.ScaleType.Fit
boutonLobby.ZIndex = 2
local libelle = E.texteCentre(boutonLobby, "Libelle", 0.5, 0.62, E.POLICE_TITRE, 12, 34)
libelle.Size = UDim2.fromScale(0.7, 0.62)
libelle.Text = "Retour au lobby"
libelle.ZIndex = 3 -- l'écran est en ZIndexBehavior Global : sinon l'image du bouton le cache
local tailleMini = Instance.new("UISizeConstraint")
tailleMini.MinSize = Vector2.new(170, 56) -- grand au doigt même sur petit téléphone
tailleMini.Parent = boutonLobby
boutonLobby.Parent = plein.groupe

local decompte = E.texteCentre(plein.groupe, "Decompte", 0.95, 0.04, E.POLICE_TITRE, 12, 22)
decompte.TextColor3 = E.OR_TERNI

-- Noir du départ, par-dessus tout
local depart = Instance.new("Frame")
depart.Name = "Depart"
depart.Size = UDim2.fromScale(1, 1)
depart.BackgroundColor3 = E.NOIR
depart.BorderSizePixel = 0
depart.ZIndex = 10
depart.Parent = plein.groupe
local texteDepart = E.texteCentre(depart, "Texte", 0.5, 0.06, E.POLICE_TITRE, 16, 36)
texteDepart.Text = TEXTE_DEPART
texteDepart.ZIndex = 11

-- Pendant la téléportation, Roblox affiche ceci au lieu de son écran de chargement
local ecranTeleport = Instance.new("ScreenGui")
ecranTeleport.Name = "RetourLobby"
ecranTeleport.IgnoreGuiInset = true
local noirTeleport = depart:Clone()
noirTeleport.BackgroundTransparency = 0
;(noirTeleport:FindFirstChild("Texte") :: TextLabel).TextTransparency = 0
noirTeleport.Parent = ecranTeleport
-- posé seulement en fin de partie : sinon il s'afficherait aussi au départ de la cour vers le manoir
local function preparerTeleport()
	TeleportService:SetTeleportGui(ecranTeleport)
end
;(Evenements:WaitForChild("PartieTerminee") :: RemoteEvent).OnClientEvent:Connect(preparerTeleport)

-- ===== Séquence =====
local choixFin = Evenements:WaitForChild("ChoixFin") :: RemoteEvent
local generation = 0 -- une nouvelle victoire ou un Respawn arrête la séquence en cours
local choisi = false
local battement: RBXScriptConnection? = nil

local function partir()
	if choisi then
		return
	end
	choisi = true
	boutonLobby.Active = false
	tween(depart, 0.5, { BackgroundTransparency = 0 })
	tween(texteDepart, 0.5, { TextTransparency = 0 })
end
boutonLobby.Activated:Connect(function()
	if not choisi then
		choixFin:FireServer("Lobby") -- le serveur revérifie que ce joueur est bien sur l'écran de félicitations
		partir()
	end
end)

-- Manette : le bouton est sélectionné d'office (à la souris, le cadre de sélection gênerait)
local function selectionnerBouton()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = boutonLobby
	end
end

-- La barre d'outils de Roblox passe au-dessus de tout écran : masquée pendant les félicitations
local sacAvant: boolean? = nil
local function masquerSac()
	if sacAvant == nil then
		sacAvant = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end
end
local function rendreSac()
	if sacAvant ~= nil then
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, sacAvant)
		sacAvant = nil
	end
end

local function arreterPoussiere()
	if battement then
		battement:Disconnect()
		battement = nil
	end
end

local function lancerPoussiere()
	arreterPoussiere()
	local t = 0
	battement = RunService.RenderStepped:Connect(function(dt)
		t += dt
		for _, g in grains do
			g.y -= g.vitesse * dt
			if g.y < -0.02 then
				g.y, g.x = 1.02, alea:NextNumber()
			end
			g.cadre.Position = UDim2.fromScale(g.x + 0.01 * math.sin(t * 0.8 + g.phase), g.y)
		end
	end)
end

-- Attend « duree » s ; faux si la séquence a été remplacée entre-temps
local function attendre(duree: number, maGeneration: number): boolean
	task.wait(duree)
	return generation == maGeneration
end

local function etatInitial(reduit: boolean)
	local visible = if reduit then 0 else 1
	for _, b in bougies do
		b.allumer(false, false)
	end
	masque.Size = UDim2.fromScale(1, if reduit then 1 else 0.02)
	for _, t in lignes do
		t.TextTransparency = visible
	end
	rang.TextTransparency = 1
	filet.BackgroundTransparency = visible
	sceau.Visible = reduit
	echelleSceau.Scale = 1
	boutonLobby.Visible = reduit
	boutonLobby.Active = true
	decompte.Text = ""
	depart.BackgroundTransparency = 1
	texteDepart.TextTransparency = 1
	for _, g in grains do
		g.cadre.Visible = not reduit
	end
end

local victoire = Evenements:WaitForChild("Victoire") :: RemoteEvent
victoire.OnClientEvent:Connect(function(duree: number, nomMode: string, viesRestantes: number?)
	generation += 1
	local maGeneration = generation
	choisi = false
	local reduit = GuiService.ReducedMotionEnabled or Reglages.REDUIRE_EFFETS == true
	local restantes = math.clamp(viesRestantes or 0, 0, #bougies)
	temps.Text = ("Temps : %d min %02d s"):format(duree // 60, math.floor(duree % 60))
	vies.Text = ("Vies restantes : %d sur %d"):format(restantes, #bougies)
	mode.Text = "Mode " .. nomMode
	rang.Text = ""
	etatInitial(reduit)
	preparerTeleport()
	masquerSac()
	plein.montrer()
	local fin = os.clock() + Reglages.DELAI_RETOUR_LOBBY

	-- décompte affiché (le serveur décide seul du départ)
	task.spawn(function()
		while generation == maGeneration and not choisi do
			local reste = math.max(0, math.ceil(fin - os.clock()))
			decompte.Text = if reste > 0 then ("Départ dans %d s"):format(reste) else TEXTE_DEPART
			if reste == 0 then
				partir()
				break
			end
			task.wait(0.25)
		end
	end)

	if reduit then
		for i = 1, restantes do
			bougies[i].allumer(true, false)
		end
		selectionnerBouton()
		return
	end

	lancerPoussiere()
	plein.groupe.GroupTransparency = 1
	tween(plein.groupe, FONDU_ENTREE, { GroupTransparency = 0 })
	if not attendre(FONDU_ENTREE, maGeneration) then
		return
	end
	for i = 1, restantes do
		bougies[i].allumer(true, true)
		if not attendre(PAS_BOUGIE, maGeneration) then
			return
		end
	end
	tween(masque, DUREE_DEROULE, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Quint)
	if not attendre(DUREE_DEROULE * 0.6, maGeneration) then
		return
	end
	for _, t in lignes do
		tween(t, 0.4, { TextTransparency = 0 })
		if t == sousTitre then
			tween(filet, 0.4, { BackgroundTransparency = 0 })
		end
		if not attendre(PAS_TEXTE, maGeneration) then
			return
		end
	end
	if rang.Text ~= "" then
		tween(rang, 0.4, { TextTransparency = 0 })
	end
	-- le sceau tombe sur le parchemin
	echelleSceau.Scale = 2.2
	sceau.Rotation = -25
	sceau.Visible = true
	tween(echelleSceau, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(sceau, 0.35, { Rotation = -8 }, Enum.EasingStyle.Back)
	if not attendre(0.4, maGeneration) then
		return
	end
	boutonLobby.ImageTransparency = 1
	libelle.TextTransparency = 1
	boutonLobby.Visible = true
	tween(boutonLobby, 0.4, { ImageTransparency = 0 })
	tween(libelle, 0.4, { TextTransparency = 0 })
	selectionnerBouton()
end)

-- Rang de l'équipe au tableau de son mode (peut arriver avant ou après la fin de l'animation)
local rangClassement = Evenements:WaitForChild("RangClassement") :: RemoteEvent
rangClassement.OnClientEvent:Connect(function(place: number, nomMode: string)
	if type(place) ~= "number" or not plein.ecran.Enabled then
		return
	end
	rang.Text = ("%s au classement %s"):format(if place == 1 then "1er" else place .. "e", tostring(nomMode))
	if boutonLobby.Visible then -- animation déjà finie : on le montre tout de suite
		tween(rang, 0.4, { TextTransparency = 0 })
	end
end)

-- Retour dans la cour sans téléportation (Studio) : le serveur envoie Respawn
local respawn = Evenements:WaitForChild("Respawn") :: RemoteEvent
respawn.OnClientEvent:Connect(function()
	if plein.ecran.Enabled then
		generation += 1
		arreterPoussiere()
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(plein.ecran) then
			GuiService.SelectedObject = nil
		end
		plein.cacher(Reglages.DUREE_FONDU_SORTIE)
		rendreSac()
	end
end)
