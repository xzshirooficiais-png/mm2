if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")

local localPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local camera = workspace.CurrentCamera

local CONFIG = {
	TargetWalkSpeed = 17,
	GunAuraRadius = 7, -- 7-stud tight radius

	-- Prediction Engine (8 MM2 Methods: IMM | Kalman | Parabolic | Strafe | Pursuit | Angular | Corner | Adaptive)
	PredictionMode = "IMM", -- active method: "IMM", "Kalman", "Parabolic", "Strafe", "Pursuit", "Angular", "Corner", "Adaptive"
	PredictionCycleKey = Enum.KeyCode.P, -- live hotkey to cycle through the 8 prediction methods
	PredPingScale = 0.96, -- calibrated RTT scale for MM2 hitscan remotes
	PredInterpDelay = 0.048, -- base Roblox replication/interpolation buffer (s)
	PredJitterScale = 0.45, -- adaptive buffer expansion on ping spikes
	PredMinLead = 0.035, -- minimum lead time (s)
	PredMaxLead = 0.65, -- maximum lead time (s)
	PredMaxSpeed = 26, -- horizontal speed cap (studs/s)
	PredStrafeWindow = 0.44, -- sliding history window (s) for A/D reversal & harmonic analysis
	PredImmEvalHorizon = 0.12, -- lookback validation horizon (s) for IMM Bayesian model weights
	PredAngleSmart = true, -- auto-adjust lead, IMM prior & aim part based on shooter-murderer angle
	AutoShootMinConfidence = 0.42, -- minimum stability confidence [0..1] for AutoShoot
	EquipSyncDelay = 0.10, -- wait after equipping from backpack so server/handle pose syncs
	EquipLeadExtra = 0.0, -- solveFinalAim runs AFTER equip wait, so zero stale extra needed
	ShowPredictionDot = true,
	ShowPredOnlyWithGun = false,

	-- Unmissable Collinear Sync (eliminates sideways crossing error on CreateBeam/Shoot)
	UnmissableSync = true, -- toggleable anytime with UnmissableSyncKey
	UnmissableSyncKey = Enum.KeyCode.U,
	UnmissableSyncDist = 9.5, -- safe collinear standoff distance (studs)
	UnmissableSyncWait = 0.072, -- server CFrame sync wait (s)

	-- Shot Tracer Line
	ShowShotLine = true,
	ShotLineDuration = 0.70, -- seconds to fade out
	ShotLineRadius = 0.06, -- cylinder radius (studs)
	ShotLineColor = Color3.fromRGB(0, 235, 255),
	ShotWallbangColor = Color3.fromRGB(175, 110, 255),

	-- Murderer Throw Dodge Lines (appear only when Murderer throws Knife)
	ShowKnifeAimLine = false, -- keep off so lines appear only on actual throws
	ShowThrownKnifeLine = true, -- full trajectory line from throw origin to target/wall
	KnifeLineRange = 160,
	DangerProximity = 6.0, -- studs from throw line to trigger bright danger state

	-- Gun Wallbang (Shoot Through Walls)
	Wallbang = true, -- toggleable anytime with WallbangToggleKey
	WallbangAutoShoot = true, -- allow AutoShoot to wallbang when Wallbang is ON
	WallbangBlinkPeek = true, -- safe corner/standoff peek sync for CreateBeam remotes
	WallbangOriginPush = true, -- wall-exit origin spoofing for Shoot remotes
	WallbangStandOffMin = 11, -- minimum safe standoff from Murderer on blink peek
	WallbangStandOffMax = 19, -- maximum standoff ring radius on blink peek
	WallbangPeekWait = 0.074, -- base replication sync time (s) for blink peek
	WallbangToggleKey = Enum.KeyCode.V,

	-- Local Knife Wallbang (your thrown knives pierce walls until hitting a player)
	KnifeWallbang = true, -- toggleable anytime with KnifeWallbangToggleKey
	KnifeWallbangPeek = true, -- brief safe peek confirm when target is behind a wall
	KnifeWallbangToggleKey = Enum.KeyCode.B,
	KnifeMaxRange = 180, -- max studs thrown knife flies before expiring
	KnifeHitRadius = 3.0, -- hitbox sweep radius around flying knife / throw ray
	KnifePeekDist = 5.0, -- clear standoff distance from target on wall-hit confirm
	KnifePeekWait = 0.065, -- replication sync time (s) for knife hit confirm
	KnifeFlightSpeed = 95, -- fallback speed (studs/s) when continuing past a wall

	-- FPS Booster (reduces heavy effects without changing map look)
	FPSBooster = true,
	DisableShadows = true,

	-- Gun Reload & Controls
	ReloadTime = 2.85, -- fallback MM2 gun reload time (s)
	ShootKey = Enum.KeyCode.Q,
	AutoShootToggleKey = Enum.KeyCode.T,
	AutoShoot = false, -- off on launch

	-- Highlight & Role Colors
	HighlightFillTransparency = 0.85,
	HighlightOutlineTransparency = 0.50,
	HeroColor = Color3.fromRGB(185, 95, 255),
	PredReadyColor = Color3.fromRGB(0, 230, 170),
	PredWallbangColor = Color3.fromRGB(165, 110, 255),
	PredBlockedColor = Color3.fromRGB(255, 170, 40),
	KnifeTrailColor = Color3.fromRGB(255, 130, 50),
	KnifeWarnColor = Color3.fromRGB(255, 45, 45),
	KnifeDangerColor = Color3.fromRGB(255, 240, 80),
	LocalKnifePierceColor = Color3.fromRGB(0, 235, 255),

	-- Shell Styling (Exact Match to First Script + Matched-Transparency Icons)
	GuiName = "ArethusaQuickShootGui",
	DefaultSize = 120,
	IdleFillColor = Color3.fromRGB(0, 0, 0),
	IdleFillTransparency = 0.54,
	IdleSpacerColor = Color3.fromRGB(255, 255, 255),
	IdleSpacerTransparency = 0.79,
	IdleOuterColor = Color3.fromRGB(0, 0, 0),
	IdleOuterTransparency = 0.50,
	PressFillColor = Color3.fromRGB(255, 255, 255),
	PressFillTransparency = 0.78,
	PressSpacerTransparency = 1,
	PressOuterColor = Color3.fromRGB(0, 0, 0),
	PressOuterTransparency = 0.80,
	CrosshairColor = Color3.fromRGB(255, 255, 255),
	CrosshairTransparency = 0.54,
	CrosshairCooldownTransparency = 0.80,
	GunGrabActiveColor = Color3.fromRGB(255, 215, 0),
}

-- Clean stale world visuals & legacy player boxes on re-execute
for _, name in ipairs({
	"GunAuraLayingCylinder",
	"ArethusaPredDot",
	"ArethusaPredOrigin",
	"ArethusaKnifeAimStart",
	"ArethusaKnifeAimEnd",
}) do
	local old = workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
for _, inst in ipairs(workspace:GetChildren()) do
	if string.sub(inst.Name, 1, 14) == "ArethusaThrown"
		or string.sub(inst.Name, 1, 12) == "ArethusaShot"
		or string.sub(inst.Name, 1, 18) == "ArethusaLocalKnife"
	then
		inst:Destroy()
	end
end
for _, p in ipairs(Players:GetPlayers()) do
	if p.Character then
		local oldBox = p.Character:FindFirstChild("ArethusaBox")
		if oldBox then
			oldBox:Destroy()
		end
	end
end

local function notify(title, text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = title or "Arethusa",
			Text = text or "",
			Duration = 3,
		})
	end)
end

-- Pre-allocated constants & scratch tables to avoid per-frame GC allocations
local VEC_DOWN_10 = Vector3.new(0, -10, 0)
local VEC_DOWN_14 = Vector3.new(0, -14, 0)
local VEC_DOWN_25 = Vector3.new(0, -25, 0)
local VEC_DOWN_50 = Vector3.new(0, -50, 0)
local originsScratch = {}

local scriptActive = true
local activeCylinder = nil
local activeGunDrop = nil
local activeGunVisuals = { hl = nil, bbg = nil, tl = nil, lastDist = -1 }
local gunGrabActive = false
local connections = {}
local playerConns = {}
local cooldownEnd = 0
local cooldownTotal = CONFIG.ReloadTime
local filterDirty = true
local shotAdornmentParent = nil

local localState = {
	char = nil,
	hrp = nil,
	hum = nil,
	head = nil,
	rightHand = nil,
	gun = nil,
	gunHandle = nil,
	hasGun = false,
	hasKnife = false,
	dirty = true,
}

local function makeBeamAnchor(name, attName)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.1, 0.1, 0.1)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = workspace
	local att = Instance.new("Attachment")
	if attName then
		att.Name = attName
	end
	att.Parent = p
	return p, att
end

-- ============================================================================
-- 1. LOCAL STATE CACHE + EVENT-DRIVEN WALKSPEED (17)
-- ============================================================================
local function refreshLocalState()
	localState.dirty = false
	local char = localPlayer.Character
	localState.char = char
	localState.hrp = char and char:FindFirstChild("HumanoidRootPart")
	localState.hum = char and char:FindFirstChildOfClass("Humanoid")
	localState.head = char and char:FindFirstChild("Head")
	localState.rightHand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))

	local bp = localPlayer:FindFirstChildOfClass("Backpack")
	local charGun = char and char:FindFirstChild("Gun")
	local bpGun = bp and bp:FindFirstChild("Gun")
	localState.gun = charGun or bpGun
	localState.gunHandle = charGun and charGun:FindFirstChild("Handle")
	localState.hasGun = (charGun ~= nil) or (bpGun ~= nil)
	localState.hasKnife = ((char and char:FindFirstChild("Knife")) ~= nil) or ((bp and bp:FindFirstChild("Knife")) ~= nil)
end

local function ensureLocalState()
	if localState.dirty or localState.char ~= localPlayer.Character then
		refreshLocalState()
	end
	return localState
end

local function enforceSpeed(char)
	filterDirty = true
	localState.dirty = true
	local hum = char:WaitForChild("Humanoid", 5)
	if hum then
		hum.WalkSpeed = CONFIG.TargetWalkSpeed
		hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if hum.WalkSpeed ~= CONFIG.TargetWalkSpeed then
				hum.WalkSpeed = CONFIG.TargetWalkSpeed
			end
		end)
	end
end

local function hookLocalContainer(container)
	if not container then return end
	table.insert(connections, container.ChildAdded:Connect(function(c)
		if c:IsA("Tool") or c.Name == "HumanoidRootPart" or c.Name == "Head" then
			localState.dirty = true
		end
	end))
	table.insert(connections, container.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") then
			localState.dirty = true
		end
	end))
end

if localPlayer.Character then
	hookLocalContainer(localPlayer.Character)
	task.spawn(enforceSpeed, localPlayer.Character)
end
hookLocalContainer(localPlayer:FindFirstChildOfClass("Backpack"))
table.insert(connections, localPlayer.ChildAdded:Connect(function(c)
	if c:IsA("Backpack") then
		hookLocalContainer(c)
		localState.dirty = true
	end
end))
table.insert(connections, localPlayer.CharacterAdded:Connect(function(char)
	cooldownEnd = 0
	gunGrabActive = false
	filterDirty = true
	localState.dirty = true
	hookLocalContainer(char)
	task.spawn(enforceSpeed, char)
end))

-- ============================================================================
-- 2. MM2 ROLE DETECTION (MURDERER / SHERIFF / HERO)
-- ============================================================================
local playerData = {}
local roundSheriffName = nil
local cachedMurd = nil
local rolesDirty = true

local function isAlive(p)
	local pdata = playerData[p.Name]
	if pdata and pdata.Dead then
		return false
	end
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function hasTool(p, toolName)
	local bp = p:FindFirstChildOfClass("Backpack")
	if bp and bp:FindFirstChild(toolName) then
		return true
	end
	if p.Character and p.Character:FindFirstChild(toolName) then
		return true
	end
	return false
end

local function isMurdererPlayer(p)
	if not p or not p.Parent or not isAlive(p) then
		return false
	end
	local pdata = playerData[p.Name]
	local role = pdata and pdata.Role
	return hasTool(p, "Knife") or role == "Murderer"
end

local function refreshRoles()
	local murd, sher, hero = nil, nil, nil

	for _, p in ipairs(Players:GetPlayers()) do
		if isAlive(p) then
			local pdata = playerData[p.Name]
			local role = pdata and pdata.Role

			if not murd and (hasTool(p, "Knife") or role == "Murderer") then
				murd = p
			end

			if role == "Hero" then
				hero = p
			elseif role == "Sheriff" then
				sher = p
			elseif hasTool(p, "Gun") then
				if roundSheriffName and roundSheriffName ~= p.Name then
					hero = p
				else
					sher = p
				end
			end
		end
	end

	cachedMurd = murd
	return murd, sher, hero
end

local function findMurderer()
	if isMurdererPlayer(cachedMurd) then
		return cachedMurd
	end
	local murd = refreshRoles()
	return murd
end

local function localHasGun()
	return ensureLocalState().hasGun
end

local function localHasKnife()
	return ensureLocalState().hasKnife
end

-- ============================================================================
-- 3. 8 MM2 PREDICTION METHODS + ANGLE-AWARE SOLVER + FIXED JUMP OFFSET & LOS
-- ============================================================================
local Pred = {
	AIM_PART_PRIORITY = {
		"UpperTorso",
		"HumanoidRootPart",
		"Torso",
		"Head",
		"LowerTorso",
	},
	AIM_PART_PRIORITY_AIR = {
		"HumanoidRootPart",
		"UpperTorso",
		"Torso",
		"LowerTorso",
		"Head",
	},
	AIM_PART_PRIORITY_HIGH_ELEV = {
		"Head",
		"UpperTorso",
		"HumanoidRootPart",
		"Torso",
		"LowerTorso",
	},
	MODES = {
		"IMM",
		"Kalman",
		"Parabolic",
		"Strafe",
		"Pursuit",
		"Angular",
		"Corner",
		"Adaptive",
	},
	MODE_SET = {
		IMM = true,
		Kalman = true,
		Parabolic = true,
		Strafe = true,
		Pursuit = true,
		Angular = true,
		Corner = true,
		Adaptive = true,
	},
	IMM_NAMES = { "Parabolic", "Kalman", "Strafe", "Pursuit", "Angular", "Corner", "Adaptive" },
}

local tracker = {
	player = nil,
	char = nil,
	hrp = nil,
	hum = nil,
	lastPos = nil,
	lastSnapshotPos = nil,
	lastSnapshotTime = 0,
	smoothPing = 0.09,
	pingJitter = 0,
	standingOffset = 3.0,
	walkCap = 17.5,
	isAirborne = false,
	isClimbingOrSwim = false,
	isStopped = false,
	predPos = nil,
	aimPos = nil,
	aimPart = "UpperTorso",
	sourcePart = nil,
	hasLOS = false,
	innocentBlocked = false,
	wallbangReady = false,
	leadTime = 0.12,
	effectiveLead = 0.12,
	predConfidence = 1.0,
	activeMode = "IMM",
	frameCount = 0,
	settledFrames = 0,

	angle = {
		distXZ = 25,
		dist3D = 25,
		elevDeg = 0,
		crossing = 0,
		closing = 0,
		facingMe = 0,
		angularRate = 0,
		leadScale = 1.0,
		tag = "STD",
	},

	kalman = {
		posXZ = Vector3.zero,
		velXZ = Vector3.zero,
		accXZ = Vector3.zero,
		velY = 0,
		p00 = 1.0,
		p01 = 0.0,
		p02 = 0.0,
		p11 = 60.0,
		p12 = 0.0,
		p22 = 90.0,
		innovNorm = 0,
	},

	parabolic = {
		velXZ = Vector3.zero,
		velY = 0,
	},

	strafe = {
		ring = {},
		oscScore = 0,
	},

	pursuit = {
		chasePlayer = nil,
		chaseHRP = nil,
		chaseAlign = 0,
		chaseVelXZ = Vector3.zero,
	},

	angular = {
		omega = 0,
		omegaDot = 0,
		vRad = 0,
		lastShooterPos = nil,
	},

	corner = {
		lastDirXZ = Vector3.zero,
		yawRate = 0,
		speed = 0,
	},

	adaptive = {
		velXZ = Vector3.zero,
		accXZ = Vector3.zero,
		reversalDamp = 1.0,
	},

	imm = {
		mu = { 0.20, 0.20, 0.14, 0.12, 0.14, 0.08, 0.12 },
		forecasts = {},
		dominant = "Parabolic",
	},
}

local predVisuals = {
	origin = nil,
	dot = nil,
	hl = nil,
	bbg = nil,
	label = nil,
	beam = nil,
	lastColor = nil,
	lastText = "",
}

local mapParams = RaycastParams.new()
mapParams.FilterType = Enum.RaycastFilterType.Exclude
mapParams.RespectCanCollide = true

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.RespectCanCollide = true

local innocentParams = RaycastParams.new()
innocentParams.FilterType = Enum.RaycastFilterType.Include
innocentParams.RespectCanCollide = false

local targetsParams = RaycastParams.new()
targetsParams.FilterType = Enum.RaycastFilterType.Include
targetsParams.RespectCanCollide = false

local targetsOverlapParams = OverlapParams and OverlapParams.new() or nil
if targetsOverlapParams then
	targetsOverlapParams.FilterType = Enum.RaycastFilterType.Include
end

local function refreshWorldFilters()
	local mapFilter = {}
	local losFilter = {}
	local innocentFilter = {}
	local targetFilter = {}

	for _, inst in ipairs({activeGunDrop, activeCylinder, predVisuals.dot, predVisuals.origin}) do
		if inst then
			table.insert(mapFilter, inst)
			table.insert(losFilter, inst)
		end
	end

	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		if c then
			table.insert(mapFilter, c)
			if p ~= localPlayer and isAlive(p) then
				table.insert(targetFilter, c)
			end
			if p == localPlayer or c == tracker.char or not isAlive(p) then
				table.insert(losFilter, c)
			else
				table.insert(innocentFilter, c)
			end
		end
	end

	mapParams.FilterDescendantsInstances = mapFilter
	losParams.FilterDescendantsInstances = losFilter
	innocentParams.FilterDescendantsInstances = innocentFilter
	targetsParams.FilterDescendantsInstances = targetFilter
	if targetsOverlapParams then
		targetsOverlapParams.FilterDescendantsInstances = targetFilter
	end
	filterDirty = false
end

local function getMapParams()
	if filterDirty then refreshWorldFilters() end
	return mapParams
end

local function getLosParams()
	if filterDirty then refreshWorldFilters() end
	return losParams
end

local function getInnocentParams()
	if filterDirty then refreshWorldFilters() end
	return innocentParams
end

local function getTargetsParams()
	if filterDirty then refreshWorldFilters() end
	return targetsParams
end

local function getTargetsOverlapParams()
	if filterDirty then refreshWorldFilters() end
	return targetsOverlapParams
end

local function getShooterOriginsFast(includeFutureSelf)
	local ls = ensureLocalState()
	local n = 0
	if ls.gunHandle and ls.gunHandle.Parent then
		n = n + 1
		originsScratch[n] = ls.gunHandle.Position
	end
	if ls.head and ls.head.Parent then
		n = n + 1
		originsScratch[n] = ls.head.Position
	end
	if n == 0 and ls.rightHand and ls.rightHand.Parent then
		n = n + 1
		originsScratch[n] = ls.rightHand.Position
	end
	if n == 0 and ls.hrp and ls.hrp.Parent then
		n = n + 1
		originsScratch[n] = ls.hrp.Position
	end
	if n == 0 and camera then
		n = n + 1
		originsScratch[n] = camera.CFrame.Position
	end

	if includeFutureSelf and ls.hrp and ls.hrp.Parent and n > 0 then
		local myVel = ls.hrp.AssemblyLinearVelocity
		local myH = Vector3.new(myVel.X, 0, myVel.Z)
		if myH.Magnitude > 2.0 then
			local uplink = math.clamp(tracker.smoothPing * 0.5, 0.02, 0.22)
			local step = myH * uplink
			local wallHit = workspace:Raycast(originsScratch[1], step, getMapParams())
			local futureOrigin = wallHit and (wallHit.Position + wallHit.Normal * 0.6) or (originsScratch[1] + step)
			table.insert(originsScratch, 1, futureOrigin)
			n = n + 1
		end
	end

	for i = n + 1, #originsScratch do
		originsScratch[i] = nil
	end
	return originsScratch
end

local function isClearFromOrigin(origin, targetPos, params)
	return workspace:Raycast(origin, targetPos - origin, params) == nil
end

local function isLineBlockedByInnocent(origin, targetPos)
	local iParams = getInnocentParams()
	if #iParams.FilterDescendantsInstances == 0 then
		return false
	end
	return workspace:Raycast(origin, targetPos - origin, iParams) ~= nil
end

function Pred.getActiveMode()
	local m = CONFIG.PredictionMode
	if type(m) == "string" and Pred.MODE_SET[m] then
		return m
	end
	return "IMM"
end

function Pred.ensureVisuals()
	if not CONFIG.ShowPredictionDot then return end
	if predVisuals.dot and predVisuals.dot.Parent and predVisuals.origin and predVisuals.origin.Parent then
		return
	end

	if predVisuals.dot then predVisuals.dot:Destroy() end
	if predVisuals.origin then predVisuals.origin:Destroy() end

	local predOrigin, att0 = makeBeamAnchor("ArethusaPredOrigin", "PredAtt0")

	local predDot = Instance.new("Part")
	predDot.Name = "ArethusaPredDot"
	predDot.Shape = Enum.PartType.Ball
	predDot.Material = Enum.Material.Neon
	predDot.Color = CONFIG.PredReadyColor
	predDot.Transparency = 1
	predDot.Size = Vector3.new(0.8, 0.8, 0.8)
	predDot.Anchored = true
	predDot.CanCollide = false
	predDot.CanTouch = false
	predDot.CanQuery = false
	predDot.CastShadow = false
	predDot.Parent = workspace

	local att1 = Instance.new("Attachment")
	att1.Name = "PredAtt1"
	att1.Parent = predDot

	local predHL = Instance.new("Highlight")
	predHL.Name = "ArethusaPredHL"
	predHL.Adornee = predDot
	predHL.FillColor = CONFIG.PredReadyColor
	predHL.OutlineColor = Color3.new(1, 1, 1)
	predHL.FillTransparency = 0.15
	predHL.OutlineTransparency = 0
	predHL.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	predHL.Enabled = false
	predHL.Parent = predDot

	local predBbg = Instance.new("BillboardGui")
	predBbg.Name = "ArethusaPredTag"
	predBbg.Adornee = predDot
	predBbg.AlwaysOnTop = true
	predBbg.Size = UDim2.fromOffset(310, 22)
	predBbg.StudsOffsetWorldSpace = Vector3.new(0, 1.1, 0)
	predBbg.Enabled = false
	predBbg.Parent = predDot

	local predLabel = Instance.new("TextLabel")
	predLabel.Size = UDim2.fromScale(1, 1)
	predLabel.BackgroundTransparency = 1
	predLabel.Font = Enum.Font.GothamBold
	predLabel.TextSize = 13
	predLabel.TextColor3 = CONFIG.PredReadyColor
	predLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	predLabel.TextStrokeTransparency = 0.15
	predLabel.Text = ""
	predLabel.Parent = predBbg

	local predBeam = Instance.new("Beam")
	predBeam.Name = "ArethusaPredBeam"
	predBeam.Attachment0 = att0
	predBeam.Attachment1 = att1
	predBeam.FaceCamera = true
	predBeam.LightEmission = 1
	predBeam.Width0 = 0.14
	predBeam.Width1 = 0.06
	predBeam.Transparency = NumberSequence.new(0.2)
	predBeam.Color = ColorSequence.new(CONFIG.PredReadyColor)
	predBeam.Enabled = false
	predBeam.Parent = predDot

	predVisuals.origin = predOrigin
	predVisuals.dot = predDot
	predVisuals.hl = predHL
	predVisuals.bbg = predBbg
	predVisuals.label = predLabel
	predVisuals.beam = predBeam
	predVisuals.lastColor = nil
	predVisuals.lastText = ""
	filterDirty = true
