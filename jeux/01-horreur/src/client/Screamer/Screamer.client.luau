--!strict
--[[
	Rôle    : séquence vue par le joueur quand le monstre l'attrape (voir jeux/01-horreur/CONTRAT.md).
	          JoueurAttrape (viesRestantes) : screamer plein écran pendant Reglages.DUREE_SCREAMER
	            (flash, zoom rapide, alternance visage / bouche ouverte, tremblement, cri d'attrapage),
	            puis coupure sèche et écran noir s'il reste des vies.
	          PartieTerminee : écran de fin. Respawn : fondu de sortie, et coupe le screamer s'il tourne encore.
	          Rien n'est décidé ici : le serveur (Vies.server) fige, téléporte et envoie les événements ;
	          ce script ne fait que l'affichage.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-28
]]

-- rbxassetid à coller après l'upload de assets/screamer/screamer_visage.png (ex. "rbxassetid://123456789")
local IMAGE_VISAGE = "rbxassetid://103838616185218"
-- rbxassetid à coller après l'upload de assets/screamer/screamer_bouche.png
local IMAGE_BOUCHE = "rbxassetid://128145970439682"

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Client = script.Parent.Parent
local EcranNoir = require(Client:WaitForChild("Interface"):WaitForChild("EcranNoir"))
local EcranFin = require(Client:WaitForChild("Interface"):WaitForChild("EcranFin"))
local Lecteur = require(Client:WaitForChild("Audio"):WaitForChild("Lecteur"))

local Evenements = ReplicatedStorage:WaitForChild("Evenements")
local joueurAttrape = Evenements:WaitForChild("JoueurAttrape") :: RemoteEvent
local partieTerminee = Evenements:WaitForChild("PartieTerminee") :: RemoteEvent
local respawn = Evenements:WaitForChild("Respawn") :: RemoteEvent

-- Absents de Reglages (à y déplacer si l'orchestrateur le veut) :
local DUREE_FLASH = 0.08          -- secondes du flash blanc au tout début (un seul flash : sous la limite de 3/s)
local FORCE_FLASH = 0.85          -- opacité du flash au départ (0 à 1)
local DECALAGE_MAX = 0.035        -- tremblement maximal de l'image, en fraction de l'écran
local PART_FINALE_BOUCHE = 0.8    -- à partir de 80 % du screamer, la bouche reste ouverte jusqu'à la fin
local PERIODE_PULSATION = 0.45    -- repli sans image : pulsation lente du rouge (environ 2 par seconde)
local MARGE_SECURITE = 3          -- secondes de plus que le serveur avant de forcer la sortie si Respawn n'arrive pas

local DISPLAY_ORDER = 90 -- au dessus du HUD, sous l'écran noir (100) et l'écran de fin (110)
local ROUGE_SOMBRE = Color3.fromRGB(45, 0, 0)
local ROUGE_VIF = Color3.fromRGB(110, 6, 6)

local avecImages = IMAGE_VISAGE ~= "" and IMAGE_BOUCHE ~= ""
if not avecImages then
	warn("Screamer : IMAGE_VISAGE / IMAGE_BOUCHE vides (images pas encore uploadées), repli sans image")
end

-- Vrai quand on doit montrer la bouche : alternance régulière, puis tout le temps à la fin.
-- Rythme fixe (pas d'accélération) : il reste sous 3 cycles par seconde (WCAG 2.3.1).
-- t = secondes depuis le début, duree = durée totale du screamer.
local function choisirBouche(t: number, duree: number): boolean
	local p = math.clamp(t / duree, 0, 1)
	local phase = (t % (2 * Reglages.SCREAMER_PERIODE_BOUCHE)) / (2 * Reglages.SCREAMER_PERIODE_BOUCHE)
	return p >= PART_FINALE_BOUCHE or phase >= 0.5
end
assert(Reglages.SCREAMER_PERIODE_BOUCHE >= 1 / 6, "Screamer : SCREAMER_PERIODE_BOUCHE trop court (plus de 3 cycles par seconde)")
-- Vérification au chargement : on commence sur le visage et on finit sur la bouche
assert(not choisirBouche(0, Reglages.DUREE_SCREAMER), "Screamer : doit commencer sur le visage")
assert(choisirBouche(Reglages.DUREE_SCREAMER, Reglages.DUREE_SCREAMER), "Screamer : doit finir sur la bouche")

-- Interface, créée une fois (ResetOnSpawn = false : elle survit au personnage recréé)
local ecran = Instance.new("ScreenGui")
ecran.Name = "Screamer"
ecran.DisplayOrder = DISPLAY_ORDER
ecran.ResetOnSpawn = false
ecran.IgnoreGuiInset = true
ecran.ScreenInsets = Enum.ScreenInsets.None -- couvre aussi l'encoche des téléphones, comme EcranNoir
ecran.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
ecran.Enabled = false

-- Fond qui cache le jeu quand l'image zoomée ou décalée ne couvre pas tout l'écran
local fond = Instance.new("Frame")
fond.Name = "Fond"
fond.Size = UDim2.fromScale(1, 1)
fond.BackgroundColor3 = if avecImages then Color3.new(0, 0, 0) else ROUGE_SOMBRE
fond.BorderSizePixel = 0
fond.Active = true -- absorbe les clics pendant le screamer
fond.Parent = ecran

-- Ce qui zoome et tremble
local visuel = Instance.new("Frame")
visuel.Name = "Visuel"
visuel.AnchorPoint = Vector2.new(0.5, 0.5)
visuel.Position = UDim2.fromScale(0.5, 0.5)
visuel.Size = UDim2.fromScale(1, 1)
visuel.BackgroundTransparency = 1
visuel.Parent = ecran
local echelle = Instance.new("UIScale")
echelle.Parent = visuel

local imageVisage: ImageLabel? = nil
local imageBouche: ImageLabel? = nil
local bouche: Frame? = nil -- repli : bouche dessinée

local function creerImage(nom: string, id: string): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = nom
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = id
	image.ScaleType = Enum.ScaleType.Crop -- remplit l'écran quel que soit son format
	image.Parent = visuel
	return image
end

-- Repli sans image : silhouette en cône (bandes noires de plus en plus larges), yeux pâles, bouche rouge
local function creerSilhouette()
	local bandes = 14
	for i = 1, bandes do
		local bande = Instance.new("Frame")
		bande.Name = "Cone" .. i
		bande.AnchorPoint = Vector2.new(0.5, 0)
		bande.Position = UDim2.fromScale(0.5, 0.12 + (i - 1) * 0.8 / bandes)
		bande.Size = UDim2.fromScale(0.06 + (i - 1) / (bandes - 1) * 0.56, 0.8 / bandes + 0.002)
		bande.BackgroundColor3 = Color3.new(0, 0, 0)
		bande.BorderSizePixel = 0
		bande.Parent = visuel
	end
	for _, x in { 0.45, 0.55 } do
		local oeil = Instance.new("Frame")
		oeil.Name = "Oeil"
		oeil.AnchorPoint = Vector2.new(0.5, 0.5)
		oeil.Position = UDim2.fromScale(x, 0.42)
		oeil.Size = UDim2.fromScale(0.03, 0.02)
		oeil.BackgroundColor3 = Color3.fromRGB(236, 224, 198)
		oeil.BorderSizePixel = 0
		oeil.ZIndex = 2 -- au-dessus du cône
		oeil.Parent = visuel
	end
	local b = Instance.new("Frame")
	b.Name = "Bouche"
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.BackgroundColor3 = Color3.fromRGB(150, 10, 10)
	b.BorderSizePixel = 0
	b.ZIndex = 2
	b.Parent = visuel
	bouche = b
end

if avecImages then
	imageVisage = creerImage("Visage", IMAGE_VISAGE)
	imageBouche = creerImage("Bouche", IMAGE_BOUCHE)
else
	creerSilhouette()
end

local flash = Instance.new("Frame")
flash.Name = "Flash"
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 10
flash.Parent = ecran

ecran.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Cri d'attrapage en 2D (dans SoundService) ; nil + un warn de Lecteur tant que l'ID est vide
local cri = Lecteur.creer("CRI_ATTRAPAGE", Lecteur.Effets, SoundService, { Volume = Reglages.VOLUME_CRI_ATTRAPAGE })

-- Préchargement : sinon la première image s'afficherait vide le temps du téléchargement
task.spawn(function()
	local aCharger: { Instance } = {}
	if imageVisage and imageBouche then
		table.insert(aCharger, imageVisage)
		table.insert(aCharger, imageBouche)
	end
	if cri then
		table.insert(aCharger, cri)
	end
	if #aCharger > 0 then
		ContentProvider:PreloadAsync(aCharger)
	end
end)

local alea = Random.new()
local numero = 0                  -- numéro de séquence : un task.delay d'une séquence dépassée ne fait plus rien
local screamerAffiche = false
local enAttenteRetour = false     -- vrai de JoueurAttrape jusqu'à Respawn
local boucle: RBXScriptConnection? = nil

-- Coupure sèche du screamer (image et cri)
local function couperScreamer()
	if boucle then
		boucle:Disconnect()
		boucle = nil
	end
	ecran.Enabled = false
	flash.BackgroundTransparency = 1
	if cri then
		cri:Stop()
	end
	screamerAffiche = false
end

local function lancerScreamer()
	-- Accessibilité : option du jeu OU réglage « réduire les animations » de Roblox (propriété vérifiée dans Studio)
	local facteur = if Reglages.REDUIRE_EFFETS or GuiService.ReducedMotionEnabled then Reglages.FACTEUR_EFFETS_REDUITS else 1
	local amplitude = DECALAGE_MAX * Reglages.SCREAMER_TRAUMA * Reglages.SCREAMER_TRAUMA * facteur -- trauma² comme dans game-feel
	local duree = Reglages.DUREE_SCREAMER
	local debut = os.clock()

	local function image(t: number)
		local p = math.clamp(t / duree, 0, 1)
		local z = TweenService:GetValue(p, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- accélère vers le joueur
		echelle.Scale = Reglages.SCREAMER_ZOOM_DEPART + (Reglages.SCREAMER_ZOOM_FIN - Reglages.SCREAMER_ZOOM_DEPART) * z
		visuel.Position = UDim2.fromScale(0.5 + alea:NextNumber(-1, 1) * amplitude, 0.5 + alea:NextNumber(-1, 1) * amplitude)
		flash.BackgroundTransparency = if t < DUREE_FLASH then 1 - FORCE_FLASH * facteur * (1 - t / DUREE_FLASH) else 1

		local ouverte = choisirBouche(t, duree)
		if imageVisage and imageBouche then
			imageVisage.Visible = not ouverte
			imageBouche.Visible = ouverte
		elseif bouche then
			-- repli : la bouche s'ouvre de plus en plus, le rouge du fond pulse lentement
			bouche.Size = UDim2.fromScale(0.1, if ouverte then 0.05 + 0.25 * p else 0.008)
			local pulsation = (math.sin(t / PERIODE_PULSATION * 2 * math.pi) + 1) / 2
			fond.BackgroundColor3 = ROUGE_SOMBRE:Lerp(ROUGE_VIF, pulsation)
		end
	end

	image(0) -- première image prête avant d'afficher : apparition brutale, sans image intermédiaire
	ecran.Enabled = true
	screamerAffiche = true
	if cri then
		cri.TimePosition = 0
		cri:Play()
	end
	boucle = RunService.RenderStepped:Connect(function()
		image(os.clock() - debut)
	end)
end

-- Fin de la séquence : fondu vers le jeu (Respawn, ou filet de sécurité)
local function surRespawn()
	numero += 1 -- annule les task.delay en attente
	enAttenteRetour = false
	couperScreamer()
	EcranNoir.masquer(Reglages.DUREE_FONDU_SORTIE)
	EcranFin.masquer(Reglages.DUREE_FONDU_SORTIE)
end

joueurAttrape.OnClientEvent:Connect(function(viesRecues: unknown)
	if screamerAffiche then
		return -- déjà en plein screamer : pas de seconde séquence par-dessus
	end
	-- le serveur envoie un nombre ; sinon on se rabat sur l'attribut Vies qu'il a écrit
	local vies = if type(viesRecues) == "number" then viesRecues else (Players.LocalPlayer:GetAttribute("Vies") or 0) :: number

	numero += 1
	local monNumero = numero
	enAttenteRetour = true
	-- un écran noir / de fin resté d'une séquence précédente cacherait le screamer (ils sont au-dessus)
	EcranNoir.masquer(0)
	EcranFin.masquer(0)
	lancerScreamer()

	task.delay(Reglages.DUREE_SCREAMER, function()
		if monNumero ~= numero then
			return -- Respawn ou nouvelle prise entre-temps
		end
		couperScreamer()
		if vies > 0 then
			EcranNoir.afficher(Reglages.MESSAGES_MORT[1], vies)
		end -- sinon le serveur envoie PartieTerminee maintenant
	end)

	-- Filet de sécurité : si Respawn n'arrive jamais, on ne reste pas bloqué dans le noir
	local attenteMax = Reglages.DUREE_SCREAMER + math.max(Reglages.DUREE_ECRAN_NOIR, Reglages.DUREE_GAME_OVER) + MARGE_SECURITE
	task.delay(attenteMax, function()
		if monNumero == numero and enAttenteRetour then
			warn("Screamer : Respawn non reçu à temps, sortie forcée de l'écran noir")
			surRespawn()
		end
	end)
end)

partieTerminee.OnClientEvent:Connect(function()
	if not enAttenteRetour then
		return -- arrivé après Respawn (ordre inattendu) : l'afficher le laisserait bloqué
	end
	couperScreamer()
	EcranNoir.masquer(0)
	EcranFin.afficher()
end)

respawn.OnClientEvent:Connect(surRespawn)
