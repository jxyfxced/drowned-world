--!strict
-- Carry a downed crewmate (B-AI 2026-12-10, row 31 gap list). Works next to A's DownedService without changing it:
-- it only reads the player attributes "Downed" / "ShotUse" and the "RevivePrompt" on the downed root.
--   * A downed player gets a second prompt "Carry" (key F / gamepad Y) on their root. Only their crew may use it.
--   * Carrying: the body is welded across the carrier's shoulders (massless, low RootPriority, so the carrier's
--     client moves it smoothly); the carrier walks at RESCUE_CARRY.Speed and can't run. Revive is off meanwhile.
--   * "Put down" (same prompt, carrier only) lays the body on its back in front of the carrier, anchored again.
--   * Auto put-down: the carried one stands up / goes home / takes the shot / leaves; the carrier goes down,
--     dies, leaves, or picks up an item.
-- No new remotes (ProximityPrompt only). Public: RescueCarryService.CarrierOf(player) -> Player?,
-- RescueCarryService.Drop(downedPlayer)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))

local RC = Config.RESCUE_CARRY

local RescueCarryService = {}

type Carry = { carrier: Player, weld: WeldConstraint, massless: { [BasePart]: boolean } }
local carried: { [Player]: Carry } = {} -- downed player -> carry
local carrying: { [Player]: Player } = {} -- carrier -> downed player

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function humOf(player: Player): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- The Carry prompt sits on the legs, not the root: TapToUse shows only ONE prompt at a time, so on the root it
-- would fight DownedService's Revive prompt. Middle of the body = Revive (E), feet end = Carry (F).
local function promptPart(player: Player): BasePart?
	local c = player.Character
	local leg = c and (c:FindFirstChild("RightLowerLeg") or c:FindFirstChild("Right Leg"))
	return if leg and leg:IsA("BasePart") then leg else rootOf(player)
end

local function setPrompt(player: Player, name: string, on: boolean?, text: string?)
	local root = if name == "CarryPrompt" then promptPart(player) else rootOf(player)
	local p = root and root:FindFirstChild(name)
	if p and p:IsA("ProximityPrompt") then
		if on ~= nil then
			p.Enabled = on
		end
		if text then
			p.ActionText = text
		end
	end
end

local function restoreCarrier(carrier: Player)
	local hum = humOf(carrier)
	if hum and hum.Health > 0 and carrier:GetAttribute("Downed") == nil then
		hum.WalkSpeed = StarterPlayer.CharacterWalkSpeed
		hum.JumpHeight = StarterPlayer.CharacterJumpHeight
		hum.JumpPower = StarterPlayer.CharacterJumpPower
	end
	carrier:SetAttribute("CarryingCrewmate", nil)
end

function RescueCarryService.CarrierOf(player: Player): Player?
	local c = carried[player]
	return c and c.carrier
end

-- Put the downed player down in front of the carrier (or where they are, if the carrier is gone).
function RescueCarryService.Drop(player: Player)
	local c = carried[player]
	if not c then
		return
	end
	carried[player] = nil
	carrying[c.carrier] = nil
	c.weld:Destroy()
	for part, was in c.massless do
		if part.Parent then
			part.Massless = was
		end
	end
	restoreCarrier(c.carrier)
	player:SetAttribute("CarriedBy", nil)
	local root = rootOf(player)
	local hum = humOf(player)
	if hum then
		hum.PlatformStand = false
	end
	if not root then
		return
	end
	root.RootPriority = 0
	setPrompt(player, "CarryPrompt", nil, "Carry")
	if player:GetAttribute("Downed") == nil then
		return -- standing up / gone home: DownedService sets the root itself
	end
	-- Still down: lie on the back in front of the carrier, anchored like DownedService does.
	local cr = rootOf(c.carrier)
	local from = if cr then (cr.CFrame * CFrame.new(0, 0, -3)).Position else root.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, c.carrier.Character :: Instance }
	params.IgnoreWater = true
	local hit = workspace:Raycast(from + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), params)
	local y = if hit then hit.Position.Y + 0.6 else from.Y - 1.5
	local look = if cr then cr.CFrame.LookVector else root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(from.X, y, from.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(90), 0, 0)
	setPrompt(player, "RevivePrompt", true)
end

local function pickUp(carrier: Player, player: Player)
	local root, cr = rootOf(player), rootOf(carrier)
	local hum, chum = humOf(player), humOf(carrier)
	if not (root and cr and hum and chum and player.Character) then
		return
	end
	local massless: { [BasePart]: boolean } = {}
	for _, d in (player.Character :: Model):GetDescendants() do
		if d:IsA("BasePart") then
			massless[d] = d.Massless
			d.Massless = true
		end
	end
	hum.PlatformStand = true
	root.RootPriority = -127 -- the carrier's root stays the assembly root (their client moves both)
	-- Fireman's carry: body level, across the shoulders, head off to the carrier's right.
	root.CFrame = cr.CFrame * CFrame.new(0, 1.9, 0.7) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(-90), 0, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "RescueCarryWeld"
	weld.Part0 = cr
	weld.Part1 = root
	weld.Parent = root
	root.Anchored = false
	carried[player] = { carrier = carrier, weld = weld, massless = massless }
	carrying[carrier] = player
	player:SetAttribute("CarriedBy", carrier.UserId)
	carrier:SetAttribute("CarryingCrewmate", player.UserId)
	carrier:SetAttribute("Sprinting", nil)
	chum.WalkSpeed = StarterPlayer.CharacterWalkSpeed * RC.Speed
	chum.JumpHeight = StarterPlayer.CharacterJumpHeight * RC.JumpShare
	chum.JumpPower = StarterPlayer.CharacterJumpPower * RC.JumpShare
	setPrompt(player, "RevivePrompt", false)
	setPrompt(player, "CarryPrompt", nil, "Put down")
