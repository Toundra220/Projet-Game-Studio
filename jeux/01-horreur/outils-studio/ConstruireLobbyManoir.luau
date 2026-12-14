--[[
	Rôle    : outil d'atelier (jamais requis par le jeu, hors arbre Rojo) : transforme Workspace.Lobby en
	          intérieur fermé d'un petit manoir, un peu plus loin que la cour (centre (199.5, 0, 430)) :
	          hall de 78 x 100 studs (plafond à 46) avec double escalier vers une mezzanine inaccessible,
	          salon avec cheminée à l'ouest, bibliothèque et portraits à l'est (plafond à 20).
	          Garde, en les déplaçant, Lobby.Zones (Zone1..3), Lobby.Tableaux et Lobby.SpawnLobby : leurs noms
	          sont lus par LobbyZones.server et Classement.server. Le reste de l'ancien lobby est sauvegardé
	          une fois dans ServerStorage.Lobby_Ancien puis retiré.
	          Relançable : reconstruit Structure, Mobilier, Lumieres et Sons. S'il n'y a plus de Zones, lancer
	          d'abord ConstruireLobby puis ConstruireTableaux.
	          Effets en jeu (feu qui vacille, sons, zoom limité) : src/client/Lobby/AmbianceLobby.client.luau
	          (tags LobbyFeu et LobbySon).
	          Usage : coller dans la barre de commande en mode Edit, puis enregistrer la place.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14 (modifié : 2026-12-14, porte d'entrée solide pour la caméra)
]]

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local O = Vector3.new(199.5, 0.3, 430) -- centre du sol du hall (0,3 au-dessus de la Baseplate : pas de scintillement)
local function W(x, y, z)
	return O + Vector3.new(x, y, z)
end

-- Dimensions (studs, coordonnées locales autour de O)
local HX = 39 -- face intérieure des cloisons du hall (x = ±39)
local PX = 70 -- face intérieure des murs extérieurs des pièces (x = ±70)
local DZ = 50 -- faces intérieures nord (-50) et sud (+50)
local H_HALL, H_PIECE = 46, 20
local OUV_Z0, OUV_Z1, OUV_H = 0, 16, 14 -- ouverture hall -> pièce
local MEZZ_Y, MEZZ_Z = 31, -38 -- dessous de la mezzanine et son bord avant
local ESC_X0, ESC_X1, ESC_BAS = 30, 38, -5 -- escaliers contre les cloisons, du bas (z = -5) à la mezzanine

-- Couleurs (DA : bois sombre, bordeaux passé, or terni)
local PARQUET = Color3.fromRGB(150, 110, 80)
local PAPIER = Color3.fromRGB(200, 170, 170)
local BOIS_SOMBRE = Color3.fromRGB(52, 33, 24)
local BOIS = Color3.fromRGB(88, 56, 37)
local BORDEAUX = Color3.fromRGB(92, 22, 30)
local OR_TERNI = Color3.fromRGB(176, 140, 72)
local PIERRE = Color3.fromRGB(74, 68, 64)
local FER = Color3.fromRGB(40, 40, 44)
local TOILE = Color3.fromRGB(205, 205, 210)
local CHAUD = Color3.fromRGB(255, 186, 120)
local LUNE = Color3.fromRGB(110, 140, 220)

local Modeles = ServerStorage:WaitForChild("MobilierModeles")

-- ===== Reprise de l'ancien lobby =====
local ancien = workspace:FindFirstChild("Lobby")
assert(ancien, "Workspace.Lobby introuvable : lancer ConstruireLobby puis ConstruireTableaux")
local zones = assert(ancien:FindFirstChild("Zones"), "Lobby.Zones introuvable : lancer ConstruireLobby")
local tableaux = assert(ancien:FindFirstChild("Tableaux"), "Lobby.Tableaux introuvable : lancer ConstruireTableaux")
local apparition = assert(ancien:FindFirstChild("SpawnLobby"), "Lobby.SpawnLobby introuvable : lancer ConstruireLobby")
if ancien:GetAttribute("Version") ~= "Manoir" and not ServerStorage:FindFirstChild("Lobby_Ancien") then
	local copie = ancien:Clone()
	copie.Name = "Lobby_Ancien"
	copie.Parent = ServerStorage
end

local lobby = Instance.new("Model")
lobby.Name = "Lobby"
lobby:SetAttribute("Version", "Manoir")
lobby.WorldPivot = CFrame.new(O)
zones.Parent = lobby
tableaux.Parent = lobby
apparition.Parent = lobby
ancien:Destroy()
lobby.Parent = workspace

local function dossier(nom)
	local d = Instance.new("Folder")
	d.Name = nom
	d.Parent = lobby
	return d
end
local Structure, Mobilier, Lumieres, Sons = dossier("Structure"), dossier("Mobilier"), dossier("Lumieres"), dossier("Sons")

-- ===== Outils de construction =====
local function bloc(parent, nom, taille, cf, couleur, matiere, variante, collision)
	local p = Instance.new("Part")
	p.Name = nom
	p.Anchored = true
	p.Size = taille
	p.CFrame = cf
	p.Color = couleur
	p.Material = matiere or Enum.Material.SmoothPlastic
	if variante then
		p.MaterialVariant = variante
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if collision == false then
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

-- Boîte entre deux coins (coordonnées locales)
local function boite(parent, nom, a, b, couleur, matiere, variante, collision)
	local mn, mx = a:Min(b), a:Max(b)
	return bloc(parent, nom, mx - mn, CFrame.new(O + (mn + mx) / 2), couleur, matiere, variante, collision)
end

-- Cylindre dont l'axe suit cf.UpVector (CFrame.new(p) = cylindre debout)
local function cylindre(parent, nom, diametre, hauteur, cf, couleur, matiere, collision)
	local p = bloc(parent, nom, Vector3.new(hauteur, diametre, diametre), cf * CFrame.Angles(0, 0, math.pi / 2), couleur, matiere, nil, collision)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function invisible(parent, nom, a, b)
	local p = boite(parent, nom, a, b, FER)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local function lumiere(nom, pos, couleur, brillance, portee, ombres)
	local support = bloc(Lumieres, nom, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), FER, nil, nil, false)
	support.Transparency = 1
	local l = Instance.new("PointLight")
	l.Color = couleur
	l.Brightness = brillance
	l.Range = portee
	l.Shadows = ombres == true
	l.Parent = support
	return l
