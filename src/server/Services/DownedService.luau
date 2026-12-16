--!strict
-- Downed, not dead (brother A 2026-12-10: "die (waiting to get revived (icon shows in red and a skeleton) and if
-- somehow spawn back at base"; later: "can't move your body while dead so no home button ... exit button (to lobby)
-- and spectate button ... for another player instead of wait for help it would be revive ... for a random to revive
-- we need another item ... a shot that revives yourself ... you keep everything but food falls around you").
-- When your health runs out you don't die: you lie still on your back (root anchored, player attribute "Downed" = the
-- os.time() you go home by). Everyone sees a red glow and a red knocked-out badge (X eyes, dizzy stars) over you.
--   * A crewmate holds "Revive" on you: you stand up at DOWNED.ReviveHealth.
--   * Anyone else needs a 💊 Medkit to revive you (it is used up).
--   * A 💉 Revive Shot in your bag (very rare: one lies somewhere in town per server) lets you get up yourself.
--   * Nothing falls out while you are down. Only when you fully die (the timer runs out, or you Exit / leave while
--     down) does your sack drop as a "Lost sack" on that spot: anyone can take from it there for DEATH_BAG.Seconds,
--     then it is gone (brother A 2026-12-10: "can only loot bag of location where someone fully died at and within
--     certain time limit").
--   * After DOWNED.Seconds you wake up on your raft (RaftService moves every new character onto the crew raft).
-- The client turns its own Humanoid's Dead state off (only the character's owner can), so health 0 lands here.
-- Remotes.DownedRequest  client -> server: ("Shot") | ("Exit")   (checked: you are down; you have a shot)
--                        server -> client: ("Need", "Medkit") to a stranger who tried to revive without one
--                                          ("ExitFailed") when the trip to the lobby could not start (Studio)
-- Player attribute "ShotUse" = "Arm"/"Leg" while you give yourself the shot (Downed.client bends the arm).
-- Death, stim and Medkit rules (brother A queue 2026-12-11, docs/decisions.md):
--   * A 💊 Medkit in your bag means you never go down: it is used the moment you would fall (MedkitService).
--   * A stranger who revives you with their Medkit gets you up at MEDKIT_HEAL_TO (a crewmate's free help: ReviveHealth).
--   * The 💉 Revive Shot is our stim: after it you run faster for DOWNED.ShotBoostSeconds (player attribute
--     "StimUntil" = server time it ends; SurvivalService reads it for your walk / run speed).
--   * While someone holds Revive on you: player attributes "ReviveAt" (server time the hold began) and "ReviveBy"
--     (their name), so your own screen fills a ring (Downed.client).
-- Display-only attributes for the body moments (Downed.client): "UpHow" ("Crew"/"Medkit"/"Shot") + "UpAt" on the one
-- who got up, "HelpUpAt" on the helper, "Reviving" (the downed player's name) while a helper holds Revive.
-- Public: DownedService.IsDowned(player) -> boolean
--         DownedService.SelfRevive(player) -> boolean   (bought with Robux: ReceiptService; false = not down)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local MedkitService = require(script.Parent:WaitForChild("MedkitService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))

local DownedService = {}

local D = Config.DOWNED
local requestEvent: RemoteEvent
local downedAt: { [Player]: number } = {} -- os.clock() when they went down
local shotBusy: { [Player]: boolean } = {}
local downSpot: { [Player]: Vector3 } = {} -- where they fell (the lost sack lands here)

function DownedService.IsDowned(player: Player): boolean
	return downedAt[player] ~= nil
end

local function prompt(player: Player): ProximityPrompt?
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local p = root and root:FindFirstChild("RevivePrompt")
	return if p and p:IsA("ProximityPrompt") then p else nil
end

-- The red glow and the knocked-out badge over a downed player (made here so every player sees them).
local function setLook(player: Player, on: boolean)
	local c = player.Character
	if not c then
		return
	end
	local old = c:FindFirstChild("DownedGlow")
	if old then
		old:Destroy()
	end
	local head = c:FindFirstChild("Head")
	local oldTag = head and head:FindFirstChild("DownedTag")
	if oldTag then
		oldTag:Destroy()
	end
	if not on or not head then
		return
	end
	local glow = Instance.new("Highlight")
	glow.Name = "DownedGlow"
	glow.FillColor = Color3.fromRGB(220, 30, 30)
	glow.FillTransparency = 0.55
	glow.OutlineColor = Color3.fromRGB(255, 60, 60)
	glow.Parent = c
	-- The badge (boss 2026-12-13: "a better down emoji"): a red round badge with a cartoon knocked-out face (X eyes,
	-- a little "o" mouth, a plaster on the head) and dizzy stars. Studs + pixels size: readable far away, not huge up
	-- close. Downed.client adds the countdown ring around it (time left; green while a crewmate holds Revive) and the bob.
	local tag = Instance.new("BillboardGui")
	tag.Name = "DownedTag"
	tag.Size = UDim2.new(1.5, 44, 1.5, 44)
	tag.StudsOffset = Vector3.new(0, 3.6, 0)
	tag.AlwaysOnTop = false -- (always-on-top badges did not draw in testing)
	tag.MaxDistance = 300
	tag.LightInfluence = 0
	tag.ResetOnSpawn = false
	tag:SetAttribute("KeepBox", true) -- UiStyle: keep the drawn badge's boxes
	local function part(parent: Instance, name: string, size: UDim2, pos: UDim2, color: Color3, round: number?, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = size
		f.Position = pos
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = parent
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(round, 0)
			c.Parent = f
		end
		return f
	end
	local INK = Color3.fromRGB(24, 22, 28)
	local WHITE = Color3.new(1, 1, 1)
	local badge = part(tag, "Badge", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.5, 0.5), WHITE, 0.5, 4)
	local grad = Instance.new("UIGradient") -- glossy red, lighter on top
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 105, 95), Color3.fromRGB(200, 30, 35))
	grad.Parent = badge
	local rim = Instance.new("UIStroke")
	rim.Thickness = 3
	rim.Color = INK
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = badge
	part(badge, "Shine", UDim2.fromScale(0.5, 0.16), UDim2.fromScale(0.42, 0.17), WHITE, 0.5, 5).BackgroundTransparency = 0.55
	for _, x in { 0.32, 0.68 } do -- X eyes
		for _, r in { 45, -45 } do
			local bar = part(badge, "Eye", UDim2.fromScale(0.24, 0.07), UDim2.fromScale(x, 0.44), WHITE, 0.5, 6)
			bar.Rotation = r
		end
	end
	local mouth = part(badge, "Mouth", UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.5, 0.72), WHITE, 0.5, 6)
	part(mouth, "Inside", UDim2.fromScale(0.55, 0.55), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(120, 15, 25), 0.5, 7)
	local plaster = part(badge, "Plaster", UDim2.fromScale(0.42, 0.13), UDim2.fromScale(0.74, 0.16), Color3.fromRGB(255, 214, 160), 0.4, 8)
	plaster.Rotation = 35
	local ps = Instance.new("UIStroke")
	ps.Thickness = 1.5
	ps.Color = Color3.fromRGB(150, 100, 60)
	ps.Parent = plaster
	part(plaster, "Pad", UDim2.fromScale(0.3, 0.7), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(240, 240, 235), 0.2, 9)
	local stars = part(tag, "Stars", UDim2.fromScale(0.95, 0.95), UDim2.fromScale(0.5, 0.5), WHITE, nil, 10)
	stars.BackgroundTransparency = 1 -- Downed.client spins this so the stars circle the badge
	for i = 1, 3 do
		local a = math.rad(i * 120 - 90)
		local s = Instance.new("TextLabel")
		s.Name = "Star"
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Size = UDim2.fromScale(0.2, 0.2)
		s.Position = UDim2.fromScale(0.5 + 0.47 * math.cos(a), 0.5 + 0.47 * math.sin(a))
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.FredokaOne
		s.Text = "★"
		s.TextScaled = true
		s.TextColor3 = Color3.fromRGB(255, 225, 70)
		s.TextStrokeColor3 = INK
		s.TextStrokeTransparency = 0
		s.ZIndex = 10
		s.Parent = stars
	end
	tag.Parent = head
end

local function clear(player: Player)
	downedAt[player] = nil
	downSpot[player] = nil
	shotBusy[player] = nil
	player:SetAttribute("Downed", nil)
	player:SetAttribute("ShotUse", nil)
	player:SetAttribute("ReviveAt", nil)
	player:SetAttribute("ReviveBy", nil)
	player:SetAttribute("StimUntil", nil)
	for _, other in Players:GetPlayers() do -- a helper still kneeling over this player stops
		if other:GetAttribute("Reviving") == player.Name then
			other:SetAttribute("Reviving", nil)
		end
	end
	local p = prompt(player)
	if p then
		p.Enabled = false
	end
	setLook(player, false)
end

-- The lost sack: everything in the dead player's sack, on the spot where they fell, for DEATH_BAG.Seconds.
local bagFolder: Folder? = nil
local function dropLostSack(player: Player)
	local at = downSpot[player]
	downSpot[player] = nil
	local list = CarryService.GetSack(player)
	if not at or #list == 0 then
		return
	end
	CarryService.SetSack(player, {})
	if not bagFolder then
		local f = Instance.new("Folder")
		f.Name = "LostSacks"
		f.Parent = workspace
		bagFolder = f
	end
	local bag = Instance.new("Part")
	bag.Name = "LostSack"
	bag.Shape = Enum.PartType.Block
	bag.Size = Vector3.new(2.6, 2.4, 2.6)
	bag.Material = Enum.Material.Fabric
	bag.Color = Color3.fromRGB(150, 112, 70)
	bag.Anchored = true
	bag.CanCollide = false
	bag.CFrame = CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	bag:SetAttribute("Owner", player.UserId)
	local tie = Instance.new("Part")
	tie.Name = "Tie"
	tie.Shape = Enum.PartType.Cylinder
	tie.Size = Vector3.new(0.9, 1.1, 1.1)
	tie.Material = Enum.Material.Fabric
	tie.Color = Color3.fromRGB(120, 86, 52)
	tie.Anchored = true
	tie.CanCollide = false
	tie.CFrame = bag.CFrame * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90))
	tie.Parent = bag
	local tag = Instance.new("BillboardGui")
	tag.Name = "Tag"
	tag.Size = UDim2.fromOffset(150, 46)
	tag.StudsOffset = Vector3.new(0, 3, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 225, 120)
	label.TextStrokeTransparency = 0
	label.Parent = tag
	tag.Parent = bag
	local take = Instance.new("ProximityPrompt")
	take.ActionText = "Take"
	take.ObjectText = `{player.DisplayName}'s sack`
	take.HoldDuration = 0.4
	take.MaxActivationDistance = 10
	take.RequiresLineOfSight = false
	take.Parent = bag
	bag.Parent = bagFolder
	local left = list
	take.Triggered:Connect(function(who: Player)
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) or (root.Position - bag.Position).Magnitude > 12 or downedAt[who] then
			return
		end
		local e = table.remove(left, 1)
		if e then
			CarryService.Stash(who, e.item, e.amount)
		end
		if #left == 0 then
			bag:Destroy()
		end
	end)
	task.spawn(function()
		local endAt = os.clock() + Config.DEATH_BAG.Seconds
		while bag.Parent and os.clock() < endAt do
			label.Text = `💀 {#left} · {math.ceil(endAt - os.clock())}s`
			task.wait(1)
		end
		if bag.Parent then
			bag:Destroy()
		end
	end)
