--!strict
--[[
	Config.luau — ALL balance numbers for the Roblox MVP.

	Ported from prototype/src/sim/data.ts so both versions play the same. To tune the game,
	change numbers here and press Play in Studio. Nothing else should hold magic numbers.

	Units reminder (see Fixed.luau): range/light in units (1 tile = 1024), hp x100,
	speeds in units per tick, durations in ticks (20 per second).
]]

local Fixed = require(script.Parent.Fixed)
local Colors = require(script.Parent.Colors)

local tiles = Fixed.tiles
local secs = Fixed.secs
local tilesPerSec = Fixed.tilesPerSec

local Config = {}

-- ============================================================ towers

export type TowerKind = "beacon" | "ember" | "prism"

export type TowerDef = {
	kind: TowerKind,
	name: string,
	blurb: string,
	color: number, -- Colors.Gold / Red / Blue
	cost: number,
	range: number, -- targeting range in units; also the tower's light radius
	damage: number, -- per tick, hp x100
	armorPierce: number, -- percent of armour ignored
	slow: number, -- percent slow while the beam is on the target
	upgradeCosts: { number }, -- cost of level 2, level 3
}

Config.MAX_LEVEL = 3
Config.LEVEL_DAMAGE_PCT = 160 -- each level above 1 multiplies damage by 160%
Config.LEVEL_RANGE_BONUS = tiles(0.5) -- and adds half a tile of range

Config.TOWERS = {
	beacon = {
		kind = "beacon",
		name = "Gold Beacon",
		blurb = "Steady gold beam. Pierces half of armour.",
		color = Colors.Gold,
		cost = 50,
		range = tiles(3),
		damage = 110,
		armorPierce = 50,
		slow = 0,
		upgradeCosts = { 55, 90 },
	},
	ember = {
		kind = "ember",
		name = "Ember Lens",
		blurb = "Short, hot red beam. Big single-target damage.",
		color = Colors.Red,
		cost = 65,
		range = tiles(2.5),
		damage = 190,
		armorPierce = 0,
		slow = 0,
		upgradeCosts = { 70, 110 },
	},
	prism = {
		kind = "prism",
		name = "Frost Prism",
		blurb = "Long cold blue beam. Weak, but slows by 30%.",
		color = Colors.Blue,
		cost = 55,
		range = tiles(3.5),
		damage = 55,
		armorPierce = 0,
		slow = 30,
		upgradeCosts = { 60, 95 },
	},
} :: { [string]: TowerDef }

--- Display order for the build bar (keys 1, 2, 3).
Config.TOWER_ORDER = { "beacon", "ember", "prism" } :: { TowerKind }

Config.TOWER_FOR_COLOR = {
	[Colors.Gold] = "beacon",
	[Colors.Red] = "ember",
	[Colors.Blue] = "prism",
} :: { [number]: TowerKind }

-- ============================================================ hero

--[[
	Every player has exactly ONE hero: their own Roblox avatar ("the Keeper").
	It is the only thing on the field that fights besides towers and the base.
	It auto-attacks the nearest visible creature in reach and its lantern lights the fog.
	Placeholder stats until systems/config/heroes.json is final.
]]
Config.HERO = {
	name = "The Keeper",
	range = tiles(1.6), -- attack reach, units
	light = tiles(2), -- lantern light radius, units
	damage = 150, -- per tick at wave 1, hp x100
	damagePerWavePct = 10, -- +10% of base per wave
	armorPierce = 25,
	walkSpeedStuds = 22, -- Roblox Humanoid.WalkSpeed while on the board
}

-- ============================================================ enemies

export type EnemyKind = "mistling" | "skitter" | "shellback" | "twinnie" | "twinlet" | "veiler" | "hollowbeast" | "cragmaw"