end

local function spot(nom, pos, vise, couleur, brillance, portee, angle)
	local support = bloc(Lumieres, nom, Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(pos, vise), FER, nil, nil, false)
	support.Transparency = 1
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Front
	l.Color = couleur
	l.Brightness = brillance
	l.Range = portee
	l.Angle = angle
	l.Parent = support
	return l
end

local function sourceSon(nom, pos, cle)
	local p = bloc(Sons, nom, Vector3.new(0.5, 0.5, 0.5), CFrame.new(pos), FER, nil, nil, false)
	p.Transparency = 1
	p:SetAttribute("Cle", cle) -- clé de Shared/Sons (nil dans Sons = à fournir)
	CollectionService:AddTag(p, "LobbySon")
	return p
end

-- Boîte englobante (monde) d'un modèle, axes du monde
local function englobante(m)
	local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local s, cf = p.Size / 2, p.CFrame
			local demi = cf:VectorToWorldSpace(Vector3.new(s.X, 0, 0)):Abs()
				+ cf:VectorToWorldSpace(Vector3.new(0, s.Y, 0)):Abs()
				+ cf:VectorToWorldSpace(Vector3.new(0, 0, s.Z)):Abs()
			mn = mn:Min(cf.Position - demi)
			mx = mx:Max(cf.Position + demi)
		end
	end
	return mn, mx
end

local function decor(m, collision)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = collision == true
			p.CanTouch = false
			p.CastShadow = collision == true and p.Size.Magnitude > 6
		end
	end
end

-- Pose un meuble de ServerStorage.MobilierModeles. regard = direction de sa face avant (vers la pièce).
-- ancrage : "sol" (bas au point, dos collé si mur), "mur" (centre au point du mur, dos contre le mur), "plafond" (haut au point)
local function poser(nom, echelle, point, regard, ancrage, collision, parent)
	local m = Modeles:FindFirstChild(nom):Clone()
	m:ScaleTo(echelle)
	local pivot = m:GetPivot().Position
	m:PivotTo(CFrame.lookAt(pivot, pivot + regard))
	local mn, mx = englobante(m)
	local centre = (mn + mx) / 2
	local demiProfondeur = ((mx - mn) * regard:Abs()).Magnitude / 2
	local ref, cible
	if ancrage == "mur" then
		ref, cible = centre, point + regard * (demiProfondeur + 0.05)
	elseif ancrage == "plafond" then
		ref, cible = Vector3.new(centre.X, mx.Y, centre.Z), point
	elseif ancrage == "solMur" then
		ref, cible = Vector3.new(centre.X, mn.Y, centre.Z), point + regard * (demiProfondeur + 0.05)
	else
		ref, cible = Vector3.new(centre.X, mn.Y, centre.Z), point
	end
	m:TranslateBy(cible - ref)
	decor(m, collision)
	m.Parent = parent or Mobilier
	return m
end

local function pencher(m, degres)
	m:PivotTo(m:GetPivot() * CFrame.Angles(0, 0, math.rad(degres)))
end

