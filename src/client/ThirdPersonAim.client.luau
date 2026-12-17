--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local player = Players.LocalPlayer

local BASE_FOV, ADS_FOV = 84, 52
local ADS_OFFSET = Vector3.new(-1.15, 0.45, -2.5)
local touchAim, l2Held = false, false
local adsActive = false
local autoRotateManaged = false
local managedHum: Humanoid? = nil

local function restoreAutoRotate(hum: Humanoid?)
	if autoRotateManaged then
		local target = hum or managedHum
		if target and target.Parent then
			target.AutoRotate = true
		end
		autoRotateManaged = false
		managedHum = nil
	end
end

player.CharacterAdded:Connect(function(char)
	restoreAutoRotate(nil)
	player:SetAttribute("CombatFaceUntil", nil)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			restoreAutoRotate(hum)
			player:SetAttribute("CombatFaceUntil", nil)
		end)
	end
end)

local playerGui = player:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "ThirdPersonAimGui", false, true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local cross = Instance.new("Frame")
cross.Size, cross.Position, cross.AnchorPoint = UDim2.fromOffset(30, 30), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5)
cross.BackgroundTransparency, cross.Visible, cross.Parent = 1, false, gui
for _, t in { { 8, 2, 0, 14 }, { 8, 2, 22, 14 }, { 2, 8, 14, 0 }, { 2, 8, 14, 22 } } do
	local f = Instance.new("Frame")
	f.Size, f.Position = UDim2.fromOffset(t[1], t[2]), UDim2.fromOffset(t[3], t[4])
	f.BackgroundColor3, f.BorderSizePixel, f.Parent = Color3.new(1, 1, 1), 0, cross
	local st = Instance.new("UIStroke")
	st.Thickness, st.Color, st.Parent = 1, Color3.new(0, 0, 0), f
end

local btn = Instance.new("TextButton")
btn.Size, btn.Position, btn.AnchorPoint = UDim2.fromOffset(72, 72), UDim2.new(1, -110, 1, -170), Vector2.new(0.5, 0.5)
btn.BackgroundColor3, btn.BackgroundTransparency, btn.Text = Color3.fromRGB(20, 26, 36), 0.35, "AIM"
btn.TextColor3, btn.Font, btn.TextSize, btn.Visible, btn.Parent = Color3.new(1, 1, 1), Enum.Font.GothamBold, 18, false, gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)
btn.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
		touchAim = true
	end
end)
btn.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
		touchAim = false
	end
end)

UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonL2 then l2Held = true end end)
UIS.InputEnded:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonL2 then l2Held = false end end)
UIS.InputChanged:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonL2 then l2Held = i.Position.Z > 0.25 end end)
UIS.WindowFocusReleased:Connect(function() touchAim, l2Held = false, false end)

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cam or not hum or not hrp then
		restoreAutoRotate(hum)
		return
	end

	local inWater = hum:GetState() == Enum.HumanoidStateType.Swimming
		or HudBus.GetState("Swimming") == true
		or HudBus.GetState("SwimDeep") == true
		or HudBus.GetState("SwimKick") == true
		or HudBus.GetState("ClimbOut") == true
		or player:GetAttribute("Underwater") == true

	local heldTool = c:FindFirstChild("HeldTool")
	local gun = (heldTool ~= nil and (heldTool:GetAttribute("Tool") == "Gun" or heldTool:GetAttribute("Gun") ~= nil))
		or c:FindFirstChildOfClass("Tool") ~= nil
	local rifleScope = playerGui:FindFirstChild("RifleScope")
	local scoped = rifleScope ~= nil and rifleScope:IsA("ScreenGui") and rifleScope.Enabled
	local blocked = scoped or inWater or player:GetAttribute("LensUp") ~= nil or player:GetAttribute("InCutscene") ~= nil
	local fp = (cam.CFrame.Position - cam.Focus.Position).Magnitude < 2
	btn.Visible = UIS.TouchEnabled and gun and not fp and not blocked
	if not btn.Visible then touchAim = false end

	local held = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UIS:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)
		or l2Held or touchAim
	local ads = gun and not fp and not blocked and held
	cross.Visible = gun and not blocked and (fp or ads)

	local a = math.min(1, dt * 14)
	if ads then
		adsActive = true
		cam.FieldOfView += (ADS_FOV - cam.FieldOfView) * a
		hum.CameraOffset = hum.CameraOffset:Lerp(ADS_OFFSET, a)
	elseif adsActive then
		if not scoped and player:GetAttribute("LensUp") == nil and player:GetAttribute("InCutscene") == nil then
			cam.FieldOfView += (BASE_FOV - cam.FieldOfView) * a
		end
		if inWater then
			-- Don't fight Dive.client's SurfaceCamLift on CameraOffset.Y while swimming/surfacing
			hum.CameraOffset = Vector3.new(0, hum.CameraOffset.Y, 0)
			if math.abs(cam.FieldOfView - BASE_FOV) < 0.05 then
				cam.FieldOfView = BASE_FOV
				adsActive = false
			end
		else
			hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.zero, a)
			if (blocked or math.abs(cam.FieldOfView - BASE_FOV) < 0.05) and hum.CameraOffset.Magnitude < 0.01 then
				if not blocked then
					cam.FieldOfView = BASE_FOV
				end
				hum.CameraOffset = Vector3.zero
				adsActive = false
			end
		end
	elseif gun and not blocked then
		if math.abs(cam.FieldOfView - BASE_FOV) > 0.25 then
			cam.FieldOfView += (BASE_FOV - cam.FieldOfView) * a
		end
	end

	-- Combat facing: disable Humanoid.AutoRotate during ADS or for ~0.65s after shooting (never while swimming/boosting/surfacing)
	local faceUntil = player:GetAttribute("CombatFaceUntil")
	local postShot = gun and not fp and not blocked and typeof(faceUntil) == "number" and os.clock() < faceUntil
	local combatFace = (ads or postShot) and not inWater and hum.Health > 0 and hum.SeatPart == nil
	if combatFace then
		if managedHum and managedHum ~= hum then
			restoreAutoRotate(managedHum)
		end
		hum.AutoRotate = false
		autoRotateManaged = true
		managedHum = hum
		local wantDir: Vector3? = nil
		if ads then
			local lv = cam.CFrame.LookVector
			local flat = Vector3.new(lv.X, 0, lv.Z)
			if flat.Magnitude > 0.01 then
				wantDir = flat.Unit
			end
		else
			local shotDir = player:GetAttribute("CombatFaceDir")
			if typeof(shotDir) == "Vector3" and shotDir.Magnitude > 0.01 then
				wantDir = Vector3.new(shotDir.X, 0, shotDir.Z).Unit
			end
		end
		if wantDir and wantDir.Magnitude > 0.01 then
			hrp.CFrame = hrp.CFrame:Lerp(CFrame.lookAt(hrp.Position, hrp.Position + wantDir), math.min(1, dt * 18))
		end
	else
		restoreAutoRotate(hum)
	end
end)