--!strict
-- Water splashes for this screen (brother A 2026-12-11: "i want bits of water to splash, hard splashes gets a little
-- water on screen that wipes off automatically not by player").
--   WaterFx.Splash(at, power) : water droplets fly up and fall back at `at` (power 0..1: a fish jump ~0.15, jumping
--     off the raft ~0.3, a boat crash ~1). With wetScreen (boats only), a hard splash close to the camera also wets the
--     screen. The character itself makes no splash or screen drops (brother A 2026-12-12: "just focus on boats").
--   WaterFx.Top(at) : the real top of the sea at `at` (nil off open water).
--   WaterFx.Ripple(at, wide) : one quiet foam ring on open water (a swimmer's wake).
--   WaterFx.Wet(power) : drops on the screen that run down and fade by themselves (nothing to tap).
-- Real-looking water (2026-12-12, brother A: "it uses bad emoji tear drops for splashes ... a bit realistic"): shaded
-- water beads with motion streaks, a torn crown of water thrown up by the splash, a foam ring on the sea, and lens
-- beads on the screen that slide down in fits and starts leaving a wet trail, then dry. No soft mist.
-- Cheap on phones: two attachments on the terrain with three emitters (world-space particles, so they are reused),
-- five reused ring parts and at most MaxDrops small picture labels; no full-screen layer (the nightfall lag lesson).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local WaterLook = require(ReplicatedStorage.Shared:WaitForChild("WaterLook"))
local C = Config.WATER_FX

local PIC = C.Pictures
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local RING_TIME = 0.55 -- seconds a foam ring shows
local RING_TWEEN = TweenInfo.new(RING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RING_FADE = TweenInfo.new(RING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local WaterFx = {}

-- Droplets -----------------------------------------------------------------------------------------------------------

local holder: Attachment? = nil
local bits: ParticleEmitter? = nil
local crownAt: Attachment? = nil
type Crowns = { small: ParticleEmitter, big: ParticleEmitter }
local crowns: Crowns? = nil
local CROWN_SMALL, CROWN_BIG = 2.0, 4.2 -- studs: the water a splash throws up (two emitters: particle Size is read live)
-- Foam rings: a few flat see-through parts with the ring picture on top, reused in turn (no new parts per splash).
-- A particle can't be trusted to lie flat on the water, a thin part can.
type Ring = { part: Part, decal: Decal, usedAt: number }
local rings: { Ring } = {}
local ringFolder: Folder? = nil

local function getRings(): { Ring }
	if ringFolder and ringFolder.Parent then
		return rings
	end
	table.clear(rings)
	local f = Instance.new("Folder")
	f.Name = "WaterFxRings"
	f.Parent = workspace
	for _ = 1, 5 do
		local part = Instance.new("Part")
		part.Name = "FoamRing"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 1
		part.Size = Vector3.new(1, 0.05, 1)
		part.CFrame = CFrame.new(0, -500, 0)
		part.Parent = f
		local d = Instance.new("Decal")
		d.Texture = PIC.Ring
		d.Face = Enum.NormalId.Top
		d.Transparency = 1
		d.Parent = part
		table.insert(rings, { part = part, decal = d, usedAt = -math.huge })
	end
	ringFolder = f
	return rings
end

-- Where the water's top really is here (the terrain's 4-stud cells put it a little above SEA_Y): one short ray.
local surfaceParams = RaycastParams.new()
surfaceParams.FilterType = Enum.RaycastFilterType.Include
local function waterTop(at: Vector3): number?
	surfaceParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(at.X, SEA_Y + 6, at.Z), Vector3.new(0, -12, 0), surfaceParams)
	if hit and hit.Material == Enum.Material.Water then
		return hit.Position.Y
	end
	return nil
end

-- A foam ring opens fast and fades on the sea: the ring quiet longest; skipped if all five are still showing.
local function ring(at: Vector3, top: number?, wide: number)
	if not top then
		return -- not on open water (a deck, a spout top, land): drops only
	end
	local now = os.clock()
	local best: Ring? = nil
	for _, r in getRings() do
		if not best or r.usedAt < best.usedAt then
			best = r
		end
	end
	if not best or now - best.usedAt < RING_TIME then
		return
	end
	best.usedAt = now
	local part = best.part
	part.Size = Vector3.new(wide * 0.3, 0.05, wide * 0.3)
	part.CFrame = CFrame.new(at.X, top + 0.15, at.Z) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	best.decal.Transparency = 0.05
	TweenService:Create(part, RING_TWEEN, { Size = Vector3.new(wide, 0.05, wide) }):Play()
	TweenService:Create(best.decal, RING_FADE, { Transparency = 1 }):Play()
end

-- Water beads that fly up and fall straight back, and the torn crown of water a splash throws up. No soft mist.
local function emitters(): (Attachment, ParticleEmitter, Attachment, Crowns)
	if holder and holder.Parent and bits and crownAt and crownAt.Parent and crowns then
		return holder, bits, crownAt, crowns
	end
	local a = Instance.new("Attachment")
	a.Name = "WaterFx"
	a.Parent = workspace.Terrain
	local b = Instance.new("ParticleEmitter")
	b.Name = "Bits"
	WaterLook.Spray(b)
	-- small beads: real spray is many small drops, not a few big ones
	b.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(0.7, 0.36), NumberSequenceKeypoint.new(1, 0.12) })
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.8, 0.15), NumberSequenceKeypoint.new(1, 1) })
	b.Lifetime = NumberRange.new(0.55, 0.8) -- long enough to fall back into the water before fading
	b.SpreadAngle = Vector2.new(28, 28)
	b.Acceleration = Vector3.new(0, -90, 0) -- quick: up and straight back down
	b.Drag = 0.6
	b.EmissionDirection = Enum.NormalId.Top
	b.Rate = 0
	b.Parent = a
	local ca = Instance.new("Attachment")
	ca.Name = "WaterFxCrown"
	ca.Parent = workspace.Terrain
	local function crown(name: string, wide: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		WaterLook.Sheet(e)
		-- rises fast out of the water, stands a moment, then falls apart; the picture's base sits on the water
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, wide * 0.55), NumberSequenceKeypoint.new(0.3, wide), NumberSequenceKeypoint.new(1, wide * 1.08) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.45, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.3, 0.38)
		e.Speed = NumberRange.new(0)
		e.Rotation = NumberRange.new(-8, 8)
		e.Rate = 0
		e.Parent = ca
		return e
	end
	local cr = { small = crown("CrownSmall", CROWN_SMALL), big = crown("CrownBig", CROWN_BIG) }
	holder, bits, crownAt, crowns = a, b, ca, cr
	return a, b, ca, cr
