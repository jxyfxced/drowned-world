--!strict
-- Deck footsteps (tasks.md row 31 gap list, B-AI 2026-12-10). Sound only, nothing sent to the server.
-- Every player near your camera makes a step sound each few studs they walk, picked from what is under their feet
-- (Config FOOTSTEPS.Materials: wood raft, metal, concrete, sand/grass, shallow water). Roblox's own plain "Running"
-- loop is muted so the two never play together. Swimming, climbing, jumping and sitting make no steps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any

local player = Players.LocalPlayer

local CFG = (Config :: any).FOOTSTEPS
if not CFG or not CFG.Enabled then
	return
end

local WALKING: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
}

type Track = {
	root: BasePart,
	humanoid: Humanoid,
	sound: Sound, -- one Sound per character, on the root (3D, follows them)
	walked: number,
	last: Vector3,
	pick: number,
}

local tracks: { [Model]: Track } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

-- Which sound set the feet are on.
local function surface(track: Track): string?
	local humanoid = track.humanoid
	local floor = humanoid.FloorMaterial
	if floor == Enum.Material.Air then
		return nil
	end
	local material = floor
	-- FloorMaterial of other players can lag; a short ray down settles it (and finds shallow terrain water).
	rayParams.FilterDescendantsInstances = { track.root.Parent :: Instance }
	local down = humanoid.HipHeight + track.root.Size.Y / 2 + 1.5
	local hit = workspace:Raycast(track.root.Position, Vector3.new(0, -down, 0), rayParams)
	if hit then
		material = hit.Material
	end
	local setName = CFG.Materials[material.Name] or CFG.Default
	if (setName == "Wood" or setName == "Stone") and player:GetAttribute("StormNight") == true then
		local wet = CFG.Sets and CFG.Sets.Wet
		if wet and wet.Ids and #wet.Ids > 0 then
			return "Wet"
		end
	end
	return setName
end

local function playStep(track: Track, setName: string)
	local set = CFG.Sets[setName]
	if not set then
		return
	end
	local ids = set.Ids :: { string }
	-- a random one, never the same twice in a row
	local n = #ids > 1 and math.random(1, #ids - 1) or 1
	track.pick = (#ids > 1 and n >= track.pick) and n + 1 or n
	local s = track.sound
	s.SoundId = ids[track.pick]
	s.Volume = CFG.Volume * (set.Volume or 1)
	s.PlaybackSpeed = (set.Pitch or 1) * (0.92 + math.random() * 0.16)
	s.TimePosition = 0
	s:Play()
end

local function muteRunning(root: BasePart)
	local function mute(child: Instance)
		if child:IsA("Sound") and child.Name == "Running" then
			child.Volume = 0
		end
	end
	for _, c in root:GetChildren() do
		mute(c)
	end
	root.ChildAdded:Connect(mute)
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not (humanoid and root) or not character.Parent then
		return
	end
	muteRunning(root)
	local sound = Instance.new("Sound")
	sound.Name = "Footstep"
	sound.RollOffMinDistance = 6
	sound.RollOffMaxDistance = 60
	sound.SoundGroup = Audio.Group("Sfx")
	sound.Parent = root
	tracks[character] = {
		root = root,
		humanoid = humanoid,
		sound = sound,
		walked = 0,
		last = root.Position,
		pick = 0,
	}
	character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			tracks[character] = nil
		end
	end)
end

local function onPlayer(player: Player)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)
end
for _, p in Players:GetPlayers() do
	onPlayer(p)
end
Players.PlayerAdded:Connect(onPlayer)

RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position or Vector3.zero
	for character, track in tracks do
		local root, humanoid = track.root, track.humanoid
		local pos = root.Position
		local moved = Vector3.new(pos.X - track.last.X, 0, pos.Z - track.last.Z).Magnitude
		track.last = pos
		local flat = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
		-- (MoveDirection is not sent for other players, so speed over the ground decides.)
		local walking = humanoid.Health > 0
			and WALKING[humanoid:GetState()] == true
			and flat >= CFG.MinSpeed
			and not humanoid.Sit
		if not walking or moved > 20 or (pos - eye).Magnitude > CFG.HearRange then
			track.walked = 0 -- teleports and far players reset, so the first step comes a stride later
			continue
		end
		track.walked += moved
		local speedShare = math.clamp((humanoid.WalkSpeed - 16) / 10, 0, 1) -- sprint = longer strides
		local stride = CFG.StrideWalk + CFG.StrideRunBonus * speedShare
		if track.walked >= stride then
			track.walked -= stride
			local setName = surface(track)
			if setName then
				playStep(track, setName)
			end
		end
	end
end)