end

function Pred.hideVisuals()
	if predVisuals.dot and predVisuals.dot.Transparency ~= 1 then predVisuals.dot.Transparency = 1 end
	if predVisuals.hl and predVisuals.hl.Enabled then predVisuals.hl.Enabled = false end
	if predVisuals.bbg and predVisuals.bbg.Enabled then predVisuals.bbg.Enabled = false end
	if predVisuals.beam and predVisuals.beam.Enabled then predVisuals.beam.Enabled = false end
end

function Pred.samplePing()
	local rttData = nil
	local ok, rttMs = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and type(rttMs) == "number" and rttMs > 0 then
		rttData = math.clamp(rttMs / 1000, 0.015, 0.9)
	end

	local rttNet = nil
	local ok2, oneWay = pcall(function()
		return localPlayer:GetNetworkPing()
	end)
	if ok2 and type(oneWay) == "number" and oneWay > 0 then
		rttNet = math.clamp(oneWay * 2, 0.015, 0.9)
	end

	if rttData and rttNet then
		return rttNet * 0.65 + rttData * 0.35
	end
	return rttNet or rttData or 0.09
end

function Pred.safeUnitXZ(v)
	local hx, hz = v.X, v.Z
	local m = math.sqrt(hx * hx + hz * hz)
	if m > 1e-4 then
		return Vector3.new(hx / m, 0, hz / m), m
	end
	return Vector3.zero, 0
end

function Pred.clampVecXZ(v, maxMag)
	local hx, hz = v.X, v.Z
	local m = math.sqrt(hx * hx + hz * hz)
	if m > maxMag and m > 1e-4 then
		local s = maxMag / m
		return Vector3.new(hx * s, 0, hz * s)
	end
	return Vector3.new(hx, 0, hz)
end

function Pred.rotateDirYaw(dirXZ, angleRad)
	local c = math.cos(angleRad)
	local s = math.sin(angleRad)
	return Vector3.new(dirXZ.X * c - dirXZ.Z * s, 0, dirXZ.X * s + dirXZ.Z * c)
end

function Pred.getExactStandingOffset(hrp, hum)
	if hrp and hum then
		if hum.RigType == Enum.HumanoidRigType.R15 or hum.HipHeight > 0.3 then
			return math.clamp(hum.HipHeight + (hrp.Size.Y * 0.5), 1.6, 5.2)
		end
		return math.clamp(2.0 + (hrp.Size.Y * 0.5), 2.2, 4.5)
	end
	return 3.0
end

function Pred.getDynamicPartPriority()
	if tracker.isAirborne then
		return Pred.AIM_PART_PRIORITY_AIR
	end
	if CONFIG.PredAngleSmart and math.abs(tracker.angle.elevDeg) > 24 then
		return Pred.AIM_PART_PRIORITY_HIGH_ELEV
	end
	return Pred.AIM_PART_PRIORITY
end

function Pred.resolveTargetWithLOS(murdChar, delta, origins, params, allowCornerSweep)
	local nOrigins = #origins
	if nOrigins == 0 then
		return nil, nil, nil, false, false
	end

	local priorityList = Pred.getDynamicPartPriority()
	local sawInnocentBlock = false

	for i = 1, #priorityList do
		local partName = priorityList[i]
		local part = murdChar:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			local pt = part.Position + delta
			if isClearFromOrigin(origins[1], pt, params) then
				if nOrigins < 2 or isClearFromOrigin(origins[2], pt, params) then
					if not isLineBlockedByInnocent(origins[1], pt) then
						return pt, partName, part, true, false
					else
						sawInnocentBlock = true
					end
				end
			end
		end
	end

	if allowCornerSweep then
		for _, partName in ipairs({"UpperTorso", "HumanoidRootPart", "Head", "Torso"}) do
			local part = murdChar:FindFirstChild(partName)
			if part and part:IsA("BasePart") and part.Size.X >= 0.7 then
				local center = part.Position + delta
				local rx = part.CFrame.RightVector * (part.Size.X * 0.24)
				local ry = part.CFrame.UpVector * (part.Size.Y * 0.24)
				for _, off in ipairs({rx, -rx, ry, -ry}) do
					local pt = center + off
					if isClearFromOrigin(origins[1], pt, params) then
						if not isLineBlockedByInnocent(origins[1], pt) then
							return pt, partName, part, true, false
						else
							sawInnocentBlock = true
						end
					end
				end
			end
		end
	end

	return nil, nil, nil, false, sawInnocentBlock
end

function Pred.resetTracker(p, char, hrp, hum, pos)
	local now = os.clock()
	local initVel = hrp and hrp.AssemblyLinearVelocity or Vector3.zero
	local initVelXZ = Pred.clampVecXZ(initVel, CONFIG.PredMaxSpeed)
	local posXZ = Vector3.new(pos.X, 0, pos.Z)
	local standOff = Pred.getExactStandingOffset(hrp, hum)

	tracker.player = p
	tracker.char = char
	tracker.hrp = hrp
	tracker.hum = hum
	tracker.lastPos = pos
	tracker.lastSnapshotPos = pos
	tracker.lastSnapshotTime = now
	tracker.standingOffset = standOff
	tracker.walkCap = hum and math.clamp(hum.WalkSpeed + 1.5, 16, CONFIG.PredMaxSpeed) or 18.5
	tracker.isStopped = false
	tracker.predPos = pos
	tracker.aimPos = pos
	tracker.aimPart = "UpperTorso"
	tracker.sourcePart = hrp
	tracker.hasLOS = false
	tracker.innocentBlocked = false
	tracker.wallbangReady = false
	tracker.predConfidence = 0.25
	tracker.settledFrames = 0

	tracker.angle.distXZ = 25
	tracker.angle.dist3D = 25
	tracker.angle.elevDeg = 0
	tracker.angle.crossing = 0
	tracker.angle.closing = 0
	tracker.angle.facingMe = 0
	tracker.angle.angularRate = 0
	tracker.angle.leadScale = 1.0
	tracker.angle.tag = "STD"

	local k = tracker.kalman
	k.posXZ = posXZ
	k.velXZ = initVelXZ
	k.accXZ = Vector3.zero
	k.velY = initVel.Y
	k.p00 = 1.0
	k.p01 = 0.0
	k.p02 = 0.0
	k.p11 = 60.0
	k.p12 = 0.0
	k.p22 = 90.0
	k.innovNorm = 0

	tracker.parabolic.velXZ = initVelXZ
	tracker.parabolic.velY = initVel.Y

	tracker.strafe.ring = { { t = now, pos = pos, velXZ = initVelXZ } }
	tracker.strafe.oscScore = 0

	tracker.pursuit.chasePlayer = nil
	tracker.pursuit.chaseHRP = nil
	tracker.pursuit.chaseAlign = 0
	tracker.pursuit.chaseVelXZ = Vector3.zero

	tracker.angular.omega = 0
	tracker.angular.omegaDot = 0
	tracker.angular.vRad = 0
	tracker.angular.lastShooterPos = nil

	local initDir = Pred.safeUnitXZ(initVelXZ)
	tracker.corner.lastDirXZ = initDir
	tracker.corner.yawRate = 0
	tracker.corner.speed = initVelXZ.Magnitude

	tracker.adaptive.velXZ = initVelXZ
	tracker.adaptive.accXZ = Vector3.zero
	tracker.adaptive.reversalDamp = 1.0

	tracker.imm.mu = { 0.20, 0.20, 0.14, 0.12, 0.14, 0.08, 0.12 }
	tracker.imm.forecasts = {}
	tracker.imm.dominant = "Parabolic"
	filterDirty = true
end

function Pred.stepHorizontalWithWallSlide(startPos, dispXZ, mParams, subSteps)
	local totalLen = math.sqrt(dispXZ.X * dispXZ.X + dispXZ.Z * dispXZ.Z)
	if totalLen < 0.02 then
		return Vector3.new(startPos.X, 0, startPos.Z)
	end

	local steps = subSteps or 2
	local stepVec = dispXZ / steps
	local curPos = Vector3.new(startPos.X, startPos.Y, startPos.Z)

	for _ = 1, steps do
		local remLen = math.sqrt(stepVec.X * stepVec.X + stepVec.Z * stepVec.Z)
		if remLen < 0.02 then break end

		local hit = workspace:Raycast(curPos, stepVec, mParams)
		if not hit then
			hit = workspace:Raycast(curPos + Vector3.new(0, 1.15, 0), stepVec, mParams)
		end

		if hit then
			local hitDist = (Vector3.new(hit.Position.X, 0, hit.Position.Z) - Vector3.new(curPos.X, 0, curPos.Z)).Magnitude
			local nFlat, nMag = Pred.safeUnitXZ(hit.Normal)
			local safeStop = math.max(0, hitDist - 1.02)
			local stepDir = stepVec / remLen
			local slidPos = Vector3.new(
				curPos.X + stepDir.X * safeStop + nFlat.X * 0.05,
				curPos.Y,
				curPos.Z + stepDir.Z * safeStop + nFlat.Z * 0.05
			)

			local leftover = math.max(0, remLen - safeStop)
			if nMag > 0.05 and leftover > 0.04 then
				local remVec = stepDir * leftover
				local slideVec = remVec - nFlat * remVec:Dot(nFlat)
				local slideLen = slideVec.Magnitude
				if slideLen > 0.03 then
					local slideRay = slideVec * 0.92
					local hit2 = workspace:Raycast(slidPos, slideRay, mParams)
					if hit2 then
						local d2 = math.max(0, (Vector3.new(hit2.Position.X, 0, hit2.Position.Z) - Vector3.new(slidPos.X, 0, slidPos.Z)).Magnitude - 1.02)
						local slideU = slideVec / slideLen
						curPos = Vector3.new(slidPos.X + slideU.X * d2, curPos.Y, slidPos.Z + slideU.Z * d2)
					else
						curPos = Vector3.new(slidPos.X + slideRay.X, curPos.Y, slidPos.Z + slideRay.Z)
					end
				else
					curPos = slidPos
				end
			else
				curPos = slidPos
			end
		else
			curPos = Vector3.new(curPos.X + stepVec.X, curPos.Y, curPos.Z + stepVec.Z)
		end
	end

	return Vector3.new(curPos.X, 0, curPos.Z)
end

function Pred.solveVertical(startPos, destXZ, velY, t, mParams)
	local g = workspace.Gravity
	local stand = tracker.standingOffset

	if tracker.isClimbingOrSwim then
		return Vector3.new(destXZ.X, startPos.Y + velY * t, destXZ.Z)
	end

	if tracker.isAirborne then
		local maxUpVel = 64
		if tracker.hum and tracker.hum.JumpPower then
			maxUpVel = math.max(60, tracker.hum.JumpPower + 10)
		end
		local effVelY = math.clamp(velY, -160, maxUpVel)
		local y = startPos.Y + effVelY * t - 0.5 * g * t * t

		local ceilCapY = math.max(startPos.Y, y) + 1.1
		if effVelY > 1.5 then
			local riseTime = math.min(t, effVelY / g)
			local riseDelta = effVelY * riseTime - 0.5 * g * riseTime * riseTime
			local ceilHit = workspace:Raycast(startPos, Vector3.new(0, riseDelta + 2.6, 0), mParams)
			if ceilHit then
				local maxY = math.max(startPos.Y - 0.5, ceilHit.Position.Y - 2.35)
				ceilCapY = math.min(ceilCapY, ceilHit.Position.Y - 0.35)
				if y > maxY then
					y = maxY
				end
				local dCeil = math.max(0, maxY - startPos.Y)
				local disc = math.max(0, effVelY * effVelY - 2 * g * dCeil)
				local tHitCeil = math.max(0, (effVelY - math.sqrt(disc)) / g)
				if t > tHitCeil then
					local remT = t - tHitCeil
					y = maxY - 0.5 * g * remT * remT
				end
			end
		else
			local overheadHit = workspace:Raycast(startPos, Vector3.new(0, 4.0, 0), mParams)
			if overheadHit then
				ceilCapY = math.min(ceilCapY, overheadHit.Position.Y - 0.35)
			end
		end

		local probeY = math.min(math.max(startPos.Y, y) + 0.65, ceilCapY)
		local probeOrigin = Vector3.new(destXZ.X, probeY, destXZ.Z)
		local floorHit = workspace:Raycast(probeOrigin, VEC_DOWN_50, mParams)
		if not floorHit then
			floorHit = workspace:Raycast(Vector3.new(startPos.X, math.min(startPos.Y + 0.65, ceilCapY), startPos.Z), VEC_DOWN_50, mParams)
		end
		if floorHit then
			local groundY = floorHit.Position.Y + stand
			local dh = startPos.Y - groundY
			if dh <= 0.05 and effVelY <= 0 then
				y = groundY
			else
				local tLand = (effVelY + math.sqrt(math.max(0, effVelY * effVelY + 2 * g * dh))) / g
				if t >= tLand or y < groundY then
					y = groundY
				end
			end
		end
		return Vector3.new(destXZ.X, y, destXZ.Z)
	end

	local dx = destXZ.X - startPos.X
	local dz = destXZ.Z - startPos.Z
	local horizDist = math.sqrt(dx * dx + dz * dz)
	if horizDist < 0.02 then
		local groundCheck = workspace:Raycast(Vector3.new(startPos.X, startPos.Y + 1.5, startPos.Z), VEC_DOWN_10, mParams)
		if groundCheck then
			local gY = groundCheck.Position.Y + stand
			if math.abs(gY - startPos.Y) <= 0.8 then
				return Vector3.new(startPos.X, gY, startPos.Z)
			end
		end
		return Vector3.new(startPos.X, startPos.Y, startPos.Z)
	end

	local midHit = workspace:Raycast(Vector3.new(0.5 * (startPos.X + destXZ.X), startPos.Y + 3.2, 0.5 * (startPos.Z + destXZ.Z)), VEC_DOWN_10, mParams)
	local destHit = workspace:Raycast(Vector3.new(destXZ.X, startPos.Y + 3.2, destXZ.Z), VEC_DOWN_14, mParams)
	local minDropY = startPos.Y + math.min(0, velY) * t - 0.5 * g * t * t

	if destHit then
		local targetGroundY = destHit.Position.Y + stand
		local diff = targetGroundY - startPos.Y
		if diff > 0 and diff <= 3.1 then
			local midDiff = midHit and ((midHit.Position.Y + stand) - startPos.Y) or diff
			local maxClimb = math.max(1.2, horizDist * 1.15)
			if midDiff >= -0.8 and midDiff <= (diff + 0.65) then
				return Vector3.new(destXZ.X, startPos.Y + math.min(diff, maxClimb), destXZ.Z)
			end
			return Vector3.new(destXZ.X, startPos.Y, destXZ.Z)
		elseif diff <= 0 then
			return Vector3.new(destXZ.X, math.max(targetGroundY, minDropY), destXZ.Z)
		end
	end

	return Vector3.new(destXZ.X, minDropY, destXZ.Z)
end

function Pred.computeAngleProfile(shooterPos, murdPos, murdVelXZ, murdLookXZ)
	local prof = tracker.angle
	if not shooterPos then
		prof.leadScale = 1.0
		prof.tag = "STD"
		return prof
	end

	local delta = murdPos - shooterPos
	local dist3D = delta.Magnitude
	local losDirXZ, distXZ = Pred.safeUnitXZ(delta)
	local velDirXZ, speedXZ = Pred.safeUnitXZ(murdVelXZ)
	local lookDirXZ = Pred.safeUnitXZ(murdLookXZ)

	prof.distXZ = distXZ
	prof.dist3D = dist3D
	prof.elevDeg = (distXZ > 0.25) and math.deg(math.atan2(delta.Y, distXZ)) or 0

	if distXZ > 0.5 then
		local invDir = -losDirXZ
		prof.facingMe = (lookDirXZ.Magnitude > 0.5) and lookDirXZ:Dot(invDir) or 0
	else
		prof.facingMe = 0
	end

	if distXZ > 0.5 and speedXZ > 0.8 then
		local dot = math.clamp(losDirXZ:Dot(velDirXZ), -1, 1)
		local crossY = losDirXZ.X * velDirXZ.Z - losDirXZ.Z * velDirXZ.X
		prof.crossing = math.abs(crossY)
		prof.closing = -dot
		prof.angularRate = (speedXZ * crossY) / math.max(4.0, distXZ)
	else
		prof.crossing = 0
		prof.closing = 0
		prof.angularRate = 0
	end

	local scale = 1.0
	local tag = "STD"

	if CONFIG.PredAngleSmart then
		if tracker.isAirborne then
			tag = "AIR"
		elseif math.abs(prof.elevDeg) > 24 then
			tag = "HIGH"
			scale = scale + 0.03
		elseif math.abs(prof.angularRate) > 0.42 and distXZ < 34 then
			tag = "ORBIT"
			scale = scale + 0.02
		elseif prof.crossing > 0.72 then
			tag = "CROSS"
			local rangeBoost = math.clamp((distXZ - 16) / 60, 0, 0.06)
			scale = scale + rangeBoost
		elseif prof.closing > 0.65 then
			tag = "RUSH"
			local closeTrim = math.clamp((26 - distXZ) / 26, 0, 0.16)
			scale = scale - (0.04 + closeTrim)
		elseif prof.closing < -0.65 then
			tag = "AWAY"
			scale = scale - 0.04
		end

		if prof.facingMe > 0.55 and tracker.strafe.oscScore > 0.42 then
			scale = scale - 0.10 * tracker.strafe.oscScore
		end
	end

	prof.leadScale = math.clamp(scale, 0.74, 1.12)
	prof.tag = tag
	return prof
end

function Pred.updateKalman(pos, rawVelXZ, rawVelY, dt, isPacketStall, murdHum)
	local k = tracker.kalman
	local tau = 0.15
	local sigmaA2 = 85.0
	local phi = math.exp(-dt / tau)
	local dt2 = 0.5 * dt * dt
	local posXZ = Vector3.new(pos.X, 0, pos.Z)
	local cap = tracker.walkCap

	local xp = k.posXZ + k.velXZ * dt + k.accXZ * dt2
	local vp = k.velXZ + k.accXZ * dt
	local ap = k.accXZ * phi

	local a00 = k.p00 + k.p01 * dt + k.p02 * dt2
	local a01 = k.p01 + k.p11 * dt + k.p12 * dt2
	local a02 = k.p02 + k.p12 * dt + k.p22 * dt2
	local a11 = k.p11 + k.p12 * dt
	local a12 = k.p12 + k.p22 * dt

	local q22 = sigmaA2 * (1 - phi * phi)
	local q11 = 0.5 * q22 * dt * dt + 0.08 * dt
	local q12 = 0.5 * q22 * dt
	local q00 = 0.25 * q22 * dt2 * dt2 + 1e-4 * dt
	local q01 = 0.5 * q22 * dt2 * dt
	local q02 = 0.5 * q22 * dt2

	local pp00 = a00 + a01 * dt + a02 * dt2 + q00
	local pp01 = a01 + a02 * dt + q01
	local pp02 = a02 * phi + q02
	local pp11 = a11 + a12 * dt + q11
	local pp12 = a12 * phi + q12
	local pp22 = k.p22 * phi * phi + q22

	local R = 0.04 + (tracker.pingJitter * 4.0) ^ 2 + (isPacketStall and 1.5 or 0)
	local innov = posXZ - xp
	local innovMag = innov.Magnitude
	local S = pp00 + R
	local normInnov = innovMag / math.sqrt(math.max(S, 1e-5))
	k.innovNorm = normInnov

	if normInnov > 3.5 then
		R = R * 3.5
		S = pp00 + R
	end

	local k0 = pp00 / S
	local k1 = pp01 / S
	local k2 = pp02 / S

	k.posXZ = xp + innov * k0
	k.velXZ = Pred.clampVecXZ(vp + innov * k1, cap)
	k.accXZ = Pred.clampVecXZ(ap + innov * k2, 18)

	k.p00 = math.max(1e-6, (1 - k0) * pp00)
	k.p01 = (1 - k0) * pp01
	k.p02 = (1 - k0) * pp02
	k.p11 = math.max(1e-6, pp11 - k1 * pp01)
	k.p12 = pp12 - k1 * pp02
	k.p22 = math.max(1e-4, pp22 - k2 * pp02)

	local mdDir, mdMag = Pred.safeUnitXZ(murdHum.MoveDirection)
	if mdMag > 0.1 and not tracker.isAirborne then
		local intentVel = mdDir * math.clamp(murdHum.WalkSpeed, 14, cap)
		local fusedRaw = Pred.clampVecXZ(rawVelXZ * 0.60 + intentVel * 0.40, cap)
		k.velXZ = Pred.clampVecXZ(k.velXZ:Lerp(fusedRaw, 0.45), cap)
	elseif rawVelXZ.Magnitude < 1.1 and mdMag < 0.1 and not tracker.isAirborne then
		k.velXZ = Vector3.zero
		k.accXZ = Vector3.zero
	elseif isPacketStall and rawVelXZ.Magnitude > 2.5 then
		k.velXZ = k.velXZ:Lerp(Pred.clampVecXZ(rawVelXZ, cap), 0.45)
	end

	if tracker.isAirborne then
		local predVy = k.velY - workspace.Gravity * dt
		local clampedRawY = math.clamp(rawVelY, -160, 120)
		if math.abs(clampedRawY - predVy) > 22 then
			k.velY = clampedRawY
		else
			k.velY = predVy + (clampedRawY - predVy) * 0.65
		end
	else
		local yAlpha = 1 - math.exp(-dt * 24)
		k.velY = k.velY + (rawVelY - k.velY) * yAlpha
	end
end

function Pred.forecastKalmanXZ(pos, t)
	if tracker.isStopped then
		return Vector3.new(pos.X, 0, pos.Z)
	end
	local k = tracker.kalman
	local dispXZ = k.velXZ * t + k.accXZ * (0.12 * t * t)
	local clampedDisp = Pred.clampVecXZ(dispXZ, tracker.walkCap * t)
	return Vector3.new(pos.X + clampedDisp.X, 0, pos.Z + clampedDisp.Z)
end

