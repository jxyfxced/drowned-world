--!strict
-- Fewer "E" prompts (brother A 2026-12-10: "look at games and how they grab/carry and drop, way less E to interact"):
-- * Only ONE prompt shows at a time, the one you face / are closest to (ProximityPromptService.MaxPromptsVisible),
--   so prompts never pile up on each other (Talk/Trade, Pot/Supplies on the phone screenshots).
-- * Tap (phone) or click (PC) the thing itself to use it, like the hits do: the pot, a helper, the board, a chest.
--   Loose things on the deck are picked up by Carry.client; this only does prompts.
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

local TapTarget = require(script.Parent:WaitForChild("TapTarget"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

ProximityPromptService.MaxPromptsVisible = 1

local busy = false
local function use(prompt: ProximityPrompt?)
	if not prompt or busy then
		return
	end
	busy = true
	task.spawn(function()
		prompt:InputHoldBegin()
		if prompt.HoldDuration > 0 then
			task.wait(prompt.HoldDuration + 0.05)
		end
		prompt:InputHoldEnd()
		busy = false
	end)
end

-- Phone (brother A 2026-12-12: "on the raft things are cramped and he keeps tapping the wrong thing"):
-- * a tap on a thing only uses it when that is the prompt showing now (the nearest), or when you stand right at it
--   (Config.UI_PHONE.TapReach), so a tap meant to turn the camera doesn't open the bench behind you;
-- * on touch the raft's prompts reach less far (Config.UI_PHONE.RaftPromptReach, this client only; the server keeps
--   its own check), so the one showing is the bench, fire or shredder you are standing at.
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local UI = (Config :: any).UI_PHONE
local showing: ProximityPrompt? = nil
ProximityPromptService.PromptShown:Connect(function(prompt)
	showing = prompt
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	if showing == prompt then
		showing = nil
	end
end)

UserInputService.TouchTapInWorld:Connect(function(pos: Vector2, processed: boolean)
	if processed then
		return
	end
	local prompt = TapTarget.PromptAt(pos) or showing
	if prompt and prompt ~= showing then
		local holder = prompt.Parent
		local at = if holder and holder:IsA("BasePart") then holder.Position
			elseif holder and holder:IsA("Attachment") then holder.WorldPosition
			else nil
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local maxDist = math.max(UI.TapReach, prompt.MaxActivationDistance)
		if not (at and root and (at - root.Position).Magnitude <= maxDist) then
			return
		end
	end
	use(prompt)
end)

local function touchReach(d: Instance)
	if not d:IsA("ProximityPrompt") then
		return
	end
	local base = d:GetAttribute("BaseReach")
	if typeof(base) ~= "number" then
		base = d.MaxActivationDistance
		d:SetAttribute("BaseReach", base)
	end
	d.MaxActivationDistance = if HudBus.IsTouch() then math.min(base :: number, UI.RaftPromptReach) else base :: number
end
task.spawn(function()
	local rafts = workspace:WaitForChild("Rafts", 60)
	if not rafts then
		return
	end
	for _, d in rafts:GetDescendants() do
		touchReach(d)
	end
	rafts.DescendantAdded:Connect(function(d)
		task.defer(touchReach, d)
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		for _, d in rafts:GetDescendants() do
			touchReach(d)
		end
	end)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	-- With the net in hand the click throws the net (Hook.client): a bench or pot between you and the junk must not
	-- open instead (A-AI play-test 2026-12-11: aiming at a plank behind the Workbench opened Craft). E still works.
	if HudBus.GetState("Tool") == "Hook" then
		return
	end
	use(TapTarget.PromptAt(UserInputService:GetMouseLocation()))
end)
