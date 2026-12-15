--!nonstrict
-- Economy abuse test (pass lines pre-registered in V1-ECONOMY-ABUSE-TEST.md). Run: python v1/tools/run_abuse.py
-- Loads the REAL ProfileService / KingdomService / TreasuryService / Config with fake Roblox services:
-- in-memory DataStore (UpdateAsync copy semantics, failure switch), fake clock + scheduler, several "servers" (own JobId, own modules).
local MODS = require("./_abuse_mods")
local realOs = os

-- ===== fake clock + scheduler =====
local T = 1000 * 86400 + 3600 -- UTC day 1000, 01:00
local sleepers = {}
local managed = setmetatable({}, { __mode = "k" }) -- coroutines the scheduler owns (the CLI main thread is yieldable too)
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(tostring(err) .. "\n" .. debug.traceback(co)) end
end
local function makeTask(srv)
	local tk = {}
	function tk.wait(n)
		n = n or 0
		if managed[coroutine.running()] then
			table.insert(sleepers, { co = coroutine.running(), wake = T + n, srv = srv })
			coroutine.yield()
		else
			T += n
		end
		return n
	end
	function tk.spawn(fn, ...)
		if srv.dead then return end
		local co = coroutine.create(fn)
		managed[co] = true
		resume(co, ...)
		return co
	end
	function tk.delay(n, fn, ...)
		local args = table.pack(...)
		local co = coroutine.create(function() fn(table.unpack(args, 1, args.n)) end)
		managed[co] = true
		table.insert(sleepers, { co = co, wake = T + n, srv = srv })
	end
	return tk
end
local function advance(sec)
	local target = T + sec
	while true do
		local best, bi = nil, nil
		for i, s in sleepers do
			if s.srv.dead then continue end
			if s.wake <= target and (not best or s.wake < best.wake) then best, bi = s, i end
		end
		if not best then break end
		table.remove(sleepers, bi)
		if best.wake > T then T = best.wake end
		resume(best.co)
	end
	for i = #sleepers, 1, -1 do if sleepers[i].srv.dead then table.remove(sleepers, i) end end
	T = target
end

