--!strict
--[[
	Sim.luau — the Lanternfall game rules. Ported from prototype/src/sim/sim.ts.

	PURE LUAU: no Instances, no Workspace, no os.clock, no math.random. The server owns one Sim,
	calls sim:step() 20 times per second (x game speed), changes it only through sim:apply(action),
	and draws it with WorldView. That split means you can debug rules without touching visuals,
	and run a whole night headless (see tests/headless.luau).

	One tick, in order (see Sim.step):
	  1. build timer / wave spawners
	  2. light map (towers + every hero's lantern) if something moved
	  3. creatures walk the flow field; leaks cost lives
	  4. towers pick targets, beams paint tiles, colour mixes apply, damage
	  5. heroes strike the nearest visible creature
	  6. deaths: gold, splits, amber bursts
	  7. win / lose / wave-cleared checks

	Differences from the web prototype (on purpose):
	  * Several heroes (one per player, co-op). A hero is a player's avatar, so its position is
	    pushed in with setHeroPosition() instead of a "moveHero" action.
	  * No Wick Lamp tower (MVP has Gold, Red, Blue only).
	  * Picking a light/boon doesn't freeze the game; it only pauses the build timer.
	  * Next wave can be called during a wave (Config.EARLY_CALL_* / FREE_CALL_*).
]]

local Fixed = require(script.Parent.Fixed)
local Colors = require(script.Parent.Colors)
local Config = require(script.Parent.Config)
local Map = require(script.Parent.Map)
local Rng = require(script.Parent.Rng)

local TILE = Fixed.TILE
local HALF_TILE = Fixed.HALF_TILE
local pct = Fixed.pct
local tileCenter = Fixed.tileCenter
local toTile = Fixed.toTile

-- ============================================================ types

export type Phase = "build" | "wave" | "won" | "lost"
export type TargetMode = "first" | "last" | "strong"

export type Enemy = {
	uid: number, -- stable id (used by WorldView to match parts)
	kind: string,
	def: Config.EnemyDef,
	alive: boolean,
	x: number, -- units
	y: number,
	px: number, -- position at the start of the tick (for smooth rendering)
	py: number,
	hp: number,
	maxHp: number,
	waypoint: number, -- tile index it is walking to
	slowTicks: number,
	slowPct: number,
	dotTicks: number, -- violet burn
	kindledTicks: number, -- amber: bursts on death
	shredTicks: number, -- green: armour ignored
	staggerTicks: number, -- white: bosses stop briefly
	staggerCd: number,
	mask: number, -- beam colours on its tile this tick
	seen: boolean, -- can towers see it this tick
}

export type Tower = {
	id: number,
	kind: Config.TowerKind,
	tx: number,
	ty: number,
	level: number,
	targeting: TargetMode,
	target: Enemy?, -- creature being beamed this tick
	invested: number, -- gold spent, for refunds
}

export type Hero = {
	userId: number,
	active: boolean, -- false while the avatar is dead / off the board
	x: number,
	y: number,
	target: Enemy?,
	lightTile: number,
}

export type PickOption = { kind: "color", color: number } | { kind: "boon", boon: string }

export type SimEvent = {
	type: string, -- waveStart, waveEnd, kill, leak, burst, mix, stagger, boss, pickReady, won, lost
	wave: number?,
	x: number?,
	y: number?,
	kind: string?,
	gold: number?,
	lives: number?,
	mix: string?,
	bonus: number?,
	interest: number?,
	keepers: number?,
}

export type Action =
	{ type: "build", kind: string, x: number, y: number }
	| { type: "upgrade", towerId: number }
	| { type: "sell", towerId: number }
	| { type: "setTargeting", towerId: number, mode: string }
	| { type: "hireKeeper" }
	| { type: "callWave" }
	| { type: "pick", index: number }

type Spawner = { kind: string, remaining: number, every: number, nextTick: number }

type SimFields = {
	seed: number,
	map: Map.GameMap,
	waves: { Config.WaveDef },
	tick: number,
	phase: Phase,
	wave: number, -- 1-based current (or last finished) wave; 0 before the first
	paidThrough: number, -- last wave whose end-of-wave gold was paid
	buildTicksLeft: number,
	waveTick: number, -- ticks since the latest wave started
	gold: number,
	lives: number,
	kills: number,
	keepers: number,
	colors: { number },
	boons: { string },
	pickOptions: { PickOption }, -- non-empty = a 1-of-3 pick is waiting
	queuedPicks: number,
	towers: { Tower },
	heroes: { [number]: Hero }, -- by userId
	heroOrder: { number }, -- userIds in join order (deterministic loops)
	towerAt: { [number]: number }, -- tower id per tile, or -1
	enemies: { Enemy },
	lightCount: { [number]: number }, -- light sources covering each tile
	beamMask: { [number]: number }, -- beam colours painted on each tile this tick
	events: { SimEvent },
	rng: Rng.Rng,
	nextTowerId: number,
	nextEnemyUid: number,
	lightDirty: boolean,
	paintedTiles: { number },
	spawners: { Spawner },
}

local Sim = {}
Sim.__index = Sim

export type Sim = typeof(setmetatable({} :: SimFields, Sim))

local MAX_PENDING_EVENTS = 2000

-- ============================================================ construction

function Sim.new(seed: number, mapDef: Map.MapDef?, waves: { Config.WaveDef }?): Sim
	assert(seed == math.floor(seed), "Sim seed must be a whole number")
	local map = Map.parse(mapDef or (Config.MAP :: Map.MapDef))
	local n = map.width * map.height
	local towerAt: { [number]: number } = {}
	local lightCount: { [number]: number } = {}
	local beamMask: { [number]: number } = {}
	for i = 0, n - 1 do
		towerAt[i] = -1
		lightCount[i] = 0
		beamMask[i] = 0
	end

	local self = setmetatable({
		seed = seed,
		map = map,
		waves = waves or Config.WAVES,
		tick = 0,
		phase = "build" :: Phase,
		wave = 0,
		paidThrough = 0,
		buildTicksLeft = Config.FIRST_BUILD_TICKS,
		waveTick = 0,
		gold = Config.START_GOLD,
		lives = Config.START_LIVES,
		kills = 0,
		keepers = 0,
		colors = { Colors.Gold },
		boons = {},
		pickOptions = {},
		queuedPicks = 0,
		towers = {},
		heroes = {},
		heroOrder = {},
		towerAt = towerAt,
		enemies = {},
		lightCount = lightCount,
		beamMask = beamMask,
		events = {},
		rng = Rng.new(seed),
		nextTowerId = 1,
		nextEnemyUid = 1,
		lightDirty = true,
		paintedTiles = {},
		spawners = {},
	} :: SimFields, Sim)
	assert(#self.waves > 0, "Sim needs at least one wave")
	return self
end

-- ============================================================ queries

function Sim.isOver(self: Sim): boolean
	return self.phase == "won" or self.phase == "lost"
end

--- Deep fog shrinks every light. True during wave 11+ and the build phase before it.
function Sim.deepFog(self: Sim): boolean
	if self.phase == "wave" then
		return self.wave >= Config.DEEP_FOG_FROM_WAVE
	end
	return self.wave + 1 >= Config.DEEP_FOG_FROM_WAVE
end

--- The wave the players are preparing for (build) or fighting (wave).
function Sim.upcomingWave(self: Sim): Config.WaveDef?
	if self.phase == "wave" then
		return self.waves[self.wave]
	end
	return self.waves[self.wave + 1]
end

function Sim.getTower(self: Sim, id: number): Tower?
	for _, t in self.towers do
		if t.id == id then
			return t
		end
	end
	return nil
end

function Sim.towerAtTile(self: Sim, tx: number, ty: number): Tower?
	if tx < 0 or ty < 0 or tx >= self.map.width or ty >= self.map.height then
		return nil
	end
	local id = self.towerAt[ty * self.map.width + tx]
	return if id >= 0 then self:getTower(id) else nil
end

function Sim.boonCount(self: Sim, boon: string): number
	local c = 0
	for _, b in self.boons do
		if b == boon then
			c += 1
		end
	end
	return c
end

function Sim.hasBoon(self: Sim, boon: string): boolean
	return self:boonCount(boon) > 0
end

function Sim.hasColor(self: Sim, color: number): boolean
	return table.find(self.colors, color) ~= nil
end

function Sim.buildCost(self: Sim, kind: string): number
	local base = Config.TOWERS[kind].cost
	return if self:hasBoon("thrift") then base - pct(base, Config.THRIFT_PCT) else base
end

--- Cost of the next level, or nil at max level.
function Sim.upgradeCost(self: Sim, t: Tower): number?
	if t.level >= Config.MAX_LEVEL then
		return nil
	end
	return Config.TOWERS[t.kind].upgradeCosts[t.level]
end

function Sim.sellValue(self: Sim, t: Tower): number
	return pct(t.invested, if self.phase == "wave" then Config.SELL_PCT_WAVE else Config.SELL_PCT_BUILD)
end

function Sim.towerRange(self: Sim, t: Tower): number
	local r = Config.TOWERS[t.kind].range + (t.level - 1) * Config.LEVEL_RANGE_BONUS
	if self:hasBoon("longWicks") then
		r += HALF_TILE
	end
	return r
end

function Sim.lightRadius(self: Sim, t: Tower): number
	local r = self:towerRange(t)
	if self:deepFog() then
		r -= Config.DEEP_FOG_LIGHT_PENALTY
	end
	return math.max(r, HALF_TILE)
end

function Sim.heroLightRadius(self: Sim): number
	if self:deepFog() then
		return math.max(HALF_TILE, Config.HERO.light - Config.DEEP_FOG_LIGHT_PENALTY)
	end
	return Config.HERO.light
end

local POWER_BOON = { [Colors.Gold] = "goldPower", [Colors.Red] = "redPower", [Colors.Blue] = "bluePower" } :: { [number]: string }

function Sim.towerDamage(self: Sim, t: Tower): number
	local def = Config.TOWERS[t.kind]
	local d = def.damage
	for _ = 2, t.level do
		d = pct(d, Config.LEVEL_DAMAGE_PCT)
	end
	local power = POWER_BOON[def.color]
	if power then
		d += pct(d, Config.BOON_POWER_PCT * self:boonCount(power))
	end
	return d
end

function Sim.heroDamage(self: Sim): number
	local h = Config.HERO
	return h.damage + pct(h.damage, h.damagePerWavePct * math.max(0, self.wave - 1))
end

function Sim.canBuildOn(self: Sim, tx: number, ty: number): boolean
	if tx < 0 or ty < 0 or tx >= self.map.width or ty >= self.map.height then
		return false
	end
	local i = ty * self.map.width + tx
	return self.map.tiles[i] == Map.Tile.Ground and self.towerAt[i] == -1
end

--- Creatures on the field + creatures still waiting to spawn.
function Sim.enemiesLeft(self: Sim): number
	local n = #self.enemies
	for _, s in self.spawners do
		n += s.remaining
	end
	return n
end

--- Gold the next end-of-wave payout would give right now (for the HUD).
function Sim.interestPreview(self: Sim): number
	local cap = Config.INTEREST_CAP + Config.OIL_RESERVES_CAP * self:boonCount("oilReserves")
	return math.min(pct(self.gold, Config.INTEREST_PCT), cap)
end

--- Can the next wave be called now? Returns (ok, reason-if-not).
function Sim.canCallWave(self: Sim): (boolean, string?)
	if self:isOver() then
		return false, "The night is over"
	end
	if self.phase == "build" then
		return true, nil
	end
	-- phase == "wave"
	if self.wave >= #self.waves then
		return false, "This is the last wave"
	end
	if self:enemiesLeft() <= Config.EARLY_CALL_MAX_ENEMIES then
		return true, nil
	end
	if self.wave > Config.FREE_CALL_AFTER_WAVE and self.waveTick >= Fixed.secs(Config.FREE_CALL_AFTER_SECS) then
		return true, nil
	end
	if self.wave > Config.FREE_CALL_AFTER_WAVE then
		local left = math.ceil((Fixed.secs(Config.FREE_CALL_AFTER_SECS) - self.waveTick) / Fixed.TICK_RATE)
		return false, `Call early at {Config.EARLY_CALL_MAX_ENEMIES} creatures left, or in {left}s`
	end
	return false, `Call early when {Config.EARLY_CALL_MAX_ENEMIES} or fewer creatures are left`
end

-- ============================================================ heroes

--- Adds a hero for a player (call when they join). Does nothing if they already have one.
function Sim.addHero(self: Sim, userId: number)
	if self.heroes[userId] then
		return
	end
	self.heroes[userId] = { userId = userId, active = false, x = 0, y = 0, target = nil, lightTile = -1 }
	table.insert(self.heroOrder, userId)
end

function Sim.removeHero(self: Sim, userId: number)
	if not self.heroes[userId] then
		return
	end
	self.heroes[userId] = nil
	local i = table.find(self.heroOrder, userId)
	if i then
		table.remove(self.heroOrder, i)
	end
	self.lightDirty = true
end

--[[
	Pushes a hero's position (units) from the player's avatar. Pass active=false when the
	avatar is dead or off the board: the hero then neither lights nor fights.
]]
function Sim.setHeroPosition(self: Sim, userId: number, x: number, y: number, active: boolean)
	local h = self.heroes[userId]
	if not h then
		return
	end
	local maxX = self.map.width * TILE - 1
	local maxY = self.map.height * TILE - 1
	h.x = math.clamp(math.floor(x), 0, maxX)
	h.y = math.clamp(math.floor(y), 0, maxY)
	local tile = if active then toTile(h.y) * self.map.width + toTile(h.x) else -1
	if active ~= h.active or tile ~= h.lightTile then
		h.active = active
		h.lightTile = tile
		self.lightDirty = true
	end
end

-- ============================================================ server-only grants (monetization)

function Sim.grantGold(self: Sim, amount: number)
	if not self:isOver() then
		self.gold += math.max(0, math.floor(amount))
	end
end

function Sim.grantLives(self: Sim, amount: number)
	if not self:isOver() then
		self.lives += math.max(0, math.floor(amount))
	end
end

-- ============================================================ actions

local VALID_TARGETING = { first = true, last = true, strong = true }

--[[
	Validates and applies one player action. Invalid actions change nothing.
	Returns (true) or (false, "message to show the player").
]]
function Sim.apply(self: Sim, a: Action): (boolean, string?)
	if self:isOver() then
		return false, "The night is over"
	end

	if a.type == "build" then
		local def = Config.TOWERS[a.kind]
		if not def then
			return false, "Unknown tower"
		end
		if not self:hasColor(def.color) then
			return false, `You have not unlocked {def.name} yet`
		end
		if not self:canBuildOn(a.x, a.y) then
			return false, "Cannot build there"
		end
		local cost = self:buildCost(a.kind)
		if self.gold < cost then
			return false, `Need {cost} gold`
		end
		self.gold -= cost
		local t: Tower = {
			id = self.nextTowerId,
			kind = def.kind,
			tx = a.x,
			ty = a.y,
			level = 1,
			targeting = "first",
			target = nil,
			invested = cost,
		}
		self.nextTowerId += 1
		table.insert(self.towers, t)
		self.towerAt[a.y * self.map.width + a.x] = t.id
		self.lightDirty = true
		return true, nil
	elseif a.type == "upgrade" then
		local t = self:getTower(a.towerId)
		if not t then
			return false, "No such tower"
		end
		local cost = self:upgradeCost(t)
		if cost == nil then
			return false, "Already max level"
		end
		if self.gold < cost then
			return false, `Need {cost} gold`
		end
		self.gold -= cost
		t.invested += cost
		t.level += 1
		self.lightDirty = true
		return true, nil
	elseif a.type == "sell" then
		local t = self:getTower(a.towerId)
		if not t then
			return false, "No such tower"
		end
		self.gold += self:sellValue(t)
		table.remove(self.towers, table.find(self.towers, t) :: number)
		self.towerAt[t.ty * self.map.width + t.tx] = -1
		self.lightDirty = true
		return true, nil
	elseif a.type == "setTargeting" then
		local t = self:getTower(a.towerId)
		if not t then
			return false, "No such tower"
		end
		if not VALID_TARGETING[a.mode] then
			return false, "Bad targeting mode"
		end
		t.targeting = a.mode :: TargetMode
		return true, nil
	elseif a.type == "hireKeeper" then
		if self.keepers >= Config.KEEPER_CAP then
			return false, `Max {Config.KEEPER_CAP} wick-keepers`
		end
		if self.gold < Config.KEEPER_COST then
			return false, `Need {Config.KEEPER_COST} gold`
		end
		self.gold -= Config.KEEPER_COST
		self.keepers += 1
		return true, nil
	elseif a.type == "callWave" then
		local ok, reason = self:canCallWave()
		if not ok then
			return false, reason
		end
		if self.phase == "build" then
			-- Reward for skipping the rest of the build timer.
			self.gold += (self.buildTicksLeft // Fixed.TICK_RATE) * Config.CALL_EARLY_GOLD_PER_SEC
		else
			-- Called during a wave: pay the current wave's end-of-wave gold now.
			self:payWave()
		end
		self:startWave()
		return true, nil
	elseif a.type == "pick" then
		local opt = self.pickOptions[a.index]
		if not opt then
			return false, "Nothing to pick"
		end
		if opt.kind == "color" then
			table.insert(self.colors, opt.color)
		else
			self:applyBoon(opt.boon)
		end
		self.pickOptions = {}
		self.lightDirty = true
		if self.queuedPicks > 0 then
			self.queuedPicks -= 1
			self:offerPick()
		end
		return true, nil
	end
	return false, "Unknown action"
end

function Sim.applyBoon(self: Sim, boon: string)
	table.insert(self.boons, boon)
	if boon == "spareLives" then
		self.lives += 5
	end
end

--- Takes all events produced since the last call.
function Sim.drainEvents(self: Sim): { SimEvent }
	local out = self.events
	self.events = {}
	return out
end

function Sim.pushEvent(self: Sim, ev: SimEvent)
	table.insert(self.events, ev)
end

-- ============================================================ stepping

--- Advances the game by one fixed tick (1/20 s of game time).
function Sim.step(self: Sim)
	if #self.events > MAX_PENDING_EVENTS then
		self.events = {} -- nobody is draining; don't grow forever
	end
	self.tick += 1

	if self.phase == "build" then
		if #self.pickOptions == 0 then -- build timer waits while a pick is open
			self.buildTicksLeft -= 1
			if self.buildTicksLeft <= 0 then
				self:startWave()
			end
		end
	elseif self.phase == "wave" then
		self.waveTick += 1
		self:runSpawners()
	end

	if self.lightDirty then
		self:recomputeLight()
	end
	if self.phase == "wave" or #self.enemies > 0 then
		self:moveEnemies()
		self:fireTowers()
		self:resolveDeaths()
		self:compactEnemies()
	end

	if self.phase == "wave" and self.lives <= 0 then
		self.lives = 0
		self.phase = "lost"
		self:pushEvent({ type = "lost" })
	elseif self.phase == "wave" and #self.spawners == 0 and #self.enemies == 0 then
		self:endWave()
	end
end

function Sim.startWave(self: Sim)
	local def = self.waves[self.wave + 1]
	assert(def, `startWave: no wave {self.wave + 1}`)
	self.wave += 1
	self.phase = "wave"
	self.waveTick = 0
	self.buildTicksLeft = 0
	-- Append, don't replace: an early call keeps the previous wave's unspawned creatures coming.
	for _, grp in def.groups do
		table.insert(self.spawners, { kind = grp.kind, remaining = grp.count, every = grp.every, nextTick = grp.delay })
	end
	self.lightDirty = true -- deep fog may start now
	self:pushEvent({ type = "waveStart", wave = self.wave })
end

--- Pays end-of-wave gold for the current wave (once) and opens a pick if due.
function Sim.payWave(self: Sim)
	if self.wave <= self.paidThrough then
		return
	end
	self.paidThrough = self.wave
	local bonus = Config.WAVE_BONUS_BASE + Config.WAVE_BONUS_PER_WAVE * self.wave
	local interest = self:interestPreview()
	local perKeeper = Config.KEEPER_GOLD + (if self:hasBoon("keeperGuild") then Config.KEEPER_GUILD_GOLD else 0)
	local keepers = self.keepers * perKeeper
	self.gold += bonus + interest + keepers
	self:pushEvent({ type = "waveEnd", wave = self.wave, bonus = bonus, interest = interest, keepers = keepers })

	if table.find(Config.PICK_AFTER_WAVES, self.wave) and self.wave < #self.waves then
		if #self.pickOptions > 0 then
			self.queuedPicks += 1
		else
			self:offerPick()
		end
	end
end

function Sim.endWave(self: Sim)
	self:payWave()
	if self.wave >= #self.waves then
		self.phase = "won"
		self:pushEvent({ type = "won" })
		return
	end
	self.phase = "build"
	self.buildTicksLeft = Config.BUILD_TICKS
	self.lightDirty = true
end

--- Rolls a 1-of-3 pick: up to two missing light colours, the rest boons.
function Sim.offerPick(self: Sim)
	local missing: { number } = {}
	for _, c in Colors.ALL do
		if not self:hasColor(c) then
			table.insert(missing, c)
		end
	end
	self.rng:shuffle(missing)

	local opts: { PickOption } = {}
	for i = 1, math.min(2, #missing) do
		table.insert(opts, { kind = "color", color = missing[i] })
	end

	local pool: { string } = {}
	for _, id in Config.BOON_ORDER do
		local b = Config.BOONS[id]
		local colorOk = b.needs == nil or self:hasColor(b.needs :: number)
		if colorOk and (b.stacks or not self:hasBoon(id)) then
			table.insert(pool, id)
		end
	end
	self.rng:shuffle(pool)
	local i = 1
	while #opts < 3 and i <= #pool do
		table.insert(opts, { kind = "boon", boon = pool[i] })
		i += 1
	end

	if #opts > 0 then
		self.pickOptions = opts
		self:pushEvent({ type = "pickReady" })
	end
end

function Sim.runSpawners(self: Sim)
	local still: { Spawner } = {}
	for _, s in self.spawners do
		while s.remaining > 0 and self.waveTick >= s.nextTick do
			self:spawn(s.kind, nil)
			s.remaining -= 1
			s.nextTick += math.max(1, s.every)
		end
		if s.remaining > 0 then
			table.insert(still, s)
		end
	end
	self.spawners = still
end

--- Spawns at the map's spawn tile, or on top of `from` (for splits).
function Sim.spawn(self: Sim, kind: string, from: Enemy?): Enemy
	local def = Config.ENEMIES[kind]
	local w = self.map.width
	local x, y, wp
	if from then
		x, y, wp = from.x, from.y, from.waypoint
	else
		local tile = self.map.spawn
		x, y, wp = tileCenter(tile % w), tileCenter(tile // w), tile
	end
	local hp = pct(def.hp, Config.waveHpPct(math.max(1, self.wave)))
	local e: Enemy = {
		uid = self.nextEnemyUid,
		kind = kind,
		def = def,
		alive = true,
		x = x,
		y = y,
		px = x,
		py = y,
		hp = hp,
		maxHp = hp,
		waypoint = wp,
		slowTicks = 0,
		slowPct = 0,
		dotTicks = 0,
		kindledTicks = 0,
		shredTicks = 0,
		staggerTicks = 0,
		staggerCd = 0,
		mask = 0,
		seen = false,
	}
	self.nextEnemyUid += 1
	table.insert(self.enemies, e)
	if def.boss then
		self:pushEvent({ type = "boss", kind = kind })
	end
	return e
end

--- Drops dead creatures from the list (keeps order, so loops stay deterministic).
function Sim.compactEnemies(self: Sim)
	local alive: { Enemy } = {}
	for _, e in self.enemies do
		if e.alive then
			table.insert(alive, e)
		end
	end
	self.enemies = alive
end

-- ------------------------------------------------------------ movement

function Sim.moveEnemies(self: Sim)
	local width = self.map.width
	local flow = self.map.flow
	local exit = self.map.exit
	for _, e in self.enemies do
		if not e.alive then
			continue
		end
		e.px, e.py = e.x, e.y
		if e.staggerCd > 0 then
			e.staggerCd -= 1
		end
		if e.staggerTicks > 0 then
			e.staggerTicks -= 1
			continue
		end
		local speed = e.def.speed
		if e.slowTicks > 0 then
			speed -= pct(speed, e.slowPct)
			e.slowTicks -= 1
			if e.slowTicks == 0 then
				e.slowPct = 0
			end
		end
		-- Walk toward the waypoint tile centre; on arrival take the next step from the flow field.
		local budget = speed
		local guard = 0
		while budget > 0 and guard < 4 do
			guard += 1
			local wp = e.waypoint
			local wx = tileCenter(wp % width)
			local wy = tileCenter(wp // width)
			local dx = wx - e.x
			local dy = wy - e.y
			local dist = math.abs(dx) + math.abs(dy)
			if dist == 0 then
				if wp == exit then
					break
				end
				local nxt = flow.nextTile[wp]
				if nxt < 0 then
					break -- stranded; can't happen on a validated map
				end
				e.waypoint = nxt
				continue
			end
			local stepLen = math.min(budget, dist)
			-- Lanes are orthogonal: move along x first, then y.
			local mx = math.sign(dx) * math.min(math.abs(dx), stepLen)
			local my = math.sign(dy) * math.min(math.abs(dy), stepLen - math.abs(mx))
			e.x += mx
			e.y += my
			budget -= math.abs(mx) + math.abs(my)
		end
		if e.waypoint == exit and e.x == tileCenter(exit % width) and e.y == tileCenter(exit // width) then
			self.lives -= e.def.lives
			self:pushEvent({ type = "leak", kind = e.kind, lives = e.def.lives })
			e.alive = false
		end
	end
end

--- Distance left to the exit in units. Smaller = further along the lane.
function Sim.remaining(self: Sim, e: Enemy): number
	local w = self.map.width
	local wp = e.waypoint
	return self.map.flow.dist[wp] * TILE + math.abs(tileCenter(wp % w) - e.x) + math.abs(tileCenter(wp // w) - e.y)
end

-- ------------------------------------------------------------ light

function Sim.ensureLight(self: Sim)
	if self.lightDirty then
		self:recomputeLight()
	end
end

function Sim.recomputeLight(self: Sim)
	self.lightDirty = false
	local width, height = self.map.width, self.map.height
	local lc = self.lightCount
	for i = 0, width * height - 1 do
		lc[i] = 0
	end
	local function addSource(tx: number, ty: number, r: number)
		local r2 = r * r
		local cx, cy = tileCenter(tx), tileCenter(ty)
		local span = math.ceil(r / TILE)
		for y = math.max(0, ty - span), math.min(height - 1, ty + span) do
			for x = math.max(0, tx - span), math.min(width - 1, tx + span) do
				local dx = tileCenter(x) - cx
				local dy = tileCenter(y) - cy
				if dx * dx + dy * dy <= r2 then
					local i = y * width + x
					lc[i] = math.min(255, lc[i] + 1)
				end
			end
		end
	end
	for _, t in self.towers do
		addSource(t.tx, t.ty, self:lightRadius(t))
	end
	local hl = self:heroLightRadius()
	for _, userId in self.heroOrder do
		local h = self.heroes[userId]
		if h.active and h.lightTile >= 0 then
			addSource(h.lightTile % width, h.lightTile // width, hl)
		end
	end
end

function Sim.tileOf(self: Sim, e: Enemy): number
	local tx = math.clamp(toTile(e.x), 0, self.map.width - 1)
	local ty = math.clamp(toTile(e.y), 0, self.map.height - 1)
	return ty * self.map.width + tx
end

--- Normal creatures: tile is lit. Hidden (Veilers): two lights, or standing in white light.
function Sim.visible(self: Sim, e: Enemy): boolean
	local lit = self.lightCount[self:tileOf(e)]
	if not e.def.hidden then
		return lit >= 1
	end
	return lit >= 2 or Colors.mixOf(e.mask) == "white"
end

-- ------------------------------------------------------------ towers & heroes

function Sim.fireTowers(self: Sim)
	for _, i in self.paintedTiles do
		self.beamMask[i] = 0
	end
	table.clear(self.paintedTiles)

	for _, e in self.enemies do
		if e.alive then
			e.seen = self:visible(e)
		end
	end

	-- 1. Acquire targets and paint beams onto the grid.
	for _, t in self.towers do
		local target = self:pickTarget(t)
		t.target = target
		if target then
			self:paintBeam(t.tx, t.ty, toTile(target.x), toTile(target.y), Config.TOWERS[t.kind].color)
		end
	end

	-- 2. Mix effects for every creature standing in coloured light.
	for _, e in self.enemies do
		if not e.alive then
			continue
		end
		local prevMix = Colors.mixOf(e.mask)
		e.mask = self.beamMask[self:tileOf(e)]
		local mix = Colors.mixOf(e.mask)
		if mix ~= "none" and Colors.MIX_PRIORITY[mix] > Colors.MIX_PRIORITY[prevMix] then
			self:pushEvent({ type = "mix", x = e.x, y = e.y, mix = mix })
		end
		if mix == "violet" then
			self:slow(e, Config.VIOLET_SLOW, Config.VIOLET_TICKS)
			e.dotTicks = Config.VIOLET_TICKS
		elseif mix == "amber" then
			e.kindledTicks = Config.AMBER_TICKS
		elseif mix == "green" then
			e.shredTicks = Config.GREEN_TICKS
		elseif mix == "white" then
			e.shredTicks = Config.GREEN_TICKS
			e.kindledTicks = Config.AMBER_TICKS
			if e.def.boss and e.staggerCd == 0 then
				e.staggerTicks = Config.STAGGER_TICKS
				e.staggerCd = Config.STAGGER_COOLDOWN
				self:pushEvent({ type = "stagger", x = e.x, y = e.y })
			end
		end
		if e.dotTicks > 0 then -- violet burn
			e.dotTicks -= 1
			self:hurt(e, Config.VIOLET_DOT, 100)
		end
		if e.kindledTicks > 0 and mix ~= "amber" and mix ~= "white" then
			e.kindledTicks -= 1
		end
		if e.shredTicks > 0 and mix ~= "green" and mix ~= "white" then
			e.shredTicks -= 1
		end
	end

	-- 3. Beam damage.
	for _, t in self.towers do
		local target = t.target
		if target and target.alive then
			local def = Config.TOWERS[t.kind]
			self:hurt(target, self:towerDamage(t), def.armorPierce)
			if def.slow > 0 then
				self:slow(target, def.slow, 2)
			end
		end
	end

	-- 4. Each hero strikes the visible creature closest to it.
	local r2 = Config.HERO.range * Config.HERO.range
	local heroDmg = self:heroDamage()
	for _, userId in self.heroOrder do
		local h = self.heroes[userId]
		h.target = nil
		if not h.active then
			continue
		end
		local bestD = math.huge
		for _, e in self.enemies do
			if e.alive and e.seen then
				local dx, dy = e.x - h.x, e.y - h.y
				local d = dx * dx + dy * dy
				if d <= r2 and d < bestD then
					bestD = d
					h.target = e
				end
			end
		end
		if h.target then
			self:hurt(h.target, heroDmg, Config.HERO.armorPierce)
		end
	end
end

function Sim.pickTarget(self: Sim, t: Tower): Enemy?
	local r = self:towerRange(t)
	local r2 = r * r
	local cx, cy = tileCenter(t.tx), tileCenter(t.ty)
	local best: Enemy? = nil
	local bestScore = 0
	for _, e in self.enemies do
		if not e.alive or not e.seen then
			continue
		end
		local dx, dy = e.x - cx, e.y - cy
		if dx * dx + dy * dy > r2 then
			continue
		end
		local score
		if t.targeting == "first" then
			score = -self:remaining(e)
		elseif t.targeting == "last" then
			score = self:remaining(e)
		else -- strong
			score = e.hp
		end
		-- Ties go to the earlier creature in the list (deterministic).
		if best == nil or score > bestScore then
			best = e
			bestScore = score
		end
	end
	return best
end

--- Integer Bresenham line from tower tile to target tile; every tile on it gets the colour.
function Sim.paintBeam(self: Sim, x0: number, y0: number, x1: number, y1: number, color: number)
	local w, h = self.map.width, self.map.height
	local dx = math.abs(x1 - x0)
	local dy = -math.abs(y1 - y0)
	local sx = if x0 < x1 then 1 else -1
	local sy = if y0 < y1 then 1 else -1
	local err = dx + dy
	local x, y = x0, y0
	for _ = 1, 256 do
		if x >= 0 and y >= 0 and x < w and y < h then
			local i = y * w + x
			if self.beamMask[i] == 0 then
				table.insert(self.paintedTiles, i)
			end
			self.beamMask[i] = bit32.bor(self.beamMask[i], color)
		end
		if x == x1 and y == y1 then
			break
		end
		local e2 = 2 * err
		if e2 >= dy then
			err += dy
			x += sx
		end
		if e2 <= dx then
			err += dx
			y += sy
		end
	end
end

function Sim.slow(self: Sim, e: Enemy, percent: number, ticks: number)
	if percent >= e.slowPct then
		e.slowPct = percent
		e.slowTicks = math.max(e.slowTicks, ticks)
	end
end

--- Applies damage after armour, shred and mix bonuses. Deaths are resolved later in the tick.
function Sim.hurt(self: Sim, e: Enemy, amount: number, armorPierce: number)
	if not e.alive or e.hp <= 0 then
		return
	end
	local shred = e.shredTicks > 0
	local armor = if shred then 0 else e.def.armor - pct(e.def.armor, armorPierce)
	local dmg = amount - pct(amount, armor)
	local mix = Colors.mixOf(e.mask)
	if mix == "white" then
		dmg += pct(dmg, Config.WHITE_BONUS_PCT)
	elseif shred then
		dmg += pct(dmg, Config.GREEN_BONUS_PCT)
	end
	e.hp -= math.max(1, dmg)
end

function Sim.resolveDeaths(self: Sim)
	local w = self.map.width
	-- Amber bursts can kill more creatures, so repeat until nothing new dies (bounded).
	for _ = 1, 64 do
		local any = false
		local count = #self.enemies -- splits added this pass are handled next pass
		for idx = 1, count do
			local e = self.enemies[idx]
			if not e.alive or e.hp > 0 then
				continue
			end
			any = true
			local x, y = e.x, e.y
			local gold = e.def.bounty + self:boonCount("bounty")
			self.gold += gold
			self.kills += 1
			self:pushEvent({ type = "kill", x = x, y = y, kind = e.kind, gold = gold })
			local splitInto = e.def.splitInto
			if splitInto then
				for k = 0, 1 do
					local c = self:spawn(splitInto, e)
					-- Nudge the halves apart along the lane so they don't overlap exactly.
					local back = if k == 0 then 0 else 160
					c.x -= math.sign(tileCenter(c.waypoint % w) - x) * back
					c.y -= math.sign(tileCenter(c.waypoint // w) - y) * back
					c.px, c.py = c.x, c.y
				end
			end
			e.alive = false
			if e.kindledTicks > 0 then
				self:burst(x, y)
			end
		end
		if not any then
			return
		end
	end
end

function Sim.burst(self: Sim, x: number, y: number)
	local r2 = Config.AMBER_BURST_RADIUS * Config.AMBER_BURST_RADIUS
	local dmg = pct(Config.AMBER_BURST_DAMAGE, Config.waveHpPct(math.max(1, self.wave)))
	self:pushEvent({ type = "burst", x = x, y = y })
	for _, e in self.enemies do
		if e.alive then
			local dx, dy = e.x - x, e.y - y
			if dx * dx + dy * dy <= r2 then
				self:hurt(e, dmg, 0)
			end
		end
	end
end

return Sim
