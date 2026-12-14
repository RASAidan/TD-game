/**
 * Balance data. Kept as plain tables (no logic) so the same numbers can later be exported
 * to JSON and shared with a Roblox/Luau port, as planned in physics-mechanics.md.
 */
import { Light, type LightColor } from './colors.ts';
import { CREATURE_CFG, ECONOMY, STANDARD_FORMAT, type CreatureCfg } from './config.ts';
import { HP_SCALE, secs, tiles, tilesPerSec } from './fixed.ts';

// ---------------------------------------------------------------- towers

export type TowerKind = 'beacon' | 'ember' | 'prism' | 'lamp';

export interface TowerDef {
  readonly kind: TowerKind;
  readonly name: string;
  readonly blurb: string;
  /** Beam colour, or null for towers that only give light. */
  readonly color: LightColor | null;
  readonly cost: number;
  /** Targeting range in units. Also the tower's light radius. */
  readonly range: number;
  /** Damage per tick (hp x100). */
  readonly damage: number;
  /** Percent of armour this tower ignores. */
  readonly armorPierce: number;
  /** Percent slow applied while the beam is on the target. */
  readonly slow: number;
  /** Upgrade costs for level 2 and 3. */
  readonly upgradeCosts: readonly [number, number];
}

export const MAX_LEVEL = 3;
/** Each level above 1 multiplies damage by this percent and adds range. */
export const LEVEL_DAMAGE_PCT = 160;
export const LEVEL_RANGE_BONUS = tiles(0.5);

export const TOWERS: Readonly<Record<TowerKind, TowerDef>> = {
  beacon: {
    kind: 'beacon',
    name: 'Gold Beacon',
    blurb: 'Steady gold beam. Pierces half of armour.',
    color: Light.Gold,
    cost: 50,
    range: tiles(3),
    damage: 110,
    armorPierce: 50,
    slow: 0,
    upgradeCosts: [55, 90],
  },
  ember: {
    kind: 'ember',
    name: 'Ember Lens',
    blurb: 'Short, hot red beam. Big single-target damage.',
    color: Light.Red,
    cost: 65,
    range: tiles(2.5),
    damage: 190,
    armorPierce: 0,
    slow: 0,
    upgradeCosts: [70, 110],
  },
  prism: {
    kind: 'prism',
    name: 'Frost Prism',
    blurb: 'Long cold blue beam. Weak, but slows by 30%.',
    color: Light.Blue,
    cost: 55,
    range: tiles(3.5),
    damage: 55,
    armorPierce: 0,
    slow: 30,
    upgradeCosts: [60, 95],
  },
  lamp: {
    kind: 'lamp',
    name: 'Wick Lamp',
    blurb: 'No beam. Lights the fog so towers can see. Veilers need two lights.',
    color: null,
    cost: 25,
    range: tiles(2.5),
    damage: 0,
    armorPierce: 0,
    slow: 0,
    upgradeCosts: [30, 45],
  },
};

export const TOWER_FOR_COLOR: Readonly<Record<LightColor, TowerKind>> = {
  [Light.Gold]: 'beacon',
  [Light.Red]: 'ember',
  [Light.Blue]: 'prism',
};

// ---------------------------------------------------------------- enemies

export type EnemyKind = 'mistling' | 'skitter' | 'shellback' | 'twinnie' | 'twinlet' | 'veiler' | 'hollowbeast' | 'cragmaw';

export interface EnemyDef {
  readonly kind: EnemyKind;
  readonly name: string;
  readonly hp: number; // x100
  readonly speed: number; // units per tick
  readonly armor: number; // percent damage reduction
  readonly bounty: number; // gold on kill = killGoldPerThreat x threat (economy.json)
  readonly threat: number; // creatures.json; also hero XP
  readonly lives: number; // lives lost on leak (creatures.json "leak")
  readonly heroAttack: number; // damage per hit to a hero that blocks it
  readonly hidden: boolean; // needs 2 overlapping lights (or white light) to be targeted
  readonly boss: boolean;
  readonly splitInto: EnemyKind | null;
  readonly radius: number; // render hint, in tiles x100
}