function Pred.updateParabolic(murdHum, rawVel)
	local pState = tracker.parabolic
	local cap = tracker.walkCap
	local rawXZ = Vector3.new(rawVel.X, 0, rawVel.Z)
	local rawDir, rawSpd = Pred.safeUnitXZ(rawXZ)
	local mdDir, mdMag = Pred.safeUnitXZ(murdHum.MoveDirection)
	local walkSpd = math.clamp(murdHum.WalkSpeed, 14, cap)

	local fusedXZ
	if mdMag > 0.1 then
		local intentXZ = mdDir * math.max(rawSpd, walkSpd * 0.96)
		if rawSpd < 2.0 then
			fusedXZ = rawXZ * 0.25 + intentXZ * 0.75
		else
			local align = rawDir:Dot(mdDir)
			if align < 0.55 then
				fusedXZ = rawXZ * 0.40 + intentXZ * 0.60
			else
				fusedXZ = rawXZ * 0.72 + intentXZ * 0.28
			end
		end
	elseif rawSpd < 1.8 and not tracker.isAirborne then
		fusedXZ = Vector3.zero
	else
		fusedXZ = rawXZ
	end

	pState.velXZ = Pred.clampVecXZ(fusedXZ, cap)
	pState.velY = math.clamp(rawVel.Y, -160, 120)
end

function Pred.forecastParabolicXZ(pos, t)
	if tracker.isStopped then
		return Vector3.new(pos.X, 0, pos.Z)
	end
	local disp = Pred.clampVecXZ(tracker.parabolic.velXZ * t, tracker.walkCap * t)
	return Vector3.new(pos.X + disp.X, 0, pos.Z + disp.Z)
end

function Pred.updateStrafe(now, pos, rawVelXZ)
	local ring = tracker.strafe.ring
	table.insert(ring, { t = now, pos = pos, velXZ = Pred.clampVecXZ(rawVelXZ, tracker.walkCap) })
	while #ring > 3 and (now - ring[2].t) > CONFIG.PredStrafeWindow do
		table.remove(ring, 1)
	end
	if #ring > 40 then
		table.remove(ring, 1)
	end
end

function Pred.forecastStrafeXZ(pos, t, shooterPos)
	if tracker.isStopped then
		return Vector3.new(pos.X, 0, pos.Z)
	end
	local ring = tracker.strafe.ring
	local n = #ring
	local baseVelXZ = tracker.parabolic.velXZ
	if baseVelXZ.Magnitude < 0.5 then
		baseVelXZ = tracker.kalman.velXZ
	end

	if n < 4 or (ring[n].t - ring[1].t) < 0.10 then
		tracker.strafe.oscScore = 0
		local d = Pred.clampVecXZ(baseVelXZ * t, tracker.walkCap * t)
		return Vector3.new(pos.X + d.X, 0, pos.Z + d.Z)
	end

	local radDir = Vector3.zero
	if shooterPos then
		radDir = Pred.safeUnitXZ(pos - shooterPos)
	end
	if radDir.Magnitude < 0.5 and tracker.hrp then
		radDir = Pred.safeUnitXZ(tracker.hrp.CFrame.LookVector)
	end
	if radDir.Magnitude < 0.5 then
		radDir = Vector3.new(0, 0, -1)
	end
	local latDir = Vector3.new(-radDir.Z, 0, radDir.X)

	local latMin = math.huge
	local latMax = -math.huge
	local sumLatEarly, nEarly = 0, 0
	local sumLatLate, nLate = 0, 0
	local midT = 0.5 * (ring[1].t + ring[n].t)

	for i = 1, n do
		local p = ring[i].pos
		local l = p.X * latDir.X + p.Z * latDir.Z
		if l < latMin then latMin = l end
		if l > latMax then latMax = l end
		if ring[i].t <= midT then
			sumLatEarly = sumLatEarly + l
			nEarly = nEarly + 1
		else
			sumLatLate = sumLatLate + l
			nLate = nLate + 1
		end
	end

	local latMid = 0.5 * (latMin + latMax)
	local amp = 0.5 * (latMax - latMin)
	local latNow = pos.X * latDir.X + pos.Z * latDir.Z
	local radNow = pos.X * radDir.X + pos.Z * radDir.Z

	local radIdx = 1
	for i = n - 1, 1, -1 do
		if (ring[n].t - ring[i].t) >= 0.11 or i == 1 then
			radIdx = i
			break
		end
	end
	local radDt = math.max(0.02, ring[n].t - ring[radIdx].t)
	local radRef = ring[radIdx].pos.X * radDir.X + ring[radIdx].pos.Z * radDir.Z
	local vRad = math.clamp((radNow - radRef) / radDt, -tracker.walkCap, tracker.walkCap)

	local reversals = 0
	local lastSign = 0
	local lastRevTime = -1
	local firstRevTime, latestRevTime = nil, nil
	local i = 1
	while i < n do
		local j = i + 1
		while j < n and (ring[j].t - ring[i].t) < 0.035 do
			j = j + 1
		end
		local segDt = ring[j].t - ring[i].t
		if segDt >= 0.02 then
			local pi = ring[i].pos
			local pj = ring[j].pos
			local li = pi.X * latDir.X + pi.Z * latDir.Z
			local lj = pj.X * latDir.X + pj.Z * latDir.Z
			local vLatSeg = (lj - li) / segDt
			local s = (vLatSeg > 2.2) and 1 or ((vLatSeg < -2.2) and -1 or 0)
			if s ~= 0 then
				if lastSign ~= 0 and s ~= lastSign and (ring[j].t - lastRevTime) > 0.045 then
					reversals = reversals + 1
					if not firstRevTime then firstRevTime = ring[j].t end
					latestRevTime = ring[j].t
					lastRevTime = ring[j].t
				elseif lastSign == 0 then
					lastRevTime = ring[j].t
				end
				lastSign = s
			end
		end
		i = j
	end

	local oscScore = math.clamp(reversals * 0.42 + ((reversals >= 1 and amp > 0.7) and 0.25 or 0), 0, 1)
	tracker.strafe.oscScore = oscScore

	local vLatNow = baseVelXZ.X * latDir.X + baseVelXZ.Z * latDir.Z
	local latDisp
	if reversals >= 1 and amp >= 0.55 then
		local omega = 8.0
		if reversals >= 2 and firstRevTime and latestRevTime and latestRevTime > firstRevTime then
			local avgHalfP = (latestRevTime - firstRevTime) / (reversals - 1)
			omega = math.clamp(math.pi / math.max(0.08, avgHalfP), 3.8, 16.0)
		end

		local vLatDrift = 0
		if nEarly > 0 and nLate > 0 then
			local halfDt = math.max(0.12, 0.5 * (ring[n].t - ring[1].t))
			vLatDrift = math.clamp(((sumLatLate / nLate) - (sumLatEarly / nEarly)) / halfDt, -10, 10)
		end

		local zetaBase = (reversals >= 2) and 0.18 or 0.48
		local phaseUncert = 0.30 * math.clamp((omega * t - 1.1) / 1.8, 0, 1)
		local damp = math.exp(-(zetaBase + phaseUncert) * omega * t)
		local d0 = latNow - latMid
		local vRel = vLatNow - vLatDrift
		local latPred = latMid + vLatDrift * t + damp * (d0 * math.cos(omega * t) + (vRel / omega) * math.sin(omega * t))
		local loBound = latMin + math.min(0, vLatDrift * t * 0.4)
		local hiBound = latMax + math.max(0, vLatDrift * t * 0.4)
		latPred = math.clamp(latPred, loBound, hiBound)
		latDisp = latPred - latNow
	else
		latDisp = vLatNow * t
	end

	local dispXZ = Pred.clampVecXZ(radDir * (vRad * t) + latDir * latDisp, tracker.walkCap * t)
	return Vector3.new(pos.X + dispXZ.X, 0, pos.Z + dispXZ.Z)
end

function Pred.updatePursuit(murd, murdPos, murdVelXZ, murdLook)
	local pState = tracker.pursuit
	local velDir, speed = Pred.safeUnitXZ(murdVelXZ)
	local lookDir = Pred.safeUnitXZ(murdLook)
	local bestScore = 0
	local bestPlayer, bestHRP, bestAlign, bestVelXZ = nil, nil, 0, Vector3.zero

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= murd and isAlive(p) and p.Character then
			local pHRP = p.Character:FindFirstChild("HumanoidRootPart")
			if pHRP and pHRP:IsA("BasePart") then
				local delta = pHRP.Position - murdPos
				local dirXZ, distXZ = Pred.safeUnitXZ(delta)
				if distXZ >= 1.5 and distXZ <= 85 then
					local alignVel = (speed > 2.0) and velDir:Dot(dirXZ) or 0
					local alignLook = lookDir:Dot(dirXZ)
					local align = math.max(alignVel, alignLook * 0.85)
					if align > 0.38 then
						local roleBonus = hasTool(p, "Gun") and 1.35 or 1.0
						local score = (align ^ 1.5) * roleBonus / (1 + distXZ / 22)
						if score > bestScore then
							bestScore = score
							bestPlayer = p
							bestHRP = pHRP
							bestAlign = align
							local pv = pHRP.AssemblyLinearVelocity
							bestVelXZ = Vector3.new(pv.X, 0, pv.Z)
						end
					end
				end
			end
		end
	end

	pState.chasePlayer = bestPlayer
	pState.chaseHRP = bestHRP
	pState.chaseAlign = bestAlign
	pState.chaseVelXZ = bestVelXZ
end

function Pred.forecastPursuitPath(pos, t, mParams, subSteps)
	if tracker.isStopped then
		return Vector3.new(pos.X, pos.Y, pos.Z)
	end
	local velXZ = tracker.parabolic.velXZ
	if velXZ.Magnitude < 0.5 then
		velXZ = tracker.kalman.velXZ
	end
	local dirH, speedH = Pred.safeUnitXZ(velXZ)
	if speedH < 0.8 then
		return Vector3.new(pos.X, pos.Y, pos.Z)
	end

	local pState = tracker.pursuit
	local chasePosFuture = nil
	if pState.chaseHRP and pState.chaseHRP.Parent then
		local cp = pState.chaseHRP.Position
		chasePosFuture = Vector3.new(cp.X, 0, cp.Z) + pState.chaseVelXZ * (t * 0.60)
	end

	local steps = subSteps or 4
	local dtStep = t / steps
	local curPos = Vector3.new(pos.X, pos.Y, pos.Z)
	local curSpeed = math.min(speedH, tracker.walkCap)

	for _ = 1, steps do
		if chasePosFuture then
			local toVictim = chasePosFuture - Vector3.new(curPos.X, 0, curPos.Z)
			local vDir, vDist = Pred.safeUnitXZ(toVictim)
			if vDist <= 2.6 then
				curSpeed = curSpeed * 0.35
			elseif vDist > 2.6 then
				local dot = math.clamp(dirH:Dot(vDir), -1, 1)
				local crossY = dirH.X * vDir.Z - dirH.Z * vDir.X
				local ang = math.atan2(crossY, dot)
				local maxTurn = 5.5 * dtStep * math.clamp(pState.chaseAlign, 0.4, 1.0)
				local stepTurn = math.clamp(ang, -maxTurn, maxTurn)
				dirH = Pred.safeUnitXZ(Pred.rotateDirYaw(dirH, stepTurn))
				if dirH.Magnitude < 0.5 then dirH = vDir end
			end
		end

		local lookDist = math.max(3.8, curSpeed * dtStep * 2.4)
		local probePos = curPos + Vector3.new(0, 0.55, 0)
		local fwdHit = workspace:Raycast(probePos, dirH * lookDist, mParams)
		if fwdHit then
			local nFlat, nMag = Pred.safeUnitXZ(fwdHit.Normal)
			local bestDir = dirH
			local bestClear = 0
			local targetBias = chasePosFuture and Pred.safeUnitXZ(chasePosFuture - Vector3.new(curPos.X, 0, curPos.Z)) or dirH

			for _, deg in ipairs({ 32, -32, 62, -62 }) do
				local wDir = Pred.safeUnitXZ(Pred.rotateDirYaw(dirH, math.rad(deg)))
				local wHit = workspace:Raycast(probePos, wDir * lookDist, mParams)
				local clearDist = wHit and (wHit.Position - probePos).Magnitude or lookDist
				local score = clearDist + 0.8 * wDir:Dot(targetBias)
				if score > bestClear then
					bestClear = score
					bestDir = wDir
				end
			end

			if nMag > 0.05 then
				local tangent = Pred.safeUnitXZ(dirH - nFlat * dirH:Dot(nFlat))
				if tangent.Magnitude > 0.5 and bestClear < lookDist * 0.75 then
					bestDir = Pred.safeUnitXZ(bestDir * 0.5 + tangent * 0.5)
				end
			end
			if bestDir.Magnitude > 0.5 then
				dirH = Pred.safeUnitXZ(dirH:Lerp(bestDir, 0.65))
			end
		end

		local stepDisp = dirH * (curSpeed * dtStep)
		local nextXZ = Pred.stepHorizontalWithWallSlide(curPos, stepDisp, mParams, 1)

		local nextY = curPos.Y
		if not tracker.isAirborne and not tracker.isClimbingOrSwim then
			local stepProbe = workspace:Raycast(Vector3.new(nextXZ.X, curPos.Y + 2.8, nextXZ.Z), Vector3.new(0, -6.5, 0), mParams)
			if stepProbe then
				local groundY = stepProbe.Position.Y + tracker.standingOffset
				local dy = groundY - curPos.Y
				if dy >= -2.6 and dy <= 2.6 then
					nextY = groundY
				end
			end
		end
		curPos = Vector3.new(nextXZ.X, nextY, nextXZ.Z)
	end

	return curPos
end

function Pred.updateAngular(pos, velXZ, shooterPos, dt)
	local ang = tracker.angular
	if not shooterPos then
		ang.omega = 0
		ang.omegaDot = 0
		ang.vRad = 0
		return
	end

	local radVec = Vector3.new(pos.X - shooterPos.X, 0, pos.Z - shooterPos.Z)
	local radDir, radDist = Pred.safeUnitXZ(radVec)
	if radDist < 1.2 then
		ang.omega = 0
		ang.omegaDot = 0
		ang.vRad = 0
		return
	end

	local tangDir = Vector3.new(-radDir.Z, 0, radDir.X)
	local vRad = velXZ:Dot(radDir)
	local vTang = velXZ:Dot(tangDir)
	local newOmega = math.clamp(vTang / math.max(3.5, radDist), -4.5, 4.5)

	local alpha = 1 - math.exp(-dt * 16)
	local prevOmega = ang.omega
	local rawDot = (newOmega - prevOmega) / math.max(dt, 1 / 120)
	ang.omega = prevOmega + (newOmega - prevOmega) * alpha
	ang.omegaDot = math.clamp(ang.omegaDot + (rawDot - ang.omegaDot) * (1 - math.exp(-dt * 10)), -10, 10)
	ang.vRad = ang.vRad + (vRad - ang.vRad) * alpha
	ang.lastShooterPos = shooterPos
end

function Pred.forecastAngularXZ(pos, t, shooterPos)
	if tracker.isStopped then
		return Vector3.new(pos.X, 0, pos.Z)
	end
	local ang = tracker.angular
	local sp = shooterPos or ang.lastShooterPos
	if not sp then
		local fb = Pred.clampVecXZ(tracker.parabolic.velXZ * t, tracker.walkCap * t)
		return Vector3.new(pos.X + fb.X, 0, pos.Z + fb.Z)
	end

	local radVec = Vector3.new(pos.X - sp.X, 0, pos.Z - sp.Z)
	local radDir, radDist = Pred.safeUnitXZ(radVec)
	if radDist < 1.8 then
		local fb = Pred.clampVecXZ(tracker.parabolic.velXZ * t, tracker.walkCap * t)
		return Vector3.new(pos.X + fb.X, 0, pos.Z + fb.Z)
	end

	local dTheta = math.clamp(ang.omega * t + 0.15 * ang.omegaDot * t * t, -1.15, 1.15)
	local closingScale = (ang.vRad < 0 and radDist < 20) and 0.85 or 1.0
	local predDist = math.max(1.2, radDist + ang.vRad * t * closingScale)
	local rotDir = Pred.rotateDirYaw(radDir, dTheta)

	local candXZ = Vector3.new(sp.X + rotDir.X * predDist, 0, sp.Z + rotDir.Z * predDist)
	local disp = Pred.clampVecXZ(Vector3.new(candXZ.X - pos.X, 0, candXZ.Z - pos.Z), tracker.walkCap * t)
	return Vector3.new(pos.X + disp.X, 0, pos.Z + disp.Z)
end

function Pred.updateCorner(velXZ, dt)
	local cState = tracker.corner
	local dir, spd = Pred.safeUnitXZ(velXZ)
	cState.speed = spd

	if spd < 1.2 or dir.Magnitude < 0.5 then
		cState.yawRate = cState.yawRate * math.exp(-dt * 16)
		return
	end

	if cState.lastDirXZ.Magnitude > 0.5 then
		local dot = math.clamp(cState.lastDirXZ:Dot(dir), -1, 1)
		local crossY = cState.lastDirXZ.X * dir.Z - cState.lastDirXZ.Z * dir.X
		local dYaw = math.atan2(crossY, dot)
		local instRate = math.clamp(dYaw / math.max(dt, 1 / 120), -6.5, 6.5)
		local alpha = 1 - math.exp(-dt * 14)
		cState.yawRate = cState.yawRate + (instRate - cState.yawRate) * alpha
	end
	cState.lastDirXZ = dir
end

function Pred.forecastCornerPath(pos, t, mParams, subSteps)
	if tracker.isStopped then
		return Vector3.new(pos.X, pos.Y, pos.Z)
	end
	local cState = tracker.corner
	local velXZ = tracker.parabolic.velXZ
	if velXZ.Magnitude < 0.5 then
		velXZ = tracker.kalman.velXZ
	end
	local dirH, speedH = Pred.safeUnitXZ(velXZ)
	if speedH < 0.8 then
		return Vector3.new(pos.X, pos.Y, pos.Z)
	end

	local steps = subSteps or 3
	local dtStep = t / steps
	local curPos = Vector3.new(pos.X, pos.Y, pos.Z)
	local curSpeed = math.min(speedH, tracker.walkCap)
	local yawRate = cState.yawRate

	for stepIdx = 1, steps do
		local decay = math.exp(-2.8 * ((stepIdx - 0.5) * dtStep))
		local turnAng = math.clamp(yawRate * dtStep * decay, -0.40, 0.40)
		if math.abs(turnAng) > 1e-3 then
			dirH = Pred.safeUnitXZ(Pred.rotateDirYaw(dirH, turnAng))
		end

		local lookDist = math.max(3.2, curSpeed * dtStep * 2.2)
		local probeOrigin = curPos + Vector3.new(0, 0.5, 0)
		local fwdHit = workspace:Raycast(probeOrigin, dirH * lookDist, mParams)
		if fwdHit then
			local bestDir = dirH
			local bestClear = 0
			for _, deg in ipairs({ 42, -42, 72, -72 }) do
				local wDir = Pred.safeUnitXZ(Pred.rotateDirYaw(dirH, math.rad(deg)))
				local wHit = workspace:Raycast(probeOrigin, wDir * lookDist, mParams)
				local clearDist = wHit and (wHit.Position - probeOrigin).Magnitude or lookDist
				if clearDist > bestClear then
					bestClear = clearDist
					bestDir = wDir
				end
			end
			if bestDir.Magnitude > 0.5 then
				dirH = Pred.safeUnitXZ(dirH:Lerp(bestDir, 0.72))
			end
		end

		local nextXZ = Pred.stepHorizontalWithWallSlide(curPos, dirH * (curSpeed * dtStep), mParams, 1)
		local nextY = curPos.Y
		if not tracker.isAirborne and not tracker.isClimbingOrSwim then
			local stepProbe = workspace:Raycast(Vector3.new(nextXZ.X, curPos.Y + 2.6, nextXZ.Z), Vector3.new(0, -6.0, 0), mParams)
			if stepProbe then
				local gY = stepProbe.Position.Y + tracker.standingOffset
				if math.abs(gY - curPos.Y) <= 2.6 then
					nextY = gY
				end
			end
		end
		curPos = Vector3.new(nextXZ.X, nextY, nextXZ.Z)
	end

	return curPos
end

function Pred.updateAdaptive()
	local aState = tracker.adaptive
	local cap = tracker.walkCap
	local ring = tracker.strafe.ring
	local n = #ring
	if n < 3 then
		aState.velXZ = tracker.parabolic.velXZ
		aState.accXZ = Vector3.zero
		aState.reversalDamp = 1.0
		return
	end

	local latestT = ring[n].t
	local sumW, sumVx, sumVz = 0, 0, 0
	local recentVx, recentVz, recentW = 0, 0, 0
	local olderVx, olderVz, olderW = 0, 0, 0

	for i = 2, n do
		local dtSeg = ring[i].t - ring[i - 1].t
		if dtSeg >= 0.008 and (latestT - ring[i].t) <= 0.24 then
			local age = latestT - ring[i].t
			local w = math.exp(-age / 0.09)
			local vx = (ring[i].pos.X - ring[i - 1].pos.X) / dtSeg
			local vz = (ring[i].pos.Z - ring[i - 1].pos.Z) / dtSeg
			local vClamped = Pred.clampVecXZ(Vector3.new(vx, 0, vz), cap)

			sumW = sumW + w
			sumVx = sumVx + vClamped.X * w
			sumVz = sumVz + vClamped.Z * w

			if age <= 0.075 then
				recentW = recentW + w
				recentVx = recentVx + vClamped.X * w
				recentVz = recentVz + vClamped.Z * w
			else
				olderW = olderW + w
				olderVx = olderVx + vClamped.X * w
				olderVz = olderVz + vClamped.Z * w
			end
		end
	end

	if sumW > 1e-4 then
		local avgV = Pred.clampVecXZ(Vector3.new(sumVx / sumW, 0, sumVz / sumW), cap)
		aState.velXZ = Pred.clampVecXZ(avgV * 0.50 + tracker.parabolic.velXZ * 0.50, cap)
	else
		aState.velXZ = tracker.parabolic.velXZ
	end

	if recentW > 1e-4 and olderW > 1e-4 then
		local vRec = Vector3.new(recentVx / recentW, 0, recentVz / recentW)
		local vOld = Vector3.new(olderVx / olderW, 0, olderVz / olderW)
		local recDir, recSpd = Pred.safeUnitXZ(vRec)
		local oldDir, oldSpd = Pred.safeUnitXZ(vOld)

		if recSpd > 1.5 and oldSpd > 1.5 and recDir:Dot(oldDir) < 0.30 then
			aState.velXZ = Pred.clampVecXZ(vRec * 0.45 + tracker.parabolic.velXZ * 0.55, cap)
			aState.accXZ = Vector3.zero
			aState.reversalDamp = 0.82
		else
			aState.accXZ = Pred.clampVecXZ((vRec - vOld) / 0.11, 20)
			aState.reversalDamp = 1.0
		end
	else
		aState.accXZ = Vector3.zero
		aState.reversalDamp = 1.0
	end
end

function Pred.forecastAdaptiveXZ(pos, t)
	if tracker.isStopped then
		return Vector3.new(pos.X, 0, pos.Z)
	end
	local aState = tracker.adaptive
	local tEff = t * aState.reversalDamp
	local disp = aState.velXZ * tEff + aState.accXZ * (0.20 * tEff * tEff)
	local clamped = Pred.clampVecXZ(disp, tracker.walkCap * t)
	return Vector3.new(pos.X + clamped.X, 0, pos.Z + clamped.Z)
end

