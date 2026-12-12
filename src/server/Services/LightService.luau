--!strict
-- The safe circle around each raft (brother A 2026-12-09: "torches give the raft/base its circle perimeter, it can be
-- expanded based on where the torch is and what kind"). Every LIGHT_UPDATE_SECONDS it sets raft attribute
-- "SafeRadius" (studs from the raft core, flat): the burning campfire's light; 0 = out. Torches make small circles
-- of their own (shared Light.luau, brother A 2026-12-09). MimicService keeps mimics out of every circle (except on
-- raid nights); LightView.client draws the rings and the torch flames.
--
-- Raft attribute "Sealed" = torches all the way round the edge (shared Light.TorchesAround): random mimics stay
-- outside and can't hit anything; only raid-night raiders (on their boats) come aboard.
-- Server API: LightService.SafeRadius(raft): number

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))

local LightService = {}

local function compute(raft: Model): number
	local best = 0
	local fuel = raft:GetAttribute("FireFuel")
	if typeof(fuel) == "number" and fuel > 0 then
		local level = raft:GetAttribute("FireLevel")
		local lv = if typeof(level) == "number" then level else 1
		best = Config.LIGHT_FIRE_RADIUS + Config.LIGHT_FIRE_PER_LEVEL * (lv - 1)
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
						-- "Sealed": torches all the way round; random mimics stay outside (MimicService).
						local sealed = Light.TorchesAround(raft)
						if raft:GetAttribute("Sealed") ~= sealed then
							raft:SetAttribute("Sealed", sealed)
						end
					end
				end
			end
			-- Fire lights dim by day so the noon sun doesn't bleach what stands near them (shared Light.SetFull).
			local dim = Light.DayDim()
			for _, l in CollectionService:GetTagged("DayDim") do
				local full = l:GetAttribute("FullBrightness")
				if l:IsA("Light") and typeof(full) == "number" then
					local b = full * dim
					if math.abs(l.Brightness - b) > 0.01 then
						l.Brightness = b
					end
				end
			end
			task.wait(Config.LIGHT_UPDATE_SECONDS)
		end
	end)
end

return LightService
