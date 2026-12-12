--!strict
-- People's speech bubbles are spoken (A-AI 2026-12-12; Voice.luau). Any BillboardGui named "SayBubble" that appears on
-- a character whose model has HelperName (rescued helpers: Config.VOICES Helper_<name>) or a "VoiceCast" attribute
-- (a Config.VOICES key, e.g. "Townsfolk") is read out in 3D from its head, if you are close enough to hear it.
-- Small talk: lowest priority, and skipped when the voice budget is tight (the bubble still shows).
-- New NPCs: give the model attribute VoiceCast = "<cast>" and name the bubble "SayBubble".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local Voice = require(script.Parent:WaitForChild("Voice"))

local player = Players.LocalPlayer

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
	Voice.Say(cast, label.Text, { priority = 1, at = at, maxWait = 2 })
end

workspace.DescendantAdded:Connect(function(d: Instance)
	if d.Name == "SayBubble" and d:IsA("BillboardGui") then
		task.spawn(onBubble, d)
	end
end)
