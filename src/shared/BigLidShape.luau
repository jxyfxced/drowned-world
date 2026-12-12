--!strict
-- Big Lid's shape (Config.BIG_LID, Rigs.CreatureParts.BigLid), shared by BigLidService (hit box, keyhole) and
-- BigLid.client (the look). Every point is local to the chest's "home": the bottom middle of the chest on the deck,
-- -Z = its front (where the tongue and keyhole are), in play studs (generation size x Config.BIG_LID.Scale).

local Config = require(script.Parent:WaitForChild("Config"))
local CreatureParts = require(script.Parent:WaitForChild("Rigs"):WaitForChild("CreatureParts"))

local C = Config.BIG_LID

export type Piece = { Name: string, Mesh: string, Tex: string, Size: Vector3, At: Vector3 }

local BigLidShape = {}

local rig = CreatureParts[C.Rig]
local scale: number = C.Scale

-- A point in the mesh's own space (middle of the whole creature) -> from the home (bottom middle), in play studs.
local function fromBottom(v: Vector3): Vector3
	return (v + Vector3.new(0, rig.Size.Y / 2, 0)) * scale
end

local function piece(word: string): Piece
	for _, p in rig.Parts do
		if string.find(p.Name, word, 1, true) then
			return p
		end
	end
	return rig.Parts[1]
end

local body = piece("body")
local lid = piece("lid")
local tongue = piece("tongue")

BigLidShape.Scale = scale
BigLidShape.Height = rig.Size.Y * scale
BigLidShape.Body = body
BigLidShape.Lid = lid
BigLidShape.Tongue = tongue
BigLidShape.BodyCentre = fromBottom(body.At) -- middle of the chest box
BigLidShape.BodySize = body.Size * scale
-- The lid turns about the back top edge of the box (+Z = back).
BigLidShape.Hinge = BigLidShape.BodyCentre + Vector3.new(0, BigLidShape.BodySize.Y / 2, BigLidShape.BodySize.Z / 2)
-- The keyhole: on the front face of the box, a bit above its middle (the gold latch plate of the mesh).
BigLidShape.Keyhole = BigLidShape.BodyCentre + Vector3.new(0, BigLidShape.BodySize.Y * 0.18, -BigLidShape.BodySize.Z / 2 - 0.15)
-- The mouth: the dark gap at the front top edge (eyes peek out here, coins and the tongue come out here).
BigLidShape.Mouth = BigLidShape.BodyCentre + Vector3.new(0, BigLidShape.BodySize.Y / 2, -BigLidShape.BodySize.Z / 2 + 0.6)

-- A piece's resting CFrame from the home (as generated: the lid open by Config.BIG_LID.LidRest degrees).
function BigLidShape.Rest(p: Piece): CFrame
	return CFrame.new(fromBottom(p.At))
end

return BigLidShape
