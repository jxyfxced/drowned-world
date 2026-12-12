--!strict
-- Crew panel (design.md §8: Crew on key P, the 👥 button). Crews only by invite + accept (brother A 2026-12-12):
--   * the panel: your crew, invites to you (✅ / ❌), then everyone else: ⭐ friends first, the rest A to Z, each with
--     a big ➕ button (only when the server would allow it: same place, they have no crew yet);
--   * a 👥 Crew icon on the Dock (the run HUD's 👥 is hidden there), so you crew up before you sail;
--   * an invite card when someone invites you: their face, name, ✅ / ❌;
--   * in a dome during the countdown, "👋 Friend here!" when a Roblox friend waits in the same dome (LobbyService
--     "DomeFriends"): ➕ Invite (one friend) or ➕ All / 👆 Pick (2+ friends), ✖ to hide.
-- Phone: big buttons; PC: P; controller: Roblox's Select pointer reaches every button, B closes the panel.
-- Only sends requests; CrewService on the server decides. Final art: docs/art-needed.md.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local crewRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CrewRequest") :: RemoteEvent

local pendingInvites: { [number]: number } = {} -- inviter UserId -> os.clock() when the invite runs out
local sentTo: { [number]: number } = {} -- invited UserId -> os.clock() when our invite runs out (shows ⏳)
local refresh: () -> () -- below

local gui = Instance.new("ScreenGui")
gui.Name = "CrewPanel"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- The panel: a dock board for your crew (brother A 2026-12-12: "a plain dark box with YOUR CREW, one name and PLAY,
-- mostly empty. Make it look full and alive without adding settings"). No new options, only looks:
--   * a waving crew flag with the crew's name ("Sam's Crew") and how many are aboard;
--   * one seat card per crew place (Config.CREW_SIZE): your crewmates' faces (Roblox head shots), ★ on the leader,
--     a gentle bob; empty seats are friendly "➕ Invite" seats that pulse (a tap shows who you can invite below);
--   * under the seats: invites to you, then ⭐ friends and everyone else, each with their face and one big ➕.
local TweenService = game:GetService("TweenService")
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local INK = Color3.fromRGB(58, 34, 16)
local CREAM = Color3.fromRGB(255, 248, 230)
local SEAT_W, SEAT_H, SEAT_GAP = 84, 118, 8
local SEATS = math.max(2, Config.CREW_SIZE)
local PANEL_W = SEATS * SEAT_W + (SEATS - 1) * SEAT_GAP + 40

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.52)
panel.Size = UDim2.fromOffset(PANEL_W, 372)
panel.Visible = false
panel.Parent = gui
UiTheme.Skin(gui, panel, "Crew", "👥", function()
	panel.Visible = false
end)
UiTheme.Story(panel, "wood") -- the Dock's planks (UiTheme.Story); bright cards on it

local function round(o: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(0.5, 0)
	c.Parent = o
end

local function headshot(parent: Instance, userId: number, size: number, pos: UDim2): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Face"
	img.AnchorPoint = Vector2.new(0.5, 0)
	img.Position = pos
	img.Size = UDim2.fromOffset(size, size)
	img.BackgroundColor3 = Color3.fromRGB(150, 210, 240)
	img.Parent = parent
	round(img)
	UiTheme.Outline(img, INK, 3)
	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and img.Parent then
			img.Image = content
		end
	end)
	return img
end

local function word(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3?, textSize: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Font = UiTheme.TITLE_FONT
	t.TextScaled = textSize == nil
	if textSize then
		t.TextSize = textSize
	end
	t.TextColor3 = color or INK
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Text = text
	t.Parent = parent
	return t
end

-- The crew flag: a gold pennant across the top, waving a little.
local flagHolder = Instance.new("Frame")
flagHolder.Name = "Flag"
flagHolder.BackgroundTransparency = 1
flagHolder.Position = UDim2.fromOffset(20, 28)
flagHolder.Size = UDim2.new(1, -40, 0, 48)
flagHolder.Parent = panel
local flag = Instance.new("Frame")
flag.Name = "Banner"
flag.AnchorPoint = Vector2.new(0, 0.5)
flag.Position = UDim2.fromScale(0, 0.5)
flag.Size = UDim2.new(1, -96, 1, 0)
flag.Parent = flagHolder
UiTheme.Gloss(flag, Color3.fromRGB(80, 190, 240), Color3.fromRGB(30, 120, 200))
UiTheme.Outline(flag, INK, 3)
round(flag, 10)
local flagText = word(flag, "", UDim2.fromOffset(12, 4), UDim2.new(1, -24, 1, -8), Color3.new(1, 1, 1))
UiTheme.Text(flagText, nil, 3)
flagText.TextScaled = true
local countChip = Instance.new("TextLabel")
countChip.Name = "Count"
countChip.AnchorPoint = Vector2.new(1, 0.5)
countChip.Position = UDim2.fromScale(1, 0.5)
countChip.Size = UDim2.fromOffset(86, 40)
countChip.Text = ""
countChip.Parent = flagHolder
UiTheme.Gloss(countChip, UiTheme.KINDS.main[1], UiTheme.KINDS.main[2])
UiTheme.Outline(countChip, UiTheme.KINDS.main[3], 3)
round(countChip, 12)
UiTheme.Text(countChip, 24)

-- The seat row.
local seatRow = Instance.new("Frame")
seatRow.Name = "Seats"
seatRow.BackgroundTransparency = 1
seatRow.Position = UDim2.fromOffset(20, 86)
seatRow.Size = UDim2.new(1, -40, 0, SEAT_H)
seatRow.Parent = panel

-- Who you can invite: a list under the seats.
local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.Position = UDim2.fromOffset(20, 86 + SEAT_H + 12)
list.Size = UDim2.new(1, -40, 1, -(86 + SEAT_H + 12) - 40)
list.BackgroundColor3 = Color3.fromRGB(90, 56, 30)
list.BackgroundTransparency = 0.35
list.BorderSizePixel = 0
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollBarThickness = 6
list.Parent = panel
round(list, 12)
local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 6)
listPad.PaddingBottom = UDim.new(0, 6)
listPad.PaddingLeft = UDim.new(0, 8)
listPad.PaddingRight = UDim.new(0, 8)
listPad.Parent = list
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Position = UDim2.new(0, 20, 1, -36)
status.Size = UDim2.new(1, -40, 0, 26)
status.BackgroundTransparency = 1
status.TextColor3 = CREAM
status.Font = UiTheme.TITLE_FONT
status.TextScaled = true
status.Text = ""
status.Parent = panel
UiTheme.Text(status, nil, 2)
status.TextScaled = true

local order = 0
local BUTTON_W = 104
local function row(text: string, buttons: { { any } }?, color: Color3?, userId: number?)
	order += 1
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, if userId then 44 else 26)
	frame.BackgroundColor3 = CREAM
	frame.BackgroundTransparency = if userId then 0 else 1
	frame.Parent = list
	if userId then
		round(frame, 12)
		headshot(frame, userId, 36, UDim2.fromOffset(24, 4))
	end
	local x = if userId then 50 else 4
	local label = word(frame, text, UDim2.fromOffset(x, 0), UDim2.new(1, -(x + (if buttons then #buttons * (BUTTON_W + 6) else 0)), 1, 0),
		color or (if userId then INK else CREAM))
	label.TextXAlignment = Enum.TextXAlignment.Left
	if not userId then
		UiTheme.Text(label, nil, 2)
		label.TextScaled = true
		label.TextColor3 = color or UiTheme.EDGE
	end
	for i, info in buttons or {} do
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -4 - (i - 1) * (BUTTON_W + 6), 0.5, 0)
		button.Size = UDim2.fromOffset(BUTTON_W, 36)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = UiTheme.TITLE_FONT
		button.TextScaled = true
		button.Text = info[1]
		button.Selectable = true
		button.Activated:Connect(info[2])
		button.Parent = frame
		UiTheme.Chunky(button, info[3] or "info")
	end
end

-- Roblox friends (for the order only; the server checks friends itself where it matters). Asked once each.
local friendOf: { [number]: boolean } = {}
local askingFriend: { [number]: boolean } = {}
local function isFriend(other: Player): boolean
	local known = friendOf[other.UserId]
	if known ~= nil then
		return known
	end
	if not askingFriend[other.UserId] then
		askingFriend[other.UserId] = true
		task.spawn(function()
			local ok, yes = pcall(player.IsFriendsWith, player, other.UserId)
			friendOf[other.UserId] = ok and yes == true
			if panel.Visible then
				refresh()
			end
		end)
	end
	return false
end

local function crewSizeOf(p: Player): number
	local id = p:GetAttribute("CrewId")
	local n = 0
	for _, other in Players:GetPlayers() do
		if id ~= nil and other:GetAttribute("CrewId") == id then
			n += 1
		end
	end
	return n
end

-- Would the server take this invite? (Same rules as CrewService; it still decides.)
local function canInvite(other: Player): (boolean, string?)
	local here, there = player:GetAttribute("InLobby") == true, other:GetAttribute("InLobby") == true
	if here ~= there then
		return false, if there then "🏝️" else "⛵"
	end
	if not here then
		local before = Config.CREW_INVITES.InviteBeforeDay
		local mine, theirs = player:GetAttribute("RunDay"), other:GetAttribute("RunDay")
		if (typeof(mine) == "number" and mine >= before) or (typeof(theirs) == "number" and theirs >= before) then
			return false, nil
		end
	end
	if crewSizeOf(other) > 1 then
		return false, "👥"
	end
	return true, nil
end

local function header(text: string)
	row(text, nil, nil, nil)
end

-- Seat cards (rebuilt on each refresh; the bob and the pulse run while the panel is open).
type Seat = { frame: Frame, filled: boolean, phase: number }
local seats: { Seat } = {}
local seen: { [number]: boolean } = {} -- members already shown: a new one pops in
local function seatCard(i: number, member: Player?, leaderId: any, iLead: boolean)
	local f = Instance.new("Frame")
	f.Name = "Seat" .. i
	f.Position = UDim2.fromOffset((i - 1) * (SEAT_W + SEAT_GAP), 0)
	f.Size = UDim2.fromOffset(SEAT_W, SEAT_H)
	f.Parent = seatRow
	round(f, 14)
	local scale = Instance.new("UIScale")
	scale.Parent = f
	if member then
		f.BackgroundColor3 = CREAM
		UiTheme.Outline(f, INK, 3)
		local downed = member:GetAttribute("Downed") ~= nil -- DownedService: needs help
		local face = headshot(f, member.UserId, 62, UDim2.new(0.5, 0, 0, 10))
		if downed then
			face.ImageTransparency = 0.5
			word(face, "💀", UDim2.fromScale(0.15, 0.15), UDim2.fromScale(0.7, 0.7))
		end
		local name = word(f, member.DisplayName, UDim2.new(0, 4, 0, 76), UDim2.new(1, -8, 0, 20),
			if downed then Color3.fromRGB(200, 40, 40) else INK)
		name.TextScaled = true
		local tag = word(f, if member == player then "YOU" else "", UDim2.new(0, 4, 0, 96), UDim2.new(1, -8, 0, 16), Color3.fromRGB(40, 140, 70))
		tag.TextScaled = true
		if member.UserId == leaderId then -- the captain's star
			local star = word(f, "★", UDim2.new(1, -26, 0, -8), UDim2.fromOffset(32, 32), Color3.fromRGB(255, 200, 40))
			UiTheme.Text(star, nil, 3)
			star.TextColor3 = Color3.fromRGB(255, 205, 50)
			star.TextScaled = true
		end
		if iLead and member ~= player then
			local kick = Instance.new("TextButton")
			kick.AnchorPoint = Vector2.new(0.5, 0.5)
			kick.Position = UDim2.new(0, 6, 0, 6)
			kick.Size = UDim2.fromOffset(30, 30)
			kick.Text = "✖"
			kick.Font = Enum.Font.GothamBlack
			kick.TextScaled = true
			kick.Parent = f
			UiTheme.Chunky(kick, "close")
			kick.Font = Enum.Font.GothamBlack
			round(kick)
			kick.Activated:Connect(function()
				crewRequest:FireServer("Kick", member.UserId)
			end)
		end
		if not seen[member.UserId] then -- a new crewmate pops in
			seen[member.UserId] = true
			scale.Scale = 0.4
			TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	else
		-- a friendly empty seat: tap it to see who you can invite
		f.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		f.BackgroundTransparency = 0.82
		local edge = UiTheme.Outline(f, CREAM, 3)
		edge.Transparency = 0.25
		local plus = word(f, "➕", UDim2.new(0.5, -24, 0, 18), UDim2.fromOffset(48, 48), CREAM)
		plus.Name = "Plus"
		local inviteWord = word(f, "Invite", UDim2.new(0, 4, 0, 76), UDim2.new(1, -8, 0, 22), CREAM)
		UiTheme.Text(inviteWord, nil, 2)
		inviteWord.TextScaled = true
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.BackgroundTransparency = 1
		tap.Size = UDim2.fromScale(1, 1)
		tap.Text = ""
		tap.Parent = f
		tap.Activated:Connect(function()
			list.CanvasPosition = Vector2.zero
			TweenService:Create(list, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true),
				{ BackgroundTransparency = 0 }):Play()
			if #Players:GetPlayers() <= crewSizeOf(player) then
				status.Text = "👋 No one else here yet"
			end
		end)
	end
	table.insert(seats, { frame = f, filled = member ~= nil, phase = i * 0.9 })
end

-- Bob the faces, pulse the empty seats, wave the flag (only while the panel is open).
task.spawn(function()
	local t = 0
	while true do
		local dt = task.wait(if panel.Visible then 0 else 0.3)
		if panel.Visible then
			t += dt
			flag.Rotation = math.sin(t * 1.6) * 1.2
			for _, s in seats do
				if s.frame.Parent then
					if s.filled then
						s.frame.Position = UDim2.fromOffset(s.frame.Position.X.Offset, math.floor(math.sin(t * 2 + s.phase) * 2.5 + 0.5))
					else
						local plus = s.frame:FindFirstChild("Plus") :: TextLabel?
						if plus then
							plus.TextTransparency = 0.25 + 0.25 * (0.5 + 0.5 * math.sin(t * 3 + s.phase))
						end
					end
				end
			end
		end
	end
end)

refresh = function()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for _, child in seatRow:GetChildren() do
		child:Destroy()
	end
	table.clear(seats)
	order = 0
	local now = os.clock()
	local myCrew = player:GetAttribute("CrewId")
	local leaderId = player:GetAttribute("CrewLeaderId")
	local iLead = leaderId == player.UserId

	-- the crew: leader first, then you, then the rest A to Z
	local members: { Player } = {}
	for _, other in Players:GetPlayers() do
		if other == player or (myCrew ~= nil and other:GetAttribute("CrewId") == myCrew) then
			table.insert(members, other)
		end
	end
	table.sort(members, function(a, b)
		if (a.UserId == leaderId) ~= (b.UserId == leaderId) then
			return a.UserId == leaderId
		end
		if (a == player) ~= (b == player) then
			return a == player
		end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	local leader = Players:GetPlayerByUserId(if typeof(leaderId) == "number" then leaderId else 0) or members[1] or player
	flagText.Text = `⛵ {leader.DisplayName}'s Crew`
	countChip.Text = `{#members}/{SEATS}`
	for i = 1, SEATS do
		seatCard(i, members[i], if typeof(leaderId) == "number" then leaderId else player.UserId, iLead)
	end
	if #members > 1 then
		row("", { { "🚪 Leave", function() crewRequest:FireServer("Leave") end, "close" } })
	end

	local inviterRows = false
	for inviterId, expires in pendingInvites do
		local inviter = Players:GetPlayerByUserId(inviterId)
		if inviter and expires > now then
			if not inviterRows then
				header("✉️ Invites")
				inviterRows = true
			end
			row(inviter.DisplayName, {
				{ "❌", function() pendingInvites[inviterId] = nil; crewRequest:FireServer("Decline", inviterId) end, "close" },
				{ "✅ Join", function() pendingInvites[inviterId] = nil; crewRequest:FireServer("Accept", inviterId) end, "go" },
			}, nil, inviterId)
		end
	end

	-- Everyone else: ⭐ friends first, then A to Z (brother A 2026-12-12: "friends showing first", rest "Alphabetical").
	local friendsList: { Player }, othersList: { Player } = {}, {}
	for _, other in Players:GetPlayers() do
		if other ~= player and (myCrew == nil or other:GetAttribute("CrewId") ~= myCrew) then
			table.insert(if isFriend(other) then friendsList else othersList, other)
		end
	end
	local function byName(a: Player, b: Player): boolean
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end
	table.sort(friendsList, byName)
	table.sort(othersList, byName)
	local function otherRow(other: Player, star: boolean)
		local name = (if star then "⭐ " else "") .. other.DisplayName
		local ok, tag = canInvite(other)
		if not ok then
			row(if tag then `{name}  {tag}` else name, nil, Color3.fromRGB(130, 110, 90), other.UserId)
		elseif (sentTo[other.UserId] or 0) > now then
			row(name, { { "⏳", function() end, "off" } }, nil, other.UserId)
		else
			row(name, { { "➕ Invite", function()
				sentTo[other.UserId] = os.clock() + Config.CREW_INVITE_SECONDS
				crewRequest:FireServer("Invite", other.UserId)
				refresh()
			end, "go" } }, nil, other.UserId)
		end
	end
	if #friendsList > 0 then
		header("⭐ Friends")
		for _, other in friendsList do
			otherRow(other, true)
		end
	end
	if #othersList > 0 then
		header("👋 Players here")
		for _, other in othersList do
			otherRow(other, false)
		end
	end
	if #friendsList + #othersList == 0 and not inviterRows then
		header("👋 Friends who join show up here")
	end
end

local function watch(other: Player)
	other:GetAttributeChangedSignal("CrewId"):Connect(refresh)
	other:GetAttributeChangedSignal("CrewLeaderId"):Connect(refresh)
end
for _, other in Players:GetPlayers() do
	watch(other)
end
Players.PlayerAdded:Connect(function(other)
	watch(other)
	refresh()
end)
Players.PlayerRemoving:Connect(function(other)
	pendingInvites[other.UserId] = nil
	task.defer(refresh)
end)

local showInviteCard: (number) -> () -- below

-- Short, kid-friendly answers to a request that didn't work (CrewService reasons).
local REASON_TEXT: { [string]: string } = {
	["has a crew"] = "👥 Has a crew",
	["crew full"] = "👥 Crew full",
	["too late"] = "⌛ Too late",
	["not together"] = "⛵ Not here",
	["already invited"] = "⏳ Wait",
	["too fast"] = "⏳ Wait",
	["too many"] = "⏳ Wait",
	["invite expired"] = "⌛ Too late",
	["no invite"] = "⌛ Too late",
	["no friends here"] = "👋 No friends here",
}

crewRequest.OnClientEvent:Connect(function(action: string, a: any, reason: any)
	if action == "Crewed" then
		return -- CrewCheer.client.luau celebrates; the CrewId change refreshes the list
	elseif action == "Invited" and typeof(a) == "number" then
		pendingInvites[a] = os.clock() + Config.CREW_INVITE_SECONDS
		local inviter = Players:GetPlayerByUserId(a)
		status.Text = `✉️ {if inviter then inviter.DisplayName else "?"}`
		showInviteCard(a)
	elseif action == "Declined" and typeof(a) == "number" then
		sentTo[a] = nil
		local other = Players:GetPlayerByUserId(a)
		status.Text = `❌ {if other then other.DisplayName else "?"}`
	elseif a == true then
		status.Text = if action == "Invite" or action == "InviteFriends" then "✉️ Sent!" else "✅"
	else
		status.Text = REASON_TEXT[tostring(reason)] or "❌"
		if action == "Invite" then
			table.clear(sentTo) -- show ➕ again where the server said no
		end
	end
	refresh()
end)

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		refresh()
	end
end
HudBus.Register("Crew", toggle)
-- A crewmate going down (or back up) shows at once while the panel is open.
local function watchDowned(other: Player)
	other:GetAttributeChangedSignal("Downed"):Connect(function()
		if panel.Visible then
			refresh()
		end
	end)
end
Players.PlayerAdded:Connect(watchDowned)
for _, other in Players:GetPlayers() do
	watchDowned(other)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.P then
		toggle()
	end
end)

refresh()

-- Controller: B / ○ closes the panel (even when it was opened by a tap or the Select pointer).
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonB and panel.Visible then
		panel.Visible = false
		local sel = GuiService.SelectedObject
		if sel and sel:IsDescendantOf(panel) then
			GuiService.SelectedObject = nil
		end
	end
end)

