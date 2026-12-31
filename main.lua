if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local localPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local camera = workspace.CurrentCamera

local function getCamera()
	local cur = workspace.CurrentCamera
	if cur and cur ~= camera then
		camera = cur
	end
	return camera or cur
end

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
	PredShooterJumpComp = true, -- auto-adjust aim & shooter origin when jumping or shooting from high ground
	PredShooterJumpBias = 0.48, -- upward chest/head elevation bias (studs) when jumping or aiming down
	PredShooterFallOriginScale = 0.55, -- uplink vertical velocity scale for local jump/fall origin
	AutoShootMinConfidence = 0.42, -- minimum stability confidence [0..1] for AutoShoot
	PredAvatarScaleAware = true, -- auto-calibrate hitbox bounds, clearance & part priority for small/tall avatars
	InnocentSafetyRadius = 0.52, -- spherecast safety margin (studs) so innocents in/near shot path are never hit
	InnocentOvershootCheck = 16, -- behind-target innocent safety check distance (studs) on risky/edge angles
	EquipSyncDelay = 0.10, -- wait after equipping from backpack so server/handle pose syncs
	ShowPredictionDot = true,
	ShowPredOnlyWithGun = false,

	-- Unmissable Collinear Sync (eliminates sideways crossing error on CreateBeam/Shoot)
	UnmissableSync = true, -- toggleable anytime with UnmissableSyncKey
	UnmissableSyncKey = Enum.KeyCode.U,
	UnmissableSyncDist = 9.5, -- safe collinear standoff distance (studs)
	UnmissableSyncWait = 0.072, -- server CFrame sync wait (s)

	-- Shot Tracer Line
	ShowShotLine = true,
	ShotLineDetailed = true, -- outer glow, traveling bolt, muzzle/impact rings & wallbang breach rings
	ShotLineDuration = 0.70, -- seconds to fade out
	ShotLineRadius = 0.06, -- cylinder radius (studs)
	ShotLineColor = Color3.fromRGB(0, 235, 255),
	ShotWallbangColor = Color3.fromRGB(175, 110, 255),

	-- Gun Wallbang (Shoot Through Walls)
	Wallbang = true, -- toggleable anytime with WallbangToggleKey
	WallbangAutoShoot = true, -- allow AutoShoot to wallbang when Wallbang is ON
	WallbangBlinkPeek = true, -- safe corner/standoff peek sync for CreateBeam remotes
	WallbangOriginPush = true, -- wall-exit origin spoofing for Shoot remotes
	WallbangStandOffMin = 11, -- minimum safe standoff from Murderer on blink peek
	WallbangStandOffMax = 19, -- maximum standoff ring radius on blink peek
	WallbangPeekWait = 0.074, -- base replication sync time (s) for blink peek
	WallbangToggleKey = Enum.KeyCode.V,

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

	-- Shell Styling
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

-- Tear down previous Arethusa GUI/adornments first so old Destroying runs before new setup
do
	local roots = {}
	local okHui, hui = pcall(function() return gethui() end)
	if okHui and typeof(hui) == "Instance" then table.insert(roots, hui) end
	local okCore, coreGui = pcall(function() return game:GetService("CoreGui") end)
	if okCore and coreGui then table.insert(roots, coreGui) end
	local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then table.insert(roots, pg) end
	for _, root in ipairs(roots) do
		for _, oldName in ipairs({ CONFIG.GuiName, "ArethusaAdornments" }) do
			local old = root:FindFirstChild(oldName)
			if old then pcall(function() old:Destroy() end) end
		end
	end
end

-- Clean stale world visuals & legacy player boxes on re-execute
for _, name in ipairs({
	"GunAuraLayingCylinder",
	"ArethusaPredDot",
	"ArethusaPredOrigin",
	"ArethusaKnifeAimStart",
	"ArethusaKnifeAimEnd",
	"ArethusaTracerAnchor",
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
local VEC_DOWN_120 = Vector3.new(0, -120, 0)
local originsScratch = {}

local scriptActive = true
local activeCylinder = nil
local activeGunDrop = nil
local activeGunVisuals = { hl = nil, bbg = nil, tl = nil, lastDist = -1 }
local gunGrabActive = false
local connections = {}
local localCharConns = {}
local localBpConns = {}
local playerConns = {}
local playerCharConns = {}
local cooldownEnd = 0
local cooldownTotal = CONFIG.ReloadTime
local filterDirty = true
local shotAdornmentParent = nil
local shotAdornmentAnchor = nil
local peekShooterPosOverride = nil

local localState = {
	char = nil,
	hrp = nil,
	hum = nil,
	head = nil,
	rightHand = nil,
	gun = nil,
	gunHandle = nil,
	hasGun = false,
	dirty = true,
}

local function clearConnList(list)
	for i = #list, 1, -1 do
		list[i]:Disconnect()
		list[i] = nil
	end
end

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
end

local function ensureLocalState()
	local char = localPlayer.Character
	if localState.dirty or localState.char ~= char then
		refreshLocalState()
		return localState
	end
	if char then
		if (localState.hrp and localState.hrp.Parent ~= char)
			or (localState.hum and localState.hum.Parent ~= char)
			or (localState.head and localState.head.Parent ~= char)
		then
			refreshLocalState()
			return localState
		end
		local charGun = char:FindFirstChild("Gun")
		if charGun then
			if localState.gun ~= charGun or not localState.gunHandle or localState.gunHandle.Parent ~= charGun then
				localState.gun = charGun
				localState.gunHandle = charGun:FindFirstChild("Handle")
				localState.hasGun = true
			end
		elseif localState.gun and localState.gun.Parent == char then
			refreshLocalState()
		end
	end
	return localState
end

local function enforceSpeed(char)
	filterDirty = true
	localState.dirty = true
	local hum = char:WaitForChild("Humanoid", 5)
	if hum and scriptActive and char == localPlayer.Character then
		hum.WalkSpeed = CONFIG.TargetWalkSpeed
		table.insert(localCharConns, hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if scriptActive and hum.WalkSpeed ~= CONFIG.TargetWalkSpeed then
				hum.WalkSpeed = CONFIG.TargetWalkSpeed
			end
		end))
	end
end

local function hookLocalContainer(container, connList)
	clearConnList(connList)
	if not container then return end
	table.insert(connList, container.ChildAdded:Connect(function(c)
		if c:IsA("Tool") or c.Name == "HumanoidRootPart" or c.Name == "Head" then
			localState.dirty = true
		end
	end))
	table.insert(connList, container.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") then
			localState.dirty = true
		end
	end))
end

if localPlayer.Character then
	hookLocalContainer(localPlayer.Character, localCharConns)
	task.spawn(enforceSpeed, localPlayer.Character)