function Pred.getAnglePriorWeights()
	local prof = tracker.angle
	local w = { 0.20, 0.18, 0.14, 0.12, 0.14, 0.08, 0.14 }
	if not CONFIG.PredAngleSmart then
		return w
	end

	if tracker.strafe.oscScore > 0.42 then
		w[3] = w[3] + 0.18
		w[7] = w[7] + 0.10
	end
	if math.abs(prof.angularRate) > 0.35 or (prof.crossing > 0.72 and prof.distXZ < 36) then
		w[5] = w[5] + 0.16
		w[3] = w[3] + 0.06
	end
	if prof.closing > 0.65 and prof.facingMe > 0.55 then
		w[4] = w[4] + 0.14
		w[1] = w[1] + 0.08
	end
	if math.abs(tracker.corner.yawRate) > 1.3 then
		w[6] = w[6] + 0.14
		w[7] = w[7] + 0.06
	end

	local sum = 0
	for i = 1, 7 do sum = sum + w[i] end
	for i = 1, 7 do w[i] = w[i] / sum end
	return w
end

function Pred.updateIMM(now, pos, shooterPos, mParams, isPacketStall)
	local imm = tracker.imm
	local forecasts = imm.forecasts

	local evalEntry = nil
	while #forecasts > 0 and forecasts[1].evalAt <= now do
		evalEntry = table.remove(forecasts, 1)
	end

	if evalEntry and not isPacketStall and (now - evalEntry.evalAt) <= 0.18 then
		local speedH = tracker.parabolic.velXZ.Magnitude
		local sigma = math.max(0.32, 0.24 + speedH * 0.024 + tracker.pingJitter * 1.4)
		local inv2Var = 0.5 / (sigma * sigma)
		local stay = 0.78
		local switchBudget = 1 - stay
		local priorW = Pred.getAnglePriorWeights()
		local mu = imm.mu

		local sum = 0
		local bestIdx, bestVal = 1, -1
		local nextMu = { 0, 0, 0, 0, 0, 0, 0 }
		for i = 1, 7 do
			local p = evalEntry.preds[i]
			local ex = pos.X - p.X
			local ez = pos.Z - p.Z
			local err2 = ex * ex + ez * ez
			local like = math.exp(-math.min(18, err2 * inv2Var)) + 0.004
			local mixed = stay * mu[i] + switchBudget * priorW[i]
			local u = like * mixed
			nextMu[i] = u
			sum = sum + u
		end

		if sum > 1e-8 then
			for i = 1, 7 do
				mu[i] = nextMu[i] / sum
				if mu[i] > bestVal then
					bestVal = mu[i]
					bestIdx = i
				end
			end
			imm.dominant = Pred.IMM_NAMES[bestIdx]
		end
	end

	if not isPacketStall then
		local h = CONFIG.PredImmEvalHorizon
		local p1 = Pred.forecastParabolicXZ(pos, h)
		local p2 = Pred.forecastKalmanXZ(pos, h)
		local p3 = Pred.forecastStrafeXZ(pos, h, shooterPos)
		local p4Full = Pred.forecastPursuitPath(pos, h, mParams, 2)
		local p4 = Vector3.new(p4Full.X, 0, p4Full.Z)
		local p5 = Pred.forecastAngularXZ(pos, h, shooterPos)
		local p6Full = Pred.forecastCornerPath(pos, h, mParams, 2)
		local p6 = Vector3.new(p6Full.X, 0, p6Full.Z)
		local p7 = Pred.forecastAdaptiveXZ(pos, h)

		table.insert(forecasts, {
			evalAt = now + h,
			preds = { p1, p2, p3, p4, p5, p6, p7 },
		})
		while #forecasts > 32 do
			table.remove(forecasts, 1)
		end
	end
end

function Pred.forecastByActiveMode(mode, pos, t, mParams, shooterPos, fullScan)
	if tracker.isStopped and not tracker.isAirborne and not tracker.isClimbingOrSwim then
		return Vector3.new(pos.X, pos.Y, pos.Z)
	end

	local subSteps = fullScan and 5 or 3
	if mode == "Kalman" then
		local targetXZ = Pred.forecastKalmanXZ(pos, t)
		local clampedXZ = Pred.stepHorizontalWithWallSlide(pos, Vector3.new(targetXZ.X - pos.X, 0, targetXZ.Z - pos.Z), mParams, 2)
		return Pred.solveVertical(pos, clampedXZ, tracker.kalman.velY, t, mParams)
	elseif mode == "Parabolic" then
		local targetXZ = Pred.forecastParabolicXZ(pos, t)
		local clampedXZ = Pred.stepHorizontalWithWallSlide(pos, Vector3.new(targetXZ.X - pos.X, 0, targetXZ.Z - pos.Z), mParams, 2)
		return Pred.solveVertical(pos, clampedXZ, tracker.parabolic.velY, t, mParams)
	elseif mode == "Strafe" then
		local targetXZ = Pred.forecastStrafeXZ(pos, t, shooterPos)
		local clampedXZ = Pred.stepHorizontalWithWallSlide(pos, Vector3.new(targetXZ.X - pos.X, 0, targetXZ.Z - pos.Z), mParams, 2)
		return Pred.solveVertical(pos, clampedXZ, tracker.kalman.velY, t, mParams)
	elseif mode == "Pursuit" then
		local pathPos = Pred.forecastPursuitPath(pos, t, mParams, subSteps)
		if tracker.isAirborne or tracker.isClimbingOrSwim then
			return Pred.solveVertical(pos, Vector3.new(pathPos.X, 0, pathPos.Z), tracker.kalman.velY, t, mParams)
		end
		return pathPos
	elseif mode == "Angular" then
		local targetXZ = Pred.forecastAngularXZ(pos, t, shooterPos)
		local clampedXZ = Pred.stepHorizontalWithWallSlide(pos, Vector3.new(targetXZ.X - pos.X, 0, targetXZ.Z - pos.Z), mParams, 2)
		return Pred.solveVertical(pos, clampedXZ, tracker.kalman.velY, t, mParams)
	elseif mode == "Corner" then
		local pathPos = Pred.forecastCornerPath(pos, t, mParams, subSteps)
		if tracker.isAirborne or tracker.isClimbingOrSwim then
			return Pred.solveVertical(pos, Vector3.new(pathPos.X, 0, pathPos.Z), tracker.kalman.velY, t, mParams)
		end
		return pathPos
	elseif mode == "Adaptive" then
		local targetXZ = Pred.forecastAdaptiveXZ(pos, t)
		local clampedXZ = Pred.stepHorizontalWithWallSlide(pos, Vector3.new(targetXZ.X - pos.X, 0, targetXZ.Z - pos.Z), mParams, 2)
		return Pred.solveVertical(pos, clampedXZ, tracker.kalman.velY, t, mParams)
	end

	local mu = tracker.imm.mu
	local sharp = {}
	local sSum = 0
	for i = 1, 7 do
		local w = mu[i] ^ 1.65
		sharp[i] = w
		sSum = sSum + w
	end
	for i = 1, 7 do
		sharp[i] = (sSum > 1e-6) and (sharp[i] / sSum) or mu[i]
	end

	local p1 = Pred.forecastParabolicXZ(pos, t)
	local p2 = Pred.forecastKalmanXZ(pos, t)
	local p3 = Pred.forecastStrafeXZ(pos, t, shooterPos)
	local p4Full = Pred.forecastPursuitPath(pos, t, mParams, fullScan and 4 or 2)
	local p5 = Pred.forecastAngularXZ(pos, t, shooterPos)
	local p6Full = Pred.forecastCornerPath(pos, t, mParams, fullScan and 4 or 2)
	local p7 = Pred.forecastAdaptiveXZ(pos, t)

	local blendX = sharp[1] * p1.X + sharp[2] * p2.X + sharp[3] * p3.X + sharp[4] * p4Full.X + sharp[5] * p5.X + sharp[6] * p6Full.X + sharp[7] * p7.X
	local blendZ = sharp[1] * p1.Z + sharp[2] * p2.Z + sharp[3] * p3.Z + sharp[4] * p4Full.Z + sharp[5] * p5.Z + sharp[6] * p6Full.Z + sharp[7] * p7.Z
	local dispXZ = Pred.clampVecXZ(Vector3.new(blendX - pos.X, 0, blendZ - pos.Z), tracker.walkCap * t)
	local clampedXZ = Pred.stepHorizontalWithWallSlide(pos, dispXZ, mParams, 2)

	return Pred.solveVertical(pos, clampedXZ, tracker.kalman.velY, t, mParams)
end

function Pred.solveFinalAim(extraLead, fullScan, allowCornerSweep, overrideOrigins)
	local murdChar = tracker.char
	local murdHRP = tracker.hrp
	if not murdChar or not murdHRP or not murdHRP.Parent then return end

	local mParams = getMapParams()
	local lParams = getLosParams()
	local pos = murdHRP.Position
	local origins = overrideOrigins or getShooterOriginsFast(true)
	local shooterPos = origins[1] or (ensureLocalState().hrp and ensureLocalState().hrp.Position)

	Pred.computeAngleProfile(shooterPos, pos, tracker.parabolic.velXZ, murdHRP.CFrame.LookVector)
	local t = math.clamp(tracker.leadTime * tracker.angle.leadScale + (extraLead or 0), CONFIG.PredMinLead, CONFIG.PredMaxLead)
	tracker.effectiveLead = t

	local mode = Pred.getActiveMode()
	tracker.activeMode = mode

	local rawPredPos = Pred.forecastByActiveMode(mode, pos, t, mParams, shooterPos, fullScan)
	tracker.predPos = rawPredPos

	local delta = rawPredPos - pos
	local chosenPos, chosenPart, chosenSource, foundLOS, sawInnocent = Pred.resolveTargetWithLOS(murdChar, delta, origins, lParams, allowCornerSweep)
	if not chosenPos then
		local fallbackPart = (tracker.isAirborne and murdHRP) or murdChar:FindFirstChild("UpperTorso") or murdHRP
		chosenPos = fallbackPart.Position + delta
		chosenPart = fallbackPart.Name
		chosenSource = fallbackPart
		foundLOS = false
		if #origins > 0 and isLineBlockedByInnocent(origins[1], chosenPos) then
			sawInnocent = true
		end
	end

	tracker.aimPos = chosenPos
	tracker.aimPart = chosenPart
	tracker.sourcePart = chosenSource
	tracker.hasLOS = foundLOS
	tracker.innocentBlocked = sawInnocent
	tracker.wallbangReady = (not foundLOS) and CONFIG.Wallbang and (not sawInnocent)
end

function Pred.update(dt)
	local murd = findMurderer()
	if not murd or not murd.Character or murd == localPlayer then
		if tracker.char then
			tracker.player = nil
			tracker.char = nil
			tracker.hrp = nil
			tracker.hum = nil
			tracker.predPos = nil
			tracker.aimPos = nil
			tracker.hasLOS = false
			tracker.innocentBlocked = false
			tracker.wallbangReady = false
			filterDirty = true
		end
		Pred.hideVisuals()
		return
	end

	local murdChar = murd.Character
	local murdHRP = (tracker.char == murdChar and tracker.hrp and tracker.hrp.Parent) and tracker.hrp or murdChar:FindFirstChild("HumanoidRootPart")
	local murdHum = (tracker.char == murdChar and tracker.hum and tracker.hum.Parent) and tracker.hum or murdChar:FindFirstChildOfClass("Humanoid")

	if not murdHRP or not murdHum or murdHum.Health <= 0 then
		tracker.hasLOS = false
		tracker.wallbangReady = false
		Pred.hideVisuals()
		return
	end

	local now = os.clock()
	local pos = murdHRP.Position
	if tracker.char ~= murdChar or not tracker.lastPos or dt <= 0 or dt > 0.35 or (pos - tracker.lastPos).Magnitude > 25 then
		Pred.resetTracker(murd, murdChar, murdHRP, murdHum, pos)
	end

	local safeDt = math.clamp(dt, 1 / 240, 0.12)
	tracker.frameCount = tracker.frameCount + 1
	tracker.settledFrames = tracker.settledFrames + 1

	local rawVel = murdHRP.AssemblyLinearVelocity
	local rawVelXZ = Vector3.new(rawVel.X, 0, rawVel.Z)
	if not tracker.lastSnapshotPos or (pos - tracker.lastSnapshotPos).Magnitude > 1e-4 then
		tracker.lastSnapshotPos = pos
		tracker.lastSnapshotTime = now
	end
	local stallAge = now - tracker.lastSnapshotTime
	local isPacketStall = (stallAge > 0.022 and stallAge < 0.12 and rawVelXZ.Magnitude > 2.5)

	local measuredSpd = rawVelXZ.Magnitude
	local humWalk = math.clamp(murdHum.WalkSpeed + 1.5, 16, CONFIG.PredMaxSpeed)
	tracker.walkCap = math.max(humWalk, math.min(measuredSpd + 1.0, CONFIG.PredMaxSpeed))

	local mParams = getMapParams()
	local floorProbe = workspace:Raycast(pos, VEC_DOWN_14, mParams)
	local humState = murdHum:GetState()
	local isClimbingOrSwim = humState == Enum.HumanoidStateType.Climbing or humState == Enum.HumanoidStateType.Swimming
	local exactStand = Pred.getExactStandingOffset(murdHRP, murdHum)
	local distAboveFloor = floorProbe and (pos.Y - floorProbe.Position.Y) or math.huge

	local isAirborne = false
	if not isClimbingOrSwim then
		if humState == Enum.HumanoidStateType.Freefall
			or humState == Enum.HumanoidStateType.Jumping
			or not floorProbe
			or distAboveFloor > (tracker.standingOffset + 0.72)
		then
			isAirborne = true
		elseif murdHum.FloorMaterial == Enum.Material.Air and math.abs(rawVel.Y) > 6.5 and distAboveFloor > (tracker.standingOffset + 0.30) then
			isAirborne = true
		end
	end

	tracker.isAirborne = isAirborne
	tracker.isClimbingOrSwim = isClimbingOrSwim
	tracker.isStopped = (not isAirborne) and (not isClimbingOrSwim)
		and rawVelXZ.Magnitude < 1.15
		and murdHum.MoveDirection.Magnitude < 0.08
		and (pos - tracker.lastPos).Magnitude < 0.08

	if not isAirborne and floorProbe and math.abs(rawVel.Y) < 2.0 then
		local measuredOffset = pos.Y - floorProbe.Position.Y
		if measuredOffset > 1.5 and measuredOffset < 5.5 then
			tracker.standingOffset = tracker.standingOffset * 0.75 + measuredOffset * 0.25
		else
			tracker.standingOffset = tracker.standingOffset * 0.8 + exactStand * 0.2
		end
	elseif isAirborne then
		tracker.standingOffset = tracker.standingOffset * 0.9 + exactStand * 0.1
	end

	if (tracker.frameCount % 4) == 1 then
		local rawPing = Pred.samplePing()
		local pingAlpha = 1 - math.exp(-safeDt * 4 * 5.5)
		tracker.pingJitter = tracker.pingJitter + (math.abs(rawPing - tracker.smoothPing) - tracker.pingJitter) * pingAlpha
		tracker.smoothPing = tracker.smoothPing + (rawPing - tracker.smoothPing) * pingAlpha

		local adaptiveInterp = CONFIG.PredInterpDelay + math.clamp(
			tracker.pingJitter * CONFIG.PredJitterScale + math.max(0, tracker.smoothPing - 0.14) * 0.12,
			0,
			0.075
		)
		tracker.leadTime = math.clamp(
			tracker.smoothPing * CONFIG.PredPingScale + adaptiveInterp,
			CONFIG.PredMinLead,
			CONFIG.PredMaxLead
		)
	end

	local myHRP = ensureLocalState().hrp
	local shooterPos = myHRP and myHRP.Position or nil

	Pred.updateKalman(pos, rawVelXZ, rawVel.Y, safeDt, isPacketStall, murdHum)
	Pred.updateParabolic(murdHum, rawVel)
	Pred.updateStrafe(now, pos, rawVelXZ)
	Pred.updatePursuit(murd, pos, tracker.parabolic.velXZ, murdHRP.CFrame.LookVector)
	Pred.updateAngular(pos, tracker.parabolic.velXZ, shooterPos, safeDt)
	Pred.updateCorner(tracker.parabolic.velXZ, safeDt)
	Pred.updateAdaptive()

	Pred.computeAngleProfile(shooterPos, pos, tracker.parabolic.velXZ, murdHRP.CFrame.LookVector)
	Pred.updateIMM(now, pos, shooterPos, mParams, isPacketStall)

	local settleConf = math.clamp(tracker.settledFrames / 4, 0, 1)
	local innovConf = math.clamp(1 - math.max(0, tracker.kalman.innovNorm - 2.2) * 0.20, 0.25, 1.0)
	local strafePenalty = (tracker.strafe.oscScore > 0.65 and tracker.angle.distXZ > 28) and 0.85 or 1.0
	tracker.predConfidence = settleConf * innovConf * strafePenalty
	tracker.lastPos = pos

	local hasGunNow = localHasGun()
	local doFullSweep = hasGunNow and CONFIG.AutoShoot and ((tracker.frameCount % 4) == 0)
	Pred.solveFinalAim(0, doFullSweep, false)

	local shouldShow = CONFIG.ShowPredictionDot and (not CONFIG.ShowPredOnlyWithGun or hasGunNow)
	if shouldShow then
		Pred.ensureVisuals()
		if predVisuals.dot and predVisuals.origin and tracker.aimPos and tracker.sourcePart then
			local col = tracker.hasLOS and CONFIG.PredReadyColor
				or (tracker.wallbangReady and CONFIG.PredWallbangColor or CONFIG.PredBlockedColor)
			predVisuals.origin.CFrame = CFrame.new(tracker.sourcePart.Position)
			predVisuals.dot.CFrame = CFrame.new(tracker.aimPos)
			if predVisuals.dot.Transparency ~= 0.15 then
				predVisuals.dot.Transparency = 0.15
				predVisuals.hl.Enabled = true
				predVisuals.bbg.Enabled = true
				predVisuals.beam.Enabled = true
			end

			if predVisuals.lastColor ~= col then
				predVisuals.lastColor = col
				predVisuals.dot.Color = col
				predVisuals.hl.FillColor = col
				predVisuals.label.TextColor3 = col
				predVisuals.beam.Color = ColorSequence.new(col)
			end

			local modeTag = (tracker.activeMode == "IMM") and ("IMM:" .. tracker.imm.dominant) or tracker.activeMode
			local angleTag = CONFIG.PredAngleSmart and (" [" .. tracker.angle.tag .. "]") or ""
			local stateTag = tracker.hasLOS and "" or (tracker.wallbangReady and " [WB]" or " [COV]")
			local nextText = string.format("◎ [%s]%s %s · %dms%s", modeTag, angleTag, tracker.aimPart, math.round(tracker.effectiveLead * 1000), stateTag)
			if predVisuals.lastText ~= nextText then
				predVisuals.lastText = nextText
				predVisuals.label.Text = nextText
			end
		end
	else
		Pred.hideVisuals()
	end
end

