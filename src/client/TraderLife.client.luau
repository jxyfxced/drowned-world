--!strict
-- Captain Lou says hello (row 20 B part: trader animations + horn). Looks only, on each client: when you come near
-- a swap boat (workspace.Traders, built by TraderService), the boat toots its horn once and Lou waves; while you stay
-- close he turns to face you, and when you leave he turns back to the raft. The server still decides every sale
-- (CampService); this script never fires a remote. Tunables: Config.TRADER_LIFE, sound Config.AUDIO_SFX.Horn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local C = Config.TRADER_LIFE
local player = Players.LocalPlayer

type State = { home: CFrame, near: boolean, last: number, track: AnimationTrack? }
local states: { [Model]: State } = {}
-- boats that already said hello this run: later hellos are a wave, the horn only now and then (C.HornAgain; a/npc-voices)
local greeted: { [string]: boolean } = {}
local rng = Random.new()

local function wave(lou: Model, s: State)
	local hum = lou:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if not s.track then
		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = hum
		end
		local anim = Instance.new("Animation")
		anim.AnimationId = C.WaveAnim
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(anim)
		end)
		if not ok then
			return
		end
		s.track = track
	end
	local track = s.track :: AnimationTrack
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false -- Roblox's wave emote loops by itself: one wave, then back to standing
	track:Play(0.2)
end

RunService.Heartbeat:Connect(function(dt: number)
	local traders = workspace:FindFirstChild("Traders")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not traders then
		return
	end
	local now = os.clock()
	for _, boat in traders:GetChildren() do
		local lou = boat:FindFirstChild("Trader")
		if not (lou and lou:IsA("Model")) or lou:GetAttribute("Away") == true then
			continue -- away on a sea event (SeaEventsMoreService LouStuck): don't put him back at the counter
		end
		-- Sailing in or out, or away trading (TraderService TRADER_VISIT): leave him be, and take his spot again when
		-- he's moored (the server puts the boat back exactly where it was).
		if boat:GetAttribute("Away") ~= nil then
			states[lou] = nil
			continue
		end
		local s = states[lou]
		if not s then
			s = { home = lou:GetPivot(), near = false, last = -math.huge, track = nil }
			states[lou] = s
			lou.Destroying:Once(function()
				states[lou] = nil
			end)
		end
		local st = s :: State
		local d = if root then (root.Position - st.home.Position).Magnitude else math.huge
		if not st.near and d <= C.HelloRange then
			st.near = true
			if now - st.last >= C.Cooldown then
				st.last = now
				if not greeted[boat.Name] or rng:NextNumber() < (C.HornAgain or 0.2) then
					Audio.Play("Horn", st.home.Position)
				end
				greeted[boat.Name] = true
				wave(lou, st)
			end
		elseif st.near and d > C.LeaveRange then
			st.near = false
		end
		-- Turn (yaw only) toward you, or back to his place behind the counter.
		local goal = st.home
		if root and d <= C.TurnRange then
			local at = st.home.Position
			local to = Vector3.new(root.Position.X, at.Y, root.Position.Z)
			if (to - at).Magnitude > 0.5 then
				goal = CFrame.lookAt(at, to)
			end
		end
		local cur = lou:GetPivot()
		local a = math.min(1, dt * C.TurnSpeed)
		local next = cur:Lerp(goal, a)
		if (next.LookVector - cur.LookVector).Magnitude > 1e-4 then
			lou:PivotTo(CFrame.new(st.home.Position) * next.Rotation)
		end
	end
end)
