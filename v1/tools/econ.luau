--!nonstrict
-- Kingdom economy sim (run: python tools/run_sim.py econ). Reads the REAL Config.luau. Pre-registered pass lines in SIM-REPORT-ECON.md.
local C = require("./_config_sim")
local R = C.RESOURCES
local function cost(def, lvl) local c = {}; for r, n in def.cost do c[r] = math.floor(n * C.COST_GROWTH ^ (lvl - 1) + 0.5) end; return c end

-- 1) structural check: can every level ever be afforded under the storage cap (Housing maxed)?
print("== Storage-cap deadlock check (cost of each level vs cap with Housing L0 / L2) ==")
local bad = 0
for id, def in C.BUILDINGS do
	for lvl = 1, def.maxLevel do
		for r, n in cost(def, lvl) do
			local cap0 = C.STORAGE.base[r]
			local cap2 = math.floor(C.STORAGE.base[r] * (1 + C.STORAGE.perHousingLevel * C.BUILDINGS.Housing.maxLevel + C.STORAGE.perTownHallLevel * (C.BUILDINGS.TownHall.maxLevel - 1)))
			if n > cap2 then print(("  IMPOSSIBLE %s L%d needs %d %s but max storage is %d"):format(id, lvl, n, r, cap2)); bad += 1
			elseif n > cap0 then print(("  needs Housing first: %s L%d needs %d %s > base cap %d (max cap %d)"):format(id, lvl, n, r, cap0, cap2)) end
		end
	end
end
print(bad == 0 and "  no impossible items" or ("  " .. bad .. " impossible items"))

-- 2) progression sim
local function sim(matchesPerDay, winRate, sessionsPerDay, days)
	local res, build, frac = {}, { TownHall = C.TOWNHALL_START or 0 }, {}
	for _, r in R do res[r] = 0; frac[r] = 0 end
	local function cap(r) return math.floor(C.STORAGE.base[r] * (1 + C.STORAGE.perHousingLevel * (build.Housing or 0) + C.STORAGE.perTownHallLevel * (build.TownHall or 0))) end
	local function add(r, n) res[r] = math.min(cap(r), res[r] + n) end
	local doneDay, firstDay, spentLog = nil, nil, 0
	local milestones = {}
	for d = 1, days do
		-- daily spin wheel: expected value per day (weights from Config.WHEEL)
		local totalW = 0
		for _, seg in C.WHEEL do totalW += seg.w end
		for _, r in R do
			local ev = 0
			for _, seg in C.WHEEL do ev += (seg.give[r] or 0) * seg.w / totalW end
			add(r, ev)
		end
		-- production: sessionsPerDay settles, each up to offlineCapHours
		local hours = math.min(24, sessionsPerDay * C.PRODUCTION.offlineCapHours)
		for id, lvl in build do
			local def = C.BUILDINGS[id]
			if def.output8h and lvl > 0 then
				local f = C.PRODUCTION.levelFactor[math.min(lvl, #C.PRODUCTION.levelFactor)]
				for r, n in def.output8h do add(r, math.floor(n * f * hours / C.PRODUCTION.offlineCapHours)) end
			end
		end
		-- battles
		for m = 1, matchesPerDay do
			local scale = C.DIFFICULTY.Normal.reward * (((m * 7919 + d * 104729) % 100) / 100 < winRate and 1 or C.PARTIAL_REWARD)
			for r, base in C.BRU do add(r, math.floor(base * scale + 0.5)) end
		end
		-- spend: buy the cheapest-total affordable upgrade repeatedly
		local progress = true
		while progress do
			progress = false
			local best, bc
			for id, def in C.BUILDINGS do
				local lvl = build[id] or 0
				local hallOk = not C.townHallNeed or (build.TownHall or 0) >= C.townHallNeed(id, lvl + 1)
				if lvl < def.maxLevel and hallOk then
					local c, ok, tot = cost(def, lvl + 1), true, 0
					for r, n in c do if res[r] < n then ok = false end; tot += n end
					if ok and (not best or tot < bc) then best, bc = id, tot end
				end
			end
			if best then
				for r, n in cost(C.BUILDINGS[best], (build[best] or 0) + 1) do res[r] -= n end
				build[best] = (build[best] or 0) + 1
				milestones[#milestones + 1] = ("d%d:%s%d"):format(d, best, build[best])
				progress = true
				firstDay = firstDay or d
			end
		end
		local all = true
		for id, def in C.BUILDINGS do if (build[id] or 0) < def.maxLevel then all = false end end
		if all and not doneDay then doneDay = d end
	end
	local pending = {}
	for id, def in C.BUILDINGS do if (build[id] or 0) < def.maxLevel then table.insert(pending, ("%s%d/%d"):format(id, build[id] or 0, def.maxLevel)) end end
	return firstDay, doneDay, pending, milestones
end

print("\n== Progression (60 days). 'first' = day of first purchase; 'done' = all buildings max ==")
for _, mpd in { 1, 3, 6 } do
	for _, wr in { 0.5, 0.8 } do
		local first, done, pending, ms = sim(mpd, wr, 2, 60)
		print(("matches/day=%d win=%.0f%% first=%s done=%s pending=%s"):format(mpd, wr * 100, tostring(first), tostring(done), table.concat(pending, ",")))
	end
end
local _, _, _, ms = sim(3, 0.8, 2, 30)
local function dayOf(list, tag) for _, m in list do if string.find(m, ":" .. tag .. "$") then return tonumber(string.match(m, "^d(%d+)")) end end return nil end
print(("Gate days (3/day, 80%%): Blacksmith1=%s Stable1=%s TownHall2=%s TownHall3=%s"):format(tostring(dayOf(ms, "Blacksmith1")), tostring(dayOf(ms, "Stable1")), tostring(dayOf(ms, "TownHall2")), tostring(dayOf(ms, "TownHall3"))))
print("\nTimeline (3 matches/day, 80% win, first 30 days): " .. table.concat(ms, " "))
-- income summary per day
local inc = {}
for _, r in R do inc[r] = C.BRU[r] * 3 end
print(("\nBattle income at 3 wins/day: wood %d stone %d iron %d gold %d food %d; offline production at max (all buildings L2) per 8h: wood 15 stone 8 iron 2 gold 11 food 3"):format(inc.wood, inc.stone, inc.iron, inc.gold, inc.food))
