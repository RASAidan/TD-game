/**
 * The hero (Aidan's rule: every player starts with one hero, the only unit besides the village
 * lantern that fights without being a tower). Stats and rules come from config/heroes.json.
 *
 * Implemented from the systems spec: walking on its own path (rocks block it), auto-attack with
 * splash / pierce / armour shred, blocking (blocked creatures stop and hit back), downed and
 * respawn at the gate (no lives lost), out-of-combat regen, in-run levels from nearby kills,
 * a light aura that lifts fog and paints the House colour, passives and the active ability.
 * Not yet: ultimates, talents, gear, meta rank, idle return to Post, herding.
 */
import { evalLinear, HERO_RULES, HEROES, type HeroDef, type HeroId } from './config.ts';
import { HP_SCALE, TICK_RATE, TILE, pct, tileCenter, toTile } from './fixed.ts';
import { buildFlowField, Tile } from './map.ts';
import type { Sim } from './sim.ts';

export interface HeroState {
  readonly def: HeroDef;
  x: number;
  y: number;
  px: number;
  py: number;
  /** Tile the hero is walking to, and the next tile on the way. */
  dest: number;
  waypoint: number;
  hp: number; // x100
  maxHp: number; // x100
  level: number;
  xp: number;
  attackCd: number;
  activeCd: number;
  /** > 0 while downed: ticks until respawn. */
  downedTicks: number;
  lastCombatTick: number;
  /** Main attack target slot, or -1. Extra slots hit this tick (pierce/splash) for rendering. */
  target: number;
  hitSlots: number[];
  /** Ticks left on the "just attacked" flash, for rendering. */
  swing: number;
  /** Enemy slots the hero is blocking this tick. */
  blocking: number[];
  /** Respawn tile (next to the village lantern). */
  readonly home: number;
  private_flow: Int32Array | null;
}

export const ACTIVE_AIMED: Readonly<Record<string, 'self' | 'tile'>> = {
  sunshield: 'self',
  anvilDrop: 'tile',
  frostVolley: 'tile',
  rootbind: 'tile',
  starmark: 'self',
};

const BLOCK_RADIUS = 700;
const ENEMY_HIT_EVERY = TICK_RATE; // blocked creatures hit once a second

export function createHero(sim: Sim, id: HeroId, home: number): HeroState {
  const def = HEROES[id];
  const w = sim.map.width;
  const x = tileCenter(home % w);
  const y = tileCenter(Math.floor(home / w));
  const hp = def.hp * HP_SCALE;
  return {
    def, x, y, px: x, py: y, dest: home, waypoint: home, hp, maxHp: hp, level: 1, xp: 0,
    attackCd: 0, activeCd: 0, downedTicks: 0, lastCombatTick: -9999, target: -1, hitSlots: [], swing: 0,
    blocking: [], home, private_flow: null,
  };
}

export const heroAlive = (h: HeroState): boolean => h.downedTicks === 0;

/** +statPerLevel_bp per in-run level above 1, applied to hp and damage. */
export function levelMultBp(level: number): number {
  return 10000 + HERO_RULES.statPerLevelBp * (level - 1);
}

export function heroDamage(h: HeroState): number {
  return Math.floor((h.def.damage * HP_SCALE * levelMultBp(h.level)) / 10000);
}

export function heroRange(sim: Sim, h: HeroState): number {
  let r = h.def.range;
  // Quill's passive: +1 tile range while standing on a lit tile.
  if (h.def.passive.id === 'clearSight' && sim.isLit(heroTile(sim, h))) r += TILE;
  return r;
}

export function heroTile(sim: Sim, h: HeroState): number {
  return toTile(h.y) * sim.map.width + toTile(h.x);
}

const walkable = (sim: Sim) => (i: number): boolean => sim.map.tiles[i] !== Tile.Rock;

export function orderMove(sim: Sim, h: HeroState, tile: number): string | null {
  if (sim.map.tiles[tile] === Tile.Rock) return 'The hero cannot stand on rocks';
  const flow = buildFlowField(sim.map.width, sim.map.height, walkable(sim), tile);
  if ((flow.dist[heroTile(sim, h)] ?? -1) < 0) return 'The hero cannot reach that tile';
  h.dest = tile;
  h.private_flow = flow.next;
  h.waypoint = heroTile(sim, h);
  return null;
}

