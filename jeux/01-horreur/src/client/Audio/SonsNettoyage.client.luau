--!strict
--[[
	Rôle    : sons du nettoyage, en 3D sur la tache (les joueurs proches entendent aussi le frottement des autres).
	          - Frottement (NETTOYAGE_SLIME pour une tache « Mur », NETTOYAGE_SEC sinon) : joué en boucle tant
	            que l'attribut Progression (posé par le serveur) AVANCE, coupé quand il ne bouge plus depuis un instant.
	          - TACHE_TERMINEE : une fois, quand l'attribut Nettoye passe à vrai.
	          Aucun fichier existant modifié : on écoute seulement les attributs répliqués (comme EffetsNettoyage).
	          Un ID vide (Shared/Sons) = pas de Sound, sans erreur (le Lecteur prévient une fois).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lecteur = require(script.Parent:WaitForChild("Lecteur") :: ModuleScript) :: any
local Definitions = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outils"):WaitForChild("DefinitionsOutils") :: ModuleScript) :: any
local Reglages = Definitions.Reglages

-- Valeurs absentes de Shared/Reglages (à y déplacer si l'orchestrateur le souhaite)
local R = table.freeze({
	ARRET_APRES = 0.4,        -- secondes sans progression avant de couper le frottement
	PERIODE_VERIF = 0.1,      -- secondes entre deux vérifications d'arrêt
	VOLUME_FROTTEMENT = 0.7,
	VOLUME_FIN = 0.9,
	DISTANCE_MIN = 8,         -- studs : plein volume en dessous
	DISTANCE_MAX = 45,        -- studs : inaudible au delà
	DUREE_VIE_FIN = 20,       -- secondes avant de détruire le son de fin (au cas où Ended ne vient jamais)
})

type Suivi = {
	partie: BasePart,
	frottement: Sound?,
	derniereProgression: number,
	derniereAvance: number, -- os.clock() de la dernière avance de Progression
}

local suivies: { [Instance]: Suivi } = {}
local actifs: { [Suivi]: boolean } = {} -- taches dont le frottement joue en ce moment

-- Pièce qui porte le son 3D : la tache elle-même, ou la première partie d'un modèle
local function partieSonore(tache: Instance): BasePart?
	if tache:IsA("BasePart") then
		return tache
	end
	return tache:FindFirstChildWhichIsA("BasePart", true)
end

local function proprietes3D(volume: number): { [string]: any }
	return {
		Volume = volume,
		RollOffMinDistance = R.DISTANCE_MIN,
		RollOffMaxDistance = R.DISTANCE_MAX,
	}
end

local function demarrerFrottement(tache: Instance, suivi: Suivi)
	if not suivi.frottement then
		local cle = if tache:GetAttribute(Reglages.ATTRIBUT_TYPE_TACHE) == "Mur" then "NETTOYAGE_SLIME" else "NETTOYAGE_SEC"
		local props = proprietes3D(R.VOLUME_FROTTEMENT)
		props.Looped = true
		suivi.frottement = Lecteur.creer(cle, Lecteur.Effets, suivi.partie, props)
	end
	local son = suivi.frottement
	if not son then
		return -- ID vide : rien à jouer
	end
	if not son.Playing then
		son:Play()
	end
	actifs[suivi] = true
end

local function arreterFrottement(suivi: Suivi)
	actifs[suivi] = nil
	local son = suivi.frottement
	if son and son.Parent then
		son:Stop()
	end
end

local function suivre(tache: Instance)
	-- La tache perd son tag à la fin du nettoyage et le retrouve à la remise à zéro : on ne suit qu'une fois
	if suivies[tache] then
		return
	end
	-- streaming : une tache peut être retirée puis recréée chez le client, on l'oublie
	tache.Destroying:Once(function()
		suivies[tache] = nil
	end)
	local partie = partieSonore(tache)
	if not partie then
		return
	end
	local depart = tache:GetAttribute(Reglages.ATTRIBUT_PROGRESSION)
	local suivi: Suivi = {
		partie = partie,
		frottement = nil,
		derniereProgression = if type(depart) == "number" then depart else 0,
		derniereAvance = 0,
	}
	suivies[tache] = suivi

	tache:GetAttributeChangedSignal(Reglages.ATTRIBUT_PROGRESSION):Connect(function()
		local p = tache:GetAttribute(Reglages.ATTRIBUT_PROGRESSION)
		if type(p) ~= "number" then
			return
		end
		local avance = p > suivi.derniereProgression
		suivi.derniereProgression = p -- une remise à zéro (p plus petit) ne déclenche aucun son
		if not avance or tache:GetAttribute(Reglages.ATTRIBUT_NETTOYE) == true then
			return
		end
		suivi.derniereAvance = os.clock()
		demarrerFrottement(tache, suivi)
	end)

	tache:GetAttributeChangedSignal(Reglages.ATTRIBUT_NETTOYE):Connect(function()
		if tache:GetAttribute(Reglages.ATTRIBUT_NETTOYE) ~= true then
			return -- remise à zéro de la partie : pas de son
		end
		arreterFrottement(suivi)
		local fin = Lecteur.creer("TACHE_TERMINEE", Lecteur.Effets, suivi.partie, proprietes3D(R.VOLUME_FIN))
		if fin then
			fin:Play()
			Debris:AddItem(fin, R.DUREE_VIE_FIN)
		end
	end)
end

-- Coupe le frottement quand la progression ne bouge plus (outil lâché, joueur parti, monstre en vue...)
task.spawn(function()
	while true do
		task.wait(R.PERIODE_VERIF)
		local maintenant = os.clock()
		for suivi in actifs do
			local son = suivi.frottement
			if not son or son.Parent == nil or maintenant - suivi.derniereAvance > R.ARRET_APRES then
				arreterFrottement(suivi)
			end
		end
	end
end)

for _, tache in CollectionService:GetTagged(Reglages.TAG_NETTOYABLE) do
	task.spawn(suivre, tache)
end
CollectionService:GetInstanceAddedSignal(Reglages.TAG_NETTOYABLE):Connect(suivre)