end

local function goHome(player: Player)
	if not downedAt[player] or player.Parent ~= Players then
		return
	end
	dropLostSack(player)
	clear(player)
	player:LoadCharacter() -- RaftService / CrewService put the new character on the crew raft
end

-- Lie on your back where you fell (the root is anchored so you can't move or be pushed).
local function lieDown(character: Model, root: BasePart)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), params)
	local y = if hit then hit.Position.Y + 0.6 else root.Position.Y - 1.5
	local yaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
	root.Anchored = true
	root.CFrame = CFrame.new(root.Position.X, y, root.Position.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(90), 0, 0)
end

local function down(player: Player, hum: Humanoid)
	if downedAt[player] then
		return
	end
	local at = os.clock()
	downedAt[player] = at
	player:SetAttribute("Downed", os.time() + D.Seconds)
	player:SetAttribute("Sprinting", nil)
	hum.Health = 1
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root and root:IsA("BasePart") then
		lieDown(character, root)
		downSpot[player] = root.Position
	end
	local p = prompt(player)
	if p then
		p.Enabled = true
	end
	setLook(player, true)
	task.delay(D.Seconds, function()
		if downedAt[player] == at then
			goHome(player)
		end
	end)
end

local function standUp(player: Player, hum: Humanoid, healthShare: number?)
	clear(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local look = root.CFrame.UpVector -- lying on the back: the body's "up" points where the head was
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
		root.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 2.4, 0), root.Position + Vector3.new(0, 2.4, 0) + flat)
		root.Anchored = false
	end
	hum.WalkSpeed = StarterPlayer.CharacterWalkSpeed
	hum.JumpPower = StarterPlayer.CharacterJumpPower
	hum.JumpHeight = StarterPlayer.CharacterJumpHeight
	hum.Health = math.max(hum.Health, hum.MaxHealth * (healthShare or D.ReviveHealth))
