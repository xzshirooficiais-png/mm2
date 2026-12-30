if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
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

	-- Coin Aura (optimized 7-stud loop-teleport collector)
	CoinAura = true, -- toggleable anytime with CoinAuraKey
	CoinAuraKey = Enum.KeyCode.C,
	CoinAuraRadius = 7, -- 7-stud tight radius
	CoinAuraInterval = 0.05, -- 20 Hz throttle (zero lag)
	CoinAuraColor = Color3.fromRGB(255, 205, 45),

	EquipSyncDelay = 0.10, -- wait after equipping from backpack so server/handle pose syncs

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

	-- 3D Movement & Ballistic Prediction
	Prediction = true,
	PredWindupSec = 0.08, -- base shot windup / replication delay (s)
	PredMaxHorizLead = 4.5, -- max horizontal lead clamp (studs)
	PredGravity = 196.2, -- Roblox gravity (studs/s^2)
	PredGroundedVelY = 1.5, -- |vel.y| threshold when near floor
	PredFlipDotThreshold = 0.25, -- dot product below which strafe direction flipped
	PredFlipDampFactor = 0.25, -- horizontal lead multiplier right after A/D flip
	PredFlipRecoverSec = 0.20, -- recovery duration back to full lead (s)

	-- Highlight & Role Colors
	HighlightFillTransparency = 0.85,
	HighlightOutlineTransparency = 0.50,
	HeroColor = Color3.fromRGB(185, 95, 255),
	AutoShootColor = Color3.fromRGB(0, 230, 170),
	WallbangColor = Color3.fromRGB(165, 110, 255),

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
local VEC_DOWN_25 = Vector3.new(0, -25, 0)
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

-- ============================================================================
-- 3. PREDICTED TARGET & LINE-OF-SIGHT SOLVER
-- ============================================================================
local AIM_PART_PRIORITY = {
	"UpperTorso",
	"HumanoidRootPart",
	"Torso",
	"LowerTorso",
}

