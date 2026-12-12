--!strict
-- First / Third person (brother A queue 2026-12-11: "a first/third-person setting"). The ⚙️ Settings panel's 🎥 Camera
-- button (LobbyExtras.client) flips the saved player attribute "SetFirstPerson" (ProgressService keeps it per player).
--   Third person (default): CameraMode Classic, the camera never zooms closer than CAMERA_VIEW.ThirdMinZoom.
--   First person: CameraMode LockFirstPerson. Open menus free the mouse (UiTheme.Skin's close button is Modal).
-- It never fights the scripted cameras: while a cutscene runs (player attribute "InCutscene"), the camera is not the
-- game camera (binoculars, the pot, the wake-up: CameraType not Custom) or you are down (you watch yourself and the
-- revive ring), it drops back to Classic and leaves the zoom alone; when they hand the camera back it applies again.
-- Display only: nothing here talks to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local V = Config.CAMERA_VIEW

local function busy(cam: Camera): boolean
	return cam.CameraType ~= Enum.CameraType.Custom or player:GetAttribute("InCutscene") ~= nil
		or player:GetAttribute("Downed") ~= nil
end

local function apply()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local first = player:GetAttribute("SetFirstPerson") == true
	if busy(cam) then
		if player.CameraMode ~= Enum.CameraMode.Classic then
			player.CameraMode = Enum.CameraMode.Classic
		end
		-- down on the deck (the game camera, not a scripted one): look at yourself from outside
		if cam.CameraType == Enum.CameraType.Custom and player:GetAttribute("InCutscene") == nil
			and player.CameraMinZoomDistance < V.ThirdMinZoom then
			player.CameraMinZoomDistance = V.ThirdMinZoom
		end
		return
	end
	if first then
		if player.CameraMinZoomDistance ~= V.FirstMinZoom then
			player.CameraMinZoomDistance = V.FirstMinZoom
		end
		if player.CameraMode ~= Enum.CameraMode.LockFirstPerson then
			player.CameraMode = Enum.CameraMode.LockFirstPerson
		end
	else
		if player.CameraMode ~= Enum.CameraMode.Classic then
			player.CameraMode = Enum.CameraMode.Classic
		end
		-- (raising the minimum also pushes the camera out of your head when you switch back)
		if player.CameraMinZoomDistance < V.ThirdMinZoom then
			player.CameraMinZoomDistance = V.ThirdMinZoom
		end
	end
end

local camConn: RBXScriptConnection? = nil
local function watchCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	local cam = workspace.CurrentCamera
	if cam then
		camConn = cam:GetPropertyChangedSignal("CameraType"):Connect(apply)
	end
	apply()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
for _, name in { "SetFirstPerson", "InCutscene", "Downed" } do
	player:GetAttributeChangedSignal(name):Connect(apply)
end
-- WakeBlink briefly raises the minimum zoom and puts its old value back: apply again so first person stays close.
player:GetPropertyChangedSignal("CameraMinZoomDistance"):Connect(apply)
player.CharacterAdded:Connect(function()
	task.defer(apply)
end)
watchCamera()

-- First person shows your body (brother A 2026-12-12: "being able to see what's in your hand as you're moving, like
-- still being able to see your body"): Roblox hides the whole character up close; every frame (after the camera) we
-- show arms, legs, torso and what you hold again, and hide only the head and what sits on it (hat, hair, face) so it
-- never blocks the view. Third person is left alone.
local RunService = game:GetService("RunService")

local function onHead(part: BasePart): boolean
	if part.Name == "Head" then
		return true
	end
	local acc = part.Parent
	if acc and acc:IsA("Accessory") then
		local weld = part:FindFirstChild("AccessoryWeld")
		if weld and weld:IsA("Weld") then
			local other = if weld.Part0 == part then weld.Part1 else weld.Part0
			return other ~= nil and other.Name == "Head"
		end
		return true -- not attached yet: keep it hidden
	end
	return false
end

RunService:BindToRenderStep("FirstPersonBody", Enum.RenderPriority.Camera.Value + 2, function()
	local character = player.Character
	local cam = workspace.CurrentCamera
	if not character or not cam or player.CameraMode ~= Enum.CameraMode.LockFirstPerson then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or (cam.CFrame.Position - head.Position).Magnitude > 2 then
		return -- not actually in your head (zoomed out or a scripted camera)
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.LocalTransparencyModifier = if onHead(d) then 1 else 0
		end
	end
end)