export type EnemyDef = {
	kind: EnemyKind,
	name: string,
	hp: number, -- x100
	speed: number, -- units per tick
	armor: number, -- percent damage reduction
	bounty: number, -- gold on kill
	lives: number, -- lives lost if it reaches the gate
	hidden: boolean, -- needs 2 overlapping lights (or white light) to be targeted
	boss: boolean,
	splitInto: EnemyKind?,
	size: number, -- render size in tiles (Roblox only)
}

local function enemy(kind: EnemyKind, name: string, hp: number, tps: number, armor: number, bounty: number, lives: number, hidden: boolean, boss: boolean, splitInto: EnemyKind?, size: number): EnemyDef
	return {
		kind = kind,
		name = name,
		hp = hp * Fixed.HP_SCALE,
		speed = tilesPerSec(tps),
		armor = armor,
		bounty = bounty,
		lives = lives,
		hidden = hidden,
		boss = boss,
		splitInto = splitInto,
		size = size,
	}
end

--                                kind           name            hp   tiles/s armor bounty lives hidden boss  splits    size
Config.ENEMIES = {
	mistling = enemy("mistling", "Mistling", 40, 1.5, 0, 2, 1, false, false, nil, 0.44),
	skitter = enemy("skitter", "Skitter", 26, 2.6, 0, 2, 1, false, false, nil, 0.36),
	shellback = enemy("shellback", "Shellback", 75, 1.1, 60, 4, 1, false, false, nil, 0.56),
	twinnie = enemy("twinnie", "Twinnie", 50, 1.4, 0, 2, 1, false, false, "twinlet", 0.5),
	twinlet = enemy("twinlet", "Twinlet", 20, 1.9, 0, 1, 1, false, false, nil, 0.3),
	veiler = enemy("veiler", "Veiler", 38, 1.6, 0, 4, 1, true, false, nil, 0.42),
	hollowbeast = enemy("hollowbeast", "Hollowbeast", 650, 1.0, 20, 40, 5, false, true, nil, 0.84),
	cragmaw = enemy("cragmaw", "Old Cragmaw", 2000, 0.75, 30, 0, 20, false, true, nil, 1.04),
} :: { [string]: EnemyDef }

--- Enemy hp multiplier (percent) for a 1-based wave number.
function Config.waveHpPct(wave: number): number
	local w = wave - 1
	return 100 + 20 * w + math.floor((16 * w * w) / 10)
end

-- ============================================================ waves

export type SpawnGroup = { kind: EnemyKind, count: number, every: number, delay: number }
export type WaveDef = { theme: string, groups: { SpawnGroup } }

local function g(kind: EnemyKind, count: number, everySecs: number, delaySecs: number?): SpawnGroup
	return { kind = kind, count = count, every = secs(everySecs), delay = secs(delaySecs or 0) }
end

--- One "night" on Hollow Hills: 15 waves, boss every 5th, Dusk Lord at the end.
Config.WAVES = {
	{ theme = "Mistlings", groups = { g("mistling", 10, 1.6) } },
	{ theme = "Skitters (fast)", groups = { g("skitter", 12, 1.1) } },
	{ theme = "Mixed swarm", groups = { g("mistling", 10, 1.2), g("skitter", 8, 1.2, 5) } },
	{ theme = "Shellbacks (armoured)", groups = { g("shellback", 9, 2), g("mistling", 6, 1.5, 3) } },
	{ theme = "BOSS: Hollowbeast", groups = { g("mistling", 12, 1), g("hollowbeast", 1, 1, 6) } },
	{ theme = "Twinnies (split)", groups = { g("twinnie", 12, 1.4) } },
	{ theme = "Veilers (hidden in fog)", groups = { g("veiler", 10, 1.4), g("mistling", 8, 1.2, 4) } },
	{ theme = "Shellbacks + Skitters", groups = { g("shellback", 10, 1.6), g("skitter", 14, 0.8, 3) } },
	{ theme = "Mixed horde", groups = { g("twinnie", 10, 1.2), g("veiler", 8, 1.5, 3), g("mistling", 12, 0.8, 6) } },
	{ theme = "BOSS: two Hollowbeasts", groups = { g("shellback", 10, 1.3), g("hollowbeast", 2, 5, 5) } },
	{ theme = "Deep fog: Veilers", groups = { g("veiler", 16, 1), g("shellback", 8, 1.6, 4) } },
	{ theme = "Deep fog: Twinnie rush", groups = { g("twinnie", 16, 0.9), g("skitter", 16, 0.6, 5) } },
	{ theme = "Deep fog: everything", groups = { g("shellback", 12, 1.1), g("veiler", 12, 1.1, 2), g("twinnie", 12, 1.1, 4) } },
	{ theme = "Deep fog: the long dark", groups = { g("skitter", 24, 0.5), g("shellback", 14, 1, 3), g("hollowbeast", 2, 6, 8) } },
	{ theme = "DUSK LORD: Old Cragmaw", groups = { g("mistling", 20, 0.6), g("cragmaw", 1, 1, 5), g("veiler", 12, 1, 8) } },
} :: { WaveDef }