end

-- Screen drops -------------------------------------------------------------------------------------------------------

local gui: ScreenGui? = nil
local live = 0
local lastWet = -math.huge

local function screen(): ScreenGui?
	if gui and gui.Parent then
		return gui
	end
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "WaterDrops"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = -5 -- under the HUD: buttons stay clear and tappable
	g.Parent = pg
	gui = g
	return g
end

-- A lens bead: lands with a small splat, then either sits and dries or slides down in fits and starts (real drops stick,
-- let go, stick again), leaving a faint wet trail that dries after it. Three short tweens per drop, nothing per frame.
local function drop(g: ScreenGui, power: number)
	live += 1
	local view = g.AbsoluteSize
	local short = math.min(view.X, view.Y)
	local big = math.random() < 0.3 + 0.35 * power
	local runs = big and math.random() < 0.8 or math.random() < 0.25 -- heavy drops run, small ones mostly sit
	local w = short * (if big then 0.05 + math.random() * 0.045 else 0.018 + math.random() * 0.022)
	local h = w * (0.92 + math.random() * 0.16) -- never a perfect circle
	-- mostly around the edges and the bottom, like spray hitting a lens, never a full cover
	local x = if math.random() < 0.5 then math.random() * 0.3 else 0.7 + math.random() * 0.3
	if math.random() < 0.3 then
		x = 0.3 + math.random() * 0.4
	end
	local y = 0.12 + math.random() * 0.75
	local holderF = Instance.new("Frame")
	holderF.BackgroundTransparency = 1
	holderF.AnchorPoint = Vector2.new(0.5, 1)
	holderF.Position = UDim2.fromScale(x, y)
	holderF.Size = UDim2.fromOffset(w, h)
	holderF.Parent = g
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = PIC.LensDrop
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(0.55, 0.55)
	img.Rotation = math.random(-25, 25)
	img.ImageTransparency = 0
	img.Parent = holderF
	local life = C.DropLife.Min + math.random() * (C.DropLife.Max - C.DropLife.Min)
	TweenService:Create(img, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) }):Play()
	local trail: ImageLabel? = nil
	if runs then
		-- the wet streak hangs from where the drop landed and stretches as it slides
		local t = Instance.new("ImageLabel")
		t.BackgroundTransparency = 1
		t.Image = PIC.LensTrail
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.new(x, 0, y, -h * 0.75)
		t.Size = UDim2.fromOffset(w * 0.42, 0)
		t.ImageTransparency = 0.1
		t.ZIndex = 0
		t.Parent = g
		trail = t
		local fall = (0.05 + math.random() * 0.16 + 0.08 * power) * view.Y
		local stick = 0.12 + math.random() * 0.35 -- sits a moment before letting go
		task.delay(stick, function()
			if not holderF.Parent then
				return
			end
			-- first slide, a short catch, then the rest (Quad In: slow to start, quicker as it goes)
			local first = fall * (0.35 + math.random() * 0.3)
			local run1 = TweenInfo.new(0.35 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(holderF, run1, { Position = UDim2.new(x, 0, y, first) }):Play()
			TweenService:Create(t, run1, { Size = UDim2.fromOffset(w * 0.42, first + h * 0.5) }):Play()
			task.delay(run1.Time + 0.1 + math.random() * 0.25, function()
				if not holderF.Parent then
					return
				end
				local run2 = TweenInfo.new(0.45 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				TweenService:Create(holderF, run2, { Position = UDim2.new(x, 0, y, fall), Size = UDim2.fromOffset(w * 0.82, h * 0.9) }):Play()
				TweenService:Create(t, run2, { Size = UDim2.fromOffset(w * 0.38, fall + h * 0.4) }):Play()
			end)
		end)
	end
	-- dries: the bead shrinks a little and fades, the trail fades a bit after it
	local dry = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(math.max(0.3, life - 0.55), function()
		TweenService:Create(img, dry, { ImageTransparency = 1, Size = UDim2.fromScale(0.75, 0.7) }):Play()
		if trail then
			TweenService:Create(trail, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
		end
	end)
	task.delay(life + 0.35, function()
		holderF:Destroy()
		if trail then
			trail:Destroy()
		end
		live -= 1
	end)
end

function WaterFx.Wet(power: number)
	local now = os.clock()
	if now - lastWet < C.Cooldown then
		return
	end
	lastWet = now
	local g = screen()
	if not g then
		return
	end
	local n = math.floor(3 + 6 * math.clamp(power, 0, 1))
	for _ = 1, math.min(n, C.MaxDrops - live) do
		drop(g, power)
	end
end

-- The real top of the sea here (terrain cells put it a little above the sea line), nil off open water.
function WaterFx.Top(at: Vector3): number?
	return waterTop(at)
end

-- A quiet ripple ring on open water at `at` (a swimmer's wake, SwimLook.client): no drops, skipped if every ring is busy.
function WaterFx.Ripple(at: Vector3, wide: number)
	ring(at, waterTop(at), wide)
end

function WaterFx.Splash(at: Vector3, power: number, wetScreen: boolean?)
	power = math.clamp(power, 0, 1)
	local camera = workspace.CurrentCamera
	local a, b, ca, cr = emitters()
	local top = if math.abs(at.Y - SEA_Y) <= 2 then waterTop(at) else nil
	if top then
		at = Vector3.new(at.X, top, at.Z) -- splashes on the sea start at its real top, not under it
	end
	a.WorldPosition = at
	local share = if workspace:GetAttribute("LiteMode") then 0.5 else 1
	b.Speed = NumberRange.new(8 + 10 * power, 13 + 17 * power) -- up and back down in about 0.6 s: quick
	b:Emit(math.max(3, math.floor((C.Droplets.Min + C.Droplets.PerPower * power) * share)))
	-- the crown of water: only where it really hit water, and not for a fish jump (power below 0.2)
	if top and power >= 0.2 then
		local e = if power >= 0.5 then cr.big else cr.small
		local wideC = if power >= 0.5 then CROWN_BIG else CROWN_SMALL
		ca.WorldPosition = Vector3.new(at.X, top + wideC * 0.42, at.Z) -- the picture's base sits on the water
		e:Emit(1)
	end
	-- the foam ring opens fast and fades (one ring; a second, wider one for a hard splash)
	local wide = 2.5 + 7 * power
	ring(at, top, wide)
	if power >= C.HardAt then
		ring(at, top, wide * 1.6) -- a hard splash: a second, wider ring
	end
	-- only a boat's hard crash wets the screen (brother A 2026-12-12: nothing from the character, boats only)
	if wetScreen and power >= C.HardAt and camera and (camera.CFrame.Position - at).Magnitude <= C.Reach + C.ReachPerPower * power then
		WaterFx.Wet(power)
	end
end

return WaterFx
