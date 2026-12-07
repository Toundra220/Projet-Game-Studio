--!strict
--[[
	Rôle    : affiche un court message en bas de l'écran (« Tu as ramassé le balai. »).
	          Une seule ScreenGui, créée au premier appel. Un nouveau message remplace
	          l'ancien. Un compteur de génération empêche un ancien délai d'effacer un
	          message plus récent.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-24
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local DUREE_DEFAUT = 2.5
local DUREE_FONDU = 0.25
local INFO_FONDU = TweenInfo.new(DUREE_FONDU, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Notification = {}

local ecran: ScreenGui? = nil
local etiquette: TextLabel? = nil
local generation = 0
local tweenEnCours: Tween? = nil

local function creerInterface(): (ScreenGui, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "NotificationOutils"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 10

	-- petit parchemin (9-slice) derrière le texte ; son opacité suit celle du texte
	local texte = Instance.new("TextLabel")
	texte.Name = "Message"
	texte.AnchorPoint = Vector2.new(0.5, 1)
	texte.Position = UDim2.new(0.5, 0, 0.85, 0)
	texte.Size = UDim2.fromScale(0.4, 0.07)
	texte.BackgroundTransparency = 1
	texte.TextTransparency = 1
	texte.TextColor3 = Color3.fromRGB(48, 30, 22)
	texte.Font = Enum.Font.Garamond
	texte.ZIndex = 2
	texte.TextScaled = true
	texte.Text = ""
	texte.Parent = gui

	local contrainte = Instance.new("UISizeConstraint")
	contrainte.MinSize = Vector2.new(200, 32)
	contrainte.MaxSize = Vector2.new(560, 56)
	contrainte.Parent = texte

	local fond = Instance.new("ImageLabel")
	fond.Name = "Fond"
	fond.AnchorPoint = Vector2.new(0.5, 0.5)
	fond.Position = UDim2.fromScale(0.5, 0.5)
	fond.Size = UDim2.new(1, 56, 1, 24)
	fond.BackgroundTransparency = 1
	fond.Image = "rbxassetid://75709046270365"
	fond.ImageTransparency = 1
	fond.ScaleType = Enum.ScaleType.Slice
	fond.SliceCenter = Rect.new(70, 40, 312, 81)
	fond.SliceScale = 0.55
	-- frère du texte (et non enfant : un enfant serait dessiné par-dessus lui)
	fond.Position = texte.Position - UDim2.fromScale(0, 0.035)
	fond.Size = UDim2.new(0.4, 56, 0.07, 24)
	local bornes = Instance.new("UISizeConstraint")
	bornes.MinSize = Vector2.new(256, 56)
	bornes.MaxSize = Vector2.new(616, 80)
	bornes.Parent = fond
	fond.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, texte
end

-- Fondu vers une transparence donnée (annule le fondu précédent)
local function fondu(texte: TextLabel, texteDest: number)
	if tweenEnCours then
		tweenEnCours:Cancel()
	end
	local fond = texte.Parent and texte.Parent:FindFirstChild("Fond")
	if fond then
		TweenService:Create(fond, INFO_FONDU, { ImageTransparency = texteDest }):Play()
	end
	local tween = TweenService:Create(texte, INFO_FONDU, { TextTransparency = texteDest })
	tweenEnCours = tween
	tween:Play()
end

function Notification.afficher(message: string, duree: number?)
	if message == "" then
		return
	end
	-- recrée l'interface si elle a disparu (ex. détruite)
	if not ecran or not etiquette or not ecran.Parent then
		ecran, etiquette = creerInterface()
	end
	local texte = etiquette :: TextLabel

	generation += 1
	local maGeneration = generation

	texte.Text = message
	fondu(texte, 0)

	task.delay(duree or DUREE_DEFAUT, function()
		-- un message plus récent est arrivé : on ne touche à rien
		if maGeneration ~= generation then
			return
		end
		fondu(texte, 1)
	end)
end

return Notification
