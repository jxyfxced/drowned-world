--!strict
-- Body animations for what the player does (brother A 2026-12-09: "real animations for everything interactive").
-- Made with Studio's animation AI (generate_animation, R15) and published; ids in Config.ACTION_ANIMS. Played on the
-- local character's Animator, so everyone sees them (the character is the player's own). R6 avatars skip them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local ActionAnims = {}

local tracks: { [Animator]: { [string]: AnimationTrack } } = {}

-- The sound that goes with an action (Config.AUDIO_SFX), played with the animation.
local SOUND_OF: { [string]: string } = { Hammer = "Hammer" }

function ActionAnims.Play(name: string, speed: number?)
	if SOUND_OF[name] then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		require(script.Parent:WaitForChild("Audio")).Play(SOUND_OF[name], root and root.Position)
	end
	local id = (Config.ACTION_ANIMS :: { [string]: string })[name]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not id or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 or humanoid.Health <= 0 then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local mine = tracks[animator]
	if not mine then
		mine = {}
		tracks[animator] = mine
		animator.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				tracks[animator] = nil
			end
		end)
	end
	local track = mine[name]
	if not track then
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if not ok then
			return
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		mine[name] = track
	end
	local t = track :: AnimationTrack
	t:Play(0.1)
	t:AdjustSpeed(speed or 1)
end

-- Eating and drinking can happen from many places (fish log, campfire, purifier): play them when the bar goes up.
local last: { [string]: number } = {}
local function watch(attr: string, anim: string)
	last[attr] = (player:GetAttribute(attr) :: number?) or 0
	player:GetAttributeChangedSignal(attr):Connect(function()
		local now = (player:GetAttribute(attr) :: number?) or 0
		if now > last[attr] + 2 and player:GetAttribute("InCutscene") == nil then
			ActionAnims.Play(anim)
		end
		last[attr] = now
	end)
end
watch("Hunger", "Eat")
watch("Thirst", "Drink")

return ActionAnims
