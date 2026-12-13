--!strict
-- Break-ins (BreakInService; boss 2026-12-13): your smash when you use a "BreakInPrompt" (boards, glass, a stuck
-- door): the big swing, a camera kick, and the barrier flashes white for a blink on every hit everyone sees.
-- The server decides if it breaks (distance, cooldown); this is only the feel.
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt.Name ~= "BreakInPrompt" then
		return
	end
	ActionAnims.Play("Swing", 1.3)
	task.delay(0.15, ActionAnims.Kick, 0.5)
end)

-- A white flash on the barrier each time someone hits it (Highlight only for that blink: at most a few at once).
local function watch(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	part:GetAttributeChangedSignal("BreakHits"):Connect(function()
		local h = Instance.new("Highlight")
		h.Adornee = part
		h.FillColor = Color3.new(1, 1, 1)
		h.FillTransparency = 0.35
		h.OutlineTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = part
		TweenService:Create(h, TweenInfo.new(0.22), { FillTransparency = 1 }):Play()
		task.delay(0.25, h.Destroy, h)
	end)
end

for _, p in CollectionService:GetTagged("BreakIn") do
	watch(p)
end
CollectionService:GetInstanceAddedSignal("BreakIn"):Connect(watch)
