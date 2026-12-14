--[[
	Rôle    : outil d'atelier (jamais requis par le jeu, hors arbre Rojo) : construit Workspace.Lobby,
	          la cour devant la façade sud : sol pavé, grilles, lanternes, brume, SpawnLobby et trois
	          zones d'attente (Zones/Zone1..3, panneau BillboardGui écrit par LobbyZones.server).
	          Relancer remplace Workspace.Lobby (relancer ensuite ConstruireTableaux). Désactive l'apparition à la connexion du
	          Workspace.SpawnLocation du hall (il reste le point de retour après une prise).
	          Usage : coller dans la barre de commande en mode Edit, puis enregistrer la place.
	          REMPLACÉ le 2026-12-14 par ConstruireLobbyManoir (lobby en petit manoir fermé, qui reprend Zones,
	          Tableaux et SpawnLobby) : ne plus relancer, sauf pour revenir à la cour (copie dans ServerStorage.Lobby_Ancien).
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-10
]]

local CENTRE_X = 199.5
local Z_FACADE, Z_FOND, DEMI_LARGEUR = 225, 315, 50
local OR_TERNI = Color3.fromRGB(176, 140, 72)
local FER = Color3.fromRGB(22, 22, 26)

local ancien = workspace:FindFirstChild("Lobby")
if ancien then
	ancien:Destroy()
end
local lobby = Instance.new("Folder")
lobby.Name = "Lobby"

local function dossier(nom)
	local d = Instance.new("Folder")
	d.Name = nom
	d.Parent = lobby
	return d
end

local function piece(parent, nom, taille, cframe, couleur, matiere)
	local p = Instance.new("Part")
	p.Name = nom
	p.Anchored = true
	p.Size = taille
	p.CFrame = cframe
	p.Color = couleur
	p.Material = matiere or Enum.Material.Metal
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local profondeur = Z_FOND - Z_FACADE
local milieuZ = (Z_FOND + Z_FACADE) / 2

piece(lobby, "Sol", Vector3.new(DEMI_LARGEUR * 2, 0.4, profondeur), CFrame.new(CENTRE_X, 0.1, milieuZ),
	Color3.fromRGB(46, 44, 46), Enum.Material.Cobblestone)

-- Grilles sur trois côtés (le manoir ferme le quatrième), doublées d'un mur invisible
local grilles = dossier("Grilles")
local function grille(debut, fin)
	local axe = fin - debut
	local longueur = axe.Magnitude
	local milieu = debut + axe / 2
	local sens = CFrame.lookAt(milieu, fin)
	for _, y in { 1.5, 7 } do
		piece(grilles, "Traverse", Vector3.new(0.25, 0.25, longueur), sens + Vector3.yAxis * y, FER)
	end
	for i = 0, math.floor(longueur / 2.5) do
		local pos = debut + axe.Unit * (i * 2.5)
		piece(grilles, "Barreau", Vector3.new(0.22, 8.4, 0.22), CFrame.new(pos + Vector3.yAxis * 4.4), FER)
		piece(grilles, "Pointe", Vector3.new(0.4, 0.4, 0.4), CFrame.new(pos + Vector3.yAxis * 8.7) * CFrame.Angles(math.rad(45), 0, math.rad(45)), OR_TERNI)
	end
	local mur = piece(grilles, "MurInvisible", Vector3.new(1, 40, longueur), sens + Vector3.yAxis * 20, FER)
	mur.Transparency = 1
end
local gauche, droite = CENTRE_X - DEMI_LARGEUR, CENTRE_X + DEMI_LARGEUR
grille(Vector3.new(gauche, 0.3, Z_FACADE), Vector3.new(gauche, 0.3, Z_FOND))
grille(Vector3.new(droite, 0.3, Z_FACADE), Vector3.new(droite, 0.3, Z_FOND))
grille(Vector3.new(gauche, 0.3, Z_FOND), Vector3.new(droite, 0.3, Z_FOND))

local lanternes = dossier("Lanternes")
for _, x in { gauche + 5, droite - 5 } do
	for _, z in { Z_FACADE + 8, milieuZ, Z_FOND - 8 } do
		piece(lanternes, "Mat", Vector3.new(0.5, 9, 0.5), CFrame.new(x, 4.8, z), FER)
		piece(lanternes, "Chapeau", Vector3.new(1.8, 0.4, 1.8), CFrame.new(x, 11, z), FER)
		local feu = piece(lanternes, "Flamme", Vector3.new(1.1, 1.5, 1.1), CFrame.new(x, 10, z),
			Color3.fromRGB(255, 170, 80), Enum.Material.Neon)
		local lumiere = Instance.new("PointLight")
		lumiere.Color = Color3.fromRGB(255, 170, 90)
		lumiere.Range = 28
		lumiere.Brightness = 1.6
		lumiere.Parent = feu
	end
