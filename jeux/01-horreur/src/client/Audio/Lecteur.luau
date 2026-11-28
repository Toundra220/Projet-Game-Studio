--[[
	Rôle    : crée les Sound du jeu à partir des clés de Shared/Sons, dans deux SoundGroup locaux
	          (Musique, Effets) pour régler les volumes. Si l'ID d'une clé est vide (son pas encore
	          uploadé), renvoie nil et écrit un seul warn par clé : l'appelant ne joue rien, sans planter.
	          Utilisé par Audio, SonsMonstre et Screamer.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local Sons = require(Partage:WaitForChild("Sons"))
local Reglages = require(Partage:WaitForChild("Reglages"))

local Lecteur = {}

local function groupe(nom: string, volume: number): SoundGroup
	local existant = SoundService:FindFirstChild(nom)
	if existant and existant:IsA("SoundGroup") then
		return existant
	end
	local g = Instance.new("SoundGroup")
	g.Name = nom
	g.Volume = volume
	g.Parent = SoundService
	return g
end

Lecteur.Musique = groupe("Musique", Reglages.VOLUME_MUSIQUE)
Lecteur.Effets = groupe("Effets", Reglages.VOLUME_EFFETS)

local dejaPrevenu: { [string]: boolean } = {}

-- Vrai si la clé a un ID (sinon un warn, une seule fois par clé)
function Lecteur.disponible(cle: string): boolean
	local id = Sons[cle]
	if type(id) == "string" and id ~= "" then
		return true
	end
	if not dejaPrevenu[cle] then
		dejaPrevenu[cle] = true
		warn(("Sons : %s n'a pas encore d'ID (Shared/Sons), aucun son joué"):format(cle))
	end
	return false
end

-- Crée un Sound pour la clé, ou nil si l'ID est vide.
-- groupeSon : Lecteur.Musique ou Lecteur.Effets ; parent : où le placer (SoundService pour un son 2D,
-- une BasePart pour un son 3D) ; proprietes : Volume, Looped, RollOffMaxDistance...
function Lecteur.creer(cle: string, groupeSon: SoundGroup, parent: Instance, proprietes: { [string]: any }?): Sound?
	if not Lecteur.disponible(cle) then
		return nil
	end
	local son = Instance.new("Sound")
	son.Name = cle
	son.SoundId = Sons[cle]
	son.SoundGroup = groupeSon
	for nom, valeur in proprietes or {} do
		(son :: any)[nom] = valeur
	end
	son.Parent = parent
	return son
end

return Lecteur
