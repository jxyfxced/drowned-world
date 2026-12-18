--!strict
-- Gear: weapons and armor (A-AI, 2026-12-09; docs/gear.md, Config GEAR_WEAPONS / GEAR_ARMOR).
-- Your best weapon is the one you fight with and your best armor is always worn (no menus, kids: no choosing).
-- Everyone has the Fishing Spear; better ones are inventory items (Item_<Name>) you craft, find or win.
--
-- Other services ask:
--   GearService.Damage(player, base, foe?, bossTier?): number -- a hit's damage with the player's weapon (base * Power * BossArmorMult);
--                                                                foe = "Boss" | "Mimic" | "Alien" | ... for the top jobs' FoeMult;
--                                                                bossTier = 1 (early/normal, default), 2 (mid), 3 (late/Day 100)
--   GearService.FoeMult(player, foe): number     -- 1, or the job's FoeMult when its Foe is this foe
--   GearService.LootDamage(player, base): number -- a break-in hit (base * LootMult: a crowbar opens doors fastest)
--   GearService.Hurt(humanoid, amount)          -- TakeDamage, less the armor's Cut if it is a player; none while Dodging
-- Player attributes (for the UI): Weapon (name), Armor (name or nil).
-- Remotes.Gear: client -> server FireServer("Hold", on: boolean, out: boolean?): show / hide the weapon in your hand
-- (others see it); out = it is the picked tool (combos only then, GearService.ComboKind).

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local HeldItem = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeldItem"))
local HELD = Config.HELD_ITEMS
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local HeldPbr = require(script.Parent.Parent:WaitForChild("HeldPbr"))

local GearService = {}

type Weapon = { Name: string, Title: string, Icon: string, Power: number, LootMult: number, Starter: boolean?, Mesh: string, Texture: string, Length: number, Grip: number }
type Armor = { Name: string, Title: string, Icon: string, Cut: number }

local WEAPONS = Config.GEAR_WEAPONS :: { Weapon }
local ARMOR = Config.GEAR_ARMOR :: { Armor }

local function owns(player: Player, name: string): boolean
	local v = player:GetAttribute("Item_" .. name)
	return typeof(v) == "number" and v >= 1
end

function GearService.WeaponOf(player: Player): Weapon
	local gun = ShotNow.Gun(player)
	if gun then
		-- a shooter's shot (GunService): its Power, its icon on the hit marker
		return { Name = gun.Name, Title = gun.Title, Icon = gun.Icon, Power = gun.Power, LootMult = 1, Mesh = "", Texture = "", Length = 1, Grip = 0 }
	end
	local best = WEAPONS[1]
	for _, w in WEAPONS do
		if w.Starter or owns(player, w.Name) then
			best = w
		end
	end
	return best
end

function GearService.ArmorOf(player: Player): Armor?
	local best: Armor? = nil
	for _, a in ARMOR do
		if owns(player, a.Name) then
			best = a
		end
	end
	return best
end

