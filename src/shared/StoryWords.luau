--!strict
-- Story words that follow the player's StoryVoice (A-AI 2026-12-12). Used by client and server.
--   StoryWords.Fill(text, storyVoice?) -> text with {they} {them} {their} {kid} filled in ("F" | "M" | "N"; anything
--   else = "N"). A capital first letter in the token ({They}) gives a capital word. Unknown tokens stay as they are.
--   StoryWords.Of(player) -> "F" | "M" | "N" from the player's "StoryVoice" attribute (StoryVoiceService sets it).
-- Words: Config.STORY_WORDS.

local Config = require(script.Parent:WaitForChild("Config"))

local StoryWords = {}

function StoryWords.Of(player: Player?): string
	local v = if player then player:GetAttribute("StoryVoice") else nil
	return if v == "F" or v == "M" then v else "N"
end

function StoryWords.Fill(text: string, storyVoice: string?): string
	if not string.find(text, "{", 1, true) then
		return text
	end
	local words = (Config.STORY_WORDS :: any)[storyVoice or "N"] or (Config.STORY_WORDS :: any).N
	return (string.gsub(text, "{(%a+)}", function(token: string): string?
		local word = words[string.lower(token)]
		if typeof(word) ~= "string" then
			return nil -- keep "{token}"
		end
		if string.match(token, "^%u") then
			return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
		end
		return word
	end))
end

return StoryWords
