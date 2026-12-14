--!strict
-- People's speech bubbles are spoken (A-AI 2026-12-12; Voice.luau). Any BillboardGui named "SayBubble" that appears on
-- a character whose model has HelperName (rescued helpers: Config.VOICES Helper_<name>) or a "VoiceCast" attribute
-- (a Config.VOICES key, e.g. "Townsfolk") is read out in 3D from its head, if you are close enough to hear it.
-- Small talk: lowest priority, and skipped when the voice budget is tight (the bubble still shows).
-- New NPCs: give the model attribute VoiceCast = "<cast>" and name the bubble "SayBubble".
-- Less repeating (a/npc-voices, boss 2026-12-13 "less repetitive npc voices - especially if you interacted with them
-- already"; Config.VOICE_LINES): the bubble always shows, but the voice is held back when this person spoke a moment
-- ago (NpcGap), when the same voice said the same words lately (LineGap), and, once you have heard this person or
-- talked to them (their TalkPrompt), small talk is only spoken now and then (AfterHeard). A trapped helper's call for
-- help is always spoken (it tells you where to go), within the gaps. Client memory, voice only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local Voice = require(script.Parent:WaitForChild("Voice"))

local player = Players.LocalPlayer
local V = Config.VOICE_LINES or { NpcGap = 25, LineGap = 300, AfterHeard = 0.3 }

local lastBy: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- person -> time they last spoke
local heard: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- persons you heard / talked to
local heardName: { [string]: boolean } = {} -- the same helper again after a rebuild (HelperName / Person)
local lastLine: { [string]: number } = {} -- "<cast>|<words>" -> time said
local rng = Random.new()

local function nameOf(model: Instance): string?
	local n = model:GetAttribute("HelperName") or model:GetAttribute("Person")
	return if typeof(n) == "string" then n else nil
end

local function markHeard(model: Instance)
	heard[model] = true
	local n = nameOf(model)
	if n then
		heardName[n] = true
	end
end

-- talking to someone (any TalkPrompt on a person) counts as knowing them
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt: ProximityPrompt)
	local model = prompt:FindFirstAncestorWhichIsA("Model")
	if model and (model:GetAttribute("HelperName") ~= nil or model:GetAttribute("VoiceCast") ~= nil) then
		markHeard(model)
	end
end)

-- should this bubble be spoken? (the bubble shows either way)
local function mayVoice(model: Instance, cast: string, text: string): boolean
	local now = os.clock()
	if now - (lastBy[model] or -math.huge) < V.NpcGap then
		return false
	end
	local key = cast .. "|" .. text
	if now - (lastLine[key] or -math.huge) < V.LineGap then
		return false
	end
	local n = nameOf(model)
	local known = heard[model] or (n ~= nil and heardName[n] == true)
	local calling = model:GetAttribute("Trapped") == true or model:GetAttribute("Busy") == true -- a call for help / the rescue thank-you
	if known and not calling and rng:NextNumber() >= V.AfterHeard then
		return false
	end
	lastBy[model] = now
	lastLine[key] = now
	markHeard(model)
	return true
end

local function castOf(model: Instance): string?
	local cast = model:GetAttribute("VoiceCast")
	if typeof(cast) == "string" and Config.VOICES[cast] then
		return cast
	end
	local helper = model:GetAttribute("HelperName")
	if typeof(helper) == "string" then
		local key = "Helper_" .. string.gsub(helper, "[^%w]", "")
		if Config.VOICES[key] then
			return key
		end
	end
	return nil
end

local function onBubble(gui: BillboardGui)
	local at = gui.Adornee or gui.Parent
	if not at or not (at:IsA("BasePart") or at:IsA("Attachment")) then
		return
	end
	local model = gui:FindFirstAncestorWhichIsA("Model")
	local cast = model and castOf(model)
	if not cast then
		return
	end
	local label = gui:FindFirstChildWhichIsA("TextLabel") or gui:WaitForChild("TextLabel", 1)
	if not label or not label:IsA("TextLabel") or label.Text == "" then
		return
	end
	local cam = workspace.CurrentCamera
	local pos = if at:IsA("BasePart") then at.Position else (at :: Attachment).WorldPosition
	if cam and (cam.CFrame.Position - pos).Magnitude > Config.VOICE_3D.Range then
		return -- too far to hear
	end
	if player:GetAttribute("InCutscene") ~= nil then
		return
	end
	if not mayVoice(model :: Model, cast, label.Text) then
		return -- said lately / you know them: the bubble alone
	end
	Voice.Say(cast, label.Text, { priority = 1, at = at, maxWait = 2 })
end

workspace.DescendantAdded:Connect(function(d: Instance)
	if d.Name == "SayBubble" and d:IsA("BillboardGui") then
		task.spawn(onBubble, d)
	end
end)
