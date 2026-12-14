--!strict
-- Fishing. E: cast toward the mouse. When the bobber dips ("Bite!") press E or click to hook.
-- Reel: hold E or the mouse to lift the green catch zone, let go to drop it; keep the fish inside
-- until the bar fills. E while waiting reels the line back in.
-- The client only asks and draws; FishingService on the server decides the catch.
-- Touch (MobileHud.client.luau): the "Fish" button = E (press and hold); it casts straight ahead of the camera.
-- TODO(brother): rod model, cast/reel animation, sounds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local FishMotion = require(Shared:WaitForChild("FishMotion"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FishingRequest") :: RemoteEvent

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
-- The use key in the status words: E on PC, the trigger on a controller, nothing on a phone (the big button says it).
local function withKey(text: string, fmt: string): string
	local k = KeyHint.Text(Enum.KeyCode.E, Enum.KeyCode.ButtonR2)
	return if k then text .. fmt:format(k) else text
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local state = "Idle" -- Idle | Waiting | Bite | Reeling

-- Reel state (client copy for drawing; the server keeps the real one)
local reel: {
	pattern: FishMotion.Pattern,
	zone: number,
	gain: number,
	loss: number,
	maxSeconds: number,
	speed: number,
	easy: boolean, -- first catches: the zone drifts toward the fish
	tensionRise: number, -- 0 = no tension (first catches)
	floor: number,
}? = nil
local reelStart = 0
local zone = 0.5
local zoneVel = 0
local progress = 0
local lastZoneSent = 0
local tension = 0 -- B-AI fishing fight: predicted line tension; the server's "Progress" corrects it
local pullNow = false

local gui = Instance.new("ScreenGui")
gui.Name = "Fishing"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5 -- the reel bar stays above open panels (logbook, crew)
gui.Parent = player:WaitForChild("PlayerGui")

-- Above the hook toast (bottom-centre stack: build -90, hook -125, toast -158).
local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -191)
status.Size = UDim2.fromOffset(300, 28)
status.BackgroundTransparency = 0.4
status.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
status.TextColor3 = Color3.fromRGB(235, 245, 255)
status.Font = Enum.Font.GothamBold
status.TextScaled = true
status.Visible = false
status.Parent = gui

-- Reel bar: right of the screen centre (clear of survival bars middle-left and the crew panel).
local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0, 0.5)
bar.Position = UDim2.new(0.5, 170, 0.5, 0) -- clear of the 300-wide status text
bar.Size = UDim2.fromOffset(44, 260)
bar.BackgroundColor3 = Color3.fromRGB(43, 43, 49)
bar.BorderSizePixel = 0
bar.Visible = false
bar.Parent = gui

local zoneFrame = Instance.new("Frame")
zoneFrame.AnchorPoint = Vector2.new(0, 0.5)
zoneFrame.BackgroundColor3 = Color3.fromRGB(90, 220, 120)
zoneFrame.BackgroundTransparency = 0.35
zoneFrame.BorderSizePixel = 0
zoneFrame.Parent = bar

local fishIcon = Instance.new("TextLabel")
fishIcon.AnchorPoint = Vector2.new(0.5, 0.5)
fishIcon.Size = UDim2.fromOffset(40, 22)
fishIcon.BackgroundTransparency = 1
fishIcon.Text = "><>"
fishIcon.TextColor3 = Color3.fromRGB(255, 230, 120)
fishIcon.Font = Enum.Font.GothamBlack
fishIcon.TextScaled = true
fishIcon.ZIndex = 2
fishIcon.Parent = bar

local progressBack = Instance.new("Frame")
progressBack.Position = UDim2.new(1, 6, 0, 0)
progressBack.Size = UDim2.new(0, 10, 1, 0)
progressBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
progressBack.BorderSizePixel = 0
progressBack.Parent = bar

local progressFill = Instance.new("Frame")
progressFill.AnchorPoint = Vector2.new(0, 1)
progressFill.Position = UDim2.fromScale(0, 1)
progressFill.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBack

-- B-AI fishing fight (Config.FISH_FIGHT): a line-tension bar left of the reel bar, a "PULL!" flash over it.
local tensionBack = Instance.new("Frame")
tensionBack.Position = UDim2.new(0, -16, 0, 0)
tensionBack.Size = UDim2.new(0, 10, 1, 0)
tensionBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
tensionBack.BorderSizePixel = 0
tensionBack.Parent = bar

local tensionFill = Instance.new("Frame")
tensionFill.AnchorPoint = Vector2.new(0, 1)
tensionFill.Position = UDim2.fromScale(0, 1)
tensionFill.Size = UDim2.fromScale(1, 0)
tensionFill.BackgroundColor3 = Color3.fromRGB(255, 70, 50)
tensionFill.BorderSizePixel = 0
tensionFill.Parent = tensionBack