/** Creature ids in creatures.json for each prototype kind. */
const CFG_ID: Readonly<Record<EnemyKind, string>> = {
  mistling: 'mistling',
  skitter: 'skitter',
  shellback: 'shellback',
  twinnie: 'twinnie',
  twinlet: 'twinnie',
  veiler: 'veiler',
  hollowbeast: 'hollowbeast',
  cragmaw: 'duskLord',
};
/** Placeholders until creatures.json gives these (bosses have no heroAttack; twinnie halves have no own threat). */
const CFG_OVERRIDES: Partial<Record<EnemyKind, Partial<CreatureCfg>>> = {
  twinlet: { threat: 1 },
  hollowbeast: { heroAttack: 20 },
  cragmaw: { heroAttack: 35 },
};

type EnemyInput = Omit<EnemyDef, 'hp' | 'speed' | 'bounty' | 'threat' | 'lives' | 'heroAttack'> & { hp: number; tps: number };
const e = (d: EnemyInput): EnemyDef => {
  const id = CFG_ID[d.kind];
  const base = CREATURE_CFG[id];
  if (!base) throw new Error(`creatures.json has no creature "${id}" (needed for ${d.kind})`);
  const cfg = { ...base, ...CFG_OVERRIDES[d.kind] };
  return {
    ...d,
    hp: d.hp * HP_SCALE,
    speed: tilesPerSec(d.tps),
    threat: cfg.threat,
    bounty: cfg.threat * ECONOMY.killGoldPerThreat,
    lives: d.boss ? Math.max(cfg.leak, ECONOMY.bossLeakCost) : cfg.leak,
    heroAttack: cfg.heroAttack,
  };
};

export const ENEMIES: Readonly<Record<EnemyKind, EnemyDef>> = {
  mistling: e({ kind: 'mistling', name: 'Mistling', hp: 40, tps: 1.5, armor: 0, hidden: false, boss: false, splitInto: null, radius: 22 }),
  skitter: e({ kind: 'skitter', name: 'Skitter', hp: 26, tps: 2.6, armor: 0, hidden: false, boss: false, splitInto: null, radius: 18 }),
  shellback: e({ kind: 'shellback', name: 'Shellback', hp: 75, tps: 1.1, armor: 60, hidden: false, boss: false, splitInto: null, radius: 28 }),
  twinnie: e({ kind: 'twinnie', name: 'Twinnie', hp: 50, tps: 1.4, armor: 0, hidden: false, boss: false, splitInto: 'twinlet', radius: 25 }),
  twinlet: e({ kind: 'twinlet', name: 'Twinlet', hp: 20, tps: 1.9, armor: 0, hidden: false, boss: false, splitInto: null, radius: 15 }),
  veiler: e({ kind: 'veiler', name: 'Veiler', hp: 38, tps: 1.6, armor: 0, hidden: true, boss: false, splitInto: null, radius: 21 }),
  hollowbeast: e({ kind: 'hollowbeast', name: 'Hollowbeast', hp: 650, tps: 1.0, armor: 20, hidden: false, boss: true, splitInto: null, radius: 42 }),
  cragmaw: e({ kind: 'cragmaw', name: 'Old Cragmaw', hp: 2000, tps: 0.75, armor: 30, hidden: false, boss: true, splitInto: null, radius: 52 }),
};

/** Enemy hp multiplier (percent) for a 1-based wave number. */
export function waveHpPct(wave: number): number {
  const w = wave - 1;
  return 150 + 30 * w + Math.floor((25 * w * w) / 10);
}

// ---------------------------------------------------------------- waves

export interface SpawnGroup {
  readonly kind: EnemyKind;
  readonly count: number;
  /** Ticks between spawns in this group. */
  readonly every: number;
  /** Ticks after wave start before the first spawn. */
  readonly delay: number;
}

export interface WaveDef {
  /** The "lean" shown to the player one wave ahead (pacing.md creature wheel). */
  readonly theme: string;
  readonly groups: readonly SpawnGroup[];
}