end

-- Bought self-revive (ReceiptService, Config.SELF_REVIVE_PRODUCT_ID): up at once, like a crewmate's help. False when
-- you are not down any more (the receipt then pays a few coins instead).
function DownedService.SelfRevive(player: Player): boolean
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not downedAt[player] or not hum then
		return false
	end
	player:SetAttribute("UpHow", "Crew") -- display only (Downed.client): the plain get-up
	player:SetAttribute("UpAt", workspace:GetServerTimeNow())
	standUp(player, hum)
	return true
end

-- 💉 the shot: a syringe in your arm or leg (random), a green burst, and you are up.
local function useShot(player: Player)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not downedAt[player] or shotBusy[player] or not (character and hum) then
		return
	end
	if InventoryService.Get(player, "ReviveShot") <= 0 or not InventoryService.Remove(player, "ReviveShot", 1) then
		return
	end
	shotBusy[player] = true
	local where = if math.random() < 0.5 then "Arm" else "Leg"
	player:SetAttribute("ShotUse", where)
	local limb = character:FindFirstChild(if where == "Arm" then "LeftUpperArm" else "RightUpperLeg")
		or character:FindFirstChild(if where == "Arm" then "Left Arm" else "Right Leg")
	local syringe: BasePart? = nil
	if limb and limb:IsA("BasePart") then
		local body = Instance.new("Part")
		body.Name = "ReviveSyringe"
		body.Shape = Enum.PartType.Cylinder
		body.Size = Vector3.new(1.2, 0.35, 0.35)
		body.Color = Color3.fromRGB(120, 255, 140)
		body.Material = Enum.Material.Neon
		body.CanCollide = false
		body.CanQuery = false
		body.Massless = true
		body.CFrame = limb.CFrame * CFrame.new(0.9, 0, 0)
		local needle = Instance.new("Part")
		needle.Size = Vector3.new(0.5, 0.08, 0.08)
		needle.Color = Color3.fromRGB(220, 225, 235)
		needle.Material = Enum.Material.Metal
		needle.CanCollide = false
		needle.CanQuery = false
		needle.Massless = true
		needle.CFrame = body.CFrame * CFrame.new(-0.8, 0, 0)
		local w1 = Instance.new("WeldConstraint")
		w1.Part0, w1.Part1 = body, needle
		w1.Parent = needle
		needle.Parent = body
		local w2 = Instance.new("WeldConstraint")
		w2.Part0, w2.Part1 = limb, body
		w2.Parent = body
		body.Parent = character
		syringe = body
	end
	task.delay(D.ShotSeconds, function()
		if syringe then
			local burst = Instance.new("ParticleEmitter")
			burst.Color = ColorSequence.new(Color3.fromRGB(120, 255, 140))
			burst.LightEmission = 1
			burst.Size = NumberSequence.new(0.6, 0)
			burst.Speed = NumberRange.new(6, 12)
			burst.SpreadAngle = Vector2.new(180, 180)
			burst.Lifetime = NumberRange.new(0.4, 0.7)
			burst.Parent = syringe
			burst:Emit(30)
			task.delay(0.8, function()
				syringe:Destroy()
			end)
		end
		if downedAt[player] and player.Character == character then
			player:SetAttribute("UpHow", "Shot") -- display only (Downed.client): the stim get-up
			player:SetAttribute("UpAt", workspace:GetServerTimeNow())
			standUp(player, hum)
			-- the stim: a short burst of speed, with a green trail so everyone sees it (SurvivalService sets the speed)
			player:SetAttribute("StimUntil", workspace:GetServerTimeNow() + D.ShotBoostSeconds)
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				local trail = Instance.new("ParticleEmitter")
				trail.Name = "StimTrail"
				trail.Color = ColorSequence.new(Color3.fromRGB(120, 255, 140))
				trail.LightEmission = 1
				trail.Size = NumberSequence.new(0.5, 0)
				trail.Speed = NumberRange.new(0.5, 1.5)
				trail.Lifetime = NumberRange.new(0.4, 0.7)
				trail.Rate = 18
				trail.Parent = root
				task.delay(D.ShotBoostSeconds, function()
					trail:Destroy()
				end)
			end
			SurvivalService.RefreshSpeed(player)
			task.delay(D.ShotBoostSeconds + 0.1, function()
				if player.Parent == Players then
					SurvivalService.RefreshSpeed(player)
				end
			end)
		end
	end)
