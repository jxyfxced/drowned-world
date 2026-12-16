--!strict
-- Dual-POV multiplayer boss phasing & post-boss victory shield visuals (Config.BOSS_PHASING).
-- Lightweight 0.2s update cadence (mobile-friendly, no per-frame world scanning):
--   POV A (Outsider): another crew's active boss, its client look model, its fighting players, and its red
--     attack telegraphs render as ghostly, transparent gray souls so they don't clutter or confuse outsiders.
--   POV B (Fighter): while the local player is actively fighting a boss, nearby outsiders from other crews
--     within ArenaRadius render as transparent gray souls so they never body-block or distract the crew.
--   Shield: players with PostBossSafeUntil > serverNow get a cyan protective Highlight outline (respecting
--     LiteMode highlight budget), and the local player sees a compact upper-center countdown pill.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local P = (Config :: any).BOSS_PHASING
if not P or P.Enabled == false then
	return
end

local localPlayer = Players.LocalPlayer
local raftsFolder = workspace:WaitForChild("Rafts")

local TICK_SECONDS = 0.2
local SOUL_ALPHA: number = P.SoulTransparency or 0.68
local OUTSIDER_ALPHA: number = P.OutsiderTransparency or 0.72
local TELEGRAPH_ALPHA: number = P.TelegraphGhostTransparency or 0.88
local SOUL_FILL: Color3 = P.SoulFillColor or Color3.fromRGB(150, 162, 176)
local SOUL_OUTLINE: Color3 = P.SoulOutlineColor or Color3.fromRGB(222, 230, 240)
local SHIELD_COLOR: Color3 = P.ShieldColor or Color3.fromRGB(110, 225, 255)
local ARENA_RADIUS: number = P.ArenaRadius or 135
local LOOK_FOLDERS = { "UpdateBossLooks", "BossRigs", "BigYellowLooks", "FinLooks" }
local TELEGRAPH_NAMES: { [string]: boolean } = {
	Telegraph = true,
	BossTelegraph = true,
	Tell = true,
}

type HighlightSpec = {
	priority: number,
	fillColor: Color3,
	outlineColor: Color3,
	fillTrans: number,
	outlineTrans: number,
}

-- Shield HUD pill (local player only, top-center, ZIndexBehavior = Sibling) --------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "BossShieldHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 15
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local pill = Instance.new("Frame")
pill.Name = "ShieldPill"
pill.AnchorPoint = Vector2.new(0.5, 0)
pill.Position = UDim2.new(0.5, 0, 0, 56)
pill.Size = UDim2.fromOffset(186, 30)
pill.BackgroundColor3 = Color3.fromRGB(16, 28, 38)
pill.BackgroundTransparency = 0.2
pill.BorderSizePixel = 0
pill.Visible = false
pill.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = pill

local stroke = Instance.new("UIStroke")
stroke.Color = SHIELD_COLOR
stroke.Thickness = 1.6
stroke.Transparency = 0.15
stroke.Parent = pill

local label = Instance.new("TextLabel")
label.Name = "Label"
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBold
label.TextSize = 14
label.TextColor3 = Color3.fromRGB(225, 248, 255)
label.TextStrokeColor3 = Color3.fromRGB(10, 24, 34)
label.TextStrokeTransparency = 0.35
label.Text = ""
label.Parent = pill

-- Helpers -------------------------------------------------------------------------------------------------------------

local function raftNameOfPlayer(p: Player): string?
	local leaderId = p:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then raftsFolder:FindFirstChild(`Raft_{leaderId}`) else nil)
		or raftsFolder:FindFirstChild(`Raft_{p.UserId}`)
	return if raft then raft.Name else nil
end

local function bossRaftOf(inst: Instance): string?
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		local r = cur:GetAttribute("BossFightRaft")
		if typeof(r) == "string" and r ~= "" then
			return r
		end
		local rn = cur:GetAttribute("RaftName")
		if typeof(rn) == "string" and rn ~= "" then
			return rn
		end
		cur = cur.Parent
	end
	return nil
end

local function rootPosOf(p: Player): Vector3?
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- State tracking for zero stuck ghosts --------------------------------------------------------------------------------

local ghostedParts: { [BasePart]: number } = {}
local activeHighlights: { [Instance]: Highlight } = {}

local function markModelParts(root: Instance, alpha: number, desiredParts: { [BasePart]: number })
	if root:IsA("BasePart") then
		if root.Transparency < 0.99 and (ghostedParts[root] ~= nil or root.LocalTransparencyModifier < 0.99) then
			local prev = desiredParts[root]
			if not prev or alpha > prev then
				desiredParts[root] = alpha
			end
		end
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency >= 0.99 then
				continue
			end
			if ghostedParts[d] == nil and d.LocalTransparencyModifier >= 0.99 then
				continue -- already hidden intentionally by another client rig script
			end
			local prev = desiredParts[d]
			if not prev or alpha > prev then
				desiredParts[d] = alpha
			end
		end
	end
