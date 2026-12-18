--!strict
-- Shows cutscenes the server starts (CutsceneService): camera shots from Shared/Cutscenes.luau relative to the
-- anchor the server sends, letterbox bars, captions, and a Skip button. The client never decides to play one.
-- While playing: other HUD ScreenGuis are hidden and movement is off; both come back when it ends.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Cutscenes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cutscenes"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Cutscene") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "Cutscene"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- phones: letterbox bars reach the notch and rounded corners
gui.DisplayOrder = 50
gui.Enabled = false
gui.Parent = playerGui

local function bar(name: string, top: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0, if top then 1 else 0)
	f.Size = UDim2.fromScale(1, Config.CUTSCENE_BAR_HEIGHT)
	f.Position = UDim2.fromScale(0, if top then 0 else 1) -- off screen; slides in
	f.Parent = gui
	return f
end
local topBar = bar("TopBar", true)

-- Shot effects (Cutscenes Shot.Fx): "Past" = faded old-film colour, "Shake" = Past + camera shake,
-- "Alert" = red flashes like a phone emergency alert.
local CutsceneSets = require(script.Parent:WaitForChild("CutsceneSets"))
require(script.Parent:WaitForChild("CineOpening")) -- adds the opening film's "Flood" set to CutsceneSets
do -- the bosses' origin scenes (a/boss-origins): a broken module must never stop the other cutscenes
	local ok, err = pcall(require, script.Parent:WaitForChild("CineOrigins"))
	if not ok then
		warn("[Cutscene] CineOrigins:", err)
	end
end
local CineSound = require(script.Parent:WaitForChild("CineSound")) -- recorded voice lines (Config.CINEMA.Voice)
local setFolder: Folder? = nil
local function clearSet()
	if setFolder then
		setFolder:Destroy()
		setFolder = nil
	end
