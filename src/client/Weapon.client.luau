--!strict
-- Your weapon (A-AI 2026-12-09; docs/gear.md). Hotbar slot 4 "Fight" holds your best weapon (GearService picks it).
-- With it out: click (or V, or the mobile Hit button) swings it: a swing animation, a whoosh, and the same hit as V
-- (mimics, iguanas, boss weak spots; the server checks range and works out the damage). Quick swings run the
-- weapon's own combo (Config.COMBOS: pokes + lunge, swings + smash, sweep + spin, slashes + cross-cut).
-- V with another tool out still hits and the weapon pops into your hand for a moment.
-- Remotes.Gear "Hold" tells the server to show the weapon in your hand so the crew sees it too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))

local player = Players.LocalPlayer
local gearEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gear") :: RemoteEvent

local sentHeld, sentOut = false, false
local showUntil = 0
local lastSwing = 0
local lastSwingAt = 0

local function wantHeld(): boolean
	return HudBus.GetState("Tool") == "Weapon" or os.clock() < showUntil
end

-- Tells the server whether the weapon shows in your hand, and whether it is the picked tool (combos only then).
local function syncHeld()
	local on = wantHeld()
	local out = on and HudBus.GetState("Tool") == "Weapon"
	if on ~= sentHeld or out ~= sentOut then
		sentHeld, sentOut = on, out
		gearEvent:FireServer("Hold", on, out)
	end
end

-- This weapon's combo (Config.COMBOS), only while it is the tool in your hand.
type Move = { Anim: number, Speed: number, Pose: string? }
type Kind = { Hits: number, Window: number, Moves: { Move } }
local COMBOS = Config.COMBOS
local function comboKind(): Kind?
	if HudBus.GetState("Tool") ~= "Weapon" then
		return nil
	end
	local w = player:GetAttribute("Weapon")
	local name = if typeof(w) == "string" then ((COMBOS.ByWeapon :: any) :: { [string]: string })[w] else nil
	return if name then ((COMBOS.Kinds :: any) :: { [string]: Kind })[name] else nil
end

local swingTrack: AnimationTrack? = nil
local function loadTrack(): AnimationTrack?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator or Config.GEAR_SWING_ANIM == "" then
		return nil
	end
	if swingTrack and (swingTrack :: any).Parent ~= nil then
		return swingTrack
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. Config.GEAR_SWING_ANIM
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		swingTrack = track
		return track
	end
	return nil
end

-- Combo tracks (Config.GEAR_COMBO_ANIMS, by number) and the hit flinch, loaded once per character.
local comboTracks: { [number]: AnimationTrack } = {}
local comboFor: Animator? = nil
local flinchTrack: AnimationTrack? = nil
local comboStep = 0
local function loadExtra()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	if comboFor ~= animator then
		comboFor = animator
		table.clear(comboTracks)
		for i, id in Config.GEAR_COMBO_ANIMS :: { string } do
			local anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. id
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and track then
				track.Priority = Enum.AnimationPriority.Action2
				track.Looped = false
				comboTracks[i] = track
			end
		end
	end
	if not flinchTrack or (flinchTrack :: any).Parent == nil then
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. Config.GEAR_FLINCH_ANIM
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action3
			track.Looped = false
			flinchTrack = track
		end
	end
end

local function hookFlinch(char: Model)
	table.clear(comboTracks)
	comboFor = nil
	flinchTrack = nil
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local last = hum.Health
	hum.HealthChanged:Connect(function(h)
		if h < last - 2 and h > 0 then
			loadExtra()
			if flinchTrack and not (flinchTrack :: AnimationTrack).IsPlaying then
				(flinchTrack :: AnimationTrack):Play(0.05, 1, 1.4)
			end
		end
		last = h
	end)
end
player.CharacterAdded:Connect(hookFlinch)
if player.Character then
	task.spawn(hookFlinch, player.Character)
end

-- The swing whoosh fits the weapon (Config.FIGHT_SFX.SwingByWeapon: a light swish for the butter knife, a deep one
-- for the crowbar and Sal's wrench), deeper on the combo finisher. FightSfx adds the pitch wobble.
local FightSfx = require(script.Parent:WaitForChild("FightSfx"))
local SWING_BY_WEAPON = Config.FIGHT_SFX.SwingByWeapon :: { [string]: string }

local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))

