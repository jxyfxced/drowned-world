--!strict
-- Real PBR looks for held items (a/pbr-held, art/blender/scripts/real/heldpbr.py; boss 2026-12-14 "Upload all 14").
-- Config.HELD_PBR[name] = { Model = FBX asset id, Offset = box centre }; its maps live in the SurfaceAppearance
-- Shared.Looks["Held" .. name] (src/shared/Looks/Held<Name>.model.json, built by Rojo like the creatures' looks).
-- HeldPbr.Mesh(name) loads the FBX once (InsertService), puts a copy of that look on its MeshPart and returns that
-- template (callers Clone it), or nil when the item has no upload or it failed: callers then keep the old look.
-- Yields on the first call per item (like GearService / GunService mesh loading).
local InsertService = game:GetService("InsertService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local DEFS: { [string]: any } = (Config :: any).HELD_PBR or {}
local BOAT_DEFS: { [string]: any } = (Config :: any).BOAT_PBR or {}
local LOOKS = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):FindFirstChild("Looks")
local cache: { [string]: MeshPart | false } = {}

local HeldPbr = {}

local function asset(id: any): string?
	return if typeof(id) == "number" and id > 0 then "rbxassetid://" .. id else nil
end

function HeldPbr.Has(name: string): boolean
	local def = DEFS[name]
	return def ~= nil and asset(def.Model) ~= nil and LOOKS ~= nil and LOOKS:FindFirstChild("Held" .. name) ~= nil
end

-- The mesh's box centre from its authored origin (grip / torso centre / belt loop), Roblox axes.
function HeldPbr.Offset(name: string): Vector3
	local def = DEFS[name]
	return if def and typeof(def.Offset) == "Vector3" then def.Offset else Vector3.zero
end

local function load(key: string, def: any, look: Instance?): MeshPart?
	local c = cache[key]
	if c ~= nil then
		return if c then c else nil
	end
	cache[key] = false
	if not def or not asset(def.Model) or not (look and look:IsA("SurfaceAppearance")) then
		return nil
	end
	local ok, mp = pcall(function(): MeshPart?
		local holder = InsertService:LoadAsset(def.Model)
		local found = holder:FindFirstChildWhichIsA("MeshPart", true)
		if found then
			found.Parent = nil
		end
		holder:Destroy()
		return found
	end)
	if not ok or not mp then
		warn(`[HeldPbr] {key} model did not load; keeping the old look`)
		task.delay(30, function() -- try again later (a new asset can still be processing); old look until then
			if cache[key] == false then
				cache[key] = nil
			end
		end)
		return nil
	end
	for _, d in mp:GetChildren() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	mp.TextureID = ""
	look:Clone().Parent = mp
	mp.Anchored, mp.Massless = false, true
	mp.CanCollide, mp.CanTouch, mp.CanQuery = false, false, false
	mp.CastShadow = false
	cache[key] = mp
	return mp
end

function HeldPbr.Mesh(name: string): MeshPart?
	return load(name, DEFS[name], LOOKS and LOOKS:FindFirstChild("Held" .. name))
end

-- Boats (Config.BOAT_PBR, boatpbr.py, toy-look step 2): same loader, look Shared.Looks.Boat<Kind>. Yields on the
-- first call; BoatService preloads them at Start so building a boat never waits (it uses BoatReady).
function HeldPbr.Boat(kind: string): MeshPart?
	return load("Boat" .. kind, BOAT_DEFS[kind], LOOKS and LOOKS:FindFirstChild("Boat" .. kind))
end

-- Lets a failed boat load be tried again (BoatService.Start retries while the asset is still processing).
function HeldPbr.ForgetBoat(kind: string)
	if cache["Boat" .. kind] == false then
		cache["Boat" .. kind] = nil
	end
end

-- The boat's loaded look, or nil if it is not loaded (yet). Never yields.
function HeldPbr.BoatReady(kind: string): MeshPart?
	local c = cache["Boat" .. kind]
	return if c then c else nil
end

-- Town dressing kit (Config.BUILDING_DRESS.Pbr, toy-look step 5): loads each kit mesh with Shared.Looks.BldKit and
-- puts a copy in ReplicatedStorage.DressPbr.<Kind> for BuildingDressKit.client to clone. Yields; call in task.spawn.
function HeldPbr.DressKit()
	local defs = (Config :: any).BUILDING_DRESS and (Config :: any).BUILDING_DRESS.Pbr or {}
	local rs = game:GetService("ReplicatedStorage")
	local out = rs:FindFirstChild("DressPbr") or Instance.new("Folder")
	out.Name = "DressPbr"
	out.Parent = rs
	for round = 1, 4 do -- a failed one is tried again (load forgets the failure after 30 s; the asset may be processing)
		local missing = false
		for kind, id in defs do
			if out:FindFirstChild(kind) then
				continue
			end
			local mp = load("Dress" .. kind, { Model = id }, LOOKS and LOOKS:FindFirstChild("BldKit"))
			if mp and not out:FindFirstChild(kind) then
				local c = mp:Clone()
				c.Name = kind
				c.Anchored = true
				c.Parent = out
			elseif not mp then
				missing = true
			end
		end
		if not missing or round == 4 then
			break
		end
		task.wait(31)
	end
end

-- Preload all 14 real Blender PBR held models (Net, Axe, Crowbar, FishingRod, etc.) and 3 PBR boats
-- into ReplicatedStorage.HeldPbr / ReplicatedStorage.BoatPbr so both server tools and client 3D previews
-- (hotbar, inventory, crafting, wake-up net) immediately clone the real Blender MeshParts instead of blocks.
function HeldPbr.PreloadAll()
	local rs = game:GetService("ReplicatedStorage")
	local heldOut = rs:FindFirstChild("HeldPbr") or Instance.new("Folder")
	heldOut.Name = "HeldPbr"
	heldOut.Parent = rs
	local boatOut = rs:FindFirstChild("BoatPbr") or Instance.new("Folder")
	boatOut.Name = "BoatPbr"
	boatOut.Parent = rs
	for round = 1, 4 do
		local missing = false
		for name in DEFS do
			if not heldOut:FindFirstChild(name) then
				local mp = HeldPbr.Mesh(name)
				if mp and not heldOut:FindFirstChild(name) then
					local c = mp:Clone()
					c.Name = name
					c.Anchored = true
					c.Parent = heldOut
				elseif not mp then
					missing = true
				end
			end
		end
		for kind in BOAT_DEFS do
			if not boatOut:FindFirstChild(kind) then
				local mp = HeldPbr.Boat(kind)
				if mp and not boatOut:FindFirstChild(kind) then
					local c = mp:Clone()
					c.Name = kind
					c.Anchored = true
					c.Parent = boatOut
				elseif not mp then
					missing = true
				end
			end
		end
		if not missing or round == 4 then
			break
		end
		task.wait(15)
	end
end

return HeldPbr
