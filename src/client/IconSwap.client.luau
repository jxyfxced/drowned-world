--!strict
-- Emoji out of the run UI (A-AI 2026-12-13, a/game-icons; boss: "game kinda have too many android emojis in game after
-- lobby"). Every TextLabel / TextButton on this player's screen and in billboards over things is watched; when its
-- text carries a system emoji:
--   * only emoji ("🎒")            -> our sticker icon fills the label, no text;
--   * emoji, new line, word ("✋\nDrop") -> the icon on top, the word small under it;
--   * a short centred line ("🔥 Level 3") -> the icon just in front of the words;
--   * anything else (toasts, tips)  -> the emoji are simply dropped: fewer pictures, cleaner lines.
-- The emoji stays as the fallback until the icon sheet has loaded. Not touched: the Dock (lobby), the downed screen
-- (its own builder), text boxes, and any label with attribute NoIconSwap = true or a "Pic" child (Icons.Put owns it).
-- Cheap: one Text-changed hook per label, work only when its text changes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Icons = require(Shared:WaitForChild("Icons"))

local C = Config.ICON_SWAP
if not C.Enabled then
	return
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local SKIP_GUIS = { LobbyHud = true, LobbyExtras = true, HeadphonesTip = true, Downed = true, DownedToast = true, BadgeToast = true }

local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local boundsHook: { [Instance]: RBXScriptConnection } = setmetatable({}, { __mode = "k" }) :: any
local busy: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local ourText: { [Instance]: string } = setmetatable({}, { __mode = "k" }) :: any -- the text this script wrote last

local function setText(label: TextLabel | TextButton, text: string)
	ourText[label] = text
	label.Text = text
end

local function inLobby(): boolean
	return player:GetAttribute("InLobby") == true
end

local function skipped(label: Instance): boolean
	if label:GetAttribute("NoIconSwap") == true or label:FindFirstChild("Pic") then
		return true
	end
	local gui = label:FindFirstAncestorWhichIsA("LayerCollector")
	return gui ~= nil and SKIP_GUIS[gui.Name] == true
end

-- The text split into: the emoji run at its start (as one string), and whether it has any emoji at all.
local function scan(text: string): (boolean, string, string)
	local any, leading, rest = false, {}, nil :: number?
	local ok = pcall(function()
		local startDone = false
		for pos, cp in utf8.codes(text) do
			local e = Icons.IsEmoji(cp)
			if e then
				any = true
			end
			if not startDone then
				if e then
					table.insert(leading, utf8.char(cp))
				elseif cp == 32 then
					-- spaces between leading emoji
				else
					startDone = true
					rest = pos
				end
			end
		end
	end)
	if not ok then
		return false, "", text
	end
	return any, table.concat(leading), if rest then text:sub(rest) else ""
end

-- The first emoji in `run` that has an icon.
local function iconOf(run: string): string?
	local ok, found = pcall(function()
		local cur = ""
		for _, cp in utf8.codes(run) do
			if cp == 0xFE0F or cp == 0x200D then
				continue
			end
			cur = utf8.char(cp)
			local name = Icons.Name(cur)
			if name then
				return name
			end
		end
		return nil
	end)
	return if ok then found else nil
end

local function pic(label: GuiObject): ImageLabel
	local p = label:FindFirstChild("SwapPic") :: ImageLabel?
	if p then
		return p
	end
	local made = Instance.new("ImageLabel")
	made.Name = "SwapPic"
	made.BackgroundTransparency = 1
	made.ScaleType = Enum.ScaleType.Fit
	made.ZIndex = label.ZIndex + 1
	made.Parent = label
	return made
end

local function word(label: TextLabel | TextButton): TextLabel
	local w = label:FindFirstChild("SwapWord") :: TextLabel?
	if w then
		return w
	end
	local made = Instance.new("TextLabel")
	made.Name = "SwapWord"
	made:SetAttribute("NoIconSwap", true)
	made.BackgroundTransparency = 1
	made.AnchorPoint = Vector2.new(0.5, 1)
	made.Position = UDim2.new(0.5, 0, 1, -2)
	made.Size = UDim2.fromScale(0.92, 0.32)
	made.TextScaled = true
	made.ZIndex = label.ZIndex + 1
	made.Parent = label
	return made
end

local function clear(label: GuiObject)
	local p = label:FindFirstChild("SwapPic")
	if p then
		(p :: ImageLabel).Visible = false
	end
	local w = label:FindFirstChild("SwapWord")
	if w then
		(w :: TextLabel).Visible = false
	end
	local hook = boundsHook[label]
	if hook then
		hook:Disconnect()
		boundsHook[label] = nil
	end
end

local process: (label: TextLabel | TextButton) -> ()

-- Shows the icon; true when the sheet is ready (the label's emoji text can go).
local function showIcon(label: TextLabel | TextButton, name: string): (ImageLabel, boolean)
	local p = pic(label)
	Icons.Set(p, name)
	p.Visible = true
	if not p.IsLoaded and not p:GetAttribute("Hooked") then
		p:SetAttribute("Hooked", true)
		p:GetPropertyChangedSignal("IsLoaded"):Connect(function()
			if p.IsLoaded and label.Parent then
				process(label)
			end
		end)
	end
	-- Both sheets are Approved, so the swap happens right away (waiting for IsLoaded left hidden or slow labels
	-- half done). Config.ICON_SWAP.WaitForLoad = true brings back "emoji until the picture shows".
	return p, (not C.WaitForLoad) or p.IsLoaded
end

local function placeInline(label: TextLabel | TextButton)
	local p = label:FindFirstChild("SwapPic") :: ImageLabel?
	if not p then
		return
	end
	local tb = label.TextBounds
	local h = math.max(tb.Y, 12)
	local size = math.floor(h * 1.15)
	p.AnchorPoint = Vector2.new(1, 0.5)
	p.Size = UDim2.fromOffset(size, size)
	p.Position = UDim2.new(0.5, -tb.X / 2 - 3, 0.5, 0)
end

process = function(label: TextLabel | TextButton)
	if busy[label] or inLobby() or skipped(label) then
		return
	end
	local text = label.Text
	if ourText[label] == text then
		return -- our own write coming back
	end
	ourText[label] = nil
	local any, lead, rest = scan(text)
	if not any then
		if text ~= "" then
			clear(label)
		end
		return
	end
	busy[label] = true
	local stripped = Icons.Strip(text)
	local name = iconOf(if lead ~= "" then lead else text)
	if stripped == "" then
		-- only emoji: the icon fills the label
		if name then
			local p, ready = showIcon(label, name)
			p.AnchorPoint = Vector2.new(0.5, 0.5)
			p.Position = UDim2.fromScale(0.5, 0.5)
			p.Size = UDim2.fromScale(0.9, 0.9)
			local w = label:FindFirstChild("SwapWord")
			if w then
				(w :: TextLabel).Visible = false
			end
			if ready then
				setText(label, "")
			end
		end
	elseif lead ~= "" and name and rest:sub(1, 1) == "\n" then
		-- "✋\nDrop": icon on top, the word small under it
		local p, ready = showIcon(label, name)
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.Position = UDim2.new(0.5, 0, 0.04, 0)
		p.Size = UDim2.fromScale(0.62, 0.6)
		if ready then
			local w = word(label)
			w.Text = Icons.Strip(rest)
			w.Font = label.Font
			w.TextColor3 = label.TextColor3
			w.TextStrokeColor3 = label.TextStrokeColor3
			w.TextStrokeTransparency = label.TextStrokeTransparency
			w.Visible = true
			setText(label, "")
		end
	elseif lead ~= "" and name and label.TextXAlignment == Enum.TextXAlignment.Center
		and not stripped:find("\n") and utf8.len(stripped) ~= nil and (utf8.len(stripped) :: number) <= C.InlineMaxChars then
		-- a short centred line: the icon in front of the words
		local _, ready = showIcon(label, name)
		if ready then
			setText(label, stripped)
			if not boundsHook[label] then
				boundsHook[label] = label:GetPropertyChangedSignal("TextBounds"):Connect(function()
					placeInline(label)
				end)
			end
			placeInline(label)
		else
			placeInline(label)
		end
	else
		clear(label)
		setText(label, stripped)
	end
	busy[label] = false
end

local function watch(label: Instance)
	if watched[label] or not (label:IsA("TextLabel") or label:IsA("TextButton")) then
		return
	end
	watched[label] = true
	local l = label :: TextLabel
	l:GetPropertyChangedSignal("Text"):Connect(function()
		process(l)
	end)
	process(l)
end

local function watchTree(root: Instance)
	for _, d in root:GetDescendants() do
		watch(d)
	end
end

playerGui.DescendantAdded:Connect(watch)
watchTree(playerGui)

-- Billboards over players and objects that live in the world (BillboardGuis parented to parts).
local function watchBillboard(g: Instance)
	if g:IsA("BillboardGui") or g:IsA("SurfaceGui") then
		if g:GetAttribute("IconSwapWatched") then
			return
		end
		g:SetAttribute("IconSwapWatched", true)
		g.DescendantAdded:Connect(watch)
		watchTree(g)
	end
end
workspace.DescendantAdded:Connect(watchBillboard)
task.defer(function()
	for i, d in workspace:GetDescendants() do
		watchBillboard(d)
		if i % 4000 == 0 then
			task.wait() -- a big map: spread the first look over a few frames
		end
	end
end)

-- Leaving the Dock: everything that waited while in the lobby gets its icons now.
player:GetAttributeChangedSignal("InLobby"):Connect(function()
	if not inLobby() then
		for label in watched do
			if label.Parent then
				process(label :: any)
			end
		end
	end
end)
