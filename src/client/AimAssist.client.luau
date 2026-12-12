--!strict
-- Aim assist for phones and controllers (brother A 2026-12-11: "aim assist on mobile"). Display and facing only:
-- nothing here is sent to the server, and every hit is still checked there (distance, cooldown).
-- The Hit button already picks the nearest enemy in reach; what touch and controller players lacked was the mouse
-- player's easy turning. So, only while HudBus.AutoAim() (touch or gamepad, never mouse and keyboard):
--   * a small ring sits on the nearest enemy within Config.AIM_ASSIST.Range, so you see what you are about to hit;
--   * when you swing (the Hit button), your character turns to face that enemy over TurnSeconds.
-- Written without Studio (cloud session): NOT TESTED yet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local A = Config.AIM_ASSIST
local player = Players.LocalPlayer

-- Where enemies live in workspace, and the State values that mean "can't be hit now".
local FOLDERS = { "Mimics", "Mutants", "Iguanas", "Dogs", "NightHunters" }
local SKIP_STATE: { [string]: boolean } = { Beaten = true, Flop = true, Under = true, Wait = true }

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function partOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart
	end
	return nil
end

local function busy(): boolean
	return not A.Enabled
		or not HudBus.AutoAim()
		or player:GetAttribute("InLobby") == true
		or player:GetAttribute("InCutscene") ~= nil
		or player:GetAttribute("Downed") ~= nil
		or HudBus.GetState("SwimAim") == true -- under water Swim.client aims up and down instead
end

local function findTarget(): BasePart?
	local root = rootPart()
	if not root or busy() then
		return nil
	end
	local best: BasePart? = nil
	local bestDist = A.Range
	for _, name in FOLDERS do
		local folder = workspace:FindFirstChild(name)
		if not folder then
			continue
		end
		for _, child in folder:GetChildren() do
			local state = child:GetAttribute("State")
			if (typeof(state) == "string" and SKIP_STATE[state]) or child:GetAttribute("Owner") ~= nil then
				continue -- sunk, hiding, or somebody's tamed dog
			end
			local p = partOf(child)
			if p then
				local d = (p.Position - root.Position).Magnitude
				if d < bestDist then
					best, bestDist = p, d
				end
			end
		end
	end
	return best
end

-- The ring: a small circle outline over the target, on top of the world.
local ring = Instance.new("BillboardGui")
ring.Name = "AimAssistRing"
ring.Size = UDim2.fromOffset(A.RingPixels, A.RingPixels)
ring.AlwaysOnTop = true
ring.Enabled = false
ring.ResetOnSpawn = false
local circle = Instance.new("Frame")
circle.Size = UDim2.fromScale(1, 1)
circle.BackgroundTransparency = 1
circle.Parent = ring
Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)
local stroke = Instance.new("UIStroke")
stroke.Thickness = 3
stroke.Color = Color3.fromRGB(255, 240, 200)
stroke.Transparency = 0.15
stroke.Parent = circle
ring.Parent = player:WaitForChild("PlayerGui")

local target: BasePart? = nil
task.spawn(function()
	while true do
		target = findTarget()
		ring.Adornee = target
		ring.Enabled = target ~= nil
		task.wait(0.1)
	end
end)

-- The turn: on a swing, face the target (flat, no tilt) over TurnSeconds. The walk direction still wins after that.
local turnToken = 0
HudBus.StateChanged:Connect(function(key: string)
	if key ~= "Swing" then
		return
	end
	local root, aim = rootPart(), target
	if not root or not aim or not aim.Parent or busy() then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Sit or humanoid.PlatformStand or humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return
	end
	turnToken += 1
	local token = turnToken
	local elapsed = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local r = rootPart()
		if token ~= turnToken or elapsed > A.TurnSeconds or not r or not aim.Parent then
			conn:Disconnect()
			return
		end
		local flat = Vector3.new(aim.Position.X - r.Position.X, 0, aim.Position.Z - r.Position.Z)
		if flat.Magnitude < 0.5 then
			return
		end
		local want = CFrame.lookAt(r.Position, r.Position + flat)
		r.CFrame = r.CFrame:Lerp(want, math.min(1, dt / A.TurnSeconds * 3))
	end)
end)
