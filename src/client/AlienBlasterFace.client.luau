--!strict
-- The Alien Blaster is alive (a/guns-2, boss 2026-12-14; Config.GUNS AlienBlaster, GunService, GunLook "Face").
-- Every client draws the face on every held Alien Blaster it can see, from the holder's attributes (GunService):
--   Mad    (shot in the last MadSeconds): brows down, eyes scrunched, gritted teeth
--   Panic  (BlasterHot): eyes wide, tiny pupils, wobbly "O" mouth, sweat drops running down, steam puffs
--   Idle   blinks, looks around, now and then a big yawn
-- The body warms from lime to orange as BlasterHeat climbs. Kid-friendly: goofy-mad, never scary.
-- If the entry has FaceImages (Blender face maps uploaded: Idle, Mad, Panic, Blink, Yawn), those pictures are swapped
-- instead of the drawn face. Looks only: the server decides every shot and the heat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DEF: any = nil
for _, g in Config.GUNS.List do
	if g.Name == "AlienBlaster" then
		DEF = g
	end
end
if not DEF then
	return
end
local IMAGES: { [string]: string }? = DEF.FaceImages
local MAD_SECONDS = 0.6
local LIME = Color3.fromRGB(130, 235, 90)
local HOT = Color3.fromRGB(255, 140, 50)
local DARK = Color3.fromRGB(30, 40, 30)

type Face = {
	gui: SurfaceGui, image: ImageLabel?, eyes: { { white: Frame, pupil: Frame, lid: Frame, brow: Frame } },
	mouth: Frame, teeth: Frame, sweat: { Frame }, body: BasePart?, steam: ParticleEmitter?,
	nextBlink: number, blinkUntil: number, nextLook: number, look: Vector2, nextYawn: number, yawnUntil: number,
}
local faces: { [BasePart]: Face } = {}

local function frame(parent: Instance, color: Color3, pos: UDim2, size: UDim2, round: boolean?, z: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	if round then
		Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
	end
	f.Parent = parent
	return f
end

local function makeFace(part: BasePart): Face
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FaceGui"
	gui.Face = Enum.NormalId.Back -- toward the holder
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 0.3
	gui.MaxDistance = 120
	gui.Parent = part
	local now = os.clock()
	local f: Face = { gui = gui, image = nil, eyes = {}, mouth = nil :: any, teeth = nil :: any, sweat = {}, body = nil, steam = nil,
		nextBlink = now + 2, blinkUntil = 0, nextLook = now + 1, look = Vector2.zero, nextYawn = now + 10, yawnUntil = 0 }
	if IMAGES then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = IMAGES.Idle or ""
		img.Parent = gui
		f.image = img
	else
		for _, x in { 0.3, 0.7 } do
			local white = frame(gui, Color3.new(1, 1, 1), UDim2.fromScale(x, 0.4), UDim2.fromScale(0.3, 0.46), true, 1)
			local pupil = frame(white, DARK, UDim2.fromScale(0.5, 0.55), UDim2.fromScale(0.45, 0.45), true, 2)
			local shine = frame(pupil, Color3.new(1, 1, 1), UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.3, 0.3), true, 3)
			shine.ZIndex = 3
			local lid = Instance.new("Frame") -- eyelid: grows down from the top
			lid.BackgroundColor3 = LIME
			lid.BorderSizePixel = 0
			lid.Size = UDim2.fromScale(1, 0)
			lid.ZIndex = 4
			lid.Parent = white
			white.ClipsDescendants = true
			local brow = frame(gui, DARK, UDim2.fromScale(x, 0.12), UDim2.fromScale(0.3, 0.07), true, 5)
			table.insert(f.eyes, { white = white, pupil = pupil, lid = lid, brow = brow })
		end
		f.mouth = frame(gui, DARK, UDim2.fromScale(0.5, 0.82), UDim2.fromScale(0.3, 0.08), true, 1)
		f.teeth = frame(f.mouth, Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.85, 0.6), false, 2)
		for i = 1, 3 do -- gaps between the teeth
			frame(f.teeth, DARK, UDim2.fromScale(i / 4, 0.5), UDim2.new(0, 2, 1, 0), false, 3)
		end
		for _, x in { 0.08, 0.92 } do
			local drop = frame(gui, Color3.fromRGB(120, 210, 255), UDim2.fromScale(x, 0.2), UDim2.fromScale(0.09, 0.14), true, 6)
			drop.Visible = false
			table.insert(f.sweat, drop)
		end
	end
	local body = part.Parent and part.Parent:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		f.body = body
		f.steam = body:FindFirstChild("Steam") :: ParticleEmitter?
	end
	return f
end

local function holderOf(part: BasePart): Player?
	local char = part:FindFirstAncestorWhichIsA("Model")
	while char and not char:FindFirstChildOfClass("Humanoid") do
		char = char.Parent and char.Parent:FindFirstAncestorWhichIsA("Model")
	end
	return if char then Players:GetPlayerFromCharacter(char) else nil
