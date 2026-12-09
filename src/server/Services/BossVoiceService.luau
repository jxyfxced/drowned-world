--!strict
-- Boss voices (A-AI 2026-12-09; lines in src/shared/BossVoices.luau, story docs/story.md §4a).
--   BossVoiceService.Say(bossKey, moment, at: BasePart, listeners: { Player }?)
-- moment = "Wake" | "Attack" | "Hurt" | "Low" | "Comeback" | "Beaten" | "PlayerDown". Picks a line (the last one is rare), keeps a
-- gap between lines (Wake and Beaten always speak), and sends Remotes.BossVoice to listeners (default: everyone within
-- BossVoices.Hear). "Wake" waits until those players' cutscene is over. The client speaks it and shows a caption.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossVoices = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossVoices"))

local BossVoiceService = {}

local remote: RemoteEvent? = nil
local lastSaid: { [BasePart]: number } = {}

local function near(at: BasePart): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - at.Position).Magnitude <= BossVoices.Hear then
			table.insert(list, p)
		end
	end
	return list
end

function BossVoiceService.Say(bossKey: string, moment: string, at: BasePart, listeners: { Player }?)
	local boss = BossVoices.Bosses[bossKey]
	local lines = boss and boss.Lines[moment]
	if not boss or not lines or #lines == 0 or not at.Parent then
		return
	end
	local forced = moment == "Wake" or moment == "Beaten" or moment == "Comeback"
	local now = os.clock()
	if not forced then
		if now - (lastSaid[at] or 0) < BossVoices.MinGap then
			return
		end
		if moment == "Hurt" and math.random() > BossVoices.HurtChance then
			return
		end
	end
	if lastSaid[at] == nil then
		at.Destroying:Once(function()
			lastSaid[at] = nil
		end)
	end
	lastSaid[at] = now
	local line = BossVoices.Pick(lines)
	task.spawn(function()
		local who = listeners or near(at)
		if moment == "Wake" then
			-- Wait for the intro cutscene to finish (at most 20 s) so the line isn't lost under it.
			local deadline = os.clock() + 20
			while os.clock() < deadline do
				local busy = false
				for _, p in who do
					if p.Parent and p:GetAttribute("InCutscene") ~= nil then
						busy = true
					end
				end
				if not busy then
					break
				end
				task.wait(0.25)
			end
			task.wait(0.4)
		end
		if not at.Parent then
			return
		end
		local r = remote or (ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("BossVoice")) :: RemoteEvent?
		if not r then
			return
		end
		for _, p in who do
			-- During a cutscene only the Wake line (sent after it) and Beaten are heard.
			if p.Parent and (forced or p:GetAttribute("InCutscene") == nil) then
				r:FireClient(p, bossKey, line, at)
			end
		end
	end)
end

function BossVoiceService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "BossVoice"
	r.Parent = remotes
	remote = r
end

function BossVoiceService.Start() end

return BossVoiceService
