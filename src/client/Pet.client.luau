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

local player = Players.LocalPlayer
local petsFolder = workspace:WaitForChild("Pets")

local gui = Instance.new("ScreenGui")
gui.Name = "Pet"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Above the mimic hint/toast (-224 / -257), clear of the hotbar (HudLayout).
local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -290)
status.Size = UDim2.fromOffset(260, 24)
status.BackgroundTransparency = 0.45
status.BackgroundColor3 = Color3.fromRGB(20, 40, 60)
status.TextColor3 = Color3.fromRGB(230, 245, 255)
status.Font = Enum.Font.GothamBold
status.TextScaled = true
status.Visible = false
status.Parent = gui

local toast = status:Clone()
toast.Position = UDim2.new(0.5, 0, 1, -318)
toast.Size = UDim2.fromOffset(320, 26)
toast.TextColor3 = Color3.fromRGB(255, 235, 140)
toast.Parent = gui

local toastToken = 0
local function showToast(text: string, seconds: number?)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(seconds or 2, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local STATE_TEXT: { [string]: string } = {
	Perch = "Gull: perched · K: fetch",
	Out = "Gull: flying out…",
	Back = "Gull: coming back",
}

local function myPet(): Model?
	local pet = petsFolder:FindFirstChild(`Pet_{player.UserId}`)
	return if pet and pet:IsA("Model") then pet else nil
end

local function refresh()
	local pet = myPet()
	if not pet then
		status.Visible = false
		return
	end
	local state = pet:GetAttribute("State")
	local text = STATE_TEXT[if typeof(state) == "string" then state else "Perch"] or "Gull"
	local carrying = pet:GetAttribute("Carrying")
	if typeof(carrying) == "string" then
		text = `Gull: bringing {carrying}`
	elseif HudBus.IsTouch() then
		text = text:gsub("K: fetch", "tap Gull to fetch")
	end
	status.Text = "🐦 " .. text
	status.Visible = true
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
	["no pet"] = "No gull yet. Rescue one from the debris.",
	busy = "Your gull is already out.",
	["too soon"] = "Your gull needs a rest.",
	night = "Your gull won't fly in the dark.",
	["nothing near"] = "Nothing floating close enough.",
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
		showToast("You rescued a seagull! It fetches floating items. K: send it", 4)
	elseif kind == "Flock" then
		showToast("You already have a gull. This one flew off.", 2.5)
	elseif kind == "Fetched" then
		local total = player:GetAttribute(`Item_{a}`)
		showToast(`Your gull brought +{b or 0} {a}` .. (if typeof(total) == "number" then `  ({total})` else ""), 2.5)
	elseif kind == "Send" and a == false then
		showToast(REASONS[tostring(b)] or "Your gull didn't go.", 2)
	end
end)
