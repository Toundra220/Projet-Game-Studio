--!strict
--[[
	Rôle    : effet « trésor » de la clé et retours sur la porte, côté joueur seulement.
	          - Clé posée (tag CleManoir, Cle.server) : lueur dorée qui scintille, pluie d'étincelles,
	            colonne de lumière, carillon 3D répété, lent flottement.
	          - Clé ramassée (attribut Cle du Player, écrit par le serveur) : gerbe d'or autour du joueur,
	            carillon plus fort et plus long, voile doré, nouvel objectif.
	          - Devant la porte d'entrée sans la clé : « fermée à clé ».
	          Rien n'est décidé ici : apparition, ramassage et victoire restent côté serveur.
	          Son : « electronicpingshort » fourni avec Roblox, joué en arpège (aucun asset à uploader).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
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

local joueur = Players.LocalPlayer

local OR = Color3.fromRGB(255, 205, 90)
local OR_PALE = Color3.fromRGB(255, 240, 185)
local ETINCELLE = "rbxasset://textures/particles/sparkles_main.dds"
local SON_CARILLON = "rbxasset://sounds/electronicpingshort.wav"
local ARPEGE = { 1, 1.26, 1.5, 2 }          -- accord majeur (vitesses de lecture)
local ARPEGE_PRISE = { 1, 1.26, 1.5, 2, 2.52, 3 }
local PERIODE_CARILLON = 2.5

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

	-- Ancre fixe : colonne de lumière et étincelles ne bougent pas avec le flottement
	local ancre = Instance.new("Part")
	ancre.Name = "AncreTresor"
	ancre.Anchored = true
	ancre.CanCollide = false
	ancre.CanQuery = false
	ancre.CanTouch = false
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

-- ===== La clé ramassée : l'effet s'intensifie =====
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

local function celebrer()
	Notification.afficher("Tu as la clé ! Rejoindre la porte d'entrée.", 5)
	carillon(SoundService, ARPEGE_PRISE, 0.7)

	-- un seul voile doux (pas un flash répété), supprimé si le joueur réduit les effets
	if not (Reglages.REDUIRE_EFFETS or GuiService.ReducedMotionEnabled) then
		voile.BackgroundTransparency = 0.55
		TweenService:Create(voile, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end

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

joueur:GetAttributeChangedSignal("Cle"):Connect(function()
	if joueur:GetAttribute("Cle") == true then
		celebrer()
	end
end)

-- ===== Tout est propre : la clé vient d'apparaître =====
task.spawn(function()
	local taches = workspace:WaitForChild("Taches")
	taches:GetAttributeChangedSignal("Restantes"):Connect(function()
		if taches:GetAttribute("Restantes") == 0 then
			Notification.afficher("Tout est propre... Une clé dorée brille quelque part.", 5)
		end
	end)
end)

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
