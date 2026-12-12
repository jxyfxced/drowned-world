--!strict
-- One fish look for the whole game (brother A 2026-12-11: "fish ... needs to be real rather than circle with triangle
-- tail blob"). Looks only, client side. A fish is a few anchored parts: a rounded front body with a pale belly, a
-- smaller rear body, a forked tail (two fin lobes), a top fin, two side fins and two eyes. It faces -Z.
-- Nothing is welded: Pose() works out every part's CFrame from the fish's root and its swim phase, so the rear body
-- and tail swing side to side as a travelling wave (rear first, the tail a moment later). Callers gather many fish
-- into one workspace:BulkMoveTo a frame (FishSchools), or pose one fish (the catch pop, the fish in your hand).
-- 4 looks (Config.FISH_LOOK.KindOf picks one for each catch): Sardine (blue, slim), Snapper (coral red, deep body),
-- Mahi (lime and yellow, a long tall top fin), Pompano (gold, round).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Look = {
	Length: number, -- studs nose to tail tip, before scale
	Width: number,
	Height: number,
	Body: Color3,
	Belly: Color3,
	Fin: Color3,
	Tail: Color3,
	TopFin: Vector2, -- (height, length) as a share of the body height / length
}

local LOOKS: { [string]: Look } = {
	Sardine = {
		Length = 1.7, Width = 0.42, Height = 0.55,
		Body = Color3.fromRGB(45, 150, 255), Belly = Color3.fromRGB(225, 245, 255),
		Fin = Color3.fromRGB(255, 220, 70), Tail = Color3.fromRGB(255, 200, 40),
		TopFin = Vector2.new(0.55, 0.3),
	},
	Snapper = {
		Length = 1.8, Width = 0.5, Height = 0.85,
		Body = Color3.fromRGB(255, 85, 85), Belly = Color3.fromRGB(255, 205, 190),
		Fin = Color3.fromRGB(255, 140, 170), Tail = Color3.fromRGB(255, 120, 150),
		TopFin = Vector2.new(0.5, 0.45),
	},
	Mahi = {
		Length = 2.1, Width = 0.45, Height = 0.75,
		Body = Color3.fromRGB(70, 215, 110), Belly = Color3.fromRGB(255, 225, 60),
		Fin = Color3.fromRGB(50, 140, 255), Tail = Color3.fromRGB(60, 170, 255),
		TopFin = Vector2.new(0.55, 0.75),
	},
	Pompano = {
		Length = 1.6, Width = 0.45, Height = 0.95,
		Body = Color3.fromRGB(255, 185, 40), Belly = Color3.fromRGB(255, 240, 180),
		Fin = Color3.fromRGB(255, 120, 30), Tail = Color3.fromRGB(255, 110, 40),
		TopFin = Vector2.new(0.45, 0.35),
	},
}

-- Studio AI fish (2026-12-12, docs/assets.md): a textured body and a separate tail fin, so the tail really swishes.
-- Numbers are shares of the fish's length (nose to tail tip); At = the part's middle from the fish's middle, facing -Z.
type MeshBit = { Mesh: string, Tex: string, Size: Vector3, MeshSize: Vector3, At: Vector3 }
local MESHES: { [string]: { Body: MeshBit, Tail: MeshBit } } = {
	Pompano = { -- orange and white stripes
		Body = { Mesh = "rbxassetid://134830138453301", Tex = "rbxassetid://104178169106402", Size = Vector3.new(0.6381, 0.7017, 0.9993), MeshSize = Vector3.new(0.6000, 0.6598, 0.9396), At = Vector3.new(0.0019, -0.0023, 0.0017) },
		Tail = { Mesh = "rbxassetid://80650990773532", Tex = "rbxassetid://87683148461490", Size = Vector3.new(0.1416, 0.3048, 0.3515), MeshSize = Vector3.new(0.1331, 0.2866, 0.3306), At = Vector3.new(0.0014, -0.0220, 0.3263) },
	},
	Snapper = { -- red
		Body = { Mesh = "rbxassetid://135944075633089", Tex = "rbxassetid://112601487758860", Size = Vector3.new(0.5162, 0.5808, 0.8504), MeshSize = Vector3.new(0.6000, 0.6752, 0.9885), At = Vector3.new(0.0014, -0.0014, -0.0738) },
		Tail = { Mesh = "rbxassetid://133099006175935", Tex = "rbxassetid://131355904233766", Size = Vector3.new(0.1072, 0.3628, 0.2609), MeshSize = Vector3.new(0.1246, 0.4217, 0.3033), At = Vector3.new(0.0016, 0.0014, 0.3706) },
	},
	Mahi = { -- blue and yellow
		Body = { Mesh = "rbxassetid://107034059365490", Tex = "rbxassetid://137710281410642", Size = Vector3.new(0.6443, 0.7535, 1.0000), MeshSize = Vector3.new(0.5000, 0.5847, 0.7761), At = Vector3.new(0.0006, -0.0002, 0.0007) },
		Tail = { Mesh = "rbxassetid://100923506045951", Tex = "rbxassetid://113904803282306", Size = Vector3.new(0.4615, 0.3533, 0.2298), MeshSize = Vector3.new(0.3581, 0.2742, 0.1783), At = Vector3.new(0.0005, -0.0233, 0.3845) },
	},
	Sardine = { -- silver and teal
		Body = { Mesh = "rbxassetid://107360150906002", Tex = "rbxassetid://128041463357233", Size = Vector3.new(0.4444, 0.3403, 0.8428), MeshSize = Vector3.new(0.3500, 0.2680, 0.6637), At = Vector3.new(0.0017, -0.0015, -0.0774) },
		Tail = { Mesh = "rbxassetid://72792516135207", Tex = "rbxassetid://72875014457221", Size = Vector3.new(0.0593, 0.2734, 0.1930), MeshSize = Vector3.new(0.0467, 0.2153, 0.1520), At = Vector3.new(0.0017, -0.0192, 0.4047) },
	},
}

export type Fish = {
	model: Model,
	parts: { BasePart },
	mesh: boolean?, -- a Studio AI fish: parts = { body, tail }
	bodyAt: Vector3?,
	tailHinge: Vector3?, -- where the tail joins (its front middle)
	tailOff: Vector3?, -- tail middle from the hinge
	-- sizes the pose needs (already scaled)
	L: number,
	W: number,
	H: number,
	topH: number,
	topL: number,
	lobeL: number,
	lobeH: number,
}

local FishLook = {}

function FishLook.KindFor(itemName: string): string
	local k = ((Config.FISH_LOOK.KindOf :: any) :: { [string]: string })[itemName]
	return if k and LOOKS[k] then k else "Sardine"
end

local function newPart(parent: Instance, shape: string, size: Vector3, color: Color3): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local part = Instance.new("Part")
		part.Shape = if shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
		p = part
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	p.Parent = parent
	return p
end

-- Builds a fish of `kind` (a look name or a catch name) at `scale`, parented to `parent`. Part order (Pose follows it):
-- 1 front body, 2 belly, 3 rear body, 4 top fin, 5 upper tail lobe, 6 lower tail lobe, 7/8 side fins, 9/10 eyes.
local function meshPart(parent: Instance, bit: MeshBit, L: number): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Size = bit.Size * L
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.FileMesh
	sm.MeshId = bit.Mesh
	sm.TextureId = bit.Tex
	sm.Scale = bit.Size * L / bit.MeshSize
	sm.Parent = p
	p.Parent = parent
	return p
end

function FishLook.Build(kind: string, parent: Instance, scale: number?): Fish
	local name = if LOOKS[kind] then kind else FishLook.KindFor(kind)
	local look = LOOKS[name]
	local s = scale or 1
	local L, W, H = look.Length * s, look.Width * s, look.Height * s
	local mk = MESHES[name]
	if mk and not (Config.FISH_LOOK :: any).PartsOnly then
		local m = Instance.new("Model")
		m.Name = "Fish"
		local body = meshPart(m, mk.Body, L)
		local tail = meshPart(m, mk.Tail, L)
		m.PrimaryPart = body
		m.Parent = parent
		local tailAt = mk.Tail.At * L
		local half = mk.Tail.Size.Z * L / 2
		return {
			model = m,
			parts = { body, tail },
			mesh = true,
			bodyAt = mk.Body.At * L,
			tailHinge = Vector3.new(tailAt.X, tailAt.Y, tailAt.Z - half),
			tailOff = Vector3.new(0, 0, half),
			L = L,
			W = W,
			H = H,
			topH = 0,
			topL = 0,
			lobeL = 0,
			lobeH = 0,
		}
	end
	local m = Instance.new("Model")
	m.Name = "Fish"
	local parts = {
		newPart(m, "Ball", Vector3.new(W, H, L * 0.62), look.Body),
		newPart(m, "Ball", Vector3.new(W * 0.86, H * 0.62, L * 0.5), look.Belly),
		newPart(m, "Ball", Vector3.new(W * 0.68, H * 0.62, L * 0.44), look.Body:Lerp(look.Tail, 0.25)),
		newPart(m, "Wedge", Vector3.new(0.06 * s, H * look.TopFin.X, L * look.TopFin.Y), look.Fin),
		newPart(m, "Wedge", Vector3.new(0.06 * s, H * 0.55, L * 0.28), look.Tail),
		newPart(m, "Wedge", Vector3.new(0.06 * s, H * 0.55, L * 0.28), look.Tail),
		newPart(m, "Wedge", Vector3.new(0.05 * s, H * 0.3, L * 0.2), look.Fin),
		newPart(m, "Wedge", Vector3.new(0.05 * s, H * 0.3, L * 0.2), look.Fin),
		newPart(m, "Ball", Vector3.new(1, 1, 1) * H * 0.2, Color3.fromRGB(20, 20, 30)),
		newPart(m, "Ball", Vector3.new(1, 1, 1) * H * 0.2, Color3.fromRGB(20, 20, 30)),
	}
	m.PrimaryPart = parts[1]
	m.Parent = parent
	return {
		model = m,
		parts = parts,
		L = L,
		W = W,
		H = H,
		topH = H * look.TopFin.X,
		topL = L * look.TopFin.Y,
		lobeL = L * 0.28,
		lobeH = H * 0.55,
	}
end

local ROLL = CFrame.Angles(0, 0, math.pi)
local scratch: { CFrame } = table.create(10, CFrame.identity)
local FLIP = CFrame.Angles(0, math.pi, 0)

-- Puts every part of `fish` round `root` (where the middle of the fish is, facing -Z). `phase` is the tail beat in
-- radians, `amp` how hard it swings (0 still .. 1 a strong swim, more for a flapping fish in your hand), `fin` 0..1
-- side-fin paddle. Appends to `outParts` / `outCFs` (for one BulkMoveTo), or sets the CFrames itself when they are nil.
function FishLook.Pose(fish: Fish, root: CFrame, phase: number, amp: number, fin: number, outParts: { BasePart }?, outCFs: { CFrame }?)
	if fish.mesh then
		-- the whole body sways a little against the tail; the tail swings hard round where it joins
		local b0 = math.sin(phase + 1.2) * 0.12 * amp
		local t0 = math.sin(phase - 0.6) * 0.7 * amp
		local head = root * CFrame.Angles(0, b0, 0)
		local bodyCF = head * CFrame.new(fish.bodyAt :: Vector3)
		local tailCF = head * CFrame.new(fish.tailHinge :: Vector3) * CFrame.Angles(0, t0, 0) * CFrame.new(fish.tailOff :: Vector3)
		local body, tail = fish.parts[1], fish.parts[2]
		if outParts and outCFs then
			table.insert(outParts, body)
			table.insert(outCFs, bodyCF)
			table.insert(outParts, tail)
			table.insert(outCFs, tailCF)
		else
			body.CFrame = bodyCF
			tail.CFrame = tailCF
		end
		return
	end
	local L, W, H = fish.L, fish.W, fish.H
	local a0 = math.sin(phase + 1.2) * 0.08 * amp -- the head sways a little against the tail
	local a1 = math.sin(phase) * 0.32 * amp -- rear body
	local a2 = math.sin(phase - 1.0) * 0.55 * amp -- tail, a moment later: the wave travels back
	local head = root * CFrame.Angles(0, a0, 0)
	local front = head * CFrame.new(0, 0, -L * 0.12)
	local hinge1 = head * CFrame.new(0, 0, L * 0.12) * CFrame.Angles(0, a1, 0)
	local rear = hinge1 * CFrame.new(0, 0, L * 0.16)
	local hinge2 = hinge1 * CFrame.new(0, 0, L * 0.34) * CFrame.Angles(0, a2, 0)
	local lobeOff = CFrame.new(0, fish.lobeH / 2, fish.lobeL / 2) -- the lobe's sharp corner sits on the hinge
	local upper = hinge2 * CFrame.Angles(-0.42, 0, 0) * lobeOff
	local lower = hinge2 * CFrame.Angles(0.42, 0, 0) * ROLL * lobeOff
	local top = front * CFrame.new(0, H * 0.42 + fish.topH / 2, L * 0.08) * FLIP
	local paddle = math.sin(phase * 0.5) * 0.35 * fin
	local finL = front * CFrame.new(-W * 0.48, -H * 0.12, -L * 0.02) * CFrame.Angles(0, -0.5 - paddle, 0) * CFrame.Angles(0, 0, 0.5) * FLIP
	local finR = front * CFrame.new(W * 0.48, -H * 0.12, -L * 0.02) * CFrame.Angles(0, 0.5 + paddle, 0) * CFrame.Angles(0, 0, -0.5) * FLIP
	local cfs = scratch -- reused every call: no new table per fish per frame
	cfs[1], cfs[2], cfs[3], cfs[4], cfs[5], cfs[6], cfs[7], cfs[8], cfs[9], cfs[10] =
		front,
		front * CFrame.new(0, -H * 0.2, L * 0.02),
		rear,
		top,
		upper,
		lower,
		finL,
		finR,
		front * CFrame.new(-W * 0.4, H * 0.14, -L * 0.2),
		front * CFrame.new(W * 0.4, H * 0.14, -L * 0.2)
	if outParts and outCFs then
		for i, p in fish.parts do
			table.insert(outParts, p)
			table.insert(outCFs, cfs[i])
		end
	else
		for i, p in fish.parts do
			p.CFrame = cfs[i]
		end
	end
end

return FishLook
