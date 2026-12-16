--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer

local BASE_FOV, ADS_FOV = 70, 42
local ADS_OFFSET = Vector3.new(-1.15, 0.45, -2.5)
local touchAim, l2Held = false, false

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "ThirdPersonAimGui", false, true
gui.Parent = player:WaitForChild("PlayerGui")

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
btn.InputBegan:Connect(function() touchAim = true end)
btn.InputEnded:Connect(function() touchAim = false end)

UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonL2 then l2Held = true end end)
UIS.InputEnded:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonL2 then l2Held = false end end)
UIS.InputChanged:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonL2 then l2Held = i.Position.Z > 0.25 end end)
UIS.WindowFocusReleased:Connect(function() touchAim, l2Held = false, false end)

RunService.RenderStepped:Connect(function(dt)
local cam = workspace.CurrentCamera
local c = player.Character
local hum = c and c:FindFirstChildOfClass("Humanoid")
local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
if not cam or not hum or not hrp then return end

local gun = c:FindFirstChild("HeldTool") ~= nil or c:FindFirstChildOfClass("Tool") ~= nil
local fp = (cam.CFrame.Position - cam.Focus.Position).Magnitude < 2
btn.Visible = UIS.TouchEnabled and gun and not fp
if not btn.Visible then touchAim = false end

local held = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
or UIS:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)
or l2Held or touchAim
local ads = gun and not fp and held
cross.Visible = gun and (fp or ads)

local a = math.min(1, dt * 14)
cam.FieldOfView += ((if ads then ADS_FOV else BASE_FOV) - cam.FieldOfView) * a
hum.CameraOffset = hum.CameraOffset:Lerp(if ads then ADS_OFFSET else Vector3.zero, a)
if ads then
local lv = cam.CFrame.LookVector
local flat = Vector3.new(lv.X, 0, lv.Z)
if flat.Magnitude > 0.01 then
hrp.CFrame = hrp.CFrame:Lerp(CFrame.lookAt(hrp.Position, hrp.Position + flat), math.min(1, dt * 18))
end
end
end)