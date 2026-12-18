--!strict
-- Owner-only test controls. Every request is re-authorized and validated on the server.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local GatorLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GatorLook"))
local BoatService = require(script.Parent:WaitForChild("BoatService"))
local BossService = require(script.Parent:WaitForChild("BossService"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local DayCycleService = require(script.Parent:WaitForChild("DayCycleService"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local MutantService = require(script.Parent:WaitForChild("MutantService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SaveService = require(script.Parent:WaitForChild("SaveService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))

local OwnerAdminService = {}
local A = Config.OWNER_ADMIN
local remote: RemoteEvent
local lastRequest: { [Player]: number } = {}

local function authorized(player: Player): boolean
	return player.Name == A.Name or player.UserId == game.CreatorId or RunService:IsStudio()
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function setGodMode(player: Player, enabled: boolean)
	player:SetAttribute("OwnerGodMode", enabled)
	local character = player.Character
	if not character then
		return
	end
	local existing = character:FindFirstChild("OwnerGodMode")
	if enabled and not existing then
		local forceField = Instance.new("ForceField")
		forceField.Name = "OwnerGodMode"
		forceField.Visible = false
		forceField.Parent = character
	elseif not enabled and existing then
		existing:Destroy()
	end
end

local function setFast(player: Player, enabled: boolean)
	player:SetAttribute("OwnerFast", enabled)
	SurvivalService.RefreshSpeed(player)
end

local function setDay(player: Player, day: number): (boolean, string)
	local allowed = false
	for _, testDay in A.TestDays do
		if day == testDay then
			allowed = true
			break
		end
	end
	if not allowed then
		return false, "Choose a listed test day."
	end
	if not SaveService.IsLoaded(player) then
		return false, "Your save is still loading."
	end
	local members = CrewService.GetMembers(player)
	if #members == 0 then
		members = { player }
	end
	for _, member in members do
		if SaveService.IsLoaded(member) then
			SaveService.SetRun(member, day, day)
		end
	end
	DayCycleService.SetDay(day)
	return true, `Day {day} ready.`
end

local function startSoloRun(player: Player): (boolean, string)
	if not SaveService.IsLoaded(player) then
		return false, "Your save is still loading."
	end
	CrewService.Leave(player)
	SaveService.SetRun(player, 1, 1)
	DayCycleService.StartRun()
	player:SetAttribute("LobbyBoat", nil)
	player:SetAttribute("InLobby", false)
	RaftService.MoveOntoRaft(player)
	return true, "Solo run started."
end

local function give(player: Player, item: string, amount: number)
	local key = `Item_{item}`
	local current = player:GetAttribute(key)
	player:SetAttribute(key, (if typeof(current) == "number" then current else 0) + amount)
end

local function spawnVehicle(player: Player, kind: string): (boolean, string)
	local root = rootOf(player)
	if not root or player:GetAttribute("InLobby") == true or not Config.BOATS[kind] then
		return false, "Start a run first."
	end
	local boatConfig = Config.BOATS[kind]
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	local position = root.Position + look * A.SpawnForward
	position = Vector3.new(position.X, Config.RAFT_DECK_Y + boatConfig.Size.Y / 2, position.Z)
	local at = CFrame.lookAt(position, position + look)
	-- BoatService.OwnerSpawn validates against BoatSim.OpenWater + workspace.Rafts XZ bounds and falls back to mooring().
	local model = BoatService.OwnerSpawn(player, kind, at)
	if not model then
		return false, "Get off your old boat first."
	end
	return true, `{boatConfig.Title} ready.`
end

local function spawnMutant(player: Player): (boolean, string)
	local root = rootOf(player)
	if not root or player:GetAttribute("InLobby") == true then
		return false, "Start a run first."
	end
	local area = {
		cf = CFrame.new(root.Position.X, Config.RAFT_DECK_Y, root.Position.Z),
		half = Vector2.new(A.MutantSpawnRadius, A.MutantSpawnRadius),
	}
	local model = MutantService.Spawn("Raccoon", 1, area, nil, A.MutantSpawnOffset)
	if model then
		return true, "Mutant ready."
	end
	return false, "Mutant could not spawn."
end

local function spawnGator(player: Player): (boolean, string)
	local root = rootOf(player)
	if not root or player:GetAttribute("InLobby") == true then
		return false, "Start a run first."
	end
	local folder = workspace:FindFirstChild("NightHunters")
	if not folder then
		return false, "Gator service is not ready."
	end
	local model = GatorLook.Build()
	local position = root.Position + root.CFrame.LookVector * A.SpawnForward
	position = Vector3.new(position.X, Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET, position.Z)
	model:PivotTo(CFrame.lookAt(position, position + root.CFrame.LookVector))
	model:SetAttribute("Health", A.GatorHealth)
	model:SetAttribute("MaxHealth", A.GatorHealth)
	model:SetAttribute("State", "Float")
	local raft = RaftService.GetPlayRaft(player)
	model:SetAttribute("RaftName", if raft then raft.Name else "")
	model.Parent = folder
	return true, "Gator ready."
end

local function teleport(player: Player, destination: string): (boolean, string)
	if destination == "Dock" then
		LobbyService.ReturnToDock({ player })
		return true, "Back at the dock."
	end
	local character = player.Character
	if not character then
		return false, "Your character is not ready."
	end
	local root = rootOf(player)
	if not root then
		return false, "Your character is not ready."
	end
	if destination == "Raft" then
		local spawn = RaftService.SpawnCFrame(player)
		if not spawn then
			return false, "Your raft is not ready."
		end
		character:PivotTo(spawn + Vector3.new(0, A.TeleportHeight, 0))
		return true, "Back on your raft."
	elseif destination == "Boss" then
		for _, boss in CollectionService:GetTagged("BossBar") do
			if boss:IsA("Model") and boss.Parent then
				character:PivotTo(CFrame.new(boss:GetPivot().Position + A.BossTeleportOffset))
				return true, "At the boss."
			end
		end
		return false, "No boss is active."
	elseif destination == "Garage" then
		local setPieces = workspace:FindFirstChild("SetPieces")
		if not setPieces then
			return false, "No flooded garage is loaded."
		end
		for _, item in setPieces:GetDescendants() do
			local name = string.lower(item.Name)
			if (string.find(name, "garage") or string.find(name, "floodgate")) and item:IsA("BasePart") then
				local position = item.Position - Vector3.yAxis * A.WaterDepth
				character:PivotTo(CFrame.lookAt(position, item.Position))
				return true, "At the flooded garage."
			end
		end
		return false, "No flooded garage is loaded."
	end
	return false, "That place is not available."
end

local function perform(player: Player, action: any, value: any): (boolean, string)
	if action == "LaunchSolo" then
		return startSoloRun(player)
	elseif action == "SetDay" and typeof(value) == "number" then
		return setDay(player, value)
	elseif action == "SpawnIggy" then
		local ok, message = setDay(player, Config.TOTAL_DAYS)
		if not ok then
			return false, message
		end
		local raft = RaftService.GetPlayRaft(player)
		if raft and BossService.StartFight(raft, Config.BOSS_DAY100) then
			return true, "Iggy Rex is here."
		end
		return false, "Iggy could not spawn on this raft."
	elseif action == "SpawnMutant" then
		return spawnMutant(player)
	elseif action == "SpawnGator" then
		return spawnGator(player)
	elseif action == "SpawnBoat" and typeof(value) == "string" then
		if value == "Dinghy" or value == "JetSki" or value == "Airboat" or value == "SalvageSub" then
			return spawnVehicle(player, value)
		end
	elseif action == "Give" and typeof(value) == "string" then
		local items = { AlienBlaster = true, Binoculars = true, Torch = true, Planter = true }
		if items[value] then
			give(player, value, 1)
			return true, `{value} added.`
		end
	elseif action == "GiveScrap" then
		give(player, "Scrap", A.ScrapGrant)
		return true, `+{A.ScrapGrant} Scrap.`
	elseif action == "GivePearls" then
		if not SaveService.IsLoaded(player) then
			return false, "Your save is still loading."
		end
		SaveService.AddPearls(player, A.PearlGrant)
		return true, `+{A.PearlGrant} Gems.`
	elseif action == "Teleport" and typeof(value) == "string" then
		if value == "Dock" or value == "Raft" or value == "Garage" or value == "Boss" then
			return teleport(player, value)
		end
	elseif action == "ToggleGod" then
		local enabled = player:GetAttribute("OwnerGodMode") ~= true
		setGodMode(player, enabled)
		return true, `God mode {if enabled then "on" else "off"}.`
	elseif action == "ToggleFast" then
		local enabled = player:GetAttribute("OwnerFast") ~= true
		setFast(player, enabled)
		return true, `Fast speed {if enabled then "on" else "off"}.`
	elseif action == "ToggleAmmo" then
		local enabled = player:GetAttribute("OwnerInfiniteAmmo") ~= true
		player:SetAttribute("OwnerInfiniteAmmo", enabled)
		return true, `Infinite ammo {if enabled then "on" else "off"}.`
	end
	return false, "That test action is not available."
end

function OwnerAdminService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "OwnerAdmin"
	remote.Parent = remotes
end

function OwnerAdminService.Start()
	local function watch(player: Player)
		player:SetAttribute("OwnerAdmin", authorized(player))
		player.CharacterAdded:Connect(function(character)
			task.defer(function()
				if not character.Parent or not authorized(player) then
					return
				end
				if player:GetAttribute("OwnerGodMode") == true then
					setGodMode(player, true)
				end
				if player:GetAttribute("OwnerFast") == true then
					SurvivalService.RefreshSpeed(player)
				end
			end)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	remote.OnServerEvent:Connect(function(player: Player, action: any, value: any)
		if not authorized(player) then
			return
		end
		local now = os.clock()
		if now - (lastRequest[player] or -math.huge) < A.RequestCooldown then
			return
		end
		lastRequest[player] = now
		local ok, message = perform(player, action, value)
		remote:FireClient(player, "Result", ok, message)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return OwnerAdminService
