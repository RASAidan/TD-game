/**
 * The Lanternfall simulation: a fixed-step, integer-only, deterministic model of one night.
 *
 * No engine imports, no wall-clock time, no Math.random (enforced by lint). The renderer reads
 * state and `events`; it changes the game only through `apply(action)`. Same seed + same action
 * log => same result on every machine, so runs can be replayed and verified on a server.
 */
import { OK, fail, type Action, type ActionResult, type LoggedAction, type TargetMode } from './actions.ts';
import { ALL_LIGHTS, Light, mixOf, type LightColor, type Mix } from './colors.ts';
import {
  AMBER_BURST_DAMAGE,
  AMBER_BURST_RADIUS,
  AMBER_TICKS,
  BOONS,
  BOON_POWER_PCT,
  BUILD_TICKS,
  CALL_ANYTIME_AFTER_WAVE,
  CALL_ANYTIME_AFTER_WAVE_TICKS,
  CALL_EARLY_GOLD_MAX,
  CALL_EARLY_GOLD_PER_SEC,
  CALL_MAX_ENEMIES_LEFT,
  DEEP_FOG_FROM_WAVE,
  DEEP_FOG_LIGHT_PENALTY,
  ENEMIES,
  FIRST_BUILD_TICKS,
  INTEREST_BP,
  INTEREST_CAP,
  KEEPER_CAP,
  KEEPER_COST,
  KEEPER_COST_STEP,
  KEEPER_GOLD,
  LEVEL_DAMAGE_PCT,
  LEVEL_RANGE_BONUS,
  MAX_LEVEL,
  PICK_AFTER_WAVES,
  SELL_BP_BUILD,
  SELL_BP_WAVE,
  STAGGER_COOLDOWN,
  STAGGER_TICKS,
  START_GOLD,
  START_LIVES,
  THRIFT_PCT,
  TOWERS,
  GREEN_BONUS_PCT,
  GREEN_TICKS,
  VIOLET_DOT,
  VIOLET_SLOW,
  VIOLET_TICKS,
  WAVES,
  WHITE_BONUS_PCT,
  waveBonus,
  waveHpPct,
  type BoonId,
  type EnemyDef,
  type EnemyKind,
  type TowerKind,
  type WaveDef,
} from './data.ts';
import { HERO_RULES, MAIN_BASE, STARTER_HEROES, type HeroId } from './config.ts';
import { ENEMY_KINDS, EnemyPool, enemyKindIndex } from './enemies.ts';
import {
  blockAndTakeHits,
  createHero,
  heroAlive,
  heroAttack,
  heroOnKill,
  moveHero,
  orderMove,
  paintAura,
  tickHeroStatus,
  useActive,
  type HeroState,
} from './hero.ts';
import { HALF_TILE, HP_SCALE, TICK_RATE, TILE, pct, tileCenter, toTile } from './fixed.ts';
import { Tile, parseMap, type GameMap, type MapDef } from './map.ts';
import { Rng } from './rng.ts';

export type Phase = 'build' | 'wave' | 'pick' | 'won' | 'lost';

export interface Tower {
  readonly id: number;
  readonly kind: TowerKind;
  readonly tx: number;
  readonly ty: number;
  level: number;
  targeting: TargetMode;
  /** Enemy slot currently beamed, or -1. */
  target: number;
  /** Total gold spent on this tower (for refunds). */
  invested: number;
}

export type PickOption = { readonly kind: 'color'; readonly color: LightColor } | { readonly kind: 'boon'; readonly boon: BoonId };

export type SimEvent =
  | { readonly type: 'waveStart'; readonly wave: number }
  | { readonly type: 'waveEnd'; readonly wave: number; readonly bonus: number; readonly interest: number; readonly keepers: number }
  | { readonly type: 'kill'; readonly x: number; readonly y: number; readonly kind: EnemyKind; readonly gold: number }
  | { readonly type: 'leak'; readonly kind: EnemyKind; readonly lives: number }
  | { readonly type: 'burst'; readonly x: number; readonly y: number }
  | { readonly type: 'mix'; readonly x: number; readonly y: number; readonly mix: Mix }
  | { readonly type: 'stagger'; readonly x: number; readonly y: number }
  | { readonly type: 'boss'; readonly kind: EnemyKind }
  | { readonly type: 'pickReady' }
  | { readonly type: 'heroDowned'; readonly ticks: number }
  | { readonly type: 'heroBack' }
  | { readonly type: 'heroLevel'; readonly level: number }
  | { readonly type: 'heroActive'; readonly id: string; readonly x: number; readonly y: number }
  | { readonly type: 'lanternShot'; readonly slot: number }
  | { readonly type: 'won' }
  | { readonly type: 'lost' };

export interface SimConfig {
  readonly seed: number;
  readonly map: MapDef;
  readonly waves?: readonly WaveDef[];
  /** Starter hero (heroes.json). Defaults to Aric. */
  readonly heroId?: HeroId;
}

export interface RunSummary {
  readonly seed: number;
  readonly mapId: string;
  readonly heroId: HeroId;
  readonly ticks: number;
  readonly phase: Phase;
  readonly wave: number;
  readonly lives: number;
  readonly gold: number;
  readonly kills: number;
  readonly hash: string;
}

