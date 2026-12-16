--!strict
-- Lite mode for mobile devices and slow frames (brother A 2026-12-10: "make sure the game isn't laggy, low frames at
-- all, needs to run well on all devices, especially mobile").
-- Auto-enables on touch-only mobile devices (TouchEnabled and not KeyboardEnabled and not GamepadEnabled) OR when
-- sustained client FPS drops below 32 FPS for 3+ seconds, while respecting an explicit user toggle off.
-- While LiteMode is active:
--   * Disables costly Lighting post-effects (GlobalShadows, Bloom, SunRays, DepthOfField, Blur)
--   * Disables CastShadow on minor/non-hero workspace props
--   * Caps ParticleEmitter.Rate cleanly (halves/clamps emitters over 25/s) to save GPU & memory (prevent Error 292)
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.LITE_MODE

local player = Players.LocalPlayer

local BELOW_FPS = 32
local SLOW_SECONDS = 3
local MAX_PARTICLE_RATE = 25
local BATCH_SIZE = 350

local isTouchOnlyMobile = UserInputService.TouchEnabled
	and not UserInputService.KeyboardEnabled
	and not UserInputService.GamepadEnabled

local liteActive = false
local userDisabled = false
local settingSelf = false
local descendantConn: RBXScriptConnection? = nil

-- Saved Lighting defaults so an explicit user toggle back off restores cleanly.
local savedGlobalShadows: boolean? = nil
local savedEffectEnabled: { [PostEffect]: boolean } = {}

local function isCharacterPart(inst: Instance): boolean
	local cur: Instance? = inst.Parent
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur:FindFirstChildOfClass("Humanoid") ~= nil then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function isHeroPart(part: BasePart): boolean
	if isCharacterPart(part) then
		return true
	end
	-- Large structural landmarks (e.g. primary terrain/building shells) keep their setting only if needed;
	-- minor props and distant pieces disable CastShadow in LiteMode.
	local maxDim = math.max(part.Size.X, part.Size.Y, part.Size.Z)
	return maxDim >= 24
end

local function optimizeInstance(inst: Instance)
	if inst:IsA("ParticleEmitter") then
		if inst.Rate > MAX_PARTICLE_RATE then
			if inst:GetAttribute("_OrigRate") == nil then
				inst:SetAttribute("_OrigRate", inst.Rate)
			end
			inst.Rate = math.min(math.floor(inst.Rate * 0.5), MAX_PARTICLE_RATE)
		end
	elseif inst:IsA("BasePart") then
		if inst.CastShadow and not isHeroPart(inst) then
			if inst:GetAttribute("_OrigShadow") == nil then
				inst:SetAttribute("_OrigShadow", true)
			end
			inst.CastShadow = false
		end
	end
end

local function restoreInstance(inst: Instance)
	if inst:IsA("ParticleEmitter") then
		local orig = inst:GetAttribute("_OrigRate")
		if typeof(orig) == "number" then
			inst.Rate = orig
			inst:SetAttribute("_OrigRate", nil)
		end
	elseif inst:IsA("BasePart") then
		if inst:GetAttribute("_OrigShadow") == true then
			inst.CastShadow = true
			inst:SetAttribute("_OrigShadow", nil)
		end
	end
end

local function sweepWorkspace(apply: boolean)
	task.spawn(function()
		local descendants = workspace:GetDescendants()
		local fn = if apply then optimizeInstance else restoreInstance
		for i, inst in descendants do
			if apply ~= liteActive then
				return -- state flipped mid-sweep
			end
			fn(inst)
			if i % BATCH_SIZE == 0 then
				task.wait()
			end
		end
	end)
end

local function applyLite()
	if liteActive then
		return
	end
	liteActive = true

	if savedGlobalShadows == nil then
		savedGlobalShadows = Lighting.GlobalShadows
	end
	Lighting.GlobalShadows = false
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("BlurEffect") then
			if savedEffectEnabled[e] == nil then
				savedEffectEnabled[e] = e.Enabled
			end
			e.Enabled = false -- cutscenes put the far blur back to what it was (now off)
		end
	end

	settingSelf = true
	workspace:SetAttribute("LiteMode", true) -- other client scripts read this
	settingSelf = false

	if not descendantConn then
		descendantConn = workspace.DescendantAdded:Connect(function(inst: Instance)
			if liteActive then
				optimizeInstance(inst)
			end
		end)
	end
	sweepWorkspace(true)
end

local function restoreQuality()
	if not liteActive then
		return
	end
	liteActive = false

	if descendantConn then
		descendantConn:Disconnect()
		descendantConn = nil
	end

	if savedGlobalShadows ~= nil then
		Lighting.GlobalShadows = savedGlobalShadows
	end
	for e, wasEnabled in savedEffectEnabled do
		if e.Parent then
			e.Enabled = wasEnabled
		end
	end

	settingSelf = true
	workspace:SetAttribute("LiteMode", false)
	settingSelf = false

	sweepWorkspace(false)
end

-- Respect explicit user toggle via workspace attribute or player attribute.
workspace:GetAttributeChangedSignal("LiteMode"):Connect(function()
	if settingSelf then
		return
	end
	local val = workspace:GetAttribute("LiteMode")
	if val == false then
		userDisabled = true
		restoreQuality()
	elseif val == true then
		userDisabled = false
		applyLite()
	end
end)

player:GetAttributeChangedSignal("LiteModePref"):Connect(function()
	local pref = player:GetAttribute("LiteModePref")
	if pref == false then
		userDisabled = true
		restoreQuality()
	elseif pref == true then
		userDisabled = false
		applyLite()
	end
end)

-- Auto-enable immediately on touch-only mobile devices (unless user explicitly disabled it).
if player:GetAttribute("LiteModePref") == false or workspace:GetAttribute("LiteMode") == false then
	userDisabled = true
elseif isTouchOnlyMobile then
	task.defer(function()
		if not userDisabled then
			applyLite()
		end
	end)
end

local frames = 0
RunService.RenderStepped:Connect(function()
	frames += 1
end)

-- Sustained low-FPS watcher: auto-enable LiteMode if FPS stays under 32 for 3+ seconds.
task.spawn(function()
	task.wait(math.min(C.Warmup or 10, 10)) -- loading and intro stutter on every device
	local slow = 0
	while true do
		frames = 0
		task.wait(1)
		if liteActive or userDisabled then
			slow = 0
		elseif frames < BELOW_FPS then
			slow += 1
			if slow >= SLOW_SECONDS then
				applyLite()
				slow = 0
			end
		else
			slow = 0
		end
	end
end)
