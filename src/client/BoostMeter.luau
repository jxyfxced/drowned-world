--!strict
-- BoostMeter (brother A 2026-12-14: "better boost and underwater boost ui"). One round boost widget shared by the
-- boat boost (BoatHud.client) and the underwater burst kick (Swim.client). No text:
--   * a ring of dots around a big icon: fills while it recharges, drains while the boost runs, pulses/glows when ready
--   * the input in the middle-bottom: the key on PC, the button picture on a controller (KeyHint.Chip); on a phone the
--     whole widget is a big round button (tap = boost)
--   * a small "whoosh" pop when used, a shake when pressed too early
-- Size scales with the screen height (phones too). It only shows things; the callers keep every boost rule.
local TweenService = game:GetService("TweenService")

local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

local DOTS = 20

export type Options = {
	parent: Instance,
	name: string,
	position: UDim2, -- where its centre goes
	anchor: Vector2?,
	icon: string,
	fill: Color3, -- the ring while charging
	ready: Color3, -- the glow when ready
	active: Color3, -- the ring while boosting
	body: Color3,
	key: Enum.KeyCode?,
	pad: Enum.KeyCode?,
	onTap: (() -> ())?, -- phones: tap the widget
}

export type Meter = {
	Frame: GuiObject,
	Update: (self: Meter, share: number, state: string) -> (), -- share 0..1 of the ring lit; state "charge"|"ready"|"active"
	Whoosh: (self: Meter) -> (),
	Shake: (self: Meter) -> (),
	SetVisible: (self: Meter, on: boolean) -> (),
	DockTouch: (self: Meter, buttonName: string) -> (),
}

local BoostMeter = {}