-- Cards (invite to you, friend in your dome): top middle, under the Dock title -------------------------------------

local cards = Instance.new("Frame")
cards.Name = "Cards"
cards.AnchorPoint = Vector2.new(0.5, 0)
cards.Position = UDim2.new(0.5, 0, 0, 76)
cards.Size = UDim2.fromOffset(380, 300)
cards.BackgroundTransparency = 1
cards.Parent = gui
local cardLayout = Instance.new("UIListLayout")
cardLayout.Padding = UDim.new(0, 8)
cardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
cardLayout.Parent = cards
local cardScale = Instance.new("UIScale")
cardScale.Parent = cards
local function fitCards()
	local cam = workspace.CurrentCamera
	cardScale.Scale = math.clamp((if cam then cam.ViewportSize.Y else 720) / 560, 0.62, 1)
end
fitCards()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitCards)
end

local function face(parent: Instance, userId: number, x: number, size: number)
	local img = Instance.new("ImageLabel")
	img.Position = UDim2.fromOffset(x, 8)
	img.Size = UDim2.fromOffset(size, size)
	img.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
	img.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = img
	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok and img.Parent then
			img.Image = content
		end
	end)
end

local function card(name: string, orderNo: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = orderNo
	f.Size = UDim2.fromOffset(380, 132)
	f.BackgroundColor3 = UiTheme.BODY
	f.Visible = false
	f.Parent = cards
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 18)
	c.Parent = f
	UiTheme.Outline(f, UiTheme.EDGE, 3)
	return f
