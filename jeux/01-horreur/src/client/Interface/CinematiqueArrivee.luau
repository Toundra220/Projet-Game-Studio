--!strict
--[[
	Rôle    : monde de la cinématique d'arrivée (au clic sur « Commencer », appelée par Intro.client).
	          demarrer() : clone le décor ReplicatedStorage.Exterieur_Cinematique (façade, jardin) chez ce joueur,
	          passe le Lighting en nuit de lune (valeurs relevées avant), masque la Baseplate et le Bloqueur de la
	          porte, lance les effets (pluie, feuilles, lanterne qui grésille, silhouette à la fenêtre, éclair),
	          ouvre la vraie porte d'entrée en local et joue les sons au bon moment.
	          camera() : CFrame de la caméra à l'instant présent (plans ci-dessous).
	          finir() : à appeler dans le noir, même après « Passer » : remet EXACTEMENT ce qui a été changé
	          (Lighting, effets, porte, Baseplate, Bloqueur), détruit le décor, claquement de la porte.
	          Rien n'est envoyé au serveur ; la porte du serveur (Vies.server) n'est pas touchée.
	          Le décor se construit avec outils-studio/ConstruireExterieur.luau.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))
local Lecteur = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("Lecteur") :: ModuleScript) :: any

-- ===================== RÉGLAGES (à ajuster ici) =====================

-- Plans de caméra. de/a : position au début et à la fin ; viseDe/viseA : point regardé.
-- courbe : "douce" (lent-rapide-lent), "sortie" (rapide puis ralentit), "lineaire", "entree" (accélère).
type Plan = { nom: string, de: Vector3, a: Vector3, viseDe: Vector3, viseA: Vector3, duree: number, courbe: string, balancement: boolean? }
local PLANS: { Plan } = {
	-- 1. plan large derrière le portail : le manoir dans la brume, la lune en haut à gauche
	{ nom = "Large", de = Vector3.new(201, 11, 352), a = Vector3.new(201, 10.5, 344), viseDe = Vector3.new(199.5, 38, 223), viseA = Vector3.new(199.5, 33, 223), duree = 2.0, courbe = "lineaire" },
	-- 2. travelling dans l'allée, à hauteur d'yeux, léger balancement de marche
	{ nom = "Allee", de = Vector3.new(201.5, 9, 338), a = Vector3.new(199.5, 7, 254), viseDe = Vector3.new(199.5, 14, 223), viseA = Vector3.new(199.5, 10, 223), duree = 2.2, courbe = "sortie", balancement = true },
	-- 3. devant la porte : lente avancée, la lanterne grésille, la porte s'ouvre seule
	{ nom = "Porte", de = Vector3.new(199.5, 7, 254), a = Vector3.new(199.5, 7, 244), viseDe = Vector3.new(199.5, 10, 223), viseA = Vector3.new(199.5, 9.5, 223), duree = 1.6, courbe = "lineaire" },
	-- 4. on entre dans le hall sombre (fondu au noir géré par Intro, sur FONDU s)
	{ nom = "Entree", de = Vector3.new(199.5, 7, 244), a = Vector3.new(199.5, 6.5, 212), viseDe = Vector3.new(199.5, 9, 223), viseA = Vector3.new(199.5, 7, 190), duree = 1.2, courbe = "entree" },
}
local FONDU = 0.6 -- s de fondu au noir à la fin du dernier plan (lu par Intro)
local BALANCEMENT = { hauteur = 0.15, cote = 0.08, pas = 1.8 } -- studs, studs, pas par seconde

-- Porte : instants (s depuis le début) et angles (degrés, même charnière et même sens que Vies.server)
local PORTE = { debut = 4.5, entrouverte = 14, dureeLente = 0.9, acoup = 30, dureeAcoup = 0.18, pause = 0.3, ouverte = 80, dureeFin = 1.1 }

