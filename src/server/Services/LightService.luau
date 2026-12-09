--!strict
-- The safe circle around each raft (brother A 2026-12-09: "torches give the raft/base its circle perimeter, it can be
-- expanded based on where the torch is and what kind"). Every LIGHT_UPDATE_SECONDS it sets raft attribute
-- "SafeRadius" (studs from the raft core, flat): the burning campfire's light, or the furthest torch's reach
-- (its distance from the core + its kind's Radius), whichever is bigger. 0 = no light at all.
-- MimicService keeps mimics outside it; LightView.client draws the ring and the torch flames.
--
-- Server API: LightService.SafeRadius(raft): number

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local LightService = {}

local function compute(raft: Model): number
	local best = 0
	local fuel = raft:GetAttribute("FireFuel")
	if typeof(fuel) == "number" and fuel > 0 then
		local level = raft:GetAttribute("FireLevel")
		local lv = if typeof(level) == "number" then level else 1
		best = Config.LIGHT_FIRE_RADIUS + Config.LIGHT_FIRE_PER_LEVEL * (lv - 1)
	end
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return best
	end
	for _, piece in raft:GetChildren() do
		local kind = piece:GetAttribute("Torch")
		if typeof(kind) == "string" and piece:IsA("BasePart") then
			local info = Config.TORCH_KINDS[kind]
			if info then
				local d = Vector3.new(piece.Position.X - ox, 0, piece.Position.Z - oz).Magnitude
				best = math.max(best, d + info.Radius)
			end
		end
	end
	return best
end

function LightService.SafeRadius(raft: Model): number
	local r = raft:GetAttribute("SafeRadius")
	return if typeof(r) == "number" then r else 0
end

function LightService.Init() end

function LightService.Start()
	task.spawn(function()
		while true do
			local folder = workspace:FindFirstChild("Rafts")
			if folder then
				for _, raft in folder:GetChildren() do
					if raft:IsA("Model") then
						local r = math.floor(compute(raft) * 10 + 0.5) / 10
						if raft:GetAttribute("SafeRadius") ~= r then
							raft:SetAttribute("SafeRadius", r)
						end
					end
				end
			end
			task.wait(Config.LIGHT_UPDATE_SECONDS)
		end
	end)
end

return LightService