-- The perks of the player's crew job at its level (a Config.CLASSES[..].Levels entry: BiteMult, LootMult,
-- DamageMult, HealthBonus, Starter), from the "Class" attribute and the "Job_<Id>" level JobsService sets.
function GearService.ClassOf(player: Player): { [string]: any }?
	local id = player:GetAttribute("Class")
	for _, c in Config.CLASSES do
		if c.Id == id then
			local level = math.clamp(tonumber(player:GetAttribute("Job_" .. c.Id)) or 1, 1, #c.Levels)
			return c.Levels[level]
		end
	end
	return nil
end

-- The top jobs hit their own foe harder (Config.CLASSES Foe / FoeMult): Gator Ranger vs Glowjaw, Firefighter vs
-- mimics, Captain vs bosses, Treasure Hunter vs the Deep Lights.
function GearService.FoeMult(player: Player, foe: string?): number
	local class = GearService.ClassOf(player)
	if foe and class and class.Foe == foe and typeof(class.FoeMult) == "number" then
		return class.FoeMult
	end
	return 1
end

function GearService.BossArmorMult(weaponName: string, bossTier: number?): number
	local tier = if typeof(bossTier) == "number" and bossTier == bossTier then math.clamp(math.floor(bossTier), 1, 3) else 1
	if tier <= 1 then
		return 1
	end
	local armorCfg = (Config :: any).BOSS_ARMOR
	if not armorCfg then
		return 1
	end
	local wTier = armorCfg.WeaponTier and armorCfg.WeaponTier[weaponName]
	if typeof(wTier) ~= "number" then
		wTier = 0
	end
	local row = armorCfg.Multipliers and armorCfg.Multipliers[tier]
	local mult = if row then row[wTier] else nil
	return if typeof(mult) == "number" then mult else 1
end

function GearService.Damage(player: Player, base: number, foe: string?, bossTier: number?): number
	if typeof(base) ~= "number" or base ~= base or math.abs(base) >= 1e6 or base <= 0 then
		return 0
	end
	local class = GearService.ClassOf(player)
	local mult = (if class and class.DamageMult then class.DamageMult else 1) * GearService.FoeMult(player, foe)
	local wTier = tonumber(player:GetAttribute("WeaponTier")) or 1
	if wTier > 1 then
		mult *= 1 + math.clamp(wTier - 1, 0, 4) * 0.08
	end
	local gun = ShotNow.Gun(player)
	if gun and gun.Power <= 0 then
		return 0 -- the Water Cannon only pushes
	end
	local weapon = GearService.WeaponOf(player)
	mult *= GearService.BossArmorMult(weapon.Name, bossTier)
	-- Combo (CombatFeelService): every landed hit counts; the weapon's finisher hits harder. Server timing only.
	local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService")) :: any
	mult *= CombatFeelService.CountHit(player)
	return math.max(1, math.floor(base * weapon.Power * mult + 0.5))
end

function GearService.LootDamage(player: Player, base: number): number
	local w = GearService.WeaponOf(player)
	local class = GearService.ClassOf(player)
	local mult = if class and class.LootMult then class.LootMult else 1
	return math.max(1, math.floor(base * w.LootMult * mult + 0.5))
end

-- Safe while watching a movie and for a while after a run starts (brother A 2026-12-10: an iguana already on the raft
-- hurt players during the intro). The opening movie and the wake-up run on the client, so the server gives each run start
-- Config.RUN_START_SAFE_SECONDS (attribute "SafeUntil", server time); CutsceneService adds CUTSCENE_SAFE_AFTER after
-- each server movie. Monsters read this too and leave safe players alone.
function GearService.IsSafe(player: Player): boolean
	if player:GetAttribute("InCutscene") ~= nil then
		return true
	end
	local now = workspace:GetServerTimeNow()
	local untilT = player:GetAttribute("SafeUntil")
	if typeof(untilT) == "number" and now < untilT then
		return true
	end
	local postBossUntil = player:GetAttribute("PostBossSafeUntil")
	if typeof(postBossUntil) == "number" and now < postBossUntil then
		return true
	end
	return false
end

function GearService.MakeSafe(player: Player, seconds: number)
	local now = workspace:GetServerTimeNow()
	local old = player:GetAttribute("SafeUntil")
	player:SetAttribute("SafeUntil", math.max(if typeof(old) == "number" then old else 0, now + seconds))
end

function GearService.GrantPostBossShield(player: Player, seconds: number?)
	if not player or not player.Parent then
		return
	end
	local phasing = (Config :: any).BOSS_PHASING
	local duration = if typeof(seconds) == "number" and seconds == seconds and seconds > 0
		then seconds
		else (if phasing and typeof(phasing.PostBossShieldSeconds) == "number" then phasing.PostBossShieldSeconds else 15)
	local now = workspace:GetServerTimeNow()
	local old = player:GetAttribute("PostBossSafeUntil")
	player:SetAttribute("PostBossSafeUntil", math.max(if typeof(old) == "number" then old else 0, now + duration))
end

function GearService.Hurt(humanoid: Humanoid, amount: number): number
	if typeof(amount) ~= "number" or amount ~= amount or math.abs(amount) >= 1e6 or amount <= 0 then
		return 0
	end
	local player = Players:GetPlayerFromCharacter(humanoid.Parent)
	if player and (GearService.IsSafe(player) or player:GetAttribute("InCutscene") ~= nil) then
		return 0
	end
	if player and player:GetAttribute("Dodging") == true then
		-- rolling out of the way (CombatFeelService): no damage, a "Miss!" pops over you
		local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService")) :: any
		CombatFeelService.Dodged(player, humanoid)
		return 0
	end
	if player then
		local armor = GearService.ArmorOf(player)
		if armor then
			amount *= 1 - armor.Cut
		end
		local MedkitService = require(script.Parent:WaitForChild("MedkitService")) :: any
		if MedkitService.Save(player, humanoid, amount) then
			return 0 -- a Medkit picked you back up
		end
	end
	humanoid:TakeDamage(amount)
	return amount
end

-- The weapon in your hand ------------------------------------------------------------------------------------------

local meshCache: { [string]: MeshPart | false } = {}
local holding: { [Player]: boolean } = {}
local armed: { [Player]: boolean } = {} -- the weapon is the tool you picked (not just popped up by V with another tool)
local lastHoldToggle: { [Player]: number } = {}

-- The combo kind of the weapon in your hand (Config.COMBOS.Kinds key), or nil: no combo with empty hands, another
-- tool out (rod, net, axe, food) or the weapon only popped up for a V hit. The kind comes from the weapon the server
-- says you own; the client only says which hotbar slot is picked (it can pick the weapon any time anyway).
function GearService.ComboKind(player: Player): string?
	if not holding[player] or not armed[player] then
		return nil
	end
	local char = player.Character
	if not char or char:FindFirstChild("HeldTool") then
		return nil
	end
	local kind: string? = (Config.COMBOS.ByWeapon :: any)[GearService.WeaponOf(player).Name]
	return if kind and (Config.COMBOS.Kinds :: any)[kind] then kind else nil
end

local function makeLook(w: Weapon): BasePart
	-- The baked PBR look (Config.HELD_PBR, long side +Y, business end up) when it loaded; else the older mesh below.
	local pbr = if w.Mesh ~= "" then HeldPbr.Mesh(w.Name) else nil
	if pbr then
		local m = pbr:Clone()
		m.Size = pbr.Size * (w.Length / math.max(pbr.Size.Y, 0.01))
		return m
	end
	if w.Mesh ~= "" then
		local cached = meshCache[w.Name]
		if cached == nil then
			local ok, m = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. w.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok and m then
				if w.Texture ~= "" then
					m.TextureContent = Content.fromUri("rbxassetid://" .. w.Texture)
				end
				cached = m
			else
				warn(`[GearService] {w.Name} mesh did not load; using a plain part`)
				cached = false
				LookRetry.Later("Gear" .. w.Name, function() -- try again later (a new asset can still be processing)
					if meshCache[w.Name] == false then
						meshCache[w.Name] = nil
					end
				end)
			end
			meshCache[w.Name] = cached
		end
		if cached then
			local m = (cached :: MeshPart):Clone()
			local ms = m.MeshSize
			if ms.Z > ms.Y then
				-- A mesh made lying down (long side along Z, e.g. the butter knife): an invisible holder stands up
				-- along Y like every other weapon and carries the mesh turned upright inside it.
				m.Size = ms * (w.Length / math.max(ms.Z, 0.01))
				local holder = Instance.new("Part")
				holder.Transparency = 1
				holder.Size = Vector3.new(0.3, w.Length, 0.3)
				m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.Massless = false, false, false, false, true
				-- A Weld with a fixed offset, not a WeldConstraint: a WeldConstraint keeps whatever gap the two parts
				-- have when they enter the world, and the holder is moved to the hand first, so the mesh was left
				-- ~600 studs away and the butter knife never showed in your hand (fixed 2026-12-11).
				local weld = Instance.new("Weld")
				weld.Part0 = holder
				weld.Part1 = m
				weld.C0 = CFrame.Angles(math.rad(if (w :: any).TipUp then 90 else -90), 0, 0)
				m.CFrame = holder.CFrame * weld.C0
				weld.Parent = m
				m.Parent = holder
				return holder
			end
			m.Size = ms * (w.Length / math.max(ms.Y, 0.01)) -- keep its shape, long side = Length
			return m
		end
	end
	local p = Instance.new("Part")
	p.Size = Vector3.new(0.4, w.Length, 0.4)
	p.Color = Color3.fromRGB(150, 110, 70)
	p.Material = Enum.Material.Wood
	return p
end

local function updateHeld(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldWeapon")
	local w = GearService.WeaponOf(player)
	if not holding[player] then
		if old then
			old:Destroy()
		end
		return
	end
	if old and old:GetAttribute("Weapon") == w.Name then
		return
	end
	if old then
		old:Destroy()
	end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local look = makeLook(w)
	look.Name = "HeldWeapon"
	look:SetAttribute("Weapon", w.Name)
	-- In the fist, following the hand (Shared.HeldItem). A grip at the top end (Grip > 0) turns it round so the
	-- business end still points away.
	HeldItem.Attach(char, look, w.Name, { Grip = w.Grip, Flip = w.Grip > 0 })
end

-- Another tool in your hand (the Axe, ChopService; the throw net, DebrisService): w = { Name, Mesh, Texture, Length,
-- Grip } or nil to put it away. Same look and grip rules as a weapon; named "HeldTool" so it never clashes with
-- HeldWeapon. w.Look (a ready BasePart) hangs down from the fist instead. `only`: with w = nil, put it away only if
-- the tool in hand is that one (so the axe putting itself away never takes the net that was just picked).
function GearService.ShowInHand(player: Player, w: any, only: string?)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldTool")
	if old and not w and only and old:GetAttribute("Tool") ~= only then
		return
	end
	if old then
		old:Destroy()
	end
	if not w then
		return
	end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	if w.Look then
		local look = (w.Look :: BasePart):Clone()
		look.Name = "HeldTool"
		look:SetAttribute("Tool", w.Name)
		for _, p in (look :: Instance):GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
			end
		end
		look.Anchored, look.CanCollide, look.CanQuery, look.CanTouch, look.Massless = false, false, false, false, true
		local inHand = CFrame.new(0, -hand.Size.Y * HELD.Palm - look.Size.Y / 2 + 0.25, 0) -- hangs from the fist (a net)
		look:PivotTo(hand.CFrame * inHand)
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = look
		weld.C0 = inHand
		weld.Parent = look
		look.Parent = char
		return
	end
	-- w.Part: a ready look held like a weapon (the fishing rod, ToolLookService); else built from w.Mesh.
	local look = if w.Part then (w.Part :: BasePart):Clone() else makeLook(w)
	look.Name = "HeldTool"
	look:SetAttribute("Tool", w.Name)
	HeldItem.Attach(char, look, w.Name, { Grip = w.Grip, Flip = w.Grip > 0 })
end

local function refresh(player: Player)
	player:SetAttribute("Weapon", GearService.WeaponOf(player).Name)
	local armor = GearService.ArmorOf(player)
	player:SetAttribute("Armor", if armor then armor.Name else nil)
	updateHeld(player)
end

local function watch(player: Player)
	-- Nothing can hurt you for your first SPAWN_SAFE_SECONDS after any spawn (brother A 2026-12-11: "nothing should be
	-- able to harm you 15s in"): a respawn, joining a crew mid-night, or the run start (which gets the longer time).
	player.CharacterAdded:Connect(function()
		GearService.MakeSafe(player, Config.SPAWN_SAFE_SECONDS)
	end)
	if player.Character then
		GearService.MakeSafe(player, Config.SPAWN_SAFE_SECONDS)
	end
	player:GetAttributeChangedSignal("InLobby"):Connect(function()
		player:SetAttribute("PostBossSafeUntil", nil)
		player:SetAttribute("ActiveBossRaft", nil)
		if player:GetAttribute("InLobby") == false then
			GearService.MakeSafe(player, Config.RUN_START_SAFE_SECONDS) -- the intro movie + goals card + wake-up
		end
	end)
	player.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, 5) == "Item_" then
			refresh(player)
		end
	end)
	player.CharacterAdded:Connect(function()
		holding[player] = false
		armed[player] = false
		task.defer(refresh, player)
	end)
	refresh(player)
end

function GearService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Gear"
	remote.Parent = remotes
	remote.OnServerEvent:Connect(function(player: Player, action: any, on: any, out: any)
		if typeof(action) ~= "string" or action ~= "Hold" or typeof(on) ~= "boolean" then
			return
		end
		if out ~= nil and typeof(out) ~= "boolean" then
			return
		end
		if on and (player:GetAttribute("InLobby") == true or not CanAct.Check(player)) then
			on = false -- lobby, down, or dead: nothing in your hands
		end
		armed[player] = on and out == true
		if holding[player] == on then
			return
		end
		local now = os.clock()
		if on and now - (lastHoldToggle[player] or -math.huge) < 0.08 then
			return
		end
		if on then
			lastHoldToggle[player] = now
		end
		holding[player] = on
		updateHeld(player)
	end)
end

function GearService.Start()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		holding[p] = nil
		armed[p] = nil
		lastHoldToggle[p] = nil
		p:SetAttribute("PostBossSafeUntil", nil)
		p:SetAttribute("ActiveBossRaft", nil)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(watch, p)
	end
end

return GearService
