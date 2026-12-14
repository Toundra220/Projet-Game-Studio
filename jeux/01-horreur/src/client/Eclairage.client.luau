--!strict
--[[
	Rôle    : ambiance sombre du manoir. Dès que le joueur entre dans le manoir (attribut DansLeManoir,
	          écrit par le serveur), applique Reglages.ECLAIRAGE_MANOIR à Lighting et ajoute une
	          correction de couleur (contraste, couleurs ternies, teinte froide), en fondu de 2 s.
	          Local et purement visuel : la cour d'attente garde l'éclairage de la place.
	          Les chiffres sont dans Shared/Reglages (réglés d'après 06-Styles-valides).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))

local joueur = Players.LocalPlayer
local FONDU = TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

local function appliquer()
	TweenService:Create(Lighting, FONDU, Reglages.ECLAIRAGE_MANOIR :: any):Play()
	local correction = Lighting:FindFirstChild("AmbianceManoir") :: ColorCorrectionEffect?
		or Instance.new("ColorCorrectionEffect")
	assert(correction)
	correction.Name = "AmbianceManoir"
	correction.Parent = Lighting
	TweenService:Create(correction, FONDU, Reglages.CORRECTION_MANOIR :: any):Play()
end

if joueur:GetAttribute("DansLeManoir") == true then
	appliquer()
else
	local lien: RBXScriptConnection
	lien = joueur:GetAttributeChangedSignal("DansLeManoir"):Connect(function()
		if joueur:GetAttribute("DansLeManoir") == true then
			lien:Disconnect()
			appliquer()
		end
	end)
end
