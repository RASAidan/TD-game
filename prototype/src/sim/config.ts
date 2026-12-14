/**
 * Loads and validates the systems-spec JSON configs (config/*.json, copied from
 * D:\game\tower-defense\systems\config). Every value the sim uses is checked here, so a typo in
 * a config fails at startup with the file and field named, not as a silent NaN mid-game.
 *
 * Config units: 1000 = 1 tile, ticks are 1/20 s, *_bp fields are basis points (10000 = 100%).
 */
import creaturesJson from '../../config/creatures.json' with { type: 'json' };
import economyJson from '../../config/economy.json' with { type: 'json' };
import heroesJson from '../../config/heroes.json' with { type: 'json' };
import towersJson from '../../config/towers.json' with { type: 'json' };
import wavesJson from '../../config/waves.json' with { type: 'json' };
import { Light } from './colors.ts';

export class ConfigError extends Error {
  override name = 'ConfigError';
}

type Obj = Record<string, unknown>;

function obj(v: unknown, path: string): Obj {
  if (typeof v !== 'object' || v === null || Array.isArray(v)) throw new ConfigError(`${path} must be an object`);
  return v as Obj;
}
function int(o: Obj, key: string, path: string, min = 0): number {
  const v = o[key];
  if (typeof v !== 'number' || !Number.isInteger(v) || v < min) throw new ConfigError(`${path}.${key} must be an integer >= ${min}, got ${JSON.stringify(v)}`);
  return v;
}
function optInt(o: Obj, key: string, path: string, fallback: number): number {
  return o[key] === undefined ? fallback : int(o, key, path);
}
function str(o: Obj, key: string, path: string): string {
  const v = o[key];
  if (typeof v !== 'string' || v.length === 0) throw new ConfigError(`${path}.${key} must be a non-empty string`);
  return v;
}
function arr(o: Obj, key: string, path: string): unknown[] {
  const v = o[key];
  if (!Array.isArray(v)) throw new ConfigError(`${path}.${key} must be an array`);
  return v;
}
function intList(o: Obj, key: string, path: string): number[] {
  return arr(o, key, path).map((v, i) => {
    if (typeof v !== 'number' || !Number.isInteger(v)) throw new ConfigError(`${path}.${key}[${i}] must be an integer`);
    return v;
  });
}
/** `{ type: 'linear', a, b, x0 }` curve -> a + b * (x - x0), integers only. */
function linear(v: unknown, path: string): { a: number; b: number; x0: number; max: number | null } {
  const o = obj(v, path);
  if (o['type'] !== 'linear') throw new ConfigError(`${path}.type must be "linear"`);
  return { a: int(o, 'a', path, -1e9), b: int(o, 'b', path, -1e9), x0: int(o, 'x0', path, -1e9), max: o['max'] === undefined ? null : int(o, 'max', path) };
}
export const evalLinear = (c: { a: number; b: number; x0: number; max: number | null }, x: number): number => {
  const v = c.a + c.b * (x - c.x0);
  return c.max === null ? v : Math.min(v, c.max);
};

// ------------------------------------------------------------------ heroes

export type HeroId = 'aric' | 'brenna' | 'quill' | 'mossa' | 'ves';
export const STARTER_HEROES: readonly HeroId[] = ['aric', 'brenna', 'quill', 'mossa', 'ves'];

export interface AbilityDef {
  readonly id: string;
  readonly text: string;
  readonly cooldownTicks: number;
}

export interface HeroDef {
  readonly id: HeroId;
  readonly name: string;
  readonly house: string;
  readonly role: string;
  readonly melee: boolean;
  /** Light mask the hero's aura paints (a mixed House paints two bits). */
  readonly paint: number;
  readonly cssColor: string;
  readonly hp: number;
  readonly damage: number;
  readonly cooldown: number;
  readonly range: number;
  readonly blocks: number;
  readonly speed: number;
  readonly pierce: number;
  readonly splashRadius: number;
  readonly armorShred: number;
  readonly passive: { readonly id: string; readonly text: string };
  readonly active: AbilityDef;
  readonly ultimate: { readonly id: string; readonly text: string };
}

export interface HeroRules {
  readonly auraRadius: number;
  readonly respawn: ReturnType<typeof linear>;
  readonly regenAfterTicks: number;
  readonly regenPerSecondBp: number;
  readonly maxLevel: number;
  readonly xpRadius: number;
  readonly xpToLevel: ReturnType<typeof linear>;
  readonly statPerLevelBp: number;
}

const COLOR_PAINT: Readonly<Record<string, number>> = {
  gold: Light.Gold,
  red: Light.Red,
  blue: Light.Blue,
  green: Light.Blue | Light.Gold,
  violet: Light.Red | Light.Blue,
};
const COLOR_CSS: Readonly<Record<string, string>> = { gold: '#F2B630', red: '#E0432F', blue: '#2F8FE0', green: '#3DBE6A', violet: '#8A4FE0' };

