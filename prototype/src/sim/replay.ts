/**
 * Replay files: seed + map + action log + the result the client claims. A server can call
 * `verifyReplay` on an uploaded file and accept the score only if the re-run matches.
 */
import { parseLog, type LoggedAction } from './actions.ts';
import { STARTER_HEROES, type HeroId } from './config.ts';
import { HOLLOW_HILLS_1, type MapDef } from './map.ts';
import { Sim, type RunSummary } from './sim.ts';

export const REPLAY_VERSION = 2;

export interface ReplayFile {
  readonly version: number;
  readonly seed: number;
  readonly mapId: string;
  readonly heroId: HeroId;
  readonly log: readonly LoggedAction[];
  readonly result: RunSummary;
}

const MAPS: Readonly<Record<string, MapDef>> = { [HOLLOW_HILLS_1.id]: HOLLOW_HILLS_1 };

export function mapById(id: string): MapDef {
  const m = MAPS[id];
  if (!m) throw new Error(`Unknown map ${id}`);
  return m;
}

export function makeReplay(sim: Sim): ReplayFile {
  return { version: REPLAY_VERSION, seed: sim.seed, mapId: sim.map.id, heroId: sim.hero.def.id, log: [...sim.log], result: sim.summary() };
}

export function parseReplay(raw: unknown): ReplayFile {
  if (typeof raw !== 'object' || raw === null) throw new TypeError('Replay must be an object');
  const r = raw as Record<string, unknown>;
  if (r['version'] !== REPLAY_VERSION) throw new TypeError(`Unsupported replay version ${String(r['version'])}`);
  const seed = r['seed'];
  const mapId = r['mapId'];
  const result = r['result'];
  if (typeof seed !== 'number' || !Number.isInteger(seed)) throw new TypeError('Replay seed must be an integer');
  if (typeof mapId !== 'string') throw new TypeError('Replay mapId must be a string');
  const heroId = r['heroId'];
  if (!STARTER_HEROES.includes(heroId as HeroId)) throw new TypeError(`Replay heroId ${String(heroId)} is not a known hero`);
  if (typeof result !== 'object' || result === null) throw new TypeError('Replay result missing');
  const ticks = (result as Record<string, unknown>)['ticks'];
  if (typeof ticks !== 'number' || !Number.isInteger(ticks) || ticks < 0) throw new TypeError('Replay result.ticks invalid');
  return { version: REPLAY_VERSION, seed, mapId, heroId: heroId as HeroId, log: parseLog(r['log']), result: result as RunSummary };
}

export interface VerifyResult {
  readonly ok: boolean;
  readonly expected: string;
  readonly actual: string;
  readonly summary: RunSummary | null;
  /** Why the replay could not be re-run (e.g. an action that was impossible at its tick). */
  readonly error?: string;
}

/**
 * Re-run a replay headless and compare its state hash with the claimed result.
 * Throws only for an unknown map; an impossible or edited log returns ok: false with a reason.
 */
export function verifyReplay(file: ReplayFile): VerifyResult {
  const map = mapById(file.mapId);
  try {
    const sim = Sim.replay({ seed: file.seed, map, heroId: file.heroId }, file.log, file.result.ticks);
    const summary = sim.summary();
    return { ok: summary.hash === file.result.hash, expected: file.result.hash, actual: summary.hash, summary };
  } catch (err) {
    const error = err instanceof Error ? err.message : String(err);
    return { ok: false, expected: file.result.hash, actual: 'n/a', summary: null, error };
  }
}
