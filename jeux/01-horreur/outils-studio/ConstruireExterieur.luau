--[[
	Rôle    : outil d'atelier (jamais requis par le jeu, hors arbre Rojo) : construit le décor EXTÉRIEUR du manoir,
	          utilisé seulement par la cinématique d'arrivée (src/client/Interface/CinematiqueArrivee.luau).
	          Range tout dans ReplicatedStorage.Exterieur_Cinematique (Model : Facade, Jardin, Lumieres, Effets, Sons).
	          Le client le clone au début de la cinématique et le détruit à la fin : en partie et au lobby, rien n'existe.
	          Décor de cinéma : seulement ce que voit la caméra, au sud du manoir (x -60 à 420, z 200 à 372).
	          Le manoir de jeu n'est pas touché : la façade est un placage posé contre l'extérieur de ses murs
	          (le manoir est fermé, testé le 14/12 : aucun rayon ne sort), la porte est la vraie PorteEntree.
	          Le sol du jardin est à y = -3 (perron de 4 marches) : la Baseplate est masquée par la cinématique.
	          Aucune collision, aucune requête, aucun toucher. Ombres seulement sur les grands éléments.
	          Usage : coller dans la barre de commande en mode Edit, puis enregistrer la place. Relançable.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- ===== Mesures du manoir de jeu (relevées le 14/12, voir 01-Conception/La-place-Studio) =====
local SOL = -3 -- dessus du sol du jardin
local Z_OUEST, Z_CENTRE, Z_EST = 221, 224, 208 -- faces extérieures sud des trois morceaux de façade
local X_OUEST, X_CENTRE_G, X_CENTRE_D, X_EST = -1, 143, 256, 363
local EP = 1.2 -- épaisseur du placage
local PORTE_X, PORTE_L, PORTE_H = 199.5, 18, 19.5 -- ouverture de la vraie porte (bas à y 0,3)
local HAUT = 68 -- haut des murs
local TOIT_H, TOIT_P = 26, 22 -- hauteur et profondeur du versant d'ardoise
local DEBORD = 1.5 -- avancée du toit

-- Couleurs (DA-Manoir : sombre, pierre froide, bois sombre)
local PIERRE = Color3.fromRGB(78, 75, 76)
local PIERRE_CLAIRE = Color3.fromRGB(104, 99, 96)
local SOUBASSEMENT = Color3.fromRGB(56, 54, 55)
local ARDOISE = Color3.fromRGB(38, 40, 47)
local BOIS_SOMBRE = Color3.fromRGB(44, 30, 23)
local VITRE = Color3.fromRGB(14, 16, 22)
local FER = Color3.fromRGB(30, 30, 33)
local LIERRE = Color3.fromRGB(34, 48, 30)
local CHAUD = Color3.fromRGB(255, 150, 80)
local HERBE = Color3.fromRGB(40, 46, 34)

local alea = Random.new(14) -- toujours le même décor à chaque construction

-- ===== Sauvegarde (une fois) de ce que la cinématique touche dans la place =====
local sauvegardes = ServerStorage:FindFirstChild("Sauvegardes") or Instance.new("Folder")
sauvegardes.Name = "Sauvegardes"
sauvegardes.Parent = ServerStorage
local porte = workspace:FindFirstChild("PorteEntree", true)
assert(porte, "PorteEntree introuvable")
if not sauvegardes:FindFirstChild("PorteEntree_2026-12-14") then
	local copie = porte:Clone()
	copie.Name = "PorteEntree_2026-12-14"
	copie.Parent = sauvegardes
end

-- ===== Modèle =====
local ancien = ReplicatedStorage:FindFirstChild("Exterieur_Cinematique")
if ancien then
	ancien:Destroy()
end
local decor = Instance.new("Model")
decor.Name = "Exterieur_Cinematique"
decor.WorldPivot = CFrame.new(PORTE_X, SOL, 260)
local function dossier(nom)
	local d = Instance.new("Folder")
	d.Name = nom
	d.Parent = decor
	return d
end
local Facade, Jardin, Lumieres, Effets, Sons = dossier("Facade"), dossier("Jardin"), dossier("Lumieres"), dossier("Effets"), dossier("Sons")

-- ===== Outils =====
local function bloc(parent, nom, taille, cf, couleur, matiere, ombre)
	local p = Instance.new("Part")
	p.Name = nom
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = ombre == true
	p.Size = taille
	p.CFrame = cf
	p.Color = couleur
	p.Material = matiere or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Boîte entre deux coins (monde)
local function boite(parent, nom, a, b, couleur, matiere, ombre)
	local mn, mx = a:Min(b), a:Max(b)
	return bloc(parent, nom, mx - mn, CFrame.new((mn + mx) / 2), couleur, matiere, ombre)
end

local function coin(parent, nom, taille, cf, couleur, matiere, ombre)
	local w = Instance.new("WedgePart")
	w.Name = nom
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = ombre == true
	w.Size = taille
	w.CFrame = cf
	w.Color = couleur
	w.Material = matiere
	w.Parent = parent
	return w
end

-- Planche entre deux points (pour les rampants, branches, barreaux)
local function poutre(parent, nom, a, b, section, couleur, matiere, ombre)
	local cf = CFrame.lookAt((a + b) / 2, b)
	return bloc(parent, nom, Vector3.new(section, section, (b - a).Magnitude), cf, couleur, matiere, ombre)
end

-- ===== 1. Façade =====
-- Un pan de placage devant une face sud (z0 = face du mur), du sol au haut des murs, avec soubassement et corniches
local function pan(nom, x0, x1, z0)
	local d = Instance.new("Folder")
	d.Name = nom
	d.Parent = Facade
	local z1 = z0 + EP
	if nom == "Centre" then -- ouverture de la porte
		local g, dr = PORTE_X - PORTE_L / 2, PORTE_X + PORTE_L / 2
		boite(d, "MurG", Vector3.new(x0, SOL, z0), Vector3.new(g, HAUT, z1), PIERRE, Enum.Material.Slate, true)
		boite(d, "MurD", Vector3.new(dr, SOL, z0), Vector3.new(x1, HAUT, z1), PIERRE, Enum.Material.Slate, true)
		boite(d, "Linteau", Vector3.new(g, PORTE_H + 0.3, z0), Vector3.new(dr, HAUT, z1), PIERRE, Enum.Material.Slate, true)
	else
		boite(d, "Mur", Vector3.new(x0, SOL, z0), Vector3.new(x1, HAUT, z1), PIERRE, Enum.Material.Slate, true)
	end
	boite(d, "Soubassement", Vector3.new(x0, SOL, z1), Vector3.new(x1, SOL + 3.5, z1 + 0.6), SOUBASSEMENT, Enum.Material.Cobblestone)
	boite(d, "Bandeau", Vector3.new(x0, 32, z1), Vector3.new(x1, 33.5, z1 + 0.8), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "Corniche", Vector3.new(x0 - DEBORD, HAUT - 1.5, z1), Vector3.new(x1 + DEBORD, HAUT, z1 + DEBORD), PIERRE_CLAIRE, Enum.Material.Concrete)
	-- versant d'ardoise : bas côté jardin (+Z), haut vers l'arrière
	local c = Vector3.new((x0 + x1) / 2, HAUT + TOIT_H / 2, z1 + DEBORD - TOIT_P / 2)
	coin(d, "Toit", Vector3.new(x1 - x0 + 2 * DEBORD, TOIT_H, TOIT_P), CFrame.new(c) * CFrame.Angles(0, math.pi, 0), ARDOISE, Enum.Material.Slate, true)
	boite(d, "Faitage", Vector3.new(x0 - DEBORD, HAUT + TOIT_H, z1 + DEBORD - TOIT_P - 30), Vector3.new(x1 + DEBORD, HAUT + TOIT_H + 1, z1 + DEBORD - TOIT_P + 0.5), ARDOISE, Enum.Material.Slate)
	return d, z1
end

local panOuest, zOuest = pan("Ouest", X_OUEST, X_CENTRE_G, Z_OUEST)
local panCentre, zCentre = pan("Centre", X_CENTRE_G, X_CENTRE_D, Z_CENTRE)
local panEst, zEst = pan("Est", X_CENTRE_D, X_EST, Z_EST)
-- retours entre les pans (le retour est, face à la caméra, est le plus visible)
boite(panCentre, "RetourEst", Vector3.new(X_CENTRE_D, SOL, Z_EST), Vector3.new(X_CENTRE_D + EP, HAUT, zCentre), PIERRE, Enum.Material.Slate, true)
boite(panCentre, "RetourOuest", Vector3.new(X_CENTRE_G - EP, SOL, Z_OUEST), Vector3.new(X_CENTRE_G, HAUT, zCentre), PIERRE, Enum.Material.Slate, true)

-- Pignon pointu au-dessus de l'entrée, avec son toit à deux pentes et un œil-de-bœuf
do
	local d = Instance.new("Folder")
	d.Name = "Pignon"
	d.Parent = Facade
	local demi, h = 22, 40 -- demi-largeur et hauteur au-dessus des murs
	local z = zCentre - EP / 2
	for _, s in { -1, 1 } do
		-- triangle : le côté haut du coin vers l'axe de la porte (vérifié en capture le 14/12)
		local cf = CFrame.new(PORTE_X + s * demi / 2, HAUT + h / 2, z) * CFrame.Angles(0, -s * math.pi / 2, 0)
		coin(d, "Triangle", Vector3.new(EP, h, demi), cf, PIERRE, Enum.Material.Slate, true)
		-- rampant d'ardoise qui part du sommet vers le bas, et s'enfonce vers l'arrière
		local haut, bas = Vector3.new(PORTE_X, HAUT + h + 1, 0), Vector3.new(PORTE_X + s * (demi + DEBORD), HAUT - 1, 0)
		local milieu = (haut + bas) / 2
		local angle = math.atan2(haut.Y - bas.Y, math.abs(haut.X - bas.X))
		bloc(d, "Rampant", Vector3.new((haut - bas).Magnitude, 1.4, 34), CFrame.new(milieu.X, milieu.Y, zCentre + DEBORD - 17) * CFrame.Angles(0, 0, -s * angle), ARDOISE, Enum.Material.Slate, true)
	end
	local oeil = Instance.new("Part")
	oeil.Name = "OeilDeBoeuf"
	oeil.Shape = Enum.PartType.Cylinder
	oeil.Anchored, oeil.CanCollide, oeil.CanTouch, oeil.CanQuery, oeil.CastShadow = true, false, false, false, false
	oeil.Size = Vector3.new(0.6, 8, 8)
	oeil.CFrame = CFrame.new(PORTE_X, HAUT + 15, zCentre + 0.2) * CFrame.Angles(0, math.pi / 2, 0)
	oeil.Color, oeil.Material, oeil.Reflectance = VITRE, Enum.Material.Glass, 0.1
	oeil.Parent = d
	local cadre = oeil:Clone()
	cadre.Name = "CadreOeil"
	cadre.Size = Vector3.new(0.4, 10, 10)
	cadre.CFrame = oeil.CFrame * CFrame.new(-0.1, 0, 0)
	cadre.Color, cadre.Material, cadre.Reflectance = PIERRE_CLAIRE, Enum.Material.Concrete, 0
	cadre.Parent = d
end

-- Cheminées
for i, x in { 70, 320 } do
	local z = (if x < X_CENTRE_G then zOuest else zEst) - TOIT_P + 6
	local d = Instance.new("Folder")
	d.Name = "Cheminee" .. i
	d.Parent = Facade
	boite(d, "Fut", Vector3.new(x - 4, HAUT + 6, z - 4), Vector3.new(x + 4, HAUT + TOIT_H + 18, z + 4), SOUBASSEMENT, Enum.Material.Brick, true)
	boite(d, "Chapeau", Vector3.new(x - 5, HAUT + TOIT_H + 18, z - 5), Vector3.new(x + 5, HAUT + TOIT_H + 19.5, z + 5), PIERRE_CLAIRE, Enum.Material.Concrete)
	for _, dx in { -2, 2 } do
		boite(d, "Conduit", Vector3.new(x + dx - 1, HAUT + TOIT_H + 19.5, z - 1), Vector3.new(x + dx + 1, HAUT + TOIT_H + 22, z + 1), SOUBASSEMENT, Enum.Material.Brick)
	end
end

-- Fenêtres sombres à volets (largeur 7, hauteur 14), une seule éclairée
local FEN_L, FEN_H = 7, 14
local function fenetre(parent, x, yBas, zFace, eclairee)
	local d = Instance.new("Model")
	d.Name = if eclairee then "FenetreEclairee" else "Fenetre"
	d.Parent = parent
	local g, dr, h = x - FEN_L / 2, x + FEN_L / 2, yBas + FEN_H
	local vitre = boite(d, "Vitre", Vector3.new(g, yBas, zFace), Vector3.new(dr, h, zFace + 0.15), VITRE)
	vitre.Reflectance = 0.12
	if eclairee then
		-- lueur chaude derrière un rideau, avec une ombre qui passe (animée par la cinématique)
		vitre.Color, vitre.Material, vitre.Reflectance = Color3.fromRGB(78, 40, 18), Enum.Material.Neon, 0
		local rideau = boite(d, "Rideau", Vector3.new(g, yBas, zFace + 0.2), Vector3.new(x + 0.5, h, zFace + 0.3), Color3.fromRGB(150, 95, 60))
		rideau.Transparency = 0.15
		local ombre = boite(d, "Silhouette", Vector3.new(x + 0.6, yBas, zFace + 0.17), Vector3.new(x + 2.6, yBas + 9, zFace + 0.19), Color3.fromRGB(10, 6, 5))
		ombre.Transparency = 0.35
		local p = Instance.new("PointLight")
		p.Color, p.Brightness, p.Range = CHAUD, 0.6, 9
		p.Parent = vitre
	end
	boite(d, "Meneau", Vector3.new(x - 0.2, yBas, zFace + 0.15), Vector3.new(x + 0.2, h, zFace + 0.4), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "Traverse", Vector3.new(g, yBas + FEN_H * 0.62, zFace + 0.15), Vector3.new(dr, yBas + FEN_H * 0.62 + 0.4, zFace + 0.4), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "Appui", Vector3.new(g - 1, yBas - 1, zFace), Vector3.new(dr + 1, yBas, zFace + 1.2), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "Linteau", Vector3.new(g - 1, h, zFace), Vector3.new(dr + 1, h + 1.4, zFace + 0.9), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "MontantG", Vector3.new(g - 0.8, yBas, zFace), Vector3.new(g, h, zFace + 0.6), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "MontantD", Vector3.new(dr, yBas, zFace), Vector3.new(dr + 0.8, h, zFace + 0.6), PIERRE_CLAIRE, Enum.Material.Concrete)
	-- volets : parfois l'un manque, parfois l'un pend de travers
	for _, s in { -1, 1 } do
		local tirage = alea:NextNumber()
		if tirage > 0.12 then
			local bord = if s < 0 then g - 0.8 else dr + 0.8
			local v = boite(d, if s < 0 then "VoletG" else "VoletD", Vector3.new(bord, yBas, zFace + 0.1), Vector3.new(bord + s * 3.6, h, zFace + 0.5), BOIS_SOMBRE, Enum.Material.WoodPlanks)
			if tirage > 0.85 then -- pend de travers depuis son gond du haut
				local gond = CFrame.new(bord, h, zFace + 0.3)
				v.CFrame = gond * CFrame.Angles(0, 0, s * math.rad(9)) * gond:ToObjectSpace(v.CFrame)
			end
		end
	end
	return d
end

local FENETRES = {
	{ dossier = panOuest, z = zOuest, xs = { 12, 36, 60, 84, 108, 132 } },
	{ dossier = panCentre, z = zCentre, xs = { 155, 172, 227, 244 } },
	{ dossier = panEst, z = zEst, xs = { 268, 292, 316, 340 } },
}
local ECLAIREE = { x = 227, etage = true } -- visible pendant toute l'approche, à droite de la porte
for _, rangee in FENETRES do
	for _, x in rangee.xs do
		fenetre(rangee.dossier, x, 9, rangee.z, false)
		fenetre(rangee.dossier, x, 41, rangee.z, x == ECLAIREE.x and ECLAIREE.etage)
	end
end
fenetre(panCentre, PORTE_X, 41, zCentre, false) -- au-dessus de la porte

-- Encadrement de pierre de la porte (la porte est la vraie PorteEntree)
do
	local d = Instance.new("Folder")
	d.Name = "Encadrement"
	d.Parent = Facade
	local g, dr = PORTE_X - PORTE_L / 2, PORTE_X + PORTE_L / 2
	boite(d, "PiedroitG", Vector3.new(g - 2.4, SOL + 3.3, zCentre), Vector3.new(g, PORTE_H + 0.3, zCentre + 1.2), PIERRE_CLAIRE, Enum.Material.Concrete, true)
	boite(d, "PiedroitD", Vector3.new(dr, SOL + 3.3, zCentre), Vector3.new(dr + 2.4, PORTE_H + 0.3, zCentre + 1.2), PIERRE_CLAIRE, Enum.Material.Concrete, true)
	boite(d, "Linteau", Vector3.new(g - 3.2, PORTE_H + 0.3, zCentre), Vector3.new(dr + 3.2, PORTE_H + 2.8, zCentre + 1.6), PIERRE_CLAIRE, Enum.Material.Concrete, true)
	-- ébrasement : cache le papier peint sur l'épaisseur du mur (n'existe que pendant la cinématique)
	-- dépassent de 0,1 côté hall et sous le linteau : une face pile dans le plan du papier peint clignote (z-fighting)
	local zHall = Z_CENTRE - 1.8 - 0.1
	boite(d, "EbrasementG", Vector3.new(g, 0.3, zHall), Vector3.new(g + 0.3, PORTE_H, zCentre), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "EbrasementD", Vector3.new(dr - 0.3, 0.3, zHall), Vector3.new(dr, PORTE_H, zCentre), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "EbrasementHaut", Vector3.new(g, PORTE_H - 0.1, zHall), Vector3.new(dr, PORTE_H + 0.3, zCentre), PIERRE_CLAIRE, Enum.Material.Concrete)
	boite(d, "Clef", Vector3.new(PORTE_X - 1.4, PORTE_H + 0.8, zCentre + 1.6), Vector3.new(PORTE_X + 1.4, PORTE_H + 3.6, zCentre + 2.1), PIERRE_CLAIRE, Enum.Material.Concrete)
end

-- Lierre sur le côté gauche du pan central, plus dense en bas
do
	local d = Instance.new("Folder")
	d.Name = "Lierre"
	d.Parent = Facade
	for _ = 1, 90 do
		local y = SOL + (alea:NextNumber() ^ 1.6) * 56
		local largeur = 24 * (1 - (y - SOL) / 75)
		local x = X_CENTRE_G + alea:NextNumber() * largeur
		local t = alea:NextNumber(1.4, 3.4)
		local p = bloc(d, "Feuilles", Vector3.new(t, t * 0.8, 0.5), CFrame.new(x, y, zCentre + 0.3 + alea:NextNumber() * 0.4) * CFrame.Angles(0, 0, alea:NextNumber() * math.pi), LIERRE, Enum.Material.LeafyGrass)
		p.Color = LIERRE:Lerp(Color3.fromRGB(20, 30, 18), alea:NextNumber())
	end
end

-- ===== Perron : palier au niveau de la porte (y 0,3), 4 contremarches jusqu'au jardin =====
do
	local d = Instance.new("Folder")
	d.Name = "Perron"
	d.Parent = Facade
	local g, dr = PORTE_X - 14, PORTE_X + 14
	local z0 = zCentre
	boite(d, "Palier", Vector3.new(g, SOL, z0), Vector3.new(dr, 0.3, z0 + 8), PIERRE_CLAIRE, Enum.Material.Slate, true)
	local marche = (0.3 - SOL) / 4
	for i = 1, 3 do
		boite(d, "Marche" .. i, Vector3.new(g, SOL, z0 + 8 + (i - 1) * 2.2), Vector3.new(dr, 0.3 - i * marche, z0 + 8 + i * 2.2), PIERRE_CLAIRE, Enum.Material.Slate, true)
	end
	for _, x in { g - 2, dr } do
		boite(d, "Muret", Vector3.new(x, SOL, z0), Vector3.new(x + 2, 2.2, z0 + 14.6), PIERRE, Enum.Material.Slate, true)
		boite(d, "Borne", Vector3.new(x - 0.3, 2.2, z0 + 12.3), Vector3.new(x + 2.3, 4.6, z0 + 14.9), PIERRE_CLAIRE, Enum.Material.Concrete)
	end
end

-- ===== Lanternes de part et d'autre de la porte (la droite grésille) =====
for _, s in { -1, 1 } do
	local x = PORTE_X + s * (PORTE_L / 2 + 5)
	local d = Instance.new("Model")
	d.Name = if s < 0 then "LanterneG" else "LanterneD"
	d.Parent = Lumieres
	local z = zCentre + 2.6
	poutre(d, "Potence", Vector3.new(x, 14.5, zCentre), Vector3.new(x, 14.5, z + 0.3), 0.4, FER, Enum.Material.Metal)
	boite(d, "Cage", Vector3.new(x - 0.9, 10.5, z - 0.9), Vector3.new(x + 0.9, 13.4, z + 0.9), FER, Enum.Material.Metal).Transparency = 0.55
	local flamme = boite(d, "Flamme", Vector3.new(x - 0.6, 10.8, z - 0.6), Vector3.new(x + 0.6, 13, z + 0.6), Color3.fromRGB(255, 140, 60), Enum.Material.Neon)
	coin(d, "Chapeau", Vector3.new(2.2, 1.2, 1.1), CFrame.new(x, 14, z - 0.55) * CFrame.Angles(0, math.pi, 0), FER, Enum.Material.Metal)
	coin(d, "Chapeau2", Vector3.new(2.2, 1.2, 1.1), CFrame.new(x, 14, z + 0.55), FER, Enum.Material.Metal)
	local l = Instance.new("PointLight")
	l.Color, l.Brightness, l.Range, l.Shadows = CHAUD, 1.8, 20, true
	l.Parent = flamme
	if s > 0 then
		d:SetAttribute("Gresille", true) -- lu par la cinématique : la lumière vacille et coupe par instants
	end
end

-- ===== 2. Jardin à l'abandon =====
alea = Random.new(15) -- graine propre au jardin : le retoucher ne déplace pas la façade
boite(Jardin, "Sol", Vector3.new(-60, SOL - 1, 200), Vector3.new(420, SOL, 372), HERBE, Enum.Material.Grass)

local Z_PORTAIL = 330 -- muret et portail
local BAS_PERRON = zCentre + 8 + 3 * 2.2
local ECORCE = Color3.fromRGB(34, 29, 27)
local FEUILLAGE_SOMBRE = Color3.fromRGB(17, 22, 19)
local function auSol(x, z) -- vrai si (x, z) est hors de l'allée et du perron
	return math.abs(x - PORTE_X) > 9 or z > Z_PORTAIL + 2
end

-- Allée de graviers et pavés, du portail au perron
do
	local d = Instance.new("Folder")
	d.Name = "Allee"
	d.Parent = Jardin
	boite(d, "Graviers", Vector3.new(PORTE_X - 6, SOL, BAS_PERRON), Vector3.new(PORTE_X + 6, SOL + 0.08, Z_PORTAIL + 6), Color3.fromRGB(74, 70, 66), Enum.Material.Pebble)
	for _ = 1, 30 do
		local z = alea:NextNumber(BAS_PERRON + 1, Z_PORTAIL + 4)
		local t = alea:NextNumber(1.4, 2.6)
		local p = bloc(d, "Pave", Vector3.new(t, 0.15, t * 0.8), CFrame.new(PORTE_X + alea:NextNumber(-5, 5), SOL + 0.1, z) * CFrame.Angles(0, alea:NextNumber() * math.pi, 0), PIERRE, Enum.Material.Slate)
		p.Color = PIERRE:Lerp(SOUBASSEMENT, alea:NextNumber())
	end
end

-- Muret de pierre et portail en fer forgé entrouvert
do
	local d = Instance.new("Folder")
	d.Name = "Portail"
	d.Parent = Jardin
	local g, dr = PORTE_X - 8.5, PORTE_X + 8.5 -- ouverture du portail
	for _, cote in { { -60, g - 4 }, { dr + 4, 420 } } do
		boite(d, "Muret", Vector3.new(cote[1], SOL, Z_PORTAIL), Vector3.new(cote[2], SOL + 4.5, Z_PORTAIL + 2), PIERRE, Enum.Material.Cobblestone, true)
		boite(d, "Chaperon", Vector3.new(cote[1], SOL + 4.5, Z_PORTAIL - 0.3), Vector3.new(cote[2], SOL + 5.2, Z_PORTAIL + 2.3), PIERRE_CLAIRE, Enum.Material.Concrete)
	end
	for _, x in { g - 4, dr } do
		boite(d, "Pilier", Vector3.new(x, SOL, Z_PORTAIL - 0.5), Vector3.new(x + 4, SOL + 12, Z_PORTAIL + 2.5), PIERRE, Enum.Material.Cobblestone, true)
		boite(d, "ChapeauPilier", Vector3.new(x - 0.4, SOL + 12, Z_PORTAIL - 0.9), Vector3.new(x + 4.4, SOL + 13, Z_PORTAIL + 2.9), PIERRE_CLAIRE, Enum.Material.Concrete)
		local boule = bloc(d, "Boule", Vector3.new(2.6, 2.6, 2.6), CFrame.new(x + 2, SOL + 14.2, Z_PORTAIL + 1), PIERRE_CLAIRE, Enum.Material.Concrete)
		boule.Shape = Enum.PartType.Ball
	end
	-- battants : gond sur le pilier, ouverture vers le manoir (-Z) ; gauche presque fermé, droit entrouvert
	for _, b in { { gond = g, sens = 1, angle = 12 }, { gond = dr, sens = -1, angle = 60 } } do
		local battant = Instance.new("Model")
		battant.Name = if b.sens > 0 then "BattantG" else "BattantD"
		battant.Parent = d
		local largeur, hauteur = 8.5, 10
		local pivot = CFrame.new(b.gond, SOL + 0.5, Z_PORTAIL + 1) * CFrame.Angles(0, b.sens * math.rad(b.angle), 0)
		local function local_(nom, x0, y0, x1, y1, section)
			local a, c = pivot * Vector3.new(b.sens * x0, y0, 0), pivot * Vector3.new(b.sens * x1, y1, 0)
			poutre(battant, nom, a, c, section, FER, Enum.Material.Metal)
		end
		local_("Traverse", 0, 0.6, largeur, 0.6, 0.35)
		local_("Traverse", 0, hauteur - 2, largeur, hauteur - 2, 0.35)
		for i = 0, 9 do
			local x = 0.3 + i * (largeur - 0.6) / 9
			local_("Barreau", x, 0, x, hauteur + (if i % 2 == 0 then 0.8 else 0), 0.22)
		end
	end
end

-- Arbres morts : tronc, branches qui montent et se divisent
local function arbre(parent, x, z, hauteur)
	local m = Instance.new("Model")
	m.Name = "ArbreMort"
	m.Parent = parent
	local base = Vector3.new(x, SOL - 0.5, z)
	local penche = Vector3.new(alea:NextNumber(-0.12, 0.12), 1, alea:NextNumber(-0.12, 0.12)).Unit
	local sommet = base + penche * hauteur
	local diam = hauteur / 14
	poutre(m, "Tronc", base, sommet, diam, ECORCE, Enum.Material.Wood, true)
	local function branche(depart, dir, longueur, section, niveau)
		local fin = depart + dir * longueur
		poutre(m, "Branche", depart, fin, section, ECORCE, Enum.Material.Wood, niveau == 1)
		if niveau < 3 then
			for _ = 1, 2 do
				local d = (dir + Vector3.new(alea:NextNumber(-0.7, 0.7), alea:NextNumber(0, 0.5), alea:NextNumber(-0.7, 0.7))).Unit
				branche(fin, d, longueur * 0.6, section * 0.6, niveau + 1)
			end
		end
	end
	for i = 1, 4 do
		local depart = base:Lerp(sommet, 0.45 + i * 0.12)
		local angle = alea:NextNumber() * math.pi * 2
		local dir = Vector3.new(math.cos(angle), alea:NextNumber(0.5, 1.1), math.sin(angle)).Unit
		branche(depart, dir, hauteur * 0.32, diam * 0.55, 1)
	end
end
local ARBRES = { { 122, 292, 44 }, { 152, 262, 34 }, { 92, 316, 50 }, { 252, 288, 40 }, { 288, 258, 46 }, { 240, 318, 30 }, { 40, 268, 52 }, { 345, 274, 48 } }
for _, a in ARBRES do
	arbre(Jardin, a[1], a[2], a[3])
end

-- Fond : massifs d'arbres sombres aux deux bouts du manoir (cachent les côtés et l'horizon)
do
	local d = Instance.new("Folder")
	d.Name = "Fond"
	d.Parent = Jardin
	for _, zone in { { -58, -6 }, { 366, 418 } } do
		for _ = 1, 13 do
			local x, z = alea:NextNumber(zone[1], zone[2]), alea:NextNumber(120, 368)
			local h = alea:NextNumber(40, 75)
			local tronc = poutre(d, "Tronc", Vector3.new(x, SOL, z), Vector3.new(x, SOL + h * 0.5, z), 2.5, ECORCE, Enum.Material.Wood)
			tronc.CastShadow = false
			local t = alea:NextNumber(26, 40)
			local masse = bloc(d, "Masse", Vector3.new(t, h * 0.75, t), CFrame.new(x, SOL + h * 0.62, z), FEUILLAGE_SOMBRE, Enum.Material.LeafyGrass)
			masse.Shape = Enum.PartType.Ball
			masse.Color = FEUILLAGE_SOMBRE:Lerp(Color3.fromRGB(10, 12, 12), alea:NextNumber())
		end
	end