end

local function onCharacter(player: Player, character: Model)
	clear(player)
	local hum = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (hum and hum:IsA("Humanoid") and root and root:IsA("BasePart")) then
		return
	end
	local p = Instance.new("ProximityPrompt")
	p.Name = "RevivePrompt"
	p.ActionText = "Revive"
	p.ObjectText = player.DisplayName
	p.HoldDuration = D.ReviveHold
	p.MaxActivationDistance = D.ReviveReach
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = root
	-- Your own screen fills a ring while someone holds Revive on you (Downed.client).
	-- Co-op world rule (2026-12-16): ANY survivor in the 25-player server can revive any downed player!
	p.PromptButtonHoldBegan:Connect(function(helper: Player)
		if downedAt[player] and helper ~= player and not downedAt[helper] and player.Character == character then
			player:SetAttribute("ReviveAt", workspace:GetServerTimeNow())
			player:SetAttribute("ReviveBy", helper.DisplayName)
			helper:SetAttribute("Reviving", player.Name) -- display only: the helper kneels (Downed.client)
		end
	end)
	p.PromptButtonHoldEnded:Connect(function(helper: Player)
		if player:GetAttribute("ReviveBy") == helper.DisplayName then
			player:SetAttribute("ReviveAt", nil)
			player:SetAttribute("ReviveBy", nil)
		end
		if helper:GetAttribute("Reviving") == player.Name then
			helper:SetAttribute("Reviving", nil)
		end
	end)
	p.Triggered:Connect(function(helper: Player)
		local hc = helper.Character
		local hr = hc and hc:FindFirstChild("HumanoidRootPart")
		if helper == player or not downedAt[player] or downedAt[helper] or player.Character ~= character
			or not (hr and hr:IsA("BasePart")) or (hr.Position - root.Position).Magnitude > D.ReviveReach + 4 then
			return
		end
		helper:SetAttribute("HelpUpAt", workspace:GetServerTimeNow())
		if not CrewService.AreCrewmates(helper, player) then
			-- Good Samaritan Co-op Revive: any stranger can help you up! If they have a Medkit, it heals higher.
			local usedMedkit = InventoryService.Get(helper, "Medkit") > 0 and InventoryService.Remove(helper, "Medkit", 1)
			if usedMedkit then
				MedkitService.ShowUse(helper)
				player:SetAttribute("UpHow", "Medkit")
				player:SetAttribute("UpAt", workspace:GetServerTimeNow())
				standUp(player, hum, Config.MEDKIT_HEAL_TO / 100)
			else
				player:SetAttribute("UpHow", "Crew")
				player:SetAttribute("UpAt", workspace:GetServerTimeNow())
				standUp(player, hum)
			end
			-- Good Samaritan reward (throttled per helper so it cannot be farmed)
			local now = os.clock()
			local lastBonus = helper:GetAttribute("LastCoopReviveAt")
			if typeof(lastBonus) ~= "number" or now - lastBonus >= 30 then
				helper:SetAttribute("LastCoopReviveAt", now)
				InventoryService.Add(helper, "Coins", if usedMedkit then 25 else 15)
				if InventoryService.HasRoom(helper, "Scrap") then
					InventoryService.Add(helper, "Scrap", 1)
				end
			end
			return
		end
		player:SetAttribute("UpHow", "Crew")
		player:SetAttribute("UpAt", workspace:GetServerTimeNow())
		standUp(player, hum)
	end)
	hum.HealthChanged:Connect(function(h: number)
		if h < 1 and player.Character == character then
			-- Test-only no-death (brother A 2026-12-13: "infinite health to test things that kill it"): in a Studio
			-- test window with workspace attribute TestNoDeath = true, a hit that would put you down fills your health
			-- back up instead, so a whole boss fight can be watched to the end. Damage, hit reactions and warnings all
			-- still happen. IsStudio() is false on every live server, and no remote sets this attribute.
			if RunService:IsStudio() and workspace:GetAttribute("TestNoDeath") == true and not downedAt[player] then
				hum.Health = hum.MaxHealth
				print("[TestNoDeath] " .. player.Name .. " would have gone down")
				return
			end
			if downedAt[player] then
				hum.Health = 1 -- already down: hits can't finish you, the timer sends you home
			else
				-- A Medkit in your bag picks you right back up instead (it may already have, from Health = 1).
				hum.Health = 1
				MedkitService.Save(player, hum, 0)
				if hum.Health > 1 then
					return
				end
				down(player, hum)
			end
		end
	end)
	hum.Died:Connect(function()
		if player.Character == character then
			clear(player)
		end
	end)
