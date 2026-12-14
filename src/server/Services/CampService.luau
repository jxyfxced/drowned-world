--!strict
-- Hank's camp (brother A 2026-12-09: "one closer with a starter NPC that helps, give it a character").
-- Hank ran Sunny Bay Gas, the closest place to every raft. He stayed "to keep a light on for the boats": a little
-- plank float by the gas station with two burning torches, a safe circle of its own. He is the first person a new
-- crew meets. Talk to him (prompt): the first time he gives you a Torch and tells you what light is for; after that
-- a tip each time. Places further out have no light: that is where it gets dangerous.
-- Found, not given (brother A 2026-12-09): each raft's sea gets C.PerRaft camps, each a random helper by a random
-- place (Places.luau), removed with the raft. Coming within C.FoundDistance the first time: the helper waves and
-- Before they are saved they only call for help; Remotes.Shop ("Saved", name) pops "You saved <name>!" after the rescue intro.
-- He is also the trader (brother A 2026-12-09 "chests give currency for a trader"): prompt "Trade" opens his shelf
-- (Config.TRADER_ITEMS, always the same three, also in workspace attribute "TraderStock"). Remotes.Shop:
--   client -> server: ("Buy", item); server -> client: ("Open") | ("Buy", ok, reason)
-- The server checks: Hank of your raft within TRADER_DISTANCE, the item on the shelf now, enough Coins, tank limit.
-- He turns to face the nearest player and has a 🛒 sign over his head (research: NPC icons show what they do).
-- Not always Hank (brother A 2026-12-09): camps pick from C.Helpers at random, no two the same in one sea.
-- The NPC model is named "Helper" (attribute HelperName); the camp model has attribute "Helper" too.
-- MISSING board (99 Nights' missing-kid posters, brother A 2026-12-09): raft attribute "Missing" = "Name:Place,..."
-- (this sea's helpers and where they are); raft attribute "Met_<Name without spaces>" = true once anyone of the crew found them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light")) -- fire lights dim by day
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local LinePicker = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LinePicker")) -- no line twice in a row
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local ActorService = require(script.Parent:WaitForChild("ActorService"))
local MutantService = require(script.Parent:WaitForChild("MutantService"))
local CutsceneService = require(script.Parent:WaitForChild("CutsceneService"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local TweenService = game:GetService("TweenService")

local CampService = {}
-- Fired when a freed helper is on the raft: (raft, who (Config.CAMP.Helpers entry), by (Player?), crew (Model with
-- the "Helper" npc)). GoalTalkService plays the goal exchange from it.
local freedEvent = Instance.new("BindableEvent")
CampService.Freed = freedEvent.Event

local C = Config.CAMP
local R = C.Rescue
local folder: Folder
local camps: { [Model]: { Model } } = {} -- raft -> its camps
local found: { [Player]: { [Model]: boolean } } = {} -- camps a player has come close to
local lastTalk: { [Player]: number } = {}
local tipIndex: { [Player]: number } = {}
local rng = Random.new()
local shopEvent: RemoteEvent
local lastBuy: { [Player]: number } = {}
local onHelper: ((Player, Model) -> ())? = nil -- HelperJobService: open a saved helper's work card

-- shop: nil = Captain Lou; "GunShop" = the gun counter at Sunny Bay Outdoors (GunShopService). An item may be sold at both.
local function traderDef(item: string, shop: string?): any
	for _, d in Config.TRADER_ITEMS do
		if d.Item == item and (d :: any).Shop == shop then
			return d
		end
	end
	return nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function torchPost(parent: Instance, at: Vector3)
	part(parent, "Stick", Vector3.new(0.6, 5, 0.6), CFrame.new(at + Vector3.new(0, 2.5, 0)), Color3.fromRGB(120, 82, 50), Enum.Material.Wood)
	local flame = part(parent, "Flame", Vector3.new(0.8, 1.3, 0.8), CFrame.new(at + Vector3.new(0, 5.6, 0)), Color3.fromRGB(255, 170, 80), Enum.Material.Neon)
	flame.CanCollide = false
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 6
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = 24
	light.Parent = flame
	Light.SetFull(light, 1.6) -- dimmed by day (LightService)
end

local function say(hank: Model, text: string)
	local head = hank:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("SayBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SayBubble"
	gui.Size = UDim2.fromOffset(260, 56)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 90
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.new(1, 1, 1)
	label.TextColor3 = Color3.fromRGB(30, 40, 60)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = head
	task.delay(5, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

local function onTalk(player: Player, hank: Model)
	local now = os.clock()
	if now - (lastTalk[player] or 0) < 1.5 then
		return
	end
	lastTalk[player] = now
	if player:GetAttribute("MetHank") ~= true then
		player:SetAttribute("MetHank", true)
		InventoryService.Add(player, "Torch", C.GiftTorches)
		say(hank, (string.gsub(C.FirstLine, "{name}", tostring(hank:GetAttribute("HelperName") or "Hank"))))
		return
	end
	local i = (tipIndex[player] or 0) % #C.Tips + 1
	tipIndex[player] = i
	say(hank, C.Tips[i])
end

local function buy(player: Player, item: any, shop: any)
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.3 then
		return
	end
	lastBuy[player] = now
	if typeof(item) ~= "string" then
		return
	end
	local shopName: string? = if shop == "GunShop" then "GunShop" else nil
	local def = traderDef(item, shopName)
	local hank: Model?
	if shopName == "GunShop" then
		hank = (require(script.Parent:WaitForChild("GunShopService")) :: any).Near(player) -- the gun counter
	else
		local TraderService = require(script.Parent:WaitForChild("TraderService")) :: any
		hank = TraderService.Near(player) -- Captain Lou's boat (helpers don't sell any more, 2026-12-10)
	end
	local reason: string? = nil
	if not def then
		reason = "not sold"
	elseif not hank then
		reason = "too far"
	elseif not traderDef(item, shopName) then
		reason = "sold out"
	elseif InventoryService.Get(player, "Coins") < def.Price then
		reason = "need coins"
	elseif item == "AirTank" and InventoryService.Get(player, "AirTank") >= Config.AIR_TANK_MAX then
		reason = "have max"
	elseif item == "Medkit" and InventoryService.Get(player, "Medkit") >= Config.MEDKIT_MAX then
		reason = "have max"
	elseif (def :: any).Max and InventoryService.Get(player, item) >= (def :: any).Max then
		reason = "have max"
	elseif item == "GullTraining" and not require(script.Parent:WaitForChild("PetService")).HasPet(player) then
		reason = "no gull"
	elseif item == "SupplyDrop" and not RaftService.GetPlayRaft(player) then
		reason = "no raft"
	elseif not InventoryService.HasRoom(player, item) then
		reason = "bag full"
	end
	if reason then
		shopEvent:FireClient(player, "Buy", false, reason)
		return
	end
	InventoryService.Remove(player, "Coins", def.Price)
	-- An Air Drop goes in the bag now and is thrown from there (boss 2026-12-11; CarryService "AirDrop").
	InventoryService.Add(player, item, def.Amount)
	shopEvent:FireClient(player, "Buy", true, item)
	if hank and shopName == nil then
		say(hank, LinePicker.Pick(hank, "buy", C.BuyLines) or "Pleasure doing business, kid!")
	end
end


local poseTracks: { [Model]: { [string]: AnimationTrack } } = {}

-- Play one looping pose on a helper ("Idle", "Scared", "Wave"), once it is in the world (started earlier, an
-- animation never reaches the players' screens).
local function pose(npc: Model, name: string)
	task.spawn(function()
		while npc.Parent and not npc:IsDescendantOf(workspace) do
			task.wait(0.2)
		end
		local humanoid = npc:FindFirstChildOfClass("Humanoid")
		if not (npc.Parent and humanoid) then
			return
		end
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end
		local tracks = poseTracks[npc]
		if not tracks then
			tracks = {}
			poseTracks[npc] = tracks
			npc.Destroying:Once(function()
				poseTracks[npc] = nil
			end)
		end
		local track = tracks[name]
		if not track then
			local id = if name == "Wave" then "507770239" else Config.CUTSCENE_ANIMS[name]
			if not id then
				return
			end
			local anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. id
			local ok, t = pcall(function()
				return (animator :: Animator):LoadAnimation(anim)
			end)
			if not (ok and t) then
				return
			end
			track = t
			track.Looped = true
			tracks[name] = track
		end
		for other, t in tracks do
			if other ~= name and t.IsPlaying then
				t:Stop(0.2)
			end
		end
		if not (track :: AnimationTrack).IsPlaying then
			(track :: AnimationTrack):Play(0.2)
		end
	end)
end

-- Stand a helper at `cf` (position + facing) with its feet on world height `top`.
local function stand(npc: Model, cf: CFrame, top: number)
	npc:PivotTo(cf)
	local box, size = npc:GetBoundingBox()
	npc:PivotTo(npc:GetPivot() + Vector3.new(0, top - (box.Position.Y - size.Y / 2), 0))
end

-- The helper: a normal Roblox body dressed from NpcLooks (ActorService; brother A 2026-12-09: "NPCs should look like
-- other games' NPCs"), Talk / Trade prompts, a 🛒 sign and idle lines. While the model has attribute "Trapped" its
-- prompts are off and it calls for help instead.
local function makeHelper(who: any): Model?
	local hank = ActorService.Get(who.Name)
	if not hank then
		local ok, m = pcall(function() -- the catalog did not load: a plain body in the helper's colours
			local desc = Instance.new("HumanoidDescription")
			desc.HeadColor = who.Skin
			desc.TorsoColor = who.Shirt
			desc.LeftArmColor = who.Skin
			desc.RightArmColor = who.Skin
			desc.LeftLegColor = who.Pants
			desc.RightLegColor = who.Pants
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if not (ok and m) then
			return nil
		end
		hank = m
		ActorService.Hat(m, who.Hat, who.HatColor)
	end
	local npc = hank :: Model
	npc.Name = "Helper"
	npc:SetAttribute("HelperName", who.Name)
	local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	local humanoid = npc:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = who.Name
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.NameDisplayDistance = 60
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkPrompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = who.Name
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 14
	prompt.Parent = root or npc
	prompt.Triggered:Connect(function(player)
		if npc:GetAttribute("Trapped") == true then
			return
		end
		local crew = npc.Parent
		if crew and crew:GetAttribute("Crew") ~= nil and onHelper then
			-- On your raft: their work card (HelperJobService; brother A 2026-12-10: no shops, you upgrade them).
			if player:GetAttribute("MetHank") ~= true then
				onTalk(player, npc) -- the first time: the torch gift
			end
			onHelper(player, crew :: Model)
		else
			onTalk(player, npc)
		end
	end)
	-- Saved and on the raft, the prompt opens their work card.
	npc.AncestryChanged:Connect(function()
		local crew = npc.Parent
		if crew and crew:GetAttribute("Crew") ~= nil then
			prompt.ActionText = "Upgrade"
		end
	end)
	local function promptsOn()
		local on = npc:GetAttribute("Trapped") ~= true
		prompt.Enabled = on
		local s = npc:FindFirstChild("ShopSign", true) :: BillboardGui?
		if s then
			s.Enabled = on
		end
	end
	npc:GetAttributeChangedSignal("Trapped"):Connect(promptsOn)
	-- What he does, over his head: a cart sign.
	local sign = Instance.new("BillboardGui")
	sign.Name = "ShopSign"
	sign.Size = UDim2.fromOffset(46, 46)
	sign.StudsOffset = Vector3.new(0, 4.6, 0)
	sign.MaxDistance = 120
	sign.Parent = npc:FindFirstChild("Head") or root or npc
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
	local jobs = (Config :: any).HELPER_JOBS
	local job = jobs and jobs.Jobs[who.Name]
	icon.Text = if job then job.Icon else "⭐" -- what they do (no more 🛒: helpers don't sell, brother A 2026-12-10)
	icon.TextScaled = true
	icon.Parent = sign
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = icon
	promptsOn()
	-- Small talk (a/npc-voices): a shuffle bag per helper (LinePicker: every line once before any comes back, never the
	-- same twice in a row). At a camp: calls for help / "over here". On your raft: rarely, and only with a player close.
	local campLines = table.clone(C.IdleLines)
	table.insert(campLines, who.Line)
	local crewLines = table.clone(C.CrewIdleLines or {})
	table.insert(crewLines, who.Line)
	local function someoneNear(range: number): boolean
		local at = npc:GetPivot().Position
		for _, p in Players:GetPlayers() do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r and (r.Position - at).Magnitude <= range then
				return true
			end
		end
		return false
	end
	task.spawn(function()
		while true do
			local now = npc.Parent
			local onRaft = now ~= nil and now:GetAttribute("Crew") ~= nil
			if onRaft then
				task.wait(rng:NextNumber(C.CrewTalkMin or 80, C.CrewTalkMax or 160))
			else
				task.wait(rng:NextNumber(C.IdleTalkMin, C.IdleTalkMax))
			end
			if not npc.Parent then
				return
			end
			local holder = npc.Parent :: Instance
			onRaft = holder:GetAttribute("Crew") ~= nil
			if npc:GetAttribute("Trapped") == true then
				local trap = if npc:GetAttribute("Trap") == "Net" then "net" else "help"
				say(npc, LinePicker.Pick(npc, trap, if trap == "net" then R.NetLines else R.HelpLines) or "Help!")
			elseif npc:GetAttribute("Busy") ~= true then
				if onRaft then
					if holder:GetAttribute("Slacking") ~= true and someoneNear(C.CrewTalkNear or 40) then
						say(npc, LinePicker.Pick(npc, "crew", crewLines) or who.Line)
					end
				else
					say(npc, LinePicker.Pick(npc, "camp", campLines) or who.Line)
				end
			end
		end
	end)
	return npc
end

local function sparkle(at: Vector3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150))
	e.Size = NumberSequence.new(1.2, 0)
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(6, 12)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	p.Parent = workspace
	e:Emit(40)
	task.delay(2, function()
		p:Destroy()
	end)
end

-- A saved helper on the crew's raft: a corner floor (R.RaftSpots, in order), facing the core. The model is
-- "Crew_<raft>_<name>" in workspace.Camps, listed with the raft's camps so it goes away with the raft.
local function putOnRaft(raft: Model, who: any): Model?
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return nil
	end
	local used = 0
	for _, c in camps[raft] or {} do
		if c:GetAttribute("Crew") then
			used += 1
		end
	end
	local spot = R.RaftSpots[used % #R.RaftSpots + 1]
	local cell = Config.RAFT_CELL_SIZE
	local piece = raft:FindFirstChild(`{spot[1]},{spot[2]}`, true)
	local local2 = if piece then Vector3.new(spot[1] * (cell + 2.5), 0, spot[2] * (cell + 2.5)) else Vector3.new(spot[1] * 3, 0, spot[2] * 3)
	local top = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2
	local at = Vector3.new(ox, top, oz) + local2
	local core = Vector3.new(ox, top, oz)
	local npc = makeHelper(who)
	if not npc then
		return nil
	end
	local crew = Instance.new("Model")
	crew.Name = `Crew_{raft.Name}_{string.gsub(who.Name, "[^%w]", "")}`
	crew:SetAttribute("Crew", who.Name)
	crew:SetAttribute("RaftName", raft.Name)
	crew:SetAttribute("Helper", who.Name)
	stand(npc, CFrame.lookAt(at, Vector3.new(core.X, at.Y, core.Z)), top)
	npc.Parent = crew
	crew.Parent = folder
	pose(npc, "Idle")
	sparkle(at + Vector3.new(0, 3, 0))
	return crew
end

-- Freed: a thank-you, the 5-second introduction for the crew of the player who freed them, then they move to the raft.
local function free(raft: Model, camp: Model, who: any, by: Player?)
	if camp:GetAttribute("Freed") then
		return
	end
	camp:SetAttribute("Freed", true)
	local npc = camp:FindFirstChild("Helper") :: Model?
	if not npc then
		return
	end
	npc:SetAttribute("Busy", true)
	npc:SetAttribute("Trapped", false)
	pose(npc, "Wave")
	say(npc, "Thank you!")
	local box, size = npc:GetBoundingBox()
	local feet = Vector3.new(box.Position.X, box.Position.Y - size.Y / 2, box.Position.Z)
	local look = npc:GetPivot().LookVector
	local anchor = CFrame.lookAt(feet, feet + Vector3.new(look.X, 0, look.Z))
	if by then
		CutsceneService.PlayForCrew(by, "Rescue" .. string.gsub(who.Name, "[^%w]", ""), anchor)
	end
	task.delay(R.IntroSeconds + 0.2, function()
		if not raft.Parent then
			return
		end
		sparkle(feet + Vector3.new(0, 3, 0))
		MutantService.Clear(camp.Name)
		local list = camps[raft] or {}
		local i = table.find(list, camp)
		if i then
			table.remove(list, i)
		end
		camp:Destroy()
		local crew = putOnRaft(raft, who)
		if crew then
			table.insert(list, crew)
		end
		camps[raft] = list
		if crew then
			freedEvent:Fire(raft, who, by, crew)
		end
		-- the MISSING board shows them SAVED; a resumed run puts them straight back on the raft
		raft:SetAttribute("Saved_" .. string.gsub(who.Name, "[^%w_]", ""), true)
		local missing = tostring(raft:GetAttribute("Missing") or "")
		local place = tostring(camp:GetAttribute("Place") or "")
		raft:SetAttribute("Missing", (string.gsub(missing, `{who.Name}:{place}`, `{who.Name}:Raft`)))
		-- their name is only told now (brother A: "an intro when saved, not before")
		if by then
			for _, p in CrewService.GetMembers(by) do
				shopEvent:FireClient(p, "Saved", who.Name)
			end
		end
	end)
end

-- A net over the helper: 4 posts, a criss-cross of net lines, and R.Ropes ropes to cut (hold the prompt).
local function buildNet(raft: Model, camp: Model, who: any, centre: CFrame)
	local netColor = Color3.fromRGB(70, 140, 90)
	local ropeColor = Color3.fromRGB(200, 160, 90)
	local netParts = {}
	for _, c in { Vector3.new(-2.6, 0, -2.6), Vector3.new(2.6, 0, -2.6), Vector3.new(-2.6, 0, 2.6), Vector3.new(2.6, 0, 2.6) } do
		table.insert(netParts, part(camp, "NetPost", Vector3.new(0.5, 6.5, 0.5), centre * CFrame.new(c + Vector3.new(0, 3.25, 0)), Color3.fromRGB(120, 90, 60), Enum.Material.Wood))
	end
	for i = 0, 4 do
		local y = 1 + i * 1.2
		for _, side in { CFrame.new(0, y, -2.6), CFrame.new(0, y, 2.6), CFrame.new(-2.6, y, 0) * CFrame.Angles(0, math.rad(90), 0), CFrame.new(2.6, y, 0) * CFrame.Angles(0, math.rad(90), 0) } do
			table.insert(netParts, part(camp, "Net", Vector3.new(5.2, 0.12, 0.12), centre * side, netColor, Enum.Material.Fabric))
		end
	end
	for i = -2, 2 do
		for _, side in { CFrame.new(i * 1.1, 3.25, -2.6), CFrame.new(i * 1.1, 3.25, 2.6), CFrame.new(-2.6, 3.25, i * 1.1), CFrame.new(2.6, 3.25, i * 1.1) } do
			table.insert(netParts, part(camp, "Net", Vector3.new(0.12, 6.4, 0.12), centre * side, netColor, Enum.Material.Fabric))
		end
	end
	table.insert(netParts, part(camp, "Net", Vector3.new(5.4, 0.15, 5.4), centre * CFrame.new(0, 6.5, 0), netColor, Enum.Material.Fabric))
	for _, p in netParts do
		p.CanCollide = false
	end
	local left = R.Ropes
	for i = 1, R.Ropes do
		local a = math.rad(-60 + (i - 1) * (120 / math.max(1, R.Ropes - 1)))
		local dir = Vector3.new(math.sin(a), 0, -math.cos(a)) -- toward the raft side (front of the camp)
		local stake = centre.Position + centre:VectorToWorldSpace(dir * 7)
		local tie = centre.Position + centre:VectorToWorldSpace(dir * 2.6) + Vector3.new(0, 4.5, 0)
		local base = stake + Vector3.new(0, 0.9, 0)
		local rope = part(camp, "Rope", Vector3.new(0.3, 0.3, (tie - base).Magnitude), CFrame.lookAt((tie + base) / 2, tie), ropeColor, Enum.Material.Fabric)
		rope.CanCollide = false
		local peg = part(camp, "RopePeg", Vector3.new(0.8, 1.8, 0.8), CFrame.new(stake + Vector3.new(0, 0.9, 0)), Color3.fromRGB(120, 90, 60), Enum.Material.Wood)
		local cut = Instance.new("ProximityPrompt")
		cut.ActionText = "Cut"
		cut.ObjectText = "Rope"
		cut.HoldDuration = R.CutSeconds
		cut.RequiresLineOfSight = false
		cut.MaxActivationDistance = 10
		cut.Parent = peg
		cut.Triggered:Connect(function(player)
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if not (h and h.Health > 0) or not rope.Parent then
				return
			end
			rope:Destroy()
			cut:Destroy()
			left -= 1
			sparkle(base + Vector3.new(0, 1, 0))
			if left <= 0 then
				for _, p in netParts do
					if p.Parent then
						TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
						task.delay(0.7, function()
							p:Destroy()
						end)
					end
				end
				free(raft, camp, who, player)
			end
		end)
	end
end

-- atOverride: a spot of its own (a radio call, SeaEventsService) instead of next to the entry's place.
local function buildCamp(raft: Model, entry: any, who: any, first: boolean?, atOverride: Vector3?): Model?
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if not entry or typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return nil
	end
	local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local dist: number
	local at: Vector3
	if atOverride then
		at = Vector3.new(atOverride.X, surface, atOverride.Z)
		dist = Vector3.new(at.X - ox, 0, at.Z - oz).Magnitude
	else
		local radius = Places.Radius(entry)
		dist = math.max(C.MinDistance, entry.Distance - radius - C.Gap)
		local town = Places.TownOf(raft) or Vector3.new(ox, 0, oz) -- places sit round the town centre
		at = Vector3.new(town.X, surface, town.Z) + Places.Offset(entry.Bearing, dist)
		if first and C.FirstNear then
			-- the first rescue: a short, obvious swim from the raft, toward that place
			at = Vector3.new(ox, surface, oz) + Places.Offset(entry.Bearing, C.FirstNear)
		end
	end
	local toRaft = Vector3.new(ox, surface, oz) - at
	local face = CFrame.lookAt(at, at + Vector3.new(toRaft.X, 0, toRaft.Z))
	local trap = if R.Enabled and not first then who.Trap else nil

	local camp = Instance.new("Model")
	camp.Name = `HelperCamp_{raft.Name}_{entry.Name}` .. (if atOverride then "_" .. string.gsub(who.Name, "[^%w]", "") else "")
	camp:SetAttribute("RaftName", raft.Name)
	camp:SetAttribute("Place", entry.Name)
	if first then
		camp:SetAttribute("First", true)
	end
	-- A plank float on barrels (bigger when trapped: room to fight).
	local ds = if trap then R.DeckSize else Vector3.new(16, 1, 12)
	local hx, hz = ds.X / 2, ds.Z / 2
	local deck = part(camp, "Deck", ds, face * CFrame.new(0, 0.6, 0), Color3.fromRGB(160, 118, 76), Enum.Material.WoodPlanks)
	for _, off in { Vector3.new(-(hx - 2), -0.4, -(hz - 2)), Vector3.new(hx - 2, -0.4, -(hz - 2)), Vector3.new(-(hx - 2), -0.4, hz - 2), Vector3.new(hx - 2, -0.4, hz - 2) } do
		local barrel = part(camp, "Barrel", Vector3.new(3, 2.4, 2.4), face * CFrame.new(off) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 92, 150), Enum.Material.Plastic)
		barrel.Shape = Enum.PartType.Cylinder
	end
	-- A crate, two torches, a cooler to sit on. (The shop-name sign on the crate is gone, 2026-12-11 "there shouldn't
	-- be any writing on the crates": the helper's icon over the head already shows what they do. Config Sign unused.)
	part(camp, "Crate", Vector3.new(3, 3, 3), face * CFrame.new(-(hx - 3.5), 2.6, hz - 3), Color3.fromRGB(176, 142, 96), Enum.Material.Wood)
	part(camp, "Cooler", Vector3.new(2.6, 1.6, 1.6), face * CFrame.new(hx - 5, 1.9, hz - 4), Color3.fromRGB(236, 236, 230), Enum.Material.Plastic)
	local top = deck.Position.Y + deck.Size.Y / 2
	torchPost(camp, (face * CFrame.new(-(hx - 1), 0, -(hz - 1))).Position + Vector3.new(0, top - at.Y, 0))
	torchPost(camp, (face * CFrame.new(hx - 1, 0, -(hz - 1))).Position + Vector3.new(0, top - at.Y, 0))

	local npc = makeHelper(who)
	if npc then
		camp:SetAttribute("Helper", who.Name)
		-- untrapped: in the middle facing the raft; guarded: backed into a back corner; netted: under the net
		local spot = if trap == "Guards" then Vector3.new(hx - 3, 0, hz - 3) elseif trap == "Net" then Vector3.new(0, 0, hz - 6) else Vector3.new(0, 0, 1)
		stand(npc, face * CFrame.new(spot), top)
		if trap then
			npc:SetAttribute("Trapped", true)
			npc:SetAttribute("Trap", trap)
			camp:SetAttribute("Trapped", trap)
		end
		npc.Parent = camp
		pose(npc, if trap then "Scared" else "Idle")
	end
	camp:SetAttribute("SafeRadius", C.SafeRadius)
	camp.Parent = folder
	if npc and trap == "Net" then
		local c = face * CFrame.new(0, 0, hz - 6)
		buildNet(raft, camp, who, CFrame.new(c.Position.X, top, c.Position.Z) * c.Rotation)
	elseif npc and trap == "Guards" then
		-- guards: harder further out (StageFar); spread over the front of the float, away from the helper
		local stages = if dist >= R.StageFar[2] then { 1, 2, 3 } elseif dist >= R.StageFar[1] then { 1, 1, 2 } else { 1, 1, 1 }
		local area = { cf = CFrame.new(deck.Position.X, top, deck.Position.Z) * face.Rotation, half = Vector2.new(hx - 1.5, hz - 1.5) }
		for i = 1, R.Guards do
			local x = -(hx - 4) + (i - 1) * ((2 * hx - 8) / math.max(1, R.Guards - 1))
			MutantService.Spawn(who.Guard or "Soggy", stages[(i - 1) % #stages + 1], area, camp.Name, Vector2.new(x, -2))
		end
		local conn: RBXScriptConnection
		conn = MutantService.Beaten:Connect(function(group: string?, by: Player?)
			if not camp.Parent then
				conn:Disconnect()
				return
			end
			if group == camp.Name and MutantService.Alive(camp.Name) == 0 then
				conn:Disconnect()
				free(raft, camp, who, by)
			end
		end)
	end
	return camp
end

local function refresh()
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return
	end
	for raft, list in camps do
		if not raft.Parent then
			for _, camp in list do
				camp:Destroy()
			end
			camps[raft] = nil
		end
	end
	for _, raft in rafts:GetChildren() do
		if raft:IsA("Model") and not camps[raft] and raft:GetAttribute("OriginX") ~= nil then
			-- Random places and random people, no repeats in one sea, and never a person another raft in this server
			-- already has (brother A 2026-12-10: "always 1 of the same person"), unless everyone is taken.
			local places = table.clone(Places.List())
			local taken = {}
			for _, other in rafts:GetChildren() do
				if other ~= raft then
					for _, pair in string.split(tostring(other:GetAttribute("Missing") or ""), ",") do
						local name = string.match(pair, "^(.-):")
						if name then
							taken[name] = true
						end
					end
				end
			end
			local people, spare = {}, {}
			for _, h in C.Helpers do
				table.insert(if taken[h.Name] then spare else people, h)
			end
			while #people < (C.PerRaft or 1) and #spare > 0 do
				table.insert(people, table.remove(spare, rng:NextInteger(1, #spare)))
			end
			local list, missing = {}, {}
			for n = 1, math.min(C.PerRaft or 1, #places, #people) do
				local entry = table.remove(places, rng:NextInteger(1, #places))
				local pickAt = rng:NextInteger(1, #people)
				if n == 1 and C.FirstPick then -- the first rescue: the fishing helper when free (food right away)
					for i, h in people do
						if h.Name == C.FirstPick then
							pickAt = i
						end
					end
				end
				local who = table.remove(people, pickAt)
				local camp = buildCamp(raft, entry, who, n == 1)
				if camp then
					table.insert(list, camp)
					table.insert(missing, `{who.Name}:{entry.Name}`)
				end
			end
			camps[raft] = list
			raft:SetAttribute("Missing", table.concat(missing, ",")) -- the MISSING board (MissingBoard.client)
		end
	end
end

-- A resumed run (ResumeService): this raft's sea gets back the same helpers at the same places ("Name:Place,...").
-- Play a looping pose ("Idle", "Cheer", "Hammer", "Throw", "Wave") on a helper model (HelperJobService).
function CampService.Pose(npc: Model, name: string)
	pose(npc, name)
end

function CampService.Rebuild(raft: Model, missing: string)
	for _, camp in camps[raft] or {} do
		camp:Destroy()
	end
	local list, kept = {}, {}
	camps[raft] = list -- putOnRaft counts the crew already back on the raft
	for _, pair in string.split(missing, ",") do
		local who, place = string.match(pair, "^(.-):(.*)$")
		local helper, entry = nil, nil
		for _, h in C.Helpers do
			if h.Name == who then
				helper = h
			end
		end
		for _, e in Places.List() do
			if e.Name == place then
				entry = e
			end
		end
		if helper and place == "Raft" then
			local crew = putOnRaft(raft, helper) -- saved before the player left
			if crew then
				table.insert(list, crew)
				table.insert(kept, `{who}:Raft`)
			end
		elseif helper and entry then
			local camp = buildCamp(raft, entry, helper)
			if camp then
				table.insert(list, camp)
				table.insert(kept, `{who}:{place}`)
			end
		elseif helper and place == "Radio" then
			-- stranded by a radio call (Strand): out at sea again, on a new spot round the raft
			local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
			if typeof(ox) == "number" and typeof(oz) == "number" then
				local a = rng:NextNumber(0, math.pi * 2)
				local at = Vector3.new(ox, 0, oz) + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(150, 200)
				local camp = buildCamp(raft, { Name = "Radio" }, helper, nil, at)
				if camp then
					table.insert(list, camp)
					table.insert(kept, `{who}:Radio`)
				end
			end
		end
	end
	camps[raft] = list
	raft:SetAttribute("Missing", table.concat(kept, ","))
end

-- A radio call (SeaEventsService "RadioCall"): one helper this raft's sea does not have yet, stranded at `at` and
-- trapped as usual (guards or a net). They join the MISSING board ("Name:Radio") and, once freed, the raft like any
-- other helper. Returns the camp (attribute Helper = their name), or nil when every helper is already in this sea.
function CampService.Strand(raft: Model, at: Vector3): Model?
	if not C.Enabled or not raft.Parent then
		return nil
	end
	local have = {}
	for _, pair in string.split(tostring(raft:GetAttribute("Missing") or ""), ",") do
		local name = string.match(pair, "^(.-):")
		if name then
			have[name] = true
		end
	end
	-- prefer someone no other raft in this server has (like refresh), else anyone this sea doesn't have
	local taken: { [string]: boolean } = {}
	local rafts = workspace:FindFirstChild("Rafts")
	for _, other in if rafts then rafts:GetChildren() else {} do
		if other ~= raft then
			for _, pair in string.split(tostring(other:GetAttribute("Missing") or ""), ",") do
				local name = string.match(pair, "^(.-):")
				if name then
					taken[name] = true
				end
			end
		end
	end
	local spare, unclaimed = {}, {}
	for _, h in C.Helpers do
		if not have[h.Name] then
			table.insert(spare, h)
			if not taken[h.Name] then
				table.insert(unclaimed, h)
			end
		end
	end
	if #spare == 0 then
		return nil
	end
	local pool = if #unclaimed > 0 then unclaimed else spare
	local who = pool[rng:NextInteger(1, #pool)]
	local camp = buildCamp(raft, { Name = "Radio" }, who, nil, at)
	if not camp then
		return nil
	end
	local list = camps[raft] or {}
	table.insert(list, camp)
	camps[raft] = list
	local missing = tostring(raft:GetAttribute("Missing") or "")
	raft:SetAttribute("Missing", (if missing == "" then "" else missing .. ",") .. `{who.Name}:Radio`)
	return camp
end

-- True while this raft's sea still has a helper a radio call could bring (CampService.Strand would work).
function CampService.HasSpare(raft: Model): boolean
	local have = {}
	for _, pair in string.split(tostring(raft:GetAttribute("Missing") or ""), ",") do
		local name = string.match(pair, "^(.-):")
		if name then
			have[name] = true
		end
	end
	for _, h in C.Helpers do
		if not have[h.Name] then
			return true
		end
	end
	return false
end

function CampService.SetOnHelper(fn: (Player, Model) -> ())
	onHelper = fn
end

function CampService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Camps"
	folder.Parent = workspace
	Players.PlayerRemoving:Connect(function(player)
		lastTalk[player] = nil
		tipIndex[player] = nil
		lastBuy[player] = nil
		found[player] = nil
	end)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local names = {}
	for _, d in Config.TRADER_ITEMS do
		table.insert(names, d.Item)
	end
	workspace:SetAttribute("TraderStock", table.concat(names, ","))
	shopEvent = Instance.new("RemoteEvent")
	shopEvent.Name = "Shop"
	shopEvent.Parent = remotes
	shopEvent.OnServerEvent:Connect(function(player, action, item, shop)
		if action == "Buy" then
			buy(player, item, shop)
		end
	end)
end

function CampService.Start()
	if not C.Enabled then
		return
	end
	task.spawn(function()
		while true do
			refresh()
			task.wait(2)
		end
	end)
	-- Hank turns to the nearest player close by (research: NPCs that notice you feel alive).
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, list in camps do
				for _, camp in list do
				local hank = camp:FindFirstChild("Helper") :: Model?
				if hank and hank:GetAttribute("Busy") ~= true then
					local at = hank:GetPivot()
					local best, bestD = nil, 20
					for _, p in Players:GetPlayers() do
						local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if r then
							local d = (r.Position - at.Position).Magnitude
							if d < bestD then
								best, bestD = r, d
							end
						end
					end
					if best then
						local target = Vector3.new(best.Position.X, at.Y, best.Position.Z)
						if (target - at.Position).Magnitude > 0.5 then
							hank:PivotTo(CFrame.lookAt(at.Position, target))
						end
					end
					-- Found: the first time a player comes close, a wave and a pop on their screen.
					for _, p in Players:GetPlayers() do
						local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local mine = found[p]
						if r and not camp:GetAttribute("Crew") and not (mine and mine[camp]) and (r.Position - at.Position).Magnitude <= (C.FoundDistance or 45) then
							mine = mine or {}
							mine[camp] = true
							found[p] = mine
							local name = tostring(hank:GetAttribute("HelperName") or "a helper")
							local raftName = camp:GetAttribute("RaftName")
							local raftsFolder = workspace:FindFirstChild("Rafts")
							local home = raftsFolder and typeof(raftName) == "string" and raftsFolder:FindFirstChild(raftName)
							local key = "Met_" .. string.gsub(name, "[^%w_]", "") -- attribute names can't have spaces ("Nurse June")
							if home and home:GetAttribute(key) ~= true then
								home:SetAttribute(key, true) -- the crew's MISSING board shows them FOUND
							end
							if hank:GetAttribute("Trapped") == true then
								local trap = if hank:GetAttribute("Trap") == "Net" then "net" else "help"
								say(hank, LinePicker.Pick(hank, trap, if trap == "net" then R.NetLines else R.HelpLines) or "Help!")
							else
								say(hank, "Hey! Over here!")
							end
						end
					end
				end
				end
			end
		end
	end)
end

return CampService