end

-- Herbe haute en touffes, buissons, feuilles mortes
do
	local d = Instance.new("Folder")
	d.Name = "Vegetation"
	d.Parent = Jardin
	alea = Random.new(16) -- graine propre à la végétation
	local n = 0
	while n < 80 do
		local x, z = alea:NextNumber(20, 380), alea:NextNumber(BAS_PERRON + 2, Z_PORTAIL - 2)
		if auSol(x, z) then
			n += 1
			-- touffe : brins fins en éventail depuis un même pied
			local pied = CFrame.new(x, SOL, z) * CFrame.Angles(0, alea:NextNumber() * math.pi, 0)
			for i = 1, 6 do
				local h = alea:NextNumber(2.5, 5)
				local brin = bloc(d, "Herbe", Vector3.new(0.5, h, 0.08), pied * CFrame.Angles(0, i * 1.05, 0) * CFrame.Angles(alea:NextNumber(0.15, 0.5), 0, 0) * CFrame.new(0, h / 2, 0), Color3.fromRGB(64, 66, 42), Enum.Material.Grass)
				brin.Color = brin.Color:Lerp(Color3.fromRGB(96, 84, 52), alea:NextNumber())
			end
		end
	end
	n = 0
	while n < 14 do
		local x, z = alea:NextNumber(30, 370), alea:NextNumber(BAS_PERRON + 4, Z_PORTAIL - 4)
		if auSol(x, z) and math.abs(x - PORTE_X) > 14 then
			n += 1
			local t = alea:NextNumber(5, 9)
			local buisson = bloc(d, "Buisson", Vector3.new(t * 1.3, t, t), CFrame.new(x, SOL + t * 0.25, z), FEUILLAGE_SOMBRE, Enum.Material.LeafyGrass)
			buisson.Shape = Enum.PartType.Ball
		end
	end
	for _ = 1, 60 do
		local x, z = PORTE_X + alea:NextNumber(-40, 40), alea:NextNumber(BAS_PERRON, Z_PORTAIL + 4)
		local feuille = bloc(d, "FeuilleMorte", Vector3.new(0.9, 0.05, 0.6), CFrame.new(x, SOL + 0.12, z) * CFrame.Angles(0, alea:NextNumber() * math.pi, 0), Color3.fromRGB(92, 52, 26), Enum.Material.SmoothPlastic)
		feuille.Color = feuille.Color:Lerp(Color3.fromRGB(60, 40, 22), alea:NextNumber())
	end
