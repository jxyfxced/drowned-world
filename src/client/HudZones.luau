--!strict
-- Where the HUD is on screen right now, so world markers keep off it (brother A 2026-12-12 phone test: the Help!,
-- home and skull markers stacked over the objectives, the health bar and the player). EdgeWarn and PlaceMarkers ask:
--   HudZones.Hit(x, y, pad) -> Rect?   -- the HUD piece under this screen point (screen pixels, inset included)
--   HudZones.CentreFade(x, y, vp) -> number  -- 0 far from the player, 1 right over the player (middle of the view)
-- The rects are the visible pieces of the always-on HUD ScreenGuis, read at most 4 times a second. Display only.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local UI = (Config :: any).UI_PHONE

local HudZones = {}

export type Rect = { x0: number, y0: number, x1: number, y1: number }

local GUIS = {
	"ObjectiveCard", "SurvivalHUD", "HudLayout", "Toolbar", "MobileHud", "Minimap", "RunGoals", "Compass", "HUD", "Shop",
	"BossBar", "BoatGauge", "TouchGui", "DodgeBadge", "TopBackpack", "OwnerTestMenu",
}

local player = Players.LocalPlayer
local rects: { Rect } = {}
local readAt = -1

local function solid(o: GuiObject): boolean
	if o.BackgroundTransparency < 0.95 then
		return true
	end
	if (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and o.TextTransparency < 0.9 then
		return true
	end
	if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.9 then
		return true
	end
	return false
end

local function collect(o: Instance, depth: number, inset: number, vp: Vector2)
	for _, c in o:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			local s = c.AbsoluteSize
			if s.X > 4 and s.Y > 4 and s.X < vp.X * 0.7 and s.Y < vp.Y * 0.7 and solid(c) then
				local p = c.AbsolutePosition
				table.insert(rects, { x0 = p.X, y0 = p.Y + inset, x1 = p.X + s.X, y1 = p.Y + s.Y + inset })
			elseif depth < 3 then
				collect(c, depth + 1, inset, vp)
			end
		end
	end
end

local function read()
	local now = os.clock()
	if now - readAt < 0.25 then
		return
	end
	readAt = now
	table.clear(rects)
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	local topInset = GuiService:GetGuiInset().Y
	for _, name in GUIS do
		local g = pg:FindFirstChild(name)
		if g and g:IsA("ScreenGui") and g.Enabled then
			collect(g, 1, if g.IgnoreGuiInset then 0 else topInset, vp)
		end
	end
end

-- The HUD piece under this point (screen pixels, from the very top of the screen), grown by `pad`.
function HudZones.Hit(x: number, y: number, pad: number?): Rect?
	read()
	local p = pad or 0
	for _, r in rects do
		if x >= r.x0 - p and x <= r.x1 + p and y >= r.y0 - p and y <= r.y1 + p then
			return r
		end
	end
	return nil
end

-- 1 over the player (the middle of the view, a little low), 0 outside the ellipse Config.UI_PHONE.CentreFade.
function HudZones.CentreFade(x: number, y: number, vp: Vector2): number
	local cf = UI.CentreFade
	local dx = (x - vp.X / 2) / (vp.X * cf.X)
	local dy = (y - vp.Y * 0.55) / (vp.Y * cf.Y)
	local d = math.sqrt(dx * dx + dy * dy)
	return math.clamp((1 - d) * 2, 0, 1) -- full fade inside half the ellipse, none at its edge
end

function HudZones.IsShort(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and cam.ViewportSize.Y < UI.ShortHeight
end

return HudZones
