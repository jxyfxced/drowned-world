--!strict
-- Player safety net (boss phone test 2026-12-13: "outer space or keep falling make restrictions from going thru things
-- for all living things too"). Config.PLAYER_SAFETY. The server watches every player's body:
--   * a solid spot: every SafeEvery seconds, if you stand on a floor above the sea line (a raft, a boat deck, a dock,
--     land), that spot is noted, kept relative to the part under you (a raft or boat that moves takes it along);
--   * put back: under the bottom of the sea-floor sand, far up in the sky, or falling fast for FallSeconds -> your body
--     goes back to the last solid spot (else your raft's spawn spot), standing still. No death, nothing lost.
-- Skipped in cutscenes, while seated, while down, and in the lobby's own checks (the Dock has its own floor).
-- Public: PlayerSafetyService.SafeSpot(player): CFrame? (where a put-back would go) and
--         PlayerSafetyService.PutBack(player): boolean (other services may use it after moving a player).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local RaftService = require(script.Parent:WaitForChild("RaftService")) :: any

local P = Config.PLAYER_SAFETY
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local LOW_Y = SURFACE - Config.LOOK_WATER_DEPTH - Config.LOOK_SEABED_THICK - P.Below
local HIGH_Y = SURFACE + P.Above

local PlayerSafetyService = {}

type Safe = { part: BasePart?, offset: CFrame, at: CFrame }
local safe: { [Player]: Safe } = {}
local lastSafeAt: { [Player]: number } = {}
local fallingSince: { [Player]: number } = {}
local lastPutBack: { [Player]: number } = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
params.RespectCanCollide = true

local function characters(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- Where a put-back would go: the last solid spot (moved along with its part), else the raft's spawn spot.
function PlayerSafetyService.SafeSpot(player: Player): CFrame?
	local s = safe[player]
	if s then
		local part = s.part
		if part and part.Parent and part:IsDescendantOf(Workspace) then
			return part.CFrame * s.offset
		elseif not part then
			return s.at -- terrain land: a fixed spot
		end
	end
	local ok, cf = pcall(RaftService.SpawnCFrame, player)
	if ok and typeof(cf) == "CFrame" then
		return cf
	end
	return nil
end

function PlayerSafetyService.PutBack(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not char or not hum or not root or hum.Health <= 0 then
		return false
	end
	local now = os.clock()
	if now - (lastPutBack[player] or -math.huge) < P.Cooldown then
		return false
	end
	local spot = PlayerSafetyService.SafeSpot(player)
	if not spot then
		local spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		spot = if spawn then spawn.CFrame + Vector3.new(0, 3, 0) else nil
	end
	if not spot then
		return false
	end
	lastPutBack[player] = now
	fallingSince[player] = nil
	-- keep the facing flat, lift a little so the feet land on the floor
	local pos = spot.Position + Vector3.new(0, 0.5, 0)
	local look = spot.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local cf = if flat.Magnitude > 0.01 then CFrame.lookAt(pos, pos + flat) else CFrame.new(pos)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
	char:PivotTo(cf)
	player:SetAttribute("PutBackAt", Workspace:GetServerTimeNow())
	return true
end

-- Notes the spot under you if it is a solid floor above the sea line.
local function noteSafe(player: Player, hum: Humanoid, root: BasePart)
	if hum.SeatPart ~= nil or hum:GetState() == Enum.HumanoidStateType.Freefall then
		return
	end
	if root.AssemblyLinearVelocity.Magnitude > 40 then
		return
	end
	params.FilterDescendantsInstances = characters()
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -P.SafeRay, 0), params)
	if not hit or hit.Normal.Y < 0.7 or hit.Position.Y < SURFACE - 0.5 then
		return
	end
	if hit.Material == Enum.Material.Water then
		return
	end
	local standY = root.Position.Y - hit.Position.Y -- the root's height over this floor right now
	local at = CFrame.new(hit.Position + Vector3.new(0, standY, 0)) * root.CFrame.Rotation
	local inst = hit.Instance
	if inst:IsA("BasePart") and inst ~= Workspace.Terrain then
		safe[player] = { part = inst, offset = inst.CFrame:ToObjectSpace(at), at = at }
	else
		safe[player] = { part = nil, offset = CFrame.identity, at = at }
	end
end

local function check(player: Player, now: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not hum or not root or hum.Health <= 0 then
		fallingSince[player] = nil
		return
	end
	if player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("Downed") ~= nil or hum.SeatPart ~= nil
		or root.Anchored then
		fallingSince[player] = nil
		return
	end
	local y = root.Position.Y
	local vy = root.AssemblyLinearVelocity.Y
	local lost = y < LOW_Y or y > HIGH_Y or y ~= y
	if vy < -P.FallSpeed then
		local since = fallingSince[player]
		if not since then
			fallingSince[player] = now
		elseif now - since >= P.FallSeconds then
			lost = true
		end
	else
		fallingSince[player] = nil
	end
	if lost then
		PlayerSafetyService.PutBack(player)
		return
	end
	if now - (lastSafeAt[player] or 0) >= P.SafeEvery then
		lastSafeAt[player] = now
		noteSafe(player, hum, root)
	end
end

function PlayerSafetyService.Init()
	Players.PlayerRemoving:Connect(function(p)
		safe[p] = nil
		lastSafeAt[p] = nil
		fallingSince[p] = nil
		lastPutBack[p] = nil
	end)
end

function PlayerSafetyService.Start()
	task.spawn(function()
		while true do
			task.wait(P.Tick)
			local now = os.clock()
			for _, p in Players:GetPlayers() do
				local ok, err = pcall(check, p, now)
				if not ok then
					warn("[PlayerSafety]", err)
				end
			end
		end
	end)
end

return PlayerSafetyService
