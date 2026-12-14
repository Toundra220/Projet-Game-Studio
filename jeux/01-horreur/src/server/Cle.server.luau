--!strict
--[[
	Rôle    : clé de la porte d'entrée. Quand toutes les taches sont propres, elle apparaît au hasard
	          sur un des points de Reglages.POINTS_CLE. Le joueur la ramasse (ProximityPrompt, E) :
	          attribut « Cle » du Player, écrit seulement ici, lu par Vies.server (victoire) et le HUD.
	          Dès qu'une tache redevient sale (fin de partie), la clé et l'attribut sont retirés.
	          Modèle : ServerStorage.CleModele (dans la place).
	          À l'apparition : CleApparue (position) aux joueurs en jeu et workspace.CinematiqueFin
	          (fin de la cinématique, GetServerTimeNow) qui fige le monstre.
	          Ramassée, la clé devient aussi un outil « CleManoir » (sac à dos) : la porte ne s'ouvre que si le
	          joueur la tient en main (Vies.server). Tant que l'attribut Cle est vrai, l'outil est redonné s'il
	          manque (personnage recréé) ; il est retiré quand l'attribut disparaît.
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-08 (modifié : 2026-12-14, cinématique d'apparition ; clé à tenir en main)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Evenements = require(script.Parent:WaitForChild("Evenements"))

local taches = workspace:WaitForChild("Taches")
local points = workspace:WaitForChild("PointsPatrouille") -- points au sol, déjà vérifiés comme accessibles

local cle: Model? = nil
local NOM_OUTIL = "CleManoir"

-- L'outil : copie de CleModele, pièces soudées à la poignée (Handle), sans collision
local function fabriquerOutil(): Tool?
	local modele = ServerStorage:FindFirstChild("CleModele")
	if not (modele and modele:IsA("Model") and modele.PrimaryPart) then
		return nil
	end
	local copie = modele:Clone()
	local poignee = copie.PrimaryPart :: BasePart
	local outil = Instance.new("Tool")
	outil.Name = NOM_OUTIL
	outil.ToolTip = "Clé du manoir"
	outil.CanBeDropped = false
	outil.Grip = CFrame.Angles(math.rad(90), 0, 0) -- la clé pointe devant le joueur (non vérifié en jeu)
	for _, d in copie:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			if d ~= poignee then
				local soudure = Instance.new("WeldConstraint")
				soudure.Part0 = poignee
				soudure.Part1 = d
				soudure.Parent = d
			end
		end
	end
	copie.Name = "Modele"
	copie.Parent = outil
	poignee.Name = "Handle"
	poignee.Parent = outil -- une poignée enfant direct de l'outil (les soudures suivent)
	return outil
end

local function aLOutil(joueur: Player): boolean
	local sac = joueur:FindFirstChildOfClass("Backpack")
	return (sac and sac:FindFirstChild(NOM_OUTIL)) ~= nil
		or (joueur.Character and joueur.Character:FindFirstChild(NOM_OUTIL)) ~= nil
end

local function retirerOutil(joueur: Player)
	for _, lieu in { joueur:FindFirstChildOfClass("Backpack"), joueur.Character } do
		local o = lieu and lieu:FindFirstChild(NOM_OUTIL)
		if o then
			o:Destroy()
		end
	end
end

local function donnerOutil(joueur: Player)
	local sac = joueur:FindFirstChildOfClass("Backpack")
	local outil = sac and not aLOutil(joueur) and fabriquerOutil()
	if sac and outil then
		outil.Parent = sac
	end
end

local function creer()
	local point = points:FindFirstChild(Reglages.POINTS_CLE[math.random(#Reglages.POINTS_CLE)])
	local modele = ServerStorage:FindFirstChild("CleModele")
	if not (point and point:IsA("BasePart") and modele and modele:IsA("Model") and modele.PrimaryPart) then
		warn("Cle : point d'apparition ou ServerStorage.CleModele (avec PrimaryPart) introuvable")
		return
	end
	local copie = modele:Clone()
	copie:PivotTo(CFrame.new(point.Position + Vector3.yAxis * Reglages.HAUTEUR_CLE) * modele:GetPivot().Rotation)

	local invite = Instance.new("ProximityPrompt")
	invite.ActionText = "Prendre la clé"
	invite.ObjectText = "Clé du manoir"
	invite.MaxActivationDistance = Reglages.DISTANCE_CLE
	invite.RequiresLineOfSight = true -- pas à travers les murs
	invite.Parent = copie.PrimaryPart
	invite.Triggered:Connect(function(joueur)
		local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
		-- le client déclenche l'invite : le serveur revérifie la distance et l'état du joueur
		if cle ~= copie or joueur:GetAttribute("EnJeu") ~= true or joueur:GetAttribute("Invulnerable") == true or not (racine and racine:IsA("BasePart")) then
			return
		end
		if (racine.Position - copie:GetPivot().Position).Magnitude > Reglages.DISTANCE_CLE + 3 then
			return
		end
		joueur:SetAttribute("Cle", true)
		donnerOutil(joueur)
		cle = nil
		copie:Destroy()
	end)

	copie.Name = "CleDuManoir"
	copie.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- arrive entière chez le client
	CollectionService:AddTag(copie, "CleManoir") -- effets dorés : Client/EffetCle
	-- Cinématique (client/EffetCle) : le monstre est figé jusqu'à CinematiqueFin (lu par MonstreIA),
	-- donc personne ne peut être attrapé pendant que la caméra est sur la clé. Posé AVANT la clé :
	-- le client qui la reçoit sait qu'elle doit rester cachée jusqu'au flash.
	workspace:SetAttribute("CinematiqueFin", workspace:GetServerTimeNow() + Reglages.DUREE_CINEMATIQUE_CLE)
	copie.Parent = workspace
	cle = copie
	print("[Cle] apparue : " .. point.Name)
	for _, joueur in Players:GetPlayers() do
		if joueur:GetAttribute("EnJeu") == true then
			Evenements.CleApparue:FireClient(joueur, copie:GetPivot().Position)
		end
	end
end

while true do
	task.wait(0.5)
	local total = taches:GetAttribute("Total")
	local fini = type(total) == "number" and total > 0 and taches:GetAttribute("Restantes") == 0
	local porteur = false
	for _, joueur in Players:GetPlayers() do
		if not fini then
			joueur:SetAttribute("Cle", nil)
		elseif joueur:GetAttribute("Cle") == true then
			porteur = true
			donnerOutil(joueur) -- personnage recréé : sac à dos vide
		end
		if joueur:GetAttribute("Cle") ~= true then
			retirerOutil(joueur)
		end
	end
	if cle and (not fini or not cle.Parent) then
		cle:Destroy()
		cle = nil
	elseif fini and not porteur and not cle then
		creer() -- aussi quand le porteur quitte la partie
	end
end
