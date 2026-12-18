--!strict
-- HeldItem: one way to put a thing in a character's right hand (Config.HELD_ITEMS; brother A 2026-12-14 "the hand
-- holds an object ... it cannot just be default stance through the hand"). The thing is welded to the hand part (not
-- the torso or root), so when the arm hangs, swings or lifts, the thing tilts with it. It points straight out of the
-- fist (the hole a closed hand makes, its -Z), leaned by the item's Tilt; the fist holds it at Grip (share of the
-- length from its centre, like Config.GEAR_WEAPONS). Two-handed guns get the left hand on them by an IKControl.
-- The idle arm bend that makes a spear lean / an axe rest on the shoulder is HeldPose.client (third person).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local HeldItem = {}

local H = Config.HELD_ITEMS

export type Opts = {
	Length: number?, -- studs along the item's long side (+Y after Upright); default its Size.Y
	Grip: number?, -- where the fist holds it: share of Length from the centre (- = toward the bottom, + = the top end)
	Upright: CFrame?, -- turns a mesh made lying down so its long side runs along +Y
	Flip: boolean?, -- the business end is at the bottom (-Y): turn it round so it still points away from the fist
	OffHandAt: CFrame?, -- where the left hand holds it (item space) when the item's OffHand is set
	HandAt: Vector3?, -- the item-space point the fist wraps (guns: the grip right behind the trigger guard)
}

-- The numbers for one item (Config.HELD_ITEMS.Items[name] or Default).
function HeldItem.Grip(name: string?): { [string]: any }
	return (name and H.Items[name]) or H.Default
end

function HeldItem.Hand(model: Instance): BasePart?
	local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
	return if hand and hand:IsA("BasePart") then hand else nil
end

-- The fist-to-item offset (Weld.C0 on the hand) for an item of this length held at grip.
function HeldItem.FistCFrame(hand: BasePart, name: string?, length: number, grip: number, flip: boolean?): CFrame
	local g = HeldItem.Grip(name)
	local palm = CFrame.new(0, -hand.Size.Y * H.Palm, 0)
	local out = CFrame.Angles(math.rad(-90 + (g.Tilt or 0)), 0, 0) -- item +Y out of the fist (hand -Z), leaned by Tilt
	-- the fist holds the point `grip` along it: slide the item so that point sits in the palm
	local slide = CFrame.new(0, -grip * length, 0)
	return palm * out * (if flip then CFrame.Angles(math.pi, 0, 0) else CFrame.identity) * slide
end

-- Welds item (a BasePart; its welded children come along) into model's right hand. Returns the Weld, or nil when the
-- model has no hand. Makes the item massless, no collide / touch / query, and parents it to model.
function HeldItem.Attach(model: Model, item: BasePart, name: string?, opts: Opts?): Weld?
	local o: Opts = opts or {}
	local hand = HeldItem.Hand(model)
	if not hand then
		return nil
	end
	for _, p in item:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
		end
	end
	item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.Massless = false, false, false, false, true
	local length = o.Length or item.Size.Y
	local c0 = HeldItem.FistCFrame(hand, name, length, o.Grip or 0, o.Flip)
	local c1 = if o.Upright then o.Upright:Inverse() else CFrame.identity
	if o.HandAt then -- that point of the item sits in the palm (first person copies this offset too)
		c1 = CFrame.new(o.HandAt) * c1
	end
	item.CFrame = hand.CFrame * c0 * c1:Inverse()
	local weld = Instance.new("Weld") -- a fixed offset: a WeldConstraint keeps whatever gap there is when it enters the world
	weld.Name = "HandGrip"
	weld.Part0 = hand
	weld.Part1 = item
	weld.C0 = c0
	weld.C1 = c1
	weld.Parent = item
	item.Parent = model
	local g = HeldItem.Grip(name)
	if g.OffHand and o.OffHandAt then
		HeldItem.OffHand(model, item, o.OffHandAt)
	end
	return weld
end

-- The left hand reaches for a spot on a two-handed item (Roblox IKControl on the left arm; gone with the item).
function HeldItem.OffHand(model: Model, item: BasePart, at: CFrame)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local upper = model:FindFirstChild("LeftUpperArm")
	local hand = model:FindFirstChild("LeftHand")
	if not (hum and upper and hand) then
		return
	end
	local target = Instance.new("Attachment")
	target.Name = "OffHandGrip"
	target.CFrame = at
	target.Parent = item
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	local pole: Attachment? = nil
	if torso then
		local p = Instance.new("Attachment")
		p.Name = "OffHandElbowPole"
		p.Position = Vector3.new(-1.4, -0.6, 1.2)
		p.Parent = torso
		pole = p
	end
	local ik = Instance.new("IKControl")
	ik.Name = "OffHandIK"
	ik.Type = Enum.IKControlType.Position
	ik.ChainRoot = upper
	ik.EndEffector = hand
	ik.Target = target
	ik.Pole = pole
	ik.Weight = 1
	ik.SmoothTime = 0.04
	ik.Priority = 4
	ik.Enabled = hum:GetState() ~= Enum.HumanoidStateType.Swimming
	ik.Parent = hum
	local swimConn = hum.StateChanged:Connect(function(_, newState)
		if ik.Parent then
			ik.Enabled = newState ~= Enum.HumanoidStateType.Swimming
		end
	end)
	local function cleanup()
		swimConn:Disconnect()
		if pole and pole.Parent then
			pole:Destroy()
		end
		ik:Destroy()
	end
	item.AncestryChanged:Connect(function()
		if not item:IsDescendantOf(model) then
			cleanup()
		end
	end)
	item.Destroying:Once(cleanup)
end

return HeldItem
