-- Perf measurement used for docs/perf.md (A-AI 2026-12-10). Run with Studio MCP execute_luau during Play:
-- paste CLIENT into the Client data model and call _G.__measure("<spot>"), and SERVER into the Server data model and
-- call _G.__smeasure(). Each takes ~6 s plus the Script Profiler hand-off. Nothing here ships in the game.

-- CLIENT ---------------------------------------------------------------------------------------------------------
_G.__measure = function(label)
	local RS = game:GetService("RunService")
	local st = game:GetService("Stats")
	local SPS = game:GetService("ScriptProfilerService")
	local LibMP = require("@rbx/LibMP") -- Studio MCP / command bar only
	local lp = game.Players.LocalPlayer
	local R = { spot = label }
	local dts, got = {}, nil
	local c0 = SPS.OnNewData:Connect(function(_, b) got = b end)
	LibMP.Control:SetFrameLimit(256)
	LibMP.Control:EnableProfiler(true)
	LibMP.Control:EnableCapture(true)
	SPS:ClientStart(lp, 1000)
	local cf = RS.RenderStepped:Connect(function(dt) table.insert(dts, dt) end)
	local recv = 0
	for _ = 1, 6 do task.wait(1) recv += st.DataReceiveKbps end
	cf:Disconnect()
	SPS:ClientStop(lp)
	SPS:ClientRequestData(lp)
	local buf = LibMP.Control:CaptureToBufferSync()
	table.sort(dts)
	local sum = 0
	for _, v in dts do sum += v end
	R.fps = #dts / sum
	R.frameMs = string.format("avg %.1f / p95 %.1f / worst %.1f", sum / #dts * 1000, dts[math.ceil(#dts * 0.95)] * 1000, dts[#dts] * 1000)
	local s = LibMP.Session.OpenFromBuffer(buf)
	local function avg(mask)
		local id = s:FindCounterId(mask)
		if not id or id == 0 then return nil end
		local t, n = 0, 0
		for _, smp in s:FetchCounterSamples(id) do t += smp.Value n += 1 end
		return n > 0 and t / n or nil
	end
	R.mpCpuMs = (avg("**/cpu_frame_time_microsec") or 0) / 1000
	R.mpGpuMs = (avg("**/gpu_device_time_microsec") or 0) / 1000
	s:Dispose()
	local draws, tris, split = 0, 0, {}
	for _, c in st.RenderBreakdown:GetChildren() do -- plugin security only; game scripts use Stats.SceneDrawcallCount
		local t, d = c:GetValueString():match("(%d+) tris, (%d+) draws")
		if t then draws += tonumber(d) tris += tonumber(t) if tonumber(d) > 0 then table.insert(split, `{c.Name} {d}/{math.floor(tonumber(t) / 1000)}k`) end end
	end
	R.draws, R.trisK, R.split = draws, math.floor(tris / 1000), table.concat(split, ", ")
	R.memMB = math.floor(st:GetTotalMemoryUsageMb())
	local tags = {}
	for _, e in Enum.DeveloperMemoryTag:GetEnumItems() do
		local ok, v = pcall(function() return st:GetMemoryUsageMbForTag(e) end)
		if ok and v > 1 then table.insert(tags, { e.Name, v }) end
	end
	table.sort(tags, function(a, b) return a[2] > b[2] end)
	local ts = {}
	for i = 1, 8 do if tags[i] then table.insert(ts, `{tags[i][1]} {math.floor(tags[i][2])}`) end end
	R.memTop = table.concat(ts, ", ")
	R.recvKBs = recv / 6 / 8
	local t0 = os.clock()
	while not got and os.clock() - t0 < 10 do task.wait(0.2) end
	c0:Disconnect()
	if got then
		local d = SPS:DeserializeJSON(got)
		local dur = (d.SessionEndTime - d.SessionStartTime) / 1000 -- ms -> s; TotalDuration is already in seconds
		local per, total = {}, 0
		for _, cat in d.Categories do
			local node = d.Nodes[cat.NodeId]
			total += node.TotalDuration
			local function visit(n)
				for fid, nid in n.Children or {} do
					local child, f = d.Nodes[nid], d.Functions[tonumber(fid)]
					if f and f.Source then
						local name = f.Source:match("([^%.]+)$")
						per[name] = (per[name] or 0) + child.TotalDuration
					else
						visit(child)
					end
				end
			end
			visit(node)
		end
		local a = {}
		for k, v in per do table.insert(a, { k, v }) end
		table.sort(a, function(x, y) return x[2] > y[2] end)
		local top = {}
		for i = 1, 10 do if a[i] then table.insert(top, string.format("%s %.1f", a[i][1], a[i][2] / dur * 1000)) end end
		R.scriptsMsPerSec, R.top10 = total / dur * 1000, table.concat(top, ", ")
	end
	return R
end

-- SERVER ---------------------------------------------------------------------------------------------------------
-- Same Script Profiler part with SPS:ServerStart(1000) / SPS:ServerStop() / SPS:ServerRequestData(anyPlayer),
-- plus Stats.HeartbeatTime, Stats.PhysicsStepTime, Stats.DataSendKbps.
