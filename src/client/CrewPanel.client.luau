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

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.52)
panel.Size = UDim2.fromOffset(380, 440)
panel.Visible = false
panel.Parent = gui
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
UiTheme.Skin(gui, panel, "Crew", "👥", function()
	panel.Visible = false
end)
UiTheme.Story(panel, "radio") -- looks like the real thing in the story (UiTheme.Story)
-- Short phone screens: the whole panel shrinks to fit (buttons stay big enough for a thumb).
local panelScale = Instance.new("UIScale")
panelScale.Parent = panel
local function fitPanel()
	local cam = workspace.CurrentCamera
	panelScale.Scale = math.clamp((if cam then cam.ViewportSize.Y else 720) / 520, 0.68, 1)
end
fitPanel()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitPanel)
end

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.Position = UDim2.fromOffset(12, 30)
list.Size = UDim2.new(1, -24, 1, -66)
list.BackgroundTransparency = 1
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollBarThickness = 4
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Position = UDim2.new(0, 8, 1, -32)
status.Size = UDim2.new(1, -16, 0, 24)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(200, 220, 235)
status.Font = Enum.Font.Gotham
status.TextScaled = true
status.Text = "👥 ➕"
status.Parent = panel

local order = 0
local BUTTON_W = 92
local function row(text: string, buttons: { { any } }?, color: Color3?)
	order += 1
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, 40)
	frame.BackgroundTransparency = 1
	frame.Parent = list
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -(if buttons then #buttons * (BUTTON_W + 4) else 0), 1, 0)
	label.BackgroundTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = color or Color3.fromRGB(235, 245, 255)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = text
	label.Parent = frame
	for i, info in buttons or {} do
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 0)
		button.Position = UDim2.new(1, -(i - 1) * (BUTTON_W + 4), 0, 2)
		button.Size = UDim2.fromOffset(BUTTON_W, 36)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = Enum.Font.GothamBold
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
	row(text, nil, Color3.fromRGB(150, 200, 230))
end

refresh = function()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	order = 0
	local now = os.clock()
	local myCrew = player:GetAttribute("CrewId")
	local leaderId = player:GetAttribute("CrewLeaderId")
	local iLead = leaderId == player.UserId

	header("👥 YOUR CREW")
	local crewCount = 0
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("CrewId") == myCrew then
			crewCount += 1
			local name = (if other.UserId == leaderId then "★ " else "") .. other.DisplayName
			local buttons = if iLead and other ~= player
				then { { "❌", function() crewRequest:FireServer("Kick", other.UserId) end, "close" } }
				else nil
			local downed = other:GetAttribute("Downed") ~= nil -- DownedService: needs help
			row(if downed then "💀 " .. name else name, buttons, if downed then Color3.fromRGB(255, 80, 70) else nil)
		end
	end
	if crewCount > 1 then
		row("", { { "🚪 Leave", function() crewRequest:FireServer("Leave") end, "close" } })
	end

	local inviterRows = false
	for inviterId, expires in pendingInvites do
		local inviter = Players:GetPlayerByUserId(inviterId)
		if inviter and expires > now then
			if not inviterRows then
				header("✉️ INVITES")
				inviterRows = true
			end
			row(inviter.DisplayName, {
				{ "❌", function() pendingInvites[inviterId] = nil; crewRequest:FireServer("Decline", inviterId) end, "close" },
				{ "✅ Join", function() pendingInvites[inviterId] = nil; crewRequest:FireServer("Accept", inviterId) end, "go" },
			})
		end
	end

	-- Everyone else: ⭐ friends first, then A to Z (brother A 2026-12-12: "friends showing first", rest "Alphabetical").
	local friendsList: { Player }, othersList: { Player } = {}, {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("CrewId") ~= myCrew then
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
			row(if tag then `{name}  {tag}` else name, nil, Color3.fromRGB(170, 175, 185))
		elseif (sentTo[other.UserId] or 0) > now then
			row(name, { { "⏳", function() end, "off" } })
		else
			row(name, { { "➕ Invite", function()
				sentTo[other.UserId] = os.clock() + Config.CREW_INVITE_SECONDS
				crewRequest:FireServer("Invite", other.UserId)
				refresh()
			end, "go" } })
		end
	end
	if #friendsList > 0 then
		header("⭐ FRIENDS")
		for _, other in friendsList do
			otherRow(other, true)
		end
	end
	if #othersList > 0 then
		header("🔤 PLAYERS")
		for _, other in othersList do
			otherRow(other, false)
		end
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
