--!strict
-- Old Toot's fight on this screen (OldTootService; Config OLD_TOOT). Name + health bar: BossBar.client; red warnings
-- and wake rings: BossLife.client. This script: the Blender tug look over his server box (BLENDER_MODELS.OldToot via
-- BlenderSkin; until it loads the server's plain-part tug shows), its pose / clip per move and mood, the horn, the
-- "hit the glowing stack" hint, and the hit request (V, a click/tap on the stack, or the mobile Hit button through
-- HudBus "TootHit"). The server checks everything; this only shows and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local C = Config.OLD_TOOT
if not C or not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("OldToot") :: RemoteEvent
local toots = workspace:WaitForChild("OldToots")
local rafts = workspace:WaitForChild("Rafts")

local gui = Instance.new("ScreenGui")
gui.Name = "OldToot"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -150)
hint.Size = UDim2.fromOffset(420, 40)
hint.BackgroundTransparency = 1
hint.TextColor3 = Color3.fromRGB(255, 210, 80)
hint.TextStrokeTransparency = 0.2
hint.Font = Enum.Font.FredokaOne
hint.TextSize = 28
hint.Text = if HudBus.IsTouch() then "Hit the glowing stack!" else "V: hit the glowing stack!"
hint.Visible = false
hint.Parent = gui

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 110)
toast.Size = UDim2.fromOffset(520, 40)
toast.BackgroundTransparency = 1
toast.TextColor3 = Color3.fromRGB(255, 255, 255)
toast.TextStrokeTransparency = 0.2
toast.Font = Enum.Font.FredokaOne
toast.TextSize = 24
toast.TextWrapped = true
toast.Visible = false
toast.Parent = gui

local function show(text: string, seconds: number)
	toast.Text = text
	toast.Visible = true
	task.delay(seconds, function()
		if toast.Text == text then
			toast.Visible = false
		end
	end)
end

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function myToot(): Model?
	local name = crewRaftName()
	local m = name and toots:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

local function openStack(m: Model?): BasePart?
	local s = m and m:FindFirstChild("StackTop")
	return if s and s:IsA("BasePart") and s:GetAttribute("Open") == true then s else nil
end

-- The look ---------------------------------------------------------------------------------------------------------

type Look = { skin: BlenderSkin.Skin?, tryAt: number, lastHp: number?, hitAt: number, hideAt: number }
local looks: { [Model]: Look } = {}
local MOOD_LEN = { Taunt = Config.BOSS_LIFE.TauntSeconds, Roar = Config.BOSS_LIFE.RoarSeconds, Stagger = Config.BOSS_LIFE.Combo.StaggerSeconds }

local function trySkin(m: Model, l: Look, now: number)
	if l.skin or now < l.tryAt or not C.Look then
		return
	end
	l.tryAt = now + 1
	local body = m:FindFirstChild("Body")
	if not (body and body:IsA("BasePart")) then
		return
	end
	local turn = CFrame.Angles(0, math.rad(C.LookTurn or 0), 0)
	local skin = BlenderSkin.Attach(C.Look, body, body.CFrame, body.CFrame * turn, C.Size, nil)
	if not skin then
		return
	end
	l.skin = skin
end

-- Under the Blender tug the plain-part pieces hide (looked at again each second: pieces can stream in late).
local function hidePieces(m: Model, l: Look, now: number)
	if not l.skin or now < l.hideAt then
		return
	end
	l.hideAt = now + 1
	-- the server's stack light, softer on this screen: full strength it washes the red hull out to orange
	local stack = m:FindFirstChild("StackTop")
	local light = stack and stack:FindFirstChildOfClass("PointLight")
	if light and light.Range > 7 then
		light.Range, light.Brightness = 7, 0.9
	end
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("TootLook") == true and d.LocalTransparencyModifier ~= 1 then
			d.LocalTransparencyModifier = 1
		end
	end
end

