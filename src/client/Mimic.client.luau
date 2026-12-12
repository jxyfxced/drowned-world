--!strict
-- Hit night mimics with V. The client only picks the nearest mimic and asks; MimicService on the server
-- checks range, cooldown and that the mimic is real, and does the damage.
-- TODO(brother): mobile "Attack" button (design.md §8), swing animation, hit sound, darker screen edges at night.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MimicRequest") :: RemoteEvent

local player = Players.LocalPlayer
local mimicsFolder = workspace:WaitForChild("Mimics")

local gui = Instance.new("ScreenGui")
gui.Name = "Mimic"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Above the fishing status (-191), hook hint and toast, clear of the hotbar (HudLayout).
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -224)
hint.Size = UDim2.fromOffset(260, 26)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(40, 10, 10)
hint.TextColor3 = Color3.fromRGB(255, 220, 210)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Text = "V: hit the mimic"
hint.Visible = false
hint.Parent = gui

local toast = hint:Clone()
toast.Position = UDim2.new(0.5, 0, 1, -257)
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.Parent = gui

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(1.4, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local function nearestMimic(onlyRevealed: boolean): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local best: Model? = nil
	local bestDist = Config.MIMIC_HIT_RANGE
	for _, child in mimicsFolder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart and (not onlyRevealed or child:GetAttribute("Revealed") == true) then
			local d = (child.PrimaryPart.Position - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = child, d
			end
		end
	end
	return best
end

RunService.RenderStepped:Connect(function()
	hint.Visible = nearestMimic(true) ~= nil
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= Enum.KeyCode.V then
		return
	end
	local target = nearestMimic(false)
	if target then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		requestEvent:FireServer("Hit", target, require(script.Parent:WaitForChild("AimPoint")).On(target))
	end
end)

local REASONS: { [string]: string } = {
	["too far"] = "Too far away",
	["no mimic"] = "Nothing to hit",
	["dead"] = "You can't fight now",
}

requestEvent.OnClientEvent:Connect(function(action: string, ok: boolean, reason: string)
	if action ~= "Hit" then
		return
	end
	if ok and reason == "killed" then
		local drops = {}
		for item, amount in Config.MIMIC_DROP do
			table.insert(drops, `+{amount} {item}`)
		end
		showToast(`Mimic sunk! {table.concat(drops, " ")}`)
	elseif not ok and REASONS[reason] then
		showToast(REASONS[reason])
	end
end)