--- From this wave on it is "deep fog": every light shrinks by one tile.
Config.DEEP_FOG_FROM_WAVE = 11
Config.DEEP_FOG_LIGHT_PENALTY = tiles(1)

-- ============================================================ economy & pacing (pacing.md)

Config.START_GOLD = 120
Config.START_LIVES = 20
Config.FIRST_BUILD_TICKS = secs(30)
Config.BUILD_TICKS = secs(10)
Config.CALL_EARLY_GOLD_PER_SEC = 1 -- gold per whole second skipped when calling a wave early

--[[
	Calling the next wave WHILE a wave is still running (Aidan's rule, Dec 2026):
	  * normally only when this many creatures or fewer are left (on the field + not yet spawned);
	  * after the first FREE_CALL_AFTER_WAVE waves (so from wave 11 on), once the CURRENT wave has
	    run for FREE_CALL_AFTER_SECS, the next wave can be called whatever the enemy count.
	Calling early pays the current wave's end-of-wave gold right away.
]]
Config.EARLY_CALL_MAX_ENEMIES = 5
Config.FREE_CALL_AFTER_WAVE = 10
Config.FREE_CALL_AFTER_SECS = 300
Config.WAVE_BONUS_BASE = 10
Config.WAVE_BONUS_PER_WAVE = 2
Config.INTEREST_PCT = 5 -- "Lantern Oil": interest on banked gold after each wave
Config.INTEREST_CAP = 50
Config.KEEPER_COST = 50 -- "Wick-keepers" (workers)
Config.KEEPER_GOLD = 7 -- gold per keeper per wave cleared
Config.KEEPER_CAP = 8
Config.SELL_PCT_BUILD = 100
Config.SELL_PCT_WAVE = 70
Config.PICK_AFTER_WAVES = { 3, 6, 9, 12 } -- after clearing these waves, pick 1 of 3

-- ============================================================ mixes

Config.VIOLET_SLOW = 40 -- percent
Config.VIOLET_DOT = 60 -- hp x100 per tick
Config.VIOLET_TICKS = secs(1.5)
Config.AMBER_TICKS = secs(2) -- "kindled" lasts this long after leaving the mix
Config.AMBER_BURST_DAMAGE = 18 * Fixed.HP_SCALE -- scaled by wave hp pct
Config.AMBER_BURST_RADIUS = tiles(1.5)
Config.GREEN_TICKS = secs(2)
Config.GREEN_BONUS_PCT = 15
Config.WHITE_BONUS_PCT = 50
Config.STAGGER_TICKS = secs(0.75)
Config.STAGGER_COOLDOWN = secs(4)

-- ============================================================ boons (run upgrades)

export type BoonDef = {
	id: string,
	name: string,
	text: string,
	needs: number?, -- only offered once you own this colour
	stacks: boolean, -- can be picked more than once
}

Config.BOONS = {
	goldPower = { id = "goldPower", name = "Burnished Gold", text = "Gold beams deal +30% damage.", needs = Colors.Gold, stacks = true },
	redPower = { id = "redPower", name = "Forge Heat", text = "Red beams deal +30% damage.", needs = Colors.Red, stacks = true },
	bluePower = { id = "bluePower", name = "Ground Lenses", text = "Blue beams deal +30% damage.", needs = Colors.Blue, stacks = true },
	longWicks = { id = "longWicks", name = "Long Wicks", text = "All towers +0.5 tile range and light.", needs = nil, stacks = false },
	oilReserves = { id = "oilReserves", name = "Oil Reserves", text = "Lantern Oil interest cap +40.", needs = nil, stacks = true },
	thrift = { id = "thrift", name = "Delver Thrift", text = "New towers cost 15% less.", needs = nil, stacks = false },
	spareLives = { id = "spareLives", name = "Second Gate", text = "Gain 5 lives.", needs = nil, stacks = true },
	bounty = { id = "bounty", name = "Ember Bounty", text = "+1 gold for every creature killed.", needs = nil, stacks = true },
	keeperGuild = { id = "keeperGuild", name = "Keeper Guild", text = "Wick-keepers make +3 gold each.", needs = nil, stacks = false },
} :: { [string]: BoonDef }

--- Fixed order so the 1-of-3 roll is deterministic (Luau table iteration order is not).
Config.BOON_ORDER = { "goldPower", "redPower", "bluePower", "longWicks", "oilReserves", "thrift", "spareLives", "bounty", "keeperGuild" }

Config.BOON_POWER_PCT = 30
Config.THRIFT_PCT = 15
Config.OIL_RESERVES_CAP = 40
Config.KEEPER_GUILD_GOLD = 3

-- ============================================================ map

--[[
	Hollow Hills: Wickhall Gate. 18 x 9 tiles.
	S spawn, E exit (the village gate = main base), '.' path, '#' buildable ground, '~' rocks.
]]
Config.MAP = {
	id = "hollow-hills-1",
	name = "Hollow Hills: Wickhall Gate",
	rows = {
		"##################",
		"S.....############",
		"#####.###...####~#",
		"#~###.###.#.######",
		"#####.....#.######",
		"###########.....##",
		"####~##########.##",
		"###############..E",
		"######~###########",
	},
}

-- ============================================================ Roblox-only settings

Config.TILE_STUDS = 8 -- size of one tile in studs (avatar is ~5 studs tall)
Config.SPEEDS = { 1, 2, 3 } -- game speed options; 3x needs the Swift Night pass (stub)
Config.MAX_ACTIONS_PER_SECOND = 15 -- per player, anti-spam
Config.STATE_SEND_INTERVAL = 0.2 -- seconds between HUD snapshots to clients

--[[
	Monetization stubs. Create these in the Creator Dashboard
	(Monetization > Passes / Developer Products), then paste the numeric ids here.
	While an id is 0, buying it in Studio just grants it for free so you can test the flow.
	Live servers ignore id-0 items.
]]
export type ShopItem = { key: string, kind: "pass" | "product", id: number, name: string, text: string, priceHint: number }

Config.SHOP = {
	{ key = "vip", kind = "pass", id = 0, name = "Lantern VIP", text = "+50 gold at the start of every night you join.", priceHint = 149 },
	{ key = "swift", kind = "pass", id = 0, name = "Swift Night", text = "Unlocks 3x game speed.", priceHint = 99 },
	{ key = "oilFlask", kind = "product", id = 0, name = "Oil Flask", text = "+100 gold right now (shared).", priceHint = 25 },
	{ key = "secondGate", kind = "product", id = 0, name = "Second Gate", text = "+5 lives right now.", priceHint = 35 },
} :: { ShopItem }

Config.VIP_NIGHT_GOLD = 50
Config.OIL_FLASK_GOLD = 100
Config.SECOND_GATE_LIVES = 5

return Config
