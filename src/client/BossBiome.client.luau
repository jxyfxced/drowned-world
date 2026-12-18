--!strict
-- Each boss's place has its own look (brother A 2026-12-09: "give bosses their own biome"). Near a boss the screen
-- colour and light blend into Config.BOSS_BIOMES[kind] and glowing bits drift in the air around you: Big Sal's
-- hazy orange city evening, Shellback's glowing turquoise water. Blends back out as you leave. Look only.
-- Bosses: workspace.HoodBosses.<raft> (Big Sal) and workspace.SetPieces landmarks with attribute BossId.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local B = (Config :: any).BOSS_BIOMES

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "BossGrade"
grade.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "BossBloom"
bloom.Threshold = 1.05
bloom.Size = 22
bloom.Intensity = 0
bloom.Enabled = false
bloom.Parent = Lighting

local air = Instance.new("Part")
air.Name = "BossAir"
air.Anchored, air.CanCollide, air.CanQuery, air.CanTouch = true, false, false, false
air.Transparency = 1
air.Size = Vector3.new(60, 1, 60)
local bits = Instance.new("ParticleEmitter")
bits.Rate = 0
bits.Lifetime = NumberRange.new(4, 7)
bits.Speed = NumberRange.new(1, 3)
bits.SpreadAngle = Vector2.new(25, 25)
bits.EmissionDirection = Enum.NormalId.Top
bits.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 0) })
bits.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(1, 1) })
bits.Drag = 0.5
bits.Parent = air
air.Parent = workspace

local function bosses(): { { kind: string, at: Vector3 } }
	local out = {}
	local hood = workspace:FindFirstChild("HoodBosses")
	for _, m in if hood then hood:GetChildren() else {} do
		if m:IsA("Model") then
			table.insert(out, { kind = "BigSal", at = m:GetPivot().Position })
		end
	end
	local neon = workspace:FindFirstChild("NeonBoss") -- Neon's sign under the water by the mall (NeonService)
	for _, m in if neon and B.Neon then neon:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("State") ~= "Won" then
			table.insert(out, { kind = "Neon", at = m:GetPivot().Position })
		end
	end
	local sets = workspace:FindFirstChild("SetPieces")
	for _, m in if sets then sets:GetChildren() else {} do
		local id = m:GetAttribute("BossId")
		if m:IsA("Model") and typeof(id) == "string" and B[id] then
			table.insert(out, { kind = id, at = m:GetPivot().Position })
		end
	end
	local snows = workspace:FindFirstChild("SnowBiomes")
	for _, m in if snows then snows:GetChildren() else {} do
		if m:IsA("Model") and B.Snow then
			table.insert(out, { kind = "Snow", at = m:GetPivot().Position })
		end
	end
	local updates = workspace:FindFirstChild("UpdateBosses")
	for _, raftFolder in if updates then updates:GetChildren() else {} do
		for _, lair in raftFolder:GetChildren() do
			if lair:IsA("Model") then
				local bossM = lair:FindFirstChildWhichIsA("Model")
				local st = if bossM then bossM:GetAttribute("State") else lair:GetAttribute("State")
				if st ~= "Won" then
					local id = (bossM and bossM:GetAttribute("BossId")) or lair:GetAttribute("BossId") or lair.Name
					local k = if typeof(id) == "string" and B[id] then id elseif B.Update then "Update" else nil
					if k then
						table.insert(out, { kind = k, at = lair:GetPivot().Position })
					end
				end
			end
		end
	end
	return out
end

local weight, kind = 0, nil :: string?
local target, targetKind = 0, nil :: string?
local nextScan = 0

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local pos = cam.CFrame.Position
	if os.clock() >= nextScan then
		nextScan = os.clock() + 0.5
		target, targetKind = 0, nil
		for _, b in bosses() do
			local info = B[b.kind]
			local d = (b.at - pos).Magnitude
			local w = math.clamp((info.Radius - d) / (info.Radius - info.Inner), 0, 1)
			if w > target then
				target, targetKind = w, b.kind
			end
		end
	end
	-- Fade out before switching to another boss's look.
	if targetKind ~= kind and weight > 0.01 then
		weight = math.max(weight - dt * 0.8, 0)
	else
		if targetKind then
			kind = targetKind
		end
		weight += (target - weight) * math.min(dt * 1.5, 1)
	end
	local info = kind and B[kind]
	if not info or weight < 0.005 then
		grade.Enabled = false
		bloom.Enabled = false
		bits.Rate = 0
		return
	end
	grade.Enabled = true
	grade.TintColor = Color3.new(1, 1, 1):Lerp(info.Tint, weight)
	grade.Saturation = info.Saturation * weight
	grade.Contrast = info.Contrast * weight
	grade.Brightness = info.Brightness * weight
	local bAmt = (info.Bloom or 0.25) * weight
	bloom.Enabled = bAmt > 0.01
	bloom.Intensity = bAmt
	bits.Color = ColorSequence.new(info.Bits)
	bits.LightEmission = info.BitsGlow
	bits.Rate = info.BitsRate * weight
	if info.Snow then
		bits.EmissionDirection = Enum.NormalId.Bottom
		bits.Speed = NumberRange.new(7, 13)
		bits.SpreadAngle = Vector2.new(35, 35)
		air.Size = Vector3.new(110, 1, 110)
		air.CFrame = CFrame.new(pos.X, pos.Y + 26, pos.Z)
	else
		bits.EmissionDirection = Enum.NormalId.Top
		bits.Speed = NumberRange.new(1, 3)
		bits.SpreadAngle = Vector2.new(25, 25)
		air.Size = Vector3.new(60, 1, 60)
		air.CFrame = CFrame.new(pos.X, pos.Y - 8, pos.Z)
	end
end)
