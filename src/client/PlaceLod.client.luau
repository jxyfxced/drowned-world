--!strict
-- Far places drawn light (a/map-wide, brother A 2026-12-11: a bigger map "without everything being so cluttered",
-- and nothing that lags phones). The town is drawn by this client (PlacesView: workspace.TownView, one Model per
-- place; SunkenTownView: the drowned houses). With the wider map most places are far away most of the time, so each
-- place is checked every Config.PLACE_LOD.Every s against the camera (flat studs from the place's edge):
--   near  (< Detail)      everything is there,
--   mid   (Detail..Hide)  only the big parts stay (the shape you see from afar); small props, signs, junk and their
--                         lights are packed away,
--   far   (> Hide)        the whole place is packed away (compass and map still show it).
-- Packed parts sit in a folder outside the world (Parent nil) and go back to the same parent when you come closer.
-- If the place is rebuilt (you join another crew) its Model is destroyed and its packed parts go with it.
-- Looks only: loot, prompts and fights are the server's (PlaceService, LootSpots), never touched here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.PLACE_LOD

local IS_TOUCH_MOBILE = UserInputService.TouchEnabled
	and not UserInputService.KeyboardEnabled
	and not UserInputService.GamepadEnabled
local MOBILE_LOD_SHARE = math.min(C.LiteShare or 0.65, 0.65)

local function isMobileOrLite(): boolean
	return workspace:GetAttribute("LiteMode") == true or IS_TOUCH_MOBILE
end

type Limits = { Detail: number, Hide: number }
type Packed = { inst: Instance, parent: Instance }
type Entry = {
	model: Model,
	centre: Vector3,
	radius: number,
	limits: Limits,
	tier: number, -- 0 near, 1 mid, 2 far
	small: { Packed }, -- the small parts (packed away at mid and far)
	smallOut: boolean,
	packed: { Instance }, -- the place's own children packed away at far
	holder: Folder,
}

local entries: { [Model]: Entry } = {}

local function drop(model: Model)
	local e = entries[model]
	if e then
		entries[model] = nil
		e.holder:Destroy()
	end
end

local function register(child: Instance, limits: Limits)
	-- BreakHole = PlacesView's wall pieces round a break-in hole: rebuilt on every hit, never packed
	if not child:IsA("Model") or child.Name == "BreakHole" or child.Parent == nil then
		return
	end
	local model = child :: Model
	if entries[model] then
		return
	end
	local small: { Packed } = {}
	local hasParts = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			hasParts = true
			local parent = d.Parent
			-- a part inside another part moves with that one
			if parent and not parent:IsA("BasePart") and math.max(d.Size.X, d.Size.Y, d.Size.Z) < C.SmallPart then
				table.insert(small, { inst = d, parent = parent })
			end
		end
	end
	if not hasParts then
		return
	end
	local cf, size = model:GetBoundingBox()
	local holder = Instance.new("Folder")
	holder.Name = model.Name .. "_Packed"
	entries[model] = {
		model = model,
		centre = Vector3.new(cf.Position.X, 0, cf.Position.Z),
		radius = math.max(size.X, size.Z) / 2,
		limits = limits,
		tier = 0,
		small = small,
		smallOut = false,
		packed = {},
		holder = holder,
	}
	model.Destroying:Connect(function()
		drop(model)
	end)
end

local function setTier(e: Entry, tier: number)
	if tier == e.tier then
		return
	end
	if e.tier == 2 then -- unpack the place's own children first, so small parts find their parents again
		for _, inst in e.packed do
			if inst.Parent == e.holder then
				inst.Parent = e.model
			end
		end
		table.clear(e.packed)
	end
	local wantSmallOut = tier >= 1
	if wantSmallOut ~= e.smallOut then
		for _, s in e.small do
			if wantSmallOut then
				if s.inst.Parent == s.parent then
					s.inst.Parent = e.holder
				end
			elseif s.inst.Parent == e.holder and s.parent.Parent ~= nil then
				s.inst.Parent = s.parent
			end
		end
		e.smallOut = wantSmallOut
	end
	if tier == 2 then
		for _, child in e.model:GetChildren() do
			table.insert(e.packed, child)
			child.Parent = e.holder
		end
	end
	e.tier = tier
end

-- The tier for a distance, with Hysteresis studs of slack at each border (no flicker while you stand on it).
local function tierFor(d: number, current: number, limits: Limits, share: number): number
	local h = C.Hysteresis * math.min(share, 1)
	local function past(limit: number, wasPast: boolean): boolean
		return if wasPast then d > limit - h else d > limit + h
	end
	if past(limits.Hide * share, current >= 2) then
		return 2
	elseif past(limits.Detail * share, current >= 1) then
		return 1
	end
	return 0
end

local function watch(folderName: string, limits: Limits)
	task.spawn(function()
		local folder = workspace:WaitForChild(folderName)
		folder.ChildAdded:Connect(function(child)
			task.defer(register, child, limits) -- after the builder finished this frame
		end)
		for _, child in folder:GetChildren() do
			register(child, limits)
		end
	end)
end

if C.Enabled then
	for name, limits in C.Folders do
		watch(name, limits)
	end
	task.spawn(function()
		local list: { { e: Entry, d: number } } = {}
		local function stepLod()
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local at = camera.CFrame.Position
			local flat = Vector3.new(at.X, 0, at.Z)
			-- Review fix: also measure from your own character, so a far camera (cutscene, spectating) never packs
			-- away the place you stand in (its floor and walls are these parts).
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local body: Vector3? = if root and root:IsA("BasePart") then Vector3.new(root.Position.X, 0, root.Position.Z) else nil
			local mobileOrLite = isMobileOrLite()
			local share = if mobileOrLite then MOBILE_LOD_SHARE else 1
			-- binoculars narrow the view: keep detail as far as the zoom reaches (tighter cap on mobile to prevent memory spikes)
			local zoomMax = if mobileOrLite then math.min(C.ZoomMax, 2.2) else C.ZoomMax
			share *= math.clamp(70 / math.max(camera.FieldOfView, 1), 1, zoomMax)
			table.clear(list)
			for model, e in entries do
				if model.Parent == nil then
					drop(model)
				else
					local d = (e.centre - flat).Magnitude
					if body then
						d = math.min(d, (e.centre - body).Magnitude)
					end
					table.insert(list, { e = e, d = d - e.radius })
				end
			end
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			local swaps = 0
			local maxSwaps = if mobileOrLite then math.min(C.MaxSwaps, 2) else C.MaxSwaps
			for _, item in list do
				local want = tierFor(item.d, item.e.tier, item.e.limits, share)
				if want ~= item.e.tier then
					setTier(item.e, want)
					swaps += 1
					if swaps >= maxSwaps then
						break
					end
				end
			end
		end

		workspace:GetAttributeChangedSignal("LiteMode"):Connect(function()
			task.defer(stepLod)
		end)

		while true do
			local every = if isMobileOrLite() then math.max(C.Every, 0.75) else C.Every
			task.wait(every)
			stepLod()
		end
	end)
end