interface Spawner {
  kind: EnemyKind;
  remaining: number;
  every: number;
  /** Absolute sim tick of the next spawn (waves can overlap when called early). */
  nextTick: number;
}

/** The village lantern (towers.json mainBase): the gate fights a little on its own. */
const LANTERN = MAIN_BASE;

const MAX_PENDING_EVENTS = 2000;
const MIX_PRIORITY: Readonly<Record<Mix, number>> = { none: 0, violet: 1, amber: 1, green: 1, white: 2 };

export class Sim {
  readonly seed: number;
  readonly map: GameMap;
  readonly waves: readonly WaveDef[];

  tick = 0;
  phase: Phase = 'build';
  /** 1-based number of the current (or last finished) wave. 0 before the first wave. */
  wave = 0;
  /** Ticks left in the build phase. */
  buildTicksLeft = FIRST_BUILD_TICKS;
  waveTick = 0;
  gold = START_GOLD;
  lives = START_LIVES;
  kills = 0;
  keepers = 0;
  colors: LightColor[] = [Light.Gold];
  boons: BoonId[] = [];
  pickOptions: PickOption[] = [];

  readonly towers: Tower[] = [];
  readonly hero: HeroState;
  /** Set when the player called the next wave mid-wave and a light pick interrupted it. */
  private callAfterPick = false;
  private lanternCd = 0;
  /** Enemy slot the village lantern shot this tick, or -1 (render hint). */
  lanternTarget = -1;
  /** Tower id per tile, or -1. */
  readonly towerAt: Int32Array;
  readonly enemies = new EnemyPool();
  /** Number of light sources covering each tile. Drives fog, targeting and Veiler reveal. */
  readonly lightCount: Uint8Array;
  /** Beam colours painted on each tile this tick. */
  readonly beamMask: Uint8Array;
  /** Events since the last `drainEvents()`. Bounded so headless runs don't grow forever. */
  private events: SimEvent[] = [];
  readonly log: LoggedAction[] = [];

  private readonly rng: Rng;
  private nextTowerId = 1;
  private nextEnemyUid = 1;
  private lightDirty = true;
  private paintedTiles: number[] = [];
  private spawners: Spawner[] = [];

  constructor(config: SimConfig) {
    if (!Number.isInteger(config.seed)) throw new Error(`Sim seed must be an integer, got ${config.seed}`);
    this.seed = config.seed;
    this.rng = new Rng(config.seed);
    this.map = parseMap(config.map);
    this.waves = config.waves ?? WAVES;
    if (this.waves.length === 0) throw new Error('Sim needs at least one wave');
    const n = this.map.width * this.map.height;
    this.towerAt = new Int32Array(n).fill(-1);
    this.lightCount = new Uint8Array(n);
    this.beamMask = new Uint8Array(n);
    const heroId = config.heroId ?? 'aric';
    if (!STARTER_HEROES.includes(heroId)) throw new Error(`Unknown hero ${heroId}`);
    this.hero = createHero(this, heroId, this.heroStartTile());
  }

