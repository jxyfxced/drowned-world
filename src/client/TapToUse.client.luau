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

UserInputService.TouchTapInWorld:Connect(function(pos: Vector2, processed: boolean)
	if not processed then
		use(TapTarget.PromptAt(pos))
	end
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