function Pred.cycleMode()
	local cur = Pred.getActiveMode()
	local idx = 1
	for i, name in ipairs(Pred.MODES) do
		if name == cur then
			idx = i
			break
		end
	end
	local nextMode = Pred.MODES[(idx % #Pred.MODES) + 1]
	CONFIG.PredictionMode = nextMode
	tracker.activeMode = nextMode
	notify("Prediction", "Method: " .. nextMode)
end

-- ============================================================================
-- 4. THROW-TRIGGERED MURDERER KNIFE DODGE LINES + LOCAL KNIFE WALLBANG
-- ============================================================================
local dodgeState = {
	aimStart = nil,
	aimEnd = nil,
	aimBeam = nil,
	pending = {},
	thrown = {},
}

local knifeWallbangState = {
	pending = {},
	active = {},
	lastThrowClock = 0,
	lastThrowDir = nil,
	lastHookHitAt = 0,
	delivering = false,
}

local function distToSegment(pt, a, b)
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 1e-6 then
		return (pt - a).Magnitude
	end
	local u = math.clamp((pt - a):Dot(ab) / lenSq, 0, 1)
	return (pt - (a + ab * u)).Magnitude
end

local function ensureKnifeAimLine()
	if dodgeState.aimStart and dodgeState.aimStart.Parent and dodgeState.aimEnd and dodgeState.aimEnd.Parent then
		return
	end
	if dodgeState.aimStart then dodgeState.aimStart:Destroy() end
	if dodgeState.aimEnd then dodgeState.aimEnd:Destroy() end

	local aimStart, att0 = makeBeamAnchor("ArethusaKnifeAimStart")
	local aimEnd, att1 = makeBeamAnchor("ArethusaKnifeAimEnd")

	local aimBeam = Instance.new("Beam")
	aimBeam.Name = "ArethusaKnifeAimBeam"
	aimBeam.Attachment0 = att0
	aimBeam.Attachment1 = att1
	aimBeam.FaceCamera = true
	aimBeam.LightEmission = 1
	aimBeam.Width0 = 0.09
	aimBeam.Width1 = 0.05
	aimBeam.Color = ColorSequence.new(CONFIG.KnifeWarnColor)
	aimBeam.Transparency = NumberSequence.new(0.45)
	aimBeam.Enabled = false
	aimBeam.Parent = aimStart

	dodgeState.aimStart = aimStart
	dodgeState.aimEnd = aimEnd
	dodgeState.aimBeam = aimBeam
end

local function hideKnifeAimLine()
	if dodgeState.aimBeam and dodgeState.aimBeam.Enabled then
		dodgeState.aimBeam.Enabled = false
	end
end

local function cleanupThrownKnife(entry)
	if entry.hl then entry.hl:Destroy() end
	if entry.originPart then entry.originPart:Destroy() end
	if entry.curPart then entry.curPart:Destroy() end
	if entry.endPart then entry.endPart:Destroy() end
	if entry.impactDot then entry.impactDot:Destroy() end
end

local function cleanupLocalKnife(entry)
	if entry.phantom then entry.phantom:Destroy() end
	if entry.originPart then entry.originPart:Destroy() end
	if entry.curPart then entry.curPart:Destroy() end
end

local function getProjectileRootAndPart(desc)
	if desc:IsA("BasePart") then
		local p = desc.Parent
		if p and (p:IsA("Model") or p:IsA("Tool")) and p ~= workspace and not p:FindFirstChildOfClass("Humanoid") then
			return p, desc
		end
		return desc, desc
	elseif desc:IsA("Model") then
		if desc:FindFirstChildOfClass("Humanoid") then
			return nil, nil
		end
		local bp = desc.PrimaryPart or desc:FindFirstChildWhichIsA("BasePart", true)
		return desc, bp
	end
	return nil, nil
end

local function disableKnifeCollisions(rootObj, basePart)
	if basePart and basePart:IsA("BasePart") and basePart.CanCollide then
		basePart.CanCollide = false
	end
	if rootObj and rootObj ~= basePart then
		for _, sub in ipairs(rootObj:GetDescendants()) do
			if sub:IsA("BasePart") and sub.CanCollide then
				sub.CanCollide = false
			end
		end
	end
end

local function findKnifeRayPlayerHit(origin, dir, maxDist, radius)
	local tParams = getTargetsParams()
	if #tParams.FilterDescendantsInstances == 0 then
		return nil, nil, nil
	end

	local rayHit = workspace:Raycast(origin, dir * maxDist, tParams)
	if rayHit and rayHit.Instance then
		local model = rayHit.Instance:FindFirstAncestorOfClass("Model")
		local p = model and Players:GetPlayerFromCharacter(model)
		if p and p ~= localPlayer and isAlive(p) then
			return rayHit.Instance, rayHit.Position, p
		end
	end

	local bestPart, bestPos, bestPlayer = nil, nil, nil
	local bestProj = math.huge
	for _, char in ipairs(tParams.FilterDescendantsInstances) do
		local model = char:IsA("Model") and char or nil
		local p = model and Players:GetPlayerFromCharacter(model)
		if p and p ~= localPlayer and isAlive(p) then
			local targetPart = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
			if targetPart and targetPart:IsA("BasePart") then
				local toTarget = targetPart.Position - origin
				local proj = toTarget:Dot(dir)
				if proj > 0 and proj <= maxDist and proj < bestProj then
					local closest = origin + dir * proj
					if (targetPart.Position - closest).Magnitude <= radius then
						bestProj = proj
						bestPart = targetPart
						bestPos = targetPart.Position
						bestPlayer = p
					end
				end
			end
		end
	end

	return bestPart, bestPos, bestPlayer
end

local function findKnifePlayerHit(stepFrom, stepTo, radius)
	local tParams = getTargetsParams()
	if #tParams.FilterDescendantsInstances == 0 then
		return nil, nil, nil
	end

	local seg = stepTo - stepFrom
	if seg.Magnitude > 0.01 then
		local directHit = workspace:Raycast(stepFrom, seg, tParams)
		if directHit and directHit.Instance then
			local model = directHit.Instance:FindFirstAncestorOfClass("Model")
			local p = model and Players:GetPlayerFromCharacter(model)
			if p and p ~= localPlayer and isAlive(p) then
				return directHit.Instance, directHit.Position, p
			end
		end
	end

	local ovParams = getTargetsOverlapParams()
	if ovParams and workspace.GetPartBoundsInRadius then
		local ok, hits = pcall(function()
			return workspace:GetPartBoundsInRadius(stepTo, radius, ovParams)
		end)
		if ok and hits and #hits > 0 then
			for _, part in ipairs(hits) do
				local model = part:FindFirstAncestorOfClass("Model")
				local p = model and Players:GetPlayerFromCharacter(model)
				if p and p ~= localPlayer and isAlive(p) then
					return part, part.Position, p
				end
			end
		end
	end

	return nil, nil, nil
end

local function findKnifeConfirmPeekCFrame(hitPos, mParams, lParams)
	local dist = CONFIG.KnifePeekDist
	for _, yOff in ipairs({0.5, 3.0}) do
		for step = 0, 11 do
			local ang = (step / 12) * (math.pi * 2)
			local cand = Vector3.new(
				hitPos.X + math.cos(ang) * dist,
				hitPos.Y + yOff,
				hitPos.Z + math.sin(ang) * dist
			)
			local clearBody = workspace:Raycast(cand + Vector3.new(0, 3.5, 0), Vector3.new(0, -4.0, 0), mParams) == nil
			if clearBody
				and workspace:Raycast(cand, hitPos - cand, lParams) == nil
				and workspace:Raycast(hitPos, cand - hitPos, mParams) == nil
			then
				return CFrame.lookAt(cand, Vector3.new(hitPos.X, cand.Y, hitPos.Z))
			end
		end
	end
	return nil
end

local function fireMM2KnifeEvents(knife, hitPart)
	if not knife or not hitPart or not hitPart.Parent then return end
	local events = knife:FindFirstChild("Events")
	if events then
		local ks = events:FindFirstChild("KnifeStabbed")
		if ks and ks:IsA("RemoteEvent") then
			pcall(function() ks:FireServer() end)
		end
		local ht = events:FindFirstChild("HandleTouched")
		if ht and ht:IsA("RemoteEvent") then
			pcall(function() ht:FireServer(hitPart) end)
		end
	end
	local stab = knife:FindFirstChild("Stab")
	if stab and stab:IsA("RemoteEvent") then
		pcall(function() stab:FireServer("Down") end)
	end
end

local function deliverLocalKnifeHit(entry, hitPart, hitPlayer, hitPos)
	local ls = ensureLocalState()
	local myChar, myHRP, myHum = ls.char, ls.hrp, ls.hum
	if not myChar or not myHRP or not myHum or myHum.Health <= 0 then return end

	local mParams = getMapParams()
	local behindWall = workspace:Raycast(myHRP.Position, hitPos - myHRP.Position, mParams) ~= nil

	local knife = myChar:FindFirstChild("Knife")
	local knifeHandle = knife and knife:FindFirstChild("Handle")
	local realPart = (entry and entry.part and entry.part.Parent) and entry.part or nil

	if realPart then
		pcall(function()
			realPart.CFrame = hitPart.CFrame
			realPart.AssemblyLinearVelocity = Vector3.zero
			realPart.AssemblyAngularVelocity = Vector3.zero
		end)
		if firetouchinterest then
			pcall(function()
				firetouchinterest(hitPart, realPart, 0)
				firetouchinterest(hitPart, realPart, 1)
			end)
		end
	end

	fireMM2KnifeEvents(knife, hitPart)
	if knifeHandle and firetouchinterest then
		pcall(function()
			firetouchinterest(hitPart, knifeHandle, 0)
			firetouchinterest(hitPart, knifeHandle, 1)
		end)
	end

	if behindWall and CONFIG.KnifeWallbangPeek and not knifeWallbangState.delivering then
		local peekCF = findKnifeConfirmPeekCFrame(hitPos, mParams, getLosParams())
		if peekCF then
			knifeWallbangState.delivering = true
			task.spawn(function()
				local savedCF = myHRP.CFrame
				if myHum.Sit then
					myHum.Sit = false
				end

				local holding = true
				local holdConn = RunService.Heartbeat:Connect(function()
					if holding and myHRP and myHRP.Parent then
						myHRP.AssemblyLinearVelocity = Vector3.zero
						myHRP.AssemblyAngularVelocity = Vector3.zero
						myHRP.CFrame = peekCF
					end
				end)
				task.delay(0.4, function()
					holding = false
				end)

				local syncWait = math.clamp(CONFIG.KnifePeekWait + tracker.pingJitter * 0.4, 0.055, 0.105)
				pcall(function()
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.CFrame = peekCF
					task.wait(syncWait)

					if hitPart and hitPart.Parent and isAlive(hitPlayer) then
						local activeKnife = myChar and myChar:FindFirstChild("Knife")
						local activeHandle = activeKnife and activeKnife:FindFirstChild("Handle")
						fireMM2KnifeEvents(activeKnife, hitPart)
						if activeHandle and firetouchinterest then
							firetouchinterest(hitPart, activeHandle, 0)
							firetouchinterest(hitPart, activeHandle, 1)
						end
						if realPart and realPart.Parent and firetouchinterest then
							realPart.CFrame = hitPart.CFrame
							firetouchinterest(hitPart, realPart, 0)
							firetouchinterest(hitPart, realPart, 1)
						end
					end
					RunService.Heartbeat:Wait()
					RunService.Heartbeat:Wait()
				end)

				holding = false
				holdConn:Disconnect()
				if myHRP and myHRP.Parent then
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.AssemblyAngularVelocity = Vector3.zero
					myHRP.CFrame = savedCF
				end
				knifeWallbangState.delivering = false
			end)
		end
	end

	notify("Knife", string.format("Hit %s%s", hitPlayer.DisplayName, behindWall and " [WALLBANG]" or ""))
end

local function promoteLocalKnife(rootObj, basePart, spawnPos, initialDir, initialSpeed)
	if knifeWallbangState.active[rootObj] then return end
	if not basePart or not basePart.Parent then return end

	disableKnifeCollisions(rootObj, basePart)

	local curPos = basePart.Position
	local dir = initialDir
	if not dir or dir.Magnitude < 0.1 then
		local d = curPos - (spawnPos or curPos)
		if d.Magnitude > 0.15 then
			dir = d.Unit
		elseif knifeWallbangState.lastThrowDir and (os.clock() - knifeWallbangState.lastThrowClock) < 0.6 then
			dir = knifeWallbangState.lastThrowDir
		elseif camera then
			dir = camera.CFrame.LookVector
		else
			dir = basePart.CFrame.LookVector
		end
	else
		dir = dir.Unit
	end

	local originPart, att0 = makeBeamAnchor("ArethusaLocalKnifeOrigin")
	local curPart, att1 = makeBeamAnchor("ArethusaLocalKnifeCur")
	originPart.CFrame = CFrame.new(spawnPos or curPos)
	curPart.CFrame = CFrame.new(curPos)

	local pierceBeam = Instance.new("Beam")
	pierceBeam.Name = "ArethusaLocalKnifeBeam"
	pierceBeam.Attachment0 = att0
	pierceBeam.Attachment1 = att1
	pierceBeam.FaceCamera = true
	pierceBeam.LightEmission = 1
	pierceBeam.Width0 = 0.12
	pierceBeam.Width1 = 0.22
	pierceBeam.Color = ColorSequence.new(CONFIG.LocalKnifePierceColor)
	pierceBeam.Transparency = NumberSequence.new(0.15)
	pierceBeam.Parent = originPart

	local now = os.clock()
	knifeWallbangState.active[rootObj] = {
		root = rootObj,
		part = basePart,
		phantom = nil,
		origin = spawnPos or curPos,
		curPos = curPos,
		dir = dir,
		speed = math.clamp(initialSpeed or CONFIG.KnifeFlightSpeed, 55, 220),
		traveled = 0,
		spawnedAt = now,
		originPart = originPart,
		curPart = curPart,
		beam = pierceBeam,
		serverLost = false,
	}
end

local function promoteThrownKnife(rootObj, basePart, spawnPos, initialDir)
	if dodgeState.thrown[rootObj] then return end
	if not basePart or not basePart.Parent then return end

	local curPos = basePart.Position
	local originPos = spawnPos or curPos

	local murd = cachedMurd
	local murdChar = murd and murd.Character
	local murdStart = nil
	if murdChar then
		local rHand = murdChar:FindFirstChild("RightHand") or murdChar:FindFirstChild("Right Arm")
		local head = murdChar:FindFirstChild("Head")
		local hrp = murdChar:FindFirstChild("HumanoidRootPart")
		murdStart = (rHand and rHand.Position) or (head and head.Position) or (hrp and hrp.Position)
		if murdStart and (originPos - murdStart).Magnitude <= 8.5 then
			originPos = murdStart
		end
	end

	local dir = initialDir
	if not dir or dir.Magnitude < 0.1 then
		local delta = curPos - originPos
		if delta.Magnitude > 0.15 then
			dir = delta.Unit
		elseif murdChar and murdChar:FindFirstChild("HumanoidRootPart") then
			dir = murdChar.HumanoidRootPart.CFrame.LookVector
		else
			dir = basePart.CFrame.LookVector
		end
	else
		dir = dir.Unit
	end

	local originPart, attOrigin = makeBeamAnchor("ArethusaThrownOrigin")
	local curPart, attCur = makeBeamAnchor("ArethusaThrownCur")
	local endPart, attEnd = makeBeamAnchor("ArethusaThrownEnd")

	originPart.CFrame = CFrame.new(originPos)
	curPart.CFrame = CFrame.new(curPos)

	local trailBeam = Instance.new("Beam")
	trailBeam.Name = "ArethusaThrownTrail"
	trailBeam.Attachment0 = attOrigin
	trailBeam.Attachment1 = attCur
	trailBeam.FaceCamera = true
	trailBeam.LightEmission = 1
	trailBeam.Width0 = 0.10
	trailBeam.Width1 = 0.18
	trailBeam.Color = ColorSequence.new(CONFIG.KnifeTrailColor, CONFIG.KnifeWarnColor)
	trailBeam.Transparency = NumberSequence.new(0.28)
	trailBeam.Parent = originPart

	local fwdBeam = Instance.new("Beam")
	fwdBeam.Name = "ArethusaThrownBeam"
	fwdBeam.Attachment0 = attCur
	fwdBeam.Attachment1 = attEnd
	fwdBeam.FaceCamera = true
	fwdBeam.LightEmission = 1
	fwdBeam.Width0 = 0.24
	fwdBeam.Width1 = 0.14
	fwdBeam.Color = ColorSequence.new(CONFIG.KnifeWarnColor)
	fwdBeam.Transparency = NumberSequence.new(0.06)
	fwdBeam.Parent = curPart

	local impactDot = Instance.new("Part")
	impactDot.Name = "ArethusaThrownImpact"
	impactDot.Shape = Enum.PartType.Ball
	impactDot.Material = Enum.Material.Neon
	impactDot.Color = CONFIG.KnifeWarnColor
	impactDot.Transparency = 0.25
	impactDot.Size = Vector3.new(0.55, 0.55, 0.55)
	impactDot.Anchored = true
	impactDot.CanCollide = false
	impactDot.CanTouch = false
	impactDot.CanQuery = false
	impactDot.CastShadow = false
	impactDot.Parent = workspace

	local bbg = Instance.new("BillboardGui")
	bbg.Name = "ArethusaThrownTag"
	bbg.Adornee = basePart
	bbg.AlwaysOnTop = true
	bbg.Size = UDim2.fromOffset(120, 20)
	bbg.StudsOffsetWorldSpace = Vector3.new(0, 1.3, 0)
	bbg.Parent = curPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextColor3 = CONFIG.KnifeWarnColor
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.TextStrokeTransparency = 0.15
	lbl.Text = "KNIFE"
	lbl.Parent = bbg

	local hl = Instance.new("Highlight")
	hl.Name = "ArethusaThrownHL"
	hl.Adornee = rootObj
	hl.FillColor = CONFIG.KnifeWarnColor
	hl.OutlineColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0.2
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = basePart

	local now = os.clock()
	dodgeState.thrown[rootObj] = {
		root = rootObj,
		part = basePart,
		throwOrigin = originPos,
		lastPos = curPos,
		dir = dir,
		spawnedAt = now,
		lastMoveAt = now,
		originPart = originPart,
		curPart = curPart,
		endPart = endPart,
		impactDot = impactDot,
		trailBeam = trailBeam,
		fwdBeam = fwdBeam,
		lbl = lbl,
		hl = hl,
		wasInDanger = false,
	}
end

local function isCandidateKnife(desc, rootObj, basePart, ls)
	if string.sub(desc.Name, 1, 8) == "Arethusa" or desc.Name == "GunDrop" or desc.Name == "Trap" then
		return false
	end
	if string.sub(rootObj.Name, 1, 8) == "Arethusa" or rootObj.Name == "GunDrop" or rootObj.Name == "Trap" then
		return false
	end
	if basePart.Size.Magnitude > 16 then
		return false
	end

	local parentModel = basePart:FindFirstAncestorOfClass("Model")
	if parentModel and parentModel:FindFirstChildOfClass("Humanoid") then
		return false
	end
	if basePart:FindFirstAncestorOfClass("Backpack") or basePart:FindFirstAncestorOfClass("Accessory") or basePart:FindFirstAncestorOfClass("Camera") then
		return false
	end

	local nameLower = string.lower(desc.Name)
	local rootLower = string.lower(rootObj.Name)
	local parentLower = desc.Parent and string.lower(desc.Parent.Name) or ""
	local isKnifeNamed = string.find(nameLower, "knife", 1, true)
		or string.find(nameLower, "blade", 1, true)
		or string.find(nameLower, "throw", 1, true)
		or string.find(nameLower, "dagger", 1, true)
		or string.find(rootLower, "knife", 1, true)
		or string.find(rootLower, "blade", 1, true)
		or string.find(rootLower, "throw", 1, true)
		or string.find(parentLower, "throw", 1, true)

	if not isKnifeNamed then
		for _, gunToken in ipairs({"bullet", "beam", "ray", "laser", "tracer", "shot"}) do
			if string.find(nameLower, gunToken, 1, true) or string.find(rootLower, gunToken, 1, true) then
				return false
			end
		end
	end

	local nearMe = ls.hrp and (basePart.Position - ls.hrp.Position).Magnitude <= 18
	local murd = cachedMurd
	local murdHRP = murd and murd.Character and murd.Character:FindFirstChild("HumanoidRootPart")
	local nearMurd = murdHRP and (basePart.Position - murdHRP.Position).Magnitude <= 20

	return isKnifeNamed or nearMurd or (ls.hasKnife and nearMe)
end

local function tryTrackThrownKnife(desc)
	task.defer(function()
		if not scriptActive or not desc or not desc.Parent then return end
		local rootObj, basePart = getProjectileRootAndPart(desc)
		if not rootObj or not basePart or not basePart.Parent then return end

		local ls = ensureLocalState()
		if not isCandidateKnife(desc, rootObj, basePart, ls) then return end

		local nearMe = ls.hrp and (basePart.Position - ls.hrp.Position).Magnitude <= 18
		local iAmMurd = ls.hasKnife or (cachedMurd == localPlayer)

		if iAmMurd and nearMe then
			if not CONFIG.KnifeWallbang then return end
			if (os.clock() - knifeWallbangState.lastHookHitAt) < 0.12 then return end
			if knifeWallbangState.active[rootObj] or knifeWallbangState.pending[rootObj] then return end

			disableKnifeCollisions(rootObj, basePart)
			local vel = basePart.AssemblyLinearVelocity
			local fallbackOrigin = (ls.rightHand and ls.rightHand.Position) or (ls.hrp and ls.hrp.Position) or basePart.Position
			if not basePart.Anchored and vel.Magnitude > 12 then
				promoteLocalKnife(rootObj, basePart, fallbackOrigin, vel.Unit, vel.Magnitude)
			else
				knifeWallbangState.pending[rootObj] = {
					root = rootObj,
					part = basePart,
					spawnPos = basePart.Position,
					fallbackOrigin = fallbackOrigin,
					spawnTime = os.clock(),
				}
			end
			return
		end

		if not CONFIG.ShowThrownKnifeLine or iAmMurd then return end
		if dodgeState.thrown[rootObj] or dodgeState.pending[rootObj] then return end

		local vel = basePart.AssemblyLinearVelocity
		if not basePart.Anchored and vel.Magnitude > 12 then
			promoteThrownKnife(rootObj, basePart, basePart.Position, vel.Unit)
		else
			dodgeState.pending[rootObj] = {
				root = rootObj,
				part = basePart,
				spawnPos = basePart.Position,
				spawnTime = os.clock(),
			}
		end
	end)
end

local function updateLocalKnives(dt)
	if next(knifeWallbangState.pending) == nil and next(knifeWallbangState.active) == nil then
		return
	end

	local now = os.clock()
	local safeDt = math.clamp(dt, 1 / 240, 0.08)

	for rootObj, pend in pairs(knifeWallbangState.pending) do
		local part = pend.part
		if not rootObj.Parent or not part or not part.Parent or (now - pend.spawnTime) > 0.35 then
			knifeWallbangState.pending[rootObj] = nil
		else
			local curPos = part.Position
			local vel = part.AssemblyLinearVelocity
			local disp = curPos - pend.spawnPos
			if vel.Magnitude > 10 then
				knifeWallbangState.pending[rootObj] = nil
				promoteLocalKnife(rootObj, part, pend.fallbackOrigin, vel.Unit, vel.Magnitude)
			elseif disp.Magnitude > 0.30 then
				knifeWallbangState.pending[rootObj] = nil
				promoteLocalKnife(rootObj, part, pend.fallbackOrigin, disp.Unit, disp.Magnitude / math.max(0.016, now - pend.spawnTime))
			elseif (now - pend.spawnTime) > 0.08 and knifeWallbangState.lastThrowDir and (now - knifeWallbangState.lastThrowClock) < 0.6 then
				knifeWallbangState.pending[rootObj] = nil
				promoteLocalKnife(rootObj, part, pend.fallbackOrigin, knifeWallbangState.lastThrowDir, CONFIG.KnifeFlightSpeed)
			end
		end
	end

	for rootObj, entry in pairs(knifeWallbangState.active) do
		if entry.traveled >= CONFIG.KnifeMaxRange or (now - entry.spawnedAt) > 2.8 then
			cleanupLocalKnife(entry)
			knifeWallbangState.active[rootObj] = nil
		else
			local prevPos = entry.curPos
			local part = entry.part
			local realAlive = (not entry.serverLost) and rootObj and rootObj.Parent and part and part.Parent

			if realAlive then
				disableKnifeCollisions(entry.root, part)
				local vel = part.AssemblyLinearVelocity
				local disp = part.Position - prevPos

				if vel.Magnitude > 12 then
					entry.dir = vel.Unit
					entry.speed = math.clamp(vel.Magnitude, 55, 220)
					entry.curPos = part.Position
				elseif disp.Magnitude > 0.15 then
					entry.dir = disp.Unit
					entry.speed = math.clamp(disp.Magnitude / safeDt, 55, 220)
					entry.curPos = part.Position
				else
					entry.serverLost = true
				end
			else
				entry.serverLost = true
			end

			if entry.serverLost then
				local stepDist = entry.speed * safeDt
				entry.curPos = prevPos + entry.dir * stepDist
				if not entry.phantom then
					local p = Instance.new("Part")
					p.Name = "ArethusaLocalKnifeProxy"
					p.Shape = Enum.PartType.Ball
					p.Material = Enum.Material.Neon
					p.Color = CONFIG.LocalKnifePierceColor
					p.Size = Vector3.new(0.45, 0.45, 1.3)
					p.Anchored = true
					p.CanCollide = false
					p.CanTouch = false
					p.CanQuery = false
					p.CastShadow = false
					p.Parent = workspace
					entry.phantom = p
				end
				entry.phantom.CFrame = CFrame.lookAt(entry.curPos, entry.curPos + entry.dir)
			end

			entry.traveled = entry.traveled + (entry.curPos - prevPos).Magnitude
			entry.originPart.CFrame = CFrame.new(entry.origin)
			entry.curPart.CFrame = CFrame.new(entry.curPos)

			local hitPart, hitPos, hitPlayer = findKnifePlayerHit(prevPos, entry.curPos, CONFIG.KnifeHitRadius)
			if hitPart and hitPlayer then
				deliverLocalKnifeHit(entry, hitPart, hitPlayer, hitPos or hitPart.Position)
				cleanupLocalKnife(entry)
				knifeWallbangState.active[rootObj] = nil
			end
		end
	end
end

local function updateKnifeLines(dt)
	updateLocalKnives(dt)

	local hasPending = next(dodgeState.pending) ~= nil
	local hasThrown = next(dodgeState.thrown) ~= nil
	if not CONFIG.ShowKnifeAimLine and not hasPending and not hasThrown then
		hideKnifeAimLine()
		return
	end

	local now = os.clock()
	local myHRP = ensureLocalState().hrp
	local mParams = getMapParams()

	if hasPending then
		for rootObj, pend in pairs(dodgeState.pending) do
			local part = pend.part
			if not rootObj.Parent or not part or not part.Parent or (now - pend.spawnTime) > 0.38 then
				dodgeState.pending[rootObj] = nil
			else
				local curPos = part.Position
				local vel = part.AssemblyLinearVelocity
				local disp = curPos - pend.spawnPos
				if vel.Magnitude > 10 then
					dodgeState.pending[rootObj] = nil
					promoteThrownKnife(rootObj, part, pend.spawnPos, vel.Unit)
				elseif disp.Magnitude > 0.45 then
					dodgeState.pending[rootObj] = nil
					promoteThrownKnife(rootObj, part, pend.spawnPos, disp.Unit)
				end
			end
		end
	end

	if CONFIG.ShowKnifeAimLine and tracker.char and tracker.hrp and tracker.hrp.Parent and tracker.char:FindFirstChild("Knife") then
		ensureKnifeAimLine()
		local head = tracker.char:FindFirstChild("Head")
		local origin = head and head.Position or (tracker.hrp.Position + Vector3.new(0, 1.5, 0))
		local dir = tracker.hrp.CFrame.LookVector
		local hit = workspace:Raycast(origin, dir * CONFIG.KnifeLineRange, mParams)
		local endPos = hit and hit.Position or (origin + dir * CONFIG.KnifeLineRange)

		dodgeState.aimStart.CFrame = CFrame.new(origin)
		dodgeState.aimEnd.CFrame = CFrame.new(endPos)

		local inDanger = myHRP and distToSegment(myHRP.Position, origin, endPos) <= CONFIG.DangerProximity
		dodgeState.aimBeam.Width0 = inDanger and 0.22 or 0.09
		dodgeState.aimBeam.Width1 = inDanger and 0.14 or 0.04
		dodgeState.aimBeam.Transparency = NumberSequence.new(inDanger and 0.08 or 0.50)
		dodgeState.aimBeam.Enabled = true
	else
		hideKnifeAimLine()
	end

	if hasThrown then
		for rootObj, entry in pairs(dodgeState.thrown) do
			local part = entry.part
			if not rootObj.Parent or not part or not part.Parent or (now - entry.spawnedAt) > 3.5 then
				cleanupThrownKnife(entry)
				dodgeState.thrown[rootObj] = nil
			else
				local curPos = part.Position
				local vel = part.AssemblyLinearVelocity
				local disp = curPos - entry.lastPos
				entry.lastPos = curPos

				if vel.Magnitude > 8 then
					entry.dir = vel.Unit
					entry.lastMoveAt = now
				elseif disp.Magnitude > 0.08 then
					entry.dir = entry.dir:Lerp(disp.Unit, 0.75).Unit
					entry.lastMoveAt = now
				end

				if (now - entry.lastMoveAt) > 0.28 then
					cleanupThrownKnife(entry)
					dodgeState.thrown[rootObj] = nil
				else
					local hit = workspace:Raycast(curPos, entry.dir * CONFIG.KnifeLineRange, mParams)
					local endPos = hit and hit.Position or (curPos + entry.dir * CONFIG.KnifeLineRange)

					entry.originPart.CFrame = CFrame.new(entry.throwOrigin)
					entry.curPart.CFrame = CFrame.new(curPos)
					entry.endPart.CFrame = CFrame.new(endPos)
					entry.impactDot.CFrame = CFrame.new(endPos)

					local dFwd = myHRP and distToSegment(myHRP.Position, curPos, endPos) or 999
					local dTrail = myHRP and distToSegment(myHRP.Position, entry.throwOrigin, curPos) or 999
					local minDist = math.min(dFwd, dTrail)
					local inDanger = minDist <= CONFIG.DangerProximity

					if inDanger then
						local pulse = 0.5 + 0.5 * math.sin(now * 24)
						local warnCol = CONFIG.KnifeWarnColor:Lerp(CONFIG.KnifeDangerColor, pulse)
						entry.fwdBeam.Color = ColorSequence.new(warnCol)
						entry.impactDot.Color = warnCol
						entry.lbl.TextColor3 = warnCol
						entry.lbl.Text = string.format("DODGE! %.1fm", minDist)
						if not entry.wasInDanger then
							entry.wasInDanger = true
							entry.fwdBeam.Width0 = 0.34
							entry.fwdBeam.Width1 = 0.24
							entry.fwdBeam.Transparency = NumberSequence.new(0.02)
							entry.trailBeam.Width0 = 0.16
							entry.trailBeam.Width1 = 0.28
							entry.impactDot.Size = Vector3.new(0.85, 0.85, 0.85)
						end
					elseif entry.wasInDanger then
						entry.wasInDanger = false
						entry.fwdBeam.Width0 = 0.22
						entry.fwdBeam.Width1 = 0.12
						entry.fwdBeam.Color = ColorSequence.new(CONFIG.KnifeWarnColor)
						entry.fwdBeam.Transparency = NumberSequence.new(0.08)
						entry.trailBeam.Width0 = 0.10
						entry.trailBeam.Width1 = 0.16
						entry.impactDot.Color = CONFIG.KnifeWarnColor
						entry.impactDot.Size = Vector3.new(0.55, 0.55, 0.55)
						entry.lbl.TextColor3 = CONFIG.KnifeWarnColor
						entry.lbl.Text = "KNIFE"
					end
				end
			end
		end
	end
end

-- ============================================================================
-- 5. ZERO-LAG PERSISTENT ESP CACHE (HIGHLIGHT + ROLE TAG)
-- ============================================================================
local espCache = {}

local function getBillboardAnchor(char, cached)
	local head = (cached and cached.head and cached.head.Parent == char) and cached.head or char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		if cached then cached.head = head end
		return head, Vector3.new(0, 2.3, 0)
	end
	local hrp = (cached and cached.hrp and cached.hrp.Parent == char) and cached.hrp or char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		if cached then cached.hrp = hrp end
		return hrp, Vector3.new(0, 3.6, 0)
	end
	return char, Vector3.new(0, 3.8, 0)
end

local function getOrCreatePlayerESP(char)
	if not char or not char.Parent then
		return nil
	end
	local cached = espCache[char]
	if cached and cached.hl and cached.hl.Parent and cached.bbg and cached.bbg.Parent then
		return cached
	end

	for _, name in ipairs({"ArethusaHL", "ArethusaTag", "ArethusaBox"}) do
		local old = char:FindFirstChild(name)
		if old then old:Destroy() end
	end

	local hl = Instance.new("Highlight")
	hl.Name = "ArethusaHL"
	hl.Adornee = char
	hl.FillTransparency = CONFIG.HighlightFillTransparency
	hl.OutlineTransparency = CONFIG.HighlightOutlineTransparency
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = char

	local adornee, worldOffset = getBillboardAnchor(char, nil)
	local bbg = Instance.new("BillboardGui")
	bbg.Name = "ArethusaTag"
	bbg.Adornee = adornee
	bbg.AlwaysOnTop = true
	bbg.Size = UDim2.fromOffset(250, 24)
	bbg.StudsOffset = Vector3.zero
	bbg.StudsOffsetWorldSpace = worldOffset
	bbg.Enabled = false
	bbg.Parent = char

	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.Font = Enum.Font.GothamBold
	tl.TextSize = 14
	tl.TextWrapped = false
	tl.TextStrokeColor3 = Color3.new(0, 0, 0)
	tl.TextStrokeTransparency = 0.15
	tl.Parent = bbg

	cached = {
		hl = hl,
		bbg = bbg,
		tl = tl,
		role = "",
		lastText = "",
		head = char:FindFirstChild("Head"),
		hrp = char:FindFirstChild("HumanoidRootPart"),
	}
	espCache[char] = cached
	return cached
end

local function removePlayerESP(char)
	local cached = espCache[char]
	if cached then
		if cached.hl then cached.hl:Destroy() end
		if cached.bbg then cached.bbg:Destroy() end
		espCache[char] = nil
	end
end

local function syncRoles()
	rolesDirty = false
	local murd, sher, hero = refreshRoles()
	local ls = ensureLocalState()
	local myHRP = ls.hrp
	local iHaveGun = ls.hasGun

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer and p.Character then
			local char = p.Character
			local cached = getOrCreatePlayerESP(char)
			if cached then
				local adornee, worldOffset = getBillboardAnchor(char, cached)
				if cached.bbg.Adornee ~= adornee then
					cached.bbg.Adornee = adornee
					cached.bbg.StudsOffsetWorldSpace = worldOffset
				end

				local newRole = (p == murd and "MURDERER")
					or (p == hero and "HERO")
					or (p == sher and "SHERIFF")
					or "INNOCENT"

				local hrp = (cached.hrp and cached.hrp.Parent == char) and cached.hrp or char:FindFirstChild("HumanoidRootPart")
				cached.hrp = hrp
				local distStr = (myHRP and hrp) and string.format(" · %dm", math.round((hrp.Position - myHRP.Position).Magnitude)) or ""

				if cached.role ~= newRole then
					cached.role = newRole
					if newRole == "MURDERER" then
						local col = Color3.fromRGB(255, 30, 30)
						cached.hl.FillColor = col
						cached.hl.OutlineColor = col
						cached.tl.TextColor3 = col
						cached.bbg.Enabled = true
					elseif newRole == "HERO" then
						local col = CONFIG.HeroColor
						cached.hl.FillColor = col
						cached.hl.OutlineColor = col
						cached.tl.TextColor3 = col
						cached.bbg.Enabled = true
					elseif newRole == "SHERIFF" then
						local col = Color3.fromRGB(0, 160, 255)
						cached.hl.FillColor = col
						cached.hl.OutlineColor = col
						cached.tl.TextColor3 = col
						cached.bbg.Enabled = true
					else
						local col = Color3.fromRGB(50, 255, 50)
						cached.hl.FillColor = col
						cached.hl.OutlineColor = col
						cached.bbg.Enabled = false
					end
				end

				if newRole ~= "INNOCENT" then
					local nextText
					if newRole == "MURDERER" then
						local armedTag = char:FindFirstChild("Knife") and " [KNIFE]" or ""
						local losTag = ""
						if iHaveGun and tracker.player == p then
							losTag = tracker.hasLOS and " [CLEAR]"
								or (tracker.wallbangReady and " [WALLBANG]" or " [COVER]")
						end
						nextText = "MURDERER" .. armedTag .. distStr .. losTag
					elseif newRole == "HERO" then
						nextText = "HERO" .. distStr
					else
						nextText = "SHERIFF" .. distStr
					end
					if cached.lastText ~= nextText then
						cached.lastText = nextText
						cached.tl.Text = nextText
					end
				end
			end
		end
	end
end

task.spawn(function()
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 10)
	local gp = remotes and remotes:WaitForChild("Gameplay", 10)
	local pdc = gp and gp:WaitForChild("PlayerDataChanged", 10)
	if pdc then
		table.insert(connections, pdc.OnClientEvent:Connect(function(data)
			playerData = data or {}
			local foundSheriff = nil
			for pName, info in pairs(playerData) do
				if info.Role == "Sheriff" then
					foundSheriff = pName
					break
				end
			end
			roundSheriffName = foundSheriff
			filterDirty = true
			rolesDirty = true
		end))
	end
end)

local function addPlayerConn(p, conn)
	if not playerConns[p] then
		playerConns[p] = {}
	end
	table.insert(playerConns[p], conn)
	return conn
end

local function clearPlayerConns(p)
	local list = playerConns[p]
	if list then
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
		playerConns[p] = nil
	end
end

local function hookBackpack(p, bp)
	if not bp then return end
	addPlayerConn(p, bp.ChildAdded:Connect(function(c)
		if c.Name == "Knife" or c.Name == "Gun" then
			rolesDirty = true
		end
	end))
	addPlayerConn(p, bp.ChildRemoved:Connect(function(c)
		if c.Name == "Knife" or c.Name == "Gun" then
			rolesDirty = true
		end
	end))
end

local function hookPlayer(p)
	clearPlayerConns(p)
	addPlayerConn(p, p.CharacterAdded:Connect(function(char)
		filterDirty = true
		addPlayerConn(p, char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then
				rolesDirty = true
			end
		end))
		addPlayerConn(p, char.ChildRemoved:Connect(function(c)
			if c:IsA("Tool") then
				rolesDirty = true
			end
		end))
		task.wait(0.2)
		filterDirty = true
		rolesDirty = true
	end))
	addPlayerConn(p, p.CharacterRemoving:Connect(function(char)
		removePlayerESP(char)
		filterDirty = true
	end))
	addPlayerConn(p, p.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then
			hookBackpack(p, c)
		end
	end))
	hookBackpack(p, p:FindFirstChildOfClass("Backpack"))
