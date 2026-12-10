--!strict
-- Downed, not dead (brother A 2026-12-10: "die (waiting to get revived (icon shows in red and a skeleton) and if
-- somehow spawn back at base"). When your health runs out you don't die: you fall down and crawl (player attribute
-- "Downed" = the os.time() you go home by). Everyone sees a red skull over you (Downed.client); a friend holds
-- "Help up" on you to stand you up. After Config.DOWNED.RespawnButtonAfter seconds your own big "Home" button
-- respawns you on your raft; after DOWNED.Seconds it happens by itself (RaftService moves every new character onto
-- the crew raft).
-- The client turns its own Humanoid's Dead state off (only the character's owner can), so health 0 lands here.
-- If that script isn't running yet, the normal death and respawn still happen.
-- Remotes.DownedRequest  client -> server: ("Home")   (checked: you are down, and long enough)
-- Public: DownedService.IsDowned(player) -> boolean

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DownedService = {}

local D = Config.DOWNED
local requestEvent: RemoteEvent
local downedAt: { [Player]: number } = {} -- os.clock() when they went down

function DownedService.IsDowned(player: Player): boolean
	return downedAt[player] ~= nil
end

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h
end

local function prompt(player: Player): ProximityPrompt?
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local p = root and root:FindFirstChild("RevivePrompt")
	return if p and p:IsA("ProximityPrompt") then p else nil
end

-- The red glow and the red 💀 badge over a downed player (made here so every player sees them).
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
	local tag = Instance.new("BillboardGui")
	tag.Name = "DownedTag"
	tag.Size = UDim2.fromScale(2.6, 2.6)
	tag.StudsOffset = Vector3.new(0, 3.4, 0)
	tag.AlwaysOnTop = false -- (always-on-top badges did not draw in testing)
	tag.MaxDistance = 300
	tag.LightInfluence = 0
	tag:SetAttribute("KeepBox", true) -- UiStyle: keep the red round badge behind the skull
	local bg = Instance.new("TextLabel")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(210, 35, 35)
	bg.BackgroundTransparency = 0
	bg.TextScaled = true
	bg.Text = "💀"
	bg.Parent = tag
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = bg
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Color = Color3.new(1, 1, 1)
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Parent = bg
	tag.Parent = head
end

local function clear(player: Player)
	downedAt[player] = nil
	player:SetAttribute("Downed", nil)
	local p = prompt(player)
	if p then
		p.Enabled = false
	end
	setLook(player, false)
end

local function goHome(player: Player)
	if not downedAt[player] or player.Parent ~= Players then
		return
	end
	clear(player)
	player:LoadCharacter() -- RaftService / CrewService put the new character on the crew raft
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
	hum.WalkSpeed = D.CrawlSpeed
	hum.JumpPower = 0
	hum.JumpHeight = 0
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

local function standUp(player: Player, hum: Humanoid)
	clear(player)
	hum.WalkSpeed = StarterPlayer.CharacterWalkSpeed
	hum.JumpPower = StarterPlayer.CharacterJumpPower
	hum.JumpHeight = StarterPlayer.CharacterJumpHeight
	hum.Health = math.max(hum.Health, hum.MaxHealth * D.ReviveHealth)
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
	p.ActionText = "Help up"
	p.ObjectText = player.DisplayName
	p.HoldDuration = D.ReviveHold
	p.MaxActivationDistance = D.ReviveReach
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = root
	p.Triggered:Connect(function(helper: Player)
		local hc = helper.Character
		local hr = hc and hc:FindFirstChild("HumanoidRootPart")
		if helper == player or not downedAt[player] or downedAt[helper] or player.Character ~= character
			or not (hr and hr:IsA("BasePart")) or (hr.Position - root.Position).Magnitude > D.ReviveReach + 4 then
			return
		end
		standUp(player, hum)
	end)
	hum.HealthChanged:Connect(function(h: number)
		if h < 1 and player.Character == character then
			if downedAt[player] then
				hum.Health = 1 -- already down: hits can't finish you, the timer sends you home
			else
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
		local at = downedAt[player]
		if action == "Home" and at and os.clock() - at >= D.RespawnButtonAfter - 0.5 then
			goHome(player)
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
		downedAt[player] = nil
	end)
end

return DownedService