-- ===== 1. Structure fermée =====
local S = Structure
local E = 2 -- épaisseur des murs, sols et plafonds
boite(S, "Sol", Vector3.new(-PX - E, -E, -DZ - E), Vector3.new(PX + E, 0, DZ + E), PARQUET, Enum.Material.WoodPlanks, "ParquetManoir")
boite(S, "PlafondHall", Vector3.new(-HX - E, H_HALL, -DZ - E), Vector3.new(HX + E, H_HALL + E, DZ + E), BOIS_SOMBRE, Enum.Material.Wood)
for s = -1, 1, 2 do
	local cote = if s < 0 then "Ouest" else "Est"
	boite(S, "Plafond" .. cote, Vector3.new(s * HX, H_PIECE, -DZ - E), Vector3.new(s * (PX + E), H_PIECE + E, DZ + E), BOIS_SOMBRE, Enum.Material.Wood)
	boite(S, "Mur" .. cote, Vector3.new(s * PX, -E, -DZ - E), Vector3.new(s * (PX + E), H_PIECE + E, DZ + E), PAPIER, Enum.Material.Fabric, "PapierPeintManoir")
	-- cloison hall / pièce, avec l'ouverture
	boite(S, "Cloison" .. cote .. "Nord", Vector3.new(s * HX, -E, -DZ - E), Vector3.new(s * (HX + E), H_HALL + E, OUV_Z0), PAPIER, Enum.Material.Fabric, "PapierPeintManoir")
	boite(S, "Cloison" .. cote .. "Sud", Vector3.new(s * HX, -E, OUV_Z1), Vector3.new(s * (HX + E), H_HALL + E, DZ + E), PAPIER, Enum.Material.Fabric, "PapierPeintManoir")
	boite(S, "Cloison" .. cote .. "Linteau", Vector3.new(s * HX, OUV_H, OUV_Z0), Vector3.new(s * (HX + E), H_HALL + E, OUV_Z1), PAPIER, Enum.Material.Fabric, "PapierPeintManoir")
	-- encadrement de l'ouverture (bois)
	for _, z in { OUV_Z0, OUV_Z1 } do
		boite(S, "Chambranle", Vector3.new(s * (HX - 0.4), 0, z - 0.6), Vector3.new(s * (HX + E + 0.4), OUV_H, z + 0.6), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
	end
	boite(S, "Chambranle", Vector3.new(s * (HX - 0.4), OUV_H - 0.6, OUV_Z0 - 0.6), Vector3.new(s * (HX + E + 0.4), OUV_H + 0.8, OUV_Z1 + 0.6), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
end
boite(S, "MurNord", Vector3.new(-PX - E, -E, -DZ - E), Vector3.new(PX + E, H_HALL + E, -DZ), PAPIER, Enum.Material.Fabric, "PapierPeintManoir")
boite(S, "MurSud", Vector3.new(-PX - E, -E, DZ), Vector3.new(PX + E, H_HALL + E, DZ + E), PAPIER, Enum.Material.Fabric, "PapierPeintManoir")
task.wait()

-- Boiseries basses, cimaise et corniche sur chaque face intérieure (segments : x0, z0, x1, z1, normale, plafond)
local function lambris(x0, z0, x1, z1, n, plafond)
	local long = math.abs(x1 - x0) + math.abs(z1 - z0)
	local le_long_de_x = z0 == z1
	local function plaque(nom, y0, y1, epaisseur, couleur)
		local t = if le_long_de_x then Vector3.new(long, y1 - y0, epaisseur) else Vector3.new(epaisseur, y1 - y0, long)
		local centre = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) + n * (epaisseur / 2)
		bloc(S, nom, t, CFrame.new(O + centre), couleur, Enum.Material.Wood, nil, false)
	end
	plaque("Boiserie", 0, 5, 0.3, BOIS_SOMBRE)
	plaque("Cimaise", 5, 5.5, 0.5, BOIS)
	plaque("Plinthe", 0, 0.8, 0.45, BOIS)
	plaque("Corniche", plafond - 1, plafond, 0.6, BOIS)
end
local X, Z = Vector3.xAxis, Vector3.zAxis
lambris(-HX, -DZ, HX, -DZ, Z, H_HALL)
lambris(-HX, DZ, HX, DZ, -Z, H_HALL)
for s = -1, 1, 2 do
	-- faces du hall
	lambris(-s * HX, -DZ, -s * HX, OUV_Z0 - 0.6, s * X, H_HALL)
	lambris(-s * HX, OUV_Z1 + 0.6, -s * HX, DZ, s * X, H_HALL)
	-- pièces : nord, sud, mur extérieur, cloison côté pièce
	lambris(s * (HX + E), -DZ, s * PX, -DZ, Z, H_PIECE)
	lambris(s * (HX + E), DZ, s * PX, DZ, -Z, H_PIECE)
	lambris(s * PX, -DZ, s * PX, DZ, -s * X, H_PIECE)
	lambris(s * (HX + E), -DZ, s * (HX + E), OUV_Z0 - 0.6, s * X, H_PIECE)
	lambris(s * (HX + E), OUV_Z1 + 0.6, s * (HX + E), DZ, s * X, H_PIECE)
end
task.wait()

-- Porte d'entrée (fermée, décorative) au sud du hall
do
	local p = W(0, 0, DZ)
	local cf = CFrame.lookAt(p, p - Z) -- face vers le hall (-Z)
	local porte = Instance.new("Model")
	porte.Name = "PorteEntreeLobby"
	-- solide (collision par défaut) : la caméra ne s'arrête que sur des pièces qui collisionnent ;
	-- sinon, au spawn juste devant, elle recule jusqu'au mur et se retrouve dans le battant
	local function piece(nom, taille, decalage, couleur, matiere)
		return bloc(porte, nom, taille, cf * CFrame.new(decalage), couleur, matiere or Enum.Material.Wood)
	end
	for s = -1, 1, 2 do
		piece("Montant", Vector3.new(1.2, 19, 1.2), Vector3.new(s * 7, 9.5, -0.6), BOIS_SOMBRE)
		piece("Battant", Vector3.new(6.4, 18, 0.5), Vector3.new(s * 3.3, 9, -0.25), BOIS)
		piece("Panneau", Vector3.new(4.6, 6.5, 0.25), Vector3.new(s * 3.3, 5, -0.6), BOIS_SOMBRE)
		piece("Panneau", Vector3.new(4.6, 6.5, 0.25), Vector3.new(s * 3.3, 12.6, -0.6), BOIS_SOMBRE)
		cylindre(porte, "Poignee", 0.35, 0.8, cf * CFrame.new(s * 0.8, 9, -0.9) * CFrame.Angles(math.pi / 2, 0, 0), OR_TERNI, Enum.Material.Metal, false)
	end
	piece("Linteau", Vector3.new(15.6, 1.6, 1.4), Vector3.new(0, 19.6, -0.7), BOIS_SOMBRE)
	piece("Fronton", Vector3.new(17, 0.6, 2), Vector3.new(0, 20.7, -1), BOIS)
	porte.Parent = S
end

-- Fenêtres opaques : vitre sombre, rideaux presque fermés, faible lueur de lune
local function fenetre(nom, point, n)
	local cf = CFrame.lookAt(point, point + n)
	local L, H = 6, 11
	local f = Instance.new("Model")
	f.Name = nom
	local function piece(pnom, taille, decalage, couleur, matiere)
		return bloc(f, pnom, taille, cf * CFrame.new(decalage), couleur, matiere or Enum.Material.Wood, nil, false)
	end
	local vitre = piece("Vitre", Vector3.new(L, H, 0.2), Vector3.new(0, 0, -0.1), Color3.fromRGB(16, 22, 38), Enum.Material.Glass)
	vitre.Reflectance = 0.08
	piece("Cadre", Vector3.new(L + 1.2, 0.6, 0.6), Vector3.new(0, H / 2 + 0.3, -0.3), BOIS_SOMBRE)
	piece("Cadre", Vector3.new(L + 1.2, 0.6, 0.6), Vector3.new(0, -H / 2 - 0.3, -0.3), BOIS_SOMBRE)
	piece("Cadre", Vector3.new(0.6, H, 0.6), Vector3.new(L / 2 + 0.3, 0, -0.3), BOIS_SOMBRE)
	piece("Cadre", Vector3.new(0.6, H, 0.6), Vector3.new(-L / 2 - 0.3, 0, -0.3), BOIS_SOMBRE)
	piece("Meneau", Vector3.new(0.25, H, 0.3), Vector3.new(0, 0, -0.25), BOIS_SOMBRE)
	piece("Traverse", Vector3.new(L, 0.25, 0.3), Vector3.new(0, 1.5, -0.25), BOIS_SOMBRE)
	piece("Appui", Vector3.new(L + 2, 0.4, 1.2), Vector3.new(0, -H / 2 - 0.6, -0.6), BOIS)
	for s = -1, 1, 2 do
		piece("Rideau", Vector3.new(L / 2 - 0.4, H + 3, 0.4), Vector3.new(s * (L / 4 + 0.4), 0.5, -1), BORDEAUX, Enum.Material.Fabric)
	end
	piece("Lambrequin", Vector3.new(L + 2.4, 1.8, 0.7), Vector3.new(0, H / 2 + 2, -1.2), BORDEAUX, Enum.Material.Fabric)
	f.Parent = S
	lumiere("LueurLune", (cf * CFrame.new(0, 0, -0.8)).Position, LUNE, 0.45, 9, false)
end
fenetre("FenetreHallOuest", W(-24, 11, DZ), -Z)
fenetre("FenetreHallEst", W(24, 11, DZ), -Z)
fenetre("FenetreSalon", W(-PX, 10, 25), X)
fenetre("FenetreBibliotheque", W(PX, 10, 25), -X)
task.wait()

-- Mezzanine (inaccessible) et double escalier
boite(S, "Mezzanine", Vector3.new(-HX, MEZZ_Y, -DZ), Vector3.new(HX, MEZZ_Y + 1, MEZZ_Z), BOIS, Enum.Material.WoodPlanks, "ParquetManoir")
boite(S, "MezzanineBordure", Vector3.new(-HX, MEZZ_Y - 0.6, MEZZ_Z - 0.6), Vector3.new(HX, MEZZ_Y + 1.2, MEZZ_Z + 0.2), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
do
	local y = MEZZ_Y + 1
	boite(S, "MainCourante", Vector3.new(-ESC_X0, y + 3.2, MEZZ_Z - 0.3), Vector3.new(ESC_X0, y + 3.6, MEZZ_Z + 0.1), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
	boite(S, "Lisse", Vector3.new(-ESC_X0, y, MEZZ_Z - 0.3), Vector3.new(ESC_X0, y + 0.3, MEZZ_Z + 0.1), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
	for x = -ESC_X0, ESC_X0, 1.5 do
		boite(S, "Balustre", Vector3.new(x - 0.15, y, MEZZ_Z - 0.25), Vector3.new(x + 0.15, y + 3.2, MEZZ_Z + 0.05), BOIS, Enum.Material.Wood, nil, false)
	end
end
local MARCHES = 20
local montee = (MEZZ_Y + 1) / MARCHES
local giron = (ESC_BAS - MEZZ_Z) / MARCHES
for s = -1, 1, 2 do
	local x0, x1 = s * ESC_X0, s * ESC_X1
	for i = 0, MARCHES - 1 do
		local zAvant = ESC_BAS - i * giron
		boite(S, "Marche", Vector3.new(x0, 0, zAvant - giron), Vector3.new(x1, (i + 1) * montee, zAvant), BOIS, Enum.Material.Wood, nil, false)
		boite(S, "TapisMarche", Vector3.new(x0 + s * 1.2, (i + 1) * montee, zAvant - giron), Vector3.new(x1 - s * 1.2, (i + 1) * montee + 0.08, zAvant), BORDEAUX, Enum.Material.Carpet, "TapisManoir", false)
	end
	-- rampe inclinée côté hall
	local bas, haut = W(x0, montee + 3.4, ESC_BAS), W(x0, MEZZ_Y + 1 + 3.4, MEZZ_Z)
	bloc(S, "Rampe", Vector3.new(0.4, 0.4, (haut - bas).Magnitude), CFrame.lookAt((bas + haut) / 2, haut), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
	for i = 0, MARCHES - 1, 2 do
		local z = ESC_BAS - (i + 0.5) * giron
		boite(S, "Balustre", Vector3.new(x0 - 0.15, (i + 1) * montee, z - 0.15), Vector3.new(x0 + 0.15, (i + 1) * montee + 3.4, z + 0.15), BOIS, Enum.Material.Wood, nil, false)
	end
	boite(S, "PilierEscalier", Vector3.new(x0 - 0.5, 0, ESC_BAS - 0.5), Vector3.new(x0 + 0.5, montee + 4.2, ESC_BAS + 0.5), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
	-- on ne monte pas : bloc invisible sur tout l'escalier
	invisible(S, "BloqueEscalier", Vector3.new(x0 - s * 0.6, 0, MEZZ_Z), Vector3.new(s * HX, H_HALL, ESC_BAS + 0.6))
end
task.wait()

-- ===== 2. Zones, tableaux et apparition (noms inchangés) =====
for i, x in { -22, 0, 22 } do
	local zone = zones:FindFirstChild("Zone" .. i)
	local anneau = zone and zone:FindFirstChild("Anneau")
	if anneau then
		zone:TranslateBy(W(x, 0.16, 6) - anneau.Position)
	end
end
for i, nom in { "Facile", "Normal", "Difficile" } do
	local t = tableaux:FindFirstChild(nom)
	if t then
		local cf, taille = t:GetBoundingBox()
		t:TranslateBy(W((i - 2) * 20, taille.Y / 2, -DZ + taille.Z / 2 + 0.3) - cf.Position)
		spot("SpotTableau" .. nom, W((i - 2) * 20, MEZZ_Y - 0.5, -DZ + 12), W((i - 2) * 20, 13, -DZ), CHAUD, 2.2, 30, 60)
	end
end
apparition.CFrame = CFrame.lookAt(W(0, 0.22, 38), W(0, 0.22, 0))

-- Grand tapis au centre du hall, avec bordure dorée
boite(Mobilier, "Tapis", Vector3.new(-16, 0, -4), Vector3.new(16, 0.12, 46), BORDEAUX, Enum.Material.Carpet, "TapisManoir", false)
for _, b in { { -16, -15.4 }, { 15.4, 16 } } do
	boite(Mobilier, "BordureTapis", Vector3.new(b[1], 0.12, -4), Vector3.new(b[2], 0.16, 46), OR_TERNI, Enum.Material.Fabric, nil, false)
end
task.wait()

-- ===== 3. Mobilier du hall =====
local lustre = poser("Lustre", 2, W(0, H_HALL - 3, 14), -Z, "plafond", false)
boite(Mobilier, "ChaineLustre", Vector3.new(-0.15, H_HALL - 3.2, 13.85), Vector3.new(0.15, H_HALL, 14.15), FER, Enum.Material.Metal, nil, false)
lumiere("LumiereLustre", W(0, H_HALL - 10, 14), CHAUD, 1.3, 55, true)
for s = -1, 1, 2 do
	poser("Armure", 1.4, W(s * 10.5, 0, DZ), -Z, "solMur", true)
	local console = poser("Commode", 1.4, W(s * 33, 0, DZ), -Z, "solMur", true)
	local _, haut = englobante(console)
	poser("Chandelier", 1, W(s * 33, haut.Y, DZ - 2.5), -Z, "sol", false)
	lumiere("LumiereConsole", W(s * 33, haut.Y + 5, DZ - 3), CHAUD, 0.7, 16, false)
	-- portraits sur les murs du hall (couloir à portraits vers les pièces)
	for _, z in { -24, 34 } do
		local portrait = poser("Portrait", 1.8, W(-s * HX, 15, z), s * X, "mur", false)
		if s == 1 and z == 34 then
			pencher(portrait, 7) -- le portrait de travers
		end
	end
	poser("Vase", 1.4, W(s * 34, 0, OUV_Z1 + 6), s * X, "sol", false)
end
task.wait()

-- ===== 4. Salon (ouest) : cheminée, fauteuils =====
local SX = -(HX + E + PX) / 2 -- centre du salon en x
do
	local f = Instance.new("Model")
	f.Name = "Cheminee"
	local function b(nom, a, c, couleur, matiere, collision)
		return boite(f, nom, a, c, couleur, matiere or Enum.Material.Slate, nil, collision)
	end
	b("Coffre", Vector3.new(-PX, 0, -22), Vector3.new(-PX + 2.5, H_PIECE, -8), PIERRE)
	b("JambageNord", Vector3.new(-PX + 2.5, 0, -22), Vector3.new(-PX + 4.5, 8, -18.5), PIERRE)
	b("JambageSud", Vector3.new(-PX + 2.5, 0, -11.5), Vector3.new(-PX + 4.5, 8, -8), PIERRE)
	b("Linteau", Vector3.new(-PX + 2.5, 6.5, -18.5), Vector3.new(-PX + 4.5, 8, -11.5), PIERRE)
	b("Tablette", Vector3.new(-PX + 2.2, 8, -23), Vector3.new(-PX + 5.3, 8.8, -7), BOIS_SOMBRE, Enum.Material.Wood)
	b("Atre", Vector3.new(-PX + 2.5, 0, -23), Vector3.new(-PX + 7, 0.5, -7), PIERRE)
	b("FondFoyer", Vector3.new(-PX + 2.5, 0.5, -18.5), Vector3.new(-PX + 2.8, 6.5, -11.5), Color3.fromRGB(12, 10, 10), Enum.Material.Slate, false)
	for i, z in { -16.5, -13.5 } do
		cylindre(f, "Buche", 0.9, 4.5, CFrame.new(W(-PX + 3.8, 1 + i * 0.3, z + 1.5)) * CFrame.Angles(0, math.rad(i * 25), 0) * CFrame.Angles(math.pi / 2, 0, 0), BOIS_SOMBRE, Enum.Material.Wood, false)
	end
	f.Parent = Mobilier
	local foyer = bloc(Lumieres, "Feu", Vector3.new(1, 1, 1), CFrame.new(W(-PX + 3.8, 1.6, -15)), FER, nil, nil, false)
	foyer.Transparency = 1
	local feu = Instance.new("Fire")
	feu.Size = 4
	feu.Heat = 7
	feu.Color = Color3.fromRGB(255, 120, 40)
	feu.SecondaryColor = Color3.fromRGB(255, 200, 80)
	feu.Parent = foyer
	local braises = Instance.new("ParticleEmitter")
	braises.Name = "Braises"
	braises.Color = ColorSequence.new(Color3.fromRGB(255, 140, 40))
	braises.LightEmission = 1
	braises.Size = NumberSequence.new(0.15, 0)
	braises.Lifetime = NumberRange.new(1, 2)
	braises.Rate = 6
	braises.Speed = NumberRange.new(2, 4)
	braises.SpreadAngle = Vector2.new(25, 25)
	braises.Acceleration = Vector3.new(0, 1, 0)
	braises.Parent = foyer
	local lumiereFeu = Instance.new("PointLight")
	lumiereFeu.Name = "LumiereFeu"
	lumiereFeu.Color = Color3.fromRGB(255, 130, 50)
	lumiereFeu.Brightness = 2
	lumiereFeu.Range = 24
	lumiereFeu.Shadows = true
	lumiereFeu.Parent = foyer
	CollectionService:AddTag(lumiereFeu, "LobbyFeu") -- vacille : client/Lobby/AmbianceLobby
	sourceSon("SourceFeu", W(-PX + 4, 2, -15), "LOBBY_FEU")
	pencher(poser("Portrait", 1.3, W(-PX + 2.5, 14.5, -15), X, "mur", false), -5) -- légèrement de travers
end

local function fauteuil(cf)
	local m = Instance.new("Model")
	m.Name = "Fauteuil"
	local function b(nom, taille, decalage, couleur, matiere)
		bloc(m, nom, taille, cf * CFrame.new(decalage), couleur, matiere or Enum.Material.Fabric)
	end
	b("Assise", Vector3.new(4, 1.2, 3.6), Vector3.new(0, 1.9, 0), BORDEAUX)
	b("Dossier", Vector3.new(4, 5, 0.9), Vector3.new(0, 4.4, 1.5), BORDEAUX)
	for s = -1, 1, 2 do
		b("Accoudoir", Vector3.new(0.7, 1.5, 3.6), Vector3.new(s * 2.2, 2.9, 0), BORDEAUX)
		for t = -1, 1, 2 do
			b("Pied", Vector3.new(0.4, 1.3, 0.4), Vector3.new(s * 1.7, 0.65, t * 1.5), BOIS_SOMBRE, Enum.Material.Wood)
		end
	end
	m.Parent = Mobilier
	return m
end
local function tableRonde(pos, diametre)
	local m = Instance.new("Model")
	m.Name = "TableRonde"
	cylindre(m, "Plateau", diametre, 0.3, CFrame.new(pos + Vector3.new(0, 3, 0)), BOIS, Enum.Material.Wood)
	cylindre(m, "Pied", 0.6, 2.9, CFrame.new(pos + Vector3.new(0, 1.45, 0)), BOIS_SOMBRE, Enum.Material.Wood)
	cylindre(m, "Socle", 2, 0.25, CFrame.new(pos + Vector3.new(0, 0.12, 0)), BOIS_SOMBRE, Enum.Material.Wood)
	m.Parent = Mobilier
	return m
end
local function chaise(cf)
	local m = Instance.new("Model")
	m.Name = "Chaise"
	local function b(nom, taille, decalage, couleur)
		bloc(m, nom, taille, cf * CFrame.new(decalage), couleur, Enum.Material.Wood, nil, false)
	end
	b("Assise", Vector3.new(2.2, 0.3, 2.2), Vector3.new(0, 2, 0), BOIS)
	b("Dossier", Vector3.new(2.2, 2.8, 0.3), Vector3.new(0, 3.5, 0.95), BOIS)
	for s = -1, 1, 2 do
		for t = -1, 1, 2 do
			b("Pied", Vector3.new(0.25, 2, 0.25), Vector3.new(s * 0.95, 1, t * 0.95), BOIS_SOMBRE)
		end
	end
	m.Parent = Mobilier
	return m
end

boite(Mobilier, "TapisSalon", Vector3.new(-PX + 8, 0, -25), Vector3.new(-PX + 22, 0.1, -5), BORDEAUX, Enum.Material.Carpet, "TapisManoir", false)
for _, z in { -21, -9 } do
	local p = W(-PX + 15, 0, z)
	fauteuil(CFrame.lookAt(p, W(-PX + 3, 0, -15)))
end
tableRonde(W(-PX + 16, 0, -15), 3.2)
poser("Chandelier", 0.5, W(-PX + 16, 3.15, -15), X, "sol", false)
lumiere("LumiereSalon", W(-PX + 16, 6.5, -15), CHAUD, 0.8, 18, false)
do
	local c = chaise(CFrame.new(W(-48, 0, 30)))
	c:PivotTo(CFrame.new(c:GetBoundingBox().Position) * CFrame.Angles(math.rad(90), math.rad(30), 0)) -- la chaise renversée
	local mn, mx = englobante(c)
	c:TranslateBy(W(-48, 0, 30) - Vector3.new((mn.X + mx.X) / 2, mn.Y, (mn.Z + mx.Z) / 2))
end
poser("MeubleSousDrap", 1.4, W(-62, 0, 40), X, "sol", true)
poser("Miroir", 1.5, W(SX, 10, -DZ), Z, "mur", false)
poser("Vase", 1.2, W(-PX + 3, 0, 3), X, "sol", false)
-- Trophée : bouclier et épées croisées, mur sud du salon
do
	local t = Instance.new("Model")
	t.Name = "Trophee"
	local centre = W(SX, 12, DZ - 0.4)
	cylindre(t, "Bouclier", 3.6, 0.3, CFrame.new(centre) * CFrame.Angles(math.pi / 2, 0, 0), BOIS_SOMBRE, Enum.Material.Wood, false)
	cylindre(t, "Umbo", 1.2, 0.4, CFrame.new(centre - Z * 0.3) * CFrame.Angles(math.pi / 2, 0, 0), OR_TERNI, Enum.Material.Metal, false)
	for s = -1, 1, 2 do
		local r = CFrame.new(centre - Z * 0.5) * CFrame.Angles(0, 0, math.rad(s * 40))
		bloc(t, "Lame", Vector3.new(0.3, 7, 0.08), r * CFrame.new(0, 1, 0), Color3.fromRGB(170, 170, 175), Enum.Material.Metal, nil, false)
		bloc(t, "Garde", Vector3.new(1.4, 0.25, 0.25), r * CFrame.new(0, -2.6, 0), OR_TERNI, Enum.Material.Metal, nil, false)
		bloc(t, "Poignee", Vector3.new(0.25, 1.2, 0.25), r * CFrame.new(0, -3.3, 0), BOIS_SOMBRE, Enum.Material.Wood, nil, false)
	end
	t.Parent = Mobilier
end
task.wait()

-- ===== 5. Bibliothèque (est) : étagères, horloge, console, portraits =====
for i = 0, 6 do
	poser("Etagere", 1.45, W(PX, 0, -45 + i * 5.2), -X, "solMur", true)
end
for i = 0, 2 do
	poser("Etagere", 1.45, W(HX + E + 6 + i * 5.2, 0, -DZ), Z, "solMur", true)
end
local horloge = poser("Horloge", 1.3, W(PX, 0, 8), -X, "solMur", true)
sourceSon("SourceHorloge", (horloge:GetPivot().Position), "LOBBY_HORLOGE")
do
	local console = poser("Commode", 1.4, W(HX + E, 0, 34), X, "solMur", true)
	local _, haut = englobante(console)
	for _, dz in { -1.4, 1.4 } do
		poser("Chandelier", 0.8, W(HX + E + 2.8, haut.Y, 34 + dz), X, "sol", false)
	end
	lumiere("LumiereBibliotheque", W(HX + E + 3, haut.Y + 5, 34), CHAUD, 0.8, 20, false)
end
for _, z in { -42, -28, -14, 26, 44 } do
	poser("Portrait", 1.4, W(HX + E, 12.5, z), X, "mur", false)
end
poser("Armure", 1.4, W(PX, 0, 44), -X, "solMur", true)
poser("MeubleSousDrap", 1.4, W(60, 0, 18), -X, "sol", true)
do
	local p = W(57, 0, -26)
	fauteuil(CFrame.lookAt(p, W(PX, 0, -26)))
	tableRonde(W(60, 0, -20), 2.6)
	poser("Chandelier", 0.45, W(60, 3.15, -20), -X, "sol", false)
	lumiere("LumiereLecture", W(60, 6.5, -20), CHAUD, 0.6, 14, false)
end
task.wait()

-- ===== 6. Détails d'inquiétude : toiles d'araignée dans les coins =====
local function fil(a, b)
	local p = bloc(Mobilier, "Fil", Vector3.new(0.05, 0.05, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), TOILE, Enum.Material.SmoothPlastic, nil, false)
	p.Transparency = 0.45
end
local function toile(coin, u, v, w, r)
	local bouts = { coin + u * r, coin + v * r, coin + w * r }
	for _, q in bouts do
		fil(coin, q)
	end
	for _, k in { 0.4, 0.75 } do
		local a, b, c = coin + u * r * k, coin + v * r * k, coin + w * r * k
		fil(a, b)
		fil(b, c)
		fil(c, a)
	end
end
local Y = Vector3.yAxis
toile(W(-HX, H_HALL, DZ), X, -Z, -Y, 5)
toile(W(HX, H_HALL, DZ), -X, -Z, -Y, 5)
toile(W(-PX, H_PIECE, -DZ), X, Z, -Y, 3.5)
toile(W(-PX, H_PIECE, DZ), X, -Z, -Y, 3.5)
toile(W(PX, H_PIECE, -DZ), -X, Z, -Y, 3.5)
toile(W(PX, H_PIECE, DZ), -X, -Z, -Y, 3.5)
toile(W(PX, 0, DZ), -X, -Z, Y, 2)

-- ===== 7. Sons d'ambiance (joués par client/Lobby/AmbianceLobby) =====
sourceSon("SourceVent", W(-24, 11, DZ - 1), "VENT_1")
sourceSon("SourceVentSalon", W(-PX + 1, 10, 25), "VENT_2")

local n = 0
for _, d in lobby:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "Lobby manoir construit : " .. n .. " parts, " .. #lobby:GetDescendants() .. " instances"
