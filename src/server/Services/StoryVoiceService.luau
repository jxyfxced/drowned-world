--!strict
-- Story voice for each player (A-AI 2026-12-12; brother A: "auto detect if the player's avatar is a female or male so
-- the story voices and story adapt"). Sets player attribute "StoryVoice" = "F" | "M" | "N":
--   1. the player's own pick in Settings wins (attribute "SetStoryVoice", saved in Progress.StoryVoice by ProgressService);
--   2. else a careful guess when the character first loads: the names of the avatar's body parts (HumanoidDescription:
--      Torso, Head, arms, legs), e.g. "Woman - Torso" / "Man - Torso", "Stylish Female", "Roblox Boy". Only whole words
--      count (Config.STORY_VOICE_WORDS), and both kinds at once = no guess;
--   3. else "N": neutral story words ("they", "their", "kid") and the neutral narrator.
-- The guess is never shown as a label; it only picks words and voices (Voice.luau, StoryWords.luau).
--   StoryVoiceService.Of(player) -> "F" | "M" | "N"

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local StoryVoiceService = {}

local guessed: { [Player]: string } = {}
local nameCache: { [number]: string } = {} -- asset id -> lower-case name ("" = unknown)

local PARTS = { "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local function assetName(id: number): string
	local known = nameCache[id]
	if known then
		return known
	end
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.Asset)
	end)
	local name = if ok and typeof(info) == "table" and typeof(info.Name) == "string" then string.lower(info.Name) else ""
	nameCache[id] = name
	return name
end

-- "F" / "M" when the body part names clearly say so, else "N".
local function guessFrom(desc: HumanoidDescription): string
	local words = Config.STORY_VOICE_WORDS
	local f, m = false, false
	for _, field in PARTS do
		local id = (desc :: any)[field]
		if typeof(id) == "number" and id > 0 then
			for word in string.gmatch(assetName(id), "%a+") do
				if words.F[word] then
					f = true
				elseif words.M[word] then
					m = true
				end
			end
		end
	end
	return if f and not m then "F" elseif m and not f then "M" else "N"
end

local function apply(player: Player)
	if player.Parent ~= Players then
		return
	end
	local pick = player:GetAttribute("SetStoryVoice")
	local v = if pick == "F" or pick == "M" or pick == "N" then pick else (guessed[player] or "N")
	if player:GetAttribute("StoryVoice") ~= v then
		player:SetAttribute("StoryVoice", v)
	end
end

local function guess(player: Player, char: Model)
	if guessed[player] then
		return
	end
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or not hum:IsA("Humanoid") or player.Parent ~= Players then
		return
	end
	-- the avatar as worn here, then (if that says nothing, e.g. a game-made body) the player's saved avatar
	local v = "N"
	local ok, desc = pcall(function()
		return hum:GetAppliedDescription()
	end)
	if ok and typeof(desc) == "Instance" and desc:IsA("HumanoidDescription") then
		v = guessFrom(desc)
	end
	if v == "N" and player.UserId > 0 then
		local ok2, saved = pcall(function()
			return (Players :: any):GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		end)
		if ok2 and typeof(saved) == "Instance" and saved:IsA("HumanoidDescription") then
			v = guessFrom(saved)
		end
	end
	if player.Parent ~= Players then
		return -- left while we looked (PlayerRemoving already cleared it)
	end
	guessed[player] = v
	apply(player)
end

function StoryVoiceService.Of(player: Player): string
	local v = player:GetAttribute("StoryVoice")
	return if v == "F" or v == "M" then v else "N"
end

local function onPlayer(player: Player)
	player:SetAttribute("StoryVoice", "N") -- neutral until we know more
	player:GetAttributeChangedSignal("SetStoryVoice"):Connect(function()
		apply(player)
	end)
	player.CharacterAdded:Connect(function(char)
		guess(player, char)
	end)
	if player.Character then
		task.spawn(guess, player, player.Character)
	end
	apply(player)
end

function StoryVoiceService.Init() end

function StoryVoiceService.Start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		guessed[p] = nil
	end)
end

return StoryVoiceService
