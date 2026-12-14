--!strict
--[[
	Rôle    : cinématique « le monstre est là », côté joueur seulement, au premier balai ramassé de la partie
	          (MonstreApparu, envoyé par MonstreIA avec la position de sa tête et son regard).
	          Caméra Scriptable et bandes noires (Interface/Cinematique), joueur figé : la caméra file vers sa
	          chambre, avance lentement vers son visage, deux yeux rouges s'allument, il crie (CRI_DETECTION) et
	          l'image tremble, puis retour sur le joueur et « Il t'a entendu… ».
	          Rien n'est décidé ici : le serveur fige le monstre pendant DUREE_CINEMATIQUE_MONSTRE (CinematiqueFin),
	          personne ne peut être attrapé. Les yeux rouges n'existent que chez ce joueur, pendant la cinématique
	          (le modèle garde ses yeux noirs, voir le coffre : Monstre.md).
	          Effets réduits (Reglages.REDUIRE_EFFETS ou ReducedMotion) : pas de secousse.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local GuiService = game:GetService("GuiService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Cinematique = require(script.Parent:WaitForChild("Interface"):WaitForChild("Cinematique") :: ModuleScript) :: any
local Lecteur = require(script.Parent:WaitForChild("Audio"):WaitForChild("Lecteur") :: ModuleScript) :: any
local Notification = require(script.Parent:WaitForChild("Outils"):WaitForChild("Notification") :: ModuleScript) :: any

local joueur = Players.LocalPlayer
local camera = workspace.CurrentCamera

local ROUGE = Color3.fromRGB(255, 25, 15)
-- place des yeux dans les orbites du modèle, depuis le centre de la pièce « Tete » (réglé sur capture le 2026-12-14)
local ECART_YEUX = 0.25     -- studs de côté
local HAUT_YEUX = 0.45      -- studs au-dessus
local AVANT_YEUX = 0.85     -- studs devant (surface du visage)
local DISTANCE_LOIN = 10    -- studs : premier plan, le corps entier
local DISTANCE_PRES = 4.5   -- studs : fin de l'avancée, le visage
local FORCE_SECOUSSE = 0.035 -- radians

local function oeil(position: Vector3): Part
	local p = Instance.new("Part")
	p.Name = "OeilRouge"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Material = Enum.Material.Neon
	p.Color = ROUGE
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(position)
	local l = Instance.new("PointLight")
	l.Color = ROUGE
	l.Range = 6
	l.Brightness = 0
	l.Parent = p
	p.Parent = camera -- local : seul ce joueur le voit
	return p
end

local function cinematique(tete: Vector3, regard: Vector3)
	if Cinematique.enCours() then
		return
	end
	task.spawn(pcall, joueur.RequestStreamAroundAsync, joueur, tete, 3)
	local devant = Vector3.new(regard.X, 0, regard.Z)
	devant = if devant.Magnitude > 0.01 then devant.Unit else Vector3.zAxis
	local droite = devant:Cross(Vector3.yAxis)
	local vise = tete - Vector3.new(0, 1, 0)

	if not Cinematique.commencer() then
		return
	end
	Cinematique.camera(CFrame.lookAt(tete + devant * DISTANCE_LOIN + Vector3.new(0, 0.5, 0), vise), Reglages.CINE_MONSTRE_ALLER)

	-- avancée lente ; les yeux s'allument pendant ce temps
	local yeux = {
		oeil(tete + Vector3.new(0, HAUT_YEUX, 0) + devant * AVANT_YEUX + droite * ECART_YEUX),
		oeil(tete + Vector3.new(0, HAUT_YEUX, 0) + devant * AVANT_YEUX - droite * ECART_YEUX),
	}
	local allumage = TweenInfo.new(Reglages.CINE_MONSTRE_APPROCHE * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, o in yeux do
		TweenService:Create(o, allumage, { Transparency = 0 }):Play()
		TweenService:Create(o:FindFirstChildOfClass("PointLight") :: PointLight, allumage, { Brightness = 3 }):Play()
	end
	Cinematique.camera(CFrame.lookAt(tete + devant * DISTANCE_PRES + Vector3.new(0, 0.6, 0), tete + Vector3.new(0, 0.5, 0)), Reglages.CINE_MONSTRE_APPROCHE, Enum.EasingStyle.Sine)

	-- cri et secousse
	local cri = Lecteur.creer("CRI_DETECTION", Lecteur.Effets, yeux[1], { Volume = 1 })
	if cri then
		cri:Play()
		Debris:AddItem(cri, 6)
	end
	local base = camera.CFrame
	local calme = Reglages.REDUIRE_EFFETS or GuiService.ReducedMotionEnabled
	local debut = os.clock()
	local secousse = RunService.RenderStepped:Connect(function()
		if calme then
			return
		end
		local f = FORCE_SECOUSSE * (1 - (os.clock() - debut) / Reglages.CINE_MONSTRE_CRI)
		camera.CFrame = base * CFrame.Angles((math.random() - 0.5) * f, (math.random() - 0.5) * f, (math.random() - 0.5) * f)
	end)
	task.wait(Reglages.CINE_MONSTRE_CRI)
	secousse:Disconnect()

	Cinematique.finir(Reglages.CINE_MONSTRE_RETOUR)
	for _, o in yeux do
		o:Destroy()
	end
	Notification.afficher("Il t'a entendu…", 4)
end

local evenement = ReplicatedStorage:WaitForChild("Evenements"):WaitForChild("MonstreApparu") :: RemoteEvent
evenement.OnClientEvent:Connect(function(tete: unknown, regard: unknown)
	if typeof(tete) == "Vector3" and typeof(regard) == "Vector3" then
		cinematique(tete, regard)
	end
end)
