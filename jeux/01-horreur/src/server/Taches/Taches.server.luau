--!strict
--[[
	Rôle    : prépare les taches de ménage au démarrage du serveur.
	          Pour chaque objet de Workspace.Taches portant l'attribut TypeTache (« Sol » ou « Mur ») :
	          - pose le tag Nettoyable (les outils ne ciblent que des objets taggés),
	          - pose DureeNettoyage et FacteurBruit d'après ReglagesTaches (une seule source de chiffres),
	          - repart d'une tache propre (retire Progression et Nettoye),
	          - force « sans collision » : le joueur et le monstre passent à travers, rien ne bloque le chemin.
	          Compte les taches (attributs Total et Restantes sur le dossier) et écrit dans la Sortie
	          chaque tache nettoyée.
	          Remise à zéro (fin de partie, émise par Vies.server) : BindableEvent ServerStorage.ReinitialiserTaches.
	          Une tache nettoyée n'est pas détruite (Nettoyage.effacer la rend transparente, coupe CanQuery et
	          sa lumière, retire le tag, pose Nettoye) : on remet ce qu'on avait noté en la préparant.
	          Aucune règle de jeu ici : le nettoyage est fait par les outils
	          (Outils/Utilisations/Nettoyage), le bruit est entendu par MonstreIA.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-25 (modifié : 2026-11-28, remise à zéro des taches)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local DefinitionsOutils = require(Partage:WaitForChild("Outils"):WaitForChild("DefinitionsOutils"))
local ReglagesTaches = require(Partage:WaitForChild("Taches"):WaitForChild("ReglagesTaches"))
local EvenementsServeur = require(script.Parent.Parent:WaitForChild("Outils"):WaitForChild("EvenementsServeur"))

local Outils = DefinitionsOutils.Reglages

local dossier = workspace:WaitForChild(ReglagesTaches.NOM_DOSSIER, 15)
if not dossier then
	warn("Taches : Workspace." .. ReglagesTaches.NOM_DOSSIER .. " est introuvable, aucune tache préparée")
	return
end

local actives: { [Instance]: string } = {} -- taches pas encore nettoyées, avec leur type
local toutes: { [Instance]: string } = {}  -- toutes les taches préparées (nettoyées ou non), avec leur type

-- Ce que Nettoyage.effacer change, noté à la préparation pour pouvoir le remettre
type Sauvegarde = { instance: Instance, proprietes: { [string]: any } }
local origines: { [Instance]: { Sauvegarde } } = {}
local nettoyeA: { [Instance]: number } = {} -- os.clock() de la fin du nettoyage

-- Une tache nettoyée il y a moins de MARGE_FONDU s est remise après, sinon le fondu d'effacement en cours l'écraserait
local Nettoyage = require(script.Parent.Parent:WaitForChild("Outils"):WaitForChild("Utilisations"):WaitForChild("Nettoyage"))
local MARGE_FONDU = Nettoyage.DUREE_EFFACEMENT + 0.2
local total = 0
local restantes = 0

local function publierCompteurs()
	dossier:SetAttribute(ReglagesTaches.ATTRIBUT_TOTAL, total)
	dossier:SetAttribute(ReglagesTaches.ATTRIBUT_RESTANTES, restantes)
end

-- Toutes les parties de l'objet (lui-même s'il en est une)
local function lesParties(objet: Instance): { BasePart }
	local parties: { BasePart } = {}
	if objet:IsA("BasePart") then
		table.insert(parties, objet)
	end
	for _, descendant in objet:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parties, descendant)
		end
	end
	return parties
end

local function preparer(objet: Instance)
	local nomType = objet:GetAttribute(ReglagesTaches.ATTRIBUT_TYPE)
	if nomType == nil or toutes[objet] ~= nil then
		return -- pas une tache, ou déjà prête
	end

	local typeTache = ReglagesTaches.obtenirType(nomType)
	if typeTache == nil then
		warn(("Taches : %s a un TypeTache inconnu (%s), ignorée"):format(objet:GetFullName(), tostring(nomType)))
		return
	end
	if not (objet:IsA("Model") or objet:IsA("BasePart")) then
		warn(("Taches : %s doit être un Model ou une BasePart, ignorée"):format(objet:GetFullName()))
		return
	end
	local parties = lesParties(objet)
	if #parties == 0 then
		warn(("Taches : %s n'a aucune partie visible, ignorée"):format(objet:GetFullName()))
		return
	end
	if objet:IsA("Model") and objet.PrimaryPart == nil then
		-- GetBoundingBox suivrait l'orientation de la première partie venue : centre et portée faussés
		warn(("Taches : %s n'a pas de PrimaryPart (une partie à plat, sans inclinaison)"):format(objet:GetFullName()))
	end

	for _, partie in parties do
		partie.Anchored = true
		partie.CanCollide = false -- ni obstacle pour le joueur, ni pour le chemin du monstre
		partie.CanTouch = false
		partie.CanQuery = true    -- les rayons de visée des outils doivent la toucher (LigneDeVue)
	end

	-- Valeurs d'origine (après les réglages ci-dessus) : ce que la remise à zéro devra remettre
	local sauvegardes: { Sauvegarde } = {}
	local elements: { Instance } = objet:GetDescendants()
	table.insert(elements, objet)
	for _, element in elements do
		if element:IsA("BasePart") then
			table.insert(sauvegardes, { instance = element, proprietes = {
				Transparency = element.Transparency, CanQuery = element.CanQuery,
				CanCollide = element.CanCollide, CanTouch = element.CanTouch } })
		elseif element:IsA("Decal") or element:IsA("Texture") then
			table.insert(sauvegardes, { instance = element, proprietes = { Transparency = element.Transparency } })
		elseif element:IsA("Light") then
			table.insert(sauvegardes, { instance = element, proprietes = { Brightness = element.Brightness, Enabled = element.Enabled } })
		end
	end
	origines[objet] = sauvegardes

	objet:SetAttribute(Outils.ATTRIBUT_DUREE, typeTache.duree * ReglagesTaches.multiplicateurDe(objet))
	objet:SetAttribute(Outils.ATTRIBUT_FACTEUR_BRUIT, typeTache.facteurBruit)
	objet:SetAttribute(Outils.ATTRIBUT_NETTOYE, nil)
	objet:SetAttribute(Outils.ATTRIBUT_PROGRESSION, nil)
	CollectionService:AddTag(objet, Outils.TAG_NETTOYABLE)

	actives[objet] = tostring(nomType)
	toutes[objet] = tostring(nomType)
	total += 1
	restantes += 1
	publierCompteurs()
