--[[
	Rôle    : retours visuels chez le joueur, liés au monstre (skill game-feel) :
	          - il te repère (RemoteEvent MonstreVuJoueur, envoyé par MonstreIA à l'entrée en alerte) :
	            secousse de caméra (système de « trauma », chiffres dans Shared/Reglages)
	          - il te poursuit : l'image se désature et rougit d'autant plus qu'il est proche
	          La prise par le monstre (screamer, écran noir) est gérée ailleurs (Screamer, Interface).
	          Rien d'autre que de l'affichage local : le serveur a déjà tout décidé
	          (MonstreIA : CibleId et Etat sur le monstre).
	          Effets dans la caméra (ColorCorrectionEffect) : visibles par ce joueur seulement.
	Origine : ÉCRIT PAR CLAUDE
	Auteur  : Romain Lesur
	Date    : 2026-11-24 (modifié : 2026-11-28 : secousse déclenchée par MonstreVuJoueur et réglages partagés ;
	          éclair et message de prise retirés)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Reglages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reglages"))

local PORTEE_TENSION = 45 -- en poursuite, la tension monte en dessous de cette distance
-- accessibilité : option « effets réduits » (Reglages.REDUIRE_EFFETS) = secousse très atténuée
-- (lu à chaque choc : le joueur peut cocher « réduire les animations » de Roblox en cours de partie)
local GuiService = game:GetService("GuiService")
local function facteurEffets(): number
	return if Reglages.REDUIRE_EFFETS or GuiService.ReducedMotionEnabled then Reglages.FACTEUR_EFFETS_REDUITS else 1
end
local ANGLE_SECOUSSE_MAX = math.rad(Reglages.TREMBLEMENT_ANGLE_MAX_DEG)

local joueur = Players.LocalPlayer
local monstre = workspace:WaitForChild("MonstreRodin")
local racineMonstre = monstre:WaitForChild("HumanoidRootPart")

-- Effet de couleur, placé dans la caméra (local à ce joueur)
local effet = Instance.new("ColorCorrectionEffect")
effet.Name = "TensionMonstre"
local function placerEffet()
	if workspace.CurrentCamera then
		effet.Parent = workspace.CurrentCamera
	end
end
placerEffet()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(placerEffet)

local trauma = 0
local tension = 0    -- 0..1 pendant une poursuite
local tempsSecousse = 0

local function ajouterTrauma(quantite)
	trauma = math.clamp(trauma + quantite * facteurEffets(), 0, 1) -- les chocs s'additionnent, sans dépasser 1
end

local function estMaCible()
	return monstre:GetAttribute("CibleId") == joueur.UserId
end

-- Il te repère : le serveur n'envoie cet événement qu'à la cible, une fois par poursuite
ReplicatedStorage:WaitForChild("Evenements"):WaitForChild("MonstreVuJoueur").OnClientEvent:Connect(function()
	ajouterTrauma(Reglages.DETECTION_TRAUMA)
end)

local BLANC = Color3.new(1, 1, 1)
local ROUGE = Color3.fromRGB(255, 90, 90)

-- Après la caméra par défaut : on ajoute la secousse à la position qu'elle vient de calculer
RunService:BindToRenderStep("RetourMonstre", Enum.RenderPriority.Camera.Value + 1, function(dt)
	-- tension : seulement si c'est moi qu'il poursuit
	local tensionVoulue = 0
	local etat = monstre:GetAttribute("Etat")
	local perso = joueur.Character
	local maRacine = perso and perso:FindFirstChild("HumanoidRootPart")
	if maRacine and (etat == "poursuite" or etat == "alerte") and estMaCible() then
		local distance = (maRacine.Position - racineMonstre.Position).Magnitude
		tensionVoulue = math.clamp(1 - distance / PORTEE_TENSION, 0.25, 1)
	end
	tension += (tensionVoulue - tension) * (1 - math.exp(-3 * dt))

	effet.TintColor = BLANC:Lerp(ROUGE, math.clamp(tension * 0.35, 0, 1))
	effet.Saturation = -0.45 * tension
	effet.Contrast = 0.1 * tension

	-- secousse : trauma², sinus mélangés (pas d'aléatoire qui grésille), décroît vers 0.
	-- Petits angles seulement (roulis réduit) : pas de nausée, et la caméra du joueur garde son
	-- contrôle car on ne tourne que l'image de cette frame (la caméra par défaut repart de sa propre valeur).
	if trauma > 0 then
		trauma = math.max(0, trauma - Reglages.TREMBLEMENT_DECROISSANCE * dt)
		tempsSecousse += dt * 30
		local force = trauma * trauma * ANGLE_SECOUSSE_MAX
		local camera = workspace.CurrentCamera
		if camera and force > 0 then
			camera.CFrame *= CFrame.Angles(
				force * math.sin(tempsSecousse * 1.7),
				force * math.sin(tempsSecousse * 2.3),
				force * 0.6 * math.sin(tempsSecousse * 1.1)
			)
		end
	end
end)
