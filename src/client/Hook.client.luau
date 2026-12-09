--!strict
-- Hook floating debris. Aim at a piece and press F. The client only highlights and asks;
-- DebrisService on the server checks range and pulls it in.
-- TODO(brother): mobile button (design.md §8 "Use/Fish" arc) and a real hook/throw animation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DebrisRequest") :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local debrisFolder = workspace:WaitForChild("FloatingDebris")

local aimed: BasePart? = nil

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = Color3.fromRGB(255, 230, 120)

local gui = Instance.new("ScreenGui")
gui.Name = "Hook"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Above the raft build hint (bottom-centre, design.md §8), clear of the hotbar spot.
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -125)
hint.Size = UDim2.fromOffset(260, 26)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
hint.TextColor3 = Color3.fromRGB(235, 245, 255)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Visible = false
hint.Parent = gui

local toast = hint:Clone()
toast.Position = UDim2.new(0.5, 0, 1, -158)
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.Parent = gui

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(1.6, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { debrisFolder }

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function updateAim()
	aimed = nil
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	local from = rootPosition()
	if result and from and result.Instance:IsA("BasePart") and result.Instance:GetAttribute("HookedBy") == nil then
		local part = result.Instance :: BasePart
		local inRange = (part.Position - from).Magnitude <= Config.HOOK_RANGE
		local item = part:GetAttribute("Item") or "?"
		hint.Text = if inRange then `F: hook {item}` else `{item}: too far`
		hint.Visible = true
		highlight.OutlineColor = if inRange then Color3.fromRGB(255, 230, 120) else Color3.fromRGB(160, 160, 160)
		highlight.Adornee = part
		highlight.Parent = part
		if inRange then
			aimed = part
		end
		return
	end
	hint.Visible = false
	highlight.Parent = nil
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F and aimed then
		requestEvent:FireServer("Hook", aimed)
	end
end)

RunService.RenderStepped:Connect(updateAim)

requestEvent.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Caught" and (a == "Seagull" or a == "Bottle") then
		return -- Pet.client.luau shows the rescue; Bottle.client.luau shows the note
	elseif action == "Caught" then
		local total = player:GetAttribute(`Item_{a}`)
		showToast(`+{b} {a}` .. (if typeof(total) == "number" then `  ({total})` else ""))
	elseif action == "Hook" and a == false then
		showToast(`Hook: {b or "no"}`)
	end
end)