export function moveHero(sim: Sim, h: HeroState): void {
  h.px = h.x;
  h.py = h.y;
  if (!heroAlive(h)) return;
  const w = sim.map.width;
  let budget = h.def.speed;
  for (let guard = 0; budget > 0 && guard < 4; guard++) {
    const wx = tileCenter(h.waypoint % w);
    const wy = tileCenter(Math.floor(h.waypoint / w));
    const dx = wx - h.x;
    const dy = wy - h.y;
    const dist = Math.abs(dx) + Math.abs(dy);
    if (dist === 0) {
      if (h.waypoint === h.dest || !h.private_flow) break;
      const nxt = h.private_flow[h.waypoint] ?? -1;
      if (nxt < 0) break;
      h.waypoint = nxt;
      continue;
    }
    const step = Math.min(budget, dist);
    // Close the larger gap first so a hero ordered mid-tile snaps back onto the grid smoothly.
    const firstX = Math.abs(dx) >= Math.abs(dy);
    const m1 = Math.min(Math.abs(firstX ? dx : dy), step);
    const m2 = Math.min(Math.abs(firstX ? dy : dx), step - m1);
    if (firstX) {
      h.x += Math.sign(dx) * m1;
      h.y += Math.sign(dy) * m2;
    } else {
      h.y += Math.sign(dy) * m1;
      h.x += Math.sign(dx) * m2;
    }
    budget -= m1 + m2;
  }
}

/** Pick up to `blocks` nearest ground creatures; they stop and hit the hero. */
export function blockAndTakeHits(sim: Sim, h: HeroState): void {
  const e = sim.enemies;
  for (const s of h.blocking) if (s < e.used) e.blocked[s] = 0;
  h.blocking = [];
  if (!heroAlive(h) || h.def.blocks === 0) return;
  const r2 = BLOCK_RADIUS * BLOCK_RADIUS;
  const near: { s: number; d: number }[] = [];
  for (let s = 0; s < e.used; s++) {
    if (e.alive[s] !== 1) continue;
    const dx = (e.x[s] ?? 0) - h.x;
    const dy = (e.y[s] ?? 0) - h.y;
    const d = dx * dx + dy * dy;
    if (d <= r2) near.push({ s, d });
  }
  near.sort((a, b) => a.d - b.d || a.s - b.s);
  for (const { s } of near.slice(0, h.def.blocks)) {
    e.blocked[s] = 1;
    h.blocking.push(s);
  }
  if (h.blocking.length > 0) h.lastCombatTick = sim.tick;
  if (sim.tick % ENEMY_HIT_EVERY !== 0) return;
  let dmg = 0;
  for (const s of h.blocking) {
    if ((e.staggerTicks[s] ?? 0) > 0) continue; // blinded or rooted creatures can't hit back
    dmg += sim.enemyDef(s).heroAttack * HP_SCALE;
  }
  if (dmg > 0) damageHero(sim, h, dmg);
}

export function damageHero(sim: Sim, h: HeroState, amount: number): void {
  if (!heroAlive(h)) return;
  h.hp -= amount;
  h.lastCombatTick = sim.tick;
  if (h.hp <= 0) {
    h.hp = 0;
    h.downedTicks = Math.max(1, evalLinear(HERO_RULES.respawn, h.level));
    h.target = -1;
    const e = sim.enemies;
    for (const s of h.blocking) if (s < e.used) e.blocked[s] = 0;
    h.blocking = [];
    sim.pushEvent({ type: 'heroDowned', ticks: h.downedTicks });
  }
}

/** Downed timer, respawn and regen. Runs every tick. */
export function tickHeroStatus(sim: Sim, h: HeroState): void {
  if (h.activeCd > 0) h.activeCd--;
  if (h.attackCd > 0) h.attackCd--;
  if (h.swing > 0) h.swing--;
  if (h.downedTicks > 0) {
    h.downedTicks--;
    if (h.downedTicks === 0) {
      const w = sim.map.width;
      h.x = h.px = tileCenter(h.home % w);
      h.y = h.py = tileCenter(Math.floor(h.home / w));
      h.dest = h.waypoint = h.home;
      h.private_flow = null;
      h.hp = h.maxHp;
      sim.pushEvent({ type: 'heroBack' });
    }
    return;
  }
  if (sim.tick - h.lastCombatTick >= HERO_RULES.regenAfterTicks && sim.tick % TICK_RATE === 0 && h.hp < h.maxHp) {
    h.hp = Math.min(h.maxHp, h.hp + Math.floor((h.maxHp * HERO_RULES.regenPerSecondBp) / 10000));
  }
}