end

for _, p in ipairs(Players:GetPlayers()) do
	if p ~= localPlayer then
		hookPlayer(p)
	end
end
table.insert(connections, Players.PlayerAdded:Connect(hookPlayer))
table.insert(connections, Players.PlayerRemoving:Connect(function(p)
	if p.Character then
		removePlayerESP(p.Character)
	end
	clearPlayerConns(p)
	filterDirty = true
	rolesDirty = true
end))

-- ============================================================================
-- 6. ZERO-FREEZE FPS BOOSTER + TRAP & GUN DROP ROUTER
-- ============================================================================
local function isArethusaObj(inst)
	return string.sub(inst.Name, 1, 8) == "Arethusa" or inst.Name == "GunAuraLayingCylinder"
end

local function applyFPSBooster()
	if not CONFIG.FPSBooster then return end

	pcall(function()
		if CONFIG.DisableShadows then
			Lighting.GlobalShadows = false
		end
		Lighting.EnvironmentDiffuseScale = 0
		Lighting.EnvironmentSpecularScale = 0
		for _, fx in ipairs(Lighting:GetChildren()) do
			if fx:IsA("BloomEffect") or fx:IsA("BlurEffect") or fx:IsA("DepthOfFieldEffect") or fx:IsA("SunRaysEffect") then
				fx.Enabled = false
			end
		end
	end)

	pcall(function()
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			terrain.WaterWaveSize = 0
			terrain.WaterWaveSpeed = 0
			terrain.WaterReflectance = 0
			terrain.WaterTransparency = 0
		end
	end)

	pcall(function()
		table.insert(connections, Lighting.ChildAdded:Connect(function(fx)
			if fx:IsA("BloomEffect") or fx:IsA("BlurEffect") or fx:IsA("DepthOfFieldEffect") or fx:IsA("SunRaysEffect") then
				fx.Enabled = false
			end
		end))
	end)
end

local function applyTrapESP(desc)
	if desc.Name == "Trap" and desc.Parent and (desc.Parent:IsA("Folder") or desc.Parent:IsA("Model")) then
		if desc:IsA("BasePart") then
			desc.Transparency = 0
		else
			for _, sub in ipairs(desc:GetDescendants()) do
				if sub:IsA("BasePart") then
					sub.Transparency = 0
				end
			end
		end
		if not desc:FindFirstChild("ArethusaTrapHL") then
			local hl = Instance.new("Highlight")
			hl.Name = "ArethusaTrapHL"
			hl.Adornee = desc
			hl.FillColor = Color3.fromRGB(255, 120, 0)
			hl.OutlineColor = Color3.fromRGB(255, 120, 0)
			hl.FillTransparency = CONFIG.HighlightFillTransparency
			hl.OutlineTransparency = CONFIG.HighlightOutlineTransparency
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = desc
		end
	end
end

-- ============================================================================
-- 7. DROPPED GUN AURA + BILLBOARD TEXT + LOOP-TELEPORT GRABBER
-- ============================================================================
local auraConn = nil

local function resolveGunPart(gunDrop)
	if not gunDrop then return nil end
	if gunDrop:IsA("BasePart") then
		return gunDrop
	end
	if gunDrop:IsA("Model") then
		return gunDrop.PrimaryPart or gunDrop:FindFirstChildWhichIsA("BasePart", true)
	end
	return gunDrop:FindFirstChildWhichIsA("BasePart", true)
end

local function pullGunDropToPlayer(gunDrop, hrp)
	if not gunDrop or not gunDrop.Parent or not hrp then return end
	pcall(function()
		gunDrop:PivotTo(hrp.CFrame)
		if gunDrop:IsA("BasePart") then
			gunDrop.CFrame = hrp.CFrame
			gunDrop.AssemblyLinearVelocity = Vector3.zero
			gunDrop.AssemblyAngularVelocity = Vector3.zero
		else
			for _, sub in ipairs(gunDrop:GetDescendants()) do
				if sub:IsA("BasePart") then
					sub.AssemblyLinearVelocity = Vector3.zero
					sub.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end
	end)

	if firetouchinterest then
		local touch = gunDrop:FindFirstChildWhichIsA("TouchTransmitter", true) or gunDrop
		local touchPart = touch:IsA("TouchTransmitter") and touch.Parent or touch
		if touchPart and touchPart:IsA("BasePart") then
			firetouchinterest(hrp, touchPart, 0)
			firetouchinterest(hrp, touchPart, 1)
		end
	end
end

local function cleanupGunAura()
	if auraConn then
		auraConn:Disconnect()
		auraConn = nil
	end
	if activeGunVisuals.hl then
		activeGunVisuals.hl:Destroy()
		activeGunVisuals.hl = nil
	end
	if activeGunVisuals.bbg then
		activeGunVisuals.bbg:Destroy()
		activeGunVisuals.bbg = nil
	end
	activeGunVisuals.tl = nil
	activeGunVisuals.lastDist = -1
	if activeCylinder then
		activeCylinder:Destroy()
		activeCylinder = nil
	end
	activeGunDrop = nil
	gunGrabActive = false
	filterDirty = true
end

local function setupGunAura(gunDrop)
	if not gunDrop or not gunDrop.Parent then return end
	cleanupGunAura()
	activeGunDrop = gunDrop
	filterDirty = true

	for _, oldName in ipairs({"ArethusaGunHL", "ArethusaGunTag"}) do
		local old = gunDrop:FindFirstChild(oldName, true)
		if old then old:Destroy() end
	end

	local gunAdornee = resolveGunPart(gunDrop) or gunDrop

	local hl = Instance.new("Highlight")
	hl.Name = "ArethusaGunHL"
	hl.Adornee = gunDrop
	hl.FillColor = Color3.fromRGB(255, 235, 20)
	hl.OutlineColor = Color3.fromRGB(255, 235, 20)
	hl.FillTransparency = CONFIG.HighlightFillTransparency
	hl.OutlineTransparency = CONFIG.HighlightOutlineTransparency
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = gunDrop

	local bbg = Instance.new("BillboardGui")
	bbg.Name = "ArethusaGunTag"
	bbg.Adornee = gunAdornee
	bbg.AlwaysOnTop = true
	bbg.Active = false
	bbg.Size = UDim2.fromOffset(180, 26)
	bbg.StudsOffset = Vector3.zero
	bbg.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	bbg.Parent = gunDrop

	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.Font = Enum.Font.GothamBold
	tl.TextSize = 15
	tl.TextStrokeColor3 = Color3.new(0, 0, 0)
	tl.TextStrokeTransparency = 0.1
	tl.TextColor3 = Color3.fromRGB(255, 235, 20)
	tl.Text = "GUN DROP"
	tl.Parent = bbg

	activeGunVisuals.hl = hl
	activeGunVisuals.bbg = bbg
	activeGunVisuals.tl = tl
	activeGunVisuals.lastDist = -1

	notify("Dropped Gun", "Gun spawned! Tap revolver button or enter 7-stud aura.")

	local diam = CONFIG.GunAuraRadius * 2
	local cyl = Instance.new("Part")
	cyl.Name = "GunAuraLayingCylinder"
	cyl.Shape = Enum.PartType.Cylinder
	cyl.Material = Enum.Material.ForceField
	cyl.Color = Color3.fromRGB(255, 215, 0)
	cyl.Transparency = 0.55
	cyl.CanCollide = false
	cyl.CanTouch = false
	cyl.CanQuery = false
	cyl.Anchored = true
	cyl.CastShadow = false
	cyl.Size = Vector3.new(0.25, diam, diam)
	cyl.Parent = workspace
	activeCylinder = cyl
	filterDirty = true

	local lastCylPos = nil
	local function updateCylinderPose(gunPos)
		if lastCylPos and (gunPos - lastCylPos).Magnitude < 0.4 then
			return
		end
		lastCylPos = gunPos
		local rayHit = workspace:Raycast(gunPos, VEC_DOWN_25, getMapParams())
		local floorY = rayHit and (rayHit.Position.Y + 0.12) or (gunPos.Y - 1.2)
		cyl.CFrame = CFrame.new(gunPos.X, floorY, gunPos.Z) * CFrame.Angles(0, 0, math.rad(90))
	end

	updateCylinderPose(gunDrop:GetPivot().Position)

	auraConn = RunService.Heartbeat:Connect(function()
		if not activeGunDrop or not activeGunDrop.Parent then
			cleanupGunAura()
			return
		end

		if localHasGun() then
			if gunGrabActive then
				notify("Gun Grab", "Picked up the gun!")
			end
			cleanupGunAura()
			return
		end

		local resolvedPart = resolveGunPart(activeGunDrop)
		if resolvedPart and bbg.Adornee ~= resolvedPart then
			bbg.Adornee = resolvedPart
		end

		local ls = ensureLocalState()
		local hrp, hum = ls.hrp, ls.hum
		if not hrp or not hum or hum.Health <= 0 then
			gunGrabActive = false
			return
		end

		local currentGunPos = resolvedPart and resolvedPart.Position or activeGunDrop:GetPivot().Position
		updateCylinderPose(currentGunPos)

		local roundedDist = math.round((hrp.Position - currentGunPos).Magnitude)
		if activeGunVisuals.lastDist ~= roundedDist then
			activeGunVisuals.lastDist = roundedDist
			tl.Text = string.format("GUN DROP · %dm", roundedDist)
		end

		if gunGrabActive then
			pullGunDropToPlayer(activeGunDrop, hrp)
			return
		end

		local flatDist = (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(currentGunPos.X, currentGunPos.Z)).Magnitude
		local vertDist = math.abs(hrp.Position.Y - currentGunPos.Y)

		if flatDist <= CONFIG.GunAuraRadius and vertDist <= 8 then
			local toGunVector = currentGunPos - hrp.Position
			local obstruction = workspace:Raycast(hrp.Position, toGunVector, getMapParams())
			if not obstruction then
				pullGunDropToPlayer(activeGunDrop, hrp)
			end
		end
	end)
end

local function toggleGunGrabLoop()
	if localHasGun() then
		gunGrabActive = false
		notify("Gun Grab", "You already have the gun!")
		return
	end

	if not activeGunDrop or not activeGunDrop.Parent then
		local found = workspace:FindFirstChild("GunDrop", true)
		if found then
			setupGunAura(found)
		else
			gunGrabActive = false
			notify("Gun Grab", "No dropped gun found!")
			return
		end
	end

	gunGrabActive = not gunGrabActive
	if gunGrabActive then
		notify("Gun Grab", "Loop-teleporting dropped gun until pickup...")
	else
		notify("Gun Grab", "Stopped.")
	end
end

table.insert(connections, workspace.DescendantAdded:Connect(function(desc)
	local name = desc.Name
	if name == "GunDrop" then
		setupGunAura(desc)
		return
	elseif name == "Trap" then
		applyTrapESP(desc)
		return
	end

	if desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Smoke") or desc:IsA("Fire") or desc:IsA("Sparkles") then
		if CONFIG.FPSBooster and not isArethusaObj(desc) then
			desc.Enabled = false
		end
		return
	end

	if not (desc:IsA("BasePart") or desc:IsA("Model")) then
		return
	end

	if desc.Parent and desc.Parent.Name == "GunDrop" and not activeGunDrop then
		setupGunAura(desc.Parent)
		return
	end

	tryTrackThrownKnife(desc)
end))

table.insert(connections, workspace.DescendantRemoving:Connect(function(desc)
	if desc == activeGunDrop then
		cleanupGunAura()
	elseif dodgeState.thrown[desc] then
		cleanupThrownKnife(dodgeState.thrown[desc])
		dodgeState.thrown[desc] = nil
	elseif desc.Parent and dodgeState.thrown[desc.Parent] and dodgeState.thrown[desc.Parent].part == desc then
		cleanupThrownKnife(dodgeState.thrown[desc.Parent])
		dodgeState.thrown[desc.Parent] = nil
	end
	dodgeState.pending[desc] = nil
	knifeWallbangState.pending[desc] = nil
end))