end

local function cardText(parent: Instance, text: string, x: number, y: number, w: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, 32)
	t.BackgroundTransparency = 1
	t.Font = UiTheme.TITLE_FONT
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = UiTheme.TEXT
	t.Text = text
	t.Parent = parent
	return t
end

local function cardButton(parent: Instance, text: string, x: number, w: number, kind: string, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.fromOffset(x, 84)
	b.Size = UDim2.fromOffset(w, 40)
	b.Font = UiTheme.TITLE_FONT
	b.TextScaled = true
	b.TextColor3 = UiTheme.TEXT
	b.Text = text
	b.Selectable = true
	b.Parent = parent
	UiTheme.Chunky(b, kind)
	b.Activated:Connect(fn)
	return b
end

-- Someone invited you: their face, name, ✅ Join / ❌. Gone when it runs out (Config.CREW_INVITE_SECONDS).
local inviteCard = card("InviteCard", 1)
local inviteFrom = 0
local inviteBits: { Instance } = {}
showInviteCard = function(inviterId: number)
	local inviter = Players:GetPlayerByUserId(inviterId)
	if not inviter then
		return
	end
	for _, b in inviteBits do
		b:Destroy()
	end
	inviteBits = {}
	inviteFrom = inviterId
	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundTransparency = 1
	box.Parent = inviteCard
	table.insert(inviteBits, box)
	face(box, inviterId, 12, 68)
	cardText(box, inviter.DisplayName, 92, 10, 276)
	cardText(box, "👥 Join my crew?", 92, 44, 276).TextColor3 = UiTheme.EDGE
	local function answer(action: string)
		pendingInvites[inviterId] = nil
		crewRequest:FireServer(action, inviterId)
		inviteCard.Visible = false
	end
	cardButton(box, "✅ Join", 92, 150, "go", function()
		answer("Accept")
	end)
	cardButton(box, "❌", 252, 116, "close", function()
		answer("Decline")
	end)
	inviteCard.Visible = true
	local expires = pendingInvites[inviterId] or (os.clock() + Config.CREW_INVITE_SECONDS)
	task.delay(math.max(0, expires - os.clock()), function()
		if inviteFrom == inviterId and inviteCard.Visible and (pendingInvites[inviterId] or 0) <= os.clock() then
			inviteCard.Visible = false
			pendingInvites[inviterId] = nil
			refresh()
		end
	end)
end
-- Joined a crew: any invite card left is old news.
player:GetAttributeChangedSignal("CrewId"):Connect(function()
	inviteCard.Visible = false
end)

-- 👋 Friend here! (LobbyService "DomeFriends" = "id,id"): one friend -> ➕ Invite; 2+ -> ➕ All / 👆 Pick; ✖ hides
-- it until the set of friends changes.
local domeCard = card("DomeFriendsCard", 2)
local dismissed: string? = nil
local function showDome()
	for _, c in domeCard:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local value = player:GetAttribute("DomeFriends")
	local ids: { number } = {}
	if typeof(value) == "string" and Config.CREW_INVITES.DomePrompt then
		for part in string.gmatch(value, "%d+") do
			local id = tonumber(part)
			if id and Players:GetPlayerByUserId(id) then
				table.insert(ids, id)
			end
		end
	end
	if #ids == 0 or value == dismissed or player:GetAttribute("InLobby") ~= true then
		domeCard.Visible = false
		return
	end
	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundTransparency = 1
	box.Parent = domeCard
	for i = 1, math.min(#ids, 3) do
		face(box, ids[i], 12 + (i - 1) * 26, 52)
	end
	local first = Players:GetPlayerByUserId(ids[1])
	local x = 12 + math.min(#ids, 3) * 26 + 32
	cardText(box, if #ids == 1 then "👋 Friend here!" else `👋 {#ids} friends here!`, x, 10, 368 - x)
	local names = if #ids == 1 and first then first.DisplayName else `{if first then first.DisplayName else "?"} +{#ids - 1}`
	cardText(box, names, x, 44, 368 - x).TextColor3 = UiTheme.EDGE
	local function hide()
		dismissed = value :: string
		domeCard.Visible = false
	end
	if #ids == 1 then
		cardButton(box, "➕ Invite", 12, 230, "go", function()
			sentTo[ids[1]] = os.clock() + Config.CREW_INVITE_SECONDS
			crewRequest:FireServer("Invite", ids[1])
			hide()
		end)
	else
		cardButton(box, "➕ All", 12, 140, "go", function()
			crewRequest:FireServer("InviteFriends")
			hide()
		end)
		cardButton(box, "👆 Pick", 158, 90, "info", function()
			hide()
			panel.Visible = true
			refresh()
		end)
	end
	cardButton(box, "✖", 296, 72, "off", hide)
	domeCard.Visible = true
end
player:GetAttributeChangedSignal("DomeFriends"):Connect(showDome)
player:GetAttributeChangedSignal("InLobby"):Connect(showDome)
showDome()

-- 👥 Crew icon on the Dock (the run HUD and its 👥 are hidden there): tap it to invite before you sail. Left side,
-- clear of the chat corner, the Dock's right-hand buttons and the thumbstick.
local dockIcon = Instance.new("TextButton")
dockIcon.Name = "DockCrewButton"
dockIcon.AnchorPoint = Vector2.new(0, 0.5)
dockIcon.Position = UDim2.new(0, 14, 0.42, 0)
dockIcon.Size = UDim2.fromOffset(80, 80)
dockIcon.Text = ""
dockIcon.Selectable = true
dockIcon.Parent = gui
UiTheme.IconButton(dockIcon)
-- Stack it right above the Classes button whatever the screen (on a phone the two overlapped, 2026-12-12).
task.spawn(function()
	local lobbyHud = player:WaitForChild("PlayerGui"):WaitForChild("LobbyHud", 30)
	local job = lobbyHud and lobbyHud:WaitForChild("Job", 30) :: GuiObject?
	if not job then
		return
	end
	local inset = game:GetService("GuiService"):GetGuiInset().Y
	local function place()
		-- in screen pixels: a gui that keeps the top bar inset starts `inset` lower
		local jobTop = job.AbsolutePosition.Y + (if (lobbyHud :: any).IgnoreGuiInset then 0 else inset)
		local top = jobTop - (if (gui :: any).IgnoreGuiInset then 0 else inset)
		local h = dockIcon.AbsoluteSize.Y
		dockIcon.AnchorPoint = Vector2.new(0, 1)
		dockIcon.Position = UDim2.new(0, 14, 0, math.max(h + 4, top - 10))
	end
	while dockIcon.Parent do -- cheap: the Classes button moves with the phone layout and the HUD scale
		if dockIcon.Visible then
			place()
		end
		task.wait(0.5)
	end
end)
local dockPic = Instance.new("TextLabel")
dockPic.BackgroundTransparency = 1
dockPic.Position = UDim2.fromScale(0.12, 0.02)
dockPic.Size = UDim2.fromScale(0.76, 0.64)
dockPic.TextScaled = true
dockPic.Text = "👥"
dockPic.Parent = dockIcon
Icons.Put(dockPic, "👥", 0)
local dockWord = Instance.new("TextLabel")
dockWord.BackgroundTransparency = 1
dockWord.Position = UDim2.fromScale(0, 0.68)
dockWord.Size = UDim2.fromScale(1, 0.3)
dockWord.Text = "Crew"
dockWord.Parent = dockIcon
UiTheme.Word(dockWord)
dockIcon.Activated:Connect(toggle)
local function showDockIcon()
	dockIcon.Visible = player:GetAttribute("InLobby") == true
end
player:GetAttributeChangedSignal("InLobby"):Connect(showDockIcon)
showDockIcon()