/** Auto-attack the nearest visible creature in range, with splash or pierce. */
export function heroAttack(sim: Sim, h: HeroState): void {
  h.target = -1;
  h.hitSlots = [];
  if (!heroAlive(h)) return;
  const e = sim.enemies;
  const range = heroRange(sim, h);
  const r2 = range * range;
  let best = -1;
  let bestD = Infinity;
  for (let s = 0; s < e.used; s++) {
    if (e.alive[s] !== 1 || e.seen[s] !== 1) continue;
    // Melee heroes always fight what they block first.
    const blockedBonus = e.blocked[s] === 1 ? -1e12 : 0;
    const dx = (e.x[s] ?? 0) - h.x;
    const dy = (e.y[s] ?? 0) - h.y;
    const d = dx * dx + dy * dy;
    if (d <= r2 && d + blockedBonus < bestD) {
      bestD = d + blockedBonus;
      best = s;
    }
  }
  h.target = best;
  if (best < 0 || h.attackCd > 0) return;
  h.attackCd = h.def.cooldown;
  h.swing = 4;
  h.lastCombatTick = sim.tick;
  const dmg = heroDamage(h);
  const hits = [best];
  const tx = e.x[best] ?? 0;
  const ty = e.y[best] ?? 0;
  if (h.def.splashRadius > 0) {
    const s2 = h.def.splashRadius * h.def.splashRadius;
    for (let s = 0; s < e.used; s++) {
      if (s === best || e.alive[s] !== 1) continue;
      const dx = (e.x[s] ?? 0) - tx;
      const dy = (e.y[s] ?? 0) - ty;
      if (dx * dx + dy * dy <= s2) hits.push(s);
    }
  }
  if (h.def.pierce > 0) {
    // Pierce: the arrow carries on to the next creatures closest to the first one.
    const rest: { s: number; d: number }[] = [];
    for (let s = 0; s < e.used; s++) {
      if (s === best || e.alive[s] !== 1 || e.seen[s] !== 1) continue;
      const dx = (e.x[s] ?? 0) - tx;
      const dy = (e.y[s] ?? 0) - ty;
      rest.push({ s, d: dx * dx + dy * dy });
    }
    rest.sort((a, b) => a.d - b.d || a.s - b.s);
    for (const { s, d } of rest.slice(0, h.def.pierce)) if (d <= TILE * TILE * 4) hits.push(s);
  }
  for (const s of hits) {
    sim.hurt(s, dmg, 0);
    if (h.def.armorShred > 0) e.shredTicks[s] = Math.max(e.shredTicks[s] ?? 0, 5 * TICK_RATE);
    if (h.def.passive.id === 'starsight') mark(sim, s, 15, 3 * TICK_RATE);
  }
  h.hitSlots = hits;
}

function mark(sim: Sim, s: number, percent: number, ticks: number): void {
  const e = sim.enemies;
  if (percent >= (e.markPct[s] ?? 0)) {
    e.markPct[s] = percent;
    e.markTicks[s] = Math.max(e.markTicks[s] ?? 0, ticks);
  }
}

/** XP for creatures killed near the hero; level ups raise hp and damage. */
export function heroOnKill(sim: Sim, h: HeroState, x: number, y: number, threat: number): void {
  if (!heroAlive(h) || h.level >= HERO_RULES.maxLevel) return;
  const dx = x - h.x;
  const dy = y - h.y;
  if (dx * dx + dy * dy > HERO_RULES.xpRadius * HERO_RULES.xpRadius) return;
  h.xp += threat;
  for (;;) {
    const need = xpForNext(h.level);
    if (h.level >= HERO_RULES.maxLevel || h.xp < need) break;
    h.xp -= need;
    h.level++;
    const newMax = Math.floor((h.def.hp * HP_SCALE * levelMultBp(h.level)) / 10000);
    h.hp += newMax - h.maxHp;
    h.maxHp = newMax;
    sim.pushEvent({ type: 'heroLevel', level: h.level });
  }
}

export const xpForNext = (level: number): number => Math.max(1, evalLinear(HERO_RULES.xpToLevel, level + 1));

