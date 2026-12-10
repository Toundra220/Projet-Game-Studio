--!strict
--[[
	Rôle    : zones d'attente de la cour (Workspace.Lobby.Zones, construit par outils-studio/ConstruireLobby).
	          Le serveur seul décide : il regarde qui est dans chaque cercle (4 au plus, premiers arrivés),
	          lance un décompte dès qu'il y a un joueur, écrit les panneaux (répliqués à tous), puis
	          téléporte le groupe dans le hall du manoir et pose l'attribut « DansLeManoir » du Player.
	          Le client enchaîne alors sur l'écran titre et le tutoriel (Interface/Intro).
	          Mode de difficulté (Shared/Modes) : le premier joueur entré dans un cercle le choisit
	          (RemoteEvent ChoisirMode, revérifié ici ; attribut « ChoixMode » du Player tant qu'il a la main).
	          Au départ, il devient l'attribut « Mode » de workspace. Le manoir et le monstre sont communs :
	          tant que quelqu'un y est, les groupes suivants jouent dans le mode déjà en cours.
	          Une seule place pour l'instant : TeleportService ne fonctionne pas dans Studio.
	          shortcut: tous les groupes partagent le même manoir (taches communes) ; passer à des
	          serveurs réservés (TeleportService) quand le jeu sera publié avec plusieurs groupes.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local Reglages = require(Partage:WaitForChild("Reglages"))
local Modes = require(Partage:WaitForChild("Modes"))

local MAX = Reglages.LOBBY_MAX_JOUEURS
local DELAI = Reglages.LOBBY_DELAI

-- Membres d'une zone : ceux qui y étaient et y sont encore (dans l'ordre), puis les nouveaux, MAX au plus
local function composer<T>(anciens: { T }, presents: { T }, maximum: number): { T }
	local membres: { T } = {}
	for _, liste in { anciens, presents } do
		for _, j in liste do
			if #membres < maximum and table.find(presents, j) and not table.find(membres, j) then
				table.insert(membres, j)
			end
		end
	end
	return membres
end
do -- auto-vérification
	local r = composer({ "b", "parti" }, { "a", "b", "c", "d", "e" }, 4)
	assert(table.concat(r, "") == "bacd", "LobbyZones.composer : ordre ou limite faux")
	assert(#composer({ "a" }, {}, 4) == 0, "LobbyZones.composer : un sorti reste dans la zone")
end

local function hall(): BasePart?
	local s = workspace:FindFirstChild("SpawnLocation")
	return if s and s:IsA("BasePart") then s else nil
end

local function placerDansLeManoir(personnage: Model, rang: number)
	local spawn = hall()
	if spawn then
		personnage:PivotTo(spawn.CFrame * CFrame.new((rang - 2.5) * 4, 4, 0))
	end
end

local lobby = workspace:FindFirstChild("Lobby")
local dossierZones = lobby and lobby:FindFirstChild("Zones")

local function accueillir(joueur: Player)
	if not dossierZones then
		joueur:SetAttribute("DansLeManoir", true) -- pas de cour dans la place : on joue directement
	end
	joueur.CharacterAdded:Connect(function(personnage)
		-- réapparition (reset) pendant la partie : retour au manoir, pas dans la cour
		if joueur:GetAttribute("DansLeManoir") == true then
			personnage:WaitForChild("HumanoidRootPart", 5)
			task.defer(placerDansLeManoir, personnage, 2)
		end
	end)
end
Players.PlayerAdded:Connect(accueillir)
for _, joueur in Players:GetPlayers() do
	accueillir(joueur)
end

if not dossierZones then
	warn("LobbyZones : Workspace.Lobby.Zones introuvable, les joueurs commencent dans le manoir")
	return
end

type Zone = { anneau: BasePart, joueurs: TextLabel, etat: TextLabel, membres: { Player }, depart: number?, mode: string }

local zones: { Zone } = {}
for _, modele in dossierZones:GetChildren() do
	local anneau = modele:FindFirstChild("Anneau")
	local cadre = modele:FindFirstChild("Cadre", true)
	if anneau and anneau:IsA("BasePart") and cadre then
		table.insert(zones, {
			anneau = anneau,
			joueurs = cadre:FindFirstChild("Joueurs") :: TextLabel,
			etat = cadre:FindFirstChild("Etat") :: TextLabel,
			membres = {},
			mode = Modes.DEFAUT,
		})
	end
end

local function dansLeCercle(zone: Zone, joueur: Player): boolean
	if joueur:GetAttribute("DansLeManoir") == true then
		return false
	end
	local personnage = joueur.Character
	local humanoide = personnage and personnage:FindFirstChildOfClass("Humanoid")
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	if not (humanoide and humanoide.Health > 0 and racine and racine:IsA("BasePart")) then
		return false
	end
	local ecart = racine.Position - zone.anneau.Position
	return Vector2.new(ecart.X, ecart.Z).Magnitude <= zone.anneau.Size.Y / 2 and ecart.Y > 0 and ecart.Y < 14
end

local function manoirOccupe(): boolean
	for _, joueur in Players:GetPlayers() do
		if joueur:GetAttribute("DansLeManoir") == true then
			return true
		end
	end
	return false
end

local choisir = Instance.new("RemoteEvent")
choisir.Name = "ChoisirMode"
choisir.Parent = ReplicatedStorage
choisir.OnServerEvent:Connect(function(joueur: Player, nom: unknown)
	if not Modes.existe(nom) or manoirOccupe() then
		return
	end
	for _, zone in zones do
		if zone.membres[1] == joueur then -- seul le premier entré a la main
			zone.mode = nom :: string
			joueur:SetAttribute("ChoixMode", zone.mode)
		end
	end
end)

while true do
	local maintenant = workspace:GetServerTimeNow()
	for _, zone in zones do
		local presents = {}
		for _, joueur in Players:GetPlayers() do
			if dansLeCercle(zone, joueur) then
				table.insert(presents, joueur)
			end
		end
		zone.membres = composer(zone.membres, presents, MAX)

		if #zone.membres == 0 then
			zone.depart = nil
			zone.mode = Modes.DEFAUT
		elseif not zone.depart then
			zone.depart = maintenant + DELAI
		elseif maintenant >= zone.depart then
			if not manoirOccupe() then
				workspace:SetAttribute(Modes.ATTRIBUT, zone.mode) -- avant l'arrivée : le monstre le lit en direct
			end
			for rang, joueur in zone.membres do
				if joueur.Character then
					joueur:SetAttribute("DansLeManoir", true)
					placerDansLeManoir(joueur.Character, rang)
				end
			end
			zone.membres = {}
			zone.depart = nil
		end

		local mode = if manoirOccupe() then Modes.courant().nom else zone.mode
		zone.joueurs.Text = ("%d / %d joueurs – %s"):format(#zone.membres, MAX, mode)
		zone.etat.Text = if zone.depart
			then ("Départ dans %d s"):format(math.ceil(zone.depart - maintenant))
			else "Entre dans le cercle"
	end

	-- qui a la main sur le mode (le client affiche alors le sélecteur)
	local chefs: { [Player]: string } = {}
	if not manoirOccupe() then
		for _, zone in zones do
			if zone.membres[1] then
				chefs[zone.membres[1]] = zone.mode
			end
		end
	end
	for _, joueur in Players:GetPlayers() do
		joueur:SetAttribute("ChoixMode", chefs[joueur])
	end
	task.wait(0.25)
end
