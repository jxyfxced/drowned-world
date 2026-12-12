--!strict
-- Hit markers (A-AI, 2026-12-09; brother A: "make sure weapons show the damage done as in hit markers").
-- A service that landed a hit calls HitMarkerService.Show(player, worldPosition, amount or text); the hitter's
-- screen pops the number there (HitMarkers.client.luau). Only shows what the server already decided.
-- Remotes.HitMarker: server -> client FireClient(position: Vector3, what: number | string, icon: string?, power: number?,
--   weak: boolean?)  (weak = a weak-spot hit: bigger gold number and a sting)
-- Where the hit landed (brother A 2026-12-12: "hit markers coming from wherever you are hitting the enemy"):
--   HitMarkerService.Contact(player, enemy, aim?) -> (point, aimed): the client's aim point (Vector3 from its camera
--     ray) when it is on the enemy's box (WEAK_SPOTS.AimSlack) and within AimReach of the hitter; otherwise the point of
--     the enemy's box closest to the hitter's chest. aimed = the aim point was used.
--   HitMarkerService.WeakHit(enemy, point) -> boolean: the point is on a part with attribute WeakSpot = true (within
--     WEAK_SPOTS.Tolerance). The server decides; a client never says "weak spot".
--   HitMarkerService.WeakPulse(enemy): the glowing bulb (part "WeakGlow") swells and flashes white.
--   HitMarkerService.AddWeakGlow(host, offset, diameter, parent, welded) -> Part: makes that glowing bulb (WeakSpot).
-- A number carries the hitter's weapon (brother A: "hit marker should show the damage done based on weapon"): its icon
-- pops next to the number, and a stronger weapon makes a bigger, hotter-coloured number.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local W = Config.WEAK_SPOTS
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))

local HitMarkerService = {}

local remote: RemoteEvent? = nil

local gear: any = nil
local function weaponOf(player: Player): (string?, number?)
	if not gear then
		local m = script.Parent:FindFirstChild("GearService")
		gear = if m then require(m :: ModuleScript) else false
	end
	if not gear then
		return nil, nil
	end
	local ok, w = pcall(gear.WeaponOf, player)
	if ok and w then
		return w.Icon, w.Power
	end
	return nil, nil
end

-- noFeel: a number that is not this player's own swing (their pet dog's bite): no hit-stop / camera punch.
function HitMarkerService.Show(player: Player, position: Vector3, what: number | string, noFeel: boolean?, weak: boolean?)
	if typeof(what) == "number" and what <= 0 and ShotNow.Gun(player) then
		what = "💦" -- a Water Cannon blast: no damage, a splash
	end
	if remote and player.Parent then
		if typeof(what) == "number" then
			local icon, power = weaponOf(player)
			remote:FireClient(player, position, what, icon, power, weak == true)
			-- a number is a landed hit: hit-stop, camera punch and a spark on the hitter's screen
			local feel = script.Parent:FindFirstChild("CombatFeelService")
			if feel and not noFeel then
				(require(feel :: ModuleScript) :: any).Landed(player, position)
			end
		else
			remote:FireClient(player, position, what)
		end
	end
end

local function boxOf(enemy: Instance): (CFrame?, Vector3?)
	if enemy:IsA("Model") then
		local model = enemy :: Model
		local ok, cf, size = pcall(function()
			return model:GetBoundingBox()
		end)
		if ok then
			return cf, size
		end
	elseif enemy:IsA("BasePart") then
		return enemy.CFrame, enemy.Size
	end
	return nil, nil
end

-- A world point pulled inside the box at cf with half-size `half`.
local function clampInto(cf: CFrame, half: Vector3, world: Vector3): Vector3
	local p = cf:PointToObjectSpace(world)
	return cf:PointToWorldSpace(Vector3.new(
		math.clamp(p.X, -half.X, half.X),
		math.clamp(p.Y, -half.Y, half.Y),
		math.clamp(p.Z, -half.Z, half.Z)
	))
end