function BoostMeter.new(o: Options): Meter
	local holder = Instance.new("TextButton") -- a button so phones can tap it; ignored on PC / controller
	holder.Name = o.name
	holder.Text = ""
	holder.AutoButtonColor = false
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = o.anchor or Vector2.new(0.5, 0.5)
	holder.Position = o.position
	holder.Size = UDim2.fromScale(0.11, 0.11)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeYY -- scales with screen height
	holder.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(58, 58)
	limit.MaxSize = Vector2.new(96, 96)
	limit.Parent = holder
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1.25, 1.25)
	glow.BackgroundColor3 = o.ready
	glow.BackgroundTransparency = 1
	glow.Parent = holder
	Instance.new("UICorner", glow).CornerRadius = UDim.new(1, 0)

	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.72, 0.72)
	disc.BackgroundColor3 = o.body
	disc.ZIndex = 2
	disc.Parent = holder
	Instance.new("UICorner", disc).CornerRadius = UDim.new(1, 0)
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Color3.new(1, 1, 1)
	edge.Thickness = 3
	edge.Parent = disc
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 200))
	grad.Rotation = 90
	grad.Parent = disc

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.45)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.Text = o.icon
	icon.TextScaled = true
	icon.Font = Enum.Font.FredokaOne
	icon.ZIndex = 3
	icon.Parent = disc

	local chip = KeyHint.Chip(disc, o.key, o.pad, 26, 14)
	chip.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Frame.Position = UDim2.fromScale(0.5, 0.98)
	chip.Frame.ZIndex = 5

	local dots: { Frame } = {}
	for i = 1, DOTS do
		local a = math.rad((i - 1) / DOTS * 360)
		local d = Instance.new("Frame")
		d.Name = "Dot" .. i
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.fromScale(0.5 + 0.44 * math.sin(a), 0.5 - 0.44 * math.cos(a)) -- clockwise from the top
		d.Size = UDim2.fromScale(0.11, 0.11)
		d.BackgroundColor3 = Color3.fromRGB(25, 30, 45)
		d.BackgroundTransparency = 0.35
		d.ZIndex = 2
		d.Parent = holder
		Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
		dots[i] = d
	end

	holder.Parent = o.parent
	holder.Activated:Connect(function()
		if o.onTap and KeyHint.Mode() == "Touch" then
			o.onTap()
		end
	end)

	local m = {} :: any
	m.Frame = holder
	local lastState = ""
	function m.Update(_self: Meter, share: number, state: string)
		local lit = math.floor(math.clamp(share, 0, 1) * DOTS + 0.5)
		local col = if state == "active" then o.active elseif state == "ready" then o.ready else o.fill
		for i, d in dots do
			local on = i <= lit
			d.BackgroundColor3 = if on then col else Color3.fromRGB(25, 30, 45)
			d.BackgroundTransparency = if on then 0 else 0.35
		end
		if state == "ready" then
			local p = 0.5 + 0.5 * math.sin(os.clock() * 5)
			glow.BackgroundTransparency = 0.45 + 0.3 * p
			edge.Color = o.ready
			icon.TextTransparency = 0
		elseif state == "active" then
			glow.BackgroundTransparency = 0.3
			glow.BackgroundColor3 = o.active
			edge.Color = Color3.new(1, 1, 1)
			icon.TextTransparency = 0
		else
			glow.BackgroundTransparency = 1
			edge.Color = Color3.fromRGB(120, 130, 150)
			icon.TextTransparency = 0.45 -- dim while it recharges
		end
		if state ~= "active" then
			glow.BackgroundColor3 = o.ready
		end
		if state == "ready" and lastState == "charge" then
			scale.Scale = 1.15 -- a little "ready!" bump
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		lastState = state
	end
	function m.Whoosh(_self: Meter)
		scale.Scale = 1.35
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		local ring = Instance.new("Frame") -- a ring that flies out and fades
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.8, 0.8)
		ring.BackgroundTransparency = 1
		ring.ZIndex = 1
		ring.Parent = holder
		Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
		local st = Instance.new("UIStroke")
		st.Color = o.active
		st.Thickness = 5
		st.Parent = ring
		local info = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ring, info, { Size = UDim2.fromScale(1.8, 1.8) }):Play()
		TweenService:Create(st, info, { Transparency = 1, Thickness = 1 }):Play()
		task.delay(0.45, function()
			ring:Destroy()
		end)
	end
	local base = o.position
	function m.Shake(_self: Meter)
		local here = holder.Position
		local t = TweenService:Create(holder, TweenInfo.new(0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Position = here + UDim2.fromOffset(5, 0) })
		t:Play()
		t.Completed:Once(function()
			holder.Position = here
		end)
	end
	-- Phones: sit on top of MobileHud's thumb button of this name (its emoji hidden), so the tap spot is where a thumb
	-- already is; anywhere else, back in its own spot. Call every frame; the lookup runs at most once a second.
	local dock: GuiObject? = nil
	local lookAt = 0
	function m.DockTouch(_self: Meter, buttonName: string)
		local touch = KeyHint.Mode() == "Touch" and holder.Visible
		if touch and not (dock and dock.Parent) and os.clock() >= lookAt then
			lookAt = os.clock() + 1
			local hud = (o.parent :: any).Parent and (o.parent :: any).Parent:FindFirstChild("MobileHud")
			local b = hud and hud:FindFirstChild(buttonName, true)
			dock = if b and b:IsA("GuiObject") then b else nil
		end
		local want: Instance = if touch and dock and dock.Parent then dock else o.parent
		if holder.Parent ~= want then
			holder.Parent = want
			local old = dock
			if want == o.parent and old and old:IsA("TextButton") then
				old.TextTransparency = 0 -- give the button its own look back
				old.BackgroundTransparency = 0
				local st = old:FindFirstChildOfClass("UIStroke")
				if st then
					st.Enabled = true
				end
			end
			if want == o.parent then
				holder.AnchorPoint = o.anchor or Vector2.new(0.5, 0.5)
				holder.Position = base
				holder.Size = UDim2.fromScale(0.11, 0.11)
				holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
			else
				holder.AnchorPoint = Vector2.new(0.5, 0.5)
				holder.Position = UDim2.fromScale(0.5, 0.5)
				holder.Size = UDim2.fromScale(1.15, 1.15)
				holder.SizeConstraint = Enum.SizeConstraint.RelativeXY
				holder.ZIndex = 10
			end
		end
		if dock and want == dock and dock:IsA("TextButton") then
			dock.TextTransparency = 1
			dock.BackgroundTransparency = 1
			local st = dock:FindFirstChildOfClass("UIStroke")
			if st then
				st.Enabled = false
			end
		end
	end
	function m.SetVisible(_self: Meter, on: boolean)
		if on == holder.Visible then
			return
		end
		holder.Visible = on
		if on then
			scale.Scale = 0.6
			TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	return m :: Meter
end

return BoostMeter