const g = (kind: EnemyKind, count: number, everySecs: number, delaySecs = 0): SpawnGroup => ({
  kind,
  count,
  every: secs(everySecs),
  delay: secs(delaySecs),
});

/** One "night" on Hollow Hills: 15 waves, boss every 5th, Dusk Lord at the end. */
export const WAVES: readonly WaveDef[] = [
  { theme: 'Mistlings', groups: [g('mistling', 10, 1.6)] },
  { theme: 'Skitters (fast)', groups: [g('skitter', 12, 1.1)] },
  { theme: 'Mixed swarm', groups: [g('mistling', 10, 1.2), g('skitter', 8, 1.2, 5)] },
  { theme: 'Shellbacks (armoured)', groups: [g('shellback', 9, 2), g('mistling', 6, 1.5, 3)] },
  { theme: 'BOSS: Hollowbeast', groups: [g('mistling', 12, 1), g('hollowbeast', 1, 1, 6)] },
  { theme: 'Twinnies (split)', groups: [g('twinnie', 12, 1.4)] },
  { theme: 'Veilers (hidden in fog)', groups: [g('veiler', 10, 1.4), g('mistling', 8, 1.2, 4)] },
  { theme: 'Shellbacks + Skitters', groups: [g('shellback', 10, 1.6), g('skitter', 14, 0.8, 3)] },
  { theme: 'Mixed horde', groups: [g('twinnie', 10, 1.2), g('veiler', 8, 1.5, 3), g('mistling', 12, 0.8, 6)] },
  { theme: 'BOSS: two Hollowbeasts', groups: [g('shellback', 10, 1.3), g('hollowbeast', 2, 5, 5)] },
  { theme: 'Deep fog: Veilers', groups: [g('veiler', 16, 1), g('shellback', 8, 1.6, 4)] },
  { theme: 'Deep fog: Twinnie rush', groups: [g('twinnie', 16, 0.9), g('skitter', 16, 0.6, 5)] },
  { theme: 'Deep fog: everything', groups: [g('shellback', 12, 1.1), g('veiler', 12, 1.1, 2), g('twinnie', 12, 1.1, 4)] },
  { theme: 'Deep fog: the long dark', groups: [g('skitter', 24, 0.5), g('shellback', 16, 0.9, 3), g('veiler', 12, 0.9, 6)] },
  { theme: 'DUSK LORD: Old Cragmaw', groups: [g('mistling', 20, 0.6), g('cragmaw', 1, 1, 5), g('veiler', 12, 1, 8)] },
];

if (WAVES.length !== STANDARD_FORMAT.waves) {
  throw new Error(`data.ts has ${WAVES.length} waves but waves.json standard format says ${STANDARD_FORMAT.waves}`);
}

/** Waves at or after this one are "deep fog": every light shrinks. */
export const DEEP_FOG_FROM_WAVE = 11;
export const DEEP_FOG_LIGHT_PENALTY = tiles(1);

// ---------------------------------------------------------------- economy & pacing (economy.json, waves.json)

export const START_GOLD = ECONOMY.startGold;
export const START_LIVES = ECONOMY.lives;
export const FIRST_BUILD_TICKS = STANDARD_FORMAT.firstBuildTicks;
export const BUILD_TICKS = STANDARD_FORMAT.buildTicks;
export const CALL_EARLY_GOLD_PER_SEC = ECONOMY.callGoldPerSec;
export const CALL_EARLY_GOLD_MAX = ECONOMY.callGoldMax;
/** Mid-wave call allowed once all creatures have spawned and at most this many are left. */
export const CALL_MAX_ENEMIES_LEFT = ECONOMY.callMaxEnemiesLeft;
/** After this many waves, a wave that has run CALL_ANYTIME_AFTER_WAVE_TICKS can be skipped past. */
export const CALL_ANYTIME_AFTER_WAVE = ECONOMY.callAnytimeAfterWave;
export const CALL_ANYTIME_AFTER_WAVE_TICKS = ECONOMY.callAnytimeAfterWaveTicks;
export const INTEREST_BP = ECONOMY.interestBp; // "Lantern Oil"
export const INTEREST_CAP = ECONOMY.interestCap;
export const KEEPER_COST = ECONOMY.keeperCost; // "wick-keepers"
export const KEEPER_COST_STEP = ECONOMY.keeperCostStep;
export const KEEPER_GOLD = ECONOMY.keeperGold; // per wave cleared
export const KEEPER_CAP = ECONOMY.keeperMax;
export const SELL_BP_BUILD = ECONOMY.sellBuildBp;
export const SELL_BP_WAVE = ECONOMY.sellWaveBp;
/** End-of-wave gold for a 1-based wave (Glow is not in the prototype, so the full bonus is paid). */
export const waveBonus = (wave: number): number => ECONOMY.waveBonus.a + ECONOMY.waveBonus.b * (wave - ECONOMY.waveBonus.x0);
/** After clearing these waves, the player picks a light colour or boon. */
export const PICK_AFTER_WAVES: readonly number[] = STANDARD_FORMAT.lightPicks;
export const BOSS_WAVES: readonly number[] = [...STANDARD_FORMAT.bossWaves, STANDARD_FORMAT.finalBoss];

