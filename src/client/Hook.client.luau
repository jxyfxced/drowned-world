--!strict
-- Hook floating debris. Aim at a piece and press F. The client only highlights and asks;
-- DebrisService on the server checks range and pulls it in.
-- Touch (MobileHud.client.luau): the nearest piece in range is aimed at by itself; the Hook button = F.
-- TODO(brother): a real hook/throw animation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DebrisRequest") :: RemoteEvent

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))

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
hint.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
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

-- Touch: the nearest free piece in hook range (there is no mouse to aim with).
local function nearestInRange(from: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDist = Config.HOOK_RANGE
	for _, child in debrisFolder:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("HookedBy") == nil then
			local d = (child.Position - from).Magnitude
			if d <= bestDist then
				best, bestDist = child, d
			end
		end
	end
	return best
end

local function holdingHook(): boolean
	return HudBus.GetState("Tool") == "Hook"
end

local function updateAim()
	aimed = nil
	if not holdingHook() then
		hint.Visible = false
		highlight.Parent = nil
		return
	end
	local from = rootPosition()
	local touch = HudBus.IsTouch()
	local target: BasePart? = nil
	if touch then
		target = if from then nearestInRange(from) else nil
	else
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local result = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
		if result and result.Instance:IsA("BasePart") and result.Instance:GetAttribute("HookedBy") == nil then
			target = result.Instance :: BasePart
		end
	end
	if target and from then
		local part = target
		local inRange = (part.Position - from).Magnitude <= Config.HOOK_RANGE
		local item = part:GetAttribute("Item")
		local name = if typeof(item) == "string" then ItemInfo.Label(item) else "?"
		hint.Text = if inRange then (if touch then name else `Click: {name}`) else `{name}: too far`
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
	local key = input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton1
	if key and aimed and holdingHook() and player:GetAttribute("Carrying") == nil then
		requestEvent:FireServer("Hook", aimed)
		ActionAnims.Play("Throw", 1.4)
	end
end)

-- Mobile "Hook" button (MobileHud.client.luau): same as F.
HudBus.RegisterAction("Hook", function(down: boolean)
	if down and aimed then
		requestEvent:FireServer("Hook", aimed)
		ActionAnims.Play("Throw", 1.4)
	elseif down then
		showToast("Nothing close enough to hook")
	end
end)

RunService.RenderStepped:Connect(updateAim)

requestEvent.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Caught" and (a == "Seagull" or a == "Bottle") then
		return -- Pet.client.luau shows the rescue; Bottle.client.luau shows the note
	elseif action == "Caught" and Config.DRINK_ITEMS[a] then
		local info = Config.DRINK_ITEMS[a]
		showToast(`{info.Icon} {info.Title}  +{info.Thirst}`)
	elseif action == "Caught" then
		local total = player:GetAttribute(`Item_{a}`)
		showToast(`+{b} {a}` .. (if typeof(total) == "number" then `  ({total})` else ""))
	elseif action == "Hook" and a == false then
		showToast(`Hook: {b or "no"}`)
	end
end)
