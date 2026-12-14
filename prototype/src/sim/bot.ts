/**
 * A simple scripted player. Used by tests (replay determinism, "the night is winnable") and by
 * `npm run playtest` for quick balance checks. It is not part of the shipped game.
 */
import type { Action } from './actions.ts';
import { TOWERS, TOWER_FOR_COLOR, type TowerKind } from './data.ts';
import { TILE, tileCenter } from './fixed.ts';
import { Tile } from './map.ts';
import type { Sim } from './sim.ts';

export interface BotOptions {
  /** 0..1: how much of its gold the bot is willing to spend each decision. */
  readonly greed?: number;
  readonly keepers?: number;
  readonly useLamps?: boolean;
  readonly callEarly?: boolean;
}

/** Count of path tiles within a range of a tile; the bot's placement score. */
export function pathCoverage(sim: Sim, tx: number, ty: number, range: number): number {
  const { width, height, tiles } = sim.map;
  const r2 = range * range;
  let n = 0;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (tiles[y * width + x] !== Tile.Path) continue;
      const dx = tileCenter(x) - tileCenter(tx);
      const dy = tileCenter(y) - tileCenter(ty);
      if (dx * dx + dy * dy <= r2) n++;
    }
  }
  return n;
}

/** Decide at most one action for the current tick. */
export function botDecide(sim: Sim, opts: BotOptions = {}): Action | null {
  if (sim.isOver) return null;
  if (sim.phase === 'pick') return { type: 'pick', index: 0 };
  if (sim.tick % 10 !== 0) return null;

  const keeperTarget = opts.keepers ?? 3;
  if (sim.phase === 'build' && sim.keepers < keeperTarget && sim.wave >= 1 && sim.gold >= 50 + 20) return { type: 'hireKeeper' };

  // Deep fog: put lamps next to towers that lost sight.
  if ((opts.useLamps ?? true) && sim.deepFog) {
    const lamps = sim.towers.filter((t) => t.kind === 'lamp').length;
    if (lamps < 4 && sim.gold >= sim.buildCost('lamp')) {
      const spot = bestSpot(sim, TOWERS.lamp.range);
      if (spot) return { type: 'build', kind: 'lamp', x: spot.x, y: spot.y };
    }
  }

  // Build one tower per owned colour in rotation, preferring colours we have fewest of.
  const kinds: TowerKind[] = sim.colors.map((c) => TOWER_FOR_COLOR[c]);
  kinds.sort((a, b) => sim.towers.filter((t) => t.kind === a).length - sim.towers.filter((t) => t.kind === b).length);
  const beamTowers = sim.towers.filter((t) => t.kind !== 'lamp');
  const kind = kinds[0];
  if (kind && (beamTowers.length < 4 + sim.wave || beamTowers.every((t) => t.level === 3))) {
    if (sim.gold >= sim.buildCost(kind)) {
      const spot = bestSpot(sim, TOWERS[kind].range);
      if (spot) return { type: 'build', kind, x: spot.x, y: spot.y };
    }
    if (beamTowers.length < 3) return null; // save up
  }
  // Otherwise upgrade the cheapest upgradable beam tower.
  let best: { id: number; cost: number } | null = null;
  for (const t of beamTowers) {
    const c = sim.upgradeCost(t);
    if (c !== null && (!best || c < best.cost)) best = { id: t.id, cost: c };
  }
  if (best && sim.gold >= best.cost) return { type: 'upgrade', towerId: best.id };
  // Nothing worth buying: call the next wave early for bonus gold.
  if ((opts.callEarly ?? true) && sim.phase === 'build' && sim.wave >= 1) return { type: 'callWave' };
  return null;
}

function bestSpot(sim: Sim, range: number): { x: number; y: number } | null {
  let best: { x: number; y: number; score: number } | null = null;
  for (let y = 0; y < sim.map.height; y++) {
    for (let x = 0; x < sim.map.width; x++) {
      if (!sim.canBuildOn(x, y)) continue;
      // Prefer spots near the exit side slightly so early leaks get a second chance.
      const score = pathCoverage(sim, x, y, range) * TILE - (sim.map.flow.dist[nearestPath(sim, x, y)] ?? 0);
      if (!best || score > best.score) best = { x, y, score };
    }
  }
  return best;
}

function nearestPath(sim: Sim, x: number, y: number): number {
  const { width, height, tiles } = sim.map;
  let bestI = sim.map.exit;
  let bestD = Infinity;
  for (let yy = Math.max(0, y - 2); yy <= Math.min(height - 1, y + 2); yy++) {
    for (let xx = Math.max(0, x - 2); xx <= Math.min(width - 1, x + 2); xx++) {
      const i = yy * width + xx;
      if (tiles[i] !== Tile.Path) continue;
      const d = Math.abs(xx - x) + Math.abs(yy - y);
      if (d < bestD) {
        bestD = d;
        bestI = i;
      }
    }
  }
  return bestI;
}

/** Play a whole night with the bot. Returns the finished sim. */
export function playNight(sim: Sim, opts: BotOptions = {}, maxTicks = 20 * 60 * 30): Sim {
  while (!sim.isOver && sim.tick < maxTicks) {
    const a = botDecide(sim, opts);
    if (a) sim.apply(a);
    if (sim.phase !== 'pick') sim.step();
  }
  return sim;
}
