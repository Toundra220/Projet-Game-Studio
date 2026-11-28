--!strict
--[[
	Rôle    : court briefing au lancement (une seule fois par partie, pas après un respawn) :
	          un panneau noir à double filet d'or terni (comme une carte de chapitre), deux lignes
	          (nettoyer le manoir, ne pas se faire voir) et un bouton « Commencer ».
	          Le bouton marche à la souris, au tactile (Activated) et à la manette (il est
	          sélectionné quand la manette est l'appareil principal ; bouton A pour valider).
	          Il ne bloque pas le jeu côté serveur : c'est seulement de l'affichage.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))

local SURTITRE = "CHAPITRE I"
local TITRE = "Le manoir"
local CONSIGNE = "Nettoie chaque tache du manoir, au balai ou à l'aspirateur."
local MENACE = "...et ne le laisse pas te voir."
local TEXTE_BOUTON = "Commencer"

local ecran = Instance.new("ScreenGui")
ecran.Name = "Briefing"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 50 -- au dessus du HUD (5-10), sous l'écran noir (100) et l'écran de fin (110)
ecran.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

-- CanvasGroup : un seul fondu pour tout le panneau
local panneau = Instance.new("CanvasGroup")
panneau.Name = "Panneau"
panneau.AnchorPoint = Vector2.new(0.5, 0.5)
panneau.Position = UDim2.fromScale(0.5, 0.5)
panneau.Size = UDim2.fromScale(0.62, 0.6)
panneau.BackgroundColor3 = E.NOIR
panneau.BackgroundTransparency = 0.08
panneau.BorderSizePixel = 0
panneau.SelectionGroup = true -- la manette reste dans le panneau
panneau.Parent = ecran
local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 2.2
proportions.Parent = panneau

-- double filet : deux cadres vides avec un contour (un CanvasGroup coupe ce qui dépasse de ses
-- bords, donc les contours sont sur des Frames un peu plus petits que le panneau)
local cadreExterieur = Instance.new("Frame")
cadreExterieur.Name = "CadreExterieur"
cadreExterieur.AnchorPoint = Vector2.new(0.5, 0.5)
cadreExterieur.Position = UDim2.fromScale(0.5, 0.5)
cadreExterieur.Size = UDim2.fromScale(0.99, 0.98)
cadreExterieur.BackgroundTransparency = 1
cadreExterieur.Parent = panneau
local filetExterieur = Instance.new("UIStroke")
filetExterieur.Color = E.OR_TERNI
filetExterieur.Thickness = 2
filetExterieur.Parent = cadreExterieur
local cadre = Instance.new("Frame")
cadre.Name = "CadreInterieur"
cadre.AnchorPoint = Vector2.new(0.5, 0.5)
cadre.Position = UDim2.fromScale(0.5, 0.5)
cadre.Size = UDim2.fromScale(0.97, 0.93)
cadre.BackgroundTransparency = 1
cadre.Parent = panneau
local filetInterieur = Instance.new("UIStroke")
filetInterieur.Color = E.OR_TERNI
filetInterieur.Transparency = 0.4
filetInterieur.Parent = cadre

-- Un texte du panneau (position verticale, hauteur, tailles mini/maxi)
local function ligne(nom: string, texte: string, y: number, h: number, mini: number, maxi: number, couleur: Color3): TextLabel
	local t = E.texteCentre(cadre, nom, y, h, E.POLICE_TITRE, mini, maxi)
	t.Text = texte
	t.TextColor3 = couleur
	return t
end
ligne("Surtitre", SURTITRE, 0.13, 0.08, 12, 22, E.OR_TERNI)
ligne("Titre", TITRE, 0.3, 0.2, 26, 72, E.PAPIER)
ligne("Consigne", CONSIGNE, 0.52, 0.1, 16, 32, E.PAPIER)
ligne("Menace", MENACE, 0.65, 0.08, 14, 28, Color3.fromRGB(190, 170, 140))

local bouton = Instance.new("TextButton")
bouton.Name = "Commencer"
bouton.AnchorPoint = Vector2.new(0.5, 0.5)
bouton.Position = UDim2.fromScale(0.5, 0.84)
bouton.Size = UDim2.fromScale(0.3, 0.16) -- grand : facile à toucher au doigt
bouton.BackgroundColor3 = E.FOND
bouton.AutoButtonColor = true
bouton.Font = E.POLICE_TITRE
bouton.Text = TEXTE_BOUTON
bouton.TextColor3 = E.PAPIER
bouton.TextScaled = true
bouton.Modal = true -- libère la souris si la caméra la verrouille (première personne)
E.limiterTexte(bouton, 16, 34)
local contourBouton = Instance.new("UIStroke")
contourBouton.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
contourBouton.Color = E.OR_TERNI
contourBouton.Parent = bouton
local margeBouton = Instance.new("UIPadding")
margeBouton.PaddingTop = UDim.new(0.18, 0)
margeBouton.PaddingBottom = UDim.new(0.18, 0)
margeBouton.Parent = bouton
bouton.Parent = cadre

ecran.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Manette : sélectionner le bouton quand elle est l'appareil principal
local function selectionnerSiManette()
	if not ecran.Enabled then
		return
	end
	local prefere = UserInputService.PreferredInput
	if prefere == Enum.PreferredInput.Gamepad or prefere == Enum.PreferredInput.MicroGamepad then
		task.spawn(function()
			RunService.RenderStepped:Wait() -- le bouton doit être affiché pour être sélectionnable
			if ecran.Enabled then
				GuiService.SelectedObject = bouton
			end
		end)
	end
end
local connexionManette = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(selectionnerSiManette)
selectionnerSiManette()

-- Commencer : fondu puis destruction (le briefing ne revient pas)
local fini = false
bouton.Activated:Connect(function()
	if fini then
		return
	end
	fini = true
	connexionManette:Disconnect()
	bouton.Modal = false
	if GuiService.SelectedObject == bouton then
		GuiService.SelectedObject = nil
	end
	local tween = TweenService:Create(panneau, TweenInfo.new(Reglages.DUREE_FONDU_SORTIE), { GroupTransparency = 1 })
	tween.Completed:Once(function()
		ecran:Destroy()
	end)
	tween:Play()
end)