end
-- "Night": a dark blue grade (the Lure shot of the opening).
local nightGrade = Instance.new("ColorCorrectionEffect")
nightGrade.Name = "CutsceneNight"
nightGrade.Enabled = false
nightGrade.Brightness = -0.28
nightGrade.Contrast = 0.15
nightGrade.Saturation = -0.25
nightGrade.TintColor = Color3.fromRGB(130, 150, 220)
nightGrade.Parent = game:GetService("Lighting")
local fxGrade = Instance.new("ColorCorrectionEffect")
fxGrade.Name = "CutscenePast"
fxGrade.Enabled = false
-- Brother A: "fix the filter" (the old faded film look was grey and muddy). The past is now warm, sunny and a
-- touch golden, like a happy memory; still bright and colourful (art-style.md).
fxGrade.Brightness = 0.03
fxGrade.Saturation = 0.08
fxGrade.Contrast = 0.08
fxGrade.TintColor = Color3.fromRGB(255, 242, 222)
fxGrade.Parent = game:GetService("Lighting")
local flash = Instance.new("Frame")
flash.Name = "Flash"
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(230, 30, 40)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 0
flash.Parent = gui
-- Silky dip-to-black transition overlay between separate cutscene beats (~0.28s)
local cutFade = Instance.new("Frame")
cutFade.Name = "CutFade"
cutFade.Size = UDim2.fromScale(1, 1)
cutFade.BackgroundColor3 = Color3.new(0, 0, 0)
cutFade.BackgroundTransparency = 1
cutFade.BorderSizePixel = 0
cutFade.ZIndex = 2
cutFade.Parent = gui
local function dipToBlack(hold: number?)
	cutFade.BackgroundTransparency = 0
	TweenService:Create(cutFade, TweenInfo.new(hold or 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end
-- Sound: music under the whole cutscene, one-shot effects per shot (Config.CUTSCENE_SFX).
local SoundService = game:GetService("SoundService")
local Audio = require(script.Parent:WaitForChild("Audio"))
-- Captions are spoken (Voice.luau): the speaker line picks the voice (Juno = radio, a dated line = the narrator).
local Voice = require(script.Parent:WaitForChild("Voice"))
local function spoken(caption: string?): boolean
	return caption ~= nil and caption ~= Config.GAME_TITLE and not string.match(caption, "^ACT %u+$")
end
local music = Instance.new("Sound")
music.Name = "CutsceneMusic"
music.SoundGroup = Audio.Group("Story")
music.Looped = true
music.Volume = 0
music.Parent = SoundService
local function sfx(name: string)
	local def = Config.CUTSCENE_SFX[name]
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.SoundGroup = Audio.Group("Story")
	s.Parent = SoundService
	s:Play()
	task.delay(def.Seconds, function()
		TweenService:Create(s, TweenInfo.new(0.6), { Volume = 0 }):Play()
		task.delay(0.7, function()
			s:Destroy()
		end)
	end)
end

local function setFx(fx: string?)
	fxGrade.Enabled = fx == "Past" or fx == "Shake"
	nightGrade.Enabled = fx == "Night"
	if fx == "Alert" then
		flash.BackgroundColor3 = Color3.fromRGB(230, 30, 40)
	elseif fx ~= nil then
		flash.BackgroundColor3 = Color3.new(1, 1, 1) -- a quick white cut into the past
	end
	if fx ~= nil then
		flash.BackgroundTransparency = 0.35
		TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	end
end
local bottomBar = bar("BottomBar", false)

local speakerLabel = Instance.new("TextLabel")
speakerLabel.Name = "Speaker"
speakerLabel.BackgroundTransparency = 1
speakerLabel.AnchorPoint = Vector2.new(0.5, 0)
speakerLabel.Position = UDim2.fromScale(0.5, 0.08)
speakerLabel.Size = UDim2.fromScale(0.8, 0.22)
speakerLabel.Font = Enum.Font.GothamBold
speakerLabel.TextScaled = true
speakerLabel.TextColor3 = Color3.fromRGB(255, 205, 120)
speakerLabel.TextTransparency = 1
speakerLabel.Parent = bottomBar

local captionLabel = Instance.new("TextLabel")
captionLabel.Name = "Caption"
captionLabel.BackgroundTransparency = 1
captionLabel.AnchorPoint = Vector2.new(0.5, 0)
captionLabel.Position = UDim2.fromScale(0.5, 0.32)
captionLabel.Size = UDim2.fromScale(0.86, 0.42)
captionLabel.Font = Enum.Font.Gotham
captionLabel.TextScaled = true
captionLabel.TextWrapped = true
captionLabel.TextColor3 = Color3.fromRGB(240, 245, 250)
captionLabel.TextTransparency = 1
captionLabel.Parent = bottomBar

local skipButton = Instance.new("TextButton")
skipButton.Name = "Skip"
skipButton.AnchorPoint = Vector2.new(1, 0.5)
skipButton.Position = UDim2.new(1, -16, 0.5, 0)
skipButton.Size = UDim2.new(0, 110, 0.55, 0)
skipButton.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
skipButton.BackgroundTransparency = 0.2
skipButton.TextColor3 = Color3.fromRGB(235, 245, 255)
skipButton.Font = Enum.Font.GothamBold
skipButton.TextScaled = true
skipButton.Text = "Skip ▶"
skipButton.Visible = false
skipButton.Parent = topBar
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = skipButton
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 6)
pad.PaddingBottom = UDim.new(0, 6)
pad.Parent = skipButton

local currentToken: number? = nil
local hiddenGuis: { ScreenGui } = {}

local function fade(label: TextLabel, to: number)
	TweenService:Create(label, TweenInfo.new(Config.CUTSCENE_FADE_TIME), { TextTransparency = to }):Play()
end

-- Movement on/off. The engine puts PlayerModule into PlayerScripts a moment after join, so the intro cutscene can
-- start before it exists: load it once in the background (with a timeout, no "Infinite yield" warning) and apply
-- the latest wanted state when it arrives. play() never waits on it.
local playerControls: any = nil
local wantControls = true

local function applyControls()
	if playerControls == nil then
		return
	end
	local ok, err = pcall(function()
		if wantControls then
			playerControls:Enable()
		else
			playerControls:Disable()
		end
	end)
	if not ok then
		warn("[Cutscene] controls:", err)
	end
end

task.spawn(function()
	local scripts = player:WaitForChild("PlayerScripts", 15)
	local module = scripts and scripts:WaitForChild("PlayerModule", 15)
	if not module then
		return -- zero warning spam if PlayerModule loads differently
	end
	local ok, result = pcall(function()
		local pm = require(module :: any) :: any
		return if pm and typeof(pm.GetControls) == "function" then pm:GetControls() else nil
	end)
	if ok and result then
		playerControls = result
		applyControls()
	end
end)

local function controls(on: boolean)
	wantControls = on
	applyControls()
end

local function hidePass()
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g:GetAttribute("KeepInCutscene") ~= true then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
end

local function hideHud()
	hiddenGuis = {}
	hidePass()
end

local function showHud()
	for _, g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	hiddenGuis = {}
end

-- Ends the cutscene on this screen (server said Stop, or we skipped).
local currentId: string? = nil

local function finish(token: number)
	if currentToken ~= token then
		return
	end
	currentToken = nil
	Voice.Stop()
	CineSound.StopLine()
	clearSet()
	ProximityPromptService.Enabled = true
	cutFade.BackgroundTransparency = 1
	player:SetAttribute("InCutscene", nil) -- Look / PlaceMarkers read it
	if currentId == "Intro" and player:GetAttribute("InLobby") ~= true then -- not after "Watch the film" on the Dock
		player:SetAttribute("IntroDone", os.clock()) -- the goals card (IntroGoals.client)
	end
	currentId = nil
	RunService:UnbindFromRenderStep("DrownedCutscene")
	skipButton.Visible = false
	setFx(nil)
	flash.BackgroundTransparency = 1
	player:SetAttribute("CutsceneFocus", nil)
	TweenService:Create(music, TweenInfo.new(1.2), { Volume = 0 }):Play()
	task.delay(1.3, function()
		if currentToken == nil then
			music:Stop()
		end
	end)
	fade(captionLabel, 1)
	fade(speakerLabel, 1)
	local info = TweenInfo.new(Config.CUTSCENE_FADE_TIME)
	TweenService:Create(topBar, info, { Position = UDim2.fromScale(0, 0) }):Play()
	local t = TweenService:Create(bottomBar, info, { Position = UDim2.fromScale(0, 1) })
	t:Play()
	local camera = workspace.CurrentCamera
	-- A smooth glide back to your own camera (brother A 2026-12-10: "make zoom out in cutscene better"): the game camera
	-- takes over, and for a moment each frame is blended from the last shot towards it, the lens easing back to 70.
	local fromCf, fromFov = camera.CFrame, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	local glideStart = os.clock()
	RunService:UnbindFromRenderStep("DrownedCutsceneOut")
	RunService:BindToRenderStep("DrownedCutsceneOut", Enum.RenderPriority.Camera.Value + 2, function()
		local a = math.clamp((os.clock() - glideStart) / Config.CUTSCENE_RETURN_SECONDS, 0, 1)
		a = 0.5 - 0.5 * math.cos(a * math.pi)
		if currentToken ~= nil or a >= 1 then
			RunService:UnbindFromRenderStep("DrownedCutsceneOut")
			if currentToken == nil then
				camera.FieldOfView = 70
			end
			return
		end
		camera.CFrame = fromCf:Lerp(camera.CFrame, a)
		camera.FieldOfView = fromFov + (70 - fromFov) * a -- the game's normal lens (shots change it)
	end)
	controls(true)
	showHud()
	t.Completed:Once(function()
		if currentToken == nil then
			gui.Enabled = false
		end
	end)
end

-- Smooth cinematic camera curves while preserving exact shot durations for voice/caption sync.
local function easeAlpha(raw: number, ease: string?): number
	if ease == "Continuous" then
		return raw
	elseif ease == "Out" then
		local inv = 1 - raw
		return 1 - inv * inv * inv -- smooth cubic ease-out for dramatic reveals & settle frames
	elseif ease == "Quad" then
		if raw < 0.5 then
			return 2 * raw * raw
		end
		local u = -2 * raw + 2
		return 1 - (u * u) * 0.5
	end
	return 0.5 - 0.5 * math.cos(raw * math.pi) -- default Sine ease-in-out on glides
end

-- Dip-to-black is reserved strictly for true scene/location/time changes (never mid-conversation on the same scene).
local function shouldDip(prev: Cutscenes.Shot, curr: Cutscenes.Shot): boolean
	if curr.Transition == "Dip" then
		return true
	elseif curr.Transition == "Cut" or curr.Transition == "Glide" then
		return false
	end
	if curr.Set ~= nil and not curr.SetKeep then
		return true -- entering a new set / location / title card
	end
	if prev.Set ~= nil and curr.Set == nil and not curr.SetKeep then
		return true -- leaving a set (e.g. origin flashback) back into the live world
	end
	if (curr.Fx == "Past" or prev.Fx == "Past") and curr.Fx ~= prev.Fx then
		return true -- time/era shift
	end
	if (curr.Fx == "Night" or prev.Fx == "Night") and curr.Fx ~= prev.Fx then
		return true -- day/night shift
	end
	return false
end

local function play(id: string, anchor: CFrame, token: number)
	local def = Cutscenes.Defs[id]
	if not def or #def.Shots == 0 then
		return
	end
	if currentToken then
		RunService:UnbindFromRenderStep("DrownedCutscene")
	else
		hideHud()
		controls(false)
	end
	currentToken = token
	-- HUD that switches on after the start (the opening begins as you leave the Dock, when the run's HUD comes on)
	-- is put away too (playtest 2026-12-13: goal counters and the dodge button showed over the film)
	task.spawn(function()
		while currentToken == token do
			hidePass()
			task.wait(0.2)
		end
	end)
	currentId = id
	ProximityPromptService.Enabled = false -- hide all world E prompts during cutscenes
	player:SetAttribute("InCutscene", true) -- Look thickens the far haze; PlaceMarkers hide
	gui.Enabled = true
	skipButton.Visible = false
	local info = TweenInfo.new(Config.CUTSCENE_FADE_TIME)
	TweenService:Create(topBar, info, { Position = UDim2.fromScale(0, Config.CUTSCENE_BAR_HEIGHT) }):Play()
	TweenService:Create(bottomBar, info, { Position = UDim2.fromScale(0, 1 - Config.CUTSCENE_BAR_HEIGHT) }):Play()
	skipButton.Text = if id == "Intro" and player:GetAttribute("FilmFirst") == true then "Hold to skip ▶" else "Skip ▶"
	task.delay(Config.CUTSCENE_SKIP_DELAY, function()
		if currentToken == token then
			skipButton.Visible = true
		end
	end)
	-- Safety net: the server sends "Stop" when the time is up. If that message never comes, end it here a moment
	-- later, so the camera, the controls and the HUD always come back. finish() does nothing if it already ended.
	task.delay(Cutscenes.Length(id) + Config.CUTSCENE_END_GRACE + 2, finish, token)

	local camera = workspace.CurrentCamera
	local entryCf, entryFov = camera.CFrame, camera.FieldOfView
	local ENTRY_BLEND = 0.65 -- smooth glide from live gameplay camera into cutscene (zero hard cut)
	camera.CameraType = Enum.CameraType.Scriptable
	local track = def.Music or Config.CUTSCENE_MUSIC
	if music.SoundId ~= track or not music.IsPlaying then
		music.SoundId = track
		music.TimePosition = 0
		music.Volume = 0
		music:Play()
	end
	TweenService:Create(music, TweenInfo.new(1.5), { Volume = Config.CUTSCENE_MUSIC_VOLUME }):Play()
	-- Only play recorded ElevenLabs human voices (Config.CINEMA.Voice) — zero robotic TTS prefetch/playback
	local started = os.clock()
	local shown = 0
	local shotBlendStart = -10
	local shotBlendFromCf = entryCf
	local shotBlendFromFov = entryFov
	local SHOT_BLEND = 0.28 -- smooth continuous glide between shots that explicitly continue one camera path
	RunService:BindToRenderStep("DrownedCutscene", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - started
		local index = #def.Shots
		local into = def.Shots[index].Duration
		for i, s in def.Shots do
			if t < s.Duration then
				index, into = i, t
				break
			end
			t -= s.Duration
		end
		local s = def.Shots[index]
		local prevCamCf, prevCamFov = camera.CFrame, camera.FieldOfView
		local shotChanged = index ~= shown
		if shotChanged and shown > 0 then
			local prevShot = def.Shots[shown]
			if shouldDip(prevShot, s) then
				-- Dip-to-black strictly on true scene / location / time changes
				shotBlendStart = -10
				dipToBlack(0.28)
			elseif s.Transition == "Glide" then
				-- Continuous glide blend from the previous frame's actual camera CFrame
				shotBlendStart = os.clock()
				shotBlendFromCf = prevCamCf
				shotBlendFromFov = prevCamFov
			else
				-- Crisp motivated angle cut within the same scene/beat (no dip-to-black, no whip-pan lerp)
				shotBlendStart = -10
			end
		end
		-- A film set that runs its own camera (CineOpening: first-person views, handheld, focus pulls): use its frame.
		-- a set that drives its own camera: for the whole scene (SetCam), or for a beat (attribute "CineCamOn", e.g. the
		-- first-person landing on the raft)
		local setCam = if setFolder and (s.SetCam or setFolder:GetAttribute("CineCamOn") == true) then setFolder:FindFirstChild("CineCam") :: CFrameValue? else nil
		if setCam then
			camera.CFrame = setCam.Value
			local setFov = (setFolder :: Folder):FindFirstChild("CineFov") :: NumberValue?
			camera.FieldOfView = if setFov then setFov.Value else (s.Fov or Config.CUTSCENE_FOV)
			captionLabel.MaxVisibleGraphemes = math.floor(math.max(into - (s.SayAt or 0), 0) * Config.CUTSCENE_TYPE_SPEED)
		end
		local rawAlpha = math.clamp(into / s.Duration, 0, 1)
		local alpha = easeAlpha(rawAlpha, s.Ease)
		local cf = anchor * s.From:Lerp(s.To, alpha)
		-- Subtle organic handheld/breathing micro-sway only where appropriate (locked off on Black cards or Sway == 0).
		local sway = if s.Sway ~= nil then s.Sway elseif s.Set == "Black" then 0 else 0.65
		if sway > 0 then
			local now0 = os.clock()
			cf *= CFrame.Angles(
				math.noise(now0 * 0.35, 7) * 0.009 * sway,
				math.noise(now0 * 0.35, 8) * 0.009 * sway,
				math.noise(now0 * 0.3, 9) * 0.0045 * sway
			)
		end
		-- Lens: smooth eased FOV curve per shot (explicit FovTo when set, gentle 2.5° push-in otherwise).
		local fov = s.Fov or Config.CUTSCENE_FOV
		local fovTo = if s.FovTo ~= nil then s.FovTo elseif s.Set == "Black" then fov else (fov - 2.5)
		local targetFov = fov + (fovTo - fov) * alpha
		if not setCam then
			camera.FieldOfView = targetFov
			-- Captions type in, letter by letter (from when the line is said).
			captionLabel.MaxVisibleGraphemes = math.floor(math.max(into - (s.SayAt or 0), 0) * Config.CUTSCENE_TYPE_SPEED)
		end
		if s.Fx == "Shake" then
			local k = 0.6 * (1 - alpha * 0.5)
			local now = os.clock()
			cf *= CFrame.Angles(math.noise(now * 9, 1) * 0.04 * k, math.noise(now * 9, 2) * 0.04 * k, 0)
				+ Vector3.new(math.noise(now * 11, 3), math.noise(now * 11, 4), 0) * k
		elseif s.Fx == "Alert" and (into % 1) < 0.08 then
			flash.BackgroundTransparency = 0.82 -- a light red pulse every second (strong red made the picture muddy)
			TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end
		if not setCam then
			local elapsed = os.clock() - started
			if elapsed < ENTRY_BLEND and s.Set ~= "Black" then
				local b = math.clamp(elapsed / ENTRY_BLEND, 0, 1)
				b = 0.5 - 0.5 * math.cos(b * math.pi)
				camera.CFrame = entryCf:Lerp(cf, b)
				camera.FieldOfView = entryFov + (targetFov - entryFov) * b
			elseif os.clock() - shotBlendStart < SHOT_BLEND then
				local b = math.clamp((os.clock() - shotBlendStart) / SHOT_BLEND, 0, 1)
				b = 0.5 - 0.5 * math.cos(b * math.pi)
				camera.CFrame = shotBlendFromCf:Lerp(cf, b)
				camera.FieldOfView = shotBlendFromFov + (targetFov - shotBlendFromFov) * b
			else
				camera.CFrame = cf
			end
		end
		if s.Focus and not setCam then -- movie lens: sharp on what the shot looks at, soft in front and behind (Look.client)
			player:SetAttribute("CutsceneFocus", (cf.Position - anchor * s.Focus).Magnitude)
		end
		if shotChanged then
			if s.Fx == "Shake" or s.Fx == "Alert" then
				sfx(s.Fx)
			elseif shown > 0 and not def.Quiet then
				sfx("Cut")
			end
			local who = string.lower(s.Speaker or "")
			-- (a recorded take brings its own click in and out: no burst over her words)
			local recorded = (s.Line ~= nil and CineSound.Take(s.Line) ~= nil) or CineSound.LinePlaying()
			if (string.find(who, "radio", 1, true) or string.find(who, "news", 1, true)) and not recorded then
				sfx("Radio")
			end
			shown = index
			setFx(s.Fx)
			-- The scene's props and actors (CutsceneSets): built on its first shot, kept over the shots that continue
			-- it (SetKeep), gone when the next scene starts.
			if not s.SetKeep then
				clearSet()
			end
			if s.Set and not s.SetKeep then
				local f = Instance.new("Folder")
				f.Name = "CutsceneSet"
				f.Parent = workspace
				setFolder = f
				local at = anchor * (s.At or s.Focus or Vector3.zero)
				local stage = if s.Stage then anchor * s.Stage else nil
				task.spawn(CutsceneSets.Build, s.Set, f, anchor, at, s.SetSeconds or s.Duration, stage, s.Marks)
			end
			-- Crew wording when you have crewmates (crewed on the Dock or at sea): same story, said to a crew.
			local caption = s.Caption
			if s.CaptionCrew then
				local mine, mates = player:GetAttribute("CrewId"), 0
				for _, p in Players:GetPlayers() do
					if mine ~= nil and p ~= player and p:GetAttribute("CrewId") == mine then
						mates += 1
					end
				end
				if mates > 0 then
					caption = s.CaptionCrew
				end
			end
			captionLabel.Text = if caption then Voice.Fill(caption) else ""
			speakerLabel.Text = s.Speaker or ""
			local function showLine()
				if currentToken ~= token then
					return
				end
				if caption and spoken(caption) and not s.Silent then
					-- someone standing in the shot speaks from where they stand (the set names them "Who_<Speaker>")
					local whoValue = setFolder and setFolder:FindFirstChild("Who_" .. (s.Speaker or "")) :: ObjectValue?
					local head = whoValue and whoValue.Value :: BasePart?
					if head and (head.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > 45 then
						head = nil -- too far to hear in 3D (a long-lens shot): heard as if close
					end
					-- Play recorded ElevenLabs human voice take (Config.CINEMA.Voice) when available; never robotic TTS
					local onRadio = string.find(string.lower(s.Speaker or ""), "radio", 1, true) ~= nil
					if s.Line then
						CineSound.Line(s.Line, head, onRadio)
					end
				end
				fade(captionLabel, if s.Caption then 0 else 1)
				fade(speakerLabel, if s.Speaker then 0 else 1)
			end
			if (s.SayAt or 0) > 0 then -- the line comes when the actor says it, not on the cut
				fade(captionLabel, 1)
				fade(speakerLabel, 1)
				task.delay(s.SayAt, function()
					if shown == index then
						showLine()
					end
				end)
			else
				showLine()
			end
		end
	end)
end

-- The first time you see the whole film, Skip must be held (Config.CUTSCENE_SKIP_HOLD): a fill grows across the
-- button; let go early and nothing happens. Every other cutscene skips on a tap.
local holdFill = Instance.new("Frame")
holdFill.Name = "HoldFill"
holdFill.BackgroundColor3 = Color3.fromRGB(120, 210, 255)
holdFill.BackgroundTransparency = 0.55
holdFill.BorderSizePixel = 0
holdFill.Size = UDim2.fromScale(0, 1)
holdFill.ZIndex = 0
holdFill.Parent = skipButton
local holdCorner = Instance.new("UICorner")
holdCorner.CornerRadius = UDim.new(0.3, 0)
holdCorner.Parent = holdFill

local function needsHold(): boolean
	return currentId == "Intro" and player:GetAttribute("FilmFirst") == true
end

local function skipNow()
	local token = currentToken
	if token then
		Voice.Stop()
		CineSound.StopLine()
		remote:FireServer("Skip", token)
		finish(token)
	end
end

local holding = 0
skipButton.InputBegan:Connect(function(input: InputObject)
	if not needsHold() then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	holding += 1
	local mine = holding
	local start = os.clock()
	while holding == mine and currentToken do
		local a = math.clamp((os.clock() - start) / Config.CUTSCENE_SKIP_HOLD, 0, 1)
		holdFill.Size = UDim2.fromScale(a, 1)
		if a >= 1 then
			holding += 1
			holdFill.Size = UDim2.fromScale(0, 1)
			skipNow()
			return
		end
		RunService.RenderStepped:Wait()
	end
end)
skipButton.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		holding += 1
		holdFill.Size = UDim2.fromScale(0, 1)
	end
end)

skipButton.Activated:Connect(function()
	if not needsHold() then
		skipNow()
	end
end)

-- Controller B (and Backspace on a keyboard) skips too, held like the button when the film needs a hold.
local UserInputService = game:GetService("UserInputService")
local SKIP_KEYS = { [Enum.KeyCode.ButtonB] = true, [Enum.KeyCode.Backspace] = true }
UserInputService.InputBegan:Connect(function(input: InputObject)
	if not (currentToken and skipButton.Visible and SKIP_KEYS[input.KeyCode]) then
		return
	end
	if not needsHold() then
		skipNow()
		return
	end
	holding += 1
	local mine = holding
	local start = os.clock()
	while holding == mine and currentToken do
		local a = math.clamp((os.clock() - start) / Config.CUTSCENE_SKIP_HOLD, 0, 1)
		holdFill.Size = UDim2.fromScale(a, 1)
		if a >= 1 then
			holding += 1
			holdFill.Size = UDim2.fromScale(0, 1)
			skipNow()
			return
		end
		RunService.RenderStepped:Wait()
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if SKIP_KEYS[input.KeyCode] then
		holding += 1
		holdFill.Size = UDim2.fromScale(0, 1)
	end
end)

remote.OnClientEvent:Connect(function(action: string, a: any, b: any, c: any, d: any)
	if action == "Play" and typeof(a) == "string" and typeof(b) == "CFrame" and typeof(c) == "number" then
		-- a crew's cutscene: wait for the shared start moment so every screen shows the same shot (CutsceneService)
		local wait = if typeof(d) == "number" then d - workspace:GetServerTimeNow() else 0
		if wait > 0 then
			task.wait(math.min(wait, Config.CUTSCENE_SYNC_DELAY))
		end
		play(a, b, c)
	elseif action == "Stop" and typeof(a) == "number" then
		finish(a)
	end
end)
