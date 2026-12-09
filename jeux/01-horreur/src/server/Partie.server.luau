--!strict
--[[
	Rôle    : début de la partie d'un joueur. Le lobby (client) envoie CommencerPartie quand le joueur
	          a lu le tutoriel (accepté seulement s'il est passé par la cour : attribut DansLeManoir) ; le serveur pose alors deux attributs du Player :
	            EnJeu (booléen)        : vrai après le lobby (une seule fois par session)
	            DebutPartie (nombre)   : workspace:GetServerTimeNow() du départ, lu par le chrono (client)
	                                     et par Vies.server (temps de la victoire)
	          Vies.server remet DebutPartie à l'heure à chaque relance (0 vie ou victoire).
	          Le client ne choisit pas l'heure : seul le serveur l'écrit, et une seule fois par lobby.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local commencer = ReplicatedStorage:FindFirstChild("CommencerPartie")
if not (commencer and commencer:IsA("RemoteEvent")) then
	commencer = Instance.new("RemoteEvent")
	commencer.Name = "CommencerPartie"
	commencer.Parent = ReplicatedStorage
end

;(commencer :: RemoteEvent).OnServerEvent:Connect(function(joueur: Player)
	if joueur:GetAttribute("EnJeu") == true or joueur:GetAttribute("DansLeManoir") ~= true then
		return -- pas encore sorti de la cour, ou déjà commencé : un client ne peut pas remettre son chrono à zéro
	end
	joueur:SetAttribute("EnJeu", true)
	joueur:SetAttribute("DebutPartie", workspace:GetServerTimeNow())
end)

-- Valeur de départ avant le lobby (le chrono reste caché tant que EnJeu n'est pas vrai)
Players.PlayerAdded:Connect(function(joueur)
	joueur:SetAttribute("DebutPartie", workspace:GetServerTimeNow())
end)
for _, joueur in Players:GetPlayers() do
	if joueur:GetAttribute("DebutPartie") == nil then
		joueur:SetAttribute("DebutPartie", workspace:GetServerTimeNow())
	end
end