-- Nuit : le Lighting pendant la cinématique (lune à 27° au-dessus de l'horizon, à gauche du pignon)
local NUIT = {
	ClockTime = 2,
	GeographicLatitude = -35,
	Brightness = 3,
	Ambient = Color3.fromRGB(62, 68, 92),
	OutdoorAmbient = Color3.fromRGB(96, 108, 150),
	ExposureCompensation = 0.5,
	EnvironmentDiffuseScale = 0.3,
	EnvironmentSpecularScale = 0.3,
}
local BRUME = { Density = 0.32, Offset = 0.1, Color = Color3.fromRGB(88, 98, 128), Decay = Color3.fromRGB(40, 46, 66), Glare = 0, Haze = 1.6 } -- Atmosphere
local TEINTE = { Contrast = 0.12, Saturation = -0.25, Brightness = 0, TintColor = Color3.fromRGB(205, 215, 255) } -- correction de couleur froide
local NUAGES = { Cover = 0.55, Density = 0.6, Color = Color3.fromRGB(55, 60, 75) }

-- Effets
local ECLAIR = { actif = true, instant = 0.7, duree = 0.08, retour = 0.35, Brightness = 7, OutdoorAmbient = Color3.fromRGB(170, 180, 220) } -- un seul flash (WCAG : < 3 par seconde)
local PLUIE = { actif = true, gouttes = 160, vitesse = 90, rayon = 40, hauteur = 50, couleur = Color3.fromRGB(170, 185, 210), transparence = 0.6 }
local FEUILLES = { nombre = 18, vent = 6, zone = { x0 = 170, x1 = 232, z0 = 236, z1 = 345 } }
local NAPPES = { derive = 4, periode = 9 } -- brume au sol : studs de va-et-vient, secondes par aller-retour
local GRESILLEMENT = { base = 1.8, coupure = 0.06, plusFort = 4.2 } -- brillance, probabilité de coupure par image, instant où ça s'aggrave

-- Sons (clés de Shared/Sons ; une clé sans ID ne joue rien) : { instant, clé, volume, boucle?, arret? }
type Son = { t: number, cle: string, volume: number, boucle: boolean?, arret: number? }
local SONS: { Son } = {
	{ t = 0, cle = "VENT_1", volume = 0.6, boucle = true },
	{ t = 0, cle = "PLUIE", volume = 0.35, boucle = true },
	{ t = 0.4, cle = "CRAQUEMENT_2", volume = 0.5 },
	{ t = 0.9, cle = "CORBEAU", volume = 0.5 },
	{ t = 1.7, cle = "TONNERRE", volume = 0.6 },
	{ t = 2.0, cle = "PAS_GRAVIER", volume = 0.5, boucle = true, arret = 4.2 },
	{ t = 4.5, cle = "PORTE_ARRIVEE", volume = 0.8 },
	{ t = 5.4, cle = "NOTE_GRAVE", volume = 0.7 },
}
local SON_CLAQUEMENT = "PORTE_CLAQUE" -- joué dans le noir, quand la porte se referme

-- ===================== FIN DES RÉGLAGES =====================

local CinematiqueArrivee = {}
CinematiqueArrivee.FONDU = FONDU
CinematiqueArrivee.DUREE = 0
for _, plan in PLANS do
	CinematiqueArrivee.DUREE += plan.duree
end

local function courbe(nom: string, x: number): number
	if nom == "douce" then
		return (1 - math.cos(x * math.pi)) / 2
	elseif nom == "sortie" then
		return 1 - (1 - x) ^ 3
	elseif nom == "entree" then
		return x * x
	end
	return x
end

-- Angle de la porte (degrés) à l'instant t
local function anglePorte(t: number): number
	local p = PORTE
	local u = t - p.debut
	if u <= 0 then
		return 0
	end
	if u < p.dureeLente then
		return p.entrouverte * TweenService:GetValue(u / p.dureeLente, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end
	u -= p.dureeLente
	if u < p.dureeAcoup then
		return p.entrouverte + (p.acoup - p.entrouverte) * TweenService:GetValue(u / p.dureeAcoup, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	u -= p.dureeAcoup + p.pause
	if u <= 0 then
		return p.acoup
	end
	return p.acoup + (p.ouverte - p.acoup) * TweenService:GetValue(math.min(u / p.dureeFin, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-- Relève puis change des propriétés ; renvoie la table des anciennes valeurs
local function changer(objet: Instance, valeurs: { [string]: any }): { [string]: any }
	local avant = {}
	local o = objet :: any
	for propriete, valeur in valeurs do
		avant[propriete] = o[propriete]
		o[propriete] = valeur
	end
	return avant
end
local function remettre(objet: Instance, avant: { [string]: any })
	local o = objet :: any
	for propriete, valeur in avant do
		o[propriete] = valeur
	end
end

export type Sequence = { camera: () -> CFrame, finir: () -> () }

function CinematiqueArrivee.demarrer(): Sequence
	local debut = os.clock()
	local aRemettre: { () -> () } = {} -- dans l'ordre inverse à la fin

	-- ----- Décor -----
	local modele = ReplicatedStorage:FindFirstChild("Exterieur_Cinematique")
	local decor: Model? = nil
	if modele and modele:IsA("Model") then
		decor = modele:Clone()
		assert(decor)
		decor.Parent = workspace
	else
		warn("CinematiqueArrivee : ReplicatedStorage.Exterieur_Cinematique introuvable (lancer outils-studio/ConstruireExterieur)")
	end

	-- ----- Lumière : relevé, nuit, remise -----
	local avantLighting = changer(Lighting, NUIT)
	table.insert(aRemettre, function()
		remettre(Lighting, avantLighting)
		-- si le fondu de client/Eclairage tournait encore au départ, on remet sa valeur finale
		for propriete, valeur in Reglages.ECLAIRAGE_MANOIR do
			if avantLighting[propriete] ~= nil then
				(Lighting :: any)[propriete] = valeur
			end
		end
	end)
	-- annule un fondu d'Eclairage encore en cours sur ces propriétés (un nouveau tween remplace l'ancien)
	local fondus: { Tween } = { TweenService:Create(Lighting, TweenInfo.new(0.01), { Brightness = NUIT.Brightness }) }
	fondus[1]:Play()
	table.insert(aRemettre, 1, function() -- en dernier : aucun fondu ne doit réécrire la lumière remise
		for _, fondu in fondus do
			fondu:Cancel()
		end
	end)

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		local avant = changer(atmosphere, BRUME)
		table.insert(aRemettre, function()
			remettre(atmosphere, avant)
		end)
	end
	for _, effet in Lighting:GetChildren() do
		-- l'ambiance du manoir et les rayons de soleil sont coupés, notre teinte froide les remplace
		if effet:IsA("ColorCorrectionEffect") or effet:IsA("SunRaysEffect") then
			local avant = changer(effet, { Enabled = false })
			table.insert(aRemettre, function()
				remettre(effet, avant)
			end)
		end
	end
	local teinte = Instance.new("ColorCorrectionEffect")
	teinte.Name = "AmbianceExterieur"
	changer(teinte, TEINTE)
	teinte.Parent = Lighting
	table.insert(aRemettre, function()
		teinte:Destroy()
	end)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local nuages = terrain:FindFirstChildOfClass("Clouds")
		if nuages then
			local avant = changer(nuages, NUAGES)
			table.insert(aRemettre, function()
				remettre(nuages, avant)
			end)
		else
			local neufs = Instance.new("Clouds")
			changer(neufs, NUAGES)
			neufs.Parent = terrain
			table.insert(aRemettre, function()
				neufs:Destroy()
			end)
		end
	end

	-- ----- Ce qui cache le décor : Baseplate (et sa texture), Bloqueur de la porte -----
	local function masquer(objet: Instance?)
		if objet and (objet:IsA("BasePart") or objet:IsA("Decal")) then
			local avant = objet.LocalTransparencyModifier
			objet.LocalTransparencyModifier = 1
			table.insert(aRemettre, function()
				objet.LocalTransparencyModifier = avant
			end)
		end
	end
	local baseplate = workspace:FindFirstChild("Baseplate")
	masquer(baseplate)
	for _, enfant in if baseplate then baseplate:GetChildren() else {} do
		masquer(enfant) -- Texture et Decal héritent de Decal
	end
	local porte = workspace:FindFirstChild("PorteEntree", true)
	local battant = porte and porte:IsA("Model") and porte.PrimaryPart
	masquer(porte and porte:FindFirstChild("Bloqueur"))

	-- ----- Porte : même charnière que Vies.server (bord -X du battant), remise fermée à la fin -----
	local ferme = battant and battant.CFrame
	local charniere = battant and ferme and ferme * CFrame.new(-battant.Size.X / 2, 0, 0)
	local relatif = charniere and ferme and charniere:ToObjectSpace(ferme)
	if battant and ferme then
		table.insert(aRemettre, function()
			battant.CFrame = ferme
		end)
	else
		warn("CinematiqueArrivee : PorteEntree (avec PrimaryPart) introuvable, la porte ne s'ouvrira pas")
	end

	-- ----- Effets animés -----
	local effets = decor and decor:FindFirstChild("Effets")
	local lanterne = decor and decor:FindFirstChild("LanterneD", true)
	local flamme = lanterne and lanterne:FindFirstChild("Flamme") :: BasePart?
	local lumiereLanterne = flamme and flamme:FindFirstChildOfClass("PointLight")
	local fenetre = decor and decor:FindFirstChild("FenetreEclairee", true)
	local silhouette = fenetre and fenetre:FindFirstChild("Silhouette") :: BasePart?
	local rideau = fenetre and fenetre:FindFirstChild("Rideau") :: BasePart?
	local nappes: { { part: BasePart, base: CFrame, phase: number } } = {}
	local brume = effets and effets:FindFirstChild("Brume")
	for i, p in if brume then brume:GetChildren() else {} do
		if p:IsA("BasePart") then
			table.insert(nappes, { part = p, base = p.CFrame, phase = i * 0.7 })
		end
	end
	local silhouetteBase = silhouette and silhouette.CFrame
	local rideauBase = rideau and rideau.CFrame
	local alea = Random.new()

	local function petitePart(nom: string, taille: Vector3, couleur: Color3, transparence: number): Part
		local p = Instance.new("Part")
		p.Name = nom
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size, p.Color, p.Transparency = taille, couleur, transparence
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = effets or decor or workspace
		return p
	end
	-- pluie : un paquet de gouttes autour de la caméra, déplacées en bloc (BulkMoveTo)
	local gouttes: { BasePart } = {}
	local positionsGouttes: { Vector3 } = {}
	local cadresGouttes: { CFrame } = {}
	local INCLINAISON = CFrame.Angles(0, 0, math.rad(8)) -- vent qui pousse vers +X
	if PLUIE.actif and decor then
		local centre = PLANS[1].de
		for i = 1, PLUIE.gouttes do
			gouttes[i] = petitePart("Goutte", Vector3.new(0.06, 2.6, 0.06), PLUIE.couleur, PLUIE.transparence)
			positionsGouttes[i] = centre + Vector3.new(alea:NextNumber(-PLUIE.rayon, PLUIE.rayon), alea:NextNumber(-10, PLUIE.hauteur), alea:NextNumber(-PLUIE.rayon, PLUIE.rayon))
			cadresGouttes[i] = CFrame.identity
		end
	end
	-- feuilles mortes portées par le vent
	type Feuille = { part: BasePart, base: Vector3, phase: number }
	local feuilles: { Feuille } = {}
	if decor then
		local z = FEUILLES.zone
		for i = 1, FEUILLES.nombre do
			local couleur = Color3.fromRGB(92, 52, 26):Lerp(Color3.fromRGB(130, 90, 40), alea:NextNumber())
			feuilles[i] = {
				part = petitePart("FeuilleVolante", Vector3.new(0.8, 0.05, 0.55), couleur, 0),
				base = Vector3.new(alea:NextNumber(z.x0, z.x1), alea:NextNumber(-2, 14), alea:NextNumber(z.z0, z.z1)),
				phase = alea:NextNumber(0, 10),
			}
		end
	end

	-- ----- Sons -----
	local sonsJoues: { [number]: Sound } = {}
	local function arreterSon(son: Sound, duree: number)
		TweenService:Create(son, TweenInfo.new(duree), { Volume = 0 }):Play()
		task.delay(duree, function()
			son:Destroy()
		end)
	end

	-- ----- Boucle -----
	local dernier = -1 -- avant 0 : les sons prévus à t = 0 partent dès la première image
	local eclairFait = false
	local connexion: RBXScriptConnection
	connexion = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - debut

		for i, s in SONS do
			if t >= s.t and dernier < s.t then
				local son = Lecteur.creer(s.cle, Lecteur.Effets, SoundService, { Volume = s.volume, Looped = s.boucle == true })
				if son then
					sonsJoues[i] = son
					son:Play()
					if not s.boucle then
						son.Ended:Once(function()
							son:Destroy()
						end)
					end
				end
			end
			if s.arret and t >= s.arret and dernier < s.arret and sonsJoues[i] then
				arreterSon(sonsJoues[i], 0.3)
				sonsJoues[i] = nil
			end
		end
		dernier = t

		-- éclair : un seul flash, puis retour à la nuit
		if ECLAIR.actif and not eclairFait and t >= ECLAIR.instant then
			eclairFait = true
			Lighting.Brightness = ECLAIR.Brightness
			Lighting.OutdoorAmbient = ECLAIR.OutdoorAmbient
			task.delay(ECLAIR.duree, function()
				if connexion.Connected then
					local retour = TweenService:Create(Lighting, TweenInfo.new(ECLAIR.retour), { Brightness = NUIT.Brightness, OutdoorAmbient = NUIT.OutdoorAmbient })
					table.insert(fondus, retour)
					retour:Play()
				end
			end)
		end

		if battant and charniere and relatif then
			battant.CFrame = charniere * CFrame.Angles(0, math.rad(anglePorte(t)), 0) * relatif
		end

		-- lanterne qui grésille : petites variations, coupures brèves, plus fortes devant la porte
		if lumiereLanterne and flamme then
			local coupure = GRESILLEMENT.coupure * (if t >= GRESILLEMENT.plusFort then 3 else 1)
			local allumee = alea:NextNumber() > coupure
			lumiereLanterne.Brightness = if allumee then GRESILLEMENT.base * alea:NextNumber(0.75, 1.05) else 0.1
			flamme.Transparency = if allumee then 0 else 0.7
		end

		-- fenêtre éclairée : l'ombre passe lentement derrière le rideau qui ondule à peine
		if silhouette and silhouetteBase then
			silhouette.CFrame = silhouetteBase * CFrame.new(math.sin(t * 0.9) * 1.6 - 0.8, 0, 0)
		end
		if rideau and rideauBase then
			rideau.CFrame = rideauBase * CFrame.new(math.sin(t * 2.3) * 0.15, 0, 0)
		end

		-- nappes de brume : lent va-et-vient avec le vent
		for _, n in nappes do
			n.part.CFrame = n.base + Vector3.new(math.sin((t + n.phase) * 2 * math.pi / NAPPES.periode) * NAPPES.derive, 0, 0)
		end

		-- pluie autour de la caméra
		local camera = workspace.CurrentCamera
		if #gouttes > 0 then
			local centre = camera.CFrame.Position
			local chute = Vector3.new(PLUIE.vitesse * 0.14, -PLUIE.vitesse, 0) * dt
			for i, p in positionsGouttes do
				p += chute
				local ecart = p - centre
				if p.Y < -3 or math.abs(ecart.X) > PLUIE.rayon or math.abs(ecart.Z) > PLUIE.rayon then
					p = centre + Vector3.new(alea:NextNumber(-PLUIE.rayon, PLUIE.rayon), PLUIE.hauteur * alea:NextNumber(0.6, 1), alea:NextNumber(-PLUIE.rayon, PLUIE.rayon))
				end
				positionsGouttes[i] = p
				cadresGouttes[i] = CFrame.new(p) * INCLINAISON
			end
			workspace:BulkMoveTo(gouttes, cadresGouttes, Enum.BulkMoveMode.FireCFrameChanged)
		end

		-- feuilles qui volent : dérive avec le vent, tourbillon et bascule
		local z = FEUILLES.zone
		for _, f in feuilles do
			local u = t + f.phase
			local x = z.x0 + ((f.base.X - z.x0 + u * FEUILLES.vent) % (z.x1 - z.x0))
			local y = -2.5 + (f.base.Y + 2.5 + math.sin(u * 1.7) * 1.5) % 16
			f.part.CFrame = CFrame.new(x, y, f.base.Z + math.sin(u * 1.1) * 2) * CFrame.Angles(u * 3.1, u * 1.3, u * 2.2)
		end
	end)

	-- ----- Caméra -----
	local function camera(): CFrame
		local t = os.clock() - debut
		for i, plan in PLANS do
			if t <= plan.duree or i == #PLANS then
				local alpha = courbe(plan.courbe, math.clamp(t / plan.duree, 0, 1))
				local position = plan.de:Lerp(plan.a, alpha)
				if plan.balancement then
					local phase = t * BALANCEMENT.pas * math.pi
					position += Vector3.new(math.sin(phase) * BALANCEMENT.cote, math.abs(math.sin(phase)) * BALANCEMENT.hauteur, 0)
				end
				return CFrame.lookAt(position, plan.viseDe:Lerp(plan.viseA, alpha))
			end
			t -= plan.duree
		end
		return CFrame.identity -- jamais atteint (liste non vide)
	end

	-- ----- Fin : tout remettre (à appeler dans le noir) -----
	local fini = false
	local function finir()
		if fini then
			return
		end
		fini = true
		connexion:Disconnect()
		for _, son in sonsJoues do
			arreterSon(son, 0.4)
		end
		for i = #aRemettre, 1, -1 do
			aRemettre[i]()
		end
		if decor then
			decor:Destroy()
		end
		local claquement = Lecteur.creer(SON_CLAQUEMENT, Lecteur.Effets, SoundService, { Volume = 0.8 })
		if claquement then
			claquement.Ended:Once(function()
				claquement:Destroy()
			end)
			claquement:Play()
		end
	end

	return { camera = camera, finir = finir }
end

return CinematiqueArrivee
