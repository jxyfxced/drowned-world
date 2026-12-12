--!strict
-- Your weapon (A-AI 2026-12-09; docs/gear.md). Hotbar slot 4 "Fight" holds your best weapon (GearService picks it).
-- With it out: click (or V, or the mobile Hit button) swings it: a swing animation, a whoosh, and the same hit as V
-- (mimics, iguanas, boss weak spots; the server checks range and works out the damage).
-- V with another tool out still hits and the weapon pops into your hand for a moment.
-- Remotes.Gear "Hold" tells the server to show the weapon in your hand so the crew sees it too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local gearEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gear") :: RemoteEvent

local held = false
local showUntil = 0
local lastSwing = 0
local lastSwingAt = 0

local function setHeld(on: boolean)
	if on ~= held then
		held = on
		gearEvent:FireServer("Hold", on)
	end
end

local function wantHeld(): boolean
	return HudBus.GetState("Tool") == "Weapon" or os.clock() < showUntil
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

-- Combo tracks (Config.GEAR_COMBO_ANIMS) and the hit flinch, loaded once per character.
local comboTracks: { AnimationTrack } = {}
local flinchTrack: AnimationTrack? = nil
local comboStep = 0
local function loadExtra()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	if #comboTracks == 0 or (comboTracks[1] :: any).Parent == nil then
		table.clear(comboTracks)
		for _, id in Config.GEAR_COMBO_ANIMS do
			local anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. id
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and track then
				track.Priority = Enum.AnimationPriority.Action2
				track.Looped = false
				table.insert(comboTracks, track)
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

local function swing()
	local now = os.clock()
	if now - lastSwing < Config.GEAR_SWING_COOLDOWN then
		return
	end
	lastSwing = now
	if HudBus.GetState("Tool") ~= "Weapon" then
		showUntil = now + Config.GEAR_SHOW_AFTER_SWING
	end
	setHeld(true)
	-- 1 -> 2 -> 3 while you keep swinging; the third is a big smash.
	comboStep = if now - lastSwingAt <= Config.GEAR_COMBO_WINDOW then comboStep % 3 + 1 else 1
	lastSwingAt = now
	loadExtra()
	local track = comboTracks[comboStep] or loadTrack()
	if track then
		track:Play(0.05, 1, if comboStep == 3 then 1.3 else 1.6)
	end
	player:SetAttribute("Combo", comboStep)
	local weapon = player:GetAttribute("Weapon")
	local swingName = (if typeof(weapon) == "string" then SWING_BY_WEAPON[weapon] else nil) or "Swing"
	local def = (Config.AUDIO_SFX :: any)[swingName]
	local base = (def and def.Pitch) or 1
	FightSfx.Cue(swingName, nil, nil, base * (if comboStep == 3 then 0.82 else 1) * (0.97 + comboStep * 0.03))
	player:SetAttribute("LastSwing", now) -- for tests
	task.delay(Config.GEAR_SHOW_AFTER_SWING + 0.05, function()
		if not wantHeld() then
			setHeld(false)
		end
	end)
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
		setHeld(wantHeld())
	end
end)

player.CharacterAdded:Connect(function()
	swingTrack = nil
	held = false -- the server forgets on respawn too
	task.defer(function()
		if wantHeld() then
			setHeld(true)
		end
	end)
end)