end

-- The one 💉 Revive Shot of this server: lying somewhere in a crew's town, glowing green. Taken = gone for good.
local shotPlaced = false
local function placeShot()
	if shotPlaced then
		return
	end
	local rafts = workspace:FindFirstChild("Rafts")
	local list = rafts and rafts:GetChildren() or {}
	if #list == 0 then
		return
	end
	local raft = list[math.random(1, #list)]
	local town = Places.TownOf(raft)
	local places = Places.List()
	if not town or #places == 0 then
		return
	end
	shotPlaced = true
	local e = places[math.random(1, #places)]
	local centre = town + Places.Offset(e.Bearing, e.Distance)
	local a = math.random() * math.pi * 2
	local spot = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(10, 40)
	local params = RaycastParams.new()
	params.IgnoreWater = true
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { rafts :: Instance }
	local hit = workspace:Raycast(spot + Vector3.new(0, 300, 0), Vector3.new(0, -400, 0), params)
	local y = math.max(if hit then hit.Position.Y else 0, Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET) + 1.2

	local case = Instance.new("Part")
	case.Name = "ReviveShot"
	case.Anchored = true
	case.CanCollide = false
	case.Size = Vector3.new(1.8, 1, 1.2)
	case.Color = Color3.fromRGB(245, 245, 250)
	case.Material = Enum.Material.SmoothPlastic
	case.CFrame = CFrame.new(spot.X, y, spot.Z)
	local top = Instance.new("SurfaceGui")
	top.Face = Enum.NormalId.Top
	top.Parent = case
	local cross = Instance.new("TextLabel")
	cross.Size = UDim2.fromScale(1, 1)
	cross.BackgroundTransparency = 1
	cross.TextScaled = true
	cross.TextColor3 = Color3.fromRGB(60, 200, 90)
	cross.Text = "✚"
	cross.Parent = top
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(120, 255, 140)
	glow.Range = 14
	glow.Brightness = 3
	glow.Parent = case
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(case, Color3.fromRGB(140, 255, 160), true) -- rare: mist + sparkles
	local take = Instance.new("ProximityPrompt")
	take.ActionText = "Take"
	take.ObjectText = "💉 Revive Shot"
	take.HoldDuration = 0.4
	take.MaxActivationDistance = 10
	take.RequiresLineOfSight = false
	take.Parent = case
	take.Triggered:Connect(function(player: Player)
		if not case.Parent or downedAt[player] then
			return
		end
		if InventoryService.Add(player, "ReviveShot", 1) > 0 then
			case:Destroy()
		end
	end)
	case.Parent = workspace
end

function DownedService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "DownedRequest"
	requestEvent.Parent = remotes
end

function DownedService.Start()
	requestEvent.OnServerEvent:Connect(function(player: Player, action: any)
		if not downedAt[player] then
			return
		end
		if action == "Shot" then
			useShot(player)
		elseif action == "Exit" then
			-- To the lobby: a fresh server's Dock (your crew keeps your seat for a while; RejoinService).
			dropLostSack(player) -- you gave up: that is a full death
			task.spawn(function()
				local ok = pcall(function()
					TeleportService:TeleportAsync(game.PlaceId, { player })
				end)
				if not ok and player.Parent == Players then
					requestEvent:FireClient(player, "ExitFailed")
				end
			end)
		end
	end)
	local function added(player: Player)
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if downedAt[player] then
			dropLostSack(player) -- left while down: a full death
		end
		downSpot[player] = nil
		downedAt[player] = nil
		shotBusy[player] = nil
	end)
	-- The server's one Revive Shot appears a little after the first raft is out.
	task.spawn(function()
		local rafts = workspace:WaitForChild("Rafts")
		while not shotPlaced do
			task.wait(D.ShotAppearsAfter)
			if math.random() < D.ShotChance then
				placeShot()
			elseif #rafts:GetChildren() > 0 then
				shotPlaced = true -- this server has none (very rare)
			end
		end
	end)
end

return DownedService
