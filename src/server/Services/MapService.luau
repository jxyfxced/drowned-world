--!strict
-- Map templates and set pieces (docs/map.md §2–§4).
--
-- Nothing in Workspace.Map is the live world: at Init the whole Workspace.Map folder (built in the shared place)
-- is moved to ReplicatedStorage.MapTemplates, same folder tree. Code clones from there:
--   * the server places a landmark / harbor around one crew raft (PlaceAt), everyone sees it;
--   * clients clone MapScenery pieces for their own view (client scenery spawner, B-AI).
--
-- Server API:
--   MapService.GetTemplate(kind, act): Model?
--       kind = a tag from docs/map.md ("Landmark" | "Harbor" | ...); the first template with that tag and
--       attribute Act = act. nil if none (e.g. a test place without the shared map).
--   MapService.GetTemplateById(kind, bossId): Model?  -- the template with that BossId attribute
--   MapService.PlaceAt(template, raft, driftSeconds?): Model
--       clones the template into workspace.SetPieces and pivots its Anchor (PrimaryPart, tag MapAnchor) onto
--       the raft core, keeping the Anchor's height above the workshop sea level (Y = 0 = deck). With
--       driftSeconds it starts MAP_DRIFT_DISTANCE studs up-current and drifts in over that many seconds.
--       The clone gets attribute RaftName.
--   MapService.Remove(model, sinkSeconds?)  -- sinks it MAP_SINK_DEPTH studs (if sinkSeconds) and destroys it
--   MapService.GetAnchor(model): BasePart?  -- the Anchor part of a placed set piece
--   MapService.Offset(model, part): CFrame  -- part's CFrame relative to the Anchor (map.md: never world positions)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MapService = {}

local templates: Folder
local setPieces: Folder

local function anchorOf(model: Model): BasePart?
	local primary = model.PrimaryPart
	if primary and CollectionService:HasTag(primary, "MapAnchor") then
		return primary
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "MapAnchor") then
			return d
		end
	end
	return primary
end

local function upCurrent(): Vector3
	local dir = Config.DEBRIS_CURRENT_DIRECTION
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 1e-3 then
		return Vector3.new(-1, 0, 0)
	end
	return -flatDir.Unit
end

-- Moves the model so that its Anchor ends up at `target` (keeps the model's shape).
local function pivotAnchorTo(model: Model, anchor: BasePart, target: CFrame)
	local offset = anchor.CFrame:ToObjectSpace(model:GetPivot())
	model:PivotTo(target * offset)
end

-- Moves `model` from its current Anchor CFrame to `target` over `seconds` (smooth, server-side).
local function glide(model: Model, anchor: BasePart, target: CFrame, seconds: number)
	local start = anchor.CFrame
	local t = 0
	while t < seconds and model.Parent do
		t += task.wait()
		local a = math.clamp(t / seconds, 0, 1)
		a = a * a * (3 - 2 * a) -- ease in-out
		pivotAnchorTo(model, anchor, start:Lerp(target, a))
	end
	if model.Parent then
		pivotAnchorTo(model, anchor, target)
	end
end

function MapService.GetTemplate(kind: string, act: number): Model?
	for _, d in templates:GetDescendants() do
		if d:IsA("Model") and CollectionService:HasTag(d, kind) and d:GetAttribute("Act") == act then
			return d
		end
	end
	return nil
end

-- The template with tag `kind` whose BossId attribute is `bossId` (two Act I landmarks: the stadium, the water tower).
function MapService.GetTemplateById(kind: string, bossId: string): Model?
	for _, d in templates:GetDescendants() do
		if d:IsA("Model") and CollectionService:HasTag(d, kind) and d:GetAttribute("BossId") == bossId then
			return d
		end
	end
	return nil
end

function MapService.GetAnchor(model: Model): BasePart?
	return anchorOf(model)
end

function MapService.Offset(model: Model, part: BasePart): CFrame
	local anchor = anchorOf(model)
	return if anchor then anchor.CFrame:ToObjectSpace(part.CFrame) else part.CFrame
end

function MapService.PlaceAt(template: Model, raft: Model, driftSeconds: number?): Model
	local clone = template:Clone()
	local anchor = anchorOf(clone)
	local coreX = (raft:GetAttribute("OriginX") :: number?) or 0
	local coreZ = (raft:GetAttribute("OriginZ") :: number?) or 0
	clone:SetAttribute("RaftName", raft.Name)
	if anchor then
		clone.PrimaryPart = anchor
		-- Workshop sea level is Y = 0, which is RAFT_DECK_Y in play: keep the Anchor's height above it.
		local rot = anchor.CFrame - anchor.CFrame.Position
		local target = CFrame.new(coreX, anchor.Position.Y + Config.RAFT_DECK_Y, coreZ) * rot
		local seconds = driftSeconds or 0
		if seconds > 0 then
			pivotAnchorTo(clone, anchor, target + upCurrent() * Config.MAP_DRIFT_DISTANCE)
			clone.Parent = setPieces
			task.spawn(glide, clone, anchor, target, seconds)
		else
			pivotAnchorTo(clone, anchor, target)
			clone.Parent = setPieces
		end
	else
		warn(`[MapService] {template:GetFullName()} has no Anchor (tag MapAnchor); placed as built`)
		clone.Parent = setPieces
	end
	return clone
end

function MapService.Remove(model: Model, sinkSeconds: number?)
	if not model.Parent then
		return
	end
	local seconds = sinkSeconds or 0
	local anchor = anchorOf(model)
	if seconds > 0 and anchor then
		task.spawn(function()
			glide(model, anchor, anchor.CFrame - Vector3.new(0, Config.MAP_SINK_DEPTH, 0), seconds)
			model:Destroy()
		end)
	else
		model:Destroy()
	end
end

function MapService.Init()
	local existing = ReplicatedStorage:FindFirstChild("MapTemplates")
	if existing and existing:IsA("Folder") then
		templates = existing
	else
		templates = Instance.new("Folder")
		templates.Name = "MapTemplates"
	end
	local built = workspace:FindFirstChild("Map")
	if built then
		for _, child in built:GetChildren() do
			child.Parent = templates
		end
		built:Destroy()
	end
	-- Old names painted on signs in the shared place (Config.MAP_SIGN_RENAMES; 2026-12-12 "Palmetto Courts" became
	-- "Seashell Apartments"): fixed in the text here, so the place itself needs no edit.
	for _, d in templates:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			local text = d.Text
			for _, pair in Config.MAP_SIGN_RENAMES do
				text = string.gsub(text, pair[1], pair[2])
			end
			if text ~= d.Text then
				d.Text = text
			end
		end
	end
	templates.Parent = ReplicatedStorage

	setPieces = Instance.new("Folder")
	setPieces.Name = "SetPieces"
	setPieces.Parent = workspace
end

function MapService.Start()
	if RunService:IsStudio() then
		local count = 0
		for _, d in templates:GetDescendants() do
			if d:IsA("Model") and (d:GetAttribute("Act") ~= nil) then
				count += 1
			end
		end
		print(`[MapService] {count} map templates in ReplicatedStorage.MapTemplates`)
	end
end

return MapService
