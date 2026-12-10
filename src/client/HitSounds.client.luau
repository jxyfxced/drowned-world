--!strict
-- Hit sounds (A-AI, 2026-12-09; brother A: "grunts when hit, time depends on what's being hit" and "no visual sounds,
-- only sfx"). Everything here only listens to what the server already changed (a Humanoid's health, a mutant's
-- Health attribute) and plays a sound where it happened:
--   a person (any player) : a short grunt, a bigger yell for a big hit
--   a Soggy               : a long groan (deeper each stage)
--   a crab                : quick claw clicks
--   a raccoon             : a squeak
-- Each sound waits for its own length before it can play again on the same thing, so long groans never stack.

local Players = game:GetService("Players")

local Audio = require(script.Parent:WaitForChild("Audio"))

local BIG_HIT = 20 -- damage that makes a yell instead of a grunt
local GAP: { [string]: number } = { Grunt = 0.35, GruntBig = 0.6, Groan = 1.6, CrabClick = 0.25, Squeak = 0.2 }

local last: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function play(owner: Instance, name: string, at: Vector3, pitch: number?)
	local now = os.clock()
	if (last[owner] or 0) > now then
		return
	end
	last[owner] = now + (GAP[name] or 0.3)
	Audio.Play(name, at, pitch)
end

-- People: every player's character.
local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	local before = humanoid.Health
	humanoid.HealthChanged:Connect(function(now: number)
		local lost = before - now
		before = now
		if lost < 1 or now <= 0 then
			return
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			play(humanoid, if lost >= BIG_HIT then "GruntBig" else "Grunt", root.Position, 0.95 + math.random() * 0.2)
		end
	end)
end

local function watchPlayer(p: Player)
	if p.Character then
		task.spawn(watchCharacter, p.Character)
	end
	p.CharacterAdded:Connect(watchCharacter)
end
for _, p in Players:GetPlayers() do
	watchPlayer(p)
end
Players.PlayerAdded:Connect(watchPlayer)

-- Mutants: their Health attribute.
local BY_LINE: { [string]: string } = { Soggy = "Groan", Crab = "CrabClick", Raccoon = "Squeak" }
local function watchMutant(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local before = (m:GetAttribute("Health") :: number?) or 0
	m:GetAttributeChangedSignal("Health"):Connect(function()
		local now = (m:GetAttribute("Health") :: number?) or 0
		local lost = before - now
		before = now
		if lost <= 0 then
			return
		end
		local line = tostring(m:GetAttribute("Line") or "")
		local stage = (m:GetAttribute("Stage") :: number?) or 1
		local name = BY_LINE[line]
		if name then
			-- bigger stage, deeper sound
			play(m, name, m:GetPivot().Position, 1.15 - (stage - 1) * 0.15)
		end
	end)
	m:GetAttributeChangedSignal("State"):Connect(function()
		if m:GetAttribute("State") == "Beaten" then
			last[m] = nil
			local line = tostring(m:GetAttribute("Line") or "")
			play(m, if line == "Soggy" then "Gasp" else "Squeak", m:GetPivot().Position, if line == "Soggy" then 1 else 1.5)
		end
	end)
end
local folder = workspace:WaitForChild("Mutants", 30)
if folder then
	for _, m in folder:GetChildren() do
		watchMutant(m)
	end
	folder.ChildAdded:Connect(watchMutant)
end