applyFPSBooster()
task.spawn(function()
	local descendants = workspace:GetDescendants()
	for i, desc in ipairs(descendants) do
		local name = desc.Name
		if name == "GunDrop" and not activeGunDrop then
			setupGunAura(desc)
		elseif name == "Trap" then
			applyTrapESP(desc)
		elseif CONFIG.FPSBooster and (desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Smoke") or desc:IsA("Fire") or desc:IsA("Sparkles")) then
			if not isArethusaObj(desc) then
				desc.Enabled = false
			end
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
end)

-- ============================================================================
-- 8. SHOT TRACER, REMOTE RESOLVER, COLLINEAR UNMISSABLE SYNC & KNIFE THROW HOOK
-- ============================================================================
local isShooting = false
local lastFailedAutoPeek = 0

local function spawnShotLine(startPos, endPos, isWallbang)
	if not CONFIG.ShowShotLine then return end
	local delta = endPos - startPos
	local dist = delta.Magnitude
	if dist < 0.25 then return end

	local col = isWallbang and CONFIG.ShotWallbangColor or CONFIG.ShotLineColor
	local mid = startPos + delta * 0.5
	local lookCF = CFrame.lookAt(mid, endPos)
	local dur = CONFIG.ShotLineDuration
	local terrain = workspace:FindFirstChildOfClass("Terrain")

	if terrain and shotAdornmentParent then
		local beamCyl = Instance.new("CylinderHandleAdornment")
		beamCyl.Name = "ArethusaShotLine"
		beamCyl.Adornee = terrain
		beamCyl.CFrame = lookCF
		beamCyl.Height = dist
		beamCyl.Radius = CONFIG.ShotLineRadius
		beamCyl.Color3 = col
		beamCyl.Transparency = 0.08
		beamCyl.AlwaysOnTop = true
		beamCyl.ZIndex = 2
		beamCyl.Parent = shotAdornmentParent

		local coreCyl = Instance.new("CylinderHandleAdornment")
		coreCyl.Name = "ArethusaShotCore"
		coreCyl.Adornee = terrain
		coreCyl.CFrame = lookCF
		coreCyl.Height = dist
		coreCyl.Radius = CONFIG.ShotLineRadius * 0.42
		coreCyl.Color3 = Color3.new(1, 1, 1)
		coreCyl.Transparency = 0
		coreCyl.AlwaysOnTop = true
		coreCyl.ZIndex = 3
		coreCyl.Parent = shotAdornmentParent

		local impactSphere = Instance.new("SphereHandleAdornment")
		impactSphere.Name = "ArethusaShotImpact"
		impactSphere.Adornee = terrain
		impactSphere.CFrame = CFrame.new(endPos)
		impactSphere.Radius = 0.30
		impactSphere.Color3 = col
		impactSphere.Transparency = 0.05
		impactSphere.AlwaysOnTop = true
		impactSphere.ZIndex = 3
		impactSphere.Parent = shotAdornmentParent

		local ti = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(beamCyl, ti, { Transparency = 1, Radius = 0.005 }):Play()
		TweenService:Create(coreCyl, ti, { Transparency = 1, Radius = 0.002 }):Play()
		TweenService:Create(impactSphere, ti, { Transparency = 1, Radius = 0.02 }):Play()

		task.delay(dur + 0.05, function()
			if beamCyl and beamCyl.Parent then beamCyl:Destroy() end
			if coreCyl and coreCyl.Parent then coreCyl:Destroy() end
			if impactSphere and impactSphere.Parent then impactSphere:Destroy() end
		end)
	else
		local tracer = Instance.new("Part")
		tracer.Name = "ArethusaShotPart"
		tracer.Material = Enum.Material.Neon
		tracer.Color = col
		tracer.Transparency = 0.1
		tracer.Anchored = true
		tracer.CanCollide = false
		tracer.CanTouch = false
		tracer.CanQuery = false
		tracer.CastShadow = false
		tracer.Size = Vector3.new(CONFIG.ShotLineRadius * 2, CONFIG.ShotLineRadius * 2, dist)
		tracer.CFrame = lookCF
		tracer.Parent = workspace

		local hl = Instance.new("Highlight")
		hl.Adornee = tracer
		hl.FillColor = col
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.FillTransparency = 0.15
		hl.OutlineTransparency = 0.3
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = tracer

		TweenService:Create(tracer, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
			Size = Vector3.new(0.01, 0.01, dist),
		}):Play()
		task.delay(dur + 0.05, function()
			if tracer and tracer.Parent then tracer:Destroy() end
		end)
	end
end

local function findWallExitOrigin(originPos, targetPos, lParams)
	local backVec = originPos - targetPos
	local dist = backVec.Magnitude
	if dist < 1.5 then
		return originPos
	end
	local dirToOrigin = backVec / dist
	local exitHit = workspace:Raycast(targetPos, backVec, lParams)
	if exitHit then
		local gap = (exitHit.Position - targetPos).Magnitude
		local candidate = (gap > 2.2) and (exitHit.Position - dirToOrigin * 0.85) or (targetPos + dirToOrigin * math.min(1.5, gap * 0.5))
		if not isLineBlockedByInnocent(candidate, targetPos) then
			return candidate
		end
	end
	return targetPos + dirToOrigin * 1.5
end

pcall(function()
	if hookmetamethod and getnamecallmethod and checkcaller then
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			if scriptActive
				and CONFIG.KnifeWallbang
				and not checkcaller()
				and getnamecallmethod() == "FireServer"
				and self.Name == "KnifeThrown"
			then
				local args = { ... }
				local originArg = args[1]
				local targetArg = args[2]
				local originPos = (typeof(originArg) == "CFrame") and originArg.Position
					or (typeof(originArg) == "Vector3" and originArg)
				local targetPos = (typeof(targetArg) == "CFrame") and targetArg.Position
					or (typeof(targetArg) == "Vector3" and targetArg)

				if originPos and targetPos then
					local throwDelta = targetPos - originPos
					local throwDir = (throwDelta.Magnitude > 0.05) and throwDelta.Unit
						or (camera and camera.CFrame.LookVector or Vector3.new(0, 0, -1))
					local hitPart, hitPos, hitPlayer = findKnifeRayPlayerHit(originPos, throwDir, CONFIG.KnifeMaxRange, CONFIG.KnifeHitRadius)

					if not hitPart and camera then
						local camDelta = targetPos - camera.CFrame.Position
						if camDelta.Magnitude > 0.25 then
							hitPart, hitPos, hitPlayer = findKnifeRayPlayerHit(camera.CFrame.Position, camDelta.Unit, CONFIG.KnifeMaxRange, CONFIG.KnifeHitRadius)
						end
					end

					if hitPart and hitPlayer and hitPos then
						knifeWallbangState.lastHookHitAt = os.clock()
						local mParams = getMapParams()
						local behindWall = workspace:Raycast(originPos, hitPos - originPos, mParams) ~= nil
						if behindWall then
							local pushedOrigin = findWallExitOrigin(originPos, hitPos, getLosParams())
							args[1] = (typeof(originArg) == "CFrame") and CFrame.lookAt(pushedOrigin, hitPos) or pushedOrigin
							args[2] = (typeof(targetArg) == "CFrame") and CFrame.new(hitPos) or hitPos
						end

						task.spawn(function()
							spawnShotLine(originPos, hitPos, behindWall)
							deliverLocalKnifeHit(nil, hitPart, hitPlayer, hitPos)
						end)
						return oldNamecall(self, table.unpack(args))
					end
				end
			end
			return oldNamecall(self, ...)
		end)
	end
end)

local function getGunReloadTime(gun)
	if gun then
		for _, attr in ipairs({"ReloadTime", "Cooldown", "ShootCooldown", "FireRate"}) do
			local val = gun:GetAttribute(attr)
			if type(val) == "number" and val > 0.2 then
				return val
			end
		end
		for _, childName in ipairs({"ReloadTime", "Cooldown", "ShootCooldown", "FireRate"}) do
			local valObj = gun:FindFirstChild(childName, true)
			if valObj and (valObj:IsA("NumberValue") or valObj:IsA("IntValue")) and valObj.Value > 0.2 then
				return valObj.Value
			end
		end
	end
	return CONFIG.ReloadTime
end

local function equipGunReady(char)
	local gun = char:FindFirstChild("Gun")
	if gun then
		return gun, false
	end
	local bp = localPlayer:FindFirstChildOfClass("Backpack")
	local bpGun = bp and bp:FindFirstChild("Gun")
	if not bpGun then
		return nil, false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil, false
	end
	hum:EquipTool(bpGun)

	local deadline = os.clock() + 0.30
	while os.clock() < deadline do
		gun = char:FindFirstChild("Gun")
		if gun and gun:FindFirstChild("Handle") then
			task.wait(CONFIG.EquipSyncDelay)
			return char:FindFirstChild("Gun"), true
		end
		RunService.Heartbeat:Wait()
	end
	return char:FindFirstChild("Gun"), true
end

local function resolveGunShooter(gun)
	if not gun then return nil, nil end

	local knifeLocal = gun:FindFirstChild("KnifeLocal")
	if knifeLocal then
		local cb = knifeLocal:FindFirstChild("CreateBeam")
		if cb then
			if cb:IsA("RemoteFunction") or cb:IsA("RemoteEvent") then
				return "CreateBeam", cb
			end
			local rf = cb:FindFirstChildWhichIsA("RemoteFunction") or cb:FindFirstChildWhichIsA("RemoteEvent")
			if rf then
				return "CreateBeam", rf
			end
		end
	end

	local shoot = gun:FindFirstChild("Shoot")
	if shoot and (shoot:IsA("RemoteEvent") or shoot:IsA("RemoteFunction")) then
		return "Shoot", shoot
	end

	for _, d in ipairs(gun:GetDescendants()) do
		if d:IsA("RemoteFunction") or d:IsA("RemoteEvent") then
			local nl = string.lower(d.Name)
			if string.find(nl, "createbeam", 1, true) or (d.Parent and string.find(string.lower(d.Parent.Name), "createbeam", 1, true)) then
				return "CreateBeam", d
			elseif nl == "shoot" or nl == "shootgun" or nl == "fire" then
				return "Shoot", d
			end
		end
	end

	return nil, nil
end

local function fireGunRemoteAsync(mode, remote, originPos, targetPos)
	if mode == "CreateBeam" then
		if remote:IsA("RemoteFunction") then
			task.spawn(function()
				pcall(function()
					remote:InvokeServer(1, targetPos, "AH2")
				end)
			end)
		elseif remote:IsA("RemoteEvent") then
			remote:FireServer(1, targetPos, "AH2")
		end
	elseif mode == "Shoot" then
		if remote:IsA("RemoteEvent") then
			remote:FireServer(CFrame.new(originPos), CFrame.new(targetPos))
		elseif remote:IsA("RemoteFunction") then
			task.spawn(function()
				pcall(function()
					remote:InvokeServer(CFrame.new(originPos), CFrame.new(targetPos))
				end)
			end)
		end
	end
end

local function hasOpenClearance(pos, mParams)
	for _, d in ipairs({
		Vector3.new(2.0, 0, 0),
		Vector3.new(-2.0, 0, 0),
		Vector3.new(0, 0, 2.0),
		Vector3.new(0, 0, -2.0),
		Vector3.new(0, 2.6, 0),
		Vector3.new(0, -2.0, 0),
	}) do
		if workspace:Raycast(pos, d, mParams) ~= nil then
			return false
		end
	end
	return workspace:Raycast(pos + Vector3.new(0, 3.8, 0), Vector3.new(0, -4.2, 0), mParams) == nil
end

local function isValidPeekCandidate(cand, targetPos, mParams, lParams)
	local floorCheck = workspace:Raycast(cand, Vector3.new(0, -40, 0), mParams)
	if not floorCheck then
		return false
	end
	return hasOpenClearance(cand, mParams)
		and isClearFromOrigin(cand, targetPos, lParams)
		and isClearFromOrigin(targetPos, cand, mParams)
		and not isLineBlockedByInnocent(cand, targetPos)
end

local function findCollinearPeekCFrame(myHRP, targetPos, velXZ, mParams, lParams, allowLocalStep)
	local myPos = myHRP.Position

	local velDir, velSpd = Pred.safeUnitXZ(velXZ or Vector3.zero)
	if velSpd > 1.2 then
		local baseD = CONFIG.UnmissableSyncDist
		for _, dist in ipairs({ baseD, baseD + 3.0, math.max(7.5, baseD - 2.0) }) do
			for _, sign in ipairs({ -1, 1 }) do
				for _, yOff in ipairs({ 0.2, 2.5 }) do
					local cand = Vector3.new(
						targetPos.X + velDir.X * (sign * dist),
						targetPos.Y + yOff,
						targetPos.Z + velDir.Z * (sign * dist)
					)
					if isValidPeekCandidate(cand, targetPos, mParams, lParams) then
						return CFrame.lookAt(cand, Vector3.new(targetPos.X, cand.Y, targetPos.Z))
					end
				end
			end
		end
	end

	if allowLocalStep then
		local rightVec = myHRP.CFrame.RightVector
		local lookVec = myHRP.CFrame.LookVector
		local localOffsets = {}
		for _, r in ipairs({4.5, 8.0}) do
			table.insert(localOffsets, rightVec * r)
			table.insert(localOffsets, -rightVec * r)
			table.insert(localOffsets, Vector3.new(0, r, 0))
			table.insert(localOffsets, lookVec * r)
		end

		for _, off in ipairs(localOffsets) do
			local cand = myPos + off
			if isClearFromOrigin(myPos, cand, mParams)
				and hasOpenClearance(cand, mParams)
				and isClearFromOrigin(cand, targetPos, lParams)
				and not isLineBlockedByInnocent(cand, targetPos)
			then
				return CFrame.lookAt(cand, Vector3.new(targetPos.X, cand.Y, targetPos.Z))
			end
		end
	end

	if not CONFIG.WallbangBlinkPeek and not CONFIG.UnmissableSync then
		return nil
	end

	for _, radius in ipairs({ CONFIG.UnmissableSyncDist, CONFIG.WallbangStandOffMin, 15, CONFIG.WallbangStandOffMax }) do
		for _, yOff in ipairs({ 0.3, 3.2, 6.5 }) do
			for step = 0, 11 do
				local ang = (step / 12) * (math.pi * 2)
				local cand = Vector3.new(
					targetPos.X + math.cos(ang) * radius,
					targetPos.Y + yOff,
					targetPos.Z + math.sin(ang) * radius
				)
				if isValidPeekCandidate(cand, targetPos, mParams, lParams) then
					return CFrame.lookAt(cand, Vector3.new(targetPos.X, cand.Y, targetPos.Z))
				end
			end
		end
	end

	return nil
end

local function shootMurderer(silentNoNotify)
	if isShooting then return end
	if os.clock() < cooldownEnd then return end

	local murd = findMurderer()
	if not murd or not murd.Character or murd == localPlayer then
		if not silentNoNotify then
			notify("Shoot", "No murderer found!")
		end
		return
	end

	local char = localPlayer.Character
	local myHRP = char and char:FindFirstChild("HumanoidRootPart")
	local myHum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not myHRP or not myHum or myHum.Health <= 0 then return end

	isShooting = true
	local ok, err = pcall(function()
		local gun = equipGunReady(char)
		if not gun then
			if not silentNoNotify then
				notify("Shoot", "You do not have the gun!")
			end
			return
		end

		local remoteKind, gunRemote = resolveGunShooter(gun)
		if not remoteKind or not gunRemote then
			if not silentNoNotify then
				notify("Shoot", "Gun remote not found!")
			end
			return
		end

		localState.dirty = true
		Pred.solveFinalAim(0, true, false)

		local murdHRP = murd.Character:FindFirstChild("HumanoidRootPart") or murd.Character:FindFirstChild("UpperTorso")
		if not murdHRP then return end

		local targetPos = tracker.aimPos or murdHRP.Position
		local origins = getShooterOriginsFast(true)
		local originPos = origins[1] or myHRP.Position
		local reloadSec = getGunReloadTime(gun) + ((tracker.smoothPing > 0.18) and 0.06 or 0)
		local didWallbang = false

		if remoteKind == "Shoot" then
			local fireOrigin = originPos
			local velDir, velSpd = Pred.safeUnitXZ(tracker.parabolic.velXZ)
			if CONFIG.UnmissableSync and velSpd > 1.2 then
				local candOrigin = targetPos - velDir * 4.5
				if isClearFromOrigin(candOrigin, targetPos, getLosParams()) and not isLineBlockedByInnocent(candOrigin, targetPos) then
					fireOrigin = candOrigin
					didWallbang = not tracker.hasLOS
				elseif not tracker.hasLOS and CONFIG.Wallbang and CONFIG.WallbangOriginPush then
					fireOrigin = findWallExitOrigin(originPos, targetPos, getLosParams())
					didWallbang = true
				end
			elseif not tracker.hasLOS and CONFIG.Wallbang and CONFIG.WallbangOriginPush then
				fireOrigin = findWallExitOrigin(originPos, targetPos, getLosParams())
				didWallbang = true
			end
			cooldownTotal = reloadSec
			cooldownEnd = os.clock() + reloadSec
			fireGunRemoteAsync("Shoot", gunRemote, fireOrigin, targetPos)
			spawnShotLine(originPos, targetPos, didWallbang)
			if not silentNoNotify then
				local modeTag = didWallbang and " [WALLBANG]" or ""
				notify("Shoot", string.format("Fired at %s (%s · %dms)%s", murd.DisplayName, tracker.aimPart, math.round(tracker.effectiveLead * 1000), modeTag))
			end
		elseif remoteKind == "CreateBeam" then
			local murdDist = (targetPos - originPos).Magnitude
			local murdSpd = tracker.parabolic.velXZ.Magnitude
			local needsWallbang = (not tracker.hasLOS) and CONFIG.Wallbang
			local needsUnmissable = CONFIG.UnmissableSync and (murdDist > 11.5 or murdSpd > 4.0 or tracker.isAirborne)

			local peekCF = nil
			if needsWallbang or needsUnmissable then
				peekCF = findCollinearPeekCFrame(myHRP, targetPos, tracker.parabolic.velXZ, getMapParams(), getLosParams(), not needsUnmissable)
				if not peekCF and needsWallbang and silentNoNotify then
					lastFailedAutoPeek = os.clock()
					return
				end
			end

			local shotVisualTarget = targetPos
			local didFire = false

			if peekCF then
				didWallbang = needsWallbang
				local savedCF = myHRP.CFrame
				if myHum.Sit then
					myHum.Sit = false
				end

				local holding = true
				local holdConn = RunService.Heartbeat:Connect(function()
					if holding and myHRP and myHRP.Parent then
						myHRP.AssemblyLinearVelocity = Vector3.zero
						myHRP.AssemblyAngularVelocity = Vector3.zero
						myHRP.CFrame = peekCF
					end
				end)
				task.delay(0.45, function()
					holding = false
				end)

				local baseSync = needsWallbang and CONFIG.WallbangPeekWait or CONFIG.UnmissableSyncWait
				local peekSync = math.clamp(baseSync + tracker.pingJitter * 0.35, 0.062, 0.115)
				local okPeek, peekErr = pcall(function()
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.CFrame = peekCF
					task.wait(peekSync)

					if not isAlive(murd) then return end
					Pred.solveFinalAim(0, true, false, { peekCF.Position })
					local freshTarget = tracker.aimPos or targetPos
					if not isLineBlockedByInnocent(peekCF.Position, freshTarget) then
						shotVisualTarget = freshTarget
						cooldownTotal = reloadSec
						cooldownEnd = os.clock() + reloadSec
						didFire = true
						fireGunRemoteAsync("CreateBeam", gunRemote, peekCF.Position, freshTarget)
						RunService.Heartbeat:Wait()
						RunService.Heartbeat:Wait()
					end
				end)

				holding = false
				holdConn:Disconnect()
				if myHRP and myHRP.Parent then
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.AssemblyAngularVelocity = Vector3.zero
					myHRP.CFrame = savedCF
				end
				if not okPeek then
					error(peekErr)
				end
			elseif tracker.hasLOS or not silentNoNotify then
				cooldownTotal = reloadSec
				cooldownEnd = os.clock() + reloadSec
				didFire = true
				fireGunRemoteAsync("CreateBeam", gunRemote, originPos, targetPos)
			end

			if didFire then
				spawnShotLine(originPos, shotVisualTarget, didWallbang)
				if not silentNoNotify then
					local modeTag = didWallbang and " [WALLBANG]" or (peekCF and " [SYNC]" or "")
					notify("Shoot", string.format("Fired at %s (%s · %dms)%s", murd.DisplayName, tracker.aimPart, math.round(tracker.effectiveLead * 1000), modeTag))
				end
			end
		end
	end)
	isShooting = false
	if not ok then
		cooldownEnd = 0
		warn("[Arethusa] Shoot error:", err)
	end
end

-- ============================================================================
-- 9. ON-SCREEN BUTTONS (CROSSHAIR SHOOT + REVOLVER GUN-GRAB + LOADING BAR)
-- ============================================================================
local screenGui, shootBtn, revolverBtn, cooldownBarBg, cooldownBarFill
local setCrosshairTransparency, setRevolverVisual, applyState

