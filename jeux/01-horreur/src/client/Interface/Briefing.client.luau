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
panneau.BackgroundTransparency = 1
panneau.BorderSizePixel = 0
panneau.SelectionGroup = true -- la manette reste dans le panneau
panneau.Parent = ecran
local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 800 / 476
proportions.Parent = panneau

-- Parchemin encadré (9-slice : les coins ornés ne se déforment pas)
local fond = E.image(panneau, "Fond", E.IMAGES.panneau, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
fond.ScaleType = Enum.ScaleType.Slice
fond.SliceCenter = Rect.new(130, 130, 670, 346)
fond.SliceScale = 0.5
-- zone d'écriture, à l'intérieur du cadre
local cadre = Instance.new("Frame")
cadre.Name = "CadreInterieur"
cadre.AnchorPoint = Vector2.new(0.5, 0.5)
cadre.Position = UDim2.fromScale(0.5, 0.5)
cadre.Size = UDim2.fromScale(0.86, 0.8)
cadre.BackgroundTransparency = 1
cadre.ZIndex = 2
cadre.Parent = panneau

-- Un texte du panneau (position verticale, hauteur, tailles mini/maxi)
local function ligne(nom: string, texte: string, y: number, h: number, mini: number, maxi: number, couleur: Color3): TextLabel
	local t = E.texteCentre(cadre, nom, y, h, E.POLICE_TITRE, mini, maxi)
	t.Text = texte
	t.TextColor3 = couleur
	return t
end
ligne("Surtitre", SURTITRE, 0.13, 0.08, 12, 22, E.BORDEAUX)
ligne("Titre", TITRE, 0.28, 0.2, 26, 72, E.ENCRE)
ligne("Consigne", CONSIGNE, 0.51, 0.1, 14, 32, E.ENCRE)
ligne("Menace", MENACE, 0.65, 0.08, 12, 28, E.BORDEAUX)

local bouton = Instance.new("ImageButton")
bouton.Name = "Commencer"
bouton.AnchorPoint = Vector2.new(0.5, 0.5)
bouton.Position = UDim2.fromScale(0.5, 0.85)
bouton.Size = UDim2.fromScale(0.42, 0.18) -- grand : facile à toucher au doigt
bouton.BackgroundTransparency = 1
bouton.Image = E.IMAGES.bouton
bouton.HoverImage = E.IMAGES.boutonActif
bouton.PressedImage = E.IMAGES.boutonActif
bouton.ScaleType = Enum.ScaleType.Fit
bouton.Modal = true -- libère la souris si la caméra la verrouille (première personne)
local libelle = E.texteCentre(bouton, "Libelle", 0.5, 0.64, E.POLICE_TITRE, 14, 34)
libelle.Text = TEXTE_BOUTON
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