end

local function markTelegraphsUnder(root: Instance, desiredParts: { [BasePart]: number })
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and (TELEGRAPH_NAMES[d.Name] or CollectionService:HasTag(d, "BossTell")) then
			local prev = desiredParts[d]
			if not prev or TELEGRAPH_ALPHA > prev then
				desiredParts[d] = TELEGRAPH_ALPHA
			end
		end
	end
end

local function requestHighlight(desired: { [Instance]: HighlightSpec }, target: Instance, spec: HighlightSpec)
	local existing = desired[target]
	if not existing or spec.priority > existing.priority then
		desired[target] = spec
	end
end

local function applyChanges(desiredParts: { [BasePart]: number }, desiredHighlights: { [Instance]: HighlightSpec })
	-- 1. Restore any previously ghosted parts that are no longer ghosted
	for part in ghostedParts do
		if desiredParts[part] == nil then
			if part.Parent then
				part.LocalTransparencyModifier = 0
			end
			ghostedParts[part] = nil
		end
	end

	-- 2. Apply desired ghost transparency
	for part, alpha in desiredParts do
		if part.Parent then
			if part.LocalTransparencyModifier ~= alpha then
				part.LocalTransparencyModifier = alpha
			end
			ghostedParts[part] = alpha
		end
	end

	-- 3. Respect LiteMode highlight budget (prioritize shields & nearby targets)
	local lite = workspace:GetAttribute("LiteMode") == true
	local maxHighlights = if lite then 6 else 20
	local ordered: { { target: Instance, spec: HighlightSpec } } = {}
	for target, spec in desiredHighlights do
		if target.Parent then
			table.insert(ordered, { target = target, spec = spec })
		end
	end
	table.sort(ordered, function(a, b)
		return a.spec.priority > b.spec.priority
	end)

	local kept: { [Instance]: HighlightSpec } = {}
	for i = 1, math.min(#ordered, maxHighlights) do
		local entry = ordered[i]
		kept[entry.target] = entry.spec
	end

	-- 4. Destroy highlights no longer needed or over budget
	for target, hl in activeHighlights do
		if kept[target] == nil or not target.Parent or not hl.Parent then
			if hl.Parent then
				hl:Destroy()
			end
			activeHighlights[target] = nil
		end
	end

	-- 5. Create or update active highlights
	for target, spec in kept do
		local hl = activeHighlights[target]
		if not hl or not hl.Parent then
			hl = Instance.new("Highlight")
			hl.Name = "BossPhaseHighlight"
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Adornee = target
			hl.Parent = target
			activeHighlights[target] = hl
		end
		if hl.FillColor ~= spec.fillColor then
			hl.FillColor = spec.fillColor
		end
		if hl.OutlineColor ~= spec.outlineColor then
			hl.OutlineColor = spec.outlineColor
		end
		if hl.FillTransparency ~= spec.fillTrans then
			hl.FillTransparency = spec.fillTrans
		end
		if hl.OutlineTransparency ~= spec.outlineTrans then
			hl.OutlineTransparency = spec.outlineTrans
		end
	end
end

local function updateShieldPill(serverNow: number)
	local safeUntil = localPlayer:GetAttribute("PostBossSafeUntil")
	if typeof(safeUntil) == "number" and safeUntil > serverNow then
		local left = math.max(1, math.ceil(safeUntil - serverNow))
		label.Text = string.format("🛡 BOSS SHIELD · %ds", left)
		pill.Visible = true
	else
		pill.Visible = false
	end
end

local function step()
	local serverNow = workspace:GetServerTimeNow()
	updateShieldPill(serverNow)

	local desiredParts: { [BasePart]: number } = {}
	local desiredHighlights: { [Instance]: HighlightSpec } = {}

	local myRaft = raftNameOfPlayer(localPlayer)
	local myActiveBossRaft = localPlayer:GetAttribute("ActiveBossRaft")
	local myFightingRaft: string? = if typeof(myActiveBossRaft) == "string" and myActiveBossRaft ~= "" then myActiveBossRaft else nil
	local myPos = rootPosOf(localPlayer)

	-- Collect active outsider boss fights (POV A)
	local otherActiveRafts: { [string]: boolean } = {}
	local otherBossPositions: { Vector3 } = {}

	for _, inst in CollectionService:GetTagged("BossBar") do
		if inst:IsA("Model") and inst:GetAttribute("BossActive") == true and inst:IsDescendantOf(workspace) then
			local bRaft = bossRaftOf(inst)
			if bRaft and bRaft ~= myRaft then
				otherActiveRafts[bRaft] = true
				local ok, pivot = pcall(inst.GetPivot, inst)
				if ok then
					table.insert(otherBossPositions, pivot.Position)
				end
				-- Ghost the server boss model and any telegraphs inside it / its lair
				markModelParts(inst, SOUL_ALPHA, desiredParts)
				markTelegraphsUnder(inst, desiredParts)
				local parent = inst.Parent
				if parent and parent:IsA("Model") and bossRaftOf(parent) == bRaft then
					markTelegraphsUnder(parent, desiredParts)
				end
				requestHighlight(desiredHighlights, inst, {
					priority = 50,
					fillColor = SOUL_FILL,
					outlineColor = SOUL_OUTLINE,
					fillTrans = 0.72,
					outlineTrans = 0.35,
				})
			end
		end
	end

	-- Ghost client-side boss look models (UpdateBossLooks, BossRigs, BigYellowLooks, FinLooks) for outsider fights
	if next(otherActiveRafts) ~= nil then
		for _, folderName in LOOK_FOLDERS do
			local f = workspace:FindFirstChild(folderName)
			if not f then
				continue
			end
			for _, child in f:GetChildren() do
				if not child:IsA("Model") then
					continue
				end
				local cRaft = bossRaftOf(child)
				local isOther = cRaft ~= nil and otherActiveRafts[cRaft] == true
				if not isOther and cRaft == nil and #otherBossPositions > 0 then
					local ok, pivot = pcall(child.GetPivot, child)
					if ok then
						for _, bpos in otherBossPositions do
							if (pivot.Position - bpos).Magnitude <= 55 then
								isOther = true
								break
							end
						end
					end
				end
				if isOther then
					markModelParts(child, SOUL_ALPHA, desiredParts)
					requestHighlight(desiredHighlights, child, {
						priority = 55,
						fillColor = SOUL_FILL,
						outlineColor = SOUL_OUTLINE,
						fillTrans = 0.72,
						outlineTrans = 0.35,
					})
				end
			end
		end

		-- Ghost any tagged BossTell telegraphs belonging to other active crews
		for _, tell in CollectionService:GetTagged("BossTell") do
			if tell:IsA("BasePart") and tell:IsDescendantOf(workspace) then
				local tRaft = bossRaftOf(tell)
				if tRaft and otherActiveRafts[tRaft] then
					local prev = desiredParts[tell]
					if not prev or TELEGRAPH_ALPHA > prev then
						desiredParts[tell] = TELEGRAPH_ALPHA
					end
				end
			end
		end
	end

	-- Player visuals: POV A (ghost other crew's fighters), POV B (ghost nearby outsiders), + 15s Post-Boss Shield
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if not char or not char.Parent then
			continue
		end

		-- Post-boss invulnerability shield outline (highest priority for local player)
		local safeUntil = p:GetAttribute("PostBossSafeUntil")
		if typeof(safeUntil) == "number" and safeUntil > serverNow then
			requestHighlight(desiredHighlights, char, {
				priority = if p == localPlayer then 100 else 80,
				fillColor = SHIELD_COLOR,
				outlineColor = SHIELD_COLOR,
				fillTrans = 0.86,
				outlineTrans = 0.08,
			})
		end

		if p == localPlayer then
			continue
		end

		-- POV A: other player is actively fighting another crew's boss
		local pActive = p:GetAttribute("ActiveBossRaft")
		if typeof(pActive) == "string" and pActive ~= "" and otherActiveRafts[pActive] then
			markModelParts(char, SOUL_ALPHA, desiredParts)
			requestHighlight(desiredHighlights, char, {
				priority = 40,
				fillColor = SOUL_FILL,
				outlineColor = SOUL_OUTLINE,
				fillTrans = 0.74,
				outlineTrans = 0.4,
			})
			continue
		end

		-- POV B: local player is actively fighting a boss -> ghost nearby outsiders from other crews
		if myFightingRaft and myPos then
			local pRaft = raftNameOfPlayer(p)
			if pRaft ~= myFightingRaft then
				local pPos = rootPosOf(p)
				if pPos and (pPos - myPos).Magnitude <= ARENA_RADIUS then
					markModelParts(char, OUTSIDER_ALPHA, desiredParts)
					requestHighlight(desiredHighlights, char, {
						priority = 45,
						fillColor = SOUL_FILL,
						outlineColor = SOUL_OUTLINE,
						fillTrans = 0.78,
						outlineTrans = 0.5,
					})
				end
			end
		end
	end

	applyChanges(desiredParts, desiredHighlights)
end

Players.PlayerRemoving:Connect(function(p: Player)
	local char = p.Character
	if char then
		local hl = activeHighlights[char]
		if hl then
			if hl.Parent then
				hl:Destroy()
			end
			activeHighlights[char] = nil
		end
	end
end)

task.spawn(function()
	while true do
		step()
		task.wait(TICK_SECONDS)
	end
end)