-- Pole finisher: a short dash forward of your own body (you own your character, so it moves at once).
local lungeAtt: Attachment? = nil
local function lunge()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") or hum.SeatPart ~= nil
		or hum:GetState() == Enum.HumanoidStateType.Swimming
		or root:FindFirstChild("FeelPush") then -- mid dodge roll / hurt shove (CombatFeel.client): two pushes would fight
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		return
	end
	if lungeAtt then
		lungeAtt:Destroy()
	end
	local v = look.Unit * COMBOS.LungeSpeed
	local att = Instance.new("Attachment")
	att.Name = "LungePush"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(v.X, v.Z)
	lv.MaxForce = root.AssemblyMass * 1500
	lv.Parent = att
	lungeAtt = att
	task.delay(COMBOS.LungeTime, function()
		att:Destroy()
		if lungeAtt == att then
			lungeAtt = nil
		end
	end)
end

-- Club finisher: a glowing ring bursts out on the ground in front of you (one reused part; the server does the push).
local TweenService = game:GetService("TweenService")
local shockRing = Instance.new("Part")
shockRing.Name = "ComboShock"
shockRing.Shape = Enum.PartType.Cylinder
shockRing.Material = Enum.Material.Neon
shockRing.Color = Color3.fromRGB(255, 200, 80)
shockRing.Anchored, shockRing.CanCollide, shockRing.CanQuery, shockRing.CanTouch = true, false, false, false
shockRing.CastShadow = false
shockRing.Transparency = 1
local function groundShock()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") or hum.FloorMaterial == Enum.Material.Air then
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local at = root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2 - 0.1, 0)
		+ (if look.Magnitude > 0.01 then look.Unit * 3 else Vector3.zero)
	if shockRing.Parent == nil then
		shockRing.Parent = workspace
	end
	shockRing.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	shockRing.Size = Vector3.new(0.2, 1, 1)
	shockRing.Transparency = 0.15
	local d = COMBOS.ShockRadius * 2
	TweenService:Create(shockRing, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, d, d),
		Transparency = 1,
	}):Play()
	ActionAnims.Kick(0.6)
end

local function swing()
	local now = os.clock()
	if now - lastSwing < Config.GEAR_SWING_COOLDOWN or not CanAct.Check(player) then
		return
	end
	local kind = comboKind()
	lastSwing = now
	if HudBus.GetState("Tool") ~= "Weapon" then
		showUntil = now + Config.GEAR_SHOW_AFTER_SWING
	end
	syncHeld()
	-- The weapon's own combo while it is the tool in your hand (Config.COMBOS); a V hit with another tool out (or a
	-- weapon with no combo) is one plain swing. The server counts the real combo from the hits that land.
	local move: Move? = nil
	if kind then
		comboStep = if now - lastSwingAt <= kind.Window then comboStep % kind.Hits + 1 else 1
		move = kind.Moves[comboStep]
	else
		comboStep = 0
	end
	local fin = kind ~= nil and comboStep == kind.Hits
	lastSwingAt = now
	loadExtra()
	local track = (if move then comboTracks[move.Anim] else nil) or loadTrack()
	if track then
		track:Play(0.05, 1, if move then move.Speed else 1.6)
	end
	local pose = move and move.Pose
	if pose then
		ActionAnims.Strike(pose)
		if pose == "Lunge" then
			lunge()
		elseif pose == "Smash" then
			task.delay(0.25, groundShock) -- when the smash comes down
		end
	end
	player:SetAttribute("Combo", comboStep)
	player:SetAttribute("ComboFin", fin)
	local weapon = player:GetAttribute("Weapon")
	local swingName = (if typeof(weapon) == "string" then SWING_BY_WEAPON[weapon] else nil) or "Swing"
	local def = (Config.AUDIO_SFX :: any)[swingName]
	local base = (def and def.Pitch) or 1
	FightSfx.Cue(swingName, nil, nil, base * (if fin then 0.82 else 1) * (0.97 + comboStep * 0.03))
	player:SetAttribute("LastSwing", now) -- for tests
	task.delay(Config.GEAR_SHOW_AFTER_SWING + 0.05, syncHeld)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		swing() -- Mimic/Iguana/Boss/HoodBoss clients send the hit on V themselves
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and HudBus.GetState("Tool") == "Weapon" then
		swing()
		HudBus.Action("Hit", true) -- the same pick as the mobile Hit button
	end
end)

-- The mobile Hit button (MobileHud) sets "Swing".
HudBus.StateChanged:Connect(function(key: string)
	if key == "Swing" then
		swing()
	elseif key == "Tool" then
		syncHeld()
	end
end)

player.CharacterAdded:Connect(function()
	swingTrack = nil
	sentHeld, sentOut = false, false -- the server forgets on respawn too
	task.defer(syncHeld)
end)
if player.Character then
	task.defer(syncHeld) -- the character came before this script ran: tell the server once (combos need it)
end
