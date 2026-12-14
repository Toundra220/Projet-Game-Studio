--!strict
--[[
	Rôle    : vies des joueurs et enchaînement d'une prise par le monstre (voir jeux/01-horreur/CONTRAT.md).
	          Écoute ReplicatedStorage.MonstreContact (BindableEvent émis par MonstreIA, serveur seulement).
	          Attributs du Player (seule source de vérité, lus par le HUD et MonstreIA) :
	            Vies (nombre)          : vies restantes
	            Invulnerable (booléen) : vrai de la prise jusqu'à INVINCIBILITE_APRES_RETOUR s après le retour
	          Prise (t = envoi de JoueurAttrape) : -1 vie, joueur figé (racine ancrée, pas de mort du Humanoid :
	          il garde ses outils). S'il reste des vies : t + DUREE_SCREAMER + DELAI_TELEPORTATION, téléporté au
	          SpawnLocation ; t + DUREE_SCREAMER + DUREE_ECRAN_NOIR, il reprend la main (Respawn).
	          À 0 vie : PartieTerminee à t + DUREE_SCREAMER, puis à la fin de DUREE_GAME_OVER : retour au lobby.
	          Victoire : écran de félicitations, puis retour au lobby au clic (ChoixFin « Lobby ») ou après
	          DELAI_RETOUR_LOBBY. Retour au lobby : téléportation vers un serveur public (le lobby) depuis le
	          serveur de partie réservé ; dans Studio (pas de téléportation), nouveau personnage au Lobby.SpawnLobby.
	          Chaque prise a un numéro par joueur : un task.delay d'une prise abandonnée (joueur parti,
	          personnage recréé) ne fait plus rien.
	          L'ancien ServerStorage.PartieEchoueeEvent est retiré : personne ne l'écoutait (cherché dans src/
	          et dans Studio le 2026-11-28 ; seul MonstreIA_Complet, désactivé, le créait aussi).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-24 (modifié : 2026-11-28, refait selon CONTRAT.md : screamer, écran noir, figer sans tuer ;
	          2026-12-14, fin de partie = retour au lobby)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Modes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modes"))
local Evenements = require(script.Parent:WaitForChild("Evenements"))

-- Absent de Reglages : marge au-dessus du spawn pour ne pas apparaître dans le sol (studs)
local MARGE_SPAWN = 0.5
-- Absent de Reglages : hauteur racine -> pieds si le personnage n'a pas de Humanoid lisible (studs, R15 standard)
local HAUTEUR_RACINE_DEFAUT = 3

-- Trouve l'événement s'il existe déjà, sinon le crée (plusieurs scripts peuvent démarrer dans n'importe quel ordre)
local function trouverOuCreer(parent: Instance, nom: string): BindableEvent
	local existant = parent:FindFirstChild(nom)
	if existant and existant:IsA("BindableEvent") then
		return existant
	end
	local evenement = Instance.new("BindableEvent")
	evenement.Name = nom
	evenement.Parent = parent
	return evenement
end

local contact = trouverOuCreer(ReplicatedStorage, "MonstreContact")
local reinitialiserTaches = trouverOuCreer(ServerStorage, "ReinitialiserTaches")
local tempsVictoire = trouverOuCreer(ServerStorage, "TempsVictoire") -- écouté par Classement.server

-- Une prise en cours (de la prise jusqu'à Respawn)
type Prise = {
	numero: number,
	personnage: Model,
	racine: BasePart?,      -- nil si le personnage n'avait pas de HumanoidRootPart
	ancrageAvant: boolean,  -- état d'Anchored à remettre exactement en dé-figeant
}

local numeros: { [Player]: number } = {}    -- dernier numéro de séquence donné à chaque joueur
local prises: { [Player]: Prise } = {}      -- prise en cours (absente sinon)
local victorieux: { [Player]: Prise } = {}  -- joueurs sur l'écran de félicitations, en attente du retour au lobby

-- Nouveau numéro : tout task.delay qui porte un ancien numéro devient sans effet
local function nouveauNumero(joueur: Player): number
	local numero = (numeros[joueur] or 0) + 1
	numeros[joueur] = numero
	return numero
end

-- Vrai si ce numéro est toujours le dernier et que le joueur est encore là
local function estActuel(joueur: Player, numero: number): boolean
	return joueur.Parent == Players and numeros[joueur] == numero
end

-- Fin de l'invincibilité, seulement si aucune nouvelle séquence n'a commencé entre-temps
local function programmerFinInvincibilite(joueur: Player, numero: number)
	task.delay(Reglages.INVINCIBILITE_APRES_RETOUR, function()
		if estActuel(joueur, numero) then
			joueur:SetAttribute("Invulnerable", false)
		end
	end)
end

-- Fige le joueur : racine ancrée (on ne touche pas à WalkSpeed, posée à chaque image par Sprint)
local function figer(prise: Prise)
	local racine = prise.racine
	if racine then
		racine.AssemblyLinearVelocity = Vector3.zero
		racine.Anchored = true
	end
end

-- Rend la main : remet Anchored comme avant, seulement si c'est encore ce personnage
local function defiger(joueur: Player, prise: Prise)
	local racine = prise.racine
	if racine and racine.Parent and joueur.Character == prise.personnage then
		racine.Anchored = prise.ancrageAvant
		racine.AssemblyLinearVelocity = Vector3.zero
	end
end

-- Téléporte au SpawnLocation (un peu au-dessus, tourné comme lui) ; sans spawn, le joueur reste sur place
local function teleporterAuSpawn(prise: Prise)
	local spawn = workspace:FindFirstChild("SpawnLocation")
	if not (spawn and spawn:IsA("BasePart")) then
		warn("Vies : workspace.SpawnLocation introuvable, le joueur reste où il a été attrapé")
		return
	end
	local humanoid = prise.personnage:FindFirstChildOfClass("Humanoid")
	local racine = prise.racine
	local hauteur = HAUTEUR_RACINE_DEFAUT
	if humanoid and racine then
		hauteur = humanoid.HipHeight + racine.Size.Y / 2 -- des pieds au centre de la racine
	end
	local dessus = spawn.Size.Y / 2 + hauteur + MARGE_SPAWN
	prise.personnage:PivotTo(spawn.CFrame * CFrame.new(0, dessus, 0))
end

-- Le manoir est partagé : vrai si quelqu'un d'autre est en train d'y jouer
local function equipierEnJeu(joueur: Player): boolean
	for _, autre in Players:GetPlayers() do
		if autre ~= joueur and autre:GetAttribute("EnJeu") == true then
			return true
		end
	end
	return false
end

-- Nouvelle partie pour ce joueur : 3 vies, plus de clé. Le manoir (taches, chrono) n'est refait que si
-- demandé : le 0 vie d'un joueur ne doit pas effacer le ménage de ses équipiers.
local function relancer(joueur: Player, refaireManoir: boolean)
	joueur:SetAttribute("Vies", Reglages.VIES_DEPART)
	joueur:SetAttribute("Cle", nil) -- Cle.server la fait réapparaître si le manoir reste propre
	if refaireManoir then
		joueur:SetAttribute("DebutPartie", workspace:GetServerTimeNow()) -- le chrono repart (attribut posé par Partie.server)
		reinitialiserTaches:Fire(joueur) -- touche les taches de TOUS les joueurs
	end
end

-- Fin de l'écran noir : dé-figer, Respawn, invincibilité
local function terminer(joueur: Player, prise: Prise)
	defiger(joueur, prise)
	prises[joueur] = nil
	Evenements.Respawn:FireClient(joueur)
	programmerFinInvincibilite(joueur, prise.numero)
end

-- Serveur de partie réservé par LobbyZones (un serveur privé payant a un propriétaire : ce n'est pas une partie)
local serveurDePartie = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0

local enRoute: { [Player]: boolean } = {} -- téléportation vers le lobby demandée, pas encore partie

-- Retour dans la cour de ce serveur (Studio, ou téléportation ratée)
local function retourSurPlace(joueur: Player)
	-- shortcut: retour sur place (Studio ou téléportation ratée) : l'intro du client ne se rejoue pas, une 2e partie
	-- dans la même session part sans écran titre ni chrono ; à revoir si lobby et parties partagent un jour un serveur.
	joueur:SetAttribute("EnJeu", nil)
	joueur:SetAttribute("DansLeManoir", nil) -- LobbyZones ne le replace plus au manoir ; Eclairage rend la lumière
	joueur:SetAttribute("ChefGroupe", nil)
	joueur:SetAttribute("Invulnerable", false)
	relancer(joueur, not equipierEnJeu(joueur)) -- manoir remis en ordre s'il n'y reste personne
	joueur:LoadCharacter() -- seul spawn actif : Lobby.SpawnLobby
	Evenements.Respawn:FireClient(joueur) -- le client ferme l'écran de fin ou de félicitations
end

-- Fin de partie (victoire ou plus de vie) : retour au lobby, c'est-à-dire un serveur public de la place
local function retourAuLobby(joueur: Player)
	if joueur.Parent ~= Players or enRoute[joueur] then
		return
	end
	victorieux[joueur] = nil
	prises[joueur] = nil
	nouveauNumero(joueur) -- les task.delay de la prise ou de la victoire ne font plus rien
	if serveurDePartie then
		enRoute[joueur] = true
		local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { joueur })
		if ok then
			return -- reste sous l'écran noir jusqu'au départ (ou TeleportInitFailed plus bas)
		end
		enRoute[joueur] = nil
		warn("Vies : retour au lobby impossible (" .. tostring(err) .. "), retour dans la cour de ce serveur")
	end
	retourSurPlace(joueur)
end

-- La téléportation peut échouer après coup (serveur plein, réseau) : sans ça, le joueur resterait sous l'écran noir
TeleportService.TeleportInitFailed:Connect(function(joueur: Player, _resultat, message: string)
	if enRoute[joueur] then
		enRoute[joueur] = nil
		warn("Vies : retour au lobby raté (" .. tostring(message) .. "), retour dans la cour de ce serveur")
		retourSurPlace(joueur)
	end
end)

local function surContact(joueur: unknown)
	-- BindableEvent serveur : seul MonstreIA l'émet, mais on vérifie quand même ce qu'on reçoit
	if typeof(joueur) ~= "Instance" or not (joueur :: Instance):IsA("Player") then
		return
	end
	local j = joueur :: Player
	if j.Parent ~= Players or j:GetAttribute("Invulnerable") == true then
		return -- parti, ou déjà pris / encore invincible
	end
	local personnage = j.Character
	local humanoid = personnage and personnage:FindFirstChildOfClass("Humanoid")
	if not (personnage and humanoid and humanoid.Health > 0) then
		return -- pas de corps vivant à attraper
	end

	-- Anti-doublon : posé avant tout le reste (deux contacts dans la même image -> le second s'arrête au-dessus)
	j:SetAttribute("Invulnerable", true)

	local vies = j:GetAttribute("Vies")
	if type(vies) ~= "number" then
		vies = Reglages.VIES_DEPART
	end
	local restantes = math.max(0, (vies :: number) - 1)
	j:SetAttribute("Vies", restantes)
	local partieFinie = restantes <= 0

	local trouvee = personnage:FindFirstChild("HumanoidRootPart")
	local racine: BasePart? = if trouvee and trouvee:IsA("BasePart") then trouvee else nil
	local prise: Prise = {
		numero = nouveauNumero(j),
		personnage = personnage,
		racine = racine,
		ancrageAvant = if racine then racine.Anchored else false,
	}
	if prise.racine == nil then
		warn(("Vies : %s n'a pas de HumanoidRootPart, il n'est pas figé"):format(j.Name))
	end
	prises[j] = prise

	Evenements.JoueurAttrape:FireClient(j, restantes)
	for _, autre in Players:GetPlayers() do
		if autre ~= j then
			Evenements.CriLointain:FireClient(autre, "CRI_ATTRAPAGE")
		end
	end
	figer(prise)

	-- Chaque étape vérifie que la prise est toujours la bonne (même numéro, même personnage)
	local function encoreValide(): boolean
		return estActuel(j, prise.numero) and j.Character == prise.personnage
	end

	if partieFinie then
		task.delay(Reglages.DUREE_SCREAMER, function()
			if encoreValide() then
				Evenements.PartieTerminee:FireClient(j)
			end
		end)
	end
	task.delay(Reglages.DUREE_SCREAMER + Reglages.DELAI_TELEPORTATION, function()
		if encoreValide() then
			teleporterAuSpawn(prise) -- caché par l'écran noir ou l'écran de fin
		end
	end)
	local duree = if partieFinie then Reglages.DUREE_GAME_OVER else Reglages.DUREE_ECRAN_NOIR
	task.delay(Reglages.DUREE_SCREAMER + duree, function()
		if not encoreValide() then
			return
		end
		if partieFinie then
			retourAuLobby(j)
		else
			terminer(j, prise)
		end
	end)
end

-- Personnage recréé pendant une prise (mort par autre chose, reset) : on abandonne la prise en cours
-- (ses task.delay ne feront plus rien) et on la termine tout de suite sur le nouveau personnage.
local function surPersonnage(joueur: Player, personnage: Model)
	local prise = prises[joueur]
	if not prise or prise.personnage == personnage then
		return
	end
	prises[joueur] = nil
	local numero = nouveauNumero(joueur)
	local vies = joueur:GetAttribute("Vies")
	if type(vies) ~= "number" or vies <= 0 then
		relancer(joueur, not equipierEnJeu(joueur))
	end
	-- l'ancien personnage (ancré) est détruit par Roblox : rien à dé-figer sur le nouveau
	Evenements.Respawn:FireClient(joueur) -- le client quitte l'écran noir / de fin
	joueur:SetAttribute("Invulnerable", true)
	programmerFinInvincibilite(joueur, numero)
end

-- Victoire : tout est propre, un joueur ouvre la porte d'entrée la clé en main : toute l'équipe en jeu gagne.
-- Le serveur seul décide et chronomètre. Félicitations, puis lobby au clic (ChoixFin) ou après DELAI_RETOUR_LOBBY.

local function gagner(joueur: Player, personnage: Model, racine: BasePart): number
	joueur:SetAttribute("Invulnerable", true)
	local enCours = prises[joueur] -- équipier attrapé à ce moment : sa racine est déjà ancrée par la prise
	local ancrage = racine.Anchored
	if enCours and enCours.personnage == personnage then
		ancrage = enCours.ancrageAvant
	end
	local prise: Prise = { numero = nouveauNumero(joueur), personnage = personnage, racine = racine, ancrageAvant = ancrage }
	prises[joueur] = prise
	victorieux[joueur] = prise
	figer(prise)
	local debut = joueur:GetAttribute("DebutPartie")
	local duree = if type(debut) == "number" then workspace:GetServerTimeNow() - debut else 0
	local vies = joueur:GetAttribute("Vies")
	Evenements.Victoire:FireClient(joueur, duree, Modes.courant().nom, if type(vies) == "number" then vies else 0)
	task.delay(Reglages.DELAI_RETOUR_LOBBY, function()
		if victorieux[joueur] == prise then
			retourAuLobby(joueur)
		end
	end)
	return duree
end

-- Au classement, un groupe est représenté par le créateur de son cercle (attribut ChefGroupe, LobbyZones)
local function gagnerEnEquipe()
	local temps: { [number]: number } = {}
	for _, joueur in Players:GetPlayers() do
		local personnage = joueur.Character
		local humanoid = personnage and personnage:FindFirstChildOfClass("Humanoid")
		local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
		if joueur:GetAttribute("EnJeu") == true and personnage and humanoid and humanoid.Health > 0
			and racine and racine:IsA("BasePart") then
			local duree = gagner(joueur, personnage, racine)
			local chef = joueur:GetAttribute("ChefGroupe")
			local id = if type(chef) == "number" then chef else joueur.UserId
			temps[id] = math.max(temps[id] or 0, duree)
		end
	end
	for id, duree in temps do
		tempsVictoire:Fire(id, Modes.courant().nom, duree)
	end
end

-- « Retour au lobby » : seulement pour un joueur sur l'écran de félicitations
Evenements.ChoixFin.OnServerEvent:Connect(function(joueur: Player, choix: unknown)
	if victorieux[joueur] and choix == "Lobby" then
		retourAuLobby(joueur)
	end
end)

-- ===== Porte d'entrée : s'ouvre seulement avec la clé EN MAIN (outil CleManoir de Cle.server) =====
local porteOuverte = false

local function surveillerPorte()
	local porte = workspace:FindFirstChild("PorteEntree", true)
	local battant = porte and porte:IsA("Model") and porte.PrimaryPart
	if not (porte and battant) then
		warn("Vies : PorteEntree (avec PrimaryPart) introuvable, pas de victoire possible")
		return
	end
	local cadre, taille = porte:GetBoundingBox()
	workspace:SetAttribute("PositionPorte", cadre.Position) -- lu par la flèche du client (EffetCle), même hors streaming
	local bloqueur = porte:FindFirstChild("Bloqueur")
	local ferme = battant.CFrame
	-- charnière sur le bord gauche du battant (vu de l'intérieur, côté -X local)
	local charniere = ferme * CFrame.new(-battant.Size.X / 2, 0, 0)
	local relatif = charniere:ToObjectSpace(ferme)
	local angle = Instance.new("NumberValue")
	angle.Changed:Connect(function(a: number)
		battant.CFrame = charniere * CFrame.Angles(0, math.rad(a), 0) * relatif
	end)

	-- l'invite à hauteur de poignée, côté intérieur (celui du SpawnLocation du hall) : la distance se mesure de là
	local spawn = workspace:FindFirstChild("SpawnLocation")
	local versInterieur = if spawn and spawn:IsA("BasePart") then (spawn.Position - battant.Position) else -battant.CFrame.LookVector
	local poignee = Instance.new("Attachment")
	poignee.Name = "Poignee"
	poignee.Parent = battant
	poignee.WorldPosition = Vector3.new(battant.Position.X, cadre.Position.Y - taille.Y / 2 + 4.5, battant.Position.Z)
		+ Vector3.new(0, 0, math.sign(versInterieur.Z) * (battant.Size.Z / 2 + 0.3)) -- la façade est alignée sur Z (non vérifié pour une autre porte)

	local invite = Instance.new("ProximityPrompt")
	invite.Name = "OuvrirPorte"
	invite.ActionText = "Ouvrir la porte"
	invite.ObjectText = "Porte d'entrée"
	invite.MaxActivationDistance = Reglages.DISTANCE_PORTE + 3
	invite.RequiresLineOfSight = true
	invite.Parent = poignee

	invite.Triggered:Connect(function(joueur)
		local personnage = joueur.Character
		local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
		if porteOuverte or prises[joueur] or joueur:GetAttribute("EnJeu") ~= true or not (racine and racine:IsA("BasePart")) then
			return
		end
		-- distance revérifiée ici : le client déclenche l'invite
		local p = cadre:PointToObjectSpace(racine.Position)
		if math.abs(p.X) > taille.X / 2 + 2 or math.abs(p.Z) > Reglages.DISTANCE_PORTE + 4 then
			return
		end
		local taches = workspace:FindFirstChild("Taches")
		local total = taches and taches:GetAttribute("Total")
		local propre = taches and type(total) == "number" and total > 0 and taches:GetAttribute("Restantes") == 0
		if not propre or joueur:GetAttribute("Cle") ~= true then
			Evenements.PorteRefusee:FireClient(joueur, "La porte est fermée à clé.")
			return
		end
		local enMain = personnage and personnage:FindFirstChildOfClass("Tool")
		if not (enMain and enMain.Name == "CleManoir") then
			Evenements.PorteRefusee:FireClient(joueur, "Il te faut la clé en main.")
			return
		end
		porteOuverte = true
		invite.Enabled = false
		workspace:SetAttribute("PorteOuverte", true) -- le client joue la serrure (EffetCle)
		if bloqueur and bloqueur:IsA("BasePart") then
			bloqueur.CanCollide = false
		end
		TweenService:Create(angle, TweenInfo.new(Reglages.DUREE_OUVERTURE_PORTE, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ Value = Reglages.ANGLE_PORTE }):Play()
		task.wait(Reglages.DUREE_OUVERTURE_PORTE)
		gagnerEnEquipe()
	end)

	-- Partie relancée (une tache redevient sale) : la porte se referme
	local function refermer()
		local taches = workspace:FindFirstChild("Taches")
		if porteOuverte and taches and taches:GetAttribute("Restantes") ~= 0 then
			porteOuverte = false
			workspace:SetAttribute("PorteOuverte", nil)
			angle.Value = 0
			battant.CFrame = ferme
			if bloqueur and bloqueur:IsA("BasePart") then
				bloqueur.CanCollide = true
			end
			invite.Enabled = true
		end
	end
	local taches = workspace:WaitForChild("Taches")
	taches:GetAttributeChangedSignal("Restantes"):Connect(refermer)
end
task.spawn(surveillerPorte)

local function initialiser(joueur: Player)
	joueur:SetAttribute("Vies", Reglages.VIES_DEPART)
	joueur:SetAttribute("Invulnerable", false)
	joueur.CharacterAdded:Connect(function(personnage)
		surPersonnage(joueur, personnage)
	end)
end

Players.PlayerAdded:Connect(initialiser)
for _, joueur in Players:GetPlayers() do
	initialiser(joueur)
end

-- Le joueur part pendant une prise : on oublie tout (les task.delay voient joueur.Parent ~= Players)
Players.PlayerRemoving:Connect(function(joueur)
	numeros[joueur] = nil
	prises[joueur] = nil
	victorieux[joueur] = nil
	enRoute[joueur] = nil
end)

contact.Event:Connect(surContact)
