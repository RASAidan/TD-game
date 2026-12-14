/**
 * Player actions. Everything a player can do goes through one of these, so a run is fully
 * described by (seed, map, list of timestamped actions). Replay files and server checks parse
 * untrusted JSON, so `parseAction` validates shape and types at runtime.
 */
import { TOWERS, type TowerKind } from './data.ts';

export type TargetMode = 'first' | 'last' | 'strong';
export const TARGET_MODES: readonly TargetMode[] = ['first', 'last', 'strong'];

export type Action =
  | { readonly type: 'build'; readonly kind: TowerKind; readonly x: number; readonly y: number }
  | { readonly type: 'upgrade'; readonly towerId: number }
  | { readonly type: 'sell'; readonly towerId: number }
  | { readonly type: 'setTargeting'; readonly towerId: number; readonly mode: TargetMode }
  | { readonly type: 'hireKeeper' }
  | { readonly type: 'callWave' }
  | { readonly type: 'pick'; readonly index: number }
  | { readonly type: 'moveHero'; readonly x: number; readonly y: number }
  | { readonly type: 'heroAbility'; readonly x: number; readonly y: number };

export interface LoggedAction {
  readonly tick: number;
  readonly action: Action;
}

export type ActionResult = { readonly ok: true } | { readonly ok: false; readonly error: string };
export const OK: ActionResult = { ok: true };
export const fail = (error: string): ActionResult => ({ ok: false, error });

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null;

/** Parse an unknown value (e.g. from JSON) into an Action, or throw with a clear reason. */
export function parseAction(raw: unknown): Action {
  if (!isRecord(raw)) throw new TypeError('Action must be an object');
  const t = raw['type'];
  switch (t) {
    case 'build': {
      const { kind, x, y } = raw;
      if (typeof kind !== 'string' || !(kind in TOWERS)) throw new TypeError(`build: unknown tower kind ${String(kind)}`);
      if (!isInt(x) || !isInt(y)) throw new TypeError('build: x and y must be integers');
      return { type: 'build', kind: kind as TowerKind, x, y };
    }
    case 'upgrade':
    case 'sell': {
      const { towerId } = raw;
      if (!isInt(towerId)) throw new TypeError(`${t}: towerId must be an integer`);
      return { type: t, towerId };
    }
    case 'setTargeting': {
      const { towerId, mode } = raw;
      if (!isInt(towerId)) throw new TypeError('setTargeting: towerId must be an integer');
      if (!TARGET_MODES.includes(mode as TargetMode)) throw new TypeError(`setTargeting: bad mode ${String(mode)}`);
      return { type: 'setTargeting', towerId, mode: mode as TargetMode };
    }
    case 'hireKeeper':
    case 'callWave':
      return { type: t };
    case 'pick': {
      const { index } = raw;
      if (!isInt(index)) throw new TypeError('pick: index must be an integer');
      return { type: 'pick', index };
    }
    case 'moveHero':
    case 'heroAbility': {
      const { x, y } = raw;
      if (!isInt(x) || !isInt(y)) throw new TypeError(`${t}: x and y must be integers`);
      return { type: t, x, y };
    }
    default:
      throw new TypeError(`Unknown action type ${String(t)}`);
  }
}

export function parseLog(raw: unknown): LoggedAction[] {
  if (!Array.isArray(raw)) throw new TypeError('Action log must be an array');
  let last = -1;
  return raw.map((entry: unknown, i) => {
    if (!isRecord(entry)) throw new TypeError(`Log entry ${i} must be an object`);
    const { tick } = entry;
    if (!isInt(tick) || tick < 0) throw new TypeError(`Log entry ${i}: bad tick`);
    if (tick < last) throw new TypeError(`Log entry ${i}: ticks must not go backwards`);
    last = tick;
    return { tick, action: parseAction(entry['action']) };
  });
}
