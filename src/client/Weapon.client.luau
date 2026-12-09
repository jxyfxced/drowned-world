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

local whoosh = Instance.new("Sound")
whoosh.SoundId = "rbxassetid://12222216" -- Roblox "swoosh"
whoosh.Volume = 0.5
whoosh.Parent = script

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
	local track = loadTrack()
	if track then
		track:Play(0.05, 1, 1.6) -- a snappy swing
	end
	whoosh.PlaybackSpeed = 0.9 + math.random() * 0.25
	whoosh:Play()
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