end

local brume = piece(lobby, "Brume", Vector3.new(DEMI_LARGEUR * 2 - 10, 1, profondeur - 10), CFrame.new(CENTRE_X, 1, milieuZ), FER)
brume.Transparency = 1
brume.CanCollide = false
brume.CanQuery = false
brume.CanTouch = false
local fumee = Instance.new("ParticleEmitter")
fumee.Texture = "rbxasset://textures/particles/smoke_main.dds"
fumee.Color = ColorSequence.new(Color3.fromRGB(150, 160, 175))
fumee.Size = NumberSequence.new(10)
fumee.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.4, 0.9),
	NumberSequenceKeypoint.new(1, 1),
})
fumee.Lifetime = NumberRange.new(10, 14)
fumee.Rate = 9
fumee.Speed = NumberRange.new(0.2, 0.8)
fumee.SpreadAngle = Vector2.new(80, 80)
fumee.RotSpeed = NumberRange.new(-8, 8)
fumee.LightInfluence = 1
fumee.Parent = brume

local apparition = Instance.new("SpawnLocation")
apparition.Name = "SpawnLobby"
apparition.Anchored = true
apparition.Neutral = true
apparition.Duration = 0
apparition.Size = Vector3.new(14, 0.2, 8)
apparition.CFrame = CFrame.new(CENTRE_X, 0.35, Z_FOND - 12) -- face au manoir (-Z)
apparition.Transparency = 1
apparition.CanCollide = false
for _, d in apparition:GetChildren() do
	d:Destroy()
end
apparition.Parent = lobby

local zones = dossier("Zones")
for i, x in { CENTRE_X - 24, CENTRE_X, CENTRE_X + 24 } do
	local zone = Instance.new("Model")
	zone.Name = "Zone" .. i
	local function disque(nom, rayon, y, couleur, matiere)
		local d = piece(zone, nom, Vector3.new(0.2, rayon * 2, rayon * 2), CFrame.new(x, y, 262) * CFrame.Angles(0, 0, math.rad(90)), couleur, matiere)
		d.Shape = Enum.PartType.Cylinder
		d.CanCollide = false
		return d
	end
	local anneau = disque("Anneau", 8, 0.36, OR_TERNI, Enum.Material.Neon)
	disque("Centre", 7.4, 0.4, Color3.fromRGB(40, 14, 20), Enum.Material.SmoothPlastic)
	zone.PrimaryPart = anneau
	local lueur = Instance.new("PointLight")
	lueur.Color = OR_TERNI
	lueur.Range = 14
	lueur.Parent = anneau

	local support = piece(zone, "Support", Vector3.new(1, 1, 1), CFrame.new(x, 10, 262), FER)
	support.Transparency = 1
	support.CanCollide = false
	support.CanQuery = false
	local panneau = Instance.new("BillboardGui")
	panneau.Name = "Panneau"
	panneau.Size = UDim2.fromScale(9, 4.8) -- en studs : rapetisse avec la distance
	panneau.MaxDistance = 130
	panneau.LightInfluence = 0
	panneau.Parent = support
	local cadre = Instance.new("Frame")
	cadre.Name = "Cadre"
	cadre.Size = UDim2.fromScale(1, 1)
	cadre.BackgroundColor3 = Color3.fromRGB(28, 19, 13)
	cadre.BackgroundTransparency = 0.15
	cadre.Parent = panneau
	local coins = Instance.new("UICorner")
	coins.CornerRadius = UDim.new(0.15, 0)
	coins.Parent = cadre
	local filet = Instance.new("UIStroke")
	filet.Color = OR_TERNI
	filet.Thickness = 2
	filet.Parent = cadre
	local function ligne(nom, y, h, couleur, texte)
		local t = Instance.new("TextLabel")
		t.Name = nom
		t.Position = UDim2.fromScale(0.05, y)
		t.Size = UDim2.fromScale(0.9, h)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.Garamond
		t.TextColor3 = couleur
		t.TextScaled = true
		t.Text = texte
		t.Parent = cadre
	end
	ligne("Chef", 0.04, 0.26, OR_TERNI, "")
	ligne("Joueurs", 0.31, 0.39, Color3.fromRGB(236, 224, 198), "0 / 4 joueurs")
	ligne("Etat", 0.72, 0.24, OR_TERNI, "Entre dans le cercle")
	zone.Parent = zones
end

lobby.Parent = workspace

local hall = workspace:FindFirstChild("SpawnLocation")
if hall and hall:IsA("SpawnLocation") then
	hall.Enabled = false
end
return "Lobby construit : " .. #lobby:GetDescendants() .. " instances"