local tracker = {
	player = nil,
	char = nil,
	hrp = nil,
	hum = nil,
	aimPos = nil,
	aimPart = "UpperTorso",
	hasLOS = false,
	innocentBlocked = false,
	wallbangReady = false,
	velSampleAt = 0,
	lastHorizDir = Vector3.zero,
	lastHorizSpeed = 0,
	flipDamp = 1,
	flipUntil = 0,
	lastGroundedRootY = nil,
	rootHeightAboveFloor = nil,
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
	addWorldExcl(shotAdornmentAnchor)

	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		if c then
			table.insert(mapFilter, c)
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

local function getShooterOriginsFast()
	local ls = ensureLocalState()
	local n = 0
	-- Use actual gun handle (or estimated equipped handle pose) instead of 3rd-person camera around tight walls
	if ls.gunHandle and ls.gunHandle.Parent then
		n = n + 1
		originsScratch[n] = ls.gunHandle.Position
	elseif ls.hrp and ls.hrp.Parent then
		n = n + 1
		originsScratch[n] = (ls.hrp.CFrame * CFrame.new(1.25, 0.45, -0.6)).Position
	end
	if ls.rightHand and ls.rightHand.Parent then
		n = n + 1
		originsScratch[n] = ls.rightHand.Position
	end
	if ls.head and ls.head.Parent then
		n = n + 1
		originsScratch[n] = ls.head.Position
	end
	if n == 0 and ls.hrp and ls.hrp.Parent then
		n = n + 1
		originsScratch[n] = ls.hrp.Position
	end
	local cam = getCamera()
	if n == 0 and cam then
		n = n + 1
		originsScratch[n] = cam.CFrame.Position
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

local function safeUnitXZ(v)
	local hx, hz = v.X, v.Z
	local m = math.sqrt(hx * hx + hz * hz)
	if m > 1e-4 then
		return Vector3.new(hx / m, 0, hz / m), m
	end
	return Vector3.zero, 0
end

local function getLeadWindowSec()
	local okPing, ping = pcall(function()
		return localPlayer:GetNetworkPing()
	end)
	local rttSec = (okPing and type(ping) == "number" and ping == ping and ping > 0)
		and math.clamp(ping, 0, 0.5)
		or 0.06
	return rttSec + CONFIG.PredWindupSec
end

local function updatePredictionState(murdHRP, murdHum, mParams)
	local now = os.clock()
	local dt = (tracker.velSampleAt > 0) and (now - tracker.velSampleAt) or 0
	if tracker.velSampleAt > 0 and dt < 0.015 then
		return
	end
	tracker.velSampleAt = now

	local vel = murdHRP.AssemblyLinearVelocity
	local horizDir, horizSpeed = safeUnitXZ(vel)

	if horizSpeed > 1.5 then
		if tracker.lastHorizSpeed > 1.5 and horizDir:Dot(tracker.lastHorizDir) < CONFIG.PredFlipDotThreshold then
			tracker.flipDamp = CONFIG.PredFlipDampFactor
			tracker.flipUntil = now + CONFIG.PredFlipRecoverSec
		end
		tracker.lastHorizDir = horizDir
		tracker.lastHorizSpeed = horizSpeed
	else
		if tracker.lastHorizSpeed > 4.0 then
			tracker.flipDamp = math.min(tracker.flipDamp, 0.45)
			tracker.flipUntil = math.max(tracker.flipUntil, now + CONFIG.PredFlipRecoverSec * 0.7)
		end
		tracker.lastHorizSpeed = horizSpeed
	end

	if now >= tracker.flipUntil then
		tracker.flipDamp = math.min(1, tracker.flipDamp + math.max(dt, 0.016) / math.max(0.05, CONFIG.PredFlipRecoverSec))
	else
		local rem = (tracker.flipUntil - now) / math.max(0.01, CONFIG.PredFlipRecoverSec)
		tracker.flipDamp = math.max(CONFIG.PredFlipDampFactor, 1 - (1 - CONFIG.PredFlipDampFactor) * rem)
	end

	local rootPos = murdHRP.Position
	local groundRay = workspace:Raycast(rootPos, Vector3.new(0, -4.2, 0), mParams)
	local nearFloor = (groundRay ~= nil) or (murdHum and murdHum.FloorMaterial ~= Enum.Material.Air)
	if nearFloor and math.abs(vel.Y) < CONFIG.PredGroundedVelY then
		tracker.lastGroundedRootY = rootPos.Y
		if groundRay then
			tracker.rootHeightAboveFloor = math.clamp(rootPos.Y - groundRay.Position.Y, 1.5, 4.5)
		end
	elseif tracker.lastGroundedRootY == nil and groundRay then
		local hOff = tracker.rootHeightAboveFloor or math.clamp(rootPos.Y - groundRay.Position.Y, 1.5, 4.5)
		tracker.lastGroundedRootY = groundRay.Position.Y + hOff
	end
end

local function computeTargetLead(murdHRP, murdHum, mParams)
	if not CONFIG.Prediction then
		return Vector3.zero
	end

	local t = getLeadWindowSec()
	local vel = murdHRP.AssemblyLinearVelocity
	local rootPos = murdHRP.Position

	-- 1. 3D world-space horizontal lead (angle-invariant, clamped & strafe-flip damped)
	local leadXZ = Vector3.new(vel.X, 0, vel.Z) * (t * tracker.flipDamp)
	local leadXZMag = leadXZ.Magnitude
	if leadXZMag > CONFIG.PredMaxHorizLead then
		leadXZ = leadXZ * (CONFIG.PredMaxHorizLead / leadXZMag)
	end
	if leadXZ.Magnitude > 0.1 then
		local wallHit = workspace:Raycast(rootPos, leadXZ, mParams)
		if wallHit then
			local safeDist = math.max(0, (wallHit.Position - rootPos).Magnitude - 1.0)
			leadXZ = leadXZ.Unit * safeDist
		end
	end

	-- 2. Height lead: 0 when grounded on stairs/slopes, gravity parabola + floor clamp when airborne
	local groundRay = workspace:Raycast(rootPos, Vector3.new(0, -4.2, 0), mParams)
	local nearFloor = (groundRay ~= nil) or (murdHum and murdHum.FloorMaterial ~= Enum.Material.Air)
	local isGrounded = nearFloor and (math.abs(vel.Y) < CONFIG.PredGroundedVelY)

	local deltaY = 0
	if not isGrounded then
		local predRootY = rootPos.Y + vel.Y * t - 0.5 * CONFIG.PredGravity * (t * t)
		local predXZOrigin = Vector3.new(rootPos.X + leadXZ.X, math.max(rootPos.Y, predRootY) + 1.0, rootPos.Z + leadXZ.Z)
		local predFloorHit = workspace:Raycast(predXZOrigin, Vector3.new(0, -60, 0), mParams)
		local hOffset = tracker.rootHeightAboveFloor or 3.0
		local minRootY = predFloorHit and math.min(predFloorHit.Position.Y + hOffset, rootPos.Y) or tracker.lastGroundedRootY
		if minRootY and predRootY < minRootY then
			predRootY = minRootY
		end
		deltaY = predRootY - rootPos.Y
	end

	return Vector3.new(leadXZ.X, deltaY, leadXZ.Z)
end

local function testPredictedPoint(origin, basePos, leadOffset, params)
	local predPos = basePos + leadOffset
	if isClearFromOrigin(origin, predPos, params) then
		if not isLineBlockedByInnocent(origin, predPos) then
			return predPos, true, false
		end
		return nil, false, true
	end

	if isClearFromOrigin(origin, basePos, params) then
		if isLineBlockedByInnocent(origin, basePos) then
			return nil, false, true
		end
		local stepVec = predPos - basePos
		local stepHit = stepVec.Magnitude > 0.05 and workspace:Raycast(basePos, stepVec, params) or nil
		if stepHit then
			local safePt = stepHit.Position - stepVec.Unit * 0.35
			if (safePt - basePos).Magnitude > 0.2 and isClearFromOrigin(origin, safePt, params) and not isLineBlockedByInnocent(origin, safePt) then
				return safePt, true, false
			end
		end
		return basePos, true, false
	end

	return nil, false, false
end

local function resolveTargetWithLOS(murdChar, origins, params, mParams, leadOffset, allowCornerSweep)
	if #origins == 0 then
		return nil, nil, false, false
	end

	local origin = origins[1]
	local sawInnocentBlock = false
	local murdHRP = tracker.hrp
	local toMurd = murdHRP and (murdHRP.Position - origin) or Vector3.zero
	local horizDist = math.sqrt(toMurd.X * toMurd.X + toMurd.Z * toMurd.Z)
	local isSteepOrClose = (murdHRP ~= nil) and ((math.abs(toMurd.Y) > horizDist * 0.85) or (toMurd.Magnitude < 10))

	for i = 1, #AIM_PART_PRIORITY do
		local partName = AIM_PART_PRIORITY[i]
		local part = murdChar:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			local resolvedPt, okLOS, hitInnocent = testPredictedPoint(origin, part.Position, leadOffset, params)
			if okLOS then
				return resolvedPt, partName, true, false
			elseif hitInnocent then
				sawInnocentBlock = true
			end
		end
	end

	if allowCornerSweep and not isSteepOrClose then
		for _, partName in ipairs({"UpperTorso", "HumanoidRootPart", "Torso"}) do
			local part = murdChar:FindFirstChild(partName)
			if part and part:IsA("BasePart") and part.Size.X >= 0.7 then
				local center = part.Position
				local rx = part.CFrame.RightVector * (part.Size.X * 0.24)
				local ry = part.CFrame.UpVector * (part.Size.Y * 0.24)
				for i = 1, 4 do
					local off = (i == 1 and rx) or (i == 2 and -rx) or (i == 3 and ry) or -ry
					local resolvedPt, okLOS, hitInnocent = testPredictedPoint(origin, center + off, leadOffset, params)
					if okLOS then
						return resolvedPt, partName, true, false
					elseif hitInnocent then
						sawInnocentBlock = true
					end
				end
			end
		end
	end

	return nil, nil, false, sawInnocentBlock
end

local function solveDirectAim(allowCornerSweep, overrideOrigins)
	local murdChar = tracker.char
	local murdHRP = tracker.hrp
	local murdHum = tracker.hum
	if not murdChar or not murdHRP or not murdHRP.Parent then return end

	local mParams = getMapParams()
	local lParams = getLosParams()
	updatePredictionState(murdHRP, murdHum, mParams)
	local leadOffset = computeTargetLead(murdHRP, murdHum, mParams)

	local origins = overrideOrigins or getShooterOriginsFast()
	local chosenPos, chosenPart, foundLOS, sawInnocent = resolveTargetWithLOS(murdChar, origins, lParams, mParams, leadOffset, allowCornerSweep)
	if not chosenPos then
		local fallbackPart = murdChar:FindFirstChild("UpperTorso")
			or murdChar:FindFirstChild("HumanoidRootPart")
			or murdChar:FindFirstChild("Torso")
			or murdHRP
		chosenPos = fallbackPart.Position + leadOffset
		chosenPart = fallbackPart.Name
		foundLOS = false
		if #origins > 0 and isLineBlockedByInnocent(origins[1], chosenPos) then
			sawInnocent = true
		end
	end

	tracker.aimPos = chosenPos
	tracker.aimPart = chosenPart
	tracker.hasLOS = foundLOS
	tracker.innocentBlocked = sawInnocent
	tracker.wallbangReady = (not foundLOS) and CONFIG.Wallbang and (not sawInnocent)
end

local function clearTarget()
	if tracker.char then
		tracker.player = nil
		tracker.char = nil
		tracker.hrp = nil
		tracker.hum = nil
		tracker.aimPos = nil
		tracker.hasLOS = false
		tracker.innocentBlocked = false
		tracker.wallbangReady = false
		tracker.velSampleAt = 0
		tracker.lastHorizDir = Vector3.zero
		tracker.lastHorizSpeed = 0
		tracker.flipDamp = 1
		tracker.flipUntil = 0
		tracker.lastGroundedRootY = nil
		tracker.rootHeightAboveFloor = nil
		filterDirty = true
	end
end

local function updateTarget()
	local murd = findMurderer()
	if not murd or not murd.Character or murd == localPlayer then
		clearTarget()
		return
	end

	local murdChar = murd.Character
	local murdHRP = (tracker.char == murdChar and tracker.hrp and tracker.hrp.Parent) and tracker.hrp or murdChar:FindFirstChild("HumanoidRootPart")
	local murdHum = (tracker.char == murdChar and tracker.hum and tracker.hum.Parent) and tracker.hum or murdChar:FindFirstChildOfClass("Humanoid")

	if not murdHRP or not murdHum or murdHum.Health <= 0 then
		tracker.hasLOS = false
		tracker.wallbangReady = false
		tracker.aimPos = nil
		return
	end

	if tracker.char ~= murdChar then
		tracker.player = murd
		tracker.char = murdChar
		tracker.hrp = murdHRP
		tracker.hum = murdHum
		tracker.velSampleAt = 0
		tracker.lastHorizDir = Vector3.zero
		tracker.lastHorizSpeed = 0
		tracker.flipDamp = 1
		tracker.flipUntil = 0
		tracker.lastGroundedRootY = nil
		tracker.rootHeightAboveFloor = nil
		filterDirty = true
	else
		tracker.player = murd
		tracker.hrp = murdHRP
		tracker.hum = murdHum
	end

	solveDirectAim(false)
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

-- ============================================================================
-- 6B. OPTIMIZED 7-STUD COIN AURA (ZERO-LAG O(1) SWAP-REMOVE CACHE)
-- ============================================================================
local coinList = {}
local coinHomeCF = {}
local coinTouchCache = {}
local coinIndex = {}
local coinContainerConns = {}
local lastCoinTick = 0
local coinAuraRadSq = CONFIG.CoinAuraRadius * CONFIG.CoinAuraRadius

local function resolveCoinPart(inst)
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst:FindFirstChild("MainCoin")
			or inst.PrimaryPart
			or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function untrackCoin(inst)
	local part = (inst and coinIndex[inst]) and inst or (inst and resolveCoinPart(inst) or nil)
	if not part then return end
	local idx = coinIndex[part]
	if idx then
		local last = coinList[#coinList]
		coinList[idx] = last
		if last and last ~= part then
			coinIndex[last] = idx
		end
		coinList[#coinList] = nil
		coinIndex[part] = nil
	end
	coinHomeCF[part] = nil
	coinTouchCache[part] = nil
end

local function trackCoin(inst)
	if not inst or not inst.Parent then return end
	local part = resolveCoinPart(inst)
	if not part or not part.Parent then return end
	if coinIndex[part] then return end

	local idx = #coinList + 1
	coinList[idx] = part
	coinIndex[part] = idx
	coinHomeCF[part] = part.CFrame
	coinTouchCache[part] = part:FindFirstChildWhichIsA("TouchTransmitter") or part:FindFirstChildWhichIsA("TouchTransmitter", true)
end

local function hookCoinContainer(container)
	if not container or coinContainerConns[container] then return end
	local cList = {}
	coinContainerConns[container] = cList

	for _, child in ipairs(container:GetChildren()) do
		trackCoin(child)
	end

	table.insert(cList, container.ChildAdded:Connect(function(child)
		if not scriptActive then return end
		trackCoin(child)
		if child:IsA("Model") and not resolveCoinPart(child) then
			task.defer(function()
				if scriptActive and child.Parent then
					trackCoin(child)
				end
			end)
		end
	end))

	table.insert(cList, container.ChildRemoved:Connect(function(child)
		if child:IsA("BasePart") then
			untrackCoin(child)
		elseif child:IsA("Model") then
			for _, sub in ipairs(child:GetDescendants()) do
				if coinIndex[sub] then
					untrackCoin(sub)
				end
			end
		end
	end))

	table.insert(cList, container.AncestryChanged:Connect(function(_, newParent)
		if not newParent then
			clearConnList(cList)
			coinContainerConns[container] = nil
			for i = #coinList, 1, -1 do
				local p = coinList[i]
				if not p.Parent or p:IsDescendantOf(container) then
					untrackCoin(p)
				end
			end
		end
	end))
end

local function restoreTrackedCoins()
	for i = #coinList, 1, -1 do
		local coin = coinList[i]
		if not coin or not coin.Parent then
			untrackCoin(coin)
		else
			local home = coinHomeCF[coin]
			if home and (coin.Position - home.Position).Magnitude > 0.25 then
				coin.CFrame = home
			end
		end
	end
end

local function stepCoinAura(now, isShootingNow)
	if not CONFIG.CoinAura then return end
	if isShootingNow then return end
	if (now - lastCoinTick) < CONFIG.CoinAuraInterval then return end
	lastCoinTick = now

	local n = #coinList
	if n == 0 then return end

	local ls = ensureLocalState()
	local hrp = ls.hrp
	local hum = ls.hum
	if not hrp or not hum or hum.Health <= 0 then return end

	local myCF = hrp.CFrame
	local mx, my, mz = myCF.X, myCF.Y, myCF.Z
	local maxRadSq = coinAuraRadSq

	local i = 1
	while i <= #coinList do
		local coin = coinList[i]
		if not coin or not coin.Parent then
			untrackCoin(coin)
		elseif coin.Transparency >= 0.99 then
			i = i + 1
		else
			local home = coinHomeCF[coin]
			if not home then
				home = coin.CFrame
				coinHomeCF[coin] = home
			end

			local hp = home.Position
			local dx = hp.X - mx
			local dy = hp.Y - my
			local dz = hp.Z - mz
			local distSq = dx * dx + dy * dy + dz * dz

			if distSq <= maxRadSq then
				coin.CFrame = myCF
				coin.AssemblyLinearVelocity = Vector3.zero
				coin.AssemblyAngularVelocity = Vector3.zero

				if firetouchinterest then
					local touch = coinTouchCache[coin]
					if not touch or touch.Parent ~= coin then
						touch = coin:FindFirstChildWhichIsA("TouchTransmitter") or coin:FindFirstChildWhichIsA("TouchTransmitter", true)
						coinTouchCache[coin] = touch
					end
					if touch then
						pcall(firetouchinterest, hrp, coin, 0)
						pcall(firetouchinterest, hrp, coin, 1)
					end
				end
			elseif (coin.Position - hp).Magnitude > 0.5 then
				coin.CFrame = home
			end
			i = i + 1
		end
	end
end

pcall(function()
	for _, tagged in ipairs(CollectionService:GetTagged("ServerCoinPart")) do
		trackCoin(tagged)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal("ServerCoinPart"):Connect(function(inst)
		if not scriptActive then return end
		trackCoin(inst)
		if inst:IsA("Model") and not resolveCoinPart(inst) then
			task.defer(function()
				if scriptActive and inst.Parent then trackCoin(inst) end
			end)
		end
	end))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal("ServerCoinPart"):Connect(untrackCoin))
end)

table.insert(connections, workspace.DescendantAdded:Connect(function(desc)
	local name = desc.Name
	if name == "GunDrop" then
		setupGunAura(desc)
		return
	elseif name == "CoinContainer" then
		hookCoinContainer(desc)
		return
	elseif name == "Coin_Server" then
		trackCoin(desc)
		if desc:IsA("Model") and not resolveCoinPart(desc) then
			task.defer(function()
				if scriptActive and desc.Parent then trackCoin(desc) end
			end)
		end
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
	elseif coinIndex[desc] then
		untrackCoin(desc)
	elseif desc.Name == "Coin_Server" and desc:IsA("Model") then
		untrackCoin(desc)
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
		elseif name == "CoinContainer" then
			hookCoinContainer(desc)
		elseif name == "Coin_Server" then
			trackCoin(desc)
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
-- 7. DETAILED SHOT TRACER, REMOTE RESOLVER & WALLBANG SHOOTER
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

local function findWallbangPeekCFrame(myHRP, murdLook, targetPos, mParams, lParams)
	local murdLookFlat = safeUnitXZ(murdLook or Vector3.new(0, 0, -1))
	local backCand = nil
	local fallbackCand = nil

	for _, radius in ipairs({ CONFIG.WallbangStandOffMin, 15, CONFIG.WallbangStandOffMax }) do
		for _, yOff in ipairs({ 0.3, 3.2, 6.5 }) do
			for step = 0, 11 do
				local ang = (step / 12) * (math.pi * 2)
				local cosA, sinA = math.cos(ang), math.sin(ang)
				local cand = Vector3.new(
					targetPos.X + cosA * radius,
					targetPos.Y + yOff,
					targetPos.Z + sinA * radius
				)
				if isValidPeekCandidate(cand, targetPos, mParams, lParams) then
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

		if not char.Parent or not myHRP.Parent or myHum.Health <= 0 or not isAlive(murd) then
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
		updateTarget()
		solveDirectAim(true)

		local murdChar = murd.Character
		local murdHRP = murdChar and (murdChar:FindFirstChild("HumanoidRootPart") or murdChar:FindFirstChild("UpperTorso"))
		if not murdHRP then return end

		local targetPos = tracker.aimPos or murdHRP.Position
		local origins = getShooterOriginsFast()
		local originPos = origins[1] or myHRP.Position
		local gunHandle = gun:FindFirstChild("Handle")
		local muzzlePos = (gunHandle and gunHandle.Position) or myHRP.Position
		local reloadSec = getGunReloadTime(gun)
		local didWallbang = false

		if remoteKind == "Shoot" then
			local fireOrigin = originPos
			if not tracker.hasLOS and CONFIG.Wallbang and CONFIG.WallbangOriginPush then
				fireOrigin = findWallExitOrigin(originPos, targetPos, getLosParams())
				didWallbang = true
			end
			cooldownTotal = reloadSec
			cooldownEnd = os.clock() + reloadSec
			fireGunRemoteAsync("Shoot", gunRemote, fireOrigin, targetPos)
			spawnShotLine(muzzlePos, targetPos, didWallbang)
			if not silentNoNotify then
				local modeTag = didWallbang and " [WALLBANG]" or ""
				notify("Shoot", string.format("Fired at %s (%s)%s", murd.DisplayName, tracker.aimPart, modeTag))
			end
		elseif remoteKind == "CreateBeam" then
			local needsWallbang = (not tracker.hasLOS) and CONFIG.Wallbang
			local peekCF = nil
			if needsWallbang and CONFIG.WallbangBlinkPeek then
				peekCF = findWallbangPeekCFrame(
					myHRP,
					murdHRP.CFrame.LookVector,
					targetPos,
					getMapParams(),
					getLosParams()
				)
				if not peekCF then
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
				didWallbang = true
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

				local peekSync = math.clamp(CONFIG.WallbangPeekWait, 0.05, 0.175)
				local okPeek, peekErr = pcall(function()
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.CFrame = peekCF
					task.wait(peekSync)

					if not myHRP.Parent or myHum.Health <= 0 or not isAlive(murd) then return end
					local actualHandle = gun and gun:FindFirstChild("Handle")
					local estHandlePos = (actualHandle and actualHandle.Position) or (peekCF * CFrame.new(1.25, 0.45, -0.6)).Position
					solveDirectAim(true, { estHandlePos })
					local freshTarget = tracker.aimPos or targetPos
					local losOk = tracker.hasLOS or (not silentNoNotify)
					if losOk and not isLineBlockedByInnocent(estHandlePos, freshTarget) then
						shotVisualTarget = freshTarget
						cooldownTotal = reloadSec
						cooldownEnd = os.clock() + reloadSec
						didFire = true
						fireGunRemoteAsync("CreateBeam", gunRemote, estHandlePos, freshTarget)
						RunService.Heartbeat:Wait()
						RunService.Heartbeat:Wait()
					elseif silentNoNotify then
						lastFailedAutoPeek = os.clock()
					end
				end)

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
			elseif tracker.hasLOS or not silentNoNotify then
				cooldownTotal = reloadSec
				cooldownEnd = os.clock() + reloadSec
				didFire = true
				fireGunRemoteAsync("CreateBeam", gunRemote, originPos, targetPos)
			end

			if didFire then
				spawnShotLine(muzzlePos, shotVisualTarget, didWallbang)
				if not silentNoNotify then
					local modeTag = didWallbang and " [WALLBANG]" or ""
					notify("Shoot", string.format("Fired at %s (%s)%s", murd.DisplayName, tracker.aimPart, modeTag))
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
		strip.Size = UDim2.fromOffset(224, 28)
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
			stripScale.Scale = (vpX > 0 and vpX < 250) and math.clamp((vpX - 16) / 230, 0.62, 1) or 1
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
		local coinBtn, coinStroke = makePill(72)

		local function stylePill(btn, stroke, text, active, activeCol)
			btn.Text = text
			btn.TextColor3 = active and activeCol or Color3.fromRGB(200, 200, 200)
			stroke.Color = active and activeCol or CONFIG.IdleSpacerColor
			stroke.Transparency = active and 0.25 or CONFIG.IdleSpacerTransparency
		end

		refreshStatusPills = function()
			stylePill(autoBtn, autoStroke, "AUTO [T]", CONFIG.AutoShoot, CONFIG.AutoShootColor)
			stylePill(wbBtn, wbStroke, "WB [V]", CONFIG.Wallbang, CONFIG.WallbangColor)
			stylePill(coinBtn, coinStroke, "COIN [C]", CONFIG.CoinAura, CONFIG.CoinAuraColor)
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
		coinBtn.MouseButton1Click:Connect(function()
			CONFIG.CoinAura = not CONFIG.CoinAura
			if not CONFIG.CoinAura then
				restoreTrackedCoins()
			end
			refreshStatusPills()
			notify("Coin Aura", CONFIG.CoinAura and "ON (7-stud loop-teleport)" or "OFF")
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
	elseif input.KeyCode == CONFIG.CoinAuraKey then
		CONFIG.CoinAura = not CONFIG.CoinAura
		if not CONFIG.CoinAura then
			restoreTrackedCoins()
		end
		if refreshStatusPills then refreshStatusPills() end
		notify("Coin Aura", CONFIG.CoinAura and "ON (7-stud loop-teleport)" or "OFF")
	end
end))

-- Main Heartbeat loop: Target LOS + Coin Aura + Loading Bar + ESP + AutoShoot
local lastEspSync = 0
local wasOnCooldown = false
local lastGrabVisualState = false

table.insert(connections, RunService.Heartbeat:Connect(function()
	updateTarget()

	if gunGrabActive ~= lastGrabVisualState then
		lastGrabVisualState = gunGrabActive
		setRevolverVisual(gunGrabActive)
	end

	local now = os.clock()
	stepCoinAura(now, isShooting)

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
	local canAutoFire = hasTarget and not tracker.innocentBlocked and (
		tracker.hasLOS
		or (CONFIG.Wallbang and CONFIG.WallbangAutoShoot and tracker.wallbangReady and (now - lastFailedAutoPeek) > 0.25)
	)
	if CONFIG.AutoShoot and not isShooting and canAutoFire and remaining <= 0 then
		local ls = ensureLocalState()
		if ls.char and ls.char:FindFirstChild("Gun") then
			task.spawn(shootMurderer, true)
		end
	end
end))

screenGui.Destroying:Connect(function()
	scriptActive = false
	gunGrabActive = false
	restoreTrackedCoins()
	for _, cList in pairs(coinContainerConns) do
		clearConnList(cList)
	end
	table.clear(coinContainerConns)
	table.clear(coinList)
	table.clear(coinHomeCF)
	table.clear(coinTouchCache)
	table.clear(coinIndex)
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
	for char in pairs(espCache) do
		removePlayerESP(char)
	end
end)

notify("Arethusa", "Loaded: Detailed Tracer + 7-Stud Coin Aura (C) + WB (V).")
