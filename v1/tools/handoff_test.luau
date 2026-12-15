--!nonstrict
-- Handoff test: python v1/tools/run_handoff.py. Loads the REAL HandoffService with fake Roblox services
-- (Players, TeleportService, MemoryStore, HttpService) and checks party validation, teleport retry,
-- Battle join verdicts and the cross-place rejoin path. Studio/live teleports are still untested.
local MOD = require("./_handoff_mod")

local clock = 0
local pass, failN = 0, 0
local function check(name, cond)
	if cond then pass += 1 else failN += 1; print("FAIL " .. name) end
end
local function signal()
	local s = { fns = {} }
	function s:Connect(fn) table.insert(self.fns, fn) end
	function s:Fire(...) for _, fn in self.fns do fn(...) end end
	return s
end

local function world(cfg)
	local Players = { list = {}, PlayerRemoving = signal() }
	function Players:GetPlayers() return self.list end
	local function newPlayer(id, td)
		local p = { UserId = id, DisplayName = "P" .. id, Parent = Players, __player = true, td = td }
		function p:IsA(c) return c == "Player" end
		function p:GetJoinData() return { TeleportData = self.td } end
		table.insert(Players.list, p)
		return p
	end
	local TS = { calls = {}, TeleportInitFailed = signal(), failNext = false, n = 0 }
	function TS:ReserveServer(placeId) self.n += 1; return "CODE" .. self.n, "PSID" .. self.n end
	function TS:TeleportAsync(placeId, list, opts)
		if self.failNext then self.failNext = false; error("teleport boom") end
		table.insert(self.calls, { placeId = placeId, list = list, opts = opts })
	end
	local mem = {}
	local MS = {}
	function MS:GetHashMap()
		return {
			SetAsync = function(_, k, v) mem[k] = v end,
			GetAsync = function(_, k) return mem[k] end,
			RemoveAsync = function(_, k) mem[k] = nil end,
		}
	end
	local HS = { g = 0 }
	function HS:GenerateGUID() self.g += 1; return "GUID" .. self.g end
	local game = { PrivateServerId = "" }
	function game:GetService(n)
		return ({ TeleportService = TS, Players = Players, HttpService = HS, ReplicatedStorage = { V1 = { Config = "CFG" } }, MemoryStoreService = MS })[n]
	end
	local Instance = { new = function(cls)
		local o = { cls = cls }
		function o:SetTeleportData(d) self.data = d end
		return o
	end }
	local function enum(n) return { Name = n } end
	local Enum = { TeleportResult = { Flooded = enum("Flooded"), Failure = enum("Failure"), Unauthorized = enum("Unauthorized") } }
	local function typeof_(v) return if type(v) == "table" and v.__player then "Instance" else type(v) end
	local task = { wait = function(n) clock += (n or 0) end, spawn = function(fn, ...) fn(...) end, delay = function() end }
	local fos = { clock = function() return clock end, time = function() return 1000 end }
	local H = MOD(game, Instance, Enum, typeof_, task, function() end, fos, function() return cfg end, {})
	return { H = H, Players = Players, newPlayer = newPlayer, TS = TS, mem = mem, game = game, Enum = Enum }
end

local function cfg(enabled)
	return { PLACES = { kingdom = 11, battle = 22, enabled = enabled }, MATCH_MAX_PLAYERS = 4, REJOIN = { seconds = 90 } }
end

-- 1. Not live (Studio): send refused with the local message, Battle lets anyone in
do
	local w = world(cfg(false))
	local a = w.newPlayer(1)
	local ok, msg = w.H.sendToBattle(a, { a })
	check("1a studio send refused", ok == false and string.find(msg, "Local test") ~= nil)
	check("1b studio join ok", w.H.checkJoin(a, false) == "ok")
	check("1c studio return no-op", w.H.returnToKingdom({ a }) == false)
end