function HitMarkerService.Contact(player: Player, enemy: Instance, aim: any): (Vector3, boolean)
	local cf, size = boxOf(enemy)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then root.Position + Vector3.new(0, 1.5, 0) else nil
	if not cf or not size then
		return from or Vector3.zero, false
	end
	local half = size / 2
	-- A shooter's shot (GunService): the point the server's own ray hit, from any distance.
	local shotAt = ShotNow.At(player)
	if shotAt then
		local p = cf:PointToObjectSpace(shotAt)
		if math.abs(p.X) <= half.X + W.AimSlack and math.abs(p.Y) <= half.Y + W.AimSlack and math.abs(p.Z) <= half.Z + W.AimSlack then
			return clampInto(cf, half, shotAt), true
		end
	end
	-- the client's aim point: only a real number, on (or just off) the enemy, and within reach of the hitter
	if typeof(aim) == "Vector3" and aim == aim and from and (aim - from).Magnitude <= W.AimReach then
		local p = cf:PointToObjectSpace(aim)
		local slack = W.AimSlack
		if math.abs(p.X) <= half.X + slack and math.abs(p.Y) <= half.Y + slack and math.abs(p.Z) <= half.Z + slack then
			return clampInto(cf, half, aim), true
		end
	end
	if not from then
		return cf.Position, false
	end
	return clampInto(cf, half, from), false
end

function HitMarkerService.WeakHit(enemy: Instance, at: Vector3): boolean
	local tol = W.Tolerance
	for _, d in enemy:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("WeakSpot") == true then
			local p = d.CFrame:PointToObjectSpace(at)
			local half = d.Size / 2
			if math.abs(p.X) <= half.X + tol and math.abs(p.Y) <= half.Y + tol and math.abs(p.Z) <= half.Z + tol then
				return true
			end
		end
	end
	return false
end

-- welded: an unanchored bulb welded to host (rigs moved by their root); else anchored (models moved by PivotTo).
function HitMarkerService.AddWeakGlow(host: BasePart, offset: CFrame, diameter: number, parent: Instance, welded: boolean): Part
	local glow = Instance.new("Part")
	glow.Name = "WeakGlow"
	glow.Shape = Enum.PartType.Ball
	glow.Size = Vector3.new(diameter, diameter, diameter)
	glow.Material = Enum.Material.Neon
	glow.Color = W.Glow
	glow.CanCollide = false
	glow.CanTouch = false
	glow.CanQuery = true -- the client's aim ray finds it
	glow.CastShadow = false
	glow.CFrame = host.CFrame * offset
	glow:SetAttribute("WeakSpot", true)
	local light = Instance.new("PointLight")
	light.Color = W.Glow
	light.Range = 5
	light.Brightness = 1.5
	light.Parent = glow
	if welded then
		glow.Anchored = false
		glow.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = host, glow
		w.Parent = glow
	else
		glow.Anchored = true
	end
	glow.Parent = parent
	return glow
end

function HitMarkerService.WeakPulse(enemy: Instance)
	local glow = enemy:FindFirstChild("WeakGlow", true)
	if not glow or not glow:IsA("BasePart") then
		return
	end
	local base = glow:GetAttribute("BaseSize")
	if typeof(base) ~= "Vector3" then
		base = glow.Size
		glow:SetAttribute("BaseSize", base)
	end
	glow.Size = base :: Vector3
	glow.Color = W.Flash
	TweenService:Create(glow, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), {
		Size = (base :: Vector3) * 1.6,
	}):Play()
	task.delay(0.25, function()
		if glow.Parent then
			glow.Color = W.Glow
		end
	end)
end

-- What one hit of this player's weapon does (for one-hit things like an iguana flop).
function HitMarkerService.WeaponHit(player: Player, base: number): number
	if not gear then
		weaponOf(player)
	end
	if gear then
		local ok, n = pcall(gear.Damage, player, base)
		if ok and typeof(n) == "number" then
			return n
		end
	end
	return base
end

function HitMarkerService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "HitMarker"
	r.Parent = remotes
	remote = r
end

function HitMarkerService.Start() end

return HitMarkerService