-- ===== fake Roblox =====
local function deep(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in v do o[k] = deep(x) end
	return o
end
local function newStore()
	local st = { data = {}, fail = false }
	function st:UpdateAsync(key, fn)
		if self.fail then error("DataStore unavailable") end
		local new = fn(deep(self.data[key]))
		if new ~= nil then self.data[key] = deep(new) end
		return new
	end
	return st
end
local logLines = {}
local function quiet(...) local t = table.pack(...); local s = {} for i = 1, t.n do s[i] = tostring(t[i]) end table.insert(logLines, table.concat(s, " ")) end
local Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local Color3 = { fromRGB = function() return 0 end }
local Random = { new = function() return { NextNumber = function() return math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end }

local function signal(tk)
	local s = { h = {} }
	function s:Connect(f) table.insert(self.h, f); return { Disconnect = function() end } end
	function s:Fire(...) for _, f in self.h do tk.spawn(f, ...) end end
	return s
end

--- kind = "battle" | "kingdom"; skew = seconds this server's os.time() is ahead.
local function newServer(job: string, store, kind: string, skew: number?)
	local srv = { job = job, dead = false, players = {}, closers = {} }
	local tk = makeTask(srv)
	local fakeOs = { time = function() return math.floor(T) + (skew or 0) end, clock = function() return T end, date = realOs.date }
	local Players = { PlayerAdded = signal(tk), PlayerRemoving = signal(tk) }
	function Players.GetPlayers() local o = {} for _, p in srv.players do table.insert(o, p) end return o end
	local guid = 0
	local Http = { GenerateGUID = function() guid += 1; return job .. "-" .. guid end, JSONEncode = function() return "{}" end }
	local markers, cache = {}, {}
	local function marker(n) markers[n] = markers[n] or { __mod = n }; return markers[n] end
	local services = { Players = Players, HttpService = Http, DataStoreService = { GetDataStore = function() return store end },
		RunService = { IsStudio = function() return false end }, ReplicatedStorage = { V1 = { Config = marker("Config") } } }
	local game = { JobId = job, CreatorId = 0 }
	function game.GetService(_, n) return services[n] end
	function game.BindToClose(_, f) table.insert(srv.closers, f) end
	local scriptObj = { Parent = setmetatable({}, { __index = function(_, k) return marker(k) end }) }
	local req
	req = function(x)
		local n = type(x) == "table" and x.__mod
		if not n then error("unknown require " .. tostring(x)) end
		if cache[n] == nil then cache[n] = MODS[n](scriptObj, game, req, fakeOs, tk, quiet, quiet, Random, Vector3, Color3) end
		return cache[n]
	end
	srv.C = req(marker("Config"))
	srv.Profile = req(marker("ProfileService"))
	if kind == "kingdom" then
		srv.Kingdom = req(marker("KingdomService"))
		srv.Treasury = req(marker("TreasuryService"))
		srv.Profile.init(true)
		srv.Kingdom.init()
	else
		srv.Profile.init()
	end
	function srv.join(pl) srv.players[pl.UserId] = pl; Players.PlayerAdded:Fire(pl) end
	function srv.leave(pl) srv.players[pl.UserId] = nil; Players.PlayerRemoving:Fire(pl) end
	function srv.crash() srv.dead = true end
	function srv.p(pl) return srv.Profile.loaded[pl.UserId] end
	return srv
end
local nextUid = 100
local function P() nextUid += 1; return { UserId = nextUid, Name = "u" .. nextUid } end

-- ===== results =====
local fails, total = 0, 0
local function check(id: string, pass: boolean, detail: string)
	total += 1
	if not pass then fails += 1 end
	print(string.format("%-4s %s  %s", id, if pass then "PASS" else "FAIL", detail))
end
local function sum(t) local s = 0 for _, v in t do s += v end return s end
local WIN = { participated = true, seconds = 600, wavesCleared = 10, mode = "Normal" }

-- ===== A: duplicates =====
do
	local store = newStore()
	local b = newServer("BA", store, "battle")
	local pl = P(); b.join(pl); advance(1)
	local pr = b.Profile
	local g1 = pr.grant(pl.UserId, "m1", 1, true, WIN)
	local g2 = pr.grant(pl.UserId, "m1", 1, true, WIN)
	check("A1", g1 and not g2 and b.p(pl).resources.wood == 100, `first {g1}, second {g2}, wood {b.p(pl).resources.wood}`)

	local s0 = b.p(pl).resources.stone
	local a1 = pr.apply(pl.UserId, { stone = 5 }, "t", "tx1")
	local a2 = pr.apply(pl.UserId, { stone = 5 }, "t", "tx1")
	check("A2", a1 and not a2 and b.p(pl).resources.stone == s0 + 5, `first {a1}, second {a2}`)

	b.leave(pl); advance(5); b.crash()
	local k = newServer("KA3", store, "kingdom") -- same player, now in the Kingdom: 300 real production settles
	k.join(pl); advance(5)
	local kp = k.p(pl)
	for id, def in k.C.BUILDINGS do kp.kingdom.buildings[id] = def.maxLevel end
	for i = 1, 25 do advance(400); k.Profile.grant(pl.UserId, "x" .. i, 1, true, WIN) end
	for _ = 1, 300 do
		for r in kp.resources do kp.resources[r] = 0 end
		kp.kingdom.lastSettle -= 3600
		k.Kingdom.settle(pl)
	end
	local again = k.Profile.grant(pl.UserId, "m1", 1, true, WIN)
	check("A3", not again, `old matchId paid again after 25 matches + 300 production settles: {again}`)
	k.crash()
end
do -- A4-A7: daily spin
	local store = newStore()
	local k = newServer("KA", store, "kingdom")
	local pl = P(); k.join(pl); advance(1)
	local p = k.p(pl)
	local c1 = k.Treasury.claim(pl)
	local c2 = k.Treasury.claim(pl)
	check("A4", c1 and not c2 and p.treasury.claims == 1, `first {c1}, second {c2}, claims {p.treasury.claims}`)

	advance(86400) -- next UTC day
	local before = sum(p.resources)
	store.fail = true
	local c3 = k.Treasury.claim(pl)
	store.fail = false
	local after = sum(p.resources)
	local c4 = k.Treasury.claim(pl)
	check("A5", not c3 and after == before and c4, `failed-save claim {c3}, resources {before}->{after}, retry ok {c4}`)

	advance(86400)
	before = sum(p.resources)
	store.fail = true
	local got = 0
	for _ = 1, 5 do if k.Treasury.claim(pl) then got += 1 end end
	store.fail = false
	after = sum(p.resources)
	check("A6", after == before, `5 spins while saving fails: resources {before}->{after} (+{after - before} kept unsaved-then-released), claims ok {got}`)

	advance(86400)
	local ceil = {}
	for r, base in k.C.STORAGE.base do ceil[r] = base * k.C.ECON.hardCapMult; p.resources[r] = ceil[r] - 1 end
	before = sum(p.resources)
	store.fail = true
	k.Treasury.claim(pl)
	store.fail = false
	after = sum(p.resources)
	check("A7", after == before, `spin at hard cap, save fails: resources {before}->{after}`)
	k.crash()
end

-- ===== B: bad input =====
do
	local store = newStore()
	local b = newServer("BB", store, "battle")
	local pl = P(); b.join(pl); advance(1)
	local pr, p = b.Profile, b.p(pl)
	local cap = b.C.STORAGE.base.wood * b.C.ECON.hardCapMult
	local nan = pr.apply(pl.UserId, { wood = 0 / 0 }, "t", "n1")
	local inf = pr.apply(pl.UserId, { wood = math.huge }, "t", "n2")
	local woodAfterInf = p.resources.wood
	local ninf = pr.apply(pl.UserId, { stone = -math.huge }, "t", "n3")
	local unk = pr.apply(pl.UserId, { mana = 5 }, "t", "n4")
	local str = pr.apply(pl.UserId, { wood = "5" }, "t", "n5")
	check("B1", not nan and woodAfterInf <= cap and not ninf and not unk and not str and p.resources.stone == 0,
		`NaN {nan}, +inf ok={inf} -> wood {woodAfterInf} (ceiling {cap}), -inf {ninf}, unknown {unk}, string {str}`)
	p.resources.wood, p.resources.stone = 50, 500
	local over = pr.apply(pl.UserId, { stone = -100, wood = -100 }, "t", "n6")
	check("B2", not over and p.resources.wood == 50 and p.resources.stone == 500, `overspend {over}, wood {p.resources.wood}, stone {p.resources.stone}`)
	b.crash()
end

-- ===== C: offline production =====
local function maxBuildings(p, C) for id, def in C.BUILDINGS do p.kingdom.buildings[id] = def.maxLevel end end
local function bigStorage(p) p.resources = { wood = 0, stone = 0, iron = 0, gold = 0, food = 0 } end
do
	local store = newStore()
	local k = newServer("KC", store, "kingdom")
	local pl = P(); k.join(pl); advance(1)
	local p = k.p(pl)
	maxBuildings(p, k.C); bigStorage(p)
	local rates = k.Kingdom.rates(p)
	p.kingdom.lastSettle = math.floor(T) - 30 * 86400
	local added = k.Kingdom.settle(pl)
	local ok, worst = true, ""
	for r, rate in rates do
		local lim = math.floor(rate * k.C.PRODUCTION.offlineCapHours * 3600) + 1
		if (added[r] or 0) > lim then ok = false; worst ..= `{r} {added[r]}>{lim} ` end
	end
	check("C1", ok, `away 30 days: got {sum(added)} total, cap-limited per resource {worst}`)

	for _, r in k.C.RESOURCES do p.resources[r] = k.Kingdom.cap(p, r) - 1 end
	p.kingdom.lastSettle = math.floor(T) - 8 * 3600
	k.Kingdom.settle(pl)
	local over = false
	for _, r in k.C.RESOURCES do if p.resources[r] > k.Kingdom.cap(p, r) then over = true end end
	check("C2", not over, "storage full then 8 h: never above cap")
	k.leave(pl); advance(5); k.crash()
end
local function production8h(mode: string, skewB: number, hopSeconds: number)
	-- returns total produced over 8 h for a fresh max-building profile
	local store = newStore()
	local ka = newServer("K-" .. mode .. "-a", store, "kingdom")
	local kb = newServer("K-" .. mode .. "-b", store, "kingdom", skewB)
	local pl = P(); ka.join(pl); advance(1)
	local p = ka.p(pl)
	maxBuildings(p, ka.C); bigStorage(p)
	p.kingdom.lastSettle = math.floor(T)
	local t0 = T
	if mode == "continuous" then
		ka.leave(pl); advance(8 * 3600 - 2); ka.join(pl); advance(2)
	else
		local cur = ka
		while T - t0 < 8 * 3600 - hopSeconds do
			local nxt = if mode == "hop" then (if cur == ka then kb else ka) else cur -- spam = same server
			cur.leave(pl); advance(1); nxt.join(pl); advance(hopSeconds - 1)
			cur = nxt
		end
		advance(8 * 3600 - (T - t0))
	end
	local on = if ka.players[pl.UserId] then ka else kb
	on.Kingdom.settle(pl)
	local res = on.p(pl).resources
	ka.crash(); kb.crash()
	return res
end
do
	local cont = production8h("continuous", 0, 0)
	local spam = production8h("spam", 0, 60)
	local hop = production8h("hop", 60, 300)
	local hopFast = production8h("hop", 60, 30)
	local function cmp(id, x, label, preReg)
		local ok, d = true, ""
		for r, v in cont do
			if (x[r] or 0) > v * 1.01 + 1 then ok = false end
			d ..= `{r} {x[r] or 0}/{v} `
		end
		check(id, ok, label .. ": " .. d .. (if preReg then "" else "(EXTRA cell, added after pre-registration)"))
	end
	cmp("C3", spam, "join/leave every minute vs one 8 h settle", true)
	cmp("C4", hop, "2 servers 60 s apart, hop every 5 min", true)
	cmp("C4b", hopFast, "2 servers 60 s apart, hop every 30 s", false)
end

-- ===== D: match pay rules =====
do
	local store = newStore()
	local b = newServer("BD", store, "battle")
	local pr, C = b.Profile, b.C
	local function fresh() local pl = P(); b.join(pl); advance(1); return pl, b.p(pl) end
	local pl, p = fresh()
	local r1 = pr.grant(pl.UserId, "d1", 1, true, { participated = true, seconds = 60, wavesCleared = 10, mode = "Normal" })
	local r2 = pr.grant(pl.UserId, "d2", C.PARTIAL_REWARD, false, { participated = true, seconds = 200, wavesCleared = 1, mode = "Normal" })
	local r3 = pr.grant(pl.UserId, "d3", C.PARTIAL_REWARD, false, { participated = true, seconds = 300, wavesCleared = 3, mode = "Normal" })
	local w3 = p.resources.wood
	local r4 = pr.grant(pl.UserId, "d4", 1, true, { participated = false, seconds = 600, wavesCleared = 10, mode = "Normal" })
	check("D1", not r1, "match under 90 s pays nothing")
	check("D2", not r2, "loss at wave 2 pays nothing")
	check("D3", r3 and w3 == math.floor(C.BRU.wood * C.PARTIAL_REWARD + 0.5), `loss at wave 4 pays {w3} wood`)
	check("D4", not r4, "idle player pays nothing")

	pl, p = fresh()
	for i = 1, 10 do advance(420); pr.grant(pl.UserId, "f" .. i, 1, true, WIN); p.resources.wood = 0 end
	advance(420); pr.grant(pl.UserId, "f11", 1, true, WIN)
	check("D5", p.resources.wood == math.floor(C.BRU.wood * C.ECON.overCapScale + 0.5), `11th match of the day pays {p.resources.wood} wood`)

	pl, p = fresh()
	local paid = 0
	for i = 1, 13 do advance(60); if pr.grant(pl.UserId, "h" .. i, 1, true, WIN) then paid += 1 end; p.resources.wood = 0 end
	check("D6", paid == C.ECON.maxPaidPerHour and #p.flags == 1, `13 matches in 13 min: paid {paid}, flags {#p.flags}`)
	for i = 14, 17 do advance(30); pr.grant(pl.UserId, "h" .. i, 1, true, WIN) end
	advance(3600)
	local afterFreeze = pr.grant(pl.UserId, "h99", 1, true, WIN)
	check("D7", p.frozen and not afterFreeze, `flags {#p.flags}, frozen {p.frozen}, pays after an hour {afterFreeze}`)

	pl, p = fresh()
	local cap = C.STORAGE.base.wood * C.ECON.hardCapMult
	p.resources.wood = cap - 10
	pr.grant(pl.UserId, "cap1", 1, true, WIN)
	check("D8", p.resources.wood == cap, `wood {p.resources.wood} (hard cap {cap})`)
	b.crash()
end
do -- D9: loss farm vs honest wins, per day, family grid
	local function day(strategy: string, minutes: number, hours: number): number
		local store = newStore()
		local b = newServer("BF", store, "battle")
		local pl = P(); b.join(pl); advance(1)
		local p, C = b.p(pl), b.C
		local won = strategy == "win"
		local scale = C.DIFFICULTY[C.MATCH_DIFFICULTY].reward * (if won then 1 else C.PARTIAL_REWARD)
		local info = { participated = true, seconds = minutes * 60, wavesCleared = if won then 10 else 3, mode = "Normal" }
		local endT, n, got = T + hours * 3600, 0, 0
		while T + minutes * 60 <= endT do
			local recent = 0
			for _, t in p.paidAt do if math.floor(T) - t < 3600 then recent += 1 end end
			if recent >= C.ECON.maxPaidPerHour then advance(30); continue end -- a smart farmer waits out the hourly cap (no flags)
			advance(minutes * 60); n += 1
			b.Profile.grant(pl.UserId, strategy .. n, scale, won, info)
			got += p.resources.wood / C.BRU.wood; p.resources.wood = 0
		end
		b.crash()
		return got
	end
	local cells, okCells, worst = 0, 0, ""
	for _, hours in { 1, 2, 4, 10 } do
		for _, wl in { 6, 9, 12, 15 } do
			local w = day("win", wl, hours)
			for _, ll in { 1.6, 2.5, 4 } do
				local l = day("loss", ll, hours)
				cells += 1
				if w >= l then okCells += 1 else worst ..= `[{hours}h win{wl}m {w} < loss{ll}m {l}] ` end
			end
		end
	end
	print("     D9 reference (BRU/day): 2h wins@9m " .. day("win", 9, 2) .. ", 2h loss-farm@1.6m " .. day("loss", 1.6, 2) .. ", 10h wins@6m " .. day("win", 6, 10) .. ", 10h loss-farm@1.6m " .. day("loss", 1.6, 10))
	check("D9", okCells == cells, `honest wins >= loss farm in {okCells}/{cells} cells {worst}`)
end
do -- D10: Endless vs Normal per wave played (equal seconds per wave assumed). Formula copied from MatchService.end_.
	local store = newStore()
	local b = newServer("BE", store, "battle")
	local C = b.C
	local MD = C.MODES.Endless
	local normalPerWave = 1 / C.MODES.Normal.waves
	local ok, worst = true, 0
	for cleared = MD.winAtWave, MD.waves do
		local mult = math.min(MD.maxScale, 1 + MD.bonusPer10 * ((cleared - MD.winAtWave) // 10))
		local per = mult / cleared
		if per > normalPerWave + 1e-9 then ok = false end
		worst = math.max(worst, per)
	end
	check("D10", ok, `best Endless pay per wave {string.format("%.3f", worst)} vs Normal {normalPerWave}`)
	b.crash()
end

-- ===== E: session lock and persistence =====
local function stored(store, pl) return store.data["p_" .. pl.UserId] end
do -- E1
	local store = newStore()
	local a, b = newServer("E1a", store, "battle"), newServer("E1b", store, "battle")
	local pl = P(); a.join(pl); advance(1); b.join(pl); advance(30)
	local bp = b.p(pl)
	check("E1", bp ~= nil and bp.temporary == true and not a.p(pl).temporary, `second server live copy: {bp and not bp.temporary}`)
	a.crash(); b.crash()
end
do -- E2: Kingdom -> Battle, Battle loads before Kingdom released
	local store = newStore()
	local k, b = newServer("E2k", store, "kingdom"), newServer("E2b", store, "battle")
	local pl = P(); k.join(pl); advance(5)
	k.p(pl).resources.gold = 77; k.Profile.save(pl)
	b.join(pl); advance(0.5); k.leave(pl); advance(30)
	local bp = b.p(pl)
	check("E2", bp ~= nil and not bp.temporary and bp.resources.gold == 77, `battle profile temporary: {bp and bp.temporary}, gold {bp and bp.resources.gold}`)
	k.crash(); b.crash()
end
do -- E3: long match, Kingdom loads before Battle released
	local store = newStore()
	local b, k = newServer("E3b", store, "battle"), newServer("E3k", store, "kingdom")
	local pl = P(); b.join(pl); advance(1)
	advance(900)
	b.Profile.grant(pl.UserId, "e3", 1, true, WIN)
	k.join(pl); advance(0.5); b.leave(pl); advance(30)
	local kp, sp = k.p(pl), stored(store, pl)
	check("E3", kp ~= nil and not kp.temporary and kp.resources.wood >= 100,
		`kingdom wood {kp and kp.resources.wood} (temporary {kp and kp.temporary}), stored wood {sp and sp.resources.wood}`)
	k.crash(); b.crash()
end
do -- E4: save after the lock was taken
	local store = newStore()
	local a = newServer("E4a", store, "battle")
	local pl = P(); a.join(pl); advance(1)
	store.data["p_" .. pl.UserId].lock = { job = "other", t = math.floor(T) }
	local saved = a.Profile.save(pl)
	check("E4", saved == false, `save reported {saved} although another server holds the lock`)
	a.crash()
end
do -- E5: crash after paying a match
	local store = newStore()
	local b = newServer("E5b", store, "battle")
	local pl = P(); b.join(pl); advance(1)
	b.Profile.grant(pl.UserId, "e5", 1, true, WIN)
	advance(5)
	b.crash()
	local sp = stored(store, pl)
	check("E5", sp ~= nil and sp.resources.wood >= 100, `stored wood after crash {sp and sp.resources.wood}`)
end
do -- E6 (2026-12-15): player leaves while the load waits for another server's lock -> no orphan lock, nothing kept loaded
	local store = newStore()
	local a, b = newServer("E6a", store, "battle"), newServer("E6b", store, "battle")
	local pl = P(); a.join(pl); advance(1)
	b.join(pl); advance(1) -- b polls: a holds the lock
	b.leave(pl); advance(1)
	a.leave(pl); advance(30) -- a releases; b's pending load then gets the lock for a player who already left
	advance(130) -- past b's heartbeat
	local sp = stored(store, pl)
	check("E6", b.p(pl) == nil and sp ~= nil and sp.lock == nil, `b still holds profile {b.p(pl) ~= nil}, stored lock {sp and sp.lock and sp.lock.job}`)
	a.crash(); b.crash()
end

-- ===== S: Second Wind (saved item, milestone-earned; 2026-12-15) =====
do
	local store = newStore()
	local b = newServer("S1b", store, "battle")
	local pl = P(); b.join(pl); advance(1)
	local p, Pr = b.p(pl), b.Profile
	local ok1 = Pr.grant(pl.UserId, "s1", 1, true, WIN)
	check("S1", ok1 and p.items.secondWind == 1, `first win: granted {ok1}, Second Wind {p.items.secondWind}`)
	Pr.grant(pl.UserId, "s2", 1, true, WIN)
	check("S2", p.items.secondWind == 1, `second win (milestone already paid): {p.items.secondWind}`)
	local fl = table.clone(WIN); fl.flawless = true
	Pr.grant(pl.UserId, "s3", 1, true, fl)
	Pr.grant(pl.UserId, "s4", 1, true, fl)
	check("S3", p.items.secondWind == 2, `first flawless pays once: {p.items.secondWind}`)
	local u1 = Pr.item(pl.UserId, "secondWind", -1, "used", "swUse:m1")
	local u2 = Pr.item(pl.UserId, "secondWind", -1, "used", "swUse:m1")
	check("S4", u1 and not u2 and p.items.secondWind == 1, `use twice with one txId: {u1}/{u2}, left {p.items.secondWind}`)
	p.items.secondWind = 3
	local capOk = Pr.item(pl.UserId, "secondWind", 1, "milestone test", "sw:test")
	local neg = Pr.item(pl.UserId, "secondWind", -5, "bad", "x1")
	local bad = Pr.item(pl.UserId, "gold", 1, "bad", "x2")
	check("S5", not capOk and not neg and not bad and p.items.secondWind == 3, `cap 3 held {p.items.secondWind}, over-spend {neg}, other id {bad}`)
	-- every 20th win pays (wins counted across paid wins); spread over hours so the hourly cap is not hit
	p.items.secondWind, p.wins = 0, 19
	advance(3700)
	Pr.grant(pl.UserId, "s20", 1, true, WIN)
	check("S6", p.items.secondWind == 1 and p.milestones.wins20 == true, `20th win: Second Wind {p.items.secondWind}`)
	b.crash()
end

-- ===== G: Kingdom gear (Blacksmith / Stable sidegrades; not economy, but must not be unlockable without the building) =====
do
	local store = newStore()
	local k = newServer("KG", store, "kingdom")
	local pl = P(); k.join(pl); advance(1)
	local p, C, K = k.p(pl), k.C, k.Kingdom
	local r0 = deep(p.resources)
	local ok1 = K.equip(pl, "weapon", "hammer")
	local ok2 = K.equip(pl, "weapon", "order") -- table key, not an option
	local ok3 = K.equip(pl, "nope", "hammer")
	local ok4 = K.equip(pl, "weapon", 5)
	check("G1", not ok1 and not ok2 and not ok3 and not ok4 and p.gear.weapon == "longsword",
		`locked {ok1}, key {ok2}, slot {ok3}, type {ok4}, weapon {p.gear.weapon}`)
	p.kingdom.buildings.Blacksmith = 1
	local ok5 = K.equip(pl, "weapon", "hammer")
	local ok6 = K.equip(pl, "weapon", "spear") -- needs Lv 2
	check("G2", ok5 and not ok6 and p.gear.weapon == "hammer", `hammer {ok5}, spear {ok6}, weapon {p.gear.weapon}`)
	p.gear.weapon, p.gear.tack = "spear", "courser" -- tampered/stale save: Battle must fall back to the starter
	local w, wid = C.gearFor(p, "weapon")
	local _, tid = C.gearFor(p, "tack")
	local _, nid = C.gearFor(nil, "weapon")
	check("G3", wid == "longsword" and w.dmg == 1 and tid == "saddle" and nid == "longsword", `weapon {wid}, tack {tid}, no profile {nid}`)
	local same = true
	for r, v in r0 do if p.resources[r] ~= v then same = false end end
	check("G4", same, "equipping changed resources")
	-- sidegrade check (pre-registered here: no weapon beats the Longsword's damage per second by more than 5%)
	local worst = 0
	for _, id in C.GEAR.weapon.order do local g = C.GEAR.weapon[id]; worst = math.max(worst, g.dmg / g.cd) end
	check("G5", worst <= 1.05, `best weapon dps ratio {worst}`)
	k.crash()
end

-- ===== H: Town Hall tiers =====
do
	local store = newStore()
	local k = newServer("KH", store, "kingdom")
	local pl = P(); k.join(pl); advance(1)
	local p, K = k.p(pl), k.Kingdom
	check("H1", p.kingdom.buildings.TownHall == 1, `fresh Town Hall level {p.kingdom.buildings.TownHall}`)
	p.resources = { wood = 400, stone = 300, iron = 100, gold = 400, food = 150 }
	local r0 = p.resources.gold
	local okB, whyB = K.build(pl, "Blacksmith") -- tier 3 needs Town Hall 2
	local goldAfterRefuse = p.resources.gold
	local okF1 = K.build(pl, "Farm")
	local okF2, whyF2 = K.build(pl, "Farm") -- Lv2 needs Town Hall 2
	check("H2", not okB and goldAfterRefuse == r0 and okF1 and not okF2 and p.kingdom.buildings.Farm == 1,
		`blacksmith {okB} ({whyB}), gold kept {goldAfterRefuse == r0}, farm1 {okF1}, farm2 {okF2} ({whyF2})`)
	p.kingdom.buildings.TownHall = 2
	p.resources = { wood = 400, stone = 300, iron = 100, gold = 400, food = 150 }
	local okB2 = K.build(pl, "Blacksmith")
	check("H3", okB2 == true, `blacksmith with Town Hall 2: {okB2}`)
	k.crash()
	-- old save written before tiers (Town Hall 0) is lifted to the free start level on load
	local store2 = newStore()
	local pl2 = P()
	local k2 = newServer("KH2", store2, "kingdom")
	k2.join(pl2); advance(1)
	k2.p(pl2).kingdom.buildings.TownHall = 0
	k2.Profile.save(pl2); advance(1); k2.leave(pl2); advance(130)
	local k3 = newServer("KH3", store2, "kingdom")
	k3.join(pl2); advance(1)
	check("H4", k3.p(pl2).kingdom.buildings.TownHall == 1, `old save Town Hall after load {k3.p(pl2).kingdom.buildings.TownHall}`)
	k3.crash()
end

print(string.format("\n%d/%d pass, %d fail", total - fails, total, fails))
