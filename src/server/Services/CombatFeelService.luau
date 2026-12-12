--!strict
-- Fight feel (A-AI 2026-12-11; brother A: "I don't want static fighting. It feels boring."). Config.COMBAT_FEEL.
-- The server half: the client (CombatFeel.client.luau) only asks and shows.
--   Dodge roll: Remotes.CombatFeel FireServer("Dodge"). The server checks cooldown / alive / not seated / not down,
--     then sets player attribute "Dodging" = true for DodgeIFrames (+ slack). GearService.Hurt ignores hits meanwhile
--     and pops a "Miss!" over you.
--   Combo (by weapon kind, Config.COMBOS): GearService.Damage calls CountHit for every landed weapon hit. With the
--     weapon picked (GearService.ComboKind), hits within the kind's Window of the last go 1 -> .. -> Hits; the last
--     does FinisherMult damage. Counted here from the hit times and the server's weapon, never from a client value.
--     Player attribute "ComboStep" = the step of the last landed hit (nil = no combo).
--   Landed(player, at): tells the hitter's screen a hit landed there (hit-stop, camera punch, spark, combo pips).
--     HitMarkerService.Show calls it for every number it shows; services without a hit marker call it themselves.
--   ShoveDist(player): how far a mutant / dog slides away from this hit (the kind's FinisherShove on a finisher).
-- Remotes.CombatFeel: client -> server ("Dodge"); server -> client ("Hit", at: Vector3, step: number, fin: boolean).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))

local F = Config.COMBAT_FEEL

local CombatFeelService = {}

type Kind = { Hits: number, Window: number, FinisherMult: number, FinisherShove: number }
type Combo = { step: number, at: number, kind: string }

local KINDS = (Config.COMBOS.Kinds :: any) :: { [string]: Kind }

local remote: RemoteEvent? = nil
local combos: { [Player]: Combo } = {}
local lastDodge: { [Player]: number } = {}
local dodgeId: { [Player]: number } = {}
local lastMiss: { [Player]: number } = {}

-- Counts one landed hit; returns the damage multiplier for it (the weapon kind's FinisherMult on its last hit).
-- No weapon picked (GearService.ComboKind nil): no combo at all, multiplier 1.
function CombatFeelService.CountHit(player: Player): number
	if ShotNow.Gun(player) then
		return 1 -- a shooter's shot: no combo (GunService)
	end
	local GearService = require(script.Parent:WaitForChild("GearService")) :: any
	local kindName: string? = GearService.ComboKind(player)
	local kind = if kindName then KINDS[kindName] else nil
	if not kindName or not kind then
		combos[player] = nil
		if player:GetAttribute("ComboStep") ~= nil then
			player:SetAttribute("ComboStep", nil)
		end
		return 1
	end
	local now = os.clock()
	local c = combos[player]
	if not c or c.kind ~= kindName then
		c = { step = 0, at = -math.huge, kind = kindName }
		combos[player] = c
	end
	if now - c.at < F.ComboSameHit then
		-- the same swing hit two things: same step, no new count
	elseif now - c.at <= kind.Window + F.ComboSlack then
		c.step = c.step % kind.Hits + 1
		c.at = now
	else
		c.step = 1
		c.at = now
	end
	player:SetAttribute("ComboStep", c.step)
	return if c.step == kind.Hits then kind.FinisherMult else 1
end

-- The combo step of a hit counted just now (0 = none) and its kind if that step is the finisher.
local function fresh(player: Player): (number, Kind?)
	local c = combos[player]
	if c and os.clock() - c.at < 0.25 then
		local kind = KINDS[c.kind]
		return c.step, if kind and c.step == kind.Hits then kind else nil
	end
	return 0, nil
end

function CombatFeelService.ShoveDist(player: Player): number
	local gun = ShotNow.Gun(player)
	if gun then
		return gun.Push -- a shooter's knockback (Config.GUNS)
	end
	local _, fin = fresh(player)
	return if fin then fin.FinisherShove else F.Shove
end

-- To the hitter: "Hit", where, combo step (0 = no combo), finisher (true on the weapon's last combo hit).
function CombatFeelService.Landed(player: Player, at: Vector3)
	if remote and player.Parent then
		local step, fin = fresh(player)
		remote:FireClient(player, "Hit", at, step, fin ~= nil)
	end
end

-- GearService.Hurt: is this player rolling out of the way right now?
function CombatFeelService.IsDodging(player: Player): boolean
	return player:GetAttribute("Dodging") == true
end

-- A hit that missed because you rolled: a small "Miss!" over you (at most every 0.5 s).
function CombatFeelService.Dodged(player: Player, humanoid: Humanoid)
	local now = os.clock()
	if now - (lastMiss[player] or 0) < 0.5 then
		return
	end
	lastMiss[player] = now
	local root = humanoid.Parent and humanoid.Parent:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService")) :: any
		HitMarkerService.Show(player, root.Position + Vector3.new(0, 3, 0), "💨 Miss!")
	end
end

local function onDodge(player: Player)
	local now = os.clock()
	local cooldown = F.DodgeCooldown * (if player:GetAttribute("WellFed") == true then Config.WELL_FED.DodgeCooldownMult else 1)
	if now - (lastDodge[player] or -math.huge) < cooldown - 0.15 then
		return -- 0.15 s slack: two requests can arrive closer than they were sent
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.SeatPart ~= nil or hum.Sit then
		return
	end
	if player:GetAttribute("Downed") ~= nil or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	-- Food and water decide how far you roll (same speed, longer roll); empty on both = no roll (brother A 2026-12-12).
	local hunger = player:GetAttribute("Hunger")
	local thirst = player:GetAttribute("Thirst")
	local fed = ((if typeof(hunger) == "number" then hunger / Config.MAX_HUNGER else 1)
		+ (if typeof(thirst) == "number" then thirst / Config.MAX_THIRST else 1)) / 2
	if fed <= 0.01 then
		return
	end
	local scale = F.DodgeMinScale + (F.DodgeMaxScale - F.DodgeMinScale) * math.clamp(fed, 0, 1)
	lastDodge[player] = now
	local id = (dodgeId[player] or 0) + 1
	dodgeId[player] = id
	player:SetAttribute("Dodging", true)
	task.delay(F.DodgeIFrames * scale + F.DodgeSlack, function()
		if dodgeId[player] == id and player.Parent then
			player:SetAttribute("Dodging", nil)
		end
	end)
end

function CombatFeelService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "CombatFeel"
	r.Parent = remotes
	remote = r
	r.OnServerEvent:Connect(function(player: Player, action: any)
		if action == "Dodge" then
			onDodge(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		combos[p] = nil
		lastDodge[p] = nil
		dodgeId[p] = nil
		lastMiss[p] = nil
	end)
end

function CombatFeelService.Start() end

return CombatFeelService
