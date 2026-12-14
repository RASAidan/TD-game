--[[
	headless.luau — runs whole nights of the pure sim WITHOUT Roblox Studio, using the free
	Luau command line tool (https://github.com/luau-lang/luau/releases, file "luau").

	  luau tests/headless.luau            (run from the roblox folder)

	It fakes Roblox's `script.Parent.X` requires so the files in src/shared load unchanged,
	then a simple bot builds towers and plays several seeds. Use it to check balance or to
	catch rule errors fast, before syncing into Studio.
]]

-- `__load(name)` is provided by tests/bundle.py, which wraps each src/shared module so that
-- `require(script.Parent.X)` works outside Roblox.
local loadModule = __load
local Sim = loadModule("Sim")
local Config = loadModule("Config")
local Fixed = loadModule("Fixed")

-- Simple bot: build the cheapest unlocked tower on the ground tile next to the most path tiles.
local function bestTiles(sim)
	local m = sim.map
	local scored = {}
	for y = 0, m.height - 1 do
		for x = 0, m.width - 1 do
			if m.tiles[y * m.width + x] == 0 then
				local n = 0
				for dy = -2, 2 do
					for dx = -2, 2 do
						local xx, yy = x + dx, y + dy
						if xx >= 0 and yy >= 0 and xx < m.width and yy < m.height and m.tiles[yy * m.width + xx] == 1 then
							n += 1
						end
					end
				end
				table.insert(scored, { x = x, y = y, n = n })
			end
		end
	end
	table.sort(scored, function(a, b) return a.n > b.n or (a.n == b.n and (a.y * 100 + a.x) < (b.y * 100 + b.x)) end)
	return scored
end

local function play(seed: number)
	local sim = Sim.new(seed)
	sim:addHero(1)
	local spots = bestTiles(sim)
	local spot = 1
	local kinds = { "beacon", "ember", "prism" }
	local calls = 0
	while not sim:isOver() and sim.tick < 20 * 60 * 30 do
		-- hero stands near the exit lane
		sim:setHeroPosition(1, Fixed.tileCenter(14), Fixed.tileCenter(6), true)
		if #sim.pickOptions > 0 then
			sim:apply({ type = "pick", index = 1 })
		end
		local kind = kinds[(spot - 1) % 3 + 1]
		if not sim:hasColor(Config.TOWERS[kind].color) then kind = "beacon" end
		if spot <= #spots and sim.gold >= sim:buildCost(kind) + 10 then
			local s = spots[spot]
			local ok = sim:apply({ type = "build", kind = kind, x = s.x, y = s.y })
			spot += 1
		elseif #sim.towers > 0 and sim.gold > 150 then
			for _, t in sim.towers do
				local c = sim:upgradeCost(t)
				if c and sim.gold >= c then sim:apply({ type = "upgrade", towerId = t.id }) break end
			end
		end
		if sim.phase == "wave" and sim:canCallWave() then
			if sim:apply({ type = "callWave" }) then calls += 1 end
		end
		sim:step()
		sim:drainEvents()
	end
	print(string.format("seed %d: %s wave %d/%d lives %d gold %d kills %d towers %d earlyCalls %d time %.0fs",
		seed, sim.phase, sim.wave, #sim.waves, sim.lives, sim.gold, sim.kills, #sim.towers, calls, sim.tick / 20))
	return sim
end

-- Rule checks
do
	local sim = Sim.new(1)
	assert(sim:apply({ type = "build", kind = "ember", x = 0, y = 0 }) == false, "red must be locked at start")
	assert(sim:apply({ type = "build", kind = "beacon", x = 0, y = 1 }) == false, "cannot build on path")
	assert(sim:apply({ type = "build", kind = "beacon", x = 4, y = 2 }) == true, "build on ground")
	assert(sim.gold == 70, "gold after build")
	assert(sim:apply({ type = "callWave" }) == true)
	assert(sim.phase == "wave" and sim.gold == 70 + 30, "call early pays 1/s")
	local ok = sim:apply({ type = "callWave" })
	assert(ok == false, "cannot call wave 2 with 10 creatures left")
	print("rule checks passed")
end

for seed = 1, 5 do
	play(seed)
end