end

local function onTriggered(player: Player, helper: Player)
	if not RC.Enabled or helper == player or player:GetAttribute("Downed") == nil then
		return
	end
	local c = carried[player]
	if c then
		if c.carrier == helper then
			RescueCarryService.Drop(player)
		end
		return -- someone else has them
	end
	local root, hr, hh = rootOf(player), rootOf(helper), humOf(helper)
	if not (root and hr and hh) or hh.Health <= 0 or helper:GetAttribute("Downed") ~= nil
		or player:GetAttribute("ShotUse") ~= nil or carrying[helper] or helper:GetAttribute("Carrying") ~= nil
		or carried[helper] or (hr.Position - root.Position).Magnitude > RC.Reach + 4
		or not CrewService.AreCrewmates(helper, player) then
		return
	end
	pickUp(helper, player)
end

local function addPrompt(player: Player)
	local root = promptPart(player)
	if not root or root:FindFirstChild("CarryPrompt") then
		return
	end
	local p = Instance.new("ProximityPrompt")
	p.Name = "CarryPrompt"
	p.ActionText = "Carry"
	p.ObjectText = player.DisplayName
	p.KeyboardKeyCode = Enum.KeyCode.F
	p.GamepadKeyCode = Enum.KeyCode.ButtonY
	p.HoldDuration = RC.Hold
	p.MaxActivationDistance = RC.Reach
	p.RequiresLineOfSight = false
	p.Parent = root
	p.Triggered:Connect(function(helper: Player)
		onTriggered(player, helper)
	end)
end

local function removePrompt(player: Player)
	local root = promptPart(player)
	local p = root and root:FindFirstChild("CarryPrompt")
	if p then
		p:Destroy()
	end
end

local function onDownedChanged(player: Player)
	if player:GetAttribute("Downed") ~= nil then
		-- Went down: drop whoever you carried, and become carryable.
		local other = carrying[player]
		if other then
			RescueCarryService.Drop(other)
		end
		if RC.Enabled then
			addPrompt(player)
		end
	else
		RescueCarryService.Drop(player)
		removePrompt(player)
	end
end

local function cleanup(player: Player)
	if carried[player] then
		RescueCarryService.Drop(player)
	end
	local other = carrying[player]
	if other then
		RescueCarryService.Drop(other)
	end
end

function RescueCarryService.Init() end

function RescueCarryService.Start()
	local function added(player: Player)
		player:GetAttributeChangedSignal("Downed"):Connect(function()
			onDownedChanged(player)
		end)
		player:GetAttributeChangedSignal("ShotUse"):Connect(function()
			if player:GetAttribute("ShotUse") ~= nil then
				RescueCarryService.Drop(player)
			end
		end)
		player:GetAttributeChangedSignal("Carrying"):Connect(function()
			local other = carrying[player]
			if other and player:GetAttribute("Carrying") ~= nil then
				RescueCarryService.Drop(other) -- grabbed an item: hands are full
			end
		end)
		player.CharacterRemoving:Connect(function()
			cleanup(player)
		end)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(cleanup)
	-- Studio only: Play has one player, so a dummy body stands in for the downed crewmate.
	-- ServerStorage.RescueCarryDebug:Invoke("Carry", player) / ("Drop") / ("State")
	if RunService:IsStudio() then
		local fake: any = nil
		local hook = Instance.new("BindableFunction")
		hook.Name = "RescueCarryDebug"
		hook.OnInvoke = function(what: string, player: Player?): any
			if what == "Carry" and player then
				local root = rootOf(player)
				if not root then
					return "no root"
				end
				local rig = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
				rig.Name = "DownedDummy"
				local rr = rig:FindFirstChild("HumanoidRootPart") :: BasePart
				rr.Anchored = true
				rig:PivotTo(root.CFrame * CFrame.new(0, -1.5, -4) * CFrame.Angles(math.rad(90), 0, 0))
				rig.Parent = workspace
				local attrs: { [string]: any } = { Downed = os.time() + 30 }
				fake = {
					Name = "Dummy", DisplayName = "Dummy", UserId = -1, Character = rig,
					SetAttribute = function(_, k, v) attrs[k] = v end,
					GetAttribute = function(_, k) return attrs[k] end,
				}
				pickUp(player, fake)
				return "carried"
			elseif what == "Drop" and fake then
				RescueCarryService.Drop(fake)
				return "dropped"
			elseif what == "State" then
				local out = {}
				for carrier, p in carrying do
					local hum = humOf(carrier)
					table.insert(out, `{carrier.Name} carries {p.Name} speed={hum and hum.WalkSpeed}`)
				end
				local rr = fake and rootOf(fake)
				table.insert(out, `dummy anchored={rr and rr.Anchored} y={rr and math.floor(rr.Position.Y * 10) / 10}`)
				return table.concat(out, " | ")
			end
			return "?"
		end
		hook.Parent = game:GetService("ServerStorage")
	end
	-- Sprint (SurvivalService) sets WalkSpeed too: keep carriers slow; drop if the carrier died or drifted off.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		for carrier, player in carrying do
			local hum = humOf(carrier)
			local c = carried[player]
			if not hum or hum.Health <= 0 or not c or not c.weld.Parent then
				RescueCarryService.Drop(player)
			else
				local slow = StarterPlayer.CharacterWalkSpeed * RC.Speed
				if hum.WalkSpeed > slow then
					hum.WalkSpeed = slow
				end
			end
		end
	end)
end

return RescueCarryService
