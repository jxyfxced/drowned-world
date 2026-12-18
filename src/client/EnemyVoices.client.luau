--!strict
-- Enemies make short sounds (A-AI 2026-12-12; brother A: "Enemies and bosses too"). Lines: shared EnemyVoices.luau;
-- voices: Config.VOICES Enemy_<kind>; caps: Config.ENEMY_VOICE; played by Voice.Grunt (3D, at most 2 at once, only
-- near enemies, never dips the music).
-- Only reads what the server already decided and replicated, no remotes and no per-frame work:
--   workspace.Mutants (MutantService): kind = attribute Line (Soggy / Crab / Deepling / Raccoon);
--     Aggro = State Idle -> Chase, Attack = State "Tell", Hurt = Health goes down, Beaten = State "Beaten".
--   workspace.Mimics (MimicService): kind = Raider (attribute Raider or Guard) or Mimic;
--     Aggro = Revealed, Attack = Strike goes up, Hurt = Health goes down, Beaten = Health reaches 0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local EnemyVoices = require(Shared:WaitForChild("EnemyVoices"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Voice = require(script.Parent:WaitForChild("Voice"))

local E = Config.ENEMY_VOICE

local lastByModel: { [Model]: number } = {}
local lastByKind: { [string]: number } = {}

local function say(model: Model, kind: string?, moment: string)
	if not kind then
		return
	end
	local lines = EnemyVoices[kind] and EnemyVoices[kind][moment]
	local at = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not lines or #lines == 0 or not at then
		return
	end
	local now = os.clock()
	if moment ~= "Beaten" and now - (lastByModel[model] or -math.huge) < E.Cooldown then
		return
	end
	local kindKey = kind .. moment
	if now - (lastByKind[kindKey] or -math.huge) < E.KindGap then
		return
	end
	if moment == "Hurt" and math.random() > E.HurtChance then
		return
	end
	local sfxKey = "Enemy_" .. kind
	local sfxDef = (Config.AUDIO_SFX :: any)[sfxKey]
	if sfxDef and sfxDef.Id and sfxDef.Id ~= "" and at:IsA("BasePart") then
		local cam = workspace.CurrentCamera
		if cam and (cam.CFrame.Position - (at :: BasePart).Position).Magnitude <= E.Range then
			Audio.Play(sfxKey, (at :: BasePart).Position)
			lastByModel[model] = now
			lastByKind[kindKey] = now
		end
		return
	end
	if Voice.Grunt(sfxKey, lines[math.random(1, #lines)], at) then
		lastByModel[model] = now
		lastByKind[kindKey] = now
	end
end

local function watch(model: Instance, kindOf: (Model) -> string?, isMimic: boolean)
	if not model:IsA("Model") then
		return
	end
	local m = model :: Model
	local conns: { RBXScriptConnection } = {}
	local function on(attr: string, fn: () -> ())
		table.insert(conns, m:GetAttributeChangedSignal(attr):Connect(fn))
	end
	local health = m:GetAttribute("Health")
	on("Health", function()
		local h = m:GetAttribute("Health")
		if typeof(h) == "number" and typeof(health) == "number" and h < health then
			say(m, kindOf(m), if h <= 0 and isMimic then "Beaten" else "Hurt")
		end
		health = h
	end)
	if isMimic then
		on("Revealed", function()
			if m:GetAttribute("Revealed") == true then
				say(m, kindOf(m), "Aggro")
			end
		end)
		on("Strike", function()
			say(m, kindOf(m), "Attack")
		end)
		task.delay(0.2, function() -- raiders and nest guards arrive already awake
			if m.Parent and m:GetAttribute("Revealed") == true then
				say(m, kindOf(m), "Aggro")
			end
		end)
	else
		local state = m:GetAttribute("State")
		on("State", function()
			local s = m:GetAttribute("State")
			if s == "Chase" and state == "Idle" then
				say(m, kindOf(m), "Aggro")
			elseif s == "Tell" then
				say(m, kindOf(m), "Attack")
			elseif s == "Beaten" then
				say(m, kindOf(m), "Beaten")
			end
			state = s
		end)
	end
	table.insert(conns, m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) then
			for _, c in conns do
				c:Disconnect()
			end
			lastByModel[m] = nil
		end
	end))
end

local function mutantKind(m: Model): string?
	local line = m:GetAttribute("Line")
	return if typeof(line) == "string" and EnemyVoices[line] then line else nil
end

local function mimicKind(m: Model): string?
	return if m:GetAttribute("Raider") == true or m:GetAttribute("Guard") == true then "Raider" else "Mimic"
end

local function follow(folderName: string, kindOf: (Model) -> string?, isMimic: boolean)
	task.spawn(function()
		local folder = workspace:WaitForChild(folderName, math.huge)
		folder.ChildAdded:Connect(function(c)
			watch(c, kindOf, isMimic)
		end)
		for _, c in folder:GetChildren() do
			watch(c, kindOf, isMimic)
		end
	end)
end

follow("Mutants", mutantKind, false)
follow("Mimics", mimicKind, true)
