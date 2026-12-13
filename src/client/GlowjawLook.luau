--!strict
-- GlowjawLook (remake-glowjaw, 2026-12-13): the rigged Blender Glowjaw (art/blender/scripts/real/glowjaw.py + rmouth.py,
-- ranim eel clips; Config.BLENDER_MODELS.Glowjaw) welded onto an anchor part, for NightHunter.client (the fight) and
-- CutsceneSets (the opening glimpse). Looks only. Returns nil until BlenderModels has loaded the model (or if it never
-- does): the callers keep the old look then.
--   GlowjawLook.Attach(anchor, length): Look?  -- length = nose to tail tip in studs (Config.NIGHT_HUNTER_LOOK.Length)
--   GlowjawLook.AnchorCF(look, headCF): CFrame  -- where the anchor goes so the head's middle sits on headCF
--   GlowjawLook.BulbCF(look): CFrame?           -- the lure's bulb this frame (the glowing ball and light go there)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

export type Look = {
	skin: BlenderSkin.Skin,
	headOffset: Vector3, -- the head's middle from the anchor (the skin's box middle), studs at game size
	lure2: Bone?,
	bulbAt: Vector3, -- the bulb in the Lure2 bone's space, studs at game size
	scale: number,
}

local GlowjawLook = {}

function GlowjawLook.Attach(anchor: BasePart, length: number): Look?
	local L = (Config :: any).NIGHT_HUNTER_LOOK
	if not L or not L.Model then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = folder and folder:FindFirstChild(L.Model)
	if not (t and t:IsA("Model")) then
		return nil
	end
	local mid, size = t:GetBoundingBox()
	local root = t:FindFirstChild("Root", true)
	local head = t:FindFirstChild("Head", true)
	if size.Z <= 0 or not (root and root:IsA("Bone") and head and head:IsA("Bone")) then
		return nil
	end
	local k = length / size.Z
	local cf = anchor.CFrame
	local skin = BlenderSkin.Attach(L.Model, anchor, cf, cf, size * k, nil)
	if not skin then
		return nil
	end
	-- the template is world-aligned and faces -Z, like the anchor; the head's middle is as far ahead of the Head bone as
	-- the Head bone is ahead of Root (glowjaw.py: Root at the neck, Head bone 2 studs on, head middle 2 more)
	local headMid = head.WorldPosition * 2 - root.WorldPosition
	local s = size.Z / L.ModelLength -- template studs per Blender unit (1 unless the importer scaled it)
	local bulbT = root.WorldPosition + L.BulbFromRoot * s
	local lureT = t:FindFirstChild("Lure2", true)
	local bulbAt = if lureT and lureT:IsA("Bone") then lureT.WorldCFrame:PointToObjectSpace(bulbT) * k else Vector3.zero
	local lure2 = skin.model:FindFirstChild("Lure2", true)
	if skin.clips then
		for _, n in { "Bait", "Taunt", "Weak" } do
			local tr = skin.clips[n]
			if tr then
				tr.Looped = true
			end
		end
	end
	return {
		skin = skin,
		headOffset = (headMid - mid.Position) * k,
		lure2 = if lure2 and lure2:IsA("Bone") then lure2 else nil,
		bulbAt = bulbAt,
		scale = k * s,
	}
end

function GlowjawLook.AnchorCF(look: Look, headCF: CFrame): CFrame
	return headCF * CFrame.new(-look.headOffset)
end

function GlowjawLook.BulbCF(look: Look): CFrame?
	local b = look.lure2
	if not b then
		return nil
	end
	return CFrame.new(b.TransformedWorldCFrame:PointToWorldSpace(look.bulbAt))
end

return GlowjawLook
