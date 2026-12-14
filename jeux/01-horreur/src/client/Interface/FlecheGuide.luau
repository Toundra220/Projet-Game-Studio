--!strict
--[[
	Rôle    : flèche dorée au-dessus du joueur qui pointe vers une cible (porte d'entrée, plus tard
	          dernière tache), visible à travers les murs, mise à jour à chaque image, avec un nom sous
	          la flèche. Purement visuel : c'est l'appelant qui décide quand la montrer.
	          API : viser(cible: (() -> Vector3?)?, texte: string?) ; nil = cacher.
	          La fonction cible est relue à chaque image : si elle renvoie nil, la flèche se cache.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))

local joueur = Players.LocalPlayer
local OR = Color3.fromRGB(255, 205, 90)

-- Support invisible (local, dans la caméra) qui porte la flèche dessinée par des adornments
local support = Instance.new("Part")
support.Name = "FlecheGuide"
support.Anchored = true
support.CanCollide = false
support.CanQuery = false
support.CanTouch = false
support.Transparency = 1
support.Size = Vector3.new(0.2, 0.2, 0.2)

-- La flèche est dessinée le long de -Z du support (son « devant », comme CFrame.lookAt)
local function adornment(classe: string, proprietes: { [string]: any }): HandleAdornment
	local a = Instance.new(classe) :: HandleAdornment
	a.Adornee = support
	a.AlwaysOnTop = true -- visible à travers les murs et le personnage
	a.ZIndex = 1
	a.Color3 = OR
	a.Transparency = 0.15
	for nom, valeur in proprietes do
		(a :: any)[nom] = valeur
	end
	a.Parent = support
	return a
end
-- les adornments cylindre et cône sont orientés selon leur axe Z
adornment("CylinderHandleAdornment", { Radius = 0.13, Height = 1.3, CFrame = CFrame.new(0, 0, 0.35) })
adornment("ConeHandleAdornment", { Radius = 0.38, Height = 0.75, CFrame = CFrame.new(0, 0, -0.3) * CFrame.Angles(math.pi, 0, 0) })

local etiquette = Instance.new("BillboardGui")
etiquette.Size = UDim2.fromOffset(160, 24)
etiquette.StudsOffset = Vector3.new(0, -0.7, 0)
etiquette.AlwaysOnTop = true
etiquette.Adornee = support
local texte = Instance.new("TextLabel")
texte.Size = UDim2.fromScale(1, 1)
texte.BackgroundTransparency = 1
texte.Font = Enum.Font.Garamond
texte.TextScaled = true
texte.TextColor3 = Color3.fromRGB(255, 236, 205)
texte.TextStrokeTransparency = 0.4
texte.Parent = etiquette
etiquette.Parent = support

local cibleCourante: (() -> Vector3?)? = nil
local lien: RBXScriptConnection? = nil
local temps = 0

local function cacher()
	if lien then
		lien:Disconnect()
		lien = nil
	end
	support.Parent = nil
end

local FlecheGuide = {}

function FlecheGuide.viser(cible: (() -> Vector3?)?, nom: string?)
	cibleCourante = cible
	texte.Text = nom or ""
	if not cible then
		cacher()
		return
	end
	if lien then
		return
	end
	lien = RunService.RenderStepped:Connect(function(dt)
		temps += dt
		local perso = joueur.Character
		local racine = perso and perso:FindFirstChild("HumanoidRootPart")
		local but = cibleCourante and cibleCourante()
		if not (racine and racine:IsA("BasePart") and but) then
			support.Parent = nil
			return
		end
		local balancement = if GuiService.ReducedMotionEnabled then 0 else 0.15 * math.sin(temps * 2.5)
		local origine = racine.Position + Vector3.new(0, Reglages.FLECHE_HAUTEUR + balancement, 0)
		local plat = Vector3.new(but.X - origine.X, 0, but.Z - origine.Z)
		if plat.Magnitude < 0.5 then
			support.Parent = nil -- arrivé : plus de direction à montrer
			return
		end
		support.CFrame = CFrame.lookAt(origine, origine + plat)
		support.Parent = workspace.CurrentCamera
	end)
end

return FlecheGuide