-- Server state -> the skin: a clip per move / mood when the Blender tug has them (OLD_TOOT.Clips), else BoneRig states.
local function drive(m: Model, l: Look, now: number)
	local skin = l.skin
	if not skin then
		return
	end
	local snow = workspace:GetServerTimeNow()
	local state = m:GetAttribute("State")
	local mood = m:GetAttribute("Mood")
	local moodAt = m:GetAttribute("MoodAt")
	local attack = m:GetAttribute("Attack")
	local attackAt = m:GetAttribute("AttackAt")
	local tell = (m:GetAttribute("AttackTell") :: number?) or 1.4
	local mt = if typeof(moodAt) == "number" then snow - moodAt else math.huge
	local at = if typeof(attackAt) == "number" then snow - attackAt else math.huge
	local params: { [string]: any } = { hitAt = l.hitAt }
	local s = "Idle"
	local clips = C.Clips :: any
	if state == "Won" then
		s = "Beaten"
		params.clip, params.clipKey = "Death", "Death"
	elseif typeof(mood) == "string" and mt < (MOOD_LEN[mood] or 0) and mt <= at then
		s = "Tell"
		local c = clips.Moods[mood]
		if c then
			params.clip, params.clipKey = c, mood .. tostring(moodAt)
		end
	elseif typeof(attack) == "string" and at < tell + 1 then
		s = if at < tell then "Tell" else "Attack"
		params.attackAt = if at >= tell then (attackAt :: number) + tell else nil
		local mv = clips.Moves[attack]
		if mv then
			params.clip, params.clipKey, params.clipSpeed = mv.Clip, attack .. tostring(attackAt), (mv.Strike or tell) / tell
		end
	elseif now - l.hitAt < 0.45 then
		params.clip, params.clipKey = "Hit", "Hit" .. tostring(l.hitAt)
	elseif state == "Fight" and openStack(m) and clips.Open then
		params.clip, params.clipKey = clips.Open, "Open" -- out of puff while his stack glows (a loop)
	elseif state == "Sleep" then
		params.clip, params.clipKey = "Idle", "Idle"
	end
	if params.clip and not (skin.clips and (skin.clips :: any)[params.clip]) then
		params.clip = nil -- no such clip on this skin: BoneRig poses it
	end
	local body = m:FindFirstChild("Body") :: BasePart?
	BlenderSkin.Drive(skin, s, now, params, if body then body.CFrame else CFrame.identity)
end

local function dropLook(m: Model)
	local l = looks[m]
	if not l then
		return
	end
	looks[m] = nil
	if l.skin then
		l.skin.model:Destroy()
	end
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for _, m in toots:GetChildren() do
		if m:IsA("Model") then
			local l = looks[m]
			if not l then
				l = { skin = nil, tryAt = 0, lastHp = nil, hitAt = -100, hideAt = 0 }
				looks[m] = l
				m.Destroying:Connect(function()
					dropLook(m)
				end)
			end
			local look = l :: Look
			local hp = m:GetAttribute("Health")
			if typeof(hp) == "number" then
				if look.lastHp and hp < look.lastHp then
					look.hitAt = now
				end
				look.lastHp = hp
			end
			trySkin(m, look, now)
			hidePieces(m, look, now)
			drive(m, look, now)
		end
	end
	for m in looks do
		if not m.Parent then
			dropLook(m)
		end
	end
	local t = myToot()
	hint.Visible = t ~= nil and t:GetAttribute("State") == "Fight" and openStack(t) ~= nil
end)

-- Hitting ----------------------------------------------------------------------------------------------------------

local function tryHit(): boolean
	local t = myToot()
	if t and openStack(t) then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		remote:FireServer("Hit")
		return true
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		tryHit()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local stack = openStack(myToot())
		local cam = workspace.CurrentCamera
		if stack and cam then
			local p, on = cam:WorldToViewportPoint(stack.Position)
			if on and (Vector2.new(p.X, p.Y) - Vector2.new(input.Position.X, input.Position.Y)).Magnitude < 80 then
				tryHit()
			end
		end
	end
end)

HudBus.RegisterAction("TootHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

local REASONS: { [string]: string } = {
	["too far"] = "Get closer to his stack!",
	["closed"] = "Wait for the glow!",
	["dead"] = "You can't fight now",
}

remote.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local root = Config.PLAYER_KNOCKBACK and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = a
		end
	elseif action == "Honk" and typeof(a) == "Vector3" then
		Audio.Play("Horn", a, 0.8) -- his big TOOOT (lower than Captain Lou's)
	elseif action == "Hit" then
		if a ~= true and typeof(b) == "string" and REASONS[b] then
			show(REASONS[b], 1.5)
		end
	elseif action == "Won" and typeof(a) == "string" then
		Audio.Play("Horn", nil, 1.3) -- a sad little toot
		show(a, 6)
	end
end)