end
hookLocalContainer(localPlayer:FindFirstChildOfClass("Backpack"), localBpConns)
table.insert(connections, localPlayer.ChildAdded:Connect(function(c)
	if c:IsA("Backpack") then
		hookLocalContainer(c, localBpConns)
		localState.dirty = true
	end
end))
table.insert(connections, localPlayer.CharacterAdded:Connect(function(char)
	cooldownEnd = 0
	gunGrabActive = false
	filterDirty = true
	localState.dirty = true
	hookLocalContainer(char, localCharConns)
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
	if not p or not p.Parent then
		return false
	end
	local pdata = playerData[p.Name]
	if pdata and pdata.Dead then
		return false
	end
	local char = p.Character
	if not char or not char.Parent then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
		return false
	end
	return char:FindFirstChild("HumanoidRootPart") ~= nil
end

local function hasTool(p, toolName)
	if not p then
		return false
	end
	local bp = p:FindFirstChildOfClass("Backpack")
	if bp then
		for _, c in ipairs(bp:GetChildren()) do
			if c.Name == toolName and c:IsA("Tool") then
				return true
			end
		end
	end
	local char = p.Character
	if char then
		for _, c in ipairs(char:GetChildren()) do
			if c.Name == toolName and c:IsA("Tool") then
				return true
			end
		end
	end
	return false
end

local function findKnifeHolder()
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Parent and isAlive(p) and hasTool(p, "Knife") then
			return p
		end
	end
	return nil
end

local function hasSpawnShield(p)
	local char = p and p.Character
	return char ~= nil and char:FindFirstChildOfClass("ForceField") ~= nil
end

local function isMurdererPlayer(p)
	if not p or not p.Parent or not isAlive(p) then
		return false
	end
	if hasTool(p, "Knife") then
		return true
	end
	local pdata = playerData[p.Name]
	local role = pdata and pdata.Role
	if role ~= "Murderer" then
		return false
	end
	if hasTool(p, "Gun") or role == "Sheriff" or role == "Hero" then
		return false
	end
	local knifeHolder = findKnifeHolder()
	if knifeHolder and knifeHolder ~= p then
		return false
	end
	return true
end

local function refreshRoles()
	local murd, sher, hero = nil, nil, nil
	local players = Players:GetPlayers()

	-- Pass 1: authoritative live Knife tool beats potentially stale playerData.Role
	for _, p in ipairs(players) do
		if isAlive(p) then
			local pdata = playerData[p.Name]
			local role = pdata and pdata.Role

			if not murd and hasTool(p, "Knife") then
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

	-- Pass 2: only fall back to playerData.Role == "Murderer" if nobody holds Knife
	if not murd then
		for _, p in ipairs(players) do
			if isAlive(p) and not hasTool(p, "Gun") and not hasSpawnShield(p) then
				local pdata = playerData[p.Name]
				local role = pdata and pdata.Role
				if role == "Murderer" and role ~= "Sheriff" and role ~= "Hero" then
					murd = p
					break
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
	prevSnapPosY = nil,
	prevSnapTime = 0,
	measVelY = 0,
	lastRawVelY = 0,
	wasAirborne = false,
	lastAirTransition = 0,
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

	avatar = {
		height = 5.0,
		standOffset = 3.0,
		headTopOffset = 2.4,
		torsoCheckOffset = 1.2,
		bodyRadius = 1.0,
		heightScale = 1.0,
		widthScale = 1.0,
		sizeClass = "NORM",
		partOrder = nil,
		lastScan = 0,
	},

	angle = {
		distXZ = 25,
		dist3D = 25,
		elevDeg = 0,
		heightDiff = 0,
		crossing = 0,
		closing = 0,
		facingMe = 0,
		angularRate = 0,
		shooterAirborne = false,
		shooterVelY = 0,
		jumpAdjustY = 0,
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
		sharp = { 0, 0, 0, 0, 0, 0, 0 },
		priorW = { 0.20, 0.18, 0.14, 0.12, 0.14, 0.08, 0.14 },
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

local function refreshWorldFilters()
	local mapFilter = {}
	local losFilter = {}
	local innocentFilter = {}

	local function addWorldExcl(inst)
		if inst then
			table.insert(mapFilter, inst)
			table.insert(losFilter, inst)
		end
	end
	addWorldExcl(activeGunDrop)
	addWorldExcl(activeCylinder)
	addWorldExcl(predVisuals.dot)
	addWorldExcl(predVisuals.origin)
	addWorldExcl(shotAdornmentAnchor)

	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		if c then
			table.insert(mapFilter, c)
			if p == localPlayer or c == tracker.char or p == tracker.player or not isAlive(p) then
				table.insert(losFilter, c)
			else
				table.insert(innocentFilter, c)
			end
		end
	end

	mapParams.FilterDescendantsInstances = mapFilter
	losParams.FilterDescendantsInstances = losFilter
	innocentParams.FilterDescendantsInstances = innocentFilter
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
	if ls.hrp and ls.hrp.Parent then
		n = n + 1
		originsScratch[n] = ls.hrp.Position
	elseif ls.rightHand and ls.rightHand.Parent then
		n = n + 1
		originsScratch[n] = ls.rightHand.Position
	end
	local cam = getCamera()
	if n == 0 and cam then
		n = n + 1
		originsScratch[n] = cam.CFrame.Position
	end

	if includeFutureSelf and ls.hrp and ls.hrp.Parent and n > 0 then
		local myVel = ls.hrp.AssemblyLinearVelocity
		local myHum = ls.hum
		local myH = Vector3.new(myVel.X, 0, myVel.Z)
		local myState = myHum and myHum:GetState()
		local shooterAir = CONFIG.PredShooterJumpComp and myHum and (
			myState == Enum.HumanoidStateType.Jumping
			or myState == Enum.HumanoidStateType.Freefall
			or (myHum.FloorMaterial == Enum.Material.Air and math.abs(myVel.Y) > 2.5)
		)
		if myH.Magnitude > 2.0 or shooterAir then
			local uplink = math.clamp(tracker.smoothPing * 0.5, 0.02, 0.22)
			local dy = 0
			if shooterAir then
				local uV = uplink * CONFIG.PredShooterFallOriginScale
				dy = math.clamp(myVel.Y * uV - 0.5 * workspace.Gravity * uV * uV, -8, 8)
			end
			local step = Vector3.new(myVel.X * uplink, dy, myVel.Z * uplink)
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

local spherecastSupported = nil
local function safeSpherecast(origin, radius, dirVec, params)
	if spherecastSupported == false then
		return nil
	end
	local ok, hit = pcall(function()
		return workspace:Spherecast(origin, radius, dirVec, params)
	end)
	if ok then
		spherecastSupported = true
		return hit
	end
	spherecastSupported = false
	return nil
end

local function pointSegmentDistSq(pt, a, ab, abLenSq)
	local ap = pt - a
	local t = math.clamp(ap:Dot(ab) / math.max(abLenSq, 1e-6), 0, 1)
	local closest = a + ab * t
	local diff = pt - closest
	return diff:Dot(diff), t
end

local function isInnocentNearSegment(origin, targetPos, iParams)
	local delta = targetPos - origin
	local dist = delta.Magnitude
	if dist < 0.05 then
		return false
	end
	local dir = delta / dist

	-- 1. Direct body raycast
	if workspace:Raycast(origin, delta, iParams) ~= nil then
		return true
	end

	-- 2. Tight graze spherecast across full path + wider safety spherecast before target
	local tightHit = safeSpherecast(origin, 0.28, delta, iParams)
	if tightHit then
		return true
	end
	if dist > 1.6 then
		local preDist = dist - 1.35
		local preHit = safeSpherecast(origin, CONFIG.InnocentSafetyRadius, dir * preDist, iParams)
		if preHit then
			return true
		end
	end

	-- 3. Predicted innocent movement check so moving innocents stepping into line are protected
	local lenSq = dist * dist
	local predInnT = math.clamp((tracker.effectiveLead or 0.10) * 0.85, 0.03, 0.22)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer and p ~= tracker.player and isAlive(p) then
			local c = p.Character
			if c and c ~= tracker.char then
				local ihrp = c:FindFirstChild("HumanoidRootPart")
				local ihum = c:FindFirstChildOfClass("Humanoid")
				if ihrp and ihrp:IsA("BasePart") then
					local innR = math.clamp(math.max(ihrp.Size.X, ihrp.Size.Z) * 0.55, 0.55, 1.45)
					local innH = math.max(2.4, (ihum and (ihum.HipHeight + ihrp.Size.Y) or 4.5) * 0.65)
					local iVel = ihrp.AssemblyLinearVelocity
					local iPosNow = ihrp.Position
					local moving = (iVel.X * iVel.X + iVel.Z * iVel.Z) > 1.0
					local checkCount = moving and 2 or 1
					for ci = 1, checkCount do
						local checkPos = (ci == 1) and iPosNow or (iPosNow + Vector3.new(iVel.X * predInnT, 0, iVel.Z * predInnT))
						local dSq, tProj = pointSegmentDistSq(checkPos, origin, delta, lenSq)
						if tProj > 0.02 and tProj < 0.96 then
							local closest = origin + delta * tProj
							local dx = checkPos.X - closest.X
							local dz = checkPos.Z - closest.Z
							local dy = math.abs(checkPos.Y - closest.Y)
							if (dx * dx + dz * dz) < (innR + 0.36) ^ 2 and dy < (innH + 0.45) then
								return true
							end
						elseif tProj <= 0.02 and dSq < 1.0 then
							return true
						end
					end
				end
			end
		end
	end

	return false
end

local function isOvershootHitInnocent(origin, targetPos, iParams, mParams)
	local delta = targetPos - origin
	local dist = delta.Magnitude
	if dist < 0.5 then
		return false
	end
	local dir = delta / dist
	local lookDist = CONFIG.InnocentOvershootCheck
	if lookDist <= 0.5 then
		return false
	end
	local wallHit = workspace:Raycast(targetPos, dir * lookDist, mParams)
	local checkLen = wallHit and math.min(lookDist, wallHit.Distance) or lookDist
	if checkLen <= 0.45 then
		return false
	end
	local startBehind = targetPos + dir * 0.35
	local segBehind = dir * (checkLen - 0.35)
	if workspace:Raycast(startBehind, segBehind, iParams) ~= nil then
		return true
	end
	if safeSpherecast(startBehind, 0.24, segBehind, iParams) ~= nil then
		return true
	end
	return false
end

local function isLineBlockedByInnocent(origin, targetPos, checkAllLocalOrigins, checkOvershootRisk)
	local iParams = getInnocentParams()
	if #iParams.FilterDescendantsInstances == 0 then
		return false
	end
	if isInnocentNearSegment(origin, targetPos, iParams) then
		return true
	end
	if checkAllLocalOrigins then
		local ls = ensureLocalState()
		for _, alt in ipairs({
			ls.gunHandle and ls.gunHandle.Parent and ls.gunHandle.Position or nil,
			ls.head and ls.head.Parent and ls.head.Position or nil,
			ls.hrp and ls.hrp.Parent and ls.hrp.Position or nil,
		}) do
			if alt and (alt - origin).Magnitude > 0.25 then
				if isInnocentNearSegment(alt, targetPos, iParams) then
					return true
				end
			end
		end
	end
	if checkOvershootRisk then
		if isOvershootHitInnocent(origin, targetPos, iParams, getMapParams()) then
			return true
		end
	end
	return false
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

local CORE_BODY_PARTS = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	Torso = true,
	HumanoidRootPart = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	LeftFoot = true,
	RightFoot = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
}

local TORSO_EXTENT_PARTS = {
	UpperTorso = true,
	LowerTorso = true,
	Torso = true,
	HumanoidRootPart = true,
}

function Pred.getExactStandingOffset(hrp, hum)
	if hrp and hum then
		if hum.RigType == Enum.HumanoidRigType.R15 or hum.HipHeight > 0.25 then
			return math.clamp(hum.HipHeight + (hrp.Size.Y * 0.5), 0.55, 12.0)
		end
		local char = hrp.Parent
		local leg = char and (char:FindFirstChild("Left Leg") or char:FindFirstChild("Right Leg"))
		local legLen = (leg and leg:IsA("BasePart")) and leg.Size.Y or (hrp.Size.Y * 1.0)
		return math.clamp(legLen + (hrp.Size.Y * 0.5), 0.70, 12.0)
	end
	return 3.0
end

function Pred.computeAvatarProfile(char, hrp, hum)
	local av = tracker.avatar
	if not char or not hrp then
		av.height = 5.0
		av.standOffset = 3.0
		av.headTopOffset = 2.4
		av.torsoCheckOffset = 1.2
		av.bodyRadius = 1.0
		av.heightScale = 1.0
		av.widthScale = 1.0
		av.sizeClass = "NORM"
		av.partOrder = nil
		return av
	end

	local exactStand = Pred.getExactStandingOffset(hrp, hum)
	if not CONFIG.PredAvatarScaleAware then
		av.height = 5.0
		av.standOffset = exactStand
		av.headTopOffset = 2.4
		av.torsoCheckOffset = 1.2
		av.bodyRadius = 1.0
		av.heightScale = 1.0
		av.widthScale = 1.0
		av.sizeClass = "NORM"
		av.partOrder = nil
		return av
	end

	local hrpCF = hrp.CFrame
	local minRelY = math.huge
	local maxRelY = -math.huge
	local maxHalfWidth = 0.35

	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("BasePart") and CORE_BODY_PARTS[child.Name] then
			local relPos = hrpCF:PointToObjectSpace(child.Position)
			local halfY = child.Size.Y * 0.5
			if child.Name ~= "HumanoidRootPart" then
				if (relPos.Y - halfY) < minRelY then
					minRelY = relPos.Y - halfY
				end
				if (relPos.Y + halfY) > maxRelY then
					maxRelY = relPos.Y + halfY
				end
			end
			if TORSO_EXTENT_PARTS[child.Name] then
				local hw = math.max(child.Size.X, child.Size.Z) * 0.5 + math.max(math.abs(relPos.X), math.abs(relPos.Z)) * 0.35
				if hw > maxHalfWidth then
					maxHalfWidth = hw
				end
			end
		end
	end

	if minRelY == math.huge then minRelY = -exactStand end
	if maxRelY == -math.huge then maxRelY = exactStand * 0.8 end

	local measuredStand = math.clamp(-minRelY, 0.55, 12.0)
	local standOffset = (hum and hum.RigType == Enum.HumanoidRigType.R15 and hum.HipHeight > 0.15)
		and (exactStand * 0.65 + measuredStand * 0.35)
		or measuredStand
	local headTopOffset = math.clamp(maxRelY, 0.55, 8.5)
	local bodyHeight = math.clamp(standOffset + headTopOffset, 1.3, 16.0)
	local bodyRadius = math.clamp(maxHalfWidth, 0.38, 2.5)
	local heightScale = math.clamp(bodyHeight / 5.0, 0.30, 2.60)
	local widthScale = math.clamp(bodyRadius / 1.0, 0.38, 2.40)

	av.standOffset = standOffset
	av.headTopOffset = headTopOffset
	av.torsoCheckOffset = math.clamp(headTopOffset * 0.52, 0.30, 4.2)
	av.height = bodyHeight
	av.bodyRadius = bodyRadius
	av.heightScale = heightScale
	av.widthScale = widthScale
	av.sizeClass = (bodyHeight < 3.85 or bodyRadius < 0.72) and "SMALL"
		or ((bodyHeight > 6.25 or heightScale > 1.25) and "TALL" or "NORM")
	av.lastScan = os.clock()
	return av
end

function Pred.getLocalClearance()
	local ls = ensureLocalState()
	local hrp, hum, head = ls.hrp, ls.hum, ls.head
	if not hrp then
		return 3.0, 2.5, 1.05
	end
	local stand = Pred.getExactStandingOffset(hrp, hum)
	local headTop = 2.4
	if head and head:IsA("BasePart") then
		headTop = math.max(0.65, (head.Position.Y - hrp.Position.Y) + head.Size.Y * 0.5)
	else
		headTop = math.max(0.65, stand * 0.8)
	end
	local rad = math.clamp(math.max(hrp.Size.X, hrp.Size.Z) * 0.55, 0.55, 2.2)
	return stand, headTop, rad
end

function Pred.getDynamicPartPriority(murdChar)
	local baseList
	if tracker.isAirborne then
		baseList = Pred.AIM_PART_PRIORITY_AIR
	elseif CONFIG.PredAngleSmart and tracker.angle.elevDeg > 18 then
		baseList = Pred.AIM_PART_PRIORITY_HIGH_ELEV
	else
		baseList = Pred.AIM_PART_PRIORITY
	end

	if not CONFIG.PredAvatarScaleAware or not murdChar then
		return baseList
	end

	local av = tracker.avatar
	local scored = {}
	local isHighElev = CONFIG.PredAngleSmart and tracker.angle.elevDeg > 18
	for idx, partName in ipairs(baseList) do
		local part = murdChar:FindFirstChild(partName)
		if part and part:IsA("BasePart") and (part.CanQuery ~= false or partName == "HumanoidRootPart") then
			local s = part.Size
			local area = math.max(0.05, ((s.X * 0.72 + s.Z * 0.28) * s.Y))
			local roleWeight = 1.0
			if partName == "UpperTorso" or partName == "Torso" then
				roleWeight = 1.24
			elseif partName == "LowerTorso" then
				roleWeight = (av.sizeClass == "SMALL") and 1.08 or ((av.sizeClass == "TALL") and 1.04 or 0.96)
			elseif partName == "Head" then
				if tracker.isAirborne then
					roleWeight = 0.72
				elseif isHighElev then
					roleWeight = 1.26
				elseif av.sizeClass == "SMALL" then
					-- Bighead / chibi small avatars: reward large Head, penalize tiny Head
					roleWeight = (area >= 0.85) and 1.15 or 0.82
				else
					roleWeight = 0.92
				end
			elseif partName == "HumanoidRootPart" then
				-- Visible solid limbs are guaranteed server-hittable; keep HRP as solid fallback / center anchor
				roleWeight = (part.Transparency < 0.95) and 1.10 or (tracker.isAirborne and 0.78 or 0.58)
			end
			local score = math.sqrt(area) * roleWeight - (idx * 0.02)
			table.insert(scored, { name = partName, score = score })
		end
	end

	if #scored == 0 then
		return baseList
	end
	table.sort(scored, function(a, b) return a.score > b.score end)
	local out = {}
	for i = 1, #scored do
		out[i] = scored[i].name
	end
	return out
end

function Pred.resolveTargetWithLOS(murdChar, delta, origins, _unusedLosParams, allowCornerSweep)
	local nOrigins = #origins
	if nOrigins == 0 then
		return nil, nil, nil, false, false
	end

	local mParams = getMapParams()
	local iParams = getInnocentParams()
	local hasInnocents = #iParams.FilterDescendantsInstances > 0
	local ls = ensureLocalState()
	local checkSecond = (nOrigins >= 2) and (ls.hrp ~= nil)
		and (Vector3.new(ls.hrp.AssemblyLinearVelocity.X, 0, ls.hrp.AssemblyLinearVelocity.Z).Magnitude > 1.0 or tracker.angle.shooterAirborne)

	local priorityList = Pred.getDynamicPartPriority(murdChar)
	local sawInnocentBlock = false
	local behindFallback = nil

	local function isPointClearOfMap(pt)
		if not isClearFromOrigin(origins[1], pt, mParams) then
			return false
		end
		if checkSecond and not isClearFromOrigin(origins[2], pt, mParams) then
			return false
		end
		return true
	end

	local function isPointBlockedByInnocent(pt)
		if not hasInnocents then
			return false
		end
		if isLineBlockedByInnocent(origins[1], pt, true, false) then
			return true
		end
		if checkSecond and isLineBlockedByInnocent(origins[2], pt, false, false) then
			return true
		end
		return false
	end

	for i = 1, #priorityList do
		local partName = priorityList[i]
		local part = murdChar:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			local pt = part.Position + delta
			local blockedInn = isPointBlockedByInnocent(pt)
			if blockedInn then
				sawInnocentBlock = true
			elseif isPointClearOfMap(pt) then
				-- Prefer a part without an innocent directly behind the miss-ray
				if hasInnocents and isOvershootHitInnocent(origins[1], pt, iParams, mParams) then
					if not behindFallback then
						behindFallback = { pt = pt, name = partName, part = part }
					end
				else
					return pt, partName, part, true, false
				end
			end
		end
	end

	if behindFallback then
		local riskyBehind = (tracker.predConfidence < 0.72) or (tracker.avatar.sizeClass == "SMALL" and tracker.parabolic.velXZ.Magnitude > 5.0)
		if not riskyBehind then
			return behindFallback.pt, behindFallback.name, behindFallback.part, true, false
		else
			sawInnocentBlock = true
		end
	end

	if allowCornerSweep then
		for _, partName in ipairs(priorityList) do
			local part = murdChar:FindFirstChild(partName)
			if part and part:IsA("BasePart") and part.Size.X >= 0.32 then
				local center = part.Position + delta
				local inset = (part.Size.X < 0.7) and 0.18 or 0.24
				local rx = part.CFrame.RightVector * (part.Size.X * inset)
				local ry = part.CFrame.UpVector * (part.Size.Y * inset)
				for i = 1, 4 do
					local off = (i == 1 and rx) or (i == 2 and -rx) or (i == 3 and ry) or -ry
					local pt = center + off
					if isPointBlockedByInnocent(pt) then
						sawInnocentBlock = true
					elseif isPointClearOfMap(pt) then
						-- Never shoot a corner/edge slice if an innocent stands right behind it
						if hasInnocents and isOvershootHitInnocent(origins[1], pt, iParams, mParams) then
							sawInnocentBlock = true
						else
							return pt, partName, part, true, false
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
	local av = Pred.computeAvatarProfile(char, hrp, hum)
	local standOff = av.standOffset

	tracker.player = p
	tracker.char = char
	tracker.hrp = hrp
	tracker.hum = hum
	tracker.lastPos = pos
	tracker.lastSnapshotPos = pos
	tracker.lastSnapshotTime = now
	tracker.prevSnapPosY = pos.Y
	tracker.prevSnapTime = now
	tracker.measVelY = initVel.Y
	tracker.lastRawVelY = initVel.Y
	tracker.wasAirborne = false
	tracker.lastAirTransition = now
	tracker.standingOffset = standOff
	tracker.walkCap = hum and math.clamp(hum.WalkSpeed + 1.5, 16, CONFIG.PredMaxSpeed) or 18.5
	tracker.isAirborne = false
	tracker.isClimbingOrSwim = false
	tracker.isStopped = false
	tracker.frameCount = 0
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
	tracker.angle.heightDiff = 0
	tracker.angle.crossing = 0
	tracker.angle.closing = 0
	tracker.angle.facingMe = 0
	tracker.angle.angularRate = 0
	tracker.angle.shooterAirborne = false
	tracker.angle.shooterVelY = 0
	tracker.angle.jumpAdjustY = 0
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

	tracker.strafe.ring = { { t = now, pos = pos } }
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

	local av = tracker.avatar
	local wallMargin = math.clamp((av.bodyRadius or 1.0) + 0.08, 0.42, 2.2)
	local torsoY = av.torsoCheckOffset or 1.15
	local headSlopeY = math.max(0.55, (av.headTopOffset or 2.4) - 0.12)
	local shinY = -math.max(0.20, (tracker.standingOffset or 3.0) * 0.42)

	local steps = subSteps or 2
	local stepVec = dispXZ / steps
	local curPos = Vector3.new(startPos.X, startPos.Y, startPos.Z)

	for _ = 1, steps do
		local remLen = math.sqrt(stepVec.X * stepVec.X + stepVec.Z * stepVec.Z)
		if remLen < 0.02 then break end

		local hit = workspace:Raycast(curPos, stepVec, mParams)
		if not hit then
			hit = workspace:Raycast(curPos + Vector3.new(0, torsoY, 0), stepVec, mParams)
		end
		if not hit and (av.sizeClass == "TALL" or av.sizeClass == "SMALL") then
			hit = workspace:Raycast(curPos + Vector3.new(0, shinY, 0), stepVec, mParams)
		end

		if hit then
			local handledSlope = false
			if hit.Normal.Y >= 0.50 then
				local headClear = workspace:Raycast(curPos + Vector3.new(0, headSlopeY, 0), stepVec, mParams)
				if not headClear or headClear.Normal.Y >= 0.50 then
					local climbY = math.max(curPos.Y, hit.Position.Y + tracker.standingOffset)
					curPos = Vector3.new(curPos.X + stepVec.X, climbY, curPos.Z + stepVec.Z)
					handledSlope = true
				else
					hit = headClear
				end
			end
			if not handledSlope then
				local hitDist = (Vector3.new(hit.Position.X, 0, hit.Position.Z) - Vector3.new(curPos.X, 0, curPos.Z)).Magnitude
				local nFlat, nMag = Pred.safeUnitXZ(hit.Normal)
				local safeStop = math.max(0, hitDist - wallMargin)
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
						if not hit2 then
							hit2 = workspace:Raycast(slidPos + Vector3.new(0, torsoY, 0), slideRay, mParams)
						end
						if hit2 then
							local d2 = math.max(0, (Vector3.new(hit2.Position.X, 0, hit2.Position.Z) - Vector3.new(slidPos.X, 0, slidPos.Z)).Magnitude - wallMargin)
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
	local av = tracker.avatar
	local headTop = av.headTopOffset or 2.4
	local headClear = math.max(0.45, headTop + 0.15)

	if tracker.isClimbingOrSwim then
		return Vector3.new(destXZ.X, startPos.Y + velY * t, destXZ.Z)
	end

	if tracker.isAirborne then
		local maxUpVel = 64
		if tracker.hum then
			if tracker.hum.UseJumpPower then
				maxUpVel = math.max(60, tracker.hum.JumpPower + 10)
			else
				maxUpVel = math.max(60, math.sqrt(2 * g * tracker.hum.JumpHeight) + 10)
			end
		end
		local effVelY = math.clamp(velY, -260, maxUpVel)
		local y = startPos.Y + effVelY * t - 0.5 * g * t * t

		local apexY = (effVelY > 0) and (startPos.Y + (effVelY * effVelY) / (2 * g)) or startPos.Y
		local ceilCapY = math.max(startPos.Y, apexY) + headClear
		if effVelY > 1.5 then
			local riseTime = math.min(t, effVelY / g)
			local riseDelta = effVelY * riseTime - 0.5 * g * riseTime * riseTime
			local ceilHit = workspace:Raycast(startPos, Vector3.new(0, riseDelta + headClear + 0.2, 0), mParams)
			if ceilHit then
				local maxY = math.max(startPos.Y - 0.5, ceilHit.Position.Y - headClear)
				ceilCapY = math.min(ceilCapY, ceilHit.Position.Y - 0.35)
				apexY = math.min(apexY, maxY)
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
			local overheadHit = workspace:Raycast(startPos, Vector3.new(0, headClear + 1.5, 0), mParams)
			if overheadHit then
				ceilCapY = math.min(ceilCapY, overheadHit.Position.Y - 0.35)
			end
		end

		local probeY
		if effVelY > 1.5 then
			probeY = math.min(math.max(startPos.Y, y) + math.clamp(headTop * 0.3, 0.25, 0.85), ceilCapY)
		else
			probeY = math.min(startPos.Y - math.max(0.15, stand * 0.42), ceilCapY)
		end
		local probeOrigin = Vector3.new(destXZ.X, probeY, destXZ.Z)
		local floorHit = workspace:Raycast(probeOrigin, VEC_DOWN_120, mParams)
		if floorHit then
			local groundY = floorHit.Position.Y + stand
			local dh = startPos.Y - groundY
			if dh >= -0.05 then
				if dh <= 0.05 and effVelY <= 0 then
					y = groundY
				else
					local tLand = (effVelY + math.sqrt(math.max(0, effVelY * effVelY + 2 * g * dh))) / g
					if t >= tLand or y < groundY then
						y = groundY
					end
				end
			elseif effVelY > 0 and groundY <= (apexY + 0.45) then
				local disc = effVelY * effVelY + 2 * g * dh
				if disc >= 0 then
					local tLand = (effVelY + math.sqrt(disc)) / g
					if t >= tLand and (groundY - startPos.Y) <= math.max(8.5, stand + 4.5) then
						y = math.max(y, groundY)
					end
				end
			elseif effVelY <= 0 and y < groundY and (groundY - startPos.Y) <= math.clamp(stand * 0.35, 0.55, 1.4) then
				y = groundY
			end
		end
		return Vector3.new(destXZ.X, y, destXZ.Z)
	end

	local topOffset = math.max(0.55, headTop + 0.35)
	local downDist = -(topOffset + stand + 4.5)
	local downVec = Vector3.new(0, downDist, 0)
	local maxStepUp = math.clamp(stand * 0.95, 1.35, 4.8)
	local maxStepDown = math.clamp(stand * 0.85, 1.25, 4.2)

	local dx = destXZ.X - startPos.X
	local dz = destXZ.Z - startPos.Z
	local horizDist = math.sqrt(dx * dx + dz * dz)
	if horizDist < 0.02 then
		local groundCheck = workspace:Raycast(Vector3.new(startPos.X, startPos.Y + topOffset, startPos.Z), downVec, mParams)
		if groundCheck then
			local gY = groundCheck.Position.Y + stand
			if math.abs(gY - startPos.Y) <= math.clamp(stand * 0.3, 0.45, 1.2) then
				return Vector3.new(startPos.X, gY, startPos.Z)
			end
		end
		return Vector3.new(startPos.X, startPos.Y, startPos.Z)
	end

	local lowCeil = workspace:Raycast(startPos, Vector3.new(0, topOffset, 0), mParams)
	if lowCeil then
		topOffset = math.max(0.25, (lowCeil.Position.Y - startPos.Y) - 0.2)
		downVec = Vector3.new(0, -(topOffset + stand + 4.5), 0)
	end
	local midHit = workspace:Raycast(Vector3.new(0.5 * (startPos.X + destXZ.X), startPos.Y + topOffset, 0.5 * (startPos.Z + destXZ.Z)), downVec, mParams)
	local destHit = workspace:Raycast(Vector3.new(destXZ.X, startPos.Y + topOffset, destXZ.Z), Vector3.new(0, -(topOffset + stand + 50), 0), mParams)
	local minDropY = startPos.Y + math.min(0, velY) * t - 0.5 * g * t * t

	if destHit then
		local targetGroundY = destHit.Position.Y + stand
		local diff = targetGroundY - startPos.Y
		if diff > 0 and diff <= maxStepUp then
			local midDiff = midHit and ((midHit.Position.Y + stand) - startPos.Y) or diff
			local maxClimb = math.max(1.2 * (av.heightScale or 1.0), horizDist * 1.15)
			if midDiff >= -0.8 and midDiff <= (diff + 0.65) then
				return Vector3.new(destXZ.X, startPos.Y + math.min(diff, maxClimb), destXZ.Z)
			end
			return Vector3.new(destXZ.X, startPos.Y, destXZ.Z)
		elseif diff <= 0 and diff >= -maxStepDown then
			return Vector3.new(destXZ.X, math.max(targetGroundY, minDropY), destXZ.Z)
		end
	end

	-- Walking/running off a ledge: multi-point floor-edge detection before gravity drop begins
	local fEdge = 0
	for _, frac in ipairs({ 0.20, 0.45, 0.70, 0.88 }) do
		local pHit = workspace:Raycast(Vector3.new(startPos.X + dx * frac, startPos.Y + topOffset, startPos.Z + dz * frac), downVec, mParams)
		if pHit and ((pHit.Position.Y + stand) - startPos.Y) >= -maxStepDown then
			fEdge = frac
		else
			break
		end
	end
	local tFall = t * (1 - fEdge)
	local dropY = startPos.Y + math.min(0, velY) * tFall - 0.5 * g * tFall * tFall
	if destHit then
		return Vector3.new(destXZ.X, math.max(destHit.Position.Y + stand, dropY), destXZ.Z)
	end
	return Vector3.new(destXZ.X, dropY, destXZ.Z)
end

function Pred.computeAngleProfile(shooterPos, murdPos, murdVelXZ, murdLookXZ)
	local prof = tracker.angle
	if not shooterPos then
		prof.leadScale = 1.0
		prof.jumpAdjustY = 0
		prof.shooterAirborne = false
		prof.shooterVelY = 0
		prof.heightDiff = 0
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
	prof.heightDiff = -delta.Y

	local shooterAir = false
	local shooterVy = 0
	if not peekShooterPosOverride then
		local ls = ensureLocalState()
		if ls.hrp and ls.hrp.Parent and ls.hum and ls.hum.Parent then
			shooterVy = ls.hrp.AssemblyLinearVelocity.Y
			local sState = ls.hum:GetState()
			if sState == Enum.HumanoidStateType.Jumping
				or sState == Enum.HumanoidStateType.Freefall
				or (ls.hum.FloorMaterial == Enum.Material.Air and math.abs(shooterVy) > 2.5)
			then
				shooterAir = true
			end
		end
	end
	prof.shooterAirborne = shooterAir
	prof.shooterVelY = shooterVy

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
	local jumpAdjustY = 0

	if CONFIG.PredAngleSmart then
		if shooterAir then
			tag = "JUMP"
		elseif tracker.isAirborne then
			tag = (tracker.kalman.velY < -6) and "FALL" or "AIR"
		elseif prof.elevDeg < -14 then
			tag = "ABOVE"
		elseif prof.elevDeg > 18 then
			tag = "BELOW"
		elseif math.abs(prof.angularRate) > 0.42 and distXZ < 34 then
			tag = "ORBIT"
		elseif prof.crossing > 0.72 then
			tag = "CROSS"
		elseif prof.closing > 0.65 then
			tag = "RUSH"
		elseif prof.closing < -0.65 then
			tag = "AWAY"
		end

		local crossBoost = math.clamp((distXZ - 14) / 55, 0, 0.08) * prof.crossing
		local rushTrim = math.clamp((26 - distXZ) / 24, 0, 0.18) * math.max(0, prof.closing)
		local awayTrim = 0.045 * math.max(0, -prof.closing)
		local orbitBoost = math.clamp((math.abs(prof.angularRate) - 0.35) * 0.08, 0, 0.06)
		local av = tracker.avatar
		local wScale = av.widthScale or 1.0
		local smallStrafeBonus = (wScale < 0.85) and math.clamp((0.85 - wScale) * 0.16, 0, 0.08) or 0
		local strafeDamp = (tracker.strafe.oscScore > 0.28)
			and ((0.12 + smallStrafeBonus) * tracker.strafe.oscScore * (0.45 + 0.55 * math.max(0, prof.facingMe)))
			or 0
		local smallJitterTrim = (wScale < 0.80 and tracker.pingJitter > 0.025)
			and (math.clamp(tracker.pingJitter * 0.65, 0, 0.06) * prof.crossing)
			or 0
		local smallTurnTrim = (wScale < 0.82 and math.abs(tracker.corner.yawRate) > 1.6)
			and math.clamp((0.85 - wScale) * 0.14, 0, 0.06)
			or 0
		scale = scale + crossBoost + orbitBoost - rushTrim - awayTrim - strafeDamp - smallJitterTrim - smallTurnTrim

		if prof.elevDeg < -14 then
			scale = scale + 0.025 * math.clamp((-prof.elevDeg - 14) / 30, 0, 1)
		elseif prof.elevDeg > 18 then
			scale = scale + 0.030 * math.clamp((prof.elevDeg - 18) / 30, 0, 1)
		end

		if tracker.isAirborne then
			scale = scale + 0.03 * prof.crossing
			if tracker.kalman.velY < -35 then
				scale = scale - 0.03
			end
		end
	end

	if CONFIG.PredShooterJumpComp and (shooterAir or prof.heightDiff > 2.0) then
		local hScale = math.clamp(tracker.avatar.heightScale or 1.0, 0.35, 1.40)
		local downRatio = math.clamp(-prof.elevDeg / 45, 0, 1)
		local heightFactor = math.clamp(prof.heightDiff / 14, 0, 1)
		local jumpFactor = shooterAir and (0.50 + 0.40 * math.clamp(math.abs(shooterVy) / 45, 0, 1)) or 0
		local distFactor = math.clamp(dist3D / 36, 0.25, 1.0)
		local velComp = shooterAir and (
			(shooterVy < -3 and math.clamp((-shooterVy) * 0.006, 0, 0.20))
			or (shooterVy > 3 and math.clamp(shooterVy * 0.004, 0, 0.14))
			or 0
		) or 0
		local rawBias = math.clamp(
			(CONFIG.PredShooterJumpBias * math.max(jumpFactor, 0.75 * math.max(downRatio, heightFactor)) * distFactor + velComp) * hScale,
			0,
			0.82
		)
		-- Keep airborne targets centered on torso/HRP for maximum vertical fall/jump margin
		if tracker.isAirborne then
			jumpAdjustY = (tracker.kalman.velY < -12) and 0 or math.min(rawBias, 0.18 * hScale)
		else
			jumpAdjustY = rawBias
		end
		if shooterAir then
			scale = scale + 0.02
		end
	end

	prof.jumpAdjustY = jumpAdjustY
	prof.leadScale = math.clamp(scale, 0.72, 1.14)
	prof.tag = tag
	return prof
end

function Pred.updateKalman(pos, rawVelXZ, rawVelY, dt, isPacketStall, murdHum, measVy, hasFreshMeasVy, hasNewVelSample, justLaunchedJump)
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
		local predVy = math.clamp(k.velY - workspace.Gravity * dt, -260, 120)
		local clampedRawY = math.clamp(rawVelY, -260, 120)
		if justLaunchedJump then
			local jumpV = clampedRawY
			if jumpV < 18 and murdHum then
				jumpV = murdHum.UseJumpPower and murdHum.JumpPower or math.sqrt(2 * workspace.Gravity * murdHum.JumpHeight)
			end
			k.velY = math.clamp(jumpV, 12, 120)
		elseif hasFreshMeasVy or hasNewVelSample then
			local obsVy = clampedRawY
			if hasFreshMeasVy then
				if math.abs(measVy - clampedRawY) < 28 then
					obsVy = clampedRawY * 0.58 + measVy * 0.42
				elseif math.abs(measVy - predVy) < math.abs(clampedRawY - predVy) then
					obsVy = measVy
				end
			end
			if (obsVy > 18 and k.velY < 8) or math.abs(obsVy - predVy) > 16 then
				k.velY = obsVy
			else
				k.velY = math.clamp(predVy + (obsVy - predVy) * 0.68, -260, 120)
			end
		else
			k.velY = predVy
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

function Pred.updateParabolic(murdHum, rawVel, dt, isPacketStall, measVy, hasFreshMeasVy, hasNewVelSample, justLaunchedJump)
	local pState = tracker.parabolic
	local cap = tracker.walkCap
	local rawXZ = Vector3.new(rawVel.X, 0, rawVel.Z)
	local rawDir, rawSpd = Pred.safeUnitXZ(rawXZ)
	local mdDir, mdMag = Pred.safeUnitXZ(murdHum.MoveDirection)
	local walkSpd = math.clamp(murdHum.WalkSpeed, 14, cap)

	local fusedXZ
	if tracker.isAirborne then
		if mdMag > 0.1 and rawSpd > 1.5 then
			local align = rawDir:Dot(mdDir)
			if align < 0.45 then
				local intentXZ = mdDir * math.max(rawSpd * 0.85, walkSpd * 0.80)
				fusedXZ = rawXZ * 0.68 + intentXZ * 0.32
			else
				fusedXZ = rawXZ * 0.86 + (mdDir * math.max(rawSpd, walkSpd * 0.94)) * 0.14
			end
		elseif mdMag > 0.1 and rawSpd <= 1.5 then
			fusedXZ = rawXZ * 0.45 + (mdDir * walkSpd * 0.65) * 0.55
		else
			fusedXZ = rawXZ
		end
	elseif mdMag > 0.1 then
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
	elseif rawSpd < 1.8 then
		fusedXZ = Vector3.zero
	else
		fusedXZ = rawXZ
	end

	pState.velXZ = Pred.clampVecXZ(fusedXZ, cap)
	if tracker.isAirborne then
		local predVy = math.clamp(pState.velY - workspace.Gravity * (dt or (1 / 60)), -260, 120)
		local clampedRawY = math.clamp(rawVel.Y, -260, 120)
		if justLaunchedJump then
			local jumpV = clampedRawY
			if jumpV < 18 and murdHum then
				jumpV = murdHum.UseJumpPower and murdHum.JumpPower or math.sqrt(2 * workspace.Gravity * murdHum.JumpHeight)
			end
			pState.velY = math.clamp(jumpV, 12, 120)
		elseif hasFreshMeasVy or hasNewVelSample then
			if hasFreshMeasVy and math.abs(measVy - clampedRawY) < 24 then
				pState.velY = math.clamp(clampedRawY * 0.60 + measVy * 0.40, -260, 120)
			else
				pState.velY = clampedRawY
			end
		else
			pState.velY = predVy
		end
	else
		pState.velY = math.clamp(rawVel.Y, -260, 120)
	end
end

function Pred.forecastParabolicXZ(pos, t)
	if tracker.isStopped then
		return Vector3.new(pos.X, 0, pos.Z)
	end
	local disp = Pred.clampVecXZ(tracker.parabolic.velXZ * t, tracker.walkCap * t)
	return Vector3.new(pos.X + disp.X, 0, pos.Z + disp.Z)
end

function Pred.updateStrafe(now, pos)
	local ring = tracker.strafe.ring
	table.insert(ring, { t = now, pos = pos })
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
			local wScale = math.clamp(tracker.avatar.widthScale or 1.0, 0.50, 1.15)
			local vThresh = 2.2 * wScale
			local vLatSeg = (lj - li) / segDt
			local s = (vLatSeg > vThresh) and 1 or ((vLatSeg < -vThresh) and -1 or 0)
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

	local wScale = math.clamp(tracker.avatar.widthScale or 1.0, 0.48, 1.15)
	local oscScore = math.clamp(reversals * 0.42 + ((reversals >= 1 and amp > (0.70 * wScale)) and 0.25 or 0), 0, 1)
	tracker.strafe.oscScore = oscScore

	local vLatNow = baseVelXZ.X * latDir.X + baseVelXZ.Z * latDir.Z
	local latDisp
	if reversals >= 1 and amp >= (0.55 * wScale) then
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
		local av = tracker.avatar
		local probePos = curPos + Vector3.new(0, math.clamp((av.torsoCheckOffset or 1.2) * 0.45, 0.25, 1.4), 0)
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
			local av = tracker.avatar
			local stand = tracker.standingOffset
			local topProbe = math.max(0.55, (av.headTopOffset or 2.4) + 0.35)
			local stepProbe = workspace:Raycast(Vector3.new(nextXZ.X, curPos.Y + topProbe, nextXZ.Z), Vector3.new(0, -(topProbe + stand + 3.5), 0), mParams)
			if stepProbe then
				local groundY = stepProbe.Position.Y + stand
				local dy = groundY - curPos.Y
				local maxStep = math.clamp(stand * 0.9, 1.3, 4.5)
				if dy >= -maxStep and dy <= maxStep then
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
		local av = tracker.avatar
		local probeOrigin = curPos + Vector3.new(0, math.clamp((av.torsoCheckOffset or 1.2) * 0.42, 0.25, 1.3), 0)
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
			local av = tracker.avatar
			local stand = tracker.standingOffset
			local topProbe = math.max(0.55, (av.headTopOffset or 2.4) + 0.35)
			local stepProbe = workspace:Raycast(Vector3.new(nextXZ.X, curPos.Y + topProbe, nextXZ.Z), Vector3.new(0, -(topProbe + stand + 3.2), 0), mParams)
			if stepProbe then
				local gY = stepProbe.Position.Y + stand
				local maxStep = math.clamp(stand * 0.9, 1.3, 4.5)
				if math.abs(gY - curPos.Y) <= maxStep then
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
	local w = tracker.imm.priorW
	w[1], w[2], w[3], w[4], w[5], w[6], w[7] = 0.20, 0.18, 0.14, 0.12, 0.14, 0.08, 0.14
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
	if tracker.isAirborne then
		w[1] = w[1] + 0.14
		w[2] = w[2] + 0.08
	end

	local sum = 0
	for i = 1, 7 do sum = sum + w[i] end
	for i = 1, 7 do w[i] = w[i] / sum end
	return w
end

function Pred.updateIMM(now, pos, shooterPos, mParams, isPacketStall)
	if Pred.getActiveMode() ~= "IMM" then
		return
	end

	local imm = tracker.imm
	local forecasts = imm.forecasts

	local evalEntry = nil
	while #forecasts > 0 and forecasts[1].evalAt <= now do
		evalEntry = table.remove(forecasts, 1)
	end

	if evalEntry and not isPacketStall and (now - evalEntry.evalAt) <= 0.18 then
		local speedH = tracker.parabolic.velXZ.Magnitude
		local wScale = math.clamp(tracker.avatar.widthScale or 1.0, 0.55, 1.15)
		local sigma = math.max(0.22, (0.24 + speedH * 0.024 + tracker.pingJitter * 1.4) * wScale)
		local inv2Var = 0.5 / (sigma * sigma)
		local stay = 0.78
		local switchBudget = 1 - stay
		local priorW = Pred.getAnglePriorWeights()
		local mu = imm.mu
		local timeRatio = math.clamp((now - evalEntry.t0) / evalEntry.h, 0.75, 1.65)
		local pos0 = evalEntry.pos0

		local sum = 0
		local bestIdx, bestVal = 1, -1
		local nextMu = imm.sharp
		for i = 1, 7 do
			local p = evalEntry.preds[i]
			local px = pos0.X + (p.X - pos0.X) * timeRatio
			local pz = pos0.Z + (p.Z - pos0.Z) * timeRatio
			local ex = pos.X - px
			local ez = pos.Z - pz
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
			t0 = now,
			h = h,
			pos0 = pos,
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
	local sharp = tracker.imm.sharp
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
		local prio = Pred.getDynamicPartPriority(murdChar)
		local fallbackPart = murdChar:FindFirstChild(prio[1] or "UpperTorso") or murdChar:FindFirstChild("UpperTorso") or murdChar:FindFirstChild("Torso") or murdHRP
		chosenPos = fallbackPart.Position + delta
		chosenPart = fallbackPart.Name
		chosenSource = fallbackPart
		foundLOS = false
		if #origins > 0 and isLineBlockedByInnocent(origins[1], chosenPos, true, false) then
			sawInnocent = true
		end
	end

	local jAdj = tracker.angle.jumpAdjustY
	if jAdj and jAdj > 0.01 then
		local yOff = (chosenPart == "Head") and math.min(0.22 * (tracker.avatar.heightScale or 1.0), jAdj * 0.35) or jAdj
		if chosenSource and chosenSource:IsA("BasePart") and tracker.avatar.sizeClass == "SMALL" then
			-- On small avatars keep aim safely inside the target part's vertical center
			local partTopY = chosenSource.Position.Y + delta.Y + (chosenSource.Size.Y * 0.24)
			yOff = math.max(0, math.min(yOff, partTopY - chosenPos.Y))
		end
		local headPart = murdChar:FindFirstChild("Head")
		if headPart and headPart:IsA("BasePart") then
			local maxAimY = headPart.Position.Y + delta.Y + (headPart.Size.Y * 0.26)
			yOff = math.max(0, math.min(yOff, maxAimY - chosenPos.Y))
		end
		if yOff > 0.01 then
			local adjPos = chosenPos + Vector3.new(0, yOff, 0)
			local origClear = #origins > 0
				and isClearFromOrigin(origins[1], adjPos, mParams)
				and not isLineBlockedByInnocent(origins[1], adjPos, true, false)
			if (foundLOS and origClear) or ((not foundLOS) and not (#origins > 0 and isLineBlockedByInnocent(origins[1], adjPos, true, false))) then
				chosenPos = adjPos
			end
		end
	end

	tracker.aimPos = chosenPos
	tracker.aimPart = chosenPart
	tracker.sourcePart = chosenSource
	tracker.hasLOS = foundLOS
	tracker.innocentBlocked = sawInnocent
	tracker.wallbangReady = (not foundLOS) and CONFIG.Wallbang and (not sawInnocent)
end

function Pred.clearTarget()
	if tracker.char then
		tracker.player = nil
		tracker.char = nil
		tracker.hrp = nil
		tracker.hum = nil
		tracker.predPos = nil
		tracker.aimPos = nil
		tracker.sourcePart = nil
		tracker.hasLOS = false
		tracker.innocentBlocked = false
		tracker.wallbangReady = false
		filterDirty = true
	end
	Pred.hideVisuals()
end

function Pred.update(dt)
	local murd = findMurderer()
	if not murd or not murd.Character or murd == localPlayer then
		Pred.clearTarget()
		return
	end

	local murdChar = murd.Character
	local murdHRP = (tracker.char == murdChar and tracker.hrp and tracker.hrp.Parent) and tracker.hrp or murdChar:FindFirstChild("HumanoidRootPart")
	local murdHum = (tracker.char == murdChar and tracker.hum and tracker.hum.Parent) and tracker.hum or murdChar:FindFirstChildOfClass("Humanoid")

	if not murdHRP or not murdHum or murdHum.Health <= 0 then
		tracker.hasLOS = false
		tracker.wallbangReady = false
		tracker.aimPos = nil
		tracker.predPos = nil
		Pred.hideVisuals()
		return
	end

	local now = os.clock()
	local pos = murdHRP.Position
	if tracker.char ~= murdChar or not tracker.lastPos or (pos - tracker.lastPos).Magnitude > 25 then
		Pred.resetTracker(murd, murdChar, murdHRP, murdHum, pos)
	end

	local safeDt = math.clamp((dt and dt > 0) and dt or (1 / 60), 1 / 240, 0.12)
	tracker.frameCount = tracker.frameCount + 1
	tracker.settledFrames = tracker.settledFrames + 1

	local rawVel = murdHRP.AssemblyLinearVelocity
	local rawVelXZ = Vector3.new(rawVel.X, 0, rawVel.Z)
	local snapMoved = false
	local snapDt = 0
	local prevSnapY = tracker.prevSnapPosY
	if not tracker.lastSnapshotPos or (pos - tracker.lastSnapshotPos).Magnitude > 1e-4 then
		if tracker.prevSnapTime and tracker.prevSnapTime > 0 then
			snapMoved = true
			snapDt = now - tracker.prevSnapTime
		end
		tracker.prevSnapPosY = pos.Y
		tracker.prevSnapTime = now
		tracker.lastSnapshotPos = pos
		tracker.lastSnapshotTime = now
	end
	local stallAge = now - tracker.lastSnapshotTime
	local isPacketStall = (stallAge > 0.022 and stallAge < 0.12 and (rawVelXZ.Magnitude > 2.5 or math.abs(rawVel.Y) > 5.0))

	local measuredSpd = rawVelXZ.Magnitude
	local humWalk = math.clamp(murdHum.WalkSpeed + 1.5, 16, CONFIG.PredMaxSpeed)
	tracker.walkCap = math.max(humWalk, math.min(measuredSpd + 1.0, CONFIG.PredMaxSpeed))

	if (not tracker.isAirborne or (tracker.avatar.lastScan or 0) == 0) and (now - (tracker.avatar.lastScan or 0)) >= 0.45 then
		Pred.computeAvatarProfile(murdChar, murdHRP, murdHum)
	end
	local av = tracker.avatar

	local mParams = getMapParams()
	local probeLen = math.max(14, (av.standOffset or 3.0) + 10)
	local floorProbe = workspace:Raycast(pos, Vector3.new(0, -probeLen, 0), mParams)
	local humState = murdHum:GetState()
	local isSeated = (humState == Enum.HumanoidStateType.Seated) or murdHum.Sit
	local isClimbingOrSwim = humState == Enum.HumanoidStateType.Climbing or humState == Enum.HumanoidStateType.Swimming
	local exactStand = av.standOffset or Pred.getExactStandingOffset(murdHRP, murdHum)
	local distAboveFloor = floorProbe and (pos.Y - floorProbe.Position.Y) or math.huge
	local airThresh = math.clamp(tracker.standingOffset * 0.18, 0.25, 0.95)
	local airSoftThresh = math.clamp(tracker.standingOffset * 0.12, 0.16, 0.55)

	local isAirborne = false
	if not isClimbingOrSwim and not isSeated then
		if humState == Enum.HumanoidStateType.Freefall
			or humState == Enum.HumanoidStateType.Jumping
			or (murdHum.Jump and rawVel.Y > 1.0)
			or rawVel.Y > 12.0
			or not floorProbe
			or distAboveFloor > (tracker.standingOffset + airThresh)
		then
			isAirborne = true
		elseif murdHum.FloorMaterial == Enum.Material.Air
			and (rawVel.Y < -2.2 or rawVel.Y > 4.0 or distAboveFloor > (tracker.standingOffset + airSoftThresh))
		then
			isAirborne = true
		end
	end

	local justLaunchedJump = (not tracker.wasAirborne) and isAirborne and (humState == Enum.HumanoidStateType.Jumping or (murdHum.Jump and rawVel.Y > 1.0) or rawVel.Y > 10.0)
	if isAirborne ~= tracker.wasAirborne then
		tracker.wasAirborne = isAirborne
		tracker.lastAirTransition = now
	end

	local hasNewVelSample = snapMoved or (math.abs(rawVel.Y - tracker.lastRawVelY) > 0.75)
	tracker.lastRawVelY = rawVel.Y

	local hasFreshMeasVy = false
	if snapMoved and snapDt >= 0.008 and snapDt <= 0.18 and prevSnapY ~= nil then
		local rawDispVy = (pos.Y - prevSnapY) / snapDt
		-- Average velocity over [t_prev, t_now] equals vy(now) + 0.5*g*dt, so subtract 0.5*g*dt to recover vy(now)
		local corrVy = isAirborne and (rawDispVy - 0.5 * workspace.Gravity * snapDt) or rawDispVy
		tracker.measVelY = math.clamp(corrVy, -260, 120)
		if not justLaunchedJump and (now - tracker.lastAirTransition) > math.max(snapDt, 0.035) then
			hasFreshMeasVy = true
		end
	end

	tracker.isAirborne = isAirborne
	tracker.isClimbingOrSwim = isClimbingOrSwim
	tracker.isStopped = isSeated or (
		(not isAirborne) and (not isClimbingOrSwim)
		and rawVelXZ.Magnitude < 1.15
		and murdHum.MoveDirection.Magnitude < 0.08
		and (pos - tracker.lastPos).Magnitude < 0.08
	)

	if not isAirborne and floorProbe and math.abs(rawVel.Y) < 2.0 then
		local measuredOffset = pos.Y - floorProbe.Position.Y
		local minValid = math.max(0.45, exactStand * 0.65)
		local maxValid = math.max(9.0, exactStand * 1.35 + 1.5)
		if measuredOffset >= minValid and measuredOffset <= maxValid then
			tracker.standingOffset = tracker.standingOffset * 0.72 + measuredOffset * 0.28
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
	local shooterPos = peekShooterPosOverride or (myHRP and myHRP.Position or nil)

	Pred.updateKalman(pos, rawVelXZ, rawVel.Y, safeDt, isPacketStall, murdHum, tracker.measVelY, hasFreshMeasVy, hasNewVelSample, justLaunchedJump)
	Pred.updateParabolic(murdHum, rawVel, safeDt, isPacketStall, tracker.measVelY, hasFreshMeasVy, hasNewVelSample, justLaunchedJump)
	Pred.updateStrafe(now, pos)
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
	if not peekShooterPosOverride then
		local doFullSweep = hasGunNow and CONFIG.AutoShoot and ((tracker.frameCount % 4) == 0)
		Pred.solveFinalAim(0, doFullSweep, false)
	end

	local shouldShow = CONFIG.ShowPredictionDot and (not CONFIG.ShowPredOnlyWithGun or hasGunNow)
	if shouldShow then
		Pred.ensureVisuals()
		if predVisuals.dot and predVisuals.origin and tracker.aimPos and tracker.sourcePart and tracker.sourcePart.Parent then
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
			local sizeTag = (tracker.avatar.sizeClass ~= "NORM") and ("[" .. tracker.avatar.sizeClass .. "]") or ""
			local angleTag = CONFIG.PredAngleSmart and (" [" .. tracker.angle.tag .. "]") or ""
			local stateTag = tracker.hasLOS and "" or (tracker.innocentBlocked and " [INN]" or (tracker.wallbangReady and " [WB]" or " [COV]"))
			local nextText = string.format("◎ [%s]%s%s %s · %dms%s", modeTag, sizeTag, angleTag, tracker.aimPart, math.round(tracker.effectiveLead * 1000), stateTag)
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
-- 4. ZERO-LAG PERSISTENT ESP CACHE (HIGHLIGHT + ROLE TAG)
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
		hum = char:FindFirstChildOfClass("Humanoid"),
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
				local hum = (cached.hum and cached.hum.Parent == char) and cached.hum or char:FindFirstChildOfClass("Humanoid")
				cached.hum = hum
				if not hum or hum.Health <= 0 then
					if cached.hl.Enabled then cached.hl.Enabled = false end
					if cached.bbg.Enabled then cached.bbg.Enabled = false end
				else
					if not cached.hl.Enabled then cached.hl.Enabled = true end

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
					elseif newRole ~= "INNOCENT" and not cached.bbg.Enabled then
						cached.bbg.Enabled = true
					end

					if newRole ~= "INNOCENT" then
						local nextText
						if newRole == "MURDERER" then
							local armedTag = char:FindFirstChild("Knife") and " [KNIFE]" or ""
							local losTag = ""
							if iHaveGun and tracker.player == p then
								losTag = tracker.hasLOS and " [CLEAR]"
									or (tracker.innocentBlocked and " [INNOCENT]" or (tracker.wallbangReady and " [WALLBANG]" or " [COVER]"))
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

	for cachedChar in pairs(espCache) do
		if not cachedChar.Parent then
			removePlayerESP(cachedChar)
		end
	end
end

local function applyPlayerData(data)
	playerData = data or {}
	local foundSheriff = nil
	for pName, info in pairs(playerData) do
		if type(info) == "table" and info.Role == "Sheriff" then
			foundSheriff = pName
			break
		end
	end
	roundSheriffName = foundSheriff
	filterDirty = true
	rolesDirty = true
end

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	local gp = remotes and remotes:WaitForChild("Gameplay", 10)
	if not gp or not scriptActive then return end

	local pdc = gp:WaitForChild("PlayerDataChanged", 10)
	if pdc and scriptActive then
		table.insert(connections, pdc.OnClientEvent:Connect(applyPlayerData))
	end

	local getPd = gp:FindFirstChild("GetPlayerData")
	if getPd and getPd:IsA("RemoteFunction") and scriptActive then
		local okPd, data = pcall(function()
			return getPd:InvokeServer()
		end)
		if okPd and type(data) == "table" and scriptActive then
			applyPlayerData(data)
		end
	end
end)

local function addPlayerConn(p, conn)
	if not playerConns[p] then
		playerConns[p] = {}
	end
	table.insert(playerConns[p], conn)
	return conn
end

local function clearPlayerCharConns(p)
	local list = playerCharConns[p]
	if list then
		for i = #list, 1, -1 do
			list[i]:Disconnect()
			list[i] = nil
		end
	end
end

local function clearPlayerConns(p)
	clearPlayerCharConns(p)
	playerCharConns[p] = nil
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

local function hookPlayerCharacter(p, char)
	clearPlayerCharConns(p)
	filterDirty = true
	local cList = playerCharConns[p]
	if cList and char then
		table.insert(cList, char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then
				rolesDirty = true
			end
		end))
		table.insert(cList, char.ChildRemoved:Connect(function(c)
			if c:IsA("Tool") then
				rolesDirty = true
			end
		end))
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(cList, hum.Died:Connect(function()
				filterDirty = true
				rolesDirty = true
			end))
		else
			table.insert(cList, char.ChildAdded:Connect(function(c)
				if c:IsA("Humanoid") then
					table.insert(cList, c.Died:Connect(function()
						filterDirty = true
						rolesDirty = true
					end))
				end
			end))
		end
	end
end

local function hookPlayer(p)
	clearPlayerConns(p)
	playerCharConns[p] = {}
	if p.Character then
		hookPlayerCharacter(p, p.Character)
	end
	addPlayerConn(p, p.CharacterAdded:Connect(function(char)
		hookPlayerCharacter(p, char)
		task.wait(0.2)
		if scriptActive and p.Parent then
			filterDirty = true
			rolesDirty = true
		end
	end))
	addPlayerConn(p, p.CharacterRemoving:Connect(function(char)
		clearPlayerCharConns(p)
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
-- 5. ZERO-FREEZE FPS BOOSTER + TRAP & GUN DROP ROUTER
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
-- 6. DROPPED GUN AURA + BILLBOARD TEXT + LOOP-TELEPORT GRABBER
-- ============================================================================
local auraConn = nil
local lastPullAt = 0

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
			pcall(function()
				firetouchinterest(hrp, touchPart, 0)
				firetouchinterest(hrp, touchPart, 1)
			end)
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
	lastPullAt = 0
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

		if isMurdererPlayer(localPlayer) then
			gunGrabActive = false
			return
		end

		local now = os.clock()
		if gunGrabActive then
			if (now - lastPullAt) >= 0.05 then
				lastPullAt = now
				pullGunDropToPlayer(activeGunDrop, hrp)
			end
			return
		end

		local flatDist = (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(currentGunPos.X, currentGunPos.Z)).Magnitude
		local vertDist = math.abs(hrp.Position.Y - currentGunPos.Y)

		if flatDist <= CONFIG.GunAuraRadius and vertDist <= 8 and (now - lastPullAt) >= 0.08 then
			local toGunVector = currentGunPos - hrp.Position
			local obstruction = workspace:Raycast(hrp.Position, toGunVector, getMapParams())
			if not obstruction or (obstruction.Position - currentGunPos).Magnitude <= 1.25 then
				lastPullAt = now
				pullGunDropToPlayer(activeGunDrop, hrp)
			end
		end
	end)
end

local function toggleGunGrabLoop()
	if isMurdererPlayer(localPlayer) then
		gunGrabActive = false
		notify("Gun Grab", "Murderer cannot pick up the gun!")
		return
	end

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
		task.defer(function()
			if scriptActive and desc.Parent then
				applyTrapESP(desc)
			end
		end)
		return
	end

	if desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Smoke") or desc:IsA("Fire") or desc:IsA("Sparkles") then
		if CONFIG.FPSBooster and not isArethusaObj(desc) then
			desc.Enabled = false
		end
		return
	end

	if desc.Parent and desc.Parent.Name == "GunDrop" and not activeGunDrop then
		setupGunAura(desc.Parent)
	end
end))

table.insert(connections, workspace.DescendantRemoving:Connect(function(desc)
	if desc == activeGunDrop then
		cleanupGunAura()
	end
end))

applyFPSBooster()
task.spawn(function()
	local descendants = workspace:GetDescendants()
	for i, desc in ipairs(descendants) do
		if not scriptActive then break end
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
-- 7. DETAILED SHOT TRACER, REMOTE RESOLVER & COLLINEAR UNMISSABLE SYNC
-- ============================================================================
local isShooting = false
local lastFailedAutoPeek = 0

local function ensureShotAnchor()
	if shotAdornmentAnchor and shotAdornmentAnchor.Parent == workspace then
		return shotAdornmentAnchor
	end
	local anchor = Instance.new("Part")
	anchor.Name = "ArethusaTracerAnchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.identity
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Parent = workspace
	shotAdornmentAnchor = anchor
	filterDirty = true
	return anchor
end

local function spawnShotLine(startPos, endPos, isWallbang)
	if not CONFIG.ShowShotLine then return end
	local delta = endPos - startPos
	local dist = delta.Magnitude
	if dist < 0.25 then return end

	local col = isWallbang and CONFIG.ShotWallbangColor or CONFIG.ShotLineColor
	local dir = delta / dist
	local mid = startPos + delta * 0.5
	local lookCF = CFrame.lookAt(mid, endPos)
	local dur = CONFIG.ShotLineDuration
	local adornee = (shotAdornmentParent and ensureShotAnchor()) or workspace:FindFirstChildOfClass("Terrain")

	if adornee and shotAdornmentParent then
		local r = CONFIG.ShotLineRadius
		local fadeOut = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local flashOut = TweenInfo.new(dur * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local ringOut = TweenInfo.new(dur * 0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local activeVisuals = {}

		local function reg(obj)
			table.insert(activeVisuals, obj)
			return obj
		end

		if CONFIG.ShotLineDetailed then
			-- 1. Wide soft outer glow sleeve
			local outerGlow = reg(Instance.new("CylinderHandleAdornment"))
			outerGlow.Name = "ArethusaShotGlow"
			outerGlow.Adornee = adornee
			outerGlow.CFrame = lookCF
			outerGlow.Height = dist
			outerGlow.Radius = r * 2.5
			outerGlow.Color3 = col
			outerGlow.Transparency = 0.72
			outerGlow.AlwaysOnTop = true
			outerGlow.ZIndex = 1
			outerGlow.Parent = shotAdornmentParent
			TweenService:Create(outerGlow, fadeOut, { Transparency = 1, Radius = r * 0.35 }):Play()
		end

		-- 2. Main colored beam
		local beamCyl = reg(Instance.new("CylinderHandleAdornment"))
		beamCyl.Name = "ArethusaShotLine"
		beamCyl.Adornee = adornee
		beamCyl.CFrame = lookCF
		beamCyl.Height = dist
		beamCyl.Radius = r
		beamCyl.Color3 = col
		beamCyl.Transparency = 0.08
		beamCyl.AlwaysOnTop = true
		beamCyl.ZIndex = 2
		beamCyl.Parent = shotAdornmentParent
		TweenService:Create(beamCyl, fadeOut, { Transparency = 1, Radius = 0.005 }):Play()

		-- 3. Hot white inner core
		local coreCyl = reg(Instance.new("CylinderHandleAdornment"))
		coreCyl.Name = "ArethusaShotCore"
		coreCyl.Adornee = adornee
		coreCyl.CFrame = lookCF
		coreCyl.Height = dist
		coreCyl.Radius = r * 0.42
		coreCyl.Color3 = Color3.new(1, 1, 1)
		coreCyl.Transparency = 0
		coreCyl.AlwaysOnTop = true
		coreCyl.ZIndex = 3
		coreCyl.Parent = shotAdornmentParent
		TweenService:Create(coreCyl, fadeOut, { Transparency = 1, Radius = 0.002 }):Play()

		if CONFIG.ShotLineDetailed then
			-- 4. High-velocity traveling projectile bolt along the tracer
			local segLen = math.min(5.5, dist * 0.32)
			local travelDist = math.max(0.1, dist - segLen)
			local boltStart = startPos + dir * (segLen * 0.5)
			local boltEnd = startPos + dir * (travelDist + segLen * 0.5)
			local boltCyl = reg(Instance.new("CylinderHandleAdornment"))
			boltCyl.Name = "ArethusaShotBolt"
			boltCyl.Adornee = adornee
			boltCyl.CFrame = CFrame.lookAt(boltStart, endPos)
			boltCyl.Height = segLen
			boltCyl.Radius = r * 1.45
			boltCyl.Color3 = Color3.new(1, 1, 1)
			boltCyl.Transparency = 0
			boltCyl.AlwaysOnTop = true
			boltCyl.ZIndex = 4
			boltCyl.Parent = shotAdornmentParent
			local boltDur = math.clamp(dist / 260, 0.09, math.min(0.24, dur * 0.42))
			TweenService:Create(boltCyl, TweenInfo.new(boltDur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(boltEnd, endPos + dir),
				Transparency = 1,
				Radius = r * 0.2,
			}):Play()

			-- 5. Muzzle flash + expanding muzzle ring
			local muzzleFlash = reg(Instance.new("SphereHandleAdornment"))
			muzzleFlash.Name = "ArethusaShotMuzzle"
			muzzleFlash.Adornee = adornee
			muzzleFlash.CFrame = CFrame.new(startPos)
			muzzleFlash.Radius = 0.20
			muzzleFlash.Color3 = Color3.new(1, 1, 1)
			muzzleFlash.Transparency = 0.05
			muzzleFlash.AlwaysOnTop = true
			muzzleFlash.ZIndex = 4
			muzzleFlash.Parent = shotAdornmentParent
			TweenService:Create(muzzleFlash, flashOut, { Transparency = 1, Radius = 0.02 }):Play()

			local muzzleRing = reg(Instance.new("CylinderHandleAdornment"))
			muzzleRing.Name = "ArethusaShotMuzzleRing"
			muzzleRing.Adornee = adornee
			muzzleRing.CFrame = CFrame.lookAt(startPos, endPos)
			muzzleRing.Height = 0.08
			muzzleRing.Radius = 0.14
			muzzleRing.InnerRadius = 0.08
			muzzleRing.Color3 = col
			muzzleRing.Transparency = 0.12
			muzzleRing.AlwaysOnTop = true
			muzzleRing.ZIndex = 3
			muzzleRing.Parent = shotAdornmentParent
			TweenService:Create(muzzleRing, ringOut, { Transparency = 1, Radius = 0.52, InnerRadius = 0.46 }):Play()

			-- 6. Expanding impact shockwave ring
			local impactRing = reg(Instance.new("CylinderHandleAdornment"))
			impactRing.Name = "ArethusaShotImpactRing"
			impactRing.Adornee = adornee
			impactRing.CFrame = CFrame.lookAt(endPos, endPos + dir)
			impactRing.Height = 0.09
			impactRing.Radius = 0.20
			impactRing.InnerRadius = 0.12
			impactRing.Color3 = col
			impactRing.Transparency = 0.08
			impactRing.AlwaysOnTop = true
			impactRing.ZIndex = 4
			impactRing.Parent = shotAdornmentParent
			TweenService:Create(impactRing, ringOut, { Transparency = 1, Radius = 0.95, InnerRadius = 0.86 }):Play()

			-- 7. Wallbang entry & exit breach rings on map geometry
			if isWallbang then
				local mParams = getMapParams()
				local entryHit = workspace:Raycast(startPos, delta, mParams)
				if entryHit then
					local entryRing = reg(Instance.new("CylinderHandleAdornment"))
					entryRing.Name = "ArethusaShotWallEntry"
					entryRing.Adornee = adornee
					entryRing.CFrame = CFrame.lookAt(entryHit.Position, entryHit.Position + entryHit.Normal)
					entryRing.Height = 0.07
					entryRing.Radius = 0.18
					entryRing.InnerRadius = 0.11
					entryRing.Color3 = col
					entryRing.Transparency = 0.05
					entryRing.AlwaysOnTop = true
					entryRing.ZIndex = 4
					entryRing.Parent = shotAdornmentParent
					TweenService:Create(entryRing, fadeOut, { Transparency = 1, Radius = 0.72, InnerRadius = 0.65 }):Play()

					local exitHit = workspace:Raycast(endPos, -delta, mParams)
					if exitHit and (exitHit.Position - entryHit.Position).Magnitude > 0.35 then
						local exitRing = reg(Instance.new("CylinderHandleAdornment"))
						exitRing.Name = "ArethusaShotWallExit"
						exitRing.Adornee = adornee
						exitRing.CFrame = CFrame.lookAt(exitHit.Position, exitHit.Position + exitHit.Normal)
						exitRing.Height = 0.07
						exitRing.Radius = 0.18
						exitRing.InnerRadius = 0.11
						exitRing.Color3 = Color3.new(1, 1, 1)
						exitRing.Transparency = 0.05
						exitRing.AlwaysOnTop = true
						exitRing.ZIndex = 4
						exitRing.Parent = shotAdornmentParent
						TweenService:Create(exitRing, fadeOut, { Transparency = 1, Radius = 0.72, InnerRadius = 0.65 }):Play()
					end
				end
			end
		end

		-- 8. Impact core flash sphere
		local impactSphere = reg(Instance.new("SphereHandleAdornment"))
		impactSphere.Name = "ArethusaShotImpact"
		impactSphere.Adornee = adornee
		impactSphere.CFrame = CFrame.new(endPos)
		impactSphere.Radius = CONFIG.ShotLineDetailed and 0.36 or 0.30
		impactSphere.Color3 = CONFIG.ShotLineDetailed and Color3.new(1, 1, 1) or col
		impactSphere.Transparency = 0.05
		impactSphere.AlwaysOnTop = true
		impactSphere.ZIndex = 4
		impactSphere.Parent = shotAdornmentParent
		TweenService:Create(impactSphere, fadeOut, { Transparency = 1, Radius = 0.02 }):Play()

		task.delay(dur + 0.05, function()
			for _, obj in ipairs(activeVisuals) do
				if obj and obj.Parent then
					obj:Destroy()
				end
			end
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

local function findWallExitOrigin(originPos, targetPos, _lParams)
	local backVec = originPos - targetPos
	local dist = backVec.Magnitude
	if dist < 1.5 then
		if isLineBlockedByInnocent(originPos, targetPos, false, true) then
			return nil
		end
		return originPos
	end
	local dirToOrigin = backVec / dist
	local exitHit = workspace:Raycast(targetPos, backVec, getMapParams())
	if exitHit then
		local gap = (exitHit.Position - targetPos).Magnitude
		local candidate = (gap > 2.2) and (exitHit.Position - dirToOrigin * 0.85) or (targetPos + dirToOrigin * math.min(1.5, gap * 0.5))
		if not isLineBlockedByInnocent(candidate, targetPos, false, true) then
			return candidate
		end
		return nil
	end
	local fb = targetPos + dirToOrigin * 1.5
	if isLineBlockedByInnocent(fb, targetPos, false, true) then
		return nil
	end
	return fb
end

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

local function hasOpenClearance(pos, mParams, localStand, localHeadTop, localRad)
	local hPad = math.max(1.6, (localRad or 1.0) + 0.65)
	local upPad = math.max(1.2, (localHeadTop or 2.4) + 0.25)
	local downPad = math.max(0.7, (localStand or 3.0) * 0.72)
	for _, d in ipairs({
		Vector3.new(hPad, 0, 0),
		Vector3.new(-hPad, 0, 0),
		Vector3.new(0, 0, hPad),
		Vector3.new(0, 0, -hPad),
		Vector3.new(0, upPad, 0),
		Vector3.new(0, -downPad, 0),
	}) do
		if workspace:Raycast(pos, d, mParams) ~= nil then
			return false
		end
	end
	local topSpan = upPad + 1.2
	return workspace:Raycast(pos + Vector3.new(0, topSpan, 0), Vector3.new(0, -(topSpan + 0.4), 0), mParams) == nil
end

local function isValidPeekCandidate(cand, targetPos, mParams, lParams, localStand, localHeadTop, localRad)
	local floorCheck = workspace:Raycast(cand, Vector3.new(0, -40, 0), mParams)
	if not floorCheck then
		return false
	end
	return hasOpenClearance(cand, mParams, localStand, localHeadTop, localRad)
		and isClearFromOrigin(cand, targetPos, lParams)
		and isClearFromOrigin(targetPos, cand, mParams)
		and not isLineBlockedByInnocent(cand, targetPos, false, true)
end

local function safeLookAtFlat(cand, targetPos, fallbackCF)
	local flatTarget = Vector3.new(targetPos.X, cand.Y, targetPos.Z)
	local delta = flatTarget - cand
	if (delta.X * delta.X + delta.Z * delta.Z) > 0.01 then
		return CFrame.lookAt(cand, flatTarget)
	end
	if (targetPos - cand).Magnitude > 0.1 then
		local dir = (targetPos - cand).Unit
		if math.abs(dir.Y) < 0.99 then
			return CFrame.lookAt(cand, targetPos)
		end
	end
	return fallbackCF and (fallbackCF.Rotation + cand) or CFrame.new(cand)
end

local function findCollinearPeekCFrame(myHRP, murdLook, targetPos, velXZ, mParams, lParams, allowLocalStep, allowRingPeek)
	local myPos = myHRP.Position
	local localStand, localHeadTop, localRad = Pred.getLocalClearance()
	local targetFloorHit = workspace:Raycast(targetPos + Vector3.new(0, 1.0, 0), VEC_DOWN_25, mParams)
	local minStandY = targetFloorHit and (targetFloorHit.Position.Y + localStand + 0.15) or (targetPos.Y + 0.2)

	local velDir, velSpd = Pred.safeUnitXZ(velXZ or Vector3.zero)
	if velSpd > 1.2 and (allowLocalStep or allowRingPeek) then
		local baseD = CONFIG.UnmissableSyncDist
		local yCandidates = { math.max(targetPos.Y + 0.2, minStandY), math.max(targetPos.Y + 2.5, minStandY + 2.2) }
		for _, dist in ipairs({ baseD, baseD + 3.0, math.max(7.5, baseD - 2.0) }) do
			for _, sign in ipairs({ -1, 1 }) do
				for _, candY in ipairs(yCandidates) do
					local cand = Vector3.new(
						targetPos.X + velDir.X * (sign * dist),
						candY,
						targetPos.Z + velDir.Z * (sign * dist)
					)
					if isValidPeekCandidate(cand, targetPos, mParams, lParams, localStand, localHeadTop, localRad) then
						return safeLookAtFlat(cand, targetPos, myHRP.CFrame)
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
			if (cand - targetPos).Magnitude >= 4.5
				and isClearFromOrigin(myPos, cand, mParams)
				and hasOpenClearance(cand, mParams, localStand, localHeadTop, localRad)
				and isClearFromOrigin(cand, targetPos, lParams)
				and not isLineBlockedByInnocent(cand, targetPos, false, true)
			then
				return safeLookAtFlat(cand, targetPos, myHRP.CFrame)
			end
		end
	end

	if not allowRingPeek then
		return nil
	end

	local murdLookFlat = Pred.safeUnitXZ(murdLook or Vector3.new(0, 0, -1))
	local backCand = nil
	local fallbackCand = nil
	local ringY = {
		math.max(targetPos.Y + 0.3, minStandY),
		math.max(targetPos.Y + 3.2, minStandY + 2.8),
		math.max(targetPos.Y + 6.5, minStandY + 5.8),
	}

	for _, radius in ipairs({ CONFIG.UnmissableSyncDist, CONFIG.WallbangStandOffMin, 15, CONFIG.WallbangStandOffMax }) do
		for _, candY in ipairs(ringY) do
			for step = 0, 11 do
				local ang = (step / 12) * (math.pi * 2)
				local cosA, sinA = math.cos(ang), math.sin(ang)
				local cand = Vector3.new(
					targetPos.X + cosA * radius,
					candY,
					targetPos.Z + sinA * radius
				)
				if isValidPeekCandidate(cand, targetPos, mParams, lParams, localStand, localHeadTop, localRad) then
					local cf = safeLookAtFlat(cand, targetPos, myHRP.CFrame)
					local dirFromMurd = Vector3.new(cosA, 0, sinA)
					if murdLookFlat.Magnitude < 0.5 or dirFromMurd:Dot(murdLookFlat) <= -0.15 then
						backCand = cf
						break
					elseif not fallbackCand then
						fallbackCand = cf
					end
				end
			end
			if backCand then break end
		end
		if backCand then break end
	end

	return backCand or fallbackCand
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

		if not char.Parent or not myHRP.Parent or myHum.Health <= 0 or not isMurdererPlayer(murd) or hasSpawnShield(murd) then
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
		refreshWorldFilters()
		Pred.solveFinalAim(0, true, true)

		local murdChar = murd.Character
		local murdHRP = murdChar and (murdChar:FindFirstChild("HumanoidRootPart") or murdChar:FindFirstChild("UpperTorso"))
		if not murdHRP then return end

		local targetPos = tracker.aimPos or murdHRP.Position
		local origins = getShooterOriginsFast(true)
		local originPos = origins[1] or myHRP.Position
		local gunHandle = gun:FindFirstChild("Handle")
		local muzzlePos = (gunHandle and gunHandle.Position) or myHRP.Position
		local reloadSec = getGunReloadTime(gun) + ((tracker.smoothPing > 0.18) and 0.06 or 0)
		local didWallbang = false

		if remoteKind == "Shoot" then
			local fireOrigin = originPos
			local velDir, velSpd = Pred.safeUnitXZ(tracker.parabolic.velXZ)
			if CONFIG.UnmissableSync and velSpd > 1.2 and (tracker.hasLOS or CONFIG.Wallbang) then
				local candOrigin = targetPos - velDir * 4.5
				if isClearFromOrigin(candOrigin, targetPos, getLosParams()) and isClearFromOrigin(targetPos, candOrigin, getMapParams()) and not isLineBlockedByInnocent(candOrigin, targetPos, false, true) then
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

			if not fireOrigin or isLineBlockedByInnocent(fireOrigin, targetPos, fireOrigin == originPos, true) then
				lastFailedAutoPeek = os.clock()
				if not silentNoNotify then
					notify("Shoot", "Innocent in line of fire — held shot!")
				end
				return
			end

			cooldownTotal = reloadSec
			cooldownEnd = os.clock() + reloadSec
			fireGunRemoteAsync("Shoot", gunRemote, fireOrigin, targetPos)
			spawnShotLine(muzzlePos, targetPos, didWallbang)
			if not silentNoNotify then
				local modeTag = didWallbang and " [WALLBANG]" or ""
				notify("Shoot", string.format("Fired at %s (%s · %dms)%s", murd.DisplayName, tracker.aimPart, math.round(tracker.effectiveLead * 1000), modeTag))
			end
		elseif remoteKind == "CreateBeam" then
			local murdDist = (targetPos - originPos).Magnitude
			local murdSpd = tracker.parabolic.velXZ.Magnitude
			local needsWallbang = (not tracker.hasLOS) and CONFIG.Wallbang
			local needsUnmissable = CONFIG.UnmissableSync and tracker.hasLOS and (murdDist > 11.5 or murdSpd > 4.0 or tracker.isAirborne or tracker.angle.shooterAirborne)

			local peekCF = nil
			if tracker.innocentBlocked and (CONFIG.WallbangBlinkPeek or CONFIG.UnmissableSync) then
				local mapBlocked = not isClearFromOrigin(originPos, targetPos, getMapParams())
				if mapBlocked and (not CONFIG.Wallbang or (silentNoNotify and not CONFIG.WallbangAutoShoot)) then
					lastFailedAutoPeek = os.clock()
					return
				end
				-- Reposition around blocking innocent (allow ring peek only if Wallbang or open UnmissableSync)
				local allowRing = (not mapBlocked and CONFIG.UnmissableSync) or (CONFIG.Wallbang and CONFIG.WallbangBlinkPeek)
				peekCF = findCollinearPeekCFrame(
					myHRP,
					murdHRP.CFrame.LookVector,
					targetPos,
					tracker.parabolic.velXZ,
					getMapParams(),
					getLosParams(),
					true,
					allowRing
				)
				if not peekCF then
					lastFailedAutoPeek = os.clock()
					if not silentNoNotify then
						notify("Shoot", "Innocent blocking shot — no safe angle!")
					end
					return
				end
			elseif (needsWallbang and CONFIG.WallbangBlinkPeek) or needsUnmissable then
				local allowRing = (needsWallbang and CONFIG.WallbangBlinkPeek) or ((not needsWallbang) and needsUnmissable)
				peekCF = findCollinearPeekCFrame(
					myHRP,
					murdHRP.CFrame.LookVector,
					targetPos,
					tracker.parabolic.velXZ,
					getMapParams(),
					getLosParams(),
					not needsWallbang,
					allowRing
				)
				if not peekCF and needsWallbang then
					lastFailedAutoPeek = os.clock()
					if not silentNoNotify then
						notify("Shoot", "No clear wallbang peek angle!")
					end
					return
				end
			elseif needsWallbang and not CONFIG.WallbangBlinkPeek then
				if silentNoNotify then
					lastFailedAutoPeek = os.clock()
					return
				end
			end

			local shotVisualTarget = targetPos
			local didFire = false

			if peekCF then
				didWallbang = needsWallbang
				local savedCF = myHRP.CFrame
				local savedVel = myHRP.AssemblyLinearVelocity
				local savedAutoRotate = myHum.AutoRotate
				myHum.AutoRotate = false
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
				task.delay(0.50, function()
					holding = false
				end)

				local baseSync = needsWallbang and CONFIG.WallbangPeekWait or CONFIG.UnmissableSyncWait
				local peekSync = math.clamp(math.max(baseSync, tracker.smoothPing * 0.35 + 0.045) + tracker.pingJitter * 0.35, 0.065, 0.175)
				peekShooterPosOverride = savedCF.Position
				local okPeek, peekErr = pcall(function()
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.CFrame = peekCF
					task.wait(peekSync)

					if not myHRP.Parent or myHum.Health <= 0 or not isMurdererPlayer(murd) or hasSpawnShield(murd) then return end
					local actualHandle = gun and gun:FindFirstChild("Handle")
					local _, lHeadTop, lRad = Pred.getLocalClearance()
					local estHandlePos = (actualHandle and actualHandle.Position) or (peekCF * CFrame.new(1.25 * lRad, 0.45 * math.clamp(lHeadTop / 2.4, 0.35, 2.2), -0.6 * lRad)).Position
					Pred.solveFinalAim(0, true, true, { estHandlePos, peekCF.Position })
					local freshTarget = tracker.aimPos or targetPos
					local innocentFree = not isLineBlockedByInnocent(estHandlePos, freshTarget, true, true)
					if tracker.hasLOS and innocentFree then
						shotVisualTarget = freshTarget
						cooldownTotal = reloadSec
						cooldownEnd = os.clock() + reloadSec
						didFire = true
						fireGunRemoteAsync("CreateBeam", gunRemote, estHandlePos, freshTarget)
						RunService.Heartbeat:Wait()
						RunService.Heartbeat:Wait()
					else
						lastFailedAutoPeek = os.clock()
						if not silentNoNotify and not innocentFree then
							notify("Shoot", "Innocent stepped into peek line — held shot!")
						end
					end
				end)

				peekShooterPosOverride = nil
				holding = false
				holdConn:Disconnect()
				if myHum and myHum.Parent then
					myHum.AutoRotate = savedAutoRotate
				end
				if myHRP and myHRP.Parent then
					myHRP.AssemblyLinearVelocity = savedVel
					myHRP.AssemblyAngularVelocity = Vector3.zero
					myHRP.CFrame = savedCF
				end
				if not okPeek then
					error(peekErr)
				end
			else
				local innocentFree = not tracker.innocentBlocked and not isLineBlockedByInnocent(muzzlePos, targetPos, true, not tracker.hasLOS)
				if not innocentFree then
					lastFailedAutoPeek = os.clock()
					if not silentNoNotify then
						notify("Shoot", "Innocent in line of fire — held shot!")
					end
				elseif tracker.hasLOS or (not silentNoNotify and CONFIG.Wallbang) then
					cooldownTotal = reloadSec
					cooldownEnd = os.clock() + reloadSec
					didFire = true
					fireGunRemoteAsync("CreateBeam", gunRemote, originPos, targetPos)
				elseif not silentNoNotify and not tracker.hasLOS then
					notify("Shoot", "Target behind cover (Wallbang OFF)!")
				end
			end

			if didFire then
				spawnShotLine(muzzlePos, shotVisualTarget, didWallbang)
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
-- 8. ON-SCREEN BUTTONS (CROSSHAIR SHOOT + REVOLVER GUN-GRAB + STATUS STRIP)
-- ============================================================================
local screenGui, shootBtn, revolverBtn, cooldownBarBg, cooldownBarFill
local setCrosshairTransparency, setRevolverVisual, applyState, refreshStatusPills

do
	local D = CONFIG.DefaultSize
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 10)
	local syncStripLayout = nil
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
		attachedParent = pg
	end

	local adornFolder = Instance.new("Folder")
	adornFolder.Name = "ArethusaAdornments"
	local adornAttached = false
	for _, root in ipairs({ attachedParent, playerGui }) do
		if root then
			local old = root:FindFirstChild("ArethusaAdornments")
			if old then pcall(function() old:Destroy() end) end
			if pcall(function() adornFolder.Parent = root end) and adornFolder.Parent == root then
				adornAttached = true
				break
			end
		end
	end
	if not adornAttached then
		adornFolder.Parent = screenGui
	end
	shotAdornmentParent = adornFolder
	ensureShotAnchor()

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

	local crossOuterRing = Instance.new("Frame")
	crossOuterRing.Name = "CrossOuterRing"
	crossOuterRing.AnchorPoint = Vector2.new(0.5, 0.5)
	crossOuterRing.Position = UDim2.fromScale(0.5, 0.5)
	crossOuterRing.BackgroundTransparency = 1
	crossOuterRing.ZIndex = 4
	crossOuterRing.Parent = crosshairRoot

	local crossOuterCorner = Instance.new("UICorner")
	crossOuterCorner.CornerRadius = UDim.new(1, 0)
	crossOuterCorner.Parent = crossOuterRing

	local crossOuterStroke = Instance.new("UIStroke")
	crossOuterStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	crossOuterStroke.Color = CONFIG.CrosshairColor
	crossOuterStroke.Transparency = math.min(1, CONFIG.CrosshairTransparency + 0.14)
	crossOuterStroke.Parent = crossOuterRing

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

	local function makeCrossBar(name, anchor, pos, radius, rot)
		local bar = Instance.new("Frame")
		bar.Name = name
		bar.AnchorPoint = anchor
		bar.Position = pos
		bar.Rotation = rot or 0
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
	local crossDiagTL = makeCrossBar("DiagTL", Vector2.new(0.5, 0.5), UDim2.fromScale(0.27, 0.27), 0.5, 45)
	local crossDiagTR = makeCrossBar("DiagTR", Vector2.new(0.5, 0.5), UDim2.fromScale(0.73, 0.27), 0.5, -45)
	local crossDiagBL = makeCrossBar("DiagBL", Vector2.new(0.5, 0.5), UDim2.fromScale(0.27, 0.73), 0.5, -45)
	local crossDiagBR = makeCrossBar("DiagBR", Vector2.new(0.5, 0.5), UDim2.fromScale(0.73, 0.73), 0.5, 45)
	local crossDot = makeCrossBar("CenterDot", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 1)

	local crossFillParts = { crossTop, crossBottom, crossLeft, crossRight, crossDot }
	local crossDiagParts = { crossDiagTL, crossDiagTR, crossDiagBL, crossDiagBR }
	local lastCrossTrans = CONFIG.CrosshairTransparency

	setCrosshairTransparency = function(t)
		if lastCrossTrans == t then return end
		lastCrossTrans = t
		crossRingStroke.Transparency = t
		crossOuterStroke.Transparency = math.min(1, t + 0.14)
		for _, part in ipairs(crossFillParts) do
			part.BackgroundTransparency = t
		end
		local diagT = math.min(1, t + 0.10)
		for _, part in ipairs(crossDiagParts) do
			part.BackgroundTransparency = diagT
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
	local revolverCutouts = {}
	local function makeRevPart(name, pos, size, radiusScale, rot, zIdx)
		local part = Instance.new("Frame")
		part.Name = name
		part.Position = pos
		part.Size = size
		part.Rotation = rot or 0
		part.BackgroundColor3 = CONFIG.CrosshairColor
		part.BackgroundTransparency = CONFIG.CrosshairTransparency
		part.BorderSizePixel = 0
		part.ZIndex = zIdx or 4
		part.Parent = revolverRoot

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(radiusScale or 0.25, 0)
		c.Parent = part

		table.insert(revolverFillParts, part)
		return part
	end

	local function makeRevCutout(name, pos, size, radiusScale, rot)
		local part = Instance.new("Frame")
		part.Name = name
		part.Position = pos
		part.Size = size
		part.Rotation = rot or 0
		part.BackgroundColor3 = CONFIG.IdleFillColor
		part.BackgroundTransparency = 0.28
		part.BorderSizePixel = 0
		part.ZIndex = 5
		part.Parent = revolverRoot

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(radiusScale or 0.5, 0)
		c.Parent = part

		table.insert(revolverCutouts, part)
		return part
	end

	makeRevPart("FrontSight", UDim2.fromScale(0.84, 0.175), UDim2.fromScale(0.055, 0.065), 0.25, 12)
	makeRevPart("MuzzleCrown", UDim2.fromScale(0.895, 0.245), UDim2.fromScale(0.032, 0.115), 0.35)
	makeRevPart("TopRib", UDim2.fromScale(0.45, 0.230), UDim2.fromScale(0.45, 0.035), 0.40)
	makeRevPart("Barrel", UDim2.fromScale(0.45, 0.262), UDim2.fromScale(0.45, 0.092), 0.15)
	makeRevPart("UnderLug", UDim2.fromScale(0.45, 0.365), UDim2.fromScale(0.35, 0.058), 0.35)
	makeRevPart("EjectorRod", UDim2.fromScale(0.51, 0.425), UDim2.fromScale(0.24, 0.024), 0.50)

	makeRevPart("TopStrap", UDim2.fromScale(0.21, 0.236), UDim2.fromScale(0.24, 0.042), 0.30)
	makeRevPart("CylinderBody", UDim2.fromScale(0.245, 0.278), UDim2.fromScale(0.195, 0.172), 0.22)
	makeRevPart("FrameUnderCyl", UDim2.fromScale(0.235, 0.452), UDim2.fromScale(0.215, 0.088), 0.24)
	makeRevPart("FrameBack", UDim2.fromScale(0.152, 0.265), UDim2.fromScale(0.095, 0.215), 0.26)
	makeRevPart("HammerSpur", UDim2.fromScale(0.095, 0.185), UDim2.fromScale(0.072, 0.055), 0.38, -28)
	makeRevPart("BackStrap", UDim2.fromScale(0.132, 0.445), UDim2.fromScale(0.095, 0.145), 0.28, 16)
	makeRevPart("GripUpper", UDim2.fromScale(0.118, 0.505), UDim2.fromScale(0.115, 0.165), 0.22, 22)
	makeRevPart("GripLower", UDim2.fromScale(0.068, 0.650), UDim2.fromScale(0.135, 0.175), 0.26, 24)
	makeRevPart("GripButt", UDim2.fromScale(0.055, 0.790), UDim2.fromScale(0.145, 0.045), 0.45, 22)
	makeRevPart("Trigger", UDim2.fromScale(0.352, 0.562), UDim2.fromScale(0.025, 0.068), 0.50, 22)

	makeRevCutout("FluteTop", UDim2.fromScale(0.268, 0.305), UDim2.fromScale(0.145, 0.036), 0.50)
	makeRevCutout("FluteBot", UDim2.fromScale(0.268, 0.386), UDim2.fromScale(0.145, 0.036), 0.50)

	local triggerGuard = Instance.new("Frame")
	triggerGuard.Name = "TriggerGuard"
	triggerGuard.Position = UDim2.fromScale(0.295, 0.530)
	triggerGuard.Size = UDim2.fromScale(0.135, 0.130)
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

	local pickupBadge = Instance.new("Frame")
	pickupBadge.Name = "PickupRing"
	pickupBadge.Position = UDim2.fromScale(0.68, 0.62)
	pickupBadge.Size = UDim2.fromScale(0.24, 0.24)
	pickupBadge.BackgroundTransparency = 1
	pickupBadge.ZIndex = 5
	pickupBadge.Parent = revolverRoot

	local pbCorner = Instance.new("UICorner")
	pbCorner.CornerRadius = UDim.new(1, 0)
	pbCorner.Parent = pickupBadge

	local pbStroke = Instance.new("UIStroke")
	pbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pbStroke.Color = CONFIG.CrosshairColor
	pbStroke.Transparency = math.min(1, CONFIG.CrosshairTransparency + 0.12)
	pbStroke.Thickness = 1.5
	pbStroke.Parent = pickupBadge

	local pbV = makeRevPart("PickupPlusV", UDim2.fromScale(0.785, 0.665), UDim2.fromScale(0.032, 0.15), 0.50, 0, 6)
	local pbH = makeRevPart("PickupPlusH", UDim2.fromScale(0.725, 0.725), UDim2.fromScale(0.15, 0.032), 0.50, 0, 6)
	local pickupParts = { pbV, pbH }

	setRevolverVisual = function(active)
		local col = active and CONFIG.GunGrabActiveColor or CONFIG.CrosshairColor
		local iconTrans = active and 0.10 or CONFIG.CrosshairTransparency
		for _, p in ipairs(revolverFillParts) do
			p.BackgroundColor3 = col
			p.BackgroundTransparency = iconTrans
		end
		for _, c in ipairs(revolverCutouts) do
			c.BackgroundTransparency = active and 0.45 or 0.28
		end
		tgStroke.Color = col
		tgStroke.Transparency = iconTrans
		pbStroke.Color = col
		pbStroke.Transparency = active and 0.10 or math.min(1, iconTrans + 0.12)
		for _, p in ipairs(pickupParts) do
			p.BackgroundColor3 = col
			p.BackgroundTransparency = iconTrans
		end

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
		local crossD = math.max(32, math.round(innerIdleD * 0.56))
		if (crossD % 2) ~= (barT % 2) then
			crossD = crossD + 1
		end

		local gap = math.max(3, barT + 1)
		local minBarL = math.max(5, math.round(crossD * 0.18))
		local maxRingOuter = crossD - 2 * (minBarL + gap)
		local ringOuterD = math.clamp(math.round(crossD * 0.44), dotD + barT * 2 + 6, math.max(dotD + barT * 2 + 6, maxRingOuter))
		if (ringOuterD % 2) ~= (crossD % 2) then
			ringOuterD = ringOuterD - 1
		end
		local ringInnerD = math.max(dotD + 4, ringOuterD - 2 * barT)
		local barL = math.max(4, math.floor((crossD - ringOuterD) * 0.5) - gap)
		local outerReticleT = math.max(1, barT - 0.5)
		local outerReticleInnerD = math.max(ringOuterD + 4, crossD - math.round(barL * 1.15))

		crosshairRoot.Size = UDim2.fromOffset(crossD, crossD)
		crossOuterRing.Size = UDim2.fromOffset(outerReticleInnerD, outerReticleInnerD)
		crossOuterStroke.Thickness = outerReticleT
		crossRing.Size = UDim2.fromOffset(ringInnerD, ringInnerD)
		crossRingStroke.Thickness = barT

		crossTop.Size = UDim2.fromOffset(barT, barL)
		crossBottom.Size = UDim2.fromOffset(barT, barL)
		crossLeft.Size = UDim2.fromOffset(barL, barT)
		crossRight.Size = UDim2.fromOffset(barL, barT)
		local diagT = math.max(1.5, barT - 0.5)
		local diagL = math.max(3, math.round(barL * 0.62))
		for _, dBar in ipairs(crossDiagParts) do
			dBar.Size = UDim2.fromOffset(diagL, diagT)
		end
		crossDot.Size = UDim2.fromOffset(dotD, dotD)

		local revD = math.max(36, math.round(innerIdleD * 0.66))
		revolverRoot.Size = UDim2.fromOffset(revD, revD)
		tgStroke.Thickness = math.max(1.5, math.round(D * 0.017))
		pbStroke.Thickness = math.max(1.2, math.round(D * 0.013))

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

	local hookedJumpBtn = nil
	local function syncLayout()
		local pGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		local tGui = pGui and pGui:FindFirstChild("TouchGui")
		local cFrame = tGui and tGui:FindFirstChild("TouchControlFrame")
		local jBtn = cFrame and cFrame:FindFirstChild("JumpButton")

		if jBtn and jBtn ~= hookedJumpBtn then
			hookedJumpBtn = jBtn
			table.insert(connections, jBtn:GetPropertyChangedSignal("AbsolutePosition"):Connect(syncLayout))
			table.insert(connections, jBtn:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncLayout))
		end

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
		if syncStripLayout then syncStripLayout() end
	end

	syncLayout()
	local function hookTouchGui(tGui)
		if not tGui then return end
		table.insert(connections, tGui.DescendantAdded:Connect(function(d)
			if scriptActive and d.Name == "JumpButton" then
				syncLayout()
			end
		end))
	end
	if playerGui then
		hookTouchGui(playerGui:FindFirstChild("TouchGui"))
		table.insert(connections, playerGui.ChildAdded:Connect(function(c)
			if c.Name == "TouchGui" then
				hookTouchGui(c)
				task.wait(0.1)
				if scriptActive then syncLayout() end
			end
		end))
	end
	local camViewportConn = nil
	local function bindCameraViewport()
		if camViewportConn then
			camViewportConn:Disconnect()
			camViewportConn = nil
		end
		local cam = getCamera()
		if cam then
			camViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(syncLayout)
			table.insert(connections, camViewportConn)
		end
	end
	bindCameraViewport()
	table.insert(connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		camera = workspace.CurrentCamera
		bindCameraViewport()
		syncLayout()
	end))

	task.spawn(function()
		task.wait(0.2)
		if scriptActive then syncLayout() end
		task.wait(0.5)
		if scriptActive then syncLayout() end
	end)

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

	do
		local strip = Instance.new("Frame")
		strip.Name = "StatusStrip"
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.Position = UDim2.new(0.5, 0, 0, 10)
		strip.Size = UDim2.fromOffset(336, 28)
		strip.BackgroundTransparency = 1
		strip.Parent = screenGui

		local stripScale = Instance.new("UIScale")
		stripScale.Parent = strip

		syncStripLayout = function()
			local insetTop = GuiService:GetGuiInset()
			local topY = math.max(10, insetTop.Y + 4)
			strip.Position = UDim2.new(0.5, 0, 0, topY)
			local cam = getCamera()
			local vpX = cam and cam.ViewportSize.X or 1280
			stripScale.Scale = (vpX > 0 and vpX < 360) and math.clamp((vpX - 16) / 344, 0.62, 1) or 1
		end
		syncStripLayout()

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Padding = UDim.new(0, 6)
		layout.Parent = strip

		local function makePill(width)
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(width, 26)
			btn.BackgroundColor3 = CONFIG.IdleFillColor
			btn.BackgroundTransparency = CONFIG.IdleFillTransparency
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 11
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.AutoButtonColor = false
			btn.Parent = strip

			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = btn

			local s = Instance.new("UIStroke")
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Thickness = 1.5
			s.Color = CONFIG.IdleSpacerColor
			s.Transparency = CONFIG.IdleSpacerTransparency
			s.Parent = btn
			return btn, s
		end

		local autoBtn, autoStroke = makePill(72)
		local wbBtn, wbStroke = makePill(68)
		local syncBtn, syncStroke = makePill(76)
		local predBtn, predStroke = makePill(102)

		local function stylePill(btn, stroke, text, active, activeCol)
			btn.Text = text
			btn.TextColor3 = active and activeCol or Color3.fromRGB(200, 200, 200)
			stroke.Color = active and activeCol or CONFIG.IdleSpacerColor
			stroke.Transparency = active and 0.25 or CONFIG.IdleSpacerTransparency
		end

		refreshStatusPills = function()
			stylePill(autoBtn, autoStroke, "AUTO [T]", CONFIG.AutoShoot, CONFIG.PredReadyColor)
			stylePill(wbBtn, wbStroke, "WB [V]", CONFIG.Wallbang, CONFIG.PredWallbangColor)
			stylePill(syncBtn, syncStroke, "SYNC [U]", CONFIG.UnmissableSync, CONFIG.ShotLineColor)
			stylePill(predBtn, predStroke, string.upper(Pred.getActiveMode()) .. " [P]", true, Color3.fromRGB(255, 255, 255))
		end

		autoBtn.MouseButton1Click:Connect(function()
			CONFIG.AutoShoot = not CONFIG.AutoShoot
			refreshStatusPills()
			notify("AutoShoot", CONFIG.AutoShoot and "ON" or "OFF")
		end)
		wbBtn.MouseButton1Click:Connect(function()
			CONFIG.Wallbang = not CONFIG.Wallbang
			refreshStatusPills()
			notify("Wallbang", CONFIG.Wallbang and "ON (bullets bypass walls)" or "OFF (clear LOS only)")
		end)
		syncBtn.MouseButton1Click:Connect(function()
			CONFIG.UnmissableSync = not CONFIG.UnmissableSync
			refreshStatusPills()
			notify("Unmissable Sync", CONFIG.UnmissableSync and "ON (collinear close-sync)" or "OFF (pure prediction)")
		end)
		predBtn.MouseButton1Click:Connect(function()
			Pred.cycleMode()
			refreshStatusPills()
		end)

		refreshStatusPills()
	end
end

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == CONFIG.ShootKey then
		applyState(shootBtn, true, false)
		if os.clock() >= cooldownEnd then
			task.spawn(shootMurderer, false)
		end
		task.delay(0.08, function()
			if scriptActive and not shootBtn.activeInput then
				applyState(shootBtn, false, false)
			end
		end)
	elseif input.KeyCode == CONFIG.AutoShootToggleKey then
		CONFIG.AutoShoot = not CONFIG.AutoShoot
		if refreshStatusPills then refreshStatusPills() end
		notify("AutoShoot", CONFIG.AutoShoot and "ON" or "OFF")
	elseif input.KeyCode == CONFIG.WallbangToggleKey then
		CONFIG.Wallbang = not CONFIG.Wallbang
		if refreshStatusPills then refreshStatusPills() end
		notify("Wallbang", CONFIG.Wallbang and "ON (bullets bypass walls)" or "OFF (clear LOS only)")
	elseif input.KeyCode == CONFIG.PredictionCycleKey then
		Pred.cycleMode()
		if refreshStatusPills then refreshStatusPills() end
	elseif input.KeyCode == CONFIG.UnmissableSyncKey then
		CONFIG.UnmissableSync = not CONFIG.UnmissableSync
		if refreshStatusPills then refreshStatusPills() end
		notify("Unmissable Sync", CONFIG.UnmissableSync and "ON (collinear close-sync)" or "OFF (pure prediction)")
	end
end))

