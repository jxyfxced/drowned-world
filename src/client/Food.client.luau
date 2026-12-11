--!strict
-- Eating the food in your hand (FoodService; brother A 2026-12-11). With the 🍽 Food slot picked on the hotbar (key 0
-- or a tap), a click / the big Eat button / the controller trigger eats one. Display and request only: the server
-- checks you hold food and are up. A little "+health" pop shows what it gave back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
local foodEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Food") :: RemoteEvent

local function eat()
	if HudBus.GetState("Tool") == "Food" and player:GetAttribute("Carrying") == nil then
		foodEvent:FireServer("Eat")
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		eat()
	end
end)
HudBus.RegisterAction("Eat", function(down: boolean)
	if down then
		eat()
	end
end)

-- A short pop over the hotbar: "🍲 Yum! +25 ❤" / "✋ In your hand!" / "✋ Hands full!"
local gui = Instance.new("ScreenGui")
gui.Name = "FoodPop"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Parent = player:WaitForChild("PlayerGui")
local pop = Instance.new("TextLabel")
pop.AnchorPoint = Vector2.new(0.5, 1)
pop.Position = UDim2.new(0.5, 0, 1, -150)
pop.Size = UDim2.fromOffset(360, 40)
pop.BackgroundTransparency = 1
pop.Font = Enum.Font.FredokaOne
pop.TextSize = 30
pop.TextColor3 = Color3.new(1, 1, 1)
pop.TextStrokeTransparency = 0
pop.Visible = false
pop.Parent = gui
local popUntil = 0
local function show(text: string)
	pop.Text = text
	pop.Visible = true
	popUntil = os.clock() + 1.6
	task.delay(1.7, function()
		if os.clock() >= popUntil then
			pop.Visible = false
		end
	end)
end

foodEvent.OnClientEvent:Connect(function(kind: string, item: any)
	if kind == "Ate" and item == "Medkit" then
		show("💊 Healed!")
	elseif kind == "Healthy" then
		show("❤ You're not hurt!")
	elseif kind == "Ate" and typeof(item) == "string" then
		local f = Config.FOODS[item]
		local heal = if f then f.Heal elseif (Config.FISH_TYPES :: any)[item] then Config.FOOD_RAW_FISH_HEAL else 0
		show(`{ItemInfo.Get(item).Icon} Yum!{if heal > 0 then `  +{heal} ❤` else ""}`)
	elseif kind == "Held" and typeof(item) == "string" then
		local f = Config.FOODS[item]
		if f and f.Cooked then
			(require(script.Parent:WaitForChild("Audio")) :: any).Play("Bell") -- a hot meal, ready
		end
		show(`✋ {ItemInfo.Get(item).Icon} In your hand!`)
	elseif kind == "Full" then
		show("✋ Hands full!")
	end
end)