do
	local D = CONFIG.DefaultSize
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
	local controlFrame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jumpBtn = controlFrame and controlFrame:FindFirstChild("JumpButton")
	if jumpBtn and jumpBtn.AbsoluteSize.X >= 40 then
		D = math.clamp(math.round(jumpBtn.AbsoluteSize.X), 64, 150)
	end

	local ringT = math.max(2, math.round(D * (6 / 210) * 2) / 2)
	local outerInnerD = D - (2 * ringT)
	local innerIdleD = D - (4 * ringT)

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = CONFIG.GuiName
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 999
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	shotAdornmentParent = screenGui

	local function createCircleButtonShell(rootName)
		local btnRoot = Instance.new("Frame")
		btnRoot.Name = rootName
		btnRoot.Size = UDim2.fromOffset(D, D)
		btnRoot.BackgroundTransparency = 1
		btnRoot.Parent = screenGui

		local outerRing = Instance.new("Frame")
		outerRing.Name = "OuterRing"
		outerRing.Size = UDim2.fromOffset(outerInnerD, outerInnerD)
		outerRing.AnchorPoint = Vector2.new(0.5, 0.5)
		outerRing.Position = UDim2.fromScale(0.5, 0.5)
		outerRing.BackgroundTransparency = 1
		outerRing.ZIndex = 1
		outerRing.Parent = btnRoot

		local outerCorner = Instance.new("UICorner")
		outerCorner.CornerRadius = UDim.new(1, 0)
		outerCorner.Parent = outerRing

		local outerStroke = Instance.new("UIStroke")
		outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outerStroke.Color = CONFIG.IdleOuterColor
		outerStroke.Thickness = ringT
		outerStroke.Transparency = CONFIG.IdleOuterTransparency
		outerStroke.Parent = outerRing

		local spacerRing = Instance.new("Frame")
		spacerRing.Name = "SpacerRing"
		spacerRing.Size = UDim2.fromOffset(innerIdleD, innerIdleD)
		spacerRing.AnchorPoint = Vector2.new(0.5, 0.5)
		spacerRing.Position = UDim2.fromScale(0.5, 0.5)
		spacerRing.BackgroundTransparency = 1
		spacerRing.ZIndex = 2
		spacerRing.Parent = btnRoot

		local spacerCorner = Instance.new("UICorner")
		spacerCorner.CornerRadius = UDim.new(1, 0)
		spacerCorner.Parent = spacerRing

		local spacerStroke = Instance.new("UIStroke")
		spacerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		spacerStroke.Color = CONFIG.IdleSpacerColor
		spacerStroke.Thickness = ringT
		spacerStroke.Transparency = CONFIG.IdleSpacerTransparency
		spacerStroke.Parent = spacerRing

		local innerCircle = Instance.new("Frame")
		innerCircle.Name = "InnerCircle"
		innerCircle.Size = UDim2.fromOffset(innerIdleD, innerIdleD)
		innerCircle.AnchorPoint = Vector2.new(0.5, 0.5)
		innerCircle.Position = UDim2.fromScale(0.5, 0.5)
		innerCircle.BackgroundColor3 = CONFIG.IdleFillColor
		innerCircle.BackgroundTransparency = CONFIG.IdleFillTransparency
		innerCircle.BorderSizePixel = 0
		innerCircle.ZIndex = 3
		innerCircle.Parent = btnRoot

		local innerCorner = Instance.new("UICorner")
		innerCorner.CornerRadius = UDim.new(1, 0)
		innerCorner.Parent = innerCircle

		local hitBtn = Instance.new("TextButton")
		hitBtn.Name = "HitButton"
		hitBtn.Size = UDim2.fromScale(1, 1)
		hitBtn.BackgroundTransparency = 1
		hitBtn.Text = ""
		hitBtn.AutoButtonColor = false
		hitBtn.ZIndex = 10
		hitBtn.Parent = btnRoot

		return {
			root = btnRoot,
			outerRing = outerRing,
			outerStroke = outerStroke,
			spacerRing = spacerRing,
			spacerStroke = spacerStroke,
			innerCircle = innerCircle,
			hitButton = hitBtn,
			activeInput = nil,
		}
	end

	shootBtn = createCircleButtonShell("ButtonRoot")
	revolverBtn = createCircleButtonShell("RevolverButtonRoot")

	local crosshairRoot = Instance.new("Frame")
	crosshairRoot.Name = "CrosshairIcon"
	crosshairRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshairRoot.Position = UDim2.fromScale(0.5, 0.5)
	crosshairRoot.BackgroundTransparency = 1
	crosshairRoot.ZIndex = 4
	crosshairRoot.Parent = shootBtn.innerCircle

	local crossRing = Instance.new("Frame")
	crossRing.Name = "CrossRing"
	crossRing.AnchorPoint = Vector2.new(0.5, 0.5)
	crossRing.Position = UDim2.fromScale(0.5, 0.5)
	crossRing.BackgroundTransparency = 1
	crossRing.ZIndex = 4
	crossRing.Parent = crosshairRoot

	local crossRingCorner = Instance.new("UICorner")
	crossRingCorner.CornerRadius = UDim.new(1, 0)
	crossRingCorner.Parent = crossRing

	local crossRingStroke = Instance.new("UIStroke")
	crossRingStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	crossRingStroke.Color = CONFIG.CrosshairColor
	crossRingStroke.Transparency = CONFIG.CrosshairTransparency
	crossRingStroke.Parent = crossRing

	local function makeCrossBar(name, anchor, pos, radius)
		local bar = Instance.new("Frame")
		bar.Name = name
		bar.AnchorPoint = anchor
		bar.Position = pos
		bar.BackgroundColor3 = CONFIG.CrosshairColor
		bar.BackgroundTransparency = CONFIG.CrosshairTransparency
		bar.BorderSizePixel = 0
		bar.ZIndex = 4
		bar.Parent = crosshairRoot

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(radius or 0.5, 0)
		corner.Parent = bar
		return bar
	end

	local crossTop = makeCrossBar("Top", Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), 0.5)
	local crossBottom = makeCrossBar("Bottom", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), 0.5)
	local crossLeft = makeCrossBar("Left", Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), 0.5)
	local crossRight = makeCrossBar("Right", Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), 0.5)
	local crossDot = makeCrossBar("CenterDot", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 1)

	local crossFillParts = { crossTop, crossBottom, crossLeft, crossRight, crossDot }
	local lastCrossTrans = CONFIG.CrosshairTransparency

	setCrosshairTransparency = function(t)
		if lastCrossTrans == t then return end
		lastCrossTrans = t
		crossRingStroke.Transparency = t
		for _, part in ipairs(crossFillParts) do
			part.BackgroundTransparency = t
		end
	end

	local revolverRoot = Instance.new("Frame")
	revolverRoot.Name = "RevolverIcon"
	revolverRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	revolverRoot.Position = UDim2.fromScale(0.5, 0.5)
	revolverRoot.BackgroundTransparency = 1
	revolverRoot.ZIndex = 4
	revolverRoot.Parent = revolverBtn.innerCircle

	local revolverFillParts = {}
	local function makeRevPart(name, pos, size, radiusScale, rot)
		local part = Instance.new("Frame")
		part.Name = name
		part.Position = pos
		part.Size = size
		part.Rotation = rot or 0
		part.BackgroundColor3 = CONFIG.CrosshairColor
		part.BackgroundTransparency = CONFIG.CrosshairTransparency
		part.BorderSizePixel = 0
		part.ZIndex = 4
		part.Parent = revolverRoot

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(radiusScale or 0.25, 0)
		c.Parent = part

		table.insert(revolverFillParts, part)
		return part
	end

	makeRevPart("FrontSight", UDim2.fromScale(0.83, 0.20), UDim2.fromScale(0.055, 0.06), 0.20)
	makeRevPart("Barrel", UDim2.fromScale(0.46, 0.27), UDim2.fromScale(0.43, 0.11), 0.18)
	makeRevPart("UnderLug", UDim2.fromScale(0.46, 0.39), UDim2.fromScale(0.31, 0.055), 0.35)
	makeRevPart("CylinderTop", UDim2.fromScale(0.26, 0.25), UDim2.fromScale(0.19, 0.055), 0.45)
	makeRevPart("CylinderMid", UDim2.fromScale(0.26, 0.318), UDim2.fromScale(0.19, 0.068), 0.30)
	makeRevPart("CylinderBot", UDim2.fromScale(0.26, 0.398), UDim2.fromScale(0.19, 0.055), 0.45)
	makeRevPart("FrameBase", UDim2.fromScale(0.26, 0.465), UDim2.fromScale(0.19, 0.075), 0.22)
	makeRevPart("FrameBack", UDim2.fromScale(0.16, 0.27), UDim2.fromScale(0.09, 0.18), 0.25)
	makeRevPart("HammerSpur", UDim2.fromScale(0.10, 0.195), UDim2.fromScale(0.06, 0.055), 0.35, -25)
	makeRevPart("GripUpper", UDim2.fromScale(0.13, 0.47), UDim2.fromScale(0.105, 0.15), 0.22, 22)
	makeRevPart("GripLower", UDim2.fromScale(0.075, 0.64), UDim2.fromScale(0.125, 0.155), 0.24, 24)
	makeRevPart("Trigger", UDim2.fromScale(0.368, 0.585), UDim2.fromScale(0.024, 0.065), 0.50, 18)

	local triggerGuard = Instance.new("Frame")
	triggerGuard.Name = "TriggerGuard"
	triggerGuard.Position = UDim2.fromScale(0.32, 0.565)
	triggerGuard.Size = UDim2.fromScale(0.115, 0.115)
	triggerGuard.BackgroundTransparency = 1
	triggerGuard.ZIndex = 4
	triggerGuard.Parent = revolverRoot

	local tgCorner = Instance.new("UICorner")
	tgCorner.CornerRadius = UDim.new(1, 0)
	tgCorner.Parent = triggerGuard

	local tgStroke = Instance.new("UIStroke")
	tgStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tgStroke.Color = CONFIG.CrosshairColor
	tgStroke.Transparency = CONFIG.CrosshairTransparency
	tgStroke.Thickness = 2
	tgStroke.Parent = triggerGuard

	setRevolverVisual = function(active)
		local col = active and CONFIG.GunGrabActiveColor or CONFIG.CrosshairColor
		local iconTrans = active and 0.10 or CONFIG.CrosshairTransparency
		for _, p in ipairs(revolverFillParts) do
			p.BackgroundColor3 = col
			p.BackgroundTransparency = iconTrans
		end
		tgStroke.Color = col
		tgStroke.Transparency = iconTrans

		if not revolverBtn.activeInput then
			revolverBtn.spacerStroke.Color = active and CONFIG.GunGrabActiveColor or CONFIG.IdleSpacerColor
			revolverBtn.spacerStroke.Transparency = active and 0.20 or CONFIG.IdleSpacerTransparency
		end
	end

	cooldownBarBg = Instance.new("Frame")
	cooldownBarBg.Name = "CooldownBarBg"
	cooldownBarBg.AnchorPoint = Vector2.new(0.5, 0.5)
	cooldownBarBg.Position = UDim2.fromScale(0.5, 0.83)
	cooldownBarBg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	cooldownBarBg.BackgroundTransparency = 0.45
	cooldownBarBg.BorderSizePixel = 0
	cooldownBarBg.ClipsDescendants = true
	cooldownBarBg.Visible = false
	cooldownBarBg.ZIndex = 5
	cooldownBarBg.Parent = shootBtn.innerCircle

	local cooldownBgCorner = Instance.new("UICorner")
	cooldownBgCorner.CornerRadius = UDim.new(1, 0)
	cooldownBgCorner.Parent = cooldownBarBg

	local cooldownBgStroke = Instance.new("UIStroke")
	cooldownBgStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cooldownBgStroke.Color = Color3.fromRGB(255, 255, 255)
	cooldownBgStroke.Thickness = 1
	cooldownBgStroke.Transparency = 0.65
	cooldownBgStroke.Parent = cooldownBarBg

	cooldownBarFill = Instance.new("Frame")
	cooldownBarFill.Name = "CooldownBarFill"
	cooldownBarFill.Size = UDim2.fromScale(0, 1)
	cooldownBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	cooldownBarFill.BackgroundTransparency = 0.18
	cooldownBarFill.BorderSizePixel = 0
	cooldownBarFill.ZIndex = 6
	cooldownBarFill.Parent = cooldownBarBg

	local cooldownFillCorner = Instance.new("UICorner")
	cooldownFillCorner.CornerRadius = UDim.new(1, 0)
	cooldownFillCorner.Parent = cooldownBarFill

	local function syncCrosshairAndIcons()
		local barT = math.max(2, math.round(D * 0.020))
		local dotD = math.max(3, barT + 1)
		local crossD = math.max(30, math.round(innerIdleD * 0.50))
		if (crossD % 2) ~= (barT % 2) then
			crossD = crossD + 1
		end

		local gap = math.max(3, barT + 1)
		local minBarL = math.max(5, math.round(crossD * 0.18))
		local maxRingOuter = crossD - 2 * (minBarL + gap)
		local ringOuterD = math.clamp(math.round(crossD * 0.48), dotD + barT * 2 + 6, math.max(dotD + barT * 2 + 6, maxRingOuter))
		if (ringOuterD % 2) ~= (crossD % 2) then
			ringOuterD = ringOuterD - 1
		end
		local ringInnerD = math.max(dotD + 4, ringOuterD - 2 * barT)
		local barL = math.max(4, math.floor((crossD - ringOuterD) * 0.5) - gap)

		crosshairRoot.Size = UDim2.fromOffset(crossD, crossD)
		crossRing.Size = UDim2.fromOffset(ringInnerD, ringInnerD)
		crossRingStroke.Thickness = barT

		crossTop.Size = UDim2.fromOffset(barT, barL)
		crossBottom.Size = UDim2.fromOffset(barT, barL)
		crossLeft.Size = UDim2.fromOffset(barL, barT)
		crossRight.Size = UDim2.fromOffset(barL, barT)
		crossDot.Size = UDim2.fromOffset(dotD, dotD)

		local revD = math.max(32, math.round(innerIdleD * 0.60))
		revolverRoot.Size = UDim2.fromOffset(revD, revD)
		tgStroke.Thickness = math.max(1.5, math.round(D * 0.017))

		cooldownBarBg.Size = UDim2.fromOffset(math.round(innerIdleD * 0.58), math.max(5, math.round(D * 0.05)))
	end

	local function resizeButtonShell(btn)
		btn.root.Size = UDim2.fromOffset(D, D)
		btn.outerRing.Size = UDim2.fromOffset(outerInnerD, outerInnerD)
		btn.outerStroke.Thickness = ringT
		btn.spacerRing.Size = UDim2.fromOffset(innerIdleD, innerIdleD)
		btn.spacerStroke.Thickness = ringT
		btn.innerCircle.Size = UDim2.fromOffset(innerIdleD, innerIdleD)
	end

	local function syncLayout()
		local pGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		local tGui = pGui and pGui:FindFirstChild("TouchGui")
		local cFrame = tGui and tGui:FindFirstChild("TouchControlFrame")
		local jBtn = cFrame and cFrame:FindFirstChild("JumpButton")

		if jBtn and jBtn.AbsoluteSize.X >= 40 then
			D = math.clamp(math.round(jBtn.AbsoluteSize.X), 64, 150)
			ringT = math.max(2, math.round(D * (6 / 210) * 2) / 2)
			outerInnerD = D - (2 * ringT)
			innerIdleD = D - (4 * ringT)

			resizeButtonShell(shootBtn)
			resizeButtonShell(revolverBtn)

			local shootX = jBtn.AbsolutePosition.X - D - 16
			local shootY = jBtn.AbsolutePosition.Y
			shootBtn.root.AnchorPoint = Vector2.new(0, 0)
			shootBtn.root.Position = UDim2.fromOffset(shootX, shootY)

			revolverBtn.root.AnchorPoint = Vector2.new(0, 0)
			if shootY - D - 14 >= 12 then
				revolverBtn.root.Position = UDim2.fromOffset(shootX, shootY - D - 14)
			else
				revolverBtn.root.Position = UDim2.fromOffset(shootX - D - 14, shootY)
			end
		else
			resizeButtonShell(shootBtn)
			resizeButtonShell(revolverBtn)

			shootBtn.root.AnchorPoint = Vector2.new(1, 1)
			shootBtn.root.Position = UDim2.new(1, -D - 140, 1, -45)

			revolverBtn.root.AnchorPoint = Vector2.new(1, 1)
			revolverBtn.root.Position = UDim2.new(1, -D - 140, 1, -D - 60)
		end

		syncCrosshairAndIcons()
	end

	syncLayout()
	if jumpBtn then
		table.insert(connections, jumpBtn:GetPropertyChangedSignal("AbsolutePosition"):Connect(syncLayout))
		table.insert(connections, jumpBtn:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncLayout))
	end
	table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(syncLayout))

	task.spawn(function()
		task.wait(0.2)
		syncLayout()
		task.wait(0.5)
		syncLayout()
	end)

	local attachedParent = nil
	local okHui, hui = pcall(function() return gethui() end)
	if okHui and typeof(hui) == "Instance" then
		local existing = hui:FindFirstChild(CONFIG.GuiName)
		if existing then existing:Destroy() end
		if pcall(function() screenGui.Parent = hui end) and screenGui.Parent == hui then
			attachedParent = hui
		end
	end

	if not attachedParent then
		local okCore, coreGui = pcall(function() return game:GetService("CoreGui") end)
		if okCore and coreGui then
			local existing = coreGui:FindFirstChild(CONFIG.GuiName)
			if existing then existing:Destroy() end
			if pcall(function() screenGui.Parent = coreGui end) and screenGui.Parent == coreGui then
				attachedParent = coreGui
			end
		end
	end

	if not attachedParent then
		local pg = localPlayer:WaitForChild("PlayerGui")
		local existing = pg:FindFirstChild(CONFIG.GuiName)
		if existing then existing:Destroy() end
		screenGui.Parent = pg
	end

	local tweenInfo = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	applyState = function(btn, pressed, keepSpacerGold)
		if pressed then
			TweenService:Create(btn.innerCircle, tweenInfo, {
				Size = UDim2.fromOffset(outerInnerD, outerInnerD),
				BackgroundColor3 = CONFIG.PressFillColor,
				BackgroundTransparency = CONFIG.PressFillTransparency,
			}):Play()
			TweenService:Create(btn.spacerStroke, tweenInfo, {
				Transparency = CONFIG.PressSpacerTransparency,
			}):Play()
			TweenService:Create(btn.outerStroke, tweenInfo, {
				Color = CONFIG.PressOuterColor,
				Transparency = CONFIG.PressOuterTransparency,
			}):Play()
		else
			TweenService:Create(btn.innerCircle, tweenInfo, {
				Size = UDim2.fromOffset(innerIdleD, innerIdleD),
				BackgroundColor3 = CONFIG.IdleFillColor,
				BackgroundTransparency = CONFIG.IdleFillTransparency,
			}):Play()
			TweenService:Create(btn.spacerStroke, tweenInfo, {
				Color = keepSpacerGold and CONFIG.GunGrabActiveColor or CONFIG.IdleSpacerColor,
				Transparency = keepSpacerGold and 0.20 or CONFIG.IdleSpacerTransparency,
			}):Play()
			TweenService:Create(btn.outerStroke, tweenInfo, {
				Color = CONFIG.IdleOuterColor,
				Transparency = CONFIG.IdleOuterTransparency,
			}):Play()
		end
	end

	local function bindButtonInput(btn, isActiveFn, onPress)
		table.insert(connections, btn.hitButton.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if btn.activeInput ~= nil then return end
				btn.activeInput = input
				applyState(btn, true, isActiveFn())
				onPress()
			end
		end))

		table.insert(connections, UserInputService.InputEnded:Connect(function(input)
			if not btn.activeInput then return end
			local isRelease = input == btn.activeInput
				or (btn.activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)
			if not isRelease then return end
			btn.activeInput = nil
			applyState(btn, false, isActiveFn())
		end))
	end

	bindButtonInput(shootBtn, function() return false end, function()
		if os.clock() >= cooldownEnd then
			task.spawn(shootMurderer, false)
		end
	end)

	bindButtonInput(revolverBtn, function() return gunGrabActive end, function()
		toggleGunGrabLoop()
		setRevolverVisual(gunGrabActive)
	end)
end

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == CONFIG.ShootKey then
		applyState(shootBtn, true, false)
		task.spawn(function()
			if os.clock() >= cooldownEnd then
				shootMurderer(false)
			end
			task.wait(0.08)
			if not shootBtn.activeInput then
				applyState(shootBtn, false, false)
			end
		end)
	elseif input.KeyCode == CONFIG.AutoShootToggleKey then
		CONFIG.AutoShoot = not CONFIG.AutoShoot
		notify("AutoShoot", CONFIG.AutoShoot and "ON" or "OFF")
	elseif input.KeyCode == CONFIG.WallbangToggleKey then
		CONFIG.Wallbang = not CONFIG.Wallbang
		notify("Wallbang", CONFIG.Wallbang and "ON (bullets bypass walls)" or "OFF (clear LOS only)")
	elseif input.KeyCode == CONFIG.KnifeWallbangToggleKey then
		CONFIG.KnifeWallbang = not CONFIG.KnifeWallbang
		notify("Knife Wallbang", CONFIG.KnifeWallbang and "ON (knives pierce walls)" or "OFF")
	elseif input.KeyCode == CONFIG.PredictionCycleKey then
		Pred.cycleMode()
	elseif input.KeyCode == CONFIG.UnmissableSyncKey then
		CONFIG.UnmissableSync = not CONFIG.UnmissableSync
		notify("Unmissable Sync", CONFIG.UnmissableSync and "ON (collinear close-sync)" or "OFF (pure prediction)")
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if localHasKnife() and camera then
			knifeWallbangState.lastThrowClock = os.clock()
			knifeWallbangState.lastThrowDir = camera.CFrame.LookVector
		end
	end
end))

-- Main Heartbeat loop: Prediction + Knife Dodge/Wallbang + Loading Bar + ESP + AutoShoot
local lastEspSync = 0
local wasOnCooldown = false
local lastGrabVisualState = false

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	Pred.update(dt)
	updateKnifeLines(dt)

	if gunGrabActive ~= lastGrabVisualState then
		lastGrabVisualState = gunGrabActive
		setRevolverVisual(gunGrabActive)
	end

	local now = os.clock()
	if not localHasGun() then
		cooldownEnd = 0
	end

	local remaining = cooldownEnd - now
	if remaining > 0 then
		wasOnCooldown = true
		local total = math.max(cooldownTotal, 0.05)
		local progress = math.clamp(1 - (remaining / total), 0, 1)
		cooldownBarBg.Visible = true
		cooldownBarFill.Size = UDim2.fromScale(progress, 1)
		setCrosshairTransparency(CONFIG.CrosshairCooldownTransparency)
	elseif wasOnCooldown then
		wasOnCooldown = false
		cooldownBarFill.Size = UDim2.fromScale(1, 1)
		cooldownBarBg.Visible = false
		setCrosshairTransparency(CONFIG.CrosshairTransparency)
	end

	if rolesDirty or (now - lastEspSync >= 0.25) then
		lastEspSync = now
		syncRoles()
	end

	local canAutoFire = tracker.hasLOS
		or (CONFIG.Wallbang and CONFIG.WallbangAutoShoot and tracker.wallbangReady and (now - lastFailedAutoPeek) > 0.25)
		or (CONFIG.UnmissableSync and CONFIG.WallbangAutoShoot and not tracker.innocentBlocked and (now - lastFailedAutoPeek) > 0.25)
	if CONFIG.AutoShoot and not isShooting and canAutoFire and not tracker.innocentBlocked and remaining <= 0 and tracker.predConfidence >= CONFIG.AutoShootMinConfidence then
		local ls = ensureLocalState()
		if ls.char and ls.char:FindFirstChild("Gun") then
			task.spawn(shootMurderer, true)
		end
	end
end))

screenGui.Destroying:Connect(function()
	scriptActive = false
	gunGrabActive = false
	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
	for p in pairs(playerConns) do
		clearPlayerConns(p)
	end
	cleanupGunAura()
	for rootObj, entry in pairs(dodgeState.thrown) do
		cleanupThrownKnife(entry)
		dodgeState.thrown[rootObj] = nil
	end
	dodgeState.pending = {}
	for rootObj, entry in pairs(knifeWallbangState.active) do
		cleanupLocalKnife(entry)
		knifeWallbangState.active[rootObj] = nil
	end
	knifeWallbangState.pending = {}
	if dodgeState.aimStart then dodgeState.aimStart:Destroy() dodgeState.aimStart = nil end
	if dodgeState.aimEnd then dodgeState.aimEnd:Destroy() dodgeState.aimEnd = nil end
	if predVisuals.dot then predVisuals.dot:Destroy() predVisuals.dot = nil end
	if predVisuals.origin then predVisuals.origin:Destroy() predVisuals.origin = nil end
	for char in pairs(espCache) do
		removePlayerESP(char)
	end
end)

notify("Arethusa", "Loaded: Unmissable Collinear Sync (U) + 8-Model Prediction (P) + Wallbang (V/B).")
