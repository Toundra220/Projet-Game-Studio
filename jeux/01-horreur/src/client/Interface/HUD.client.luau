--!strict
--[[
	Rôle    : HUD minimal en HAUT À DROITE (coin libre : le bruit est en bas à droite, l'endurance
	          en bas au centre, les messages au centre bas) :
	          - une bougie par vie (attribut « Vies » du Player, écrit par Vies.server) : une bougie
	            s'éteint quand on perd une vie ;
	          - « Tâches x/N » : x = taches faites = Total - Restantes (attributs de workspace.Taches,
	            écrits par Taches.server), petit sursaut quand une tache est finie.
	          Pas d'indication d'action : AffichageCible montre déjà l'action sur l'objet visé.
	          Rien n'est calculé ici à part l'affichage. ResetOnSpawn = false ; zones sûres
	          (CoreUISafeInsets : sous la barre Roblox et hors de l'encoche).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local E = require(script.Parent:WaitForChild("ElementsInterface"))

local joueur = Players.LocalPlayer

-- Écran : sous les messages (Notification = 10), comme le bruit et l'endurance (5)
local ecran = Instance.new("ScreenGui")
ecran.Name = "HUD"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 5
ecran.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

-- Panneau : brun sombre semi-transparent (comme l'indicateur de bruit), filet d'or terni
local panneau = Instance.new("Frame")
panneau.Name = "Panneau"
panneau.AnchorPoint = Vector2.new(1, 0)
panneau.Position = UDim2.fromScale(0.985, 0.02)
panneau.Size = UDim2.fromScale(0.15, 0.15)
panneau.BackgroundTransparency = 1
panneau.BorderSizePixel = 0
panneau.Parent = ecran

local proportions = Instance.new("UIAspectRatioConstraint")
proportions.AspectRatio = 1.8 -- largeur / hauteur
proportions.Parent = panneau
-- borne basse seulement : sur un petit téléphone, 15 % de l'écran serait trop petit pour être lu
local tailleMini = Instance.new("UISizeConstraint")
tailleMini.MinSize = Vector2.new(140, 78)
tailleMini.Parent = panneau

-- Haut du panneau : les bougies
local zoneBougies = Instance.new("Frame")
zoneBougies.Name = "Vies"
zoneBougies.Position = UDim2.fromScale(0, 0.08)
zoneBougies.Size = UDim2.fromScale(1, 0.52)
zoneBougies.BackgroundTransparency = 1
zoneBougies.Parent = panneau
local bougies = E.rangeeBougies(zoneBougies, Reglages.VIES_DEPART)

-- Bas du panneau : le compteur de taches
local compteur = Instance.new("TextLabel")
compteur.Name = "Taches"
compteur.AnchorPoint = Vector2.new(0.5, 0)
compteur.Position = UDim2.fromScale(0.5, 0.6)
compteur.Size = UDim2.fromScale(0.96, 0.4)
compteur.TextWrapped = true -- « Rejoindre la porte d'entrée » passe sur deux lignes
compteur.BackgroundTransparency = 1
compteur.Font = E.POLICE_TITRE
compteur.TextColor3 = E.PAPIER
compteur.TextStrokeColor3 = E.NOIR
compteur.TextStrokeTransparency = 0.5 -- lisible même devant un mur clair
compteur.TextScaled = true
compteur.Text = "Tâches –/–"
E.limiterTexte(compteur, 14, 32)
compteur.Parent = panneau
local sursaut = Instance.new("UIScale")
sursaut.Parent = compteur

ecran.Parent = joueur:WaitForChild("PlayerGui")

-- caché dans la cour et pendant l'intro
local function majVisibilite()
	ecran.Enabled = joueur:GetAttribute("EnJeu") == true
end
joueur:GetAttributeChangedSignal("EnJeu"):Connect(majVisibilite)
majVisibilite()

-- Vies : on allume autant de bougies que de vies ; on anime seulement une vraie perte ou un gain
local viesAffichees: number? = nil
local function majVies()
	local valeur = joueur:GetAttribute("Vies")
	local vies = if type(valeur) == "number" then valeur else Reglages.VIES_DEPART
	for i, bougie in bougies do
		local avant = viesAffichees ~= nil and i <= (viesAffichees :: number)
		local maintenant = i <= vies
		if viesAffichees == nil or avant ~= maintenant then
			bougie.allumer(maintenant, viesAffichees ~= nil)
		end
	end
	viesAffichees = vies
end
joueur:GetAttributeChangedSignal("Vies"):Connect(majVies)
majVies()

-- Taches : workspace.Taches et ses attributs peuvent arriver plus tard (on attend sans bloquer)
local faitesAffichees: number? = nil
local function majTaches(dossier: Instance)
	local total = dossier:GetAttribute("Total")
	local restantes = dossier:GetAttribute("Restantes")
	if type(total) ~= "number" or type(restantes) ~= "number" then
		compteur.Text = "Tâches –/–"
		return
	end
	local faites = math.clamp(total - restantes, 0, total)
	compteur.Text = ("Tâches %d/%d"):format(faites, total)
	if total > 0 and faites >= total then
		compteur.Text = if joueur:GetAttribute("Cle") == true then "Rejoindre la porte d'entrée" else "Trouve la clé"
	end
	-- tout est propre : le compteur passe à l'or terni
	compteur.TextColor3 = if total > 0 and faites >= total then E.OR_TERNI else E.PAPIER
	-- une tache de plus : petit sursaut du texte (sauf si le joueur a demandé moins de mouvement)
	if faitesAffichees ~= nil and faites > (faitesAffichees :: number) and not GuiService.ReducedMotionEnabled then
		sursaut.Scale = 1.2
		TweenService:Create(sursaut, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	faitesAffichees = faites
end

task.spawn(function()
	local dossier = workspace:WaitForChild("Taches")
	dossier:GetAttributeChangedSignal("Total"):Connect(function()
		majTaches(dossier)
	end)
	dossier:GetAttributeChangedSignal("Restantes"):Connect(function()
		majTaches(dossier)
	end)
	joueur:GetAttributeChangedSignal("Cle"):Connect(function()
		majTaches(dossier)
	end)
	majTaches(dossier)
end)