-- Main Heartbeat loop: Prediction + Loading Bar + ESP + AutoShoot
local lastEspSync = 0
local wasOnCooldown = false
local lastGrabVisualState = false

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	Pred.update(dt)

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

	local hasTarget = tracker.player ~= nil and tracker.char ~= nil and tracker.hrp ~= nil
		and isMurdererPlayer(tracker.player) and not hasSpawnShield(tracker.player)
	local canRepositionForInnocent = tracker.innocentBlocked
		and ((CONFIG.Wallbang and CONFIG.WallbangAutoShoot and CONFIG.WallbangBlinkPeek) or CONFIG.UnmissableSync)
		and (now - lastFailedAutoPeek) > 0.25
	local canAutoFire = hasTarget and (
		(not tracker.innocentBlocked and (
			tracker.hasLOS
			or (CONFIG.Wallbang and CONFIG.WallbangAutoShoot and tracker.wallbangReady and (now - lastFailedAutoPeek) > 0.25)
		))
		or canRepositionForInnocent
	)
	if CONFIG.AutoShoot and not isShooting and canAutoFire and remaining <= 0 and tracker.predConfidence >= CONFIG.AutoShootMinConfidence then
		local ls = ensureLocalState()
		if ls.char and ls.char:FindFirstChild("Gun") then
			task.spawn(shootMurderer, true)
		end
	end
end))

screenGui.Destroying:Connect(function()
	scriptActive = false
	gunGrabActive = false
	clearConnList(localCharConns)
	clearConnList(localBpConns)
	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
	for p in pairs(playerConns) do
		clearPlayerConns(p)
	end
	cleanupGunAura()
	if shotAdornmentParent and shotAdornmentParent.Parent then
		shotAdornmentParent:Destroy()
		shotAdornmentParent = nil
	end
	if shotAdornmentAnchor and shotAdornmentAnchor.Parent then
		shotAdornmentAnchor:Destroy()
		shotAdornmentAnchor = nil
	end
	if predVisuals.dot then predVisuals.dot:Destroy() predVisuals.dot = nil end
	if predVisuals.origin then predVisuals.origin:Destroy() predVisuals.origin = nil end
	for char in pairs(espCache) do
		removePlayerESP(char)
	end
end)

notify("Arethusa", "Loaded: Detailed Tracer + Unmissable Sync (U) + Pred (P) + WB (V).")
