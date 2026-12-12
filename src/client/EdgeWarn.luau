--!strict
-- Edge warnings (brother A 2026-12-11, about a big red "GLOWJAW SEES YOU! GO TO THE LIGHT!" across the screen: "the
-- warning not only his but all like it" go; "if they have to read, it has to be very important information").
-- Show, don't tell: every danger warning is a small glowing cue at the screen EDGE, on the side the danger is, that
-- slides round the edge as it moves (in front = the top edge). Plus a coloured vignette pulse and a sound. Nothing in
-- the middle of the view; at most 3 tiny words under a cue, and only when a kid can't get it without them.
-- A "guide" cue is the friendly kind (go HERE: the fire, a crack to fix): on screen it sits just above the spot and
-- points down at it; off screen it waits at the edge pointing the way.
-- Display only: the server still decides who is warned; scripts call this when their replicated state says so.
--
-- API (one ScreenGui; the per-frame placing runs only while a cue is up):
--   EdgeWarn.Show(id, opts)  -- shows (or updates) the cue `id`; see Opts
--   EdgeWarn.Hide(id)
--   EdgeWarn.Pulse(color, times?) -- just the screen-edge pulse
-- Sides stay between 18% and 55% of the screen height, so the joystick, action buttons and toolbar stay clear.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local HudZones = require(script.Parent:WaitForChild("HudZones"))
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

export type Opts = {
	look: string?, -- "Eyes" (two glowing eyes) or "Icon" (a glowing round badge with `icon` in it, the default)
	icon: string?, -- the picture in the badge (an emoji)
	color: Color3?, -- the glow
	at: (() -> Vector3?)?, -- where it is in the world; nil = it has no place (a storm): the cue sits at the top edge
	topIfLost: boolean?, -- when `at` gives nothing: sit at the top edge instead of hiding
	near: number?, -- hide while the player is within this many studs of `at` (a guide you've already reached)
	guide: boolean?, -- a "go here" cue (see above)
	word: string?, -- at most 3 small words under the cue
	sound: string?, -- an Audio (Config.AUDIO_SFX) name played once when it shows, from `at` when there is one
	pitch: number?,
	pulse: Color3?, -- a screen-edge pulse of this colour when it shows
	seconds: number?, -- hides by itself after this
	draw: ((Frame) -> ())?, -- draws the picture into the badge instead of `icon` (e.g. HomeIcon.Draw)
}

type Cue = {
	id: string,
	opts: Opts,
	root: Frame,
	fades: { { any } }, -- (object, property, base value): the cue fades over the HUD / the player
	glows: { Frame },
	pointer: TextLabel,
	born: number,
	token: number,
	x: number?,
	y: number?,
	side: number?, -- 1 = right edge, -1 = left edge (kept while the danger is about straight behind: no flicker)
}

local EdgeWarn = {}
local shownEvent = Instance.new("BindableEvent")
EdgeWarn.Shown = shownEvent.Event -- (id) fired when a new cue appears

local player = Players.LocalPlayer
local UI = (Config :: any).UI_PHONE
local DEFAULT_COLOR = Color3.fromRGB(255, 70, 60)
local TOP_SPAN = math.rad(55) -- straight ahead +- this: the top edge; further round: down the sides
local BEHIND_HOLD = math.rad(25) -- about straight behind (within this of 180°): the cue stays on the side it was on

local gui = Instance.new("ScreenGui")
gui.Name = "EdgeWarn"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = -1 -- under the HUD (brother A 2026-12-12 phone test: Help! sat on the objectives and health bar)
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame") -- hidden during cutscenes (Cutscene.client owns every screen's Enabled)
holder.Name = "Holder"
holder.Size = UDim2.fromScale(1, 1)
holder.BackgroundTransparency = 1
holder.Parent = gui
local function syncCutscene()
	holder.Visible = player:GetAttribute("InCutscene") == nil
end
player:GetAttributeChangedSignal("InCutscene"):Connect(syncCutscene)
syncCutscene()

-- Screen-edge pulse ----------------------------------------------------------------------------------------------

local edges: { Frame } = {}
for _, side in { "Top", "Bottom", "Left", "Right" } do
	local f = Instance.new("Frame")
	f.Name = "Pulse" .. side
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Visible = false
	local vertical = side == "Top" or side == "Bottom"
	f.Size = if vertical then UDim2.fromScale(1, 0.18) else UDim2.fromScale(0.12, 1)
	f.AnchorPoint = if side == "Bottom" then Vector2.new(0, 1) elseif side == "Right" then Vector2.new(1, 0) else Vector2.zero
	f.Position = if side == "Bottom" then UDim2.fromScale(0, 1) elseif side == "Right" then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
	local g = Instance.new("UIGradient")
	g.Rotation = if side == "Top" then 90 elseif side == "Bottom" then -90 elseif side == "Left" then 0 else 180
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.65), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	f.Parent = holder
	table.insert(edges, f)
end

local pulseToken = 0
function EdgeWarn.Pulse(color: Color3, times: number?)
	if player:GetAttribute("InCutscene") ~= nil then
		return
	end
	pulseToken += 1
	local mine = pulseToken
	task.spawn(function()
		for _ = 1, times or 2 do
			if pulseToken ~= mine then
				return
			end
			for _, f in edges do
				f.BackgroundColor3 = color
				f.BackgroundTransparency = 0.2
				f.Visible = true
				TweenService:Create(f, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			end
			task.wait(0.6)
		end
		if pulseToken == mine then
			for _, f in edges do
				f.Visible = false
			end
		end
	end)
end

-- Cue looks ---------------------------------------------------------------------------------------------------------

local function circle(parent: Instance, scale: number, x: number, y: number, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(scale, scale)
	f.SizeConstraint = Enum.SizeConstraint.RelativeYY -- round, whatever the root's width
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

local function build(opts: Opts): (Frame, { Frame }, TextLabel)
	local color = opts.color or DEFAULT_COLOR
	local root = Instance.new("Frame")
	root.Name = "Cue"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.Visible = false
	local glows: { Frame } = {}
	if opts.look == "Eyes" then
		-- Two glowing eyes with slit pupils, a soft glow round each (layered see-through circles).
		for _, x in { 0.27, 0.73 } do
			table.insert(glows, circle(root, 1.25, x, 0.5, color, 0.82))
			table.insert(glows, circle(root, 0.9, x, 0.5, color, 0.6))
			local eye = circle(root, 0.58, x, 0.5, color, 0)
			local shine = Instance.new("UIGradient")
			shine.Rotation = 90
			shine.Color = ColorSequence.new(Color3.new(1, 1, 0.85), Color3.new(1, 1, 1))
			shine.Transparency = NumberSequence.new(0)
			shine.Parent = eye
			local pupil = Instance.new("Frame")
			pupil.Name = "Pupil"
			pupil.AnchorPoint = Vector2.new(0.5, 0.5)
			pupil.Position = UDim2.fromScale(0.5, 0.5)
			pupil.Size = UDim2.fromScale(0.22, 0.85)
			pupil.BackgroundColor3 = Color3.fromRGB(15, 5, 10)
			pupil.BorderSizePixel = 0
			local pc = Instance.new("UICorner")
			pc.CornerRadius = UDim.new(0.5, 0)
			pc.Parent = pupil
			pupil.Parent = eye
		end
	else
		-- A dark round badge with a coloured rim and a glow, the picture inside.
		table.insert(glows, circle(root, 1.5, 0.5, 0.5, color, 0.82))
		table.insert(glows, circle(root, 1.2, 0.5, 0.5, color, 0.6))
		local badge = circle(root, 1, 0.5, 0.5, Color3.fromRGB(22, 20, 34), 0.1)
		local rim = Instance.new("UIStroke")
		rim.Color = color
		rim.Thickness = 3
		rim.Parent = badge
		local draw = opts.draw
		if draw then
			local holderPic = Instance.new("Frame")
			holderPic.AnchorPoint = Vector2.new(0.5, 0.5)
			holderPic.Position = UDim2.fromScale(0.5, 0.5)
			holderPic.Size = UDim2.fromScale(0.68, 0.68)
			holderPic.BackgroundTransparency = 1
			holderPic.Parent = badge
			draw(holderPic)
		else
			local pic = Instance.new("TextLabel")
			pic.AnchorPoint = Vector2.new(0.5, 0.5)
			pic.Position = UDim2.fromScale(0.5, 0.5)
			pic.Size = UDim2.fromScale(0.68, 0.68)
			pic.BackgroundTransparency = 1
			pic.TextScaled = true
			pic.Text = opts.icon or "⚠️"
			pic.Parent = badge
		end
	end
	local pointer = Instance.new("TextLabel")
	pointer.Name = "Pointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundTransparency = 1
	pointer.Font = Enum.Font.GothamBlack
	pointer.TextScaled = true
	pointer.Text = "▲"
	pointer.Visible = false
	pointer.TextColor3 = color
	pointer.TextStrokeColor3 = Color3.fromRGB(20, 10, 15)
	pointer.TextStrokeTransparency = 0.2
	pointer.Parent = holder
	local text = opts.word
	if text and text ~= "" then
		local word = Instance.new("TextLabel")
		word.Name = "Word"
		word.AnchorPoint = Vector2.new(0.5, 0)
		word.Position = UDim2.new(0.5, 0, 1, 6)
		word.Size = UDim2.new(2.4, 0, 0.32, 0)
		word.BackgroundTransparency = 1
		word.Font = Enum.Font.FredokaOne
		word.TextScaled = true
		word.TextColor3 = Color3.new(1, 1, 1)
		word.TextStrokeColor3 = Color3.fromRGB(20, 10, 15)
		word.TextStrokeTransparency = 0.1
		word.Text = text
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 18
		cap.Parent = word
		word.Parent = root
	end
	root.Parent = holder
	return root, glows, pointer
end

-- Placing ----------------------------------------------------------------------------------------------------------

local cues: { [string]: Cue } = {}
local tokens = 0
local conn: RBXScriptConnection? = nil

-- A point on the edge path for an angle round the camera (0 = straight ahead, + = to the right).
-- The top HUD: compass + day pill + place name at the top centre (Config.DAY_PILL_TOP + 58 px), the mini map in the
-- top-right corner and the objective card / crew in the top-left, about as wide. The top row sits under the centre
-- stack and stops short of the corners; the sides start under the corner panels.
local function hudCorner(vp: Vector2): (number, number)
	local px = (Config :: any).MinimapPx(vp.Y) :: number
	local m = Config.MINIMAP
	return px + m.Right, GuiService:GetGuiInset().Y + m.Top + px
end

local function edgePoint(a: number, vp: Vector2, size: number, wide: number, topY: number): (number, number)
	local margin = size * (0.5 * wide + 0.55) + 10 -- the cue and its pointer stay on screen
	local cornerW, cornerBottom = hudCorner(vp)
	if math.abs(a) <= TOP_SPAN then
		local topMargin = math.max(margin, cornerW + size * 0.8 * wide)
		return vp.X / 2 + (a / TOP_SPAN) * math.max(0, vp.X / 2 - topMargin), topY
	end
	local t = (math.abs(a) - TOP_SPAN) / (math.pi - TOP_SPAN)
	local yTop = math.max(topY + size * 0.6, vp.Y * 0.18, cornerBottom + size * 0.9)
	local yLow = math.max(yTop, vp.Y * 0.55)
	return if a > 0 then vp.X - margin else margin, yTop + (yLow - yTop) * t
end

local function myPosition(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local now = os.clock()
	-- smaller on a short (phone) screen: brother A 2026-12-12 "too big, overlapping"
	local short = vp.Y < UI.ShortHeight
	local size = math.clamp(vp.Y * (if short then 0.08 else 0.09), if short then UI.CueSizeShort else 40, 72)
	-- under the compass / day pill / place name (the pointer above a top cue reaches ~1.01 x size up)
	local topY = math.max(GuiService:GetGuiInset().Y + size * 0.85 + 8, Config.DAY_PILL_TOP + 64 + size * 1.05)
	local me = myPosition()
	-- cues with no place share the top centre, side by side
	local placeless: { Cue } = {}
	for _, c in cues do
		local at = c.opts.at
		local near = c.opts.near
		local pos: Vector3? = if at then at() else nil
		if pos and near and me and (pos - me).Magnitude <= near then
			c.root.Visible = false
			c.pointer.Visible = false
			continue
		end
		local wide = if c.opts.look == "Eyes" then 2 else 1
		local x: number?, y: number?, rot: number? = nil, nil, nil
		if pos then
			if c.opts.guide then
				local sp, onScreen = cam:WorldToViewportPoint(pos)
				if onScreen and sp.X > size and sp.X < vp.X - size and sp.Y > topY + size and sp.Y < vp.Y * 0.8 then
					x, y, rot = sp.X, sp.Y - size * 1.2, 180
				end
			end
			if not x then
				local rel = cam.CFrame:PointToObjectSpace(pos)
				local a = math.atan2(rel.X, -rel.Z)
				local side = if a >= 0 then 1 else -1
				local was = c.side
				if was and side ~= was and math.abs(a) > math.pi - BEHIND_HOLD then
					a = was * math.abs(a) -- about straight behind: stay on the side it was on
					side = was
				end
				if was and side ~= was and math.abs(a) > TOP_SPAN then
					c.x, c.y = nil, nil -- crossed behind to the other side: jump there, don't slide over the middle
				end
				c.side = side
				x, y = edgePoint(a, vp, size, wide, topY)
				-- off the HUD (brother A 2026-12-12 phone test): step out past the piece it would sit on
				for _ = 1, 4 do
					local r = HudZones.Hit(x :: number, y :: number, size * 0.55)
					if not r then
						break
					end
					if math.abs(a) <= TOP_SPAN then
						y = math.min(r.y1 + size * 0.75, vp.Y * 0.4)
					elseif side < 0 then
						x = math.min(r.x1 + size * 0.75, vp.X * 0.36)
					else
						x = math.max(r.x0 - size * 0.75, vp.X * 0.64)
					end
				end
				rot = math.deg(a)
			end
		elseif at and not c.opts.topIfLost then
			c.root.Visible = false
			c.pointer.Visible = false
			continue
		else
			table.insert(placeless, c)
			continue
		end
		-- slide there (smooth round the edge), pop in when new
		local k = math.min(1, dt * 10)
		local ox, oy = c.x, c.y
		local cx = if ox then ox + ((x :: number) - ox) * k else x :: number
		local cy = if oy then oy + ((y :: number) - oy) * k else y :: number
		c.x, c.y = cx, cy
		local grow = math.min(1, (now - c.born) / 0.25)
		-- near the player (the middle of the view) a cue shrinks and fades; over a HUD piece it fades (it draws under it)
		local centre = HudZones.CentreFade(cx, cy, vp)
		local fade = math.max(centre * (1 - UI.CentreFade.Low), if HudZones.Hit(cx, cy, 0) then UI.HudFade else 0)
		local s = size * (0.5 + 0.5 * grow) * (1 + math.sin(now * 7) * 0.05) * (1 - 0.3 * centre)
		if (c :: any).fade ~= fade then
			(c :: any).fade = fade
			for _, f in c.fades do
				local base = f[3] :: number
				(f[1] :: any)[f[2]] = base + (1 - base) * fade
			end
		end
		c.root.Size = UDim2.fromOffset(s * wide, s)
		c.root.Position = UDim2.fromOffset(cx, cy)
		c.root.Visible = true
		local r = math.rad(rot :: number)
		c.pointer.Size = UDim2.fromOffset(s * 0.42, s * 0.42)
		c.pointer.Position = UDim2.fromOffset(cx + math.sin(r) * s * (0.5 * wide + 0.3), cy - math.cos(r) * s * 0.8)
		c.pointer.Rotation = rot :: number
		c.pointer.Visible = true
		for i, g in c.glows do
			local v = (if i % 2 == 1 then 0.82 else 0.6) + math.sin(now * 6) * 0.08
			g.BackgroundTransparency = v + (1 - v) * fade
		end
	end
	table.sort(placeless, function(a: Cue, b: Cue)
		return a.token < b.token
	end)
	for i, c in placeless do
		local s = size * (0.5 + 0.5 * math.min(1, (now - c.born) / 0.25)) * (1 + math.sin(now * 7) * 0.05)
		local wide = if c.opts.look == "Eyes" then 2 else 1
		local x = vp.X / 2 + (i - (#placeless + 1) / 2) * size * 1.6
		c.root.Size = UDim2.fromOffset(s * wide, s)
		c.root.Position = UDim2.fromOffset(x, topY)
		c.root.Visible = true
		c.pointer.Visible = false
		c.x, c.y = nil, nil
		for j, g in c.glows do
			g.BackgroundTransparency = (if j % 2 == 1 then 0.82 else 0.6) + math.sin(now * 6) * 0.08
		end
	end
end

local function refresh()
	if next(cues) ~= nil then
		if not conn then
			conn = RunService.RenderStepped:Connect(step)
		end
	elseif conn then
		conn:Disconnect()
		conn = nil
	end
end

function EdgeWarn.Hide(id: string)
	local c = cues[id]
	if not c then
		return
	end
	cues[id] = nil
	c.root:Destroy()
	c.pointer:Destroy()
	refresh()
end

function EdgeWarn.Show(id: string, opts: Opts)
	local old = cues[id]
	tokens += 1
	local token = tokens
	if old and old.opts.look == opts.look and old.opts.icon == opts.icon and old.opts.color == opts.color and old.opts.word == opts.word then
		old.opts = opts -- same look: keep it on screen, just follow the new place / timer
		old.token = token
	else
		if old then
			EdgeWarn.Hide(id)
		end
		local root, glows, pointer = build(opts)
		local fades: { { any } } = {}
		local isGlow: { [Instance]: boolean } = {}
		for _, g in glows do
			isGlow[g] = true
		end
		local parts: { Instance } = root:GetDescendants()
		table.insert(parts, pointer)
		for _, d in parts do
			if d:IsA("GuiObject") and not isGlow[d] then
				table.insert(fades, { d, "BackgroundTransparency", d.BackgroundTransparency })
			end
			if d:IsA("TextLabel") then
				table.insert(fades, { d, "TextTransparency", d.TextTransparency })
				table.insert(fades, { d, "TextStrokeTransparency", d.TextStrokeTransparency })
			elseif d:IsA("ImageLabel") then
				table.insert(fades, { d, "ImageTransparency", d.ImageTransparency })
			elseif d:IsA("UIStroke") then
				table.insert(fades, { d, "Transparency", d.Transparency })
			end
		end
		cues[id] = { id = id, opts = opts, root = root, fades = fades, glows = glows, pointer = pointer, born = os.clock(), token = token }
		shownEvent:Fire(id) -- KidTips: the first time a danger shows, say why it matters
		local sound, at, pulse = opts.sound, opts.at, opts.pulse
		if sound then
			-- from where it is when it's close enough to hear that way, else heard everywhere
			local from: Vector3? = if at then at() else nil
			local me = myPosition()
			if from and (not me or (from - me).Magnitude > 100) then
				from = nil
			end
			Audio.Play(sound, from, opts.pitch)
		end
		if pulse then
			EdgeWarn.Pulse(pulse)
		end
	end
	local seconds = opts.seconds
	if seconds then
		task.delay(seconds, function()
			local c = cues[id]
			if c and c.token == token then
				EdgeWarn.Hide(id)
			end
		end)
	end
	refresh()
end

return EdgeWarn
