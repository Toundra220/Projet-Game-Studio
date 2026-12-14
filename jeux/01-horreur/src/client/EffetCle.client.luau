--!strict
--[[
	Rôle    : effet « trésor » de la clé et retours sur la porte, côté joueur seulement.
	          - Apparition (CleApparue, envoyé par Cle.server) : cinématique. La caméra file vers la clé,
	            une colonne de lumière chaude descend du plafond au sol, flash, la clé apparaît (taille
	            0 -> 1), on la regarde, puis retour sur le joueur et « Une clé est apparue… ».
	            Tant que le flash n'a pas eu lieu, la clé reçue du serveur reste cachée chez ce joueur.
	          - Clé posée (tag CleManoir, Cle.server) : lueur dorée qui scintille, pluie d'étincelles,
	            colonne de lumière, carillon 3D répété, lent flottement.
	          - Clé ramassée (attribut Cle du Player, écrit par le serveur) : gerbe d'or autour du joueur,
	            carillon plus fort et plus long, voile doré, nouvel objectif, flèche vers la porte d'entrée.
	          - Devant la porte d'entrée sans la clé : « fermée à clé ».
	          Rien n'est décidé ici : apparition, ramassage, victoire et monstre figé restent côté serveur.
	          Sons : « electronicpingshort » fourni avec Roblox (carillon) ; APPARITION_CLE (Shared/Sons, à fournir).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10 (modifié : 2026-12-14, cinématique d'apparition, flèche vers la porte)
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Lecteur = require(script.Parent:WaitForChild("Audio"):WaitForChild("Lecteur") :: ModuleScript) :: any
local Notification = require(script.Parent:WaitForChild("Outils"):WaitForChild("Notification") :: ModuleScript) :: any
local Cinematique = require(script.Parent:WaitForChild("Interface"):WaitForChild("Cinematique") :: ModuleScript) :: any
local FlecheGuide = require(script.Parent:WaitForChild("Interface"):WaitForChild("FlecheGuide") :: ModuleScript) :: any
local Evenements = ReplicatedStorage:WaitForChild("Evenements")

local joueur = Players.LocalPlayer

local OR = Color3.fromRGB(255, 205, 90)
local OR_PALE = Color3.fromRGB(255, 240, 185)
local LUMIERE_CHAUDE = Color3.fromRGB(255, 205, 130)
local DIAMETRE_COLONNE = 2.2
local ETINCELLE = "rbxasset://textures/particles/sparkles_main.dds"
local SON_CARILLON = "rbxasset://sounds/electronicpingshort.wav"
local ARPEGE = { 1, 1.26, 1.5, 2 }          -- accord majeur (vitesses de lecture)
local ARPEGE_PRISE = { 1, 1.26, 1.5, 2, 2.52, 3 }
local PERIODE_CARILLON = 2.5
local DISTANCE_VUE = 10   -- studs entre la caméra et la clé pendant la cinématique
local HAUTEUR_VUE = 3.5

local effetsReduits = Reglages.REDUIRE_EFFETS or GuiService.ReducedMotionEnabled

local function carillon(parent: Instance, notes: { number }, volume: number)
	for i, note in notes do
		task.delay((i - 1) * 0.09, function()
			if not parent.Parent then
				return
			end
			local son = Instance.new("Sound")
			son.SoundId = SON_CARILLON
			son.PlaybackSpeed = note
			son.Volume = volume
			son.RollOffMinDistance = 8
			son.RollOffMaxDistance = 70
			son.SoundGroup = Lecteur.Effets
			local echo = Instance.new("ReverbSoundEffect")
			echo.DecayTime = 2.5
			echo.Parent = son
			son.Parent = parent
			son:Play()
			task.delay(3, son.Destroy, son)
		end)
	end
end

local function etincelles(parent: Instance, taux: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "EtincellesOr"
	e.Texture = ETINCELLE
	e.Color = ColorSequence.new(OR_PALE, OR)
	e.LightEmission = 1
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(0.8, 2.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 1.2, 0) -- les étincelles remontent
	e.Rate = taux
	e.Parent = parent
	return e
end

local function lueur(parent: Instance, portee: number, force: number): PointLight
	local l = Instance.new("PointLight")
	l.Name = "LueurOr"
	l.Color = OR
	l.Range = portee
	l.Brightness = force
	l.Parent = parent
	return l
end

local function partieDecor(nom: string): Part
	local p = Instance.new("Part")
	p.Name = nom
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- ===== Écran : voile doré (prise) et flash blanc (apparition) =====
local ecran = Instance.new("ScreenGui")
ecran.Name = "VoileOr"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 4 -- sous le HUD
ecran.ScreenInsets = Enum.ScreenInsets.None
local voile = Instance.new("Frame")
voile.Size = UDim2.fromScale(1, 1)
voile.BackgroundColor3 = OR
voile.BackgroundTransparency = 1
voile.BorderSizePixel = 0
voile.Parent = ecran
ecran.Parent = joueur:WaitForChild("PlayerGui")

-- un seul voile doux (pas un flash répété), supprimé si le joueur réduit les effets
local function voiler(couleur: Color3, depart: number, duree: number)
	if effetsReduits then
		return
	end
	voile.BackgroundColor3 = couleur
	voile.BackgroundTransparency = depart
	TweenService:Create(voile, TweenInfo.new(duree, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end

-- ===== Apparition : la clé reste cachée chez ce joueur jusqu'au flash =====
type Apparition = { position: Vector3, flash: boolean }
local derniereApparition: Apparition? = nil

local function cacher(cle: Model): number
	local echelle = cle:GetScale()
	cle:ScaleTo(echelle * 0.01)
	for _, d in cle:GetDescendants() do
		if d:IsA("Light") or d:IsA("Highlight") then
			d.Enabled = false
		end
	end
	return echelle
end

local function reveler(cle: Model, echelle: number)
	for _, d in cle:GetDescendants() do
		if d:IsA("Light") or d:IsA("Highlight") then
			d.Enabled = true
		end
	end
	local valeur = Instance.new("NumberValue")
	valeur.Value = 0.01
	valeur.Changed:Connect(function(v)
		if cle.Parent then
			cle:ScaleTo(echelle * math.max(v, 0.01))
		end
	end)
	local t = TweenService:Create(valeur, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	t.Completed:Once(function()
		valeur:Destroy()
	end)
	t:Play()
end

-- ===== La clé posée =====
local function decorer(cle: Instance)
	if not cle:IsA("Model") then
		return
	end
	local coeur = cle.PrimaryPart or cle:WaitForChild("body", 5) and cle:FindFirstChildWhichIsA("BasePart", true)
	if not coeur then
		return
	end
	local depart = cle:GetPivot()
	local position = depart.Position

	-- Clé toute neuve (cinématique en cours) : cachée jusqu'au flash de la cinématique, ou jusqu'à la
	-- fin prévue si ce joueur ne la voit pas (événement perdu, joueur pas encore en jeu)
	local fin = workspace:GetAttribute("CinematiqueFin")
	if type(fin) == "number" and workspace:GetServerTimeNow() < fin then
		local echelle = cacher(cle)
		while cle.Parent and workspace:GetServerTimeNow() < fin do
			local a = derniereApparition
			if a and a.flash and (a.position - position).Magnitude < 2 then
				break
			end
			task.wait()
		end
		if not cle.Parent then
			return
		end
		reveler(cle, echelle)
	end

	-- Ancre fixe : colonne de lumière et étincelles ne bougent pas avec le flottement
	local ancre = partieDecor("AncreTresor")
	ancre.Transparency = 1
	ancre.Size = Vector3.new(2, 2, 2)
	ancre.Position = position
	ancre.Parent = workspace

	etincelles(ancre, 22)
	local lumiere = lueur(ancre, 20, 2)

	local bas = Instance.new("Attachment")
	bas.Position = Vector3.new(0, -Reglages.HAUTEUR_CLE, 0)
	bas.Parent = ancre
	local haut = Instance.new("Attachment")
	haut.Position = Vector3.new(0, 9, 0)
	haut.Parent = ancre
	local colonne = Instance.new("Beam")
	colonne.Attachment0 = bas
	colonne.Attachment1 = haut
	colonne.Color = ColorSequence.new(OR)
	colonne.LightEmission = 1
	colonne.Width0 = 1.1
	colonne.Width1 = 0.3
	colonne.FaceCamera = true
	colonne.Transparency = NumberSequence.new(0.8, 1)
	colonne.Parent = ancre

	local connexion: RBXScriptConnection
	local temps, prochainCarillon = 0, 0
	connexion = RunService.RenderStepped:Connect(function(dt)
		if not cle.Parent then
			connexion:Disconnect()
			ancre:Destroy()
			return
		end
		temps += dt
		-- scintillement : deux ondes lentes (jamais plus de 3 éclats par seconde)
		lumiere.Brightness = 2 + 0.7 * math.sin(temps * 3) + 0.4 * math.sin(temps * 7.3)
		if not GuiService.ReducedMotionEnabled then
			cle:PivotTo(CFrame.new(position + Vector3.yAxis * 0.35 * math.sin(temps * 1.8))
				* CFrame.Angles(0, temps * 0.9, 0) * depart.Rotation)
		end
		if temps >= prochainCarillon then
			prochainCarillon = temps + PERIODE_CARILLON
			carillon(ancre, ARPEGE, 0.25)
		end
	end)
end

CollectionService:GetInstanceAddedSignal("CleManoir"):Connect(decorer)
for _, cle in CollectionService:GetTagged("CleManoir") do
	task.spawn(decorer, cle)
end

-- ===== Cinématique d'apparition =====
local function rayons(): RaycastParams
	local exclus: { Instance } = CollectionService:GetTagged("CleManoir")
	for _, j in Players:GetPlayers() do
		if j.Character then
			table.insert(exclus, j.Character)
		end
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = exclus
	return p
end

-- Point de vue dégagé autour de la clé, en commençant par le côté d'où vient la caméra
local function pointDeVue(position: Vector3, params: RaycastParams): Vector3
	local cote = workspace.CurrentCamera.CFrame.Position - position
	cote = Vector3.new(cote.X, 0, cote.Z)
	local angle0 = if cote.Magnitude > 0.1 then math.atan2(cote.Z, cote.X) else 0
	local meilleur, meilleureDistance = position + Vector3.new(DISTANCE_VUE, HAUTEUR_VUE, 0), -1
	for i = 0, 7 do
		local angle = angle0 + i * math.pi / 4
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local but = direction * DISTANCE_VUE + Vector3.new(0, HAUTEUR_VUE, 0)
		local touche = workspace:Raycast(position, but, params)
		local distance = if touche then touche.Distance - 1 else DISTANCE_VUE
		if distance >= DISTANCE_VUE - 0.5 then
			return position + but
		end
		if distance > meilleureDistance then
			meilleur, meilleureDistance = position + but.Unit * math.max(distance, 3), distance
		end
	end
	return meilleur
end

local function cinematiqueCle(position: Vector3)
	local apparition: Apparition = { position = position, flash = false }
	derniereApparition = apparition
	-- la clé est souvent loin du joueur : on demande au serveur d'envoyer ce coin du manoir
	task.spawn(pcall, joueur.RequestStreamAroundAsync, joueur, position, 3)

	local params = rayons()
	local dessous = workspace:Raycast(position, Vector3.new(0, -20, 0), params)
	local dessus = workspace:Raycast(position, Vector3.new(0, 30, 0), params)
	local yBas = if dessous then dessous.Position.Y else position.Y - Reglages.HAUTEUR_CLE
	local yHaut = if dessus then dessus.Position.Y else position.Y + 14
	local hauteur = yHaut - yBas

	local filmee = Cinematique.commencer()
	if filmee then
		Cinematique.camera(CFrame.lookAt(pointDeVue(position, params), position), Reglages.CINE_CLE_ALLER)
	end

	-- La colonne de lumière descend du plafond : sa base grandit vers le bas, son haut reste collé au plafond
	local colonne = partieDecor("ColonneCle")
	colonne.Shape = Enum.PartType.Cylinder
	colonne.Material = Enum.Material.Neon
	colonne.Color = LUMIERE_CHAUDE
	colonne.Transparency = 0.84 -- lueur douce, on voit la pièce à travers
	local axe = CFrame.Angles(0, 0, math.pi / 2) -- l'axe d'un cylindre est X : on le met debout
	colonne.Size = Vector3.new(0.05, DIAMETRE_COLONNE, DIAMETRE_COLONNE)
	colonne.CFrame = CFrame.new(position.X, yHaut, position.Z) * axe
	local halo = lueur(colonne, 18, 1.2)
	halo.Color = LUMIERE_CHAUDE
	local poussiere = etincelles(colonne, 18)
	poussiere.Color = ColorSequence.new(Color3.new(1, 1, 1), LUMIERE_CHAUDE)
	poussiere.Acceleration = Vector3.new(0, -3, 0) -- de la poussière de lumière qui tombe
	poussiere.Speed = NumberRange.new(0.3, 1)
	colonne.Parent = workspace

	local descente = TweenInfo.new(Reglages.CINE_CLE_DESCENTE, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	TweenService:Create(colonne, descente, {
		Size = Vector3.new(hauteur, DIAMETRE_COLONNE, DIAMETRE_COLONNE),
		CFrame = CFrame.new(position.X, yHaut - hauteur / 2, position.Z) * axe,
	}):Play()
	task.wait(Reglages.CINE_CLE_DESCENTE)

	-- La lumière touche le sol : flash, éclat, son, la clé apparaît (voir decorer)
	apparition.flash = true
	halo.Brightness = if effetsReduits then 3 else 8
	halo.Range = 26
	TweenService:Create(halo, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 1.5, Range = 18 }):Play()
	local eclat = etincelles(colonne, 0)
	eclat.Speed = NumberRange.new(6, 12)
	eclat.Drag = 4
	eclat.Acceleration = Vector3.zero
	eclat:Emit(if effetsReduits then 15 else 45)
	voiler(Color3.new(1, 1, 1), 0.45, 0.25)
	local son = Lecteur.creer("APPARITION_CLE", Lecteur.Effets, colonne, { RollOffMaxDistance = 120 })
	if son then
		son:Play()
	end

	-- On regarde la clé en s'approchant doucement, pendant que la colonne se dissipe en ~1 s
	if filmee then
		local camera = workspace.CurrentCamera
		local proche = camera.CFrame.Position:Lerp(position, 0.2)
		TweenService:Create(camera, TweenInfo.new(Reglages.CINE_CLE_POSE, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(proche, position) }):Play()
	end
	task.delay(Reglages.CINE_CLE_POSE - 0.6, function()
		poussiere.Enabled = false
		TweenService:Create(colonne, TweenInfo.new(1), { Transparency = 1 }):Play()
		TweenService:Create(halo, TweenInfo.new(1), { Brightness = 0 }):Play()
		task.delay(1.6, colonne.Destroy, colonne)
	end)
	task.wait(Reglages.CINE_CLE_POSE)

	if filmee then
		Cinematique.finir(Reglages.CINE_CLE_RETOUR)
	end
	Notification.afficher("Une clé est apparue… Trouve-la.", 4)
end

;(Evenements:WaitForChild("CleApparue") :: RemoteEvent).OnClientEvent:Connect(function(position: unknown)
	if typeof(position) == "Vector3" then
		cinematiqueCle(position :: Vector3)
	end
end)

-- ===== La clé ramassée : l'effet s'intensifie, la flèche montre la porte =====
local function positionPorte(): Vector3?
	local p = workspace:GetAttribute("PositionPorte") -- écrit par Vies.server
	return if typeof(p) == "Vector3" then p else nil
end

local function celebrer()
	Notification.afficher("Tu as la clé ! Rejoins la porte d'entrée.", 5)
	carillon(SoundService, ARPEGE_PRISE, 0.7)
	voiler(OR, 0.55, 1.6)

	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if racine then
		local gerbe = etincelles(racine, 0)
		gerbe.Speed = NumberRange.new(6, 14)
		gerbe.Drag = 3
		gerbe:Emit(140)
		local eclat = lueur(racine, 30, 5)
		TweenService:Create(eclat, TweenInfo.new(4), { Brightness = 0, Range = 8 }):Play()
		task.delay(4.1, function()
			eclat:Destroy()
			gerbe:Destroy()
		end)
	end
end

local function surCle()
	if joueur:GetAttribute("Cle") == true then
		celebrer()
		FlecheGuide.viser(positionPorte, "Porte d'entrée")
	else
		FlecheGuide.viser(nil)
	end
end
joueur:GetAttributeChangedSignal("Cle"):Connect(surCle)

-- ===== La porte sans la clé =====
task.spawn(function()
	local porte: Instance? = nil
	local devant = false
	while true do
		task.wait(0.3)
		porte = porte or workspace:FindFirstChild("PorteEntree", true)
		local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
		if not (porte and porte:IsA("Model") and racine and racine:IsA("BasePart")) then
			continue
		end
		local cadre, taille = porte:GetBoundingBox()
		local p = cadre:PointToObjectSpace(racine.Position)
		local pres = math.abs(p.X) <= taille.X / 2 and math.abs(p.Y) <= taille.Y / 2 and math.abs(p.Z) <= Reglages.DISTANCE_PORTE
		if pres and not devant and joueur:GetAttribute("EnJeu") == true and joueur:GetAttribute("Cle") ~= true then
			Notification.afficher("La porte est fermée à clé.")
		end
		devant = pres
	end
end)
