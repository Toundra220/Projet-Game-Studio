--!strict
--[[
	Rôle    : aspect plus doux des taches, côté joueur seulement (purement visuel, le serveur ne voit rien).
	          - Sol : bords fondus. Les morceaux sont rangés en anneaux selon leur distance au centre ; chaque
	            anneau est plus transparent et un peu plus bas que le précédent (pas de scintillement entre
	            morceaux qui se chevauchent : même aspect dans un anneau, hauteurs différentes entre anneaux).
	          - Mur : slime translucide et brillant, détails fins (reflets, éclats, gouttes, flaque) plus légers ;
	            le support rectangulaire « Corps » est caché à l'affichage (LocalTransparencyModifier).
	          Appliqué quand la tache reçoit le tag Nettoyable (début de partie, remise à zéro, streaming),
	          toujours depuis la position d'origine notée la première fois (pas de décalage qui s'additionne).
	          La tache pâlit ensuite avec Progression à partir de ces valeurs (Outils/EffetsNettoyage).
	          Chiffres : Shared/Taches/ReglagesTaches.ASPECT.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local ReglagesTaches = require(Partage:WaitForChild("Taches"):WaitForChild("ReglagesTaches"))
local DefinitionsOutils = require(Partage:WaitForChild("Outils"):WaitForChild("DefinitionsOutils"))

local A = ReglagesTaches.ASPECT
local TAG = DefinitionsOutils.Reglages.TAG_NETTOYABLE
local FINS = { "Reflet", "Eclat", "Goutte", "Flaque" } -- débuts de noms des détails du slime mural

local origines: { [BasePart]: CFrame } = {}

-- Anneau (0 = centre) d'un morceau situé à la distance relative r (0 au centre, 1 au bord)
local function anneau(r: number): number
	return math.clamp(math.floor(r * #A.SOL_TRANSPARENCES), 0, #A.SOL_TRANSPARENCES - 1)
end
do -- auto-vérification
	assert(anneau(0) == 0 and anneau(0.99) == #A.SOL_TRANSPARENCES - 1 and anneau(1.5) == #A.SOL_TRANSPARENCES - 1, "AspectTaches.anneau")
end

local function parties(tache: Model): { BasePart }
	local liste = {}
	for _, d in tache:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Corps" then -- Corps : support de la tache, laissé tel quel
			table.insert(liste, d)
		end
	end
	return liste
end

local function aspectSol(tache: Model)
	local liste = parties(tache)
	local centre = tache:GetBoundingBox().Position
	local rayon = 0.01
	for _, p in liste do
		local d = Vector3.new(p.Position.X - centre.X, 0, p.Position.Z - centre.Z).Magnitude
		rayon = math.max(rayon, d + math.max(p.Size.X, p.Size.Z) / 4)
	end
	for _, p in liste do
		origines[p] = origines[p] or p.CFrame
		local o = origines[p]
		local k = anneau(Vector3.new(o.Position.X - centre.X, 0, o.Position.Z - centre.Z).Magnitude / rayon)
		p.Transparency = A.SOL_TRANSPARENCES[k + 1]
		p.Reflectance = A.SOL_REFLECTANCE
		p.CFrame = o + Vector3.new(0, (#A.SOL_TRANSPARENCES - 1 - k) * A.SOL_MARCHE, 0)
	end
end

local function aspectMur(tache: Model)
	local corps = tache:FindFirstChild("Corps")
	if corps and corps:IsA("BasePart") then
		-- support rectangulaire, visible à travers le slime translucide : caché à l'affichage seulement
		-- (sa Transparency ne change pas, les tests de ligne de vue restent les mêmes)
		corps.LocalTransparencyModifier = 1
	end
	for _, p in parties(tache) do
		local fin = false
		for _, debut in FINS do
			if p.Name:sub(1, #debut) == debut then
				fin = true
			end
		end
		p.Transparency = if fin then A.MUR_TRANSPARENCE_FINE else A.MUR_TRANSPARENCE
		p.Reflectance = A.MUR_REFLECTANCE
	end
end

local function appliquer(tache: Instance)
	if not tache:IsA("Model") then
		return
	end
	local typeTache = tache:GetAttribute(ReglagesTaches.ATTRIBUT_TYPE)
	if typeTache == "Sol" then
		aspectSol(tache)
	elseif typeTache == "Mur" then
		aspectMur(tache)
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(appliquer)
for _, tache in CollectionService:GetTagged(TAG) do
	appliquer(tache)
end