end

-- Tombes, statue abîmée, banc cassé
do
	local d = Instance.new("Folder")
	d.Name = "Objets"
	d.Parent = Jardin
	local MOUSSE = Color3.fromRGB(86, 88, 80)
	for i, t in { { 150, 302, 7 }, { 161, 308, -11 } } do
		local cf = CFrame.new(t[1], SOL, t[2]) * CFrame.Angles(0, math.rad(8 * i), math.rad(t[3]))
		bloc(d, "Tombe", Vector3.new(4, 5, 0.9), cf * CFrame.new(0, 2.5, 0), MOUSSE, Enum.Material.Slate, true)
		local arrondi = bloc(d, "Tombe", Vector3.new(0.9, 4, 4), cf * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi / 2, 0), MOUSSE, Enum.Material.Slate)
		arrondi.Shape = Enum.PartType.Cylinder
		bloc(d, "Tertre", Vector3.new(4.5, 0.8, 7), cf * CFrame.new(0, 0.3, 4), Color3.fromRGB(46, 40, 32), Enum.Material.Ground)
	end
	-- statue sur socle, penchée, un bras cassé au pied
	local socle = CFrame.new(248, SOL, 300) * CFrame.Angles(0, math.rad(-20), math.rad(5))
	bloc(d, "Socle", Vector3.new(5, 5, 5), socle * CFrame.new(0, 2.5, 0), PIERRE_CLAIRE, Enum.Material.Concrete, true)
	bloc(d, "Corps", Vector3.new(2.6, 7, 1.8), socle * CFrame.new(0, 8.5, 0), MOUSSE, Enum.Material.Marble, true)
	local tete = bloc(d, "Tete", Vector3.new(1.8, 1.8, 1.8), socle * CFrame.new(0.3, 12.9, 0), MOUSSE, Enum.Material.Marble)
	tete.Shape = Enum.PartType.Ball
	bloc(d, "Bras", Vector3.new(0.8, 4, 0.8), socle * CFrame.new(-1.8, 8.5, 0) * CFrame.Angles(0, 0, math.rad(15)), MOUSSE, Enum.Material.Marble)
	bloc(d, "BrasCasse", Vector3.new(0.8, 3, 0.8), CFrame.new(252, SOL + 0.4, 305) * CFrame.Angles(math.rad(90), math.rad(40), 0), MOUSSE, Enum.Material.Marble)
	-- banc dont l'assise a cédé d'un côté
	local banc = CFrame.new(181, SOL, 282) * CFrame.Angles(0, math.rad(80), 0)
	for _, x in { -3.2, 3.2 } do
		bloc(d, "Pied", Vector3.new(0.4, 2.4, 1.8), banc * CFrame.new(x, 1.2, 0), FER, Enum.Material.Metal)
	end
	for i = -1, 1 do
		bloc(d, "Planche", Vector3.new(7.5, 0.3, 0.55), banc * CFrame.new(-0.2, 1.7, i * 0.65) * CFrame.Angles(0, 0, math.rad(i == 1 and -14 or 0)), BOIS_SOMBRE, Enum.Material.WoodPlanks)
	end
	bloc(d, "Dossier", Vector3.new(7.5, 1.6, 0.3), banc * CFrame.new(0, 3, -1) * CFrame.Angles(math.rad(-12), 0, math.rad(6)), BOIS_SOMBRE, Enum.Material.WoodPlanks)
end

-- ===== 3. Brume au sol : nappes plates semi-transparentes (animées par la cinématique) =====
do
	local d = Instance.new("Folder")
	d.Name = "Brume"
	d.Parent = Effets
	local r = Random.new(17)
	for _ = 1, 18 do
		local diam = r:NextNumber(45, 90)
		local transparence = r:NextNumber(0.88, 0.93)
		local epaisseur = r:NextNumber(1.5, 3.5)
		local x = PORTE_X + r:NextNumber(-120, 120)
		local y = SOL + 0.4 + r:NextNumber(0, 2)
		local p = bloc(d, "NappeBrume", Vector3.new(epaisseur, diam, diam), CFrame.new(x, y, r:NextNumber(240, 345)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(150, 162, 190))
		p.Shape = Enum.PartType.Cylinder
		p.Transparency = transparence
	end
end
-- Pluie et feuilles volantes : créées par la cinématique (src/client/Interface/CinematiqueArrivee).

decor.Parent = ReplicatedStorage
local n = 0
for _, p in decor:GetDescendants() do
	if p:IsA("BasePart") then
		n += 1
	end
end
return "Exterieur_Cinematique construit : " .. n .. " parts, " .. #decor:GetDescendants() .. " instances"