function parseHeroes(raw: unknown): { rules: HeroRules; heroes: Readonly<Record<HeroId, HeroDef>> } {
  const root = obj(raw, 'heroes.json');
  const rules = obj(root['rules'], 'heroes.rules');
  const aura = obj(rules['lightAura'], 'heroes.rules.lightAura');
  const downed = obj(rules['downed'], 'heroes.rules.downed');
  const regen = obj(rules['regen'], 'heroes.rules.regen');
  const lvl = obj(root['inRunLevel'], 'heroes.inRunLevel');
  const out = {} as Record<HeroId, HeroDef>;
  arr(root, 'heroes', 'heroes').forEach((h, i) => {
    const p = `heroes.heroes[${i}]`;
    const o = obj(h, p);
    const id = str(o, 'id', p);
    if (!STARTER_HEROES.includes(id as HeroId)) return; // non-starters (Sable, Tobble, Maren) come later
    const color = str(o, 'color', p);
    const paint = COLOR_PAINT[color];
    if (paint === undefined) throw new ConfigError(`${p}.color "${color}" is not a light colour`);
    const active = obj(o['active'], `${p}.active`);
    const passive = obj(o['passive'], `${p}.passive`);
    const ult = obj(o['ultimate'], `${p}.ultimate`);
    out[id as HeroId] = {
      id: id as HeroId,
      name: str(o, 'name', p),
      house: str(o, 'house', p),
      role: str(o, 'role', p),
      melee: str(o, 'attack', p) === 'melee',
      paint,
      cssColor: COLOR_CSS[color] ?? '#FFFFFF',
      hp: int(o, 'hp', p, 1),
      damage: int(o, 'damage', p, 1),
      cooldown: int(o, 'cooldown', p, 1),
      range: int(o, 'range', p, 1),
      blocks: int(o, 'blocks', p),
      speed: int(o, 'speed', p, 1),
      pierce: optInt(o, 'pierce', p, 0),
      splashRadius: optInt(o, 'splashRadius', p, 0),
      armorShred: optInt(o, 'armorShred', p, 0),
      passive: { id: str(passive, 'id', p), text: str(passive, 'text', p) },
      active: { id: str(active, 'id', p), text: str(active, 'text', p), cooldownTicks: int(active, 'cooldownTicks', `${p}.active`, 1) },
      ultimate: { id: str(ult, 'id', p), text: str(ult, 'text', p) },
    };
  });
  for (const id of STARTER_HEROES) if (!(id in out)) throw new ConfigError(`heroes.json is missing starter hero "${id}"`);
  return {
    rules: {
      auraRadius: int(aura, 'radius', 'heroes.rules.lightAura'),
      respawn: linear(downed['respawnTicks'], 'heroes.rules.downed.respawnTicks'),
      regenAfterTicks: int(regen, 'outOfCombatTicks', 'heroes.rules.regen'),
      regenPerSecondBp: int(regen, 'hpPerSecond_bp', 'heroes.rules.regen'),
      maxLevel: int(lvl, 'max', 'heroes.inRunLevel', 1),
      xpRadius: int(lvl, 'nearbyRadius', 'heroes.inRunLevel'),
      xpToLevel: linear(lvl['xpToLevel'], 'heroes.inRunLevel.xpToLevel'),
      statPerLevelBp: int(lvl, 'statPerLevel_bp', 'heroes.inRunLevel'),
    },
    heroes: out,
  };
}

// ------------------------------------------------------------------ economy & waves

export interface EconomyConfig {
  readonly startGold: number;
  readonly lives: number;
  readonly bossLeakCost: number;
  readonly killGoldPerThreat: number;
  readonly waveBonus: ReturnType<typeof linear>;
  readonly interestBp: number;
  readonly interestCap: number;
  readonly keeperCost: number;
  readonly keeperCostStep: number;
  readonly keeperGold: number;
  readonly keeperMax: number;
  readonly sellBuildBp: number;
  readonly sellWaveBp: number;
  readonly callGoldPerSec: number;
  readonly callGoldMax: number;
  readonly callMaxEnemiesLeft: number;
  readonly callAnytimeAfterWave: number;
  readonly callAnytimeAfterWaveTicks: number;
}