local pullLabel = Instance.new("TextLabel")
pullLabel.AnchorPoint = Vector2.new(0.5, 1)
pullLabel.Position = UDim2.new(0.5, 0, 0, -6)
pullLabel.Size = UDim2.fromOffset(110, 30)
pullLabel.BackgroundTransparency = 1
pullLabel.Text = "✋ Let go!"
pullLabel.TextColor3 = Color3.fromRGB(255, 80, 60)
pullLabel.TextStrokeTransparency = 0.3
pullLabel.Font = Enum.Font.GothamBlack
pullLabel.TextScaled = true
pullLabel.Visible = false
pullLabel.Parent = bar

-- The caught fish, alive (FishLook, the same look as the fish under the water): it pops up in the middle of the
-- screen flapping, and you hold it up in your hand for a moment (only on your screen; the catch is the server's).
local FishLook = require(script.Parent:WaitForChild("FishLook"))
local function fishPop(item: string)
	local vp = Instance.new("ViewportFrame")
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, 0.45)
	vp.Size = UDim2.fromOffset(60, 60)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(200, 200, 200)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	vp.Parent = gui
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 7), Vector3.new(0, 0, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	local kind = FishLook.KindFor(item)
	local card = FishLook.Build(kind, vp, 1.4)
	-- In your free (left) hand: same look, a bit bigger than a toy, flapping. The right hand holds the rod/weapon.
	local char = player.Character
	local found = char and (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"))
	local hand: BasePart? = if found and found:IsA("BasePart") then found :: BasePart else nil
	local held = if hand then FishLook.Build(kind, workspace, 1.3) else nil
	local hold = Config.FISH_LOOK.HoldSeconds
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > hold or not vp.Parent then
			if conn then
				conn:Disconnect()
			end
			if held then
				held.model:Destroy()
			end
			return
		end
		-- On the card: side on, turning a little, tail flapping hard then calming.
		local flap = math.max(0.5, 1.6 - t * 0.5)
		FishLook.Pose(card, CFrame.Angles(0, math.rad(90) + math.sin(t * 1.5) * 0.35, 0) * CFrame.new(0, 0, -0.35), t * 16, flap, 1)
		if held and hand and hand.Parent then
			-- Held across the fist, head up a little, wriggling.
			local grip = hand.CFrame * CFrame.new(0, -0.35, -0.2) * CFrame.Angles(0, math.rad(-90), math.rad(20))
			FishLook.Pose(held, grip, t * 18, flap * 0.8, 1)
		end
	end)
	local info = TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(vp, info, { Size = UDim2.fromOffset(170, 170), Position = UDim2.fromScale(0.5, 0.32) }):Play()
	task.delay(hold - 0.5, function()
		TweenService:Create(vp, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
		task.delay(0.5, function()
			vp:Destroy()
		end)
	end)
end

-- A caught thing that is not a fish pops up from the middle of the screen and fades.
local function catchPop(text: string)
	local pop = Instance.new("TextLabel")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.45)
	pop.Size = UDim2.fromOffset(60, 60)
	pop.BackgroundTransparency = 1
	pop.Text = text
	pop.TextColor3 = Color3.fromRGB(255, 230, 120)
	pop.TextStrokeTransparency = 0.2
	pop.Font = Enum.Font.GothamBlack
	pop.TextScaled = true
	pop.Parent = gui
	local info = TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(pop, info, { Size = UDim2.fromOffset(150, 150), Position = UDim2.fromScale(0.5, 0.32) }):Play()
	task.delay(0.9, function()
		TweenService:Create(pop, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.5, function()
			pop:Destroy()
		end)
	end)
end

-- Small camera shake while the fish pulls (after the camera scripts have placed the camera).
RunService:BindToRenderStep("FishFightShake", Enum.RenderPriority.Camera.Value + 1, function()
	if pullNow and state == "Reeling" then
		local d = math.rad(Config.FISH_FIGHT.ShakeDegrees)
		local t = os.clock()
		camera.CFrame = camera.CFrame * CFrame.Angles(math.sin(t * 41) * d, math.cos(t * 37) * d, 0)
	end
end)

local statusToken = 0
local function setStatus(text: string?, seconds: number?)
	statusToken += 1
	local mine = statusToken
	status.Text = text or ""
	status.Visible = text ~= nil
	if seconds then
		task.delay(seconds, function()
			if statusToken == mine then
				status.Visible = false
			end
		end)
	end
end

local function stopReel()
	reel = nil
	bar.Visible = false
	pullNow = false
end

-- Touch: straight ahead of the camera, at MOBILE_HUD_CAST_RANGE of the full cast range.
local function aheadPoint(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if not root or flat.Magnitude < 1e-3 then
		return nil
	end
	local p = root.Position + flat.Unit * (Config.FISH_CAST_RANGE * Config.MOBILE_HUD_CAST_RANGE)
	return Vector3.new(p.X, Config.RAFT_DECK_Y, p.Z)
end

local function aimPoint(): Vector3?
	if HudBus.AutoAim() then
		return aheadPoint()
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	-- Where the mouse ray meets sea level (the deck height until real water exists).
	if math.abs(ray.Direction.Y) < 1e-3 then
		return nil
	end
	local t = (Config.RAFT_DECK_Y - ray.Origin.Y) / ray.Direction.Y
	if t <= 0 then
		-- Looking up: cast straight ahead at full range.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local flat = Vector3.new(ray.Direction.X, 0, ray.Direction.Z)
		if flat.Magnitude < 1e-3 then
			return nil
		end
		return root.Position + flat.Unit * Config.FISH_CAST_RANGE
	end
	return ray.Origin + ray.Direction * t
end

local holding = false

local function press()
	if state == "Idle" then
		local p = aimPoint()
		if p then
			state = "Waiting"
			setStatus("Casting...")
			requestEvent:FireServer("Cast", p)
			ActionAnims.Play("Cast", 1.2)
		end
	elseif state == "Waiting" then
		requestEvent:FireServer("Cancel")
	elseif state == "Bite" then
		requestEvent:FireServer("Hook")
		ActionAnims.Play("Reel", 1.3)
	end
end

-- Show the rod in your hand while it is the picked tool (the crew sees it too; server: ToolLookService).
local rodHeld = false
HudBus.StateChanged:Connect(function(key: string)
	local out = HudBus.GetState("Tool") == "Rod"
	if key == "Tool" and out ~= rodHeld then
		rodHeld = out
		requestEvent:FireServer("Hold", out)
	end
end)
player.CharacterAdded:Connect(function()
	if rodHeld then
		task.wait(1)
		requestEvent:FireServer("Hold", true)
	end
end)

-- Fishing keys only work with the rod in hand (tool bar, Toolbar.client.luau); a cast already out can be finished.
local function rodInHand(): boolean
	return HudBus.GetState("Tool") == "Rod" or state ~= "Idle"
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not rodInHand() then
		return
	end
	if input.KeyCode == Enum.KeyCode.E or (input.UserInputType == Enum.UserInputType.MouseButton1 and state == "Idle") then
		holding = true
		press()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and (state == "Bite" or state == "Reeling") then
		holding = true
		if state == "Bite" then
			press()
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = false
	end
end)

-- Mobile "Fish" button (MobileHud.client.luau): press = E down, release = E up (hold to reel).
HudBus.RegisterAction("Fish", function(down: boolean)
	if down and not rodInHand() then
		return
	end
	holding = down
	if down then
		press()
	end
end)
-- The button's label follows the fishing state (Idle | Waiting | Bite | Reeling).
RunService.Heartbeat:Connect(function()
	HudBus.SetState("FishState", state)
end)

RunService.RenderStepped:Connect(function(dt)
	local r = reel
	if state ~= "Reeling" or not r then
		return
	end
	local now = os.clock()
	local t = now - reelStart

	-- Catch zone physics. Stay a bit under the server's speed limit so moves are never clamped.
	local accel = if holding then Config.FISH_ZONE_RISE_ACCEL else -Config.FISH_ZONE_FALL_ACCEL
	if r.easy then -- a helping hand for the first catches: the zone drifts toward the fish
		accel += (FishMotion.Position(r.pattern, t) - zone) * Config.FISH_EASY.Assist * 3
	end
	local maxSpeed = Config.FISH_ZONE_MAX_SPEED * 0.9
	zoneVel = math.clamp(zoneVel + accel * dt, -maxSpeed, maxSpeed)
	local half = r.zone / 2
	zone += zoneVel * dt
	if zone < half or zone > 1 - half then
		zone = math.clamp(zone, half, 1 - half)
		zoneVel = 0
	end

	-- Predict progress; the server's "Progress" messages correct it.
	local fishY = FishMotion.Position(r.pattern, t)
	local inZone = FishMotion.InZone(fishY, zone, r.zone)
	if inZone then
		progress = math.min(progress + r.gain * dt, 1)
	else
		progress = math.max(progress - r.loss * dt, r.floor)
	end
	-- Fishing fight: same tension rule as the server (it decides the snap).
	local fight = Config.FISH_FIGHT
	pullNow = FishMotion.Pulling(r.pattern, t)
	if pullNow and inZone then
		tension = math.min(tension + r.tensionRise * r.speed * dt, 1)
	else
		tension = math.max(tension - fight.TensionDrain * dt, 0)
	end
	tensionFill.Size = UDim2.fromScale(1, tension)
	tensionFill.BackgroundColor3 = if tension > 0.6 then Color3.fromRGB(255, 40, 30) else Color3.fromRGB(255, 150, 60)
	pullLabel.Visible = pullNow
	fishIcon.TextColor3 = if pullNow then Color3.fromRGB(255, 90, 70) else Color3.fromRGB(255, 230, 120)

	zoneFrame.Size = UDim2.fromScale(1, r.zone)
	zoneFrame.Position = UDim2.fromScale(0, 1 - zone)
	fishIcon.Position = UDim2.fromScale(0.5, 1 - fishY)
	progressFill.Size = UDim2.fromScale(1, progress)

	if now - lastZoneSent >= 1 / Config.FISH_ZONE_UPDATES_PER_SEC then
		lastZoneSent = now
		requestEvent:FireServer("Zone", zone)
	end
end)

local END_TEXT = {
	["got away"] = "🐟💨 Try again!",
	["too slow"] = "🐟💨 Try again!",
	["line snapped"] = "🎣 Try again!",
	["cancelled"] = "🎣",
	["died"] = "🎣",
}

requestEvent.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	local Audio = require(script.Parent:WaitForChild("Audio")) :: any
	if kind == "Cast" then
		if a then
			Audio.Play("Cast") -- the line flies out, then lands
			task.delay(0.7, function()
				Audio.Play("Plop")
			end)
			state = "Waiting"
			setStatus("🎣 ... 🐟")
		else
			state = "Idle"
			setStatus("Can't cast: " .. tostring(b), 1.6)
		end
	elseif kind == "Bite" then
		Audio.Play("Nibble")
		state = "Bite"
		-- the big "NOW!" moment: one word, a bounce, the bobber sound (brother A 2026-12-12: easy for a young kid)
		setStatus(withKey("❗ NOW! ❗", "  %s"))
		status.TextColor3 = Color3.fromRGB(255, 120, 90)
		local grow = Instance.new("UIScale")
		grow.Scale = 1.8
		grow.Parent = status
		TweenService:Create(grow, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.25 }):Play()
		task.delay(Config.FISH_BITE_WINDOW, function()
			grow:Destroy()
		end)
	elseif kind == "Rebite" then -- missed it: no problem, the fish comes back
		state = "Waiting"
		status.TextColor3 = Color3.fromRGB(235, 245, 255)
		setStatus("🎣 ... 🐟")
	elseif kind == "Hook" then
		if not a and b ~= "no bite yet" then
			setStatus("Missed: " .. tostring(b), 1.6)
		end
	elseif kind == "Reel" then
		Audio.Play("Reel")
		state = "Reeling"
		status.TextColor3 = Color3.fromRGB(235, 245, 255)
		setStatus(withKey("⬆️ Hold", " %s"))
		reel = {
			pattern = a.pattern,
			zone = a.zone,
			gain = a.gain,
			loss = a.loss,
			maxSeconds = a.maxSeconds,
			speed = if typeof(a.speed) == "number" then a.speed else 1,
			easy = a.easy == true,
			tensionRise = if typeof(a.tensionRise) == "number" then a.tensionRise else Config.FISH_FIGHT.TensionRise,
			floor = if typeof(a.floor) == "number" then a.floor else 0,
		}
		tension = 0
		pullNow = false
		reelStart = os.clock()
		zone = 0.5
		zoneVel = 0
		progress = a.start
		bar.Visible = true
	elseif kind == "Progress" then
		if typeof(a) == "number" then
			progress = a
		end
		if typeof(b) == "number" then
			tension = b
		end
	elseif kind == "Caught" then
		Audio.Play("FishOut")
		task.delay(0.5, function()
			Audio.Play("Flop")
		end)
		if b then -- a new kind for the log book
			task.delay(0.2, function()
				Audio.Play("Sparkle")
			end)
		end
		state = "Idle"
		stopReel()
		status.TextColor3 = Color3.fromRGB(255, 230, 120)
		local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo")) :: any
		setStatus((if b then "NEW! " else "") .. ItemInfo.Label(tostring(a)) .. "!", 2.5)
		if (Config.FISH_TYPES :: any)[tostring(a)] then
			fishPop(tostring(a))
		else
			catchPop(ItemInfo.Get(tostring(a)).Icon)
		end
	elseif kind == "Ended" then
		state = "Idle"
		stopReel()
		status.TextColor3 = Color3.fromRGB(235, 245, 255)
		setStatus(END_TEXT[a] or tostring(a), 1.8)
	elseif kind == "Eat" then
		if a then
			setStatus(("Ate a %s (+%d food)"):format(tostring(b), tonumber(c) or 0), 1.6)
		else
			setStatus("Can't eat: " .. tostring(b), 1.6)
		end
	end
end)

player.CharacterAdded:Connect(function()
	if state ~= "Idle" then
		state = "Idle"
		stopReel()
	end
end)