  /** The hero starts on the open ground tile closest to the village gate. */
  private heroStartTile(): number {
    const { width, height, tiles, exit } = this.map;
    const ex = exit % width;
    const ey = Math.floor(exit / width);
    let best = exit;
    let bestD = Infinity;
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) {
        if (tiles[y * width + x] !== Tile.Ground) continue;
        const d = (x - ex) * (x - ex) + (y - ey) * (y - ey);
        if (d < bestD) {
          bestD = d;
          best = y * width + x;
        }
      }
    }
    return best;
  }

  // ================================================================= queries

  get totalWaves(): number {
    return this.waves.length;
  }

  get isOver(): boolean {
    return this.phase === 'won' || this.phase === 'lost';
  }

  get deepFog(): boolean {
    return this.phase === 'wave' ? this.wave >= DEEP_FOG_FROM_WAVE : this.wave + 1 >= DEEP_FOG_FROM_WAVE;
  }

  /** Wave the player is preparing for (or fighting). */
  get upcomingWave(): WaveDef | undefined {
    return this.waves[this.phase === 'wave' ? this.wave - 1 : this.wave];
  }

  tower(id: number): Tower | undefined {
    return this.towers.find((t) => t.id === id);
  }

  hasBoon(b: BoonId): boolean {
    return this.boons.includes(b);
  }

  boonCount(b: BoonId): number {
    return this.boons.filter((x) => x === b).length;
  }

  buildCost(kind: TowerKind): number {
    const base = TOWERS[kind].cost;
    return this.hasBoon('thrift') ? base - pct(base, THRIFT_PCT) : base;
  }

  upgradeCost(t: Tower): number | null {
    if (t.level >= MAX_LEVEL) return null;
    return TOWERS[t.kind].upgradeCosts[t.level - 1] ?? null;
  }

  sellValue(t: Tower): number {
    return Math.floor((t.invested * (this.phase === 'wave' ? SELL_BP_WAVE : SELL_BP_BUILD)) / 10000);
  }

  /** Each wick-keeper costs more than the last (economy.json keepers.costStep). */
  get keeperCost(): number {
    return KEEPER_COST + KEEPER_COST_STEP * this.keepers;
  }

  /** Can the player call the next wave right now? Returns null if yes, or the reason. */
  callBlocker(): string | null {
    if (this.phase === 'build') return null;
    if (this.phase !== 'wave') return 'Not now';
    if (this.wave >= this.waves.length) return 'This is the last wave';
    const lateNight = this.wave > CALL_ANYTIME_AFTER_WAVE && this.waveTick >= CALL_ANYTIME_AFTER_WAVE_TICKS;
    if (lateNight) return null;
    if (this.spawners.some((sp) => sp.remaining > 0)) return 'Creatures are still coming';
    if (this.enemies.aliveCount > CALL_MAX_ENEMIES_LEFT) return `Clear down to ${CALL_MAX_ENEMIES_LEFT} creatures first`;
    return null;
  }

  enemyDef(s: number): EnemyDef {
    return ENEMIES[ENEMY_KINDS[this.enemies.kind[s] as number] as EnemyKind];
  }

  /** @internal Used by hero.ts. */
  pushEvent(ev: SimEvent): void {
    this.events.push(ev);
  }

  towerRange(t: Tower): number {
    const def = TOWERS[t.kind];
    let r = def.range + (t.level - 1) * LEVEL_RANGE_BONUS;
    if (this.hasBoon('longWicks')) r += HALF_TILE;
    return r;
  }

  lightRadius(t: Tower): number {
    let r = this.towerRange(t);
    if (t.kind === 'lamp' && this.hasBoon('brightLamps')) r += TILE;
    if (this.deepFog) r -= DEEP_FOG_LIGHT_PENALTY;
    return Math.max(r, HALF_TILE);
  }

  towerDamage(t: Tower): number {
    const def = TOWERS[t.kind];
    let d = def.damage;
    for (let l = 1; l < t.level; l++) d = pct(d, LEVEL_DAMAGE_PCT);
    const power = def.color === Light.Gold ? 'goldPower' : def.color === Light.Red ? 'redPower' : def.color === Light.Blue ? 'bluePower' : null;
    if (power) d += pct(d, BOON_POWER_PCT * this.boonCount(power));
    return d;
  }

  canBuildOn(tx: number, ty: number): boolean {
    if (tx < 0 || ty < 0 || tx >= this.map.width || ty >= this.map.height) return false;
    const i = ty * this.map.width + tx;
    return this.map.tiles[i] === Tile.Ground && this.towerAt[i] === -1;
  }

  isLit(tileIndex: number): boolean {
    return (this.lightCount[tileIndex] ?? 0) > 0;
  }

  // ================================================================= actions

  /** Validate and apply a player action at the current tick. Invalid actions change nothing. */
  apply(action: Action): ActionResult {
    const res = this.applyInner(action);
    if (res.ok) this.log.push({ tick: this.tick, action });
    return res;
  }

  private applyInner(a: Action): ActionResult {
    if (this.isOver) return fail('The night is over');
    if (this.phase === 'pick' && a.type !== 'pick') return fail('Choose a light first');

    switch (a.type) {
      case 'build': {
        const def = TOWERS[a.kind];
        if (def.color !== null && !this.colors.includes(def.color)) return fail(`You have not unlocked ${def.name} yet`);
        if (!this.canBuildOn(a.x, a.y)) return fail('Cannot build there');
        const cost = this.buildCost(a.kind);
        if (this.gold < cost) return fail(`Need ${cost} gold`);
        this.gold -= cost;
        const t: Tower = { id: this.nextTowerId++, kind: a.kind, tx: a.x, ty: a.y, level: 1, targeting: 'first', target: -1, invested: cost };
        this.towers.push(t);
        this.towerAt[a.y * this.map.width + a.x] = t.id;
        this.lightDirty = true;
        return OK;
      }
      case 'upgrade': {
        const t = this.tower(a.towerId);
        if (!t) return fail('No such tower');
        const cost = this.upgradeCost(t);
        if (cost === null) return fail('Already max level');
        if (this.gold < cost) return fail(`Need ${cost} gold`);
        this.gold -= cost;
        t.invested += cost;
        t.level++;
        this.lightDirty = true;
        return OK;
      }
      case 'sell': {
        const t = this.tower(a.towerId);
        if (!t) return fail('No such tower');
        this.gold += this.sellValue(t);
        this.towers.splice(this.towers.indexOf(t), 1);
        this.towerAt[t.ty * this.map.width + t.tx] = -1;
        this.lightDirty = true;
        return OK;
      }
      case 'setTargeting': {
        const t = this.tower(a.towerId);
        if (!t) return fail('No such tower');
        t.targeting = a.mode;
        return OK;
      }
      case 'hireKeeper': {
        if (this.keepers >= KEEPER_CAP) return fail(`Max ${KEEPER_CAP} wick-keepers`);
        const cost = this.keeperCost;
        if (this.gold < cost) return fail(`Need ${cost} gold`);
        this.gold -= cost;
        this.keepers++;
        return OK;
      }
      case 'callWave': {
        const why = this.callBlocker();
        if (why) return fail(why);
        if (this.phase === 'build') {
          this.gold += Math.min(CALL_EARLY_GOLD_MAX, Math.floor(this.buildTicksLeft / TICK_RATE) * CALL_EARLY_GOLD_PER_SEC);
          this.startWave();
          return OK;
        }
        // Mid-wave call: this wave pays out now, the build phase is skipped (max early bonus),
        // and leftover creatures stay on the field.
        this.gold += CALL_EARLY_GOLD_MAX;
        this.endWave(true);
        return OK;
      }
      case 'moveHero': {
        const { width, height } = this.map;
        if (a.x < 0 || a.y < 0 || a.x >= width || a.y >= height) return fail('The hero cannot go there');
        if (!heroAlive(this.hero)) return fail('Your hero is down');
        const err = orderMove(this, this.hero, a.y * width + a.x);
        return err ? fail(err) : OK;
      }
      case 'heroAbility': {
        const { width, height } = this.map;
        if (a.x < 0 || a.y < 0 || a.x >= width || a.y >= height) return fail('Aim on the board');
        const err = useActive(this, this.hero, a.x, a.y);
        if (err) return fail(err);
        this.resolveDeaths();
        return OK;
      }
      case 'pick': {
        if (this.phase !== 'pick') return fail('Nothing to pick');
        const opt = this.pickOptions[a.index];
        if (!opt) return fail('Bad choice');
        if (opt.kind === 'color') this.colors.push(opt.color);
        else this.applyBoon(opt.boon);
        this.pickOptions = [];
        this.lightDirty = true;
        if (this.callAfterPick) {
          this.callAfterPick = false;
          this.startWave();
        } else this.enterBuild();
        return OK;
      }
    }
  }

  private applyBoon(b: BoonId): void {
    this.boons.push(b);
    if (b === 'spareLives') this.lives += 5;
  }

  /** Take all events produced since the last call (by steps and by actions). */
  drainEvents(): SimEvent[] {
    const out = this.events;
    this.events = [];
    return out;
  }

  // ================================================================= stepping

  /** Advance one fixed tick. */
  step(): void {
    if (this.events.length > MAX_PENDING_EVENTS) this.events.splice(0, this.events.length - MAX_PENDING_EVENTS);
    this.tick++;

    switch (this.phase) {
      case 'build':
        this.buildTicksLeft--;
        if (this.buildTicksLeft <= 0) this.startWave();
        break;
      case 'wave':
        this.waveTick++;
        this.runSpawners();
        break;
      default:
        break;
    }

    if (this.phase === 'build' || this.phase === 'wave') {
      tickHeroStatus(this, this.hero);
      moveHero(this, this.hero);
      this.updateHeroLight();
    }
    if (this.lightDirty) this.recomputeLight();
    if (this.phase === 'wave' || this.enemies.aliveCount > 0) {
      blockAndTakeHits(this, this.hero);
      this.moveEnemies();
      this.fireTowers();
      this.resolveDeaths();
    }

    if (this.phase === 'wave' && this.lives <= 0) {
      this.phase = 'lost';
      this.lives = 0;
      this.events.push({ type: 'lost' });
    } else if (this.phase === 'wave' && this.spawners.length === 0 && this.enemies.aliveCount === 0) {
      this.endWave();
    }
  }

  /** Steps until the given tick, applying logged actions on the way. Used by replays. */
  static replay(config: SimConfig, log: readonly LoggedAction[], untilTick: number): Sim {
    const sim = new Sim(config);
    let i = 0;
    while (sim.tick < untilTick) {
      while (i < log.length && (log[i] as LoggedAction).tick === sim.tick) {
        const entry = log[i++] as LoggedAction;
        const res = sim.apply(entry.action);
        if (!res.ok) throw new Error(`Replay diverged at tick ${entry.tick}: ${res.error}`);
      }
      if (i < log.length && (log[i] as LoggedAction).tick < sim.tick) {
        throw new Error(`Replay log out of order at entry ${i}`);
      }
      sim.step();
    }
    if (i < log.length) {
      // Actions stamped exactly at untilTick happen "after" the final step.
      while (i < log.length && (log[i] as LoggedAction).tick === sim.tick) {
        const entry = log[i++] as LoggedAction;
        const res = sim.apply(entry.action);
        if (!res.ok) throw new Error(`Replay diverged at tick ${entry.tick}: ${res.error}`);
      }
      if (i < log.length) throw new Error(`Replay log has ${log.length - i} actions after tick ${untilTick}`);
    }
    return sim;
  }

  private startWave(): void {
    const def = this.waves[this.wave];
    if (!def) throw new Error(`startWave: no wave ${this.wave + 1}`);
    this.wave++;
    this.phase = 'wave';
    this.waveTick = 0;
    this.buildTicksLeft = 0;
    this.spawners.push(...def.groups.map((g) => ({ kind: g.kind, remaining: g.count, every: g.every, nextTick: this.tick + g.delay })));
    this.lightDirty = true; // deep fog may start now
    this.events.push({ type: 'waveStart', wave: this.wave });
  }

  /** Pay out the current wave. `calledEarly`: the next wave starts right away (after any pick). */
  private endWave(calledEarly = false): void {
    const bonus = waveBonus(this.wave);
    const cap = INTEREST_CAP + 40 * this.boonCount('oilReserves');
    const interest = Math.min(Math.floor((this.gold * INTEREST_BP) / 10000), cap);
    const perKeeper = KEEPER_GOLD + (this.hasBoon('keeperGuild') ? 3 : 0);
    const keepers = this.keepers * perKeeper;
    this.gold += bonus + interest + keepers;
    this.events.push({ type: 'waveEnd', wave: this.wave, bonus, interest, keepers });

    if (this.wave >= this.waves.length) {
      this.phase = 'won';
      this.events.push({ type: 'won' });
      return;
    }
    if (PICK_AFTER_WAVES.includes(this.wave)) {
      this.pickOptions = this.rollPicks();
      if (this.pickOptions.length > 0) {
        this.phase = 'pick';
        this.callAfterPick = calledEarly;
        this.events.push({ type: 'pickReady' });
        return;
      }
    }
    if (calledEarly) this.startWave();
    else this.enterBuild();
  }

  private enterBuild(): void {
    this.phase = 'build';
    this.buildTicksLeft = BUILD_TICKS;
    this.lightDirty = true;
  }

  /** 1-of-3 roguelike pick: up to two missing light colours, the rest boons. */
  private rollPicks(): PickOption[] {
    const missing = ALL_LIGHTS.filter((c) => !this.colors.includes(c));
    const colorOpts: PickOption[] = this.rng.shuffle([...missing]).slice(0, 2).map((color) => ({ kind: 'color', color }));
    const boonPool = (Object.keys(BOONS) as BoonId[]).filter((id) => {
      const b = BOONS[id];
      if (b.needs !== null && !this.colors.includes(b.needs)) return false;
      return b.stacks || !this.hasBoon(id);
    });
    const boonOpts: PickOption[] = this.rng
      .shuffle(boonPool)
      .slice(0, 3 - colorOpts.length)
      .map((boon) => ({ kind: 'boon', boon }));
    return [...colorOpts, ...boonOpts];
  }

  private runSpawners(): void {
    for (const s of this.spawners) {
      while (s.remaining > 0 && this.tick >= s.nextTick) {
        this.spawn(s.kind, this.map.spawn, -1);
        s.remaining--;
        s.nextTick += Math.max(1, s.every);
      }
    }
    this.spawners = this.spawners.filter((s) => s.remaining > 0);
  }

  /** Spawn at a tile centre, or at an exact position (x,y units) when `atSlot` >= 0 (splits). */
  private spawn(kind: EnemyKind, tile: number, atSlot: number): number {
    const def = ENEMIES[kind];
    const e = this.enemies;
    const s = e.add();
    const w = this.map.width;
    e.kind[s] = enemyKindIndex(kind);
    e.uid[s] = this.nextEnemyUid++;
    if (atSlot >= 0) {
      e.x[s] = e.x[atSlot] as number;
      e.y[s] = e.y[atSlot] as number;
      e.waypoint[s] = e.waypoint[atSlot] as number;
    } else {
      e.x[s] = tileCenter(tile % w);
      e.y[s] = tileCenter(Math.floor(tile / w));
      e.waypoint[s] = tile;
    }
    e.px[s] = e.x[s];
    e.py[s] = e.y[s];
    const hp = pct(def.hp, waveHpPct(Math.max(1, this.wave)));
    e.hp[s] = hp;
    e.maxHp[s] = hp;
    if (def.boss) this.events.push({ type: 'boss', kind });
    return s;
  }

  // ----------------------------------------------------------------- movement

  private moveEnemies(): void {
    const e = this.enemies;
    const { width, flow, exit } = this.map;
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1) continue;
      e.px[s] = e.x[s] as number;
      e.py[s] = e.y[s] as number;
      if ((e.hitTicks[s] as number) > 0) e.hitTicks[s] = (e.hitTicks[s] as number) - 1;
      if ((e.staggerCd[s] as number) > 0) e.staggerCd[s] = (e.staggerCd[s] as number) - 1;
      if ((e.markTicks[s] as number) > 0) e.markTicks[s] = (e.markTicks[s] as number) - 1;
      if ((e.staggerTicks[s] as number) > 0) {
        e.staggerTicks[s] = (e.staggerTicks[s] as number) - 1;
        continue;
      }
      if (e.blocked[s] === 1) continue; // held by the hero
      const def = ENEMIES[ENEMY_KINDS[e.kind[s] as number] as EnemyKind];
      let speed = def.speed;
      if ((e.slowTicks[s] as number) > 0) {
        speed -= pct(speed, e.slowPct[s] as number);
        e.slowTicks[s] = (e.slowTicks[s] as number) - 1;
        if (e.slowTicks[s] === 0) e.slowPct[s] = 0;
      }
      let budget = speed;
      // Walk toward the waypoint tile centre; on arrival take the next step from the flow field.
      for (let guard = 0; budget > 0 && guard < 4; guard++) {
        const wp = e.waypoint[s] as number;
        const wx = tileCenter(wp % width);
        const wy = tileCenter(Math.floor(wp / width));
        const x = e.x[s] as number;
        const y = e.y[s] as number;
        const dx = wx - x;
        const dy = wy - y;
        const dist = Math.abs(dx) + Math.abs(dy);
        if (dist === 0) {
          if (wp === exit) break;
          const nxt = flow.next[wp] as number;
          if (nxt < 0) break; // stranded; cannot happen on a validated map
          e.waypoint[s] = nxt;
          continue;
        }
        const stepLen = Math.min(budget, dist);
        // Paths are orthogonal, so move along x first then y (one is normally zero).
        const mx = Math.sign(dx) * Math.min(Math.abs(dx), stepLen);
        const my = Math.sign(dy) * Math.min(Math.abs(dy), stepLen - Math.abs(mx));
        e.x[s] = x + mx;
        e.y[s] = y + my;
        budget -= Math.abs(mx) + Math.abs(my);
      }
      if (e.waypoint[s] === exit && e.x[s] === tileCenter(exit % width) && e.y[s] === tileCenter(Math.floor(exit / width))) {
        this.lives -= def.lives;
        this.events.push({ type: 'leak', kind: def.kind, lives: def.lives });
        e.remove(s);
      }
    }
  }

  private heroLightTile = -2;

  /** The hero's aura is a light source; refresh the light map when it changes tile or falls. */
  private updateHeroLight(): void {
    const h = this.hero;
    const t = heroAlive(h) ? toTile(h.y) * this.map.width + toTile(h.x) : -1;
    if (t !== this.heroLightTile) {
      this.heroLightTile = t;
      this.lightDirty = true;
    }
  }

  /** Remaining distance to the exit in units. Smaller = further along the lane. */
  remaining(s: number): number {
    const e = this.enemies;
    const w = this.map.width;
    const wp = e.waypoint[s] as number;
    const d = this.map.flow.dist[wp] as number;
    return d * TILE + Math.abs(tileCenter(wp % w) - (e.x[s] as number)) + Math.abs(tileCenter(Math.floor(wp / w)) - (e.y[s] as number));
  }

  // ----------------------------------------------------------------- light

  /** Bring `lightCount` up to date now (it is otherwise refreshed lazily at the next step). */
  ensureLight(): void {
    if (this.lightDirty) this.recomputeLight();
  }

  private recomputeLight(): void {
    this.lightDirty = false;
    const { width, height } = this.map;
    this.lightCount.fill(0);
    const addSource = (tx: number, ty: number, r: number): void => {
      const r2 = r * r;
      const cx = tileCenter(tx);
      const cy = tileCenter(ty);
      const span = Math.ceil(r / TILE);
      for (let y = Math.max(0, ty - span); y <= Math.min(height - 1, ty + span); y++) {
        for (let x = Math.max(0, tx - span); x <= Math.min(width - 1, tx + span); x++) {
          const dx = tileCenter(x) - cx;
          const dy = tileCenter(y) - cy;
          if (dx * dx + dy * dy <= r2) {
            const i = y * width + x;
            this.lightCount[i] = Math.min(255, (this.lightCount[i] as number) + 1);
          }
        }
      }
    };
    for (const t of this.towers) addSource(t.tx, t.ty, this.lightRadius(t));
    if (this.heroLightTile >= 0) {
      const r = HERO_RULES.auraRadius;
      const hl = this.deepFog ? Math.max(HALF_TILE, r - DEEP_FOG_LIGHT_PENALTY) : r;
      addSource(this.heroLightTile % width, Math.floor(this.heroLightTile / width), hl);
    }
  }

  private tileOf(s: number): number {
    const e = this.enemies;
    const tx = Math.min(this.map.width - 1, Math.max(0, toTile(e.x[s] as number)));
    const ty = Math.min(this.map.height - 1, Math.max(0, toTile(e.y[s] as number)));
    return ty * this.map.width + tx;
  }

  /** Can towers see this enemy? Normal: tile is lit. Hidden: two lights, or standing in white light. */
  private visible(s: number): boolean {
    const def = ENEMIES[ENEMY_KINDS[this.enemies.kind[s] as number] as EnemyKind];
    const lit = this.lightCount[this.tileOf(s)] as number;
    if (!def.hidden) return lit >= 1;
    return lit >= 2 || mixOf(this.enemies.mask[s] as number) === 'white';
  }

  // ----------------------------------------------------------------- towers

  private fireTowers(): void {
    const e = this.enemies;

    for (const i of this.paintedTiles) this.beamMask[i] = 0;
    this.paintedTiles = [];

    for (let s = 0; s < e.used; s++) if (e.alive[s] === 1) e.seen[s] = this.visible(s) ? 1 : 0;

    // 1. Acquire targets and paint beams onto the grid.
    for (const t of this.towers) {
      t.target = -1;
      const def = TOWERS[t.kind];
      if (def.color === null) continue;
      t.target = this.pickTarget(t);
      if (t.target >= 0) this.paintBeam(t.tx, t.ty, toTile(e.x[t.target] as number), toTile(e.y[t.target] as number), def.color);
    }

    // The hero's aura paints its House colour, so it mixes with beams.
    paintAura(this, this.hero, (i, mask) => {
      if (this.beamMask[i] === 0) this.paintedTiles.push(i);
      this.beamMask[i] = (this.beamMask[i] as number) | mask;
    });

    // 2. Mix effects for every enemy standing in coloured light.
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1) continue;
      const prevMix = mixOf(e.mask[s] as number);
      const mask = this.beamMask[this.tileOf(s)] as number;
      e.mask[s] = mask;
      const mix = mixOf(mask);
      if (mix !== 'none' && MIX_PRIORITY[mix] > MIX_PRIORITY[prevMix]) {
        this.events.push({ type: 'mix', x: e.x[s] as number, y: e.y[s] as number, mix });
      }
      switch (mix) {
        case 'violet':
          this.slow(s, VIOLET_SLOW, VIOLET_TICKS);
          e.dotTicks[s] = VIOLET_TICKS;
          break;
        case 'amber':
          e.kindledTicks[s] = AMBER_TICKS;
          break;
        case 'green':
          e.shredTicks[s] = GREEN_TICKS;
          break;
        case 'white': {
          e.shredTicks[s] = GREEN_TICKS;
          e.kindledTicks[s] = AMBER_TICKS;
          const def = ENEMIES[ENEMY_KINDS[e.kind[s] as number] as EnemyKind];
          if (def.boss && e.staggerCd[s] === 0) {
            e.staggerTicks[s] = STAGGER_TICKS;
            e.staggerCd[s] = STAGGER_COOLDOWN;
            this.events.push({ type: 'stagger', x: e.x[s] as number, y: e.y[s] as number });
          }
          break;
        }
        case 'none':
          break;
      }
      // Damage over time from violet light.
      if ((e.dotTicks[s] as number) > 0) {
        e.dotTicks[s] = (e.dotTicks[s] as number) - 1;
        this.hurt(s, VIOLET_DOT, 100);
      }
      if ((e.kindledTicks[s] as number) > 0 && mix !== 'amber' && mix !== 'white') e.kindledTicks[s] = (e.kindledTicks[s] as number) - 1;
      if ((e.shredTicks[s] as number) > 0 && mix !== 'green' && mix !== 'white') e.shredTicks[s] = (e.shredTicks[s] as number) - 1;
    }

    // 3. Beam damage.
    for (const t of this.towers) {
      if (t.target < 0 || !e.isAlive(t.target)) continue;
      const def = TOWERS[t.kind];
      let dmg = this.towerDamage(t);
      // Aric's passive: creatures he blocks take +15% from gold light.
      if (def.color === Light.Gold && this.hero.def.passive.id === 'oathbound' && e.blocked[t.target] === 1) dmg += pct(dmg, 15);
      this.hurt(t.target, dmg, def.armorPierce);
      if (def.slow > 0) this.slow(t.target, def.slow, 2);
    }

    // 4. The hero, then the village lantern.
    heroAttack(this, this.hero);
    this.fireLantern();
  }

  private fireLantern(): void {
    const e = this.enemies;
    this.lanternTarget = -1;
    if (this.lanternCd > 0) {
      this.lanternCd--;
      return;
    }
    const w = this.map.width;
    const cx = tileCenter(this.map.exit % w);
    const cy = tileCenter(Math.floor(this.map.exit / w));
    let best = -1;
    let bestD = LANTERN.range * LANTERN.range;
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1 || e.seen[s] !== 1) continue;
      const dx = (e.x[s] as number) - cx;
      const dy = (e.y[s] as number) - cy;
      const d = dx * dx + dy * dy;
      if (d <= bestD) {
        bestD = d;
        best = s;
      }
    }
    if (best < 0) return;
    this.lanternCd = LANTERN.cooldown;
    this.lanternTarget = best;
    this.hurt(best, LANTERN.damage * HP_SCALE, 0);
    this.events.push({ type: 'lanternShot', slot: best });
  }

  private pickTarget(t: Tower): number {
    const e = this.enemies;
    const r = this.towerRange(t);
    const r2 = r * r;
    const cx = tileCenter(t.tx);
    const cy = tileCenter(t.ty);
    let best = -1;
    let bestScore = 0;
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1 || e.seen[s] !== 1) continue;
      const dx = (e.x[s] as number) - cx;
      const dy = (e.y[s] as number) - cy;
      if (dx * dx + dy * dy > r2) continue;
      let score: number;
      switch (t.targeting) {
        case 'first':
          score = -this.remaining(s);
          break;
        case 'last':
          score = this.remaining(s);
          break;
        case 'strong':
          score = e.hp[s] as number;
          break;
      }
      // Ties go to the lower slot (loop order), which is deterministic.
      if (best < 0 || score > bestScore) {
        best = s;
        bestScore = score;
      }
    }
    return best;
  }

  /** Integer Bresenham line from tower tile to target tile; every tile on it gets the colour. */
  private paintBeam(x0: number, y0: number, x1: number, y1: number, color: LightColor): void {
    const w = this.map.width;
    const dx = Math.abs(x1 - x0);
    const dy = -Math.abs(y1 - y0);
    const sx = x0 < x1 ? 1 : -1;
    const sy = y0 < y1 ? 1 : -1;
    let err = dx + dy;
    let x = x0;
    let y = y0;
    for (let guard = 0; guard < 256; guard++) {
      if (x >= 0 && y >= 0 && x < w && y < this.map.height) {
        const i = y * w + x;
        if (this.beamMask[i] === 0) this.paintedTiles.push(i);
        this.beamMask[i] = (this.beamMask[i] as number) | color;
      }
      if (x === x1 && y === y1) break;
      const e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        x += sx;
      }
      if (e2 <= dx) {
        err += dx;
        y += sy;
      }
    }
  }

  /** @internal Used by hero.ts. */
  slow(s: number, percent: number, ticks: number): void {
    const e = this.enemies;
    if (percent >= (e.slowPct[s] as number)) {
      e.slowPct[s] = percent;
      e.slowTicks[s] = Math.max(e.slowTicks[s] as number, ticks);
    }
  }

  /** Apply damage after armour, shred and mix bonuses. Death is resolved later in the tick. */
  /** @internal Used by hero.ts. Damage is resolved (deaths) later in the tick. */
  hurt(s: number, amount: number, armorPierce: number): void {
    const e = this.enemies;
    if (e.alive[s] !== 1 || (e.hp[s] as number) <= 0) return;
    const def = ENEMIES[ENEMY_KINDS[e.kind[s] as number] as EnemyKind];
    const shred = (e.shredTicks[s] as number) > 0;
    const armor = shred ? 0 : def.armor - pct(def.armor, armorPierce);
    let dmg = amount - pct(amount, armor);
    const mix = mixOf(e.mask[s] as number);
    if (mix === 'white') dmg += pct(dmg, WHITE_BONUS_PCT);
    else if (shred) dmg += pct(dmg, GREEN_BONUS_PCT);
    if ((e.markTicks[s] as number) > 0) dmg += pct(dmg, e.markPct[s] as number);
    e.hp[s] = (e.hp[s] as number) - Math.max(1, dmg);
    e.hitTicks[s] = 2;
  }

  /** @internal */
  resolveDeaths(): void {
    const e = this.enemies;
    // Bursts can kill more enemies, so loop until nothing new dies. Bounded by enemy count.
    for (let pass = 0; pass < 64; pass++) {
      let any = false;
      for (let s = 0; s < e.used; s++) {
        if (e.alive[s] !== 1 || (e.hp[s] as number) > 0) continue;
        any = true;
        const kind = ENEMY_KINDS[e.kind[s] as number] as EnemyKind;
        const def = ENEMIES[kind];
        const x = e.x[s] as number;
        const y = e.y[s] as number;
        const gold = def.bounty + this.boonCount('bounty');
        this.gold += gold;
        this.kills++;
        this.events.push({ type: 'kill', x, y, kind, gold });
        heroOnKill(this, this.hero, x, y, def.threat);
        if (def.splitInto) {
          for (let k = 0; k < 2; k++) {
            const c = this.spawn(def.splitInto, -1, s);
            // Nudge the halves apart along the lane so they don't overlap exactly.
            const back = k === 0 ? 0 : 160;
            e.x[c] = (e.x[c] as number) - Math.sign(tileCenter((e.waypoint[c] as number) % this.map.width) - x) * back;
            e.y[c] = (e.y[c] as number) - Math.sign(tileCenter(Math.floor((e.waypoint[c] as number) / this.map.width)) - y) * back;
            e.px[c] = e.x[c];
            e.py[c] = e.y[c];
          }
        }
        const kindled = (e.kindledTicks[s] as number) > 0;
        e.remove(s);
        if (kindled) this.burst(x, y);
      }
      if (!any) return;
    }
  }

  private burst(x: number, y: number): void {
    const e = this.enemies;
    const r2 = AMBER_BURST_RADIUS * AMBER_BURST_RADIUS;
    const dmg = pct(AMBER_BURST_DAMAGE, waveHpPct(Math.max(1, this.wave)));
    this.events.push({ type: 'burst', x, y });
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1) continue;
      const dx = (e.x[s] as number) - x;
      const dy = (e.y[s] as number) - y;
      if (dx * dx + dy * dy <= r2) this.hurt(s, dmg, 0);
    }
  }

  // ================================================================= hashing

  /** FNV-1a hash over all gameplay state. Two runs match only if every number matches. */
  hash(): string {
    let h = 0x811c9dc5;
    const mix = (v: number): void => {
      h ^= v | 0;
      h = Math.imul(h, 0x01000193);
    };
    const phaseCode: Record<Phase, number> = { build: 1, wave: 2, pick: 3, won: 4, lost: 5 };
    mix(this.tick);
    mix(phaseCode[this.phase]);
    mix(this.wave);
    mix(this.buildTicksLeft);
    mix(this.gold);
    mix(this.lives);
    mix(this.kills);
    mix(this.keepers);
    mix(this.rng.state);
    for (const c of this.colors) mix(c);
    const hero = this.hero;
    for (const v of [hero.x, hero.y, hero.hp, hero.level, hero.xp, hero.downedTicks, hero.attackCd, hero.activeCd, hero.target]) mix(v);
    for (const t of this.towers) {
      mix(t.id);
      mix(t.tx);
      mix(t.ty);
      mix(t.level);
      mix(t.target);
    }
    const e = this.enemies;
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1) continue;
      mix(e.uid[s] as number);
      mix(e.x[s] as number);
      mix(e.y[s] as number);
      mix(e.hp[s] as number);
    }
    return (h >>> 0).toString(16).padStart(8, '0');
  }

  summary(): RunSummary {
    return {
      seed: this.seed,
      mapId: this.map.id,
      heroId: this.hero.def.id,
      ticks: this.tick,
      phase: this.phase,
      wave: this.wave,
      lives: this.lives,
      gold: this.gold,
      kills: this.kills,
      hash: this.hash(),
    };
  }
}