end

for _, descendant in dossier:GetDescendants() do
	preparer(descendant)
end

-- Une tache ajoutée après le démarrage est préparée aussi (on attend la fin de sa création : task.defer)
dossier.DescendantAdded:Connect(function(descendant: Instance)
	task.defer(preparer, descendant)
end)

-- Une tache détruite avant d'être nettoyée ne compte plus
dossier.DescendantRemoving:Connect(function(descendant: Instance)
	toutes[descendant] = nil
	origines[descendant] = nil
	nettoyeA[descendant] = nil
	if actives[descendant] ~= nil then
		actives[descendant] = nil
		total -= 1
		restantes -= 1
		publierCompteurs()
	end
end)

-- Une tache nettoyée (le serveur a décidé : voir Nettoyage.finir) : compteur et trace dans la Sortie
EvenementsServeur.obtenir().termine.Event:Connect(function(joueur: unknown, cible: unknown, idOutil: unknown)
	if typeof(cible) ~= "Instance" then
		return
	end
	local tache = cible :: Instance
	if actives[tache] == nil then
		return
	end
	actives[tache] = nil
	nettoyeA[tache] = os.clock()
	restantes -= 1
	publierCompteurs()
	local nomJoueur = if typeof(joueur) == "Instance" then (joueur :: Instance).Name else "?"
	print(("[Taches] %s nettoyée par %s (%s) : %d restante(s) sur %d"):format(
		tache:GetFullName(), nomJoueur, tostring(idOutil), restantes, total))
	if restantes == 0 then
		print("[Taches] toutes les taches sont nettoyées")
	end
end)

-- Remet une tache nettoyée comme au départ. L'ordre compte pour les clients (EffetsNettoyage,
-- GouttesSlime) : apparence et attributs d'abord, le tag en dernier (ils relisent tout quand il revient).
local function remettre(tache: Instance)
	if toutes[tache] == nil or actives[tache] ~= nil then
		return -- détruite entre-temps, ou déjà remise
	end
	for _, sauvegarde in origines[tache] or {} do
		if sauvegarde.instance:IsDescendantOf(tache) or sauvegarde.instance == tache then
			for nom, valeur in sauvegarde.proprietes do
				(sauvegarde.instance :: any)[nom] = valeur
			end
		end
	end
	tache:SetAttribute(Outils.ATTRIBUT_NETTOYE, nil)
	tache:SetAttribute(Outils.ATTRIBUT_PROGRESSION, 0) -- 0 et pas nil : le client repart de l'opacité d'origine
	CollectionService:AddTag(tache, Outils.TAG_NETTOYABLE)
	nettoyeA[tache] = nil
	actives[tache] = toutes[tache]
	restantes += 1
	publierCompteurs()
end

-- Toutes les taches redeviennent sales (fin de partie). Touche TOUS les joueurs du serveur.
local reinitialiser = ServerStorage:FindFirstChild("ReinitialiserTaches")
if not (reinitialiser and reinitialiser:IsA("BindableEvent")) then
	reinitialiser = Instance.new("BindableEvent")
	reinitialiser.Name = "ReinitialiserTaches"
	reinitialiser.Parent = ServerStorage
end
(reinitialiser :: BindableEvent).Event:Connect(function()
	local maintenant = os.clock()
	total = 0
	for tache in toutes do
		total += 1
		if actives[tache] ~= nil then
			-- pas encore nettoyée : on efface seulement le travail commencé
			if tache:GetAttribute(Outils.ATTRIBUT_PROGRESSION) ~= nil then
				tache:SetAttribute(Outils.ATTRIBUT_PROGRESSION, 0)
			end
		else
			local attente = MARGE_FONDU - (maintenant - (nettoyeA[tache] or -math.huge))
			if attente > 0 then
				task.delay(attente, remettre, tache) -- son fondu d'effacement n'est pas fini
			else
				remettre(tache)
			end
		end
	end
	publierCompteurs()
	-- pas de compte ici : les taches qui finissent leur fondu sont remises un peu plus tard
	print(("[Taches] remise à zéro des %d taches"):format(total))
end)

-- Résumé au démarrage
local parType: { [string]: number } = {}
for _, nomType in actives do
	parType[nomType] = (parType[nomType] or 0) + 1
end
local detail: { string } = {}
for nomType, nombre in parType do
	table.insert(detail, ("%s %d"):format(nomType, nombre))
end
table.sort(detail)
print(("[Taches] %d taches prêtes (%s)"):format(total, table.concat(detail, ", ")))