end

local function draw(f: Face, mood: string, now: number, heat: number)
	local blink = now < f.blinkUntil
	local yawn = mood == "Idle" and now < f.yawnUntil
	if f.body then
		f.body.Color = LIME:Lerp(HOT, math.clamp(heat, 0, 1))
	end
	if f.steam then
		f.steam.Enabled = mood == "Panic"
	end
	local img = f.image
	if img and IMAGES then
		local key = if mood ~= "Idle" then mood elseif yawn then "Yawn" elseif blink then "Blink" else "Idle"
		img.Image = IMAGES[key] or IMAGES.Idle or ""
		return
	end
	local wobble = math.sin(now * 30) * 0.03
	for i, e in f.eyes do
		local side = if i == 1 then -1 else 1
		local lid: number, pupilSize: number, browY: number, browTilt: number, look: Vector2 = 0.1, 0.45, 0.12, 0, Vector2.zero
		if mood == "Mad" then
			lid, pupilSize, browY, browTilt, look = 0.4, 0.5, 0.2, 25 * side, Vector2.zero
		elseif mood == "Panic" then
			lid, pupilSize, browY, browTilt, look = 0, 0.22, 0.06, -20 * side, Vector2.new(wobble, wobble)
		else
			lid = if blink then 1 elseif yawn then 0.65 else 0.1
			pupilSize, browY, browTilt, look = 0.45, 0.12, 0, f.look
		end
		e.lid.Size = UDim2.fromScale(1, lid)
		e.pupil.Size = UDim2.fromScale(pupilSize, pupilSize)
		e.pupil.Position = UDim2.fromScale(0.5 + look.X, 0.55 + look.Y)
		e.white.Size = if mood == "Panic" then UDim2.fromScale(0.34, 0.52) else UDim2.fromScale(0.3, 0.46)
		e.brow.Position = UDim2.fromScale(if i == 1 then 0.3 else 0.7, browY)
		e.brow.Rotation = browTilt
	end
	local m = f.mouth
	if mood == "Mad" then -- gritted teeth
		m.Size = UDim2.fromScale(0.36, 0.14)
		f.teeth.Visible = true
	elseif mood == "Panic" then -- a wobbly "O"
		m.Size = UDim2.fromScale(0.16 + wobble, 0.2 - wobble)
		f.teeth.Visible = false
	elseif yawn then -- a big yawn
		m.Size = UDim2.fromScale(0.24, 0.3)
		f.teeth.Visible = false
	else -- a small content line
		m.Size = UDim2.fromScale(0.26, 0.06)
		f.teeth.Visible = false
	end
	for i, d in f.sweat do
		d.Visible = mood == "Panic"
		if d.Visible then
			local t = (now * 1.2 + i * 0.5) % 1
			d.Position = UDim2.fromScale(if i == 1 then 0.08 else 0.92, 0.15 + t * 0.7)
			d.BackgroundTransparency = t * 0.8
		end
	end
end

local scanClock = 0
RunService.RenderStepped:Connect(function(dt)
	scanClock += dt
	if scanClock >= 0.3 then -- find held blasters (and forget gone ones)
		scanClock = 0
		for part in faces do
			if not part:IsDescendantOf(workspace) then
				faces[part] = nil
			end
		end
		for _, p in Players:GetPlayers() do
			local held = p.Character and p.Character:FindFirstChild("HeldTool")
			if held and held:GetAttribute("Gun") == "AlienBlaster" then
				local facePart = held:FindFirstChild("Face")
				if facePart and facePart:IsA("BasePart") and not faces[facePart] then
					faces[facePart] = makeFace(facePart)
				end
			end
		end
	end
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local cam = workspace.CurrentCamera
	for part, f in faces do
		if cam and (cam.CFrame.Position - part.Position).Magnitude > 120 then
			continue
		end
		local holder = holderOf(part)
		local hot = holder and holder:GetAttribute("BlasterHot") == true
		local shotAt = holder and holder:GetAttribute("BlasterShotAt")
		local heat = holder and holder:GetAttribute("BlasterHeat")
		local mood = if hot then "Panic" elseif typeof(shotAt) == "number" and serverNow - shotAt < MAD_SECONDS then "Mad" else "Idle"
		if mood == "Idle" then
			if now >= f.nextBlink then
				f.blinkUntil = now + 0.13
				f.nextBlink = now + 2 + math.random() * 2.5
			end
			if now >= f.nextLook then
				f.look = Vector2.new((math.random() - 0.5) * 0.4, (math.random() - 0.5) * 0.25)
				f.nextLook = now + 1.2 + math.random() * 2
			end
			if now >= f.nextYawn then
				f.yawnUntil = now + 1.6
				f.nextYawn = now + 12 + math.random() * 10
			end
		else
			f.nextYawn = math.max(f.nextYawn, now + 8) -- no yawning mid-fight
		end
		draw(f, mood, now, if typeof(heat) == "number" then heat else 0)
	end
end)