/** Fire the hero's active ability. Returns an error message, or null on success. */
export function useActive(sim: Sim, h: HeroState, tx: number, ty: number): string | null {
  if (!heroAlive(h)) return 'Your hero is down';
  if (h.activeCd > 0) return `${h.def.active.id} is recharging`;
  const e = sim.enemies;
  const cx = tileCenter(tx);
  const cy = tileCenter(ty);
  const within = (x: number, y: number, r: number): number[] => {
    const out: number[] = [];
    for (let s = 0; s < e.used; s++) {
      if (e.alive[s] !== 1) continue;
      const dx = (e.x[s] ?? 0) - x;
      const dy = (e.y[s] ?? 0) - y;
      if (dx * dx + dy * dy <= r * r) out.push(s);
    }
    return out;
  };
  switch (h.def.active.id) {
    case 'sunshield': // blind creatures within 2 tiles for 3 s
      for (const s of within(h.x, h.y, 2 * TILE)) e.staggerTicks[s] = Math.max(e.staggerTicks[s] ?? 0, 3 * TICK_RATE);
      break;
    case 'anvilDrop': {
      // Leap to a tile within 4 tiles: 120 damage in 1 tile, armour stripped for 5 s.
      const dx = cx - h.x;
      const dy = cy - h.y;
      if (dx * dx + dy * dy > 4 * TILE * 4 * TILE) return 'Too far to leap (4 tiles max)';
      if (sim.map.tiles[ty * sim.map.width + tx] === Tile.Rock) return 'Cannot land on rocks';
      h.x = h.px = cx;
      h.y = h.py = cy;
      h.dest = h.waypoint = ty * sim.map.width + tx;
      h.private_flow = null;
      for (const s of within(cx, cy, TILE)) {
        sim.hurt(s, 120 * HP_SCALE, 100);
        e.shredTicks[s] = Math.max(e.shredTicks[s] ?? 0, 5 * TICK_RATE);
      }
      break;
    }
    case 'frostVolley': {
      // A cone of 6 arrows toward the aimed tile: 25 damage each, slow 40% for 2 s.
      const ax = cx - h.x;
      const ay = cy - h.y;
      const alen = Math.floor(Math.sqrt(ax * ax + ay * ay));
      if (alen === 0) return 'Aim away from the hero';
      const range = heroRange(sim, h);
      const hits: { s: number; d: number }[] = [];
      for (const s of within(h.x, h.y, range)) {
        const vx = (e.x[s] ?? 0) - h.x;
        const vy = (e.y[s] ?? 0) - h.y;
        const vlen = Math.floor(Math.sqrt(vx * vx + vy * vy));
        // cos(angle) >= 0.866 (30 degrees either side), in integers.
        if (vlen === 0 || (vx * ax + vy * ay) * 1000 >= 866 * vlen * alen) hits.push({ s, d: vlen });
      }
      hits.sort((a, b) => a.d - b.d || a.s - b.s);
      for (const { s } of hits.slice(0, 6)) {
        sim.hurt(s, 25 * HP_SCALE, 0);
        sim.slow(s, 40, 2 * TICK_RATE);
      }
      break;
    }
    case 'rootbind': {
      // Root creatures in a 1.5-tile circle for 2.5 s.
      const dx = cx - h.x;
      const dy = cy - h.y;
      const range = heroRange(sim, h);
      if (dx * dx + dy * dy > range * range) return 'Out of range';
      for (const s of within(cx, cy, (3 * TILE) >> 1)) e.staggerTicks[s] = Math.max(e.staggerTicks[s] ?? 0, (5 * TICK_RATE) >> 1);
      break;
    }
    case 'starmark': {
      // Mark the 5 strongest creatures in range: +25% damage taken for 6 s.
      const list = within(h.x, h.y, heroRange(sim, h))
        .filter((s) => e.seen[s] === 1)
        .sort((a, b) => (e.hp[b] ?? 0) - (e.hp[a] ?? 0) || a - b)
        .slice(0, 5);
      if (list.length === 0) return 'No creatures in range';
      for (const s of list) mark(sim, s, 25, 6 * TICK_RATE);
      break;
    }
    default:
      return `Ability ${h.def.active.id} is not in the prototype yet`;
  }
  h.activeCd = h.def.active.cooldownTicks;
  h.lastCombatTick = sim.tick;
  sim.pushEvent({ type: 'heroActive', id: h.def.active.id, x: cx, y: cy });
  return null;
}

/** Light aura: lifts fog (handled by the light map) and paints the House colour each tick. */
export function paintAura(sim: Sim, h: HeroState, paint: (i: number, mask: number) => void): void {
  if (!heroAlive(h)) return;
  const { width, height } = sim.map;
  const r = HERO_RULES.auraRadius;
  const tx = toTile(h.x);
  const ty = toTile(h.y);
  const span = Math.ceil(r / TILE);
  for (let y = Math.max(0, ty - span); y <= Math.min(height - 1, ty + span); y++) {
    for (let x = Math.max(0, tx - span); x <= Math.min(width - 1, tx + span); x++) {
      const dx = tileCenter(x) - h.x;
      const dy = tileCenter(y) - h.y;
      if (dx * dx + dy * dy <= r * r) paint(y * width + x, h.def.paint);
    }
  }
}

export { pct };
