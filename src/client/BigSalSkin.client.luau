--!strict
-- Big Sal's look on this screen (remake-sal; HoodBossService; Config.HOOD_BOSS.Look; story.md "Big Sal"). Looks only:
-- the server decides every move and every hit. The look is the rigged Blender super (BLENDER_MODELS.BigSal;
-- art/blender/scripts/real/bigsal.py + ranim.py Sal clips): a big tired man with barnacle forearms, a water-tank
-- backpack and a hose nozzle in his hand, a jaw that drops over a near-black mouth, eyes that blink, a head that turns.
-- It rides an anchor that follows the server's root part (so the server's turns and BossLife.client's bob and flinch
-- move it too). While it is drawn the server's old Studio AI rig is hidden on this screen only; until the model has
-- loaded (or if it never does) the old rig stays as it is. The valve (the weak spot), red rings, cans and the hose jet
-- are the server's and stay.
--   clips: Sleep -> Busy (pats his crates, scratches his belly, hums); Move "Notice" -> Notice (jumps, points, shouts),
--   or Taunt (fist shake) when it comes with Mood "Taunt"; Move "Toss" / "Spray" -> Toss / Spray from MoveAt (the throw
--   and the jet land with the server's at 1.6 s); Mood "Windup" -> Stomp (slams at 1.4 s); Mood "Brow" / "Roar" -> Brow /
--   Roar; Phase 2 -> Phase (drinks from his nozzle); valve open -> Weak (hands on knees, panting); a health drop -> Hit;
--   Won -> Death (sits down, held); else Idle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local C = Config.HOOD_BOSS :: any
if not C.Enabled or not C.Look then
	return
end

local bosses = workspace:WaitForChild("HoodBosses")
local DRAW_RANGE = 500
local KEEP = { Valve = true, Telegraph = true, TrashCan = true, Hose = true, HumanoidRootPart = true }
local CLIP_LEN = { Notice = 1.6, Toss = 2.2, Spray = 2.2, Stomp = 2.0, Taunt = 1.6, Brow = 1.6, Roar = 1.6, Phase = 2.4 }

local lookFolder = Instance.new("Folder")
lookFolder.Name = "BigSalLooks"
lookFolder.Parent = workspace

type Look = {
	model: Model,
	holder: Model,
	anchor: Part,
	skin: BlenderSkin.Skin?,
	skinTry: number,
	offset: Vector3, -- the skin's middle from his feet point (studs, his own axes)
	hidden: boolean,
	clipTag: string?,
	clipEnded: boolean,
	health: number,
	hitAt: number,
	phase: number,
	phaseAt: number,
	flash: Highlight,
}

local looks: { [Model]: Look } = {}

local function num(m: Instance, name: string, default: number): number
	local v = m:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function str(m: Instance, name: string): string
	local v = m:GetAttribute(name)
	return if typeof(v) == "string" then v else ""
end

local function rootOf(m: Model): BasePart?
	local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Body")
	return if r and r:IsA("BasePart") then r else nil
end

-- the old rig / mesh: hidden on this screen while the skin is drawn (shown again if the skin goes away)
local function hideOld(look: Look, hide: boolean)
	look.hidden = hide
	for _, d in look.model:GetDescendants() do
		if d:IsA("BasePart") and not KEEP[d.Name] then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end

local function build(m: Model): Look
	local holder = Instance.new("Model")
	holder.Name = "BigSalLook"
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = holder
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0.45
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Enabled = false
	flash.Parent = holder
	holder.Parent = lookFolder
	return {
		model = m, holder = holder, anchor = anchor, skin = nil, skinTry = 0, offset = Vector3.zero, hidden = false,
		clipTag = nil, clipEnded = false, health = num(m, "Health", 0), hitAt = -10, phase = num(m, "Phase", 1),
		phaseAt = -10, flash = flash,
	}
end

local function drop(look: Look)
	if look.hidden and look.model.Parent then
		hideOld(look, false)
	end
	look.holder:Destroy()
	looks[look.model] = nil
end

-- The Blender super (BLENDER_MODELS[C.Look]): tried once a second until BlenderModels has loaded it.
local function trySkin(look: Look, now: number)
	if look.skin or now < look.skinTry then
		return
	end
	look.skinTry = now + 1
	local models = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = models and models:FindFirstChild(C.Look)
	if not (t and t:IsA("Model")) then
		return
	end
	local mid, size = t:GetBoundingBox()
	local rootBone = t:FindFirstChild("Root", true)
	if size.Y <= 0 or not (rootBone and rootBone:IsA("Bone")) then
		return
	end
	local k = C.Size.Y / size.Y -- as tall as his old box
	local cf = look.anchor.CFrame
	look.anchor.CFrame = cf
	local skin = BlenderSkin.Attach(C.Look, look.anchor, cf, cf, size * k, nil)
	if not skin then
		return
	end
	skin.model.Parent = look.holder
	-- the template faces -Z with its Root bone at his feet: its box middle sits this far from the feet
	look.offset = (mid.Position - rootBone.WorldPosition) * k
	if skin.clips then
		for _, n in { "Idle", "Busy", "Weak" } do
			local tr = skin.clips[n]
			if tr then
				tr.Looped = true
			end
		end
	end
	look.skin = skin
	look.flash.Adornee = skin.model
	hideOld(look, true)
	look.clipTag = nil
end

-- server state -> clip name, the time it started (server clock; nil = a loop) and a tag that changes per new move
local function pickClip(look: Look, now: number): (string, number?)
	local m = look.model
	local t = workspace:GetServerTimeNow()
	local state = str(m, "State")
	if state == "Won" then
		return "Death", nil
	elseif state ~= "Fight" then
		return "Busy", nil
	end
	if look.phase >= 2 and t - look.phaseAt < CLIP_LEN.Phase then
		return "Phase", look.phaseAt
	end
	local move, moveAt = str(m, "Move"), num(m, "MoveAt", 0)
	local mood, moodAt = str(m, "Mood"), num(m, "MoodAt", 0)
	local striking = (move == "Toss" or move == "Spray") and t - moveAt < 1.9
	if now - look.hitAt < 0.45 and not striking then
		return "Hit", nil
	end
	local fresh = if moveAt >= moodAt then move else ""
	if (fresh == "Toss" or fresh == "Spray") and t - moveAt < CLIP_LEN[fresh] then
		return fresh, moveAt
	end
	if fresh == "Notice" and t - moveAt < CLIP_LEN.Notice then
		return (if mood == "Taunt" and math.abs(moodAt - moveAt) < 0.3 then "Taunt" else "Notice"), moveAt
	end
	if mood == "Windup" and t - moodAt < CLIP_LEN.Stomp then
		return "Stomp", moodAt
	elseif (mood == "Brow" or mood == "Roar" or mood == "Taunt") and t - moodAt < CLIP_LEN[mood] then
		return mood, moodAt
	end
	local valve = m:FindFirstChild("Valve")
	if valve and valve:GetAttribute("Open") == true then
		return "Weak", nil
	end
	return "Idle", nil
end

local function skinClip(look: Look, now: number)
	local skin = look.skin
	local clips = skin and skin.clips
	if not (skin and clips) then
		return
	end
	local want, startAt = pickClip(look, now)
	if not clips[want] then
		want, startAt = "Idle", nil
	end
	local tag = want .. (if startAt then tostring(startAt) elseif want == "Hit" then tostring(look.hitAt) else "")
	local tr = clips[want]
	if tag ~= look.clipTag then
		look.clipTag = tag
		look.clipEnded = false
		BlenderSkin.Play(skin, want, true)
		if tr and startAt then
			local into = workspace:GetServerTimeNow() - startAt
			if into > 0.05 and tr.Length > 0 and into < tr.Length then
				tr.TimePosition = into -- in step with the server's throw / jet / slam
			end
		end
	elseif tr and not look.clipEnded and want ~= "Death" and not tr.Looped and tr.Length > 0 and not tr.IsPlaying then
		look.clipEnded = true
		BlenderSkin.Play(skin, if str(look.model, "State") == "Fight" then "Idle" else "Busy", true)
	end
end

local outParts: { BasePart } = {}
local outCFs: { CFrame } = {}

RunService.PreRender:Connect(function()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	for _, m in bosses:GetChildren() do
		if m:IsA("Model") and not looks[m] and rootOf(m) and m:FindFirstChild("Valve") then
			looks[m] = build(m)
		end
	end
	table.clear(outParts)
	table.clear(outCFs)
	for m, look in looks do
		local root = rootOf(m)
		if not m.Parent or m.Parent ~= bosses or not root then
			drop(look)
			continue
		end
		local far = cam ~= nil and (cam.CFrame.Position - root.Position).Magnitude > DRAW_RANGE
		look.holder.Parent = if far then nil else lookFolder
		if look.hidden ~= (look.skin ~= nil and not far) and look.skin then
			hideOld(look, not far)
		end
		if far then
			continue
		end
		-- a hit (his health went down), the comeback (Phase 2)
		local hp = num(m, "Health", 0)
		if hp < look.health and str(m, "State") == "Fight" then
			look.hitAt = now
			look.flash.Enabled = true
		elseif now - look.hitAt > 0.12 then
			look.flash.Enabled = false
		end
		look.health = hp
		local ph = num(m, "Phase", 1)
		if ph >= 2 and look.phase < 2 then
			look.phaseAt = workspace:GetServerTimeNow()
		end
		look.phase = ph
		trySkin(look, now)
		if look.skin then
			skinClip(look, now)
			-- beaten, the server lowers him 18 % (the old rig's "sits down"); the Death clip sits him down itself
			local won = str(m, "State") == "Won"
			local feet = root.CFrame * CFrame.new(0, -C.Size.Y / 2 + (if won then C.Size.Y * 0.18 else 0), 0)
			table.insert(outParts, look.anchor)
			table.insert(outCFs, feet * CFrame.new(look.offset))
			-- strong coloured lights right on him wash the skin white: keep the valve glow and the orange surge soft
			local valve = m:FindFirstChild("Valve")
			if valve and valve:IsA("BasePart") then
				valve.LocalTransparencyModifier = if won then 1 else 0 -- the server leaves it up in the air when he sits
			end
			local vl = valve and valve:FindFirstChildOfClass("PointLight")
			if vl and vl.Brightness > 1.4 then
				vl.Brightness = 1.4
			end
			local surge = root:FindFirstChild("Surge")
			if surge and surge:IsA("PointLight") and surge.Brightness > 1.8 then
				surge.Brightness = 1.8
			end
		end
	end
	if #outParts > 0 then
		workspace:BulkMoveTo(outParts, outCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
