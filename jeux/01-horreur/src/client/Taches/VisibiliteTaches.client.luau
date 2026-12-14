--!strict
--[[
	Rôle    : rend les taches repérables dans le manoir sombre, côté joueur seulement. Chaque tache encore
	          sale (tag Nettoyable, posé et retiré par le serveur) reçoit un halo coloré qui éclaire le sol
	          ou le mur autour d'elle et un contour discret (Highlight, caché par les murs).
	          Nettoyée (tag retiré) : halo et contour s'éteignent en fondu ; remise à zéro (tag revenu) : ils
	          reviennent. Couleurs et forces : Shared/Taches/ReglagesTaches.VISIBILITE.
	          Aide (Normal, Difficile) : quand le serveur pose workspace.PositionDerniereTache, flèche dorée
	          vers la dernière tache (Interface/FlecheGuide) ; elle disparaît quand l'attribut est retiré.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-12-14 (modifié : 2026-12-14, flèche d'aide vers la dernière tache)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Partage = ReplicatedStorage:WaitForChild("Shared")
local ReglagesTaches = require(Partage:WaitForChild("Taches"):WaitForChild("ReglagesTaches"))
local DefinitionsOutils = require(Partage:WaitForChild("Outils"):WaitForChild("DefinitionsOutils"))

local TAG = DefinitionsOutils.Reglages.TAG_NETTOYABLE
local FONDU = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local reperes: { [Instance]: { lumiere: PointLight, contour: Highlight } } = {}

local function ajouter(tache: Instance)
	if reperes[tache] or not tache:IsA("Model") then
		return
	end
	local style = ReglagesTaches.VISIBILITE[tache:GetAttribute(ReglagesTaches.ATTRIBUT_TYPE) :: any]
	local support = tache.PrimaryPart or tache:FindFirstChildWhichIsA("BasePart", true)
	if not (style and support) then
		return
	end
	local lumiere = Instance.new("PointLight")
	lumiere.Name = "HaloVisible"
	lumiere.Color = style.couleur
	lumiere.Brightness = style.lumiere
	lumiere.Range = style.portee
	lumiere.Shadows = false
	lumiere.Parent = support

	local contour = Instance.new("Highlight")
	contour.Name = "ContourVisible"
	contour.DepthMode = Enum.HighlightDepthMode.Occluded -- pas à travers les murs
	contour.FillTransparency = 1
	contour.OutlineColor = style.couleur
	contour.OutlineTransparency = style.contour
	contour.Adornee = tache
	contour.Parent = tache

	reperes[tache] = { lumiere = lumiere, contour = contour }
end

local function retirer(tache: Instance)
	local r = reperes[tache]
	if not r then
		return
	end
	reperes[tache] = nil
	TweenService:Create(r.lumiere, FONDU, { Brightness = 0 }):Play()
	TweenService:Create(r.contour, FONDU, { OutlineTransparency = 1 }):Play()
	task.delay(FONDU.Time, function()
		r.lumiere:Destroy()
		r.contour:Destroy()
	end)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(ajouter)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(retirer)
for _, tache in CollectionService:GetTagged(TAG) do
	ajouter(tache)
end

-- ===== Aide : flèche vers la dernière tache, décidée par le serveur (Taches/AideDerniereTache) =====
local Players = game:GetService("Players")
local FlecheGuide = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("FlecheGuide") :: ModuleScript) :: any
local Notification = require(script.Parent.Parent:WaitForChild("Outils"):WaitForChild("Notification") :: ModuleScript) :: any
local joueur = Players.LocalPlayer
local aideAffichee = false

local function derniereTache(): Vector3?
	local p = workspace:GetAttribute("PositionDerniereTache")
	return if typeof(p) == "Vector3" then p else nil
end
local function surAide()
	local active = derniereTache() ~= nil and joueur:GetAttribute("EnJeu") == true
	if active and not aideAffichee then
		aideAffichee = true
		FlecheGuide.viser(derniereTache, "Dernière tache")
		Notification.afficher("Il reste une tache : suis la flèche.", 4)
	elseif not active and aideAffichee then
		aideAffichee = false
		if joueur:GetAttribute("Cle") ~= true then -- ne pas couper la flèche de la porte (EffetCle)
			FlecheGuide.viser(nil)
		end
	end
end
workspace:GetAttributeChangedSignal("PositionDerniereTache"):Connect(surAide)
joueur:GetAttributeChangedSignal("EnJeu"):Connect(surAide)
surAide()
