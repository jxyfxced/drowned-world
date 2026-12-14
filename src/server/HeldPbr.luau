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

function HeldPbr.Mesh(name: string): MeshPart?
	local c = cache[name]
	if c ~= nil then
		return if c then c else nil
	end
	cache[name] = false
	local def = DEFS[name]
	local look = LOOKS and LOOKS:FindFirstChild("Held" .. name)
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
		warn(`[HeldPbr] {name} model did not load; keeping the old look`)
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
	cache[name] = mp
	return mp
end

return HeldPbr
