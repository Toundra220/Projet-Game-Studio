--[[
	Rôle    : crée (ou retrouve) ReplicatedStorage.Evenements et ses RemoteEvents serveur -> client.
	          Tous sont envoyés par le serveur seulement, sauf ChoixFin (client -> serveur : « Lobby » sur
	          l'écran de félicitations), revérifié par Vies.server. RangClassement (Classement.server) : rang
	          de l'équipe au tableau de son mode, après une victoire.
	          Utilisation côté serveur : local Evenements = require(ServerScriptService.Server.Evenements)
	          puis Evenements.JoueurAttrape:FireClient(joueur, ...). Côté client : WaitForChild.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NOMS = { "MonstreVuJoueur", "JoueurAttrape", "Respawn", "PartieTerminee", "Victoire", "CriLointain", "CleApparue", "PorteRefusee", "ChoixFin", "MonstreApparu", "RangClassement" }

local dossier = ReplicatedStorage:FindFirstChild("Evenements")
if not dossier then
	dossier = Instance.new("Folder")
	dossier.Name = "Evenements"
	dossier.Parent = ReplicatedStorage
end

local Evenements = {}
for _, nom in NOMS do
	local remote = dossier:FindFirstChild(nom)
	if not (remote and remote:IsA("RemoteEvent")) then
		remote = Instance.new("RemoteEvent")
		remote.Name = nom
		remote.Parent = dossier
	end
	Evenements[nom] = remote
end

return table.freeze(Evenements)
