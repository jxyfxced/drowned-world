--!strict
-- Bosses talk (A-AI 2026-12-09; lines src/shared/BossVoices.luau, sent by BossVoiceService).
-- Remotes.BossVoice (bossKey, line, at: BasePart): a short reaction noise, then the line spoken with Roblox
-- text-to-speech in that boss's voice (quieter the further away you are), and a caption "Big Sal: ..." above the hotbar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local BossVoices = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossVoices"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BossVoice") :: RemoteEvent

-- One speaker for all boss lines (2D: the volume follows distance by hand, so no listener setup is needed).
local output = Instance.new("AudioDeviceOutput")
output.Name = "BossVoiceOut"
output.Parent = SoundService
local tts = Instance.new("AudioTextToSpeech")
tts.Name = "BossVoiceTTS"
tts.AutoLocalize = true
tts.Parent = SoundService
local wire = Instance.new("Wire")
wire.SourceInstance = tts
wire.TargetInstance = output
wire.Parent = tts

-- Caption ------------------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "BossVoice"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local caption = Instance.new("TextLabel")
caption.Name = "Caption"
caption.AnchorPoint = Vector2.new(0.5, 1)
caption.Position = UDim2.new(0.5, 0, 1, -200) -- above the survival bars and boss hints (hint ends at -190)
caption.Size = UDim2.new(0.8, 0, 0, 34)
caption.BackgroundTransparency = 1
caption.Font = Enum.Font.FredokaOne
caption.TextSize = 28
caption.TextColor3 = Color3.fromRGB(255, 240, 200)
caption.TextStrokeColor3 = Color3.fromRGB(20, 20, 30)
caption.TextStrokeTransparency = 0.2
caption.RichText = true
caption.TextTransparency = 1
caption.TextStrokeTransparency = 1
caption.Parent = gui

local shown = 0
local function showCaption(name: string, line: string)
	shown += 1
	local mine = shown
	caption.Text = `<font color="#FF8A5C">{name}:</font> {line}`
	caption.TextTransparency = 0
	caption.TextStrokeTransparency = 0.2
	caption.Size = UDim2.new(0.8, 0, 0, 26)
	TweenService:Create(caption, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Size = UDim2.new(0.8, 0, 0, 34) }):Play()
	task.delay(BossVoices.CaptionSeconds, function()
		if shown == mine then
			TweenService:Create(caption, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Voice ---------------------------------------------------------------------------------------------------------------
local function volumeAt(at: BasePart): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return 1
	end
	local d = (root.Position - at.Position).Magnitude
	return math.clamp(1.6 - d / BossVoices.Hear * 1.4, 0.25, 1.6)
end

local function speak(bossKey: string, line: string, at: BasePart)
	local boss = BossVoices.Bosses[bossKey]
	if not boss then
		return
	end
	showCaption(boss.Name, line)
	player:SetAttribute("LastBossLine", line) -- for tests
	local vol = volumeAt(at)
	if boss.Grunt ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = boss.Grunt
		s.Volume = 0.6 * vol
		s.SoundGroup = (require(script.Parent:WaitForChild("Audio")) :: any).Group("Voice")
		s.Parent = SoundService
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		task.delay(4, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
	task.spawn(function()
		if tts.IsPlaying then
			tts:Pause()
		end
		tts.Text = line
		tts.VoiceId = boss.VoiceId
		tts.Pitch = boss.Pitch
		tts.Speed = boss.Speed
		tts.Volume = vol
		tts.TimePosition = 0
		local ok, status = pcall(function()
			return tts:LoadAsync()
		end)
		if ok and status == Enum.AssetFetchStatus.Success then
			tts:Play()
		else
			warn("[BossVoice] text-to-speech didn't load:", status)
		end
	end)
end

remote.OnClientEvent:Connect(function(bossKey: any, line: any, at: any)
	if typeof(bossKey) ~= "string" or typeof(line) ~= "string" or typeof(at) ~= "Instance" or not at:IsA("BasePart") then
		return
	end
	speak(bossKey, line, at)
end)