-- 2. Kingdom party validation + send
do
	local w = world(cfg(true))
	local ps = {}
	for i = 1, 5 do ps[i] = w.newPlayer(i) end
	check("2a party of 5 refused", (w.H.sendToBattle(ps[1], ps)) == false)
	check("2b duplicate refused", (w.H.validateParty(ps[1], { ps[1], ps[1] })) == false)
	check("2c host missing refused", (w.H.validateParty(ps[1], { ps[2], ps[3] })) == false)
	ps[3].Parent = nil
	check("2d departed member refused", (w.H.validateParty(ps[1], { ps[1], ps[3] })) == false)
	ps[3].Parent = w.Players
	local ok = w.H.sendToBattle(ps[1], { ps[1], ps[2] }, "Normal")
	local call = w.TS.calls[1]
	check("2e valid party sent", ok == true and call and #call.list == 2 and call.placeId == 22)
	check("2f access code set", call and call.opts.ReservedServerAccessCode == "CODE1")
	check("2g no code in TeleportData", call and call.opts.data.code == nil and call.opts.data.psid == "PSID1")
	local stored = w.mem["t_PSID1"]
	check("2h server ticket stored with code", stored and stored.code == "CODE1" and stored.hostUserId == 1 and #stored.partyUserIds == 2)
	check("2i double send blocked while travelling", (w.H.sendToBattle(ps[2], { ps[2] })) == false)
	clock += 31
	check("2j guard expires", (w.H.sendToBattle(ps[2], { ps[2] })) == true)
	w.TS.failNext = true
	clock += 31
	local okF = w.H.sendToBattle(ps[4], { ps[4] })
	check("2k TeleportAsync error -> false", okF == false)
	check("2l guard cleared after error", w.H.teleporting[4] == nil)
end

-- 3. TeleportInitFailed retry
do
	local w = world(cfg(true))
	local a = w.newPlayer(1)
	local failedMsg
	w.H.onFailed = function(p, m) failedMsg = m end
	w.H.sendToBattle(a, { a })
	local n0 = #w.TS.calls
	w.TS.TeleportInitFailed:Fire(a, w.Enum.TeleportResult.Flooded, "x", 22, w.TS.calls[1].opts)
	check("3a flooded retried", #w.TS.calls == n0 + 1 and failedMsg == nil)
	for _ = 1, 3 do w.TS.TeleportInitFailed:Fire(a, w.Enum.TeleportResult.Failure, "x", 22, w.TS.calls[1].opts) end
	check("3b gives up after retries", failedMsg ~= nil and w.H.teleporting[1] == nil)
	failedMsg = nil
	w.H.sendToBattle(a, { a })
	w.TS.TeleportInitFailed:Fire(a, w.Enum.TeleportResult.Unauthorized, "x", 22, w.TS.calls[1].opts)
	check("3c unauthorized not retried", failedMsg ~= nil)
end

-- 4. Battle join verdicts
do
	local w = world(cfg(true))
	local walkIn = w.newPlayer(9)
	check("4a public battle -> kingdom", w.H.checkJoin(walkIn, false) == "kingdom")
	w.mem["t_PSID7"] = { version = 1, matchId = "M", hostUserId = 1, partyUserIds = { 1, 2 }, psid = "PSID7", code = "SECRET", mode = "Endless" }
	w.game.PrivateServerId = "PSID7"
	w.H.loadServerTicket()
	check("4b battle drops access code", w.H.serverTicket and w.H.serverTicket.code == nil)
	local m1 = w.newPlayer(1)
	local v, t = w.H.checkJoin(m1, false)
	check("4c party member ok + ticket", v == "ok" and t and t.hostUserId == 1 and t.mode == "Endless")
	check("4d stranger rejected", w.H.checkJoin(walkIn, false) == "reject")
	check("4e slot holder ok", w.H.checkJoin(walkIn, true) == "ok")
	-- MemoryStore had no ticket: TeleportData naming another server is refused, matching one is fine
	local w2 = world(cfg(true))
	w2.game.PrivateServerId = "PSID3"
	w2.H.loadServerTicket()
	local spoof = w2.newPlayer(5, { version = 1, psid = "PSID9", hostUserId = 5 })
	local good = w2.newPlayer(6, { version = 1, psid = "PSID3", hostUserId = 6 })
	check("4f mismatched TeleportData rejected", w2.H.checkJoin(spoof, false) == "reject")
	check("4g fallback TeleportData ok", w2.H.checkJoin(good, false) == "ok")
end

-- 5. Cross-place rejoin
do
	local w = world(cfg(true))
	local a, b = w.newPlayer(1), w.newPlayer(2)
	w.H.sendToBattle(a, { a, b })
	clock += 31
	w.game.PrivateServerId = "PSID1" -- same fake memory = same universe
	w.H.markRejoin(2)
	check("5a rejoin key written", w.mem["u_2"] == "PSID1")
	local info = w.H.rejoinInfo(2)
	check("5b kingdom sees rejoin", info and info.code == "CODE1")
	local n0 = #w.TS.calls
	local ok = w.H.rejoin(b)
	local call = w.TS.calls[n0 + 1]
	check("5c rejoin teleports with code", ok and call and call.opts.ReservedServerAccessCode == "CODE1" and call.opts.data.code == nil)
	w.H.clearRejoin(2)
	check("5d cleared -> no rejoin", w.H.rejoinInfo(2) == nil)
	check("5e unknown player no rejoin", (w.H.rejoin(a)) == false)
end

-- 6. Return to Kingdom
do
	local w = world(cfg(true))
	local a = w.newPlayer(1)
	check("6a return ok", w.H.returnToKingdom({ a }) == true and w.TS.calls[1].placeId == 11)
	check("6b no double return", w.H.returnToKingdom({ a }) == false)
end

print(string.format("handoff test: %d passed, %d failed", pass, failN))
if failN > 0 then error("handoff test failed") end
