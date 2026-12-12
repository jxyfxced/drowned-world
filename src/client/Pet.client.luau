--!strict
-- Rescued pet gull: shows what it is doing and sends it out with K. PetService on the server decides
-- everything (rescue, where it flies, what it brings back); this only asks and shows messages.
-- Touch: the "Gull" button in MobileHud.client.luau = K (shown when Player attribute HasPet is true).
-- TODO(brother): pet name / skins.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local petEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Pet") :: RemoteEvent

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local petsFolder = workspace:WaitForChild("Pets")

-- One message at a time (brother A 2026-12-12 phone test: "Your gull is already out" showed together with the old
-- always-on "Gull: flying out..." line, and the coin counter covered both): no status line any more; a change of
-- what the gull does and every answer is one short toast above the tool bar (Toast.luau) that blinks once and fades.
local Toast = require(script.Parent:WaitForChild("Toast"))
local function showToast(text: string, seconds: number?)
	Toast.Show(text, seconds)
end

local STATE_TEXT: { [string]: string } = {
	Out = "🐦 Gull flying out!",
	Back = "🐦 Gull coming back",
}

local function myPet(): Model?
	local pet = petsFolder:FindFirstChild(`Pet_{player.UserId}`)
	return if pet and pet:IsA("Model") then pet else nil
end

local lastText = ""
local function refresh()
	local pet = myPet()
	if not pet then
		lastText = ""
		return
	end
	local state = pet:GetAttribute("State")
	local carrying = pet:GetAttribute("Carrying")
	local text = if typeof(carrying) == "string" then `🐦 Bringing {carrying}!` else (STATE_TEXT[if typeof(state) == "string" then state else ""] or "")
	if text ~= lastText then
		lastText = text
		if text ~= "" then
			Toast.Show(text)
		end
	end
end

local watched: Model? = nil
local function watch()
	local pet = myPet()
	if pet and pet ~= watched then
		watched = pet
		pet.AttributeChanged:Connect(refresh)
	end
	refresh()
end
petsFolder.ChildAdded:Connect(watch)
petsFolder.ChildRemoved:Connect(watch)
watch()

local REASONS: { [string]: string } = {
	["no pet"] = "🐦 No gull yet",
	busy = "🐦 Gull is out",
	["too soon"] = "🐦 Gull needs a rest",
	night = "🌙 Too dark to fly",
	["nothing near"] = "🐦 Nothing close",
}

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= Enum.KeyCode.K then
		return
	end
	if myPet() then
		petEvent:FireServer("Send")
	end
end)

-- Mobile "Gull" button: same as K.
HudBus.RegisterAction("Pet", function(down: boolean)
	if down and myPet() then
		petEvent:FireServer("Send")
	end
end)

petEvent.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "Rescued" then
		showToast(if HudBus.IsTouch() then "🐦 You saved a gull! Tap Gull" else "🐦 You saved a gull! Press K", 3)
	elseif kind == "Flock" then
		showToast("🐦 You have a gull already", 1.6)
	elseif kind == "Fetched" and (Config.FISH_TYPES :: any)[a] then
		local info = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo")).Get(a)
		showToast(if Config.PET_FISH.DropNear then `🐟 Your gull dropped a {info.Title} near you!` else `🐟 Your gull caught a {info.Title}!`, 3) -- PET_FISH; Gull Training makes them rarer
	elseif kind == "Fetched" then
		local total = player:GetAttribute(`Item_{a}`)
		showToast(`Your gull brought +{b or 0} {a}` .. (if typeof(total) == "number" then `  ({total})` else ""), 2.5)
	elseif kind == "Hat" then
		showToast("🎩 Your gull found a hat!", 3) -- Config.PET_HAT
	elseif kind == "Send" and a == false then
		showToast(REASONS[tostring(b)] or "🐦 Gull didn't go")
	end
end)

-- Gull talk (brother A 2026-12-09 "it talks too sometimes"): PetService sets attribute "Say" = "<text>|<n>"; a white
-- speech bubble pops over that gull for a few seconds. Every player's gull, so crews hear each other's birds.
local function bubble(model: Model)
	local text = model:GetAttribute("Say")
	if typeof(text) ~= "string" then
		return
	end
	text = string.match(text, "^(.*)|%d+$") or text
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("SayBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SayBubble"
	gui.Size = UDim2.fromOffset(180, 44)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.new(1, 1, 1)
	label.TextColor3 = Color3.fromRGB(43, 43, 49)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = head
	task.delay(3.5, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

local function hookPet(model: Instance)
	if model:IsA("Model") then
		model:GetAttributeChangedSignal("Say"):Connect(function()
			bubble(model)
		end)
	end
end
for _, model in petsFolder:GetChildren() do
	hookPet(model)
end
petsFolder.ChildAdded:Connect(hookPet)
