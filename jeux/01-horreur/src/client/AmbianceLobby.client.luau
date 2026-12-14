--!strict
--[[
	Rôle    : ambiance du lobby (petit manoir fermé, construit par outils-studio/ConstruireLobbyManoir),
	          côté joueur seulement et tant qu'il n'est pas parti au manoir (attribut DansLeManoir) :
	          - le feu de la cheminée vacille (PointLight taguée « LobbyFeu ») ;
	          - sons 3D bas sur les sources taguées « LobbySon » (attribut Cle = clé de Shared/Sons :
	            LOBBY_FEU, LOBBY_HORLOGE à fournir, VENT_1, VENT_2) ;
	          - zoom de caméra limité (ZOOM_LOBBY) pour ne jamais voir au-delà d'un mur, rendu au départ.
	          Les tags suivent le streaming : une source qui arrive plus tard est prise en compte.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Lecteur = require(script.Parent:WaitForChild("Audio"):WaitForChild("Lecteur") :: ModuleScript) :: any

local joueur = Players.LocalPlayer

local ZOOM_LOBBY = 30 -- studs ; le jeu garde ensuite la valeur de StarterPlayer
local VOLUMES: { [string]: number } = { LOBBY_FEU = 0.35, LOBBY_HORLOGE = 0.25, VENT_1 = 0.15, VENT_2 = 0.12 }
local PORTEES: { [string]: number } = { LOBBY_FEU = 40, LOBBY_HORLOGE = 30, VENT_1 = 60, VENT_2 = 40 }

local function dansLeLobby(): boolean
	return joueur:GetAttribute("DansLeManoir") ~= true
end

if not dansLeLobby() then
	return
end

-- ===== Zoom =====
local zoomAvant = joueur.CameraMaxZoomDistance
joueur.CameraMaxZoomDistance = math.min(zoomAvant, ZOOM_LOBBY)

-- ===== Sons =====
local sons: { [Instance]: Sound } = {}
local function brancher(source: Instance)
	if sons[source] or not dansLeLobby() or not source:IsA("BasePart") then
		return
	end
	local cle = source:GetAttribute("Cle")
	if type(cle) ~= "string" then
		return
	end
	local son = Lecteur.creer(cle, Lecteur.Effets, source, {
		Looped = true,
		Volume = VOLUMES[cle] or 0.2,
		RollOffMaxDistance = PORTEES[cle] or 40,
		RollOffMinDistance = 6,
	})
	if son then
		sons[source] = son
		son:Play()
	end
end
local function debrancher(source: Instance)
	local son = sons[source]
	if son then
		sons[source] = nil
		son:Destroy()
	end
end
CollectionService:GetInstanceAddedSignal("LobbySon"):Connect(brancher)
CollectionService:GetInstanceRemovedSignal("LobbySon"):Connect(debrancher)
for _, source in CollectionService:GetTagged("LobbySon") do
	brancher(source)
end

-- ===== Feu qui vacille =====
local base: { [PointLight]: number } = {}
local function suivreFeu(l: Instance)
	if l:IsA("PointLight") and base[l] == nil then
		base[l] = l.Brightness
	end
end
CollectionService:GetInstanceAddedSignal("LobbyFeu"):Connect(suivreFeu)
CollectionService:GetInstanceRemovedSignal("LobbyFeu"):Connect(function(l)
	base[l :: PointLight] = nil
end)
for _, l in CollectionService:GetTagged("LobbyFeu") do
	suivreFeu(l)
end
local graine = math.random() * 100
local battement = RunService.Heartbeat:Connect(function()
	local t = os.clock() + graine
	-- deux sinus désaccordés + un peu de bruit : vacillement irrégulier, sans à-coups
	local f = 1 + 0.12 * math.sin(t * 7.3) + 0.08 * math.sin(t * 13.1 + 1.7) + 0.06 * math.noise(t * 3, graine)
	for l, b in base do
		l.Brightness = b * f
	end
end)

-- ===== Départ vers le manoir : tout s'arrête et le zoom revient =====
local depart: RBXScriptConnection
depart = joueur:GetAttributeChangedSignal("DansLeManoir"):Connect(function()
	if dansLeLobby() then
		return
	end
	depart:Disconnect()
	battement:Disconnect()
	for source in sons do
		debrancher(source)
	end
	joueur.CameraMaxZoomDistance = zoomAvant
end)
