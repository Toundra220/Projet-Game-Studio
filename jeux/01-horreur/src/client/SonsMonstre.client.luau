--[[
	Rôle    : sons du monstre chez le joueur :
	          - pas : un frottement à chaque demi-cycle de marche (il pose les deux pieds en même temps),
	            en 3D sur son HumanoidRootPart, audible de loin dans le couloir (Reglages.PAS_*).
	            Marche : PAS_1/2/3 au hasard sans répétition ; course : PAS_COURSE, plus fort.
	            Rien au repos ni quand le monstre est rangé (attribut Present = false).
	          - cri de détection (RemoteEvent MonstreVuJoueur) : CRI_DETECTION en 2D, une fois par poursuite.
	          Chaque son est créé par Lecteur : si l'ID est vide dans Shared/Sons, rien ne joue (un seul warn).
	          - cris pour un AUTRE joueur (RemoteEvent CriLointain : détection, attrapage) : en 3D depuis le
	            monstre, pour savoir où il chasse (Reglages.CRI_DISTANCE_*).
	          Le cri d'attrapage de la victime n'est pas ici (Screamer).
	Synchro : AnimationMonstre garde sa phase de marche pour lui. Au lieu de la recalculer (posture lissée,
	          vitesses de référence... copiées ici, donc à refaire à chaque réglage), on lit le résultat :
	          la rotation de la hanche gauche (Motor6D.Transform) change de signe à chaque demi-cycle,
	          exactement quand les pieds se croisent. Aucune modification d'AnimationMonstre.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Lecteur = require(script.Parent:WaitForChild("Audio"):WaitForChild("Lecteur"))

-- en dessous de cet angle (radians) la hanche est « au milieu » : on ignore (évite les faux pas à l'arrêt)
local SEUIL_ANGLE_HANCHE = 0.02

local monstre = workspace:WaitForChild("MonstreRodin")
local racine = monstre:WaitForChild("HumanoidRootPart")
local aleatoire = Random.new()

-- Modèles de sons (jamais joués : on joue des copies, pour que deux pas rapprochés ne se coupent pas)
local function creerPas(cle, volume)
	return Lecteur.creer(cle, Lecteur.Effets, racine, {
		Volume = volume,
		RollOffMode = Enum.RollOffMode.Linear, -- plein volume jusqu'au min, puis décroît jusqu'à 0 au max
		RollOffMinDistance = Reglages.PAS_DISTANCE_MIN,
		RollOffMaxDistance = Reglages.PAS_DISTANCE_MAX,
	})
end
local pasMarche = {}
for _, cle in { "PAS_1", "PAS_2", "PAS_3" } do
	local son = creerPas(cle, Reglages.VOLUME_PAS)
	if son then
		table.insert(pasMarche, son)
	end
end
local pasCourse = creerPas("PAS_COURSE", Reglages.VOLUME_PAS_COURSE)
-- son 2D : parent dans SoundService (pas dans le monde), donc non spatialisé
local criDetection = Lecteur.creer("CRI_DETECTION", Lecteur.Effets, SoundService, {
	Volume = Reglages.VOLUME_CRI_DETECTION,
})

-- les mêmes cris, en 3D sur le monstre, quand ils concernent un autre joueur
local crisLointains = {}
for cle, volume in { CRI_DETECTION = Reglages.VOLUME_CRI_DETECTION, CRI_ATTRAPAGE = Reglages.VOLUME_CRI_ATTRAPAGE } do
	local son = Lecteur.creer(cle, Lecteur.Effets, racine, {
		Name = cle .. "_LOIN",
		Volume = volume,
		RollOffMode = Enum.RollOffMode.Linear,
		RollOffMinDistance = Reglages.CRI_DISTANCE_MIN,
		RollOffMaxDistance = Reglages.CRI_DISTANCE_MAX,
	})
	crisLointains[cle] = son
end

-- Précharge pour que le premier pas ne soit pas en retard
local aPrecharger = table.clone(pasMarche)
if pasCourse then table.insert(aPrecharger, pasCourse) end
if criDetection then table.insert(aPrecharger, criDetection) end
if #aPrecharger > 0 then
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, aPrecharger)
	end)
end

local function jouerPas(modele)
	local son = modele:Clone()
	son.PlaybackSpeed = 1 + aleatoire:NextNumber(-Reglages.PAS_VARIATION_PITCH, Reglages.PAS_VARIATION_PITCH)
	son.Parent = racine
	son:Play()
	son.Ended:Once(function()
		son:Destroy()
	end)
	Debris:AddItem(son, 10) -- filet de sécurité si Ended n'arrive jamais (son pas chargé)
end

local dernierIndex = 0
local function pas()
	local allure = monstre:GetAttribute("Allure")
	if allure == "course" then
		if pasCourse then
			jouerPas(pasCourse)
		end
	elseif allure == "marche" and #pasMarche > 0 then
		-- jamais le même son deux fois de suite : on avance d'au moins 1 dans la liste
		local n = #pasMarche
		if n > 1 then
			dernierIndex = (dernierIndex + aleatoire:NextInteger(1, n - 1) - 1) % n + 1
		else
			dernierIndex = 1
		end
		jouerPas(pasMarche[dernierIndex])
	end
end

-- Détection des demi-cycles : même hanche que celle qu'anime AnimationMonstre
local hancheG = monstre:WaitForChild("HancheG"):WaitForChild("HancheG")
local signe = 0
RunService.Heartbeat:Connect(function()
	-- Heartbeat passe après RenderStepped : on lit la pose qu'AnimationMonstre vient d'écrire
	if monstre:GetAttribute("Present") == false then
		return
	end
	local angle = hancheG.Transform:ToEulerAnglesXYZ()
	local nouveau = if angle > SEUIL_ANGLE_HANCHE then 1 elseif angle < -SEUIL_ANGLE_HANCHE then -1 else 0
	if nouveau ~= 0 then
		if signe ~= 0 and nouveau ~= signe then
			pas()
		end
		signe = nouveau
	end
end)

-- Cri de détection : le serveur ne l'envoie qu'au joueur repéré
ReplicatedStorage:WaitForChild("Evenements"):WaitForChild("MonstreVuJoueur").OnClientEvent:Connect(function()
	if criDetection then
		criDetection.TimePosition = 0
		criDetection:Play()
	end
end)

ReplicatedStorage.Evenements:WaitForChild("CriLointain").OnClientEvent:Connect(function(cle)
	local son = crisLointains[cle]
	if son then
		son.TimePosition = 0
		son:Play()
	end
end)
