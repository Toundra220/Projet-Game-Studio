--!strict
--[[
	Rôle    : meilleurs temps par mode de difficulté, communs à TOUS les serveurs (OrderedDataStore),
	          affichés sur les trois tableaux de la cour (Workspace.Lobby.Tableaux, construits par
	          outils-studio/ConstruireTableaux) : rang, nom, photo, temps.
	          Écrit à la victoire : BindableEvent serveur ServerStorage.TempsVictoire (userId, mode,
	          secondes), tiré par Vies.server. Aucun RemoteEvent entrant : un client ne peut pas envoyer de temps.
	          Après l'écriture, envoie à l'équipe son rang (RemoteEvent RangClassement) s'il est au tableau.
	          Une partie en groupe est inscrite au nom du créateur du cercle (Vies.server).
	          Un joueur n'a qu'une ligne par mode (son meilleur temps). Clé = UserId, valeur en millisecondes.
	          Chaque serveur relit les tableaux toutes les PERIODE secondes.
	          En Studio, les données vont dans des magasins séparés (suffixe _Studio) ; sans « Studio
	          Access to API Services », elles ne vivent que le temps du test et le tableau le dit.
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-10 (modifié : 2026-12-14, rang envoyé à l'équipe)
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local UserService = game:GetService("UserService")

local Modes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modes"))
local Evenements = require(script.Parent:WaitForChild("Evenements"))

local PERIODE = 60   -- secondes entre deux lectures (loin des limites de requêtes)
local LIGNES = 10
local ESSAIS = 3
local SUFFIXE = if RunService:IsStudio() then "_Studio" else ""

type Entree = { userId: number, ms: number }

local function formater(ms: number): string
	local dixiemes = ms // 100
	return ("%d:%02d,%d"):format(dixiemes // 600, dixiemes // 10 % 60, dixiemes % 10)
end
assert(formater(65432) == "1:05,4" and formater(900) == "0:00,9", "Classement.formater faux")

local memoire: { [string]: { [number]: number } } = {} -- repli Studio sans accès aux API
local sansMagasin = false

local function magasin(mode: string): OrderedDataStore
	return DataStoreService:GetOrderedDataStore("Temps_" .. mode .. SUFFIXE)
end

-- Réessaie quelques fois : écrire « le plus petit des deux » peut être rejoué sans risque
local function essayer<T>(action: () -> T): (boolean, T?)
	for essai = 1, ESSAIS do
		local ok, resultat = pcall(action)
		if ok then
			return true, resultat
		end
		if RunService:IsStudio() and tostring(resultat):find("Studio access") then
			sansMagasin = true
			return false, nil
		end
		warn("Classement : " .. tostring(resultat))
		if essai < ESSAIS then
			task.wait(2 ^ essai)
		end
	end
	return false, nil
end

local function lireMemoire(mode: string): { Entree }
	local liste: { Entree } = {}
	for userId, ms in memoire[mode] or {} do
		table.insert(liste, { userId = userId, ms = ms })
	end
	table.sort(liste, function(a, b)
		return a.ms < b.ms
	end)
	return liste
end

-- Les meilleurs temps (du plus court au plus long), ou nil si la lecture a échoué
local function lire(mode: string): { Entree }?
	if not sansMagasin then
		local ok, page = essayer(function()
			return magasin(mode):GetSortedAsync(true, LIGNES):GetCurrentPage()
		end)
		if ok and page then
			local liste: { Entree } = {}
			for _, e in page :: { any } do
				local userId = tonumber(e.key)
				if userId then
					table.insert(liste, { userId = userId, ms = e.value })
				end
			end
			return liste
		end
		if not sansMagasin then
			return nil
		end
	end
	return lireMemoire(mode)
end

local noms: { [number]: string } = {}
local function chercherNoms(entrees: { Entree })
	local inconnus = {}
	for _, e in entrees do
		if not noms[e.userId] and e.userId > 0 then
			table.insert(inconnus, e.userId)
		end
	end
	if #inconnus > 0 then
		local ok, infos = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(inconnus)
		end)
		if ok then
			for _, info in infos do
				noms[info.Id] = info.DisplayName
			end
		end
	end
end

local function tableau(mode: string): Instance?
	local lobby = workspace:FindFirstChild("Lobby")
	local tableaux = lobby and lobby:FindFirstChild("Tableaux")
	local modele = tableaux and tableaux:FindFirstChild(mode)
	return modele and modele:FindFirstChild("Feuille", true)
end

-- Met à jour le tableau du mode et rend les entrées lues (nil si la lecture a échoué)
local function afficher(mode: string): { Entree }?
	local entrees = lire(mode)
	local feuille = tableau(mode)
	if not feuille then
		return entrees
	end
	local note = feuille:FindFirstChild("Note") :: TextLabel
	if not entrees then
		note.Text = "Classement indisponible pour le moment." -- on garde les lignes déjà affichées
		return nil
	end
	chercherNoms(entrees)
	for rang = 1, LIGNES do
		local ligne = feuille:FindFirstChild("Ligne" .. rang) :: Frame
		local e = entrees[rang]
		ligne.Visible = e ~= nil
		if e then
			(ligne:FindFirstChild("Nom") :: TextLabel).Text = noms[e.userId] or "Joueur";
			(ligne:FindFirstChild("Photo") :: ImageLabel).Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(math.max(e.userId, 1));
			(ligne:FindFirstChild("Temps") :: TextLabel).Text = formater(e.ms)
		end
	end
	(feuille:FindFirstChild("Vide") :: TextLabel).Visible = #entrees == 0
	note.Text = if sansMagasin then "Test Studio : temps non sauvegardés." else ""
	return entrees
end

-- Rang de userId une fois ms écrit, dans les LIGNES premiers, sinon nil. La liste lue juste après l'écriture
-- peut être l'ancienne (cache de l'OrderedDataStore) : on y remet nous-mêmes le temps qu'on vient d'écrire.
local function rangApres(entrees: { Entree }, userId: number, ms: number): number?
	local liste: { Entree } = {}
	local trouve = false
	for _, e in entrees do
		if e.userId == userId then
			trouve = true
			table.insert(liste, { userId = userId, ms = math.min(e.ms, ms) })
		else
			table.insert(liste, e)
		end
	end
	if not trouve then
		table.insert(liste, { userId = userId, ms = ms })
	end
	table.sort(liste, function(a, b)
		return a.ms < b.ms
	end)
	for rang = 1, math.min(#liste, LIGNES) do
		if liste[rang].userId == userId then
			return rang
		end
	end
	return nil
end
do -- vérifications : liste en retard, meilleur temps gardé, hors tableau
	local l = { { userId = 1, ms = 500 }, { userId = 2, ms = 900 } }
	assert(rangApres(l, 3, 700) == 2 and rangApres(l, 2, 400) == 1 and rangApres(l, 1, 800) == 1, "Classement.rangApres faux")
	local plein = {}
	for i = 1, LIGNES do
		plein[i] = { userId = i, ms = i }
	end
	assert(rangApres(plein, 99, 1000) == nil, "Classement.rangApres hors tableau")
end

local enCours = 0 -- écritures pas finies : le serveur les attend avant de fermer

local function enregistrer(userId: number, mode: string, ms: number)
	enCours += 1
	if not sansMagasin then
		essayer(function()
			magasin(mode):UpdateAsync(tostring(userId), function(ancien: number?): number?
				return if ancien == nil or ms < ancien then ms else nil -- nil : on garde l'ancien
			end)
			return true
		end)
	end
	if sansMagasin then
		local temps = memoire[mode] or {}
		temps[userId] = math.min(ms, temps[userId] or ms)
		memoire[mode] = temps
	end
	enCours -= 1
	-- rang de l'équipe (représentée par son chef) envoyé à ses membres, s'il est dans le tableau
	local entrees = afficher(mode)
	if not entrees then
		return
	end
	local rang = rangApres(entrees, userId, ms)
	if not rang then
		return
	end
	for _, joueur in Players:GetPlayers() do
		local chef = joueur:GetAttribute("ChefGroupe")
		if (if type(chef) == "number" then chef else joueur.UserId) == userId then
			Evenements.RangClassement:FireClient(joueur, rang, mode)
		end
	end
end

local victoire = ServerStorage:FindFirstChild("TempsVictoire")
if not (victoire and victoire:IsA("BindableEvent")) then
	victoire = Instance.new("BindableEvent")
	victoire.Name = "TempsVictoire"
	victoire.Parent = ServerStorage
end
(victoire :: BindableEvent).Event:Connect(function(userId: unknown, mode: unknown, secondes: unknown)
	if type(userId) == "number" and Modes.existe(mode) and type(secondes) == "number" and secondes > 0 and secondes < 1e6 then
		enregistrer(userId, mode :: string, math.floor(secondes * 1000))
	end
end)

game:BindToClose(function()
	while enCours > 0 do
		task.wait()
	end
end)

while true do
	for _, mode in Modes.ORDRE do
		afficher(mode)
	end
	task.wait(PERIODE)
end
