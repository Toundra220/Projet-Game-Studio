--!strict
--[[
	Rôle    : musiques du jeu (ambiance et poursuite) avec fondu enchaîné.
	          - Poursuite quand le monstre est en chasse (Etat alerte / poursuite / attaque) ET vise CE joueur
	            (CibleId = notre UserId) ; sinon ambiance. Réagit aux attributs du monstre, pas à une boucle de test.
	          - Prise par le monstre (JoueurAttrape) : silence net, le screamer prend le relais.
	            Fin de partie (PartieTerminee) : silence aussi. Respawn : l'ambiance revient en fondu.
	          - Chaque musique a son volume « niveau » qui glisse vers sa « cible » à vitesse constante :
	            un nouveau changement d'état repart simplement du niveau actuel, aucun volume ne reste bloqué.
	          - Fondu de raccord de boucle : les mp3 générés ont un petit blanc / clic au bouclage, le volume
	            descend donc à 0 sur la fin de la piste et remonte sur le début (creux de FONDU_BOUCLE secondes).
	          - Un ID vide (Shared/Sons) = pas de Sound pour cette musique : l'autre continue, sans erreur.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Lecteur = require(script.Parent:WaitForChild("Lecteur") :: ModuleScript) :: any
local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages") :: ModuleScript) :: any

local joueur = Players.LocalPlayer

local NOM_MONSTRE = "MonstreRodin"
local ETATS_CHASSE: { [string]: boolean } = { alerte = true, poursuite = true, attaque = true }
-- Sécurité : si Respawn se perd, le silence ne doit pas durer pour toujours (prise + écran noir + game over + marge)
local DELAI_SECURITE = Reglages.DUREE_SCREAMER + Reglages.DUREE_ECRAN_NOIR + Reglages.DUREE_GAME_OVER + 5

type Musique = {
	son: Sound?,
	volumeMax: number,
	niveau: number, -- 0 à 1 : part du volumeMax actuellement audible
	cible: number, -- 0 ou 1
}

local function nouvelle(cle: string, volumeMax: number): Musique
	local son = Lecteur.creer(cle, Lecteur.Musique, SoundService, { Looped = true, Volume = 0 })
	if son then
		son:Play() -- elle tourne en silence, seul le volume change : pas de décalage au changement
	end
	return { son = son, volumeMax = volumeMax, niveau = 0, cible = 0 }
end

local ambiance = nouvelle("AMBIANCE", Reglages.VOLUME_AMBIANCE)
local poursuite = nouvelle("POURSUITE", Reglages.VOLUME_POURSUITE)
local musiques = { ambiance, poursuite }

-- Creux de raccord : 1 en milieu de piste, 0 aux deux extrémités (moitié de FONDU_BOUCLE de chaque côté)
local function enveloppeBoucle(son: Sound): number
	local moitie = Reglages.FONDU_BOUCLE / 2
	local longueur = son.TimeLength
	if moitie <= 0 or longueur < 4 * moitie then
		return 1 -- piste pas encore chargée (longueur 0) ou trop courte pour un creux
	end
	local t = son.TimePosition
	return math.clamp(math.min(t, longueur - t) / moitie, 0, 1)
end

RunService.Heartbeat:Connect(function(dt: number)
	local pas = dt / math.max(Reglages.FONDU_MUSIQUE, 0.05)
	for _, m in musiques do
		local son = m.son
		if son then
			if m.niveau < m.cible then
				m.niveau = math.min(m.cible, m.niveau + pas)
			elseif m.niveau > m.cible then
				m.niveau = math.max(m.cible, m.niveau - pas)
			end
			son.Volume = m.volumeMax * m.niveau * enveloppeBoucle(son)
		end
	end
end)

-- "ambiance", "poursuite" ou "silence" (prise / fin de partie)
local mode = ""
local verrou = false -- vrai entre JoueurAttrape et Respawn : les changements d'état du monstre sont ignorés
local jeton = 0

local function appliquer(nouveauMode: string)
	mode = nouveauMode
	-- Si la musique de poursuite n'existe pas (ID vide), l'ambiance continue au lieu du silence
	ambiance.cible = (nouveauMode == "ambiance" or (nouveauMode == "poursuite" and poursuite.son == nil)) and 1 or 0
	poursuite.cible = (nouveauMode == "poursuite") and 1 or 0
end

local monstre: Instance? = nil
local connexionsMonstre: { RBXScriptConnection } = {}

local function enChasse(): boolean
	local m = monstre
	if not m or m.Parent == nil or m:GetAttribute("Present") == false then
		return false
	end
	local etat = m:GetAttribute("Etat")
	if type(etat) ~= "string" or not ETATS_CHASSE[etat] then
		return false
	end
	-- un autre joueur poursuivi ne doit pas déclencher notre musique
	return tonumber(m:GetAttribute("CibleId")) == joueur.UserId
end

local function evaluer()
	if verrou then
		return
	end
	local voulu = enChasse() and "poursuite" or "ambiance"
	if voulu ~= mode then
		appliquer(voulu)
	end
end

local function couperSec()
	verrou = true
	appliquer("silence")
	for _, m in musiques do
		m.niveau = 0 -- coupe nette, pas de fondu
	end
end

local function suivreMonstre(nouveau: Instance)
	for _, c in connexionsMonstre do
		c:Disconnect()
	end
	connexionsMonstre = {}
	monstre = nouveau
	for _, attribut in { "Etat", "CibleId", "Present" } do
		table.insert(connexionsMonstre, nouveau:GetAttributeChangedSignal(attribut):Connect(evaluer))
	end
	-- monstre retiré du jeu : retour à l'ambiance
	table.insert(connexionsMonstre, nouveau.AncestryChanged:Connect(evaluer))
	evaluer()
end

workspace.ChildAdded:Connect(function(enfant: Instance)
	if enfant.Name == NOM_MONSTRE then
		suivreMonstre(enfant)
	end
end)
local existant = workspace:FindFirstChild(NOM_MONSTRE)
if existant then
	suivreMonstre(existant)
else
	evaluer() -- pas de monstre : ambiance
end

local evenements = ReplicatedStorage:WaitForChild("Evenements")

local evAttrape = evenements:WaitForChild("JoueurAttrape") :: RemoteEvent
local evFin = evenements:WaitForChild("PartieTerminee") :: RemoteEvent
local evRespawn = evenements:WaitForChild("Respawn") :: RemoteEvent

evAttrape.OnClientEvent:Connect(function()
	jeton += 1
	local monJeton = jeton
	couperSec()
	task.delay(DELAI_SECURITE, function()
		if jeton == monJeton and verrou then
			verrou = false
			mode = ""
			evaluer()
		end
	end)
end)

-- Choix : silence complet pendant l'écran de fin (déjà coupé par JoueurAttrape, on le garantit ici)
evFin.OnClientEvent:Connect(couperSec)

evRespawn.OnClientEvent:Connect(function()
	jeton += 1 -- annule la sécurité en attente
	verrou = false
	mode = "" -- force evaluer() à relancer le fondu même si le mode précédent semble identique
	evaluer()
end)