function parseEconomy(raw: unknown): EconomyConfig {
  const run = obj(obj(raw, 'economy.json')['run'], 'economy.run');
  const p = 'economy.run';
  const lives = obj(run['lives'], `${p}.lives`);
  const oil = obj(run['lanternOil'], `${p}.lanternOil`);
  const keepers = obj(run['keepers'], `${p}.keepers`);
  const sell = obj(run['sellRefund_bp'], `${p}.sellRefund_bp`);
  const call = obj(run['callWaveEarly'], `${p}.callWaveEarly`);
  return {
    startGold: int(obj(run['startGold'], `${p}.startGold`), 'standard', `${p}.startGold`),
    lives: int(lives, 'standard', `${p}.lives`, 1),
    bossLeakCost: int(lives, 'bossLeakCost', `${p}.lives`),
    killGoldPerThreat: int(run, 'killGoldPerThreat', p),
    waveBonus: linear(run['waveBonus'], `${p}.waveBonus`),
    interestBp: int(oil, 'interestRate_bp', `${p}.lanternOil`),
    interestCap: int(oil, 'cap', `${p}.lanternOil`),
    keeperCost: int(keepers, 'cost', `${p}.keepers`),
    keeperCostStep: int(keepers, 'costStep', `${p}.keepers`),
    keeperGold: int(keepers, 'goldPerWave', `${p}.keepers`),
    keeperMax: int(keepers, 'max', `${p}.keepers`),
    sellBuildBp: int(sell, 'buildPhase', `${p}.sellRefund_bp`),
    sellWaveBp: int(sell, 'duringWave', `${p}.sellRefund_bp`),
    callGoldPerSec: int(call, 'goldPerSecondSkipped', `${p}.callWaveEarly`),
    callGoldMax: int(call, 'max', `${p}.callWaveEarly`),
    callMaxEnemiesLeft: int(call, 'maxEnemiesLeft', `${p}.callWaveEarly`),
    callAnytimeAfterWave: int(call, 'anytimeAfterWave', `${p}.callWaveEarly`),
    callAnytimeAfterWaveTicks: int(call, 'anytimeAfterWaveTicks', `${p}.callWaveEarly`),
  };
}

export interface WaveFormat {
  readonly waves: number;
  readonly bossWaves: readonly number[];
  readonly finalBoss: number;
  readonly lightPicks: readonly number[];
  readonly firstBuildTicks: number;
  readonly buildTicks: number;
}

function parseStandardFormat(raw: unknown): WaveFormat {
  const p = 'waves.formats.standard';
  const s = obj(obj(obj(raw, 'waves.json')['formats'], 'waves.formats')['standard'], p);
  return {
    waves: int(s, 'waves', p, 1),
    bossWaves: intList(s, 'bossWaves', p),
    finalBoss: int(s, 'finalBoss', p, 1),
    lightPicks: intList(s, 'lightPicks', p),
    firstBuildTicks: int(s, 'firstBuildTicks', p, 1),
    buildTicks: int(s, 'buildTicks', p, 1),
  };
}

// ------------------------------------------------------------------ creatures

export interface CreatureCfg {
  readonly threat: number;
  readonly leak: number;
  /** Damage per hit to a hero that blocks it. */
  readonly heroAttack: number;
}

function parseCreatures(raw: unknown): Readonly<Record<string, CreatureCfg>> {
  const root = obj(raw, 'creatures.json');
  const out: Record<string, CreatureCfg> = {};
  arr(root, 'creatures', 'creatures').forEach((c, i) => {
    const p = `creatures.creatures[${i}]`;
    const o = obj(c, p);
    out[str(o, 'id', p)] = { threat: int(o, 'threat', p), leak: int(o, 'leak', p), heroAttack: optInt(o, 'heroAttack', p, 0) };
  });
  const bosses = obj(root['bosses'], 'creatures.bosses');
  for (const id of ['hollowbeast', 'duskLord']) {
    const p = `creatures.bosses.${id}`;
    const o = obj(bosses[id], p);
    out[id] = { threat: int(o, 'threat', p), leak: int(o, 'leak', p), heroAttack: optInt(o, 'heroAttack', p, 0) };
  }
  return out;
}

// ------------------------------------------------------------------ main base

export interface MainBaseConfig {
  /** Damage per shot (HP) at Lighthouse 1 (the prototype has no meta progression yet). */
  readonly damage: number;
  readonly cooldown: number;
  readonly range: number;
}

function parseMainBase(raw: unknown): MainBaseConfig {
  const p = 'towers.mainBase';
  const mb = obj(obj(raw, 'towers.json')['mainBase'], p);
  const dmg = linear(mb['damage'], `${p}.damage`);
  return { damage: evalLinear(dmg, 1), cooldown: int(mb, 'cooldown', p, 1), range: int(mb, 'range', p, 1) };
}

// ------------------------------------------------------------------ exports

const heroCfg = parseHeroes(heroesJson);
export const HERO_RULES: HeroRules = heroCfg.rules;
export const HEROES: Readonly<Record<HeroId, HeroDef>> = heroCfg.heroes;
export const ECONOMY: EconomyConfig = parseEconomy(economyJson);
export const STANDARD_FORMAT: WaveFormat = parseStandardFormat(wavesJson);
export const CREATURE_CFG: Readonly<Record<string, CreatureCfg>> = parseCreatures(creaturesJson);
export const MAIN_BASE: MainBaseConfig = parseMainBase(towersJson);

/** Exposed for tests: re-run the validators on arbitrary input. */
export const __parse = { parseHeroes, parseEconomy, parseStandardFormat, parseCreatures, parseMainBase };
