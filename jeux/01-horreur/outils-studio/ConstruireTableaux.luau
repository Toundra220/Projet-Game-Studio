--[[
	Rôle    : outil d'atelier (jamais requis par le jeu, hors arbre Rojo) : pose dans Workspace.Lobby les
	          trois tableaux des meilleurs temps (Tableaux/Facile, Normal, Difficile), devant la façade.
	          Les lignes sont remplies en jeu par Server/Classement.server.
	          Relancer remplace seulement Workspace.Lobby.Tableaux. À relancer après ConstruireLobby.
	          Usage : coller dans la barre de commande en mode Edit, puis enregistrer la place.
	          REMPLACÉ le 2026-12-14 par ConstruireLobbyManoir (lobby en petit manoir fermé, qui reprend Zones,
	          Tableaux et SpawnLobby) : ne plus relancer, sauf pour revenir à la cour (copie dans ServerStorage.Lobby_Ancien).
Origine : ÉCRIT PAR CLAUDE
Auteur  : Romain Lesur
Date    : 2026-12-10
]]

local CENTRE_X, Z = 199.5, 231
local LARGEUR, HAUTEUR = 17, 24 -- studs
local PARCHEMIN = "rbxassetid://116255989212081" -- ElementsInterface.IMAGES.panneauHaut
local OR_TERNI = Color3.fromRGB(176, 140, 72)
local ENCRE = Color3.fromRGB(48, 30, 22)
local BORDEAUX = Color3.fromRGB(92, 22, 28)
local BOIS = Color3.fromRGB(38, 24, 16)
local LIGNES = 10

local lobby = assert(workspace:FindFirstChild("Lobby"), "Workspace.Lobby introuvable : lancer ConstruireLobby d'abord")
local ancien = lobby:FindFirstChild("Tableaux")
if ancien then
	ancien:Destroy()
end
local tableaux = Instance.new("Folder")
tableaux.Name = "Tableaux"

local function piece(parent, nom, taille, position, couleur, matiere)
	local p = Instance.new("Part")
	p.Name = nom
	p.Anchored = true
	p.Size = taille
	p.Position = position
	p.Color = couleur
	p.Material = matiere
	p.Parent = parent
	return p
end

local function texte(parent, nom, x, y, l, h, couleur, contenu, alignement)
	local t = Instance.new("TextLabel")
	t.Name = nom
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(l, h)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Garamond
	t.TextColor3 = couleur
	t.TextScaled = true
	t.TextXAlignment = alignement or Enum.TextXAlignment.Center
	t.Text = contenu
	t.Parent = parent
	return t
end

for i, mode in { "Facile", "Normal", "Difficile" } do
	local x = CENTRE_X + (i - 2) * 30
	local modele = Instance.new("Model")
	modele.Name = mode

	local planche = piece(modele, "Planche", Vector3.new(LARGEUR, HAUTEUR, 0.6), Vector3.new(x, HAUTEUR / 2 + 2, Z), BOIS, Enum.Material.WoodPlanks)
	for _, cote in { -1, 1 } do
		piece(modele, "Montant", Vector3.new(0.8, HAUTEUR + 4, 0.9), Vector3.new(x + cote * (LARGEUR / 2 + 0.4), HAUTEUR / 2 + 2, Z), BOIS, Enum.Material.Wood)
		piece(modele, "Pommeau", Vector3.new(1.2, 1.2, 1.2), Vector3.new(x + cote * (LARGEUR / 2 + 0.4), HAUTEUR + 4.6, Z), OR_TERNI, Enum.Material.Metal)
	end
	modele.PrimaryPart = planche

	local face = Instance.new("SurfaceGui")
	face.Name = "Face"
	face.Face = Enum.NormalId.Back -- côté +Z : vers la cour
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.PixelsPerStud = 40
	face.LightInfluence = 0.25
	face.Parent = planche

	local feuille = Instance.new("ImageLabel")
	feuille.Name = "Feuille"
	feuille.Size = UDim2.fromScale(1, 1)
	feuille.BackgroundTransparency = 1
	feuille.Image = PARCHEMIN
	feuille.Parent = face

	texte(feuille, "Titre", 0.15, 0.075, 0.7, 0.08, BORDEAUX, mode)
	texte(feuille, "SousTitre", 0.15, 0.155, 0.7, 0.035, ENCRE, "Meilleurs temps")
	for rang = 1, LIGNES do
		local ligne = Instance.new("Frame")
		ligne.Name = "Ligne" .. rang
		ligne.Position = UDim2.fromScale(0.13, 0.21 + (rang - 1) * 0.067)
		ligne.Size = UDim2.fromScale(0.74, 0.058)
		ligne.BackgroundTransparency = 1
		ligne.Visible = false
		ligne.Parent = feuille
		texte(ligne, "Rang", 0, 0.1, 0.09, 0.8, BORDEAUX, tostring(rang), Enum.TextXAlignment.Left)
		texte(ligne, "Nom", 0.1, 0.12, 0.47, 0.76, ENCRE, "", Enum.TextXAlignment.Left)
		local photo = Instance.new("ImageLabel")
		photo.Name = "Photo"
		photo.AnchorPoint = Vector2.new(0.5, 0.5)
		photo.Position = UDim2.fromScale(0.64, 0.5)
		photo.Size = UDim2.fromScale(1, 1)
		photo.SizeConstraint = Enum.SizeConstraint.RelativeYY
		photo.BackgroundColor3 = BOIS
		photo.Parent = ligne
		local rond = Instance.new("UICorner")
		rond.CornerRadius = UDim.new(0.5, 0)
		rond.Parent = photo
		local filet = Instance.new("UIStroke")
		filet.Color = OR_TERNI
		filet.Thickness = 2
		filet.Parent = photo
		texte(ligne, "Temps", 0.71, 0.12, 0.29, 0.76, ENCRE, "", Enum.TextXAlignment.Right)
	end
	texte(feuille, "Vide", 0.18, 0.45, 0.64, 0.05, ENCRE, "Personne n'est encore sorti.")
	texte(feuille, "Note", 0.18, 0.885, 0.64, 0.025, BORDEAUX, "")
	modele.Parent = tableaux
end

tableaux.Parent = lobby
return "Tableaux construits : " .. #tableaux:GetDescendants() .. " instances"
