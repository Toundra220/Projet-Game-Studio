--!strict
--[[
	Rôle    : clé de la porte d'entrée. Quand toutes les taches sont propres, elle apparaît au hasard
	          sur un des points de Reglages.POINTS_CLE. Le joueur la ramasse (ProximityPrompt, E) :
	          attribut « Cle » du Player, écrit seulement ici, lu par Vies.server (victoire) et le HUD.
	          Dès qu'une tache redevient sale (fin de partie), la clé et l'attribut sont retirés.
	          Modèle : ServerStorage.CleModele (dans la place).
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-08
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))

local taches = workspace:WaitForChild("Taches")
local points = workspace:WaitForChild("PointsPatrouille") -- points au sol, déjà vérifiés comme accessibles

local cle: Model? = nil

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
		cle = nil
		copie:Destroy()
	end)

	copie.Name = "CleDuManoir"
	copie.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- arrive entière chez le client
	CollectionService:AddTag(copie, "CleManoir") -- effets dorés : Client/EffetCle
	copie.Parent = workspace
	cle = copie
	print("[Cle] apparue : " .. point.Name)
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
		end
	end
	if cle and (not fini or not cle.Parent) then
		cle:Destroy()
		cle = nil
	elseif fini and not porteur and not cle then
		creer() -- aussi quand le porteur quitte la partie
	end
end