// ---------------------------------------------------------------- mixes

export const VIOLET_SLOW = 40; // percent
export const VIOLET_DOT = 60; // hp x100 per tick, for VIOLET_TICKS
export const VIOLET_TICKS = secs(1.5);
export const AMBER_TICKS = secs(2); // how long "kindled" lasts after leaving the mix
export const AMBER_BURST_DAMAGE = 18 * HP_SCALE; // x wave hp pct
export const AMBER_BURST_RADIUS = tiles(1.5);
export const GREEN_TICKS = secs(2);
export const GREEN_BONUS_PCT = 15;
export const WHITE_BONUS_PCT = 50;
export const STAGGER_TICKS = secs(0.75);
export const STAGGER_COOLDOWN = secs(4);

// ---------------------------------------------------------------- boons (run upgrades)

export type BoonId =
  | 'goldPower'
  | 'redPower'
  | 'bluePower'
  | 'longWicks'
  | 'oilReserves'
  | 'thrift'
  | 'brightLamps'
  | 'spareLives'
  | 'bounty'
  | 'keeperGuild';

export interface BoonDef {
  readonly id: BoonId;
  readonly name: string;
  readonly text: string;
  /** Boons tied to a colour are only offered once you own it. */
  readonly needs: LightColor | null;
  /** Can be picked more than once. */
  readonly stacks: boolean;
}

export const BOONS: Readonly<Record<BoonId, BoonDef>> = {
  goldPower: { id: 'goldPower', name: 'Burnished Gold', text: 'Gold beams deal +30% damage.', needs: Light.Gold, stacks: true },
  redPower: { id: 'redPower', name: 'Forge Heat', text: 'Red beams deal +30% damage.', needs: Light.Red, stacks: true },
  bluePower: { id: 'bluePower', name: 'Ground Lenses', text: 'Blue beams deal +30% damage.', needs: Light.Blue, stacks: true },
  longWicks: { id: 'longWicks', name: 'Long Wicks', text: 'All towers +0.5 tile range and light.', needs: null, stacks: false },
  oilReserves: { id: 'oilReserves', name: 'Oil Reserves', text: 'Lantern Oil interest cap +40.', needs: null, stacks: true },
  thrift: { id: 'thrift', name: 'Delver Thrift', text: 'New towers cost 15% less.', needs: null, stacks: false },
  brightLamps: { id: 'brightLamps', name: 'Bright Lamps', text: 'Wick Lamps light +1 tile further.', needs: null, stacks: false },
  spareLives: { id: 'spareLives', name: 'Second Gate', text: 'Gain 5 lives.', needs: null, stacks: true },
  bounty: { id: 'bounty', name: 'Ember Bounty', text: '+1 gold for every creature killed.', needs: null, stacks: true },
  keeperGuild: { id: 'keeperGuild', name: 'Keeper Guild', text: 'Wick-keepers make +3 gold each.', needs: null, stacks: false },
};

export const BOON_POWER_PCT = 30;
export const THRIFT_PCT = 15;
