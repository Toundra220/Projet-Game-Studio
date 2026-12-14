--!strict
--[[
	Rôle    : outils communs des cinématiques côté joueur (clé, monstre, arrivée) : caméra Scriptable,
	          bandes noires, joueur figé (racine ancrée chez lui, comme dans l'intro : la place n'a pas
	          de PlayerModule), puis retour propre sur le joueur.
	          Purement visuel : c'est le serveur qui protège le joueur (monstre figé, voir CinematiqueFin).
	          Une seule cinématique à la fois ; si le personnage disparaît (mort, départ), tout est rendu
	          tout de suite (caméra, contrôles, bandes).
	          API : commencer() -> boolean, camera(cframe, duree) (attend la fin), finir(dureeRetour),
	                enCours() -> boolean
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local joueur = Players.LocalPlayer

local HAUTEUR_BANDE = 0.11 -- part de l'écran, en haut et en bas
local FONDU_BANDES = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local ecran = Instance.new("ScreenGui")
ecran.Name = "Cinematique"
ecran.ResetOnSpawn = false
ecran.IgnoreGuiInset = true
ecran.DisplayOrder = 50 -- au-dessus du HUD, sous le screamer
ecran.Enabled = false
local function bande(nom: string, ancre: number): Frame
	local f = Instance.new("Frame")
	f.Name = nom
	f.AnchorPoint = Vector2.new(0, ancre)
	f.Position = UDim2.fromScale(0, ancre)
	f.Size = UDim2.fromScale(1, 0)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = ecran
	return f
end
local haut = bande("Haut", 0)
local bas = bande("Bas", 1)
-- voile noir pour couper d'un plan à l'autre quand un mur sépare la caméra de sa destination
local noir = bande("Noir", 0)
noir.Size = UDim2.fromScale(1, 1)
noir.BackgroundTransparency = 1
noir.ZIndex = 0
ecran.Parent = joueur:WaitForChild("PlayerGui")

local actif = false
local personnage: Model? = nil
local racineFigee: BasePart? = nil -- joueur figé comme dans l'intro : racine ancrée chez lui (il simule son personnage)
local ancrageAvant = false
local decalage: CFrame? = nil -- caméra vue depuis la racine au début : on y revient à la fin
local surveillance: RBXScriptConnection? = nil
local tweenCamera: Tween? = nil

local Cinematique = {}

function Cinematique.enCours(): boolean
	return actif
end

local function rendre()
	if surveillance then
		surveillance:Disconnect()
		surveillance = nil
	end
	if tweenCamera then
		tweenCamera:Cancel()
		tweenCamera = nil
	end
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	noir.BackgroundTransparency = 1
	if racineFigee and racineFigee.Parent then
		racineFigee.Anchored = ancrageAvant
	end
	racineFigee = nil
	TweenService:Create(haut, FONDU_BANDES, { Size = UDim2.fromScale(1, 0) }):Play()
	TweenService:Create(bas, FONDU_BANDES, { Size = UDim2.fromScale(1, 0) }):Play()
	task.delay(FONDU_BANDES.Time, function()
		if not actif then
			ecran.Enabled = false
		end
	end)
	actif = false
end

-- Vrai si la cinématique a pu commencer (pas de personnage ou déjà une en cours : faux)
function Cinematique.commencer(): boolean
	local perso = joueur.Character
	local racine = perso and perso:FindFirstChild("HumanoidRootPart")
	if actif or not (perso and racine and racine:IsA("BasePart")) then
		return false
	end
	actif = true
	personnage = perso
	local camera = workspace.CurrentCamera
	decalage = racine.CFrame:ToObjectSpace(camera.CFrame)
	camera.CameraType = Enum.CameraType.Scriptable
	racineFigee = racine
	ancrageAvant = racine.Anchored
	racine.AssemblyLinearVelocity = Vector3.zero
	racine.Anchored = true
	ecran.Enabled = true
	TweenService:Create(haut, FONDU_BANDES, { Size = UDim2.fromScale(1, HAUTEUR_BANDE) }):Play()
	TweenService:Create(bas, FONDU_BANDES, { Size = UDim2.fromScale(1, HAUTEUR_BANDE) }):Play()
	-- mort ou départ pendant la séquence : on rend tout de suite la main
	surveillance = perso.AncestryChanged:Connect(function()
		if not perso:IsDescendantOf(workspace) and actif then
			rendre()
		end
	end)
	return true
end

local function attendre(t: Tween)
	tweenCamera = t
	t:Play()
	t.Completed:Wait()
	if tweenCamera == t then
		tweenCamera = nil
	end
end

-- Vrai si un mur (ou un sol) coupe la ligne entre deux points ; les personnages ne comptent pas
local function bloque(de: Vector3, a: Vector3): boolean
	local exclus = {}
	for _, j in Players:GetPlayers() do
		if j.Character then
			table.insert(exclus, j.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclus
	return workspace:Raycast(de, a - de, params) ~= nil
end

-- Déplace la caméra et attend la fin (rend la main tout de suite si la cinématique a été coupée).
-- Si un mur est sur le trajet, la caméra ne le traverse pas : fondu au noir, coupe, fondu de retour.
function Cinematique.camera(cible: CFrame, duree: number, style: Enum.EasingStyle?)
	if not actif then
		return
	end
	local camera = workspace.CurrentCamera
	if bloque(camera.CFrame.Position, cible.Position) then
		local demi = TweenInfo.new(math.min(duree / 2, 0.35), Enum.EasingStyle.Quad)
		attendre(TweenService:Create(noir, demi, { BackgroundTransparency = 0 }))
		if not actif then
			return
		end
		camera.CFrame = cible
		task.wait(math.max(duree - 2 * demi.Time, 0))
		if actif then
			attendre(TweenService:Create(noir, demi, { BackgroundTransparency = 1 }))
		end
		return
	end
	local t = TweenService:Create(camera, TweenInfo.new(duree, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = cible })
	attendre(t)
end

-- Retour rapide sur le joueur (même cadrage qu'au début), puis la main lui est rendue
function Cinematique.finir(dureeRetour: number)
	if not actif then
		return
	end
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	if racine and racine:IsA("BasePart") and decalage then
		Cinematique.camera(racine.CFrame * decalage, dureeRetour, Enum.EasingStyle.Quad)
	end
	if actif then
		rendre()
	end
end

return Cinematique
