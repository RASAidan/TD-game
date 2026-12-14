/**
 * Owns the running Sim and the UI-only state (tool, selection, speed, pause). The Phaser scene
 * and the DOM HUD both talk to the game through this, never by mutating the Sim directly.
 */
import {
  ACTIVE_AIMED,
  HOLLOW_HILLS_1,
  Sim,
  TILE,
  makeReplay,
  verifyReplay,
  type Action,
  type ActionResult,
  type HeroId,
  type TowerKind,
  type VerifyResult,
} from '../sim/index.ts';

export type Speed = 1 | 2 | 3;

export interface UiState {
  tool: TowerKind | null;
  selected: number | null;
  /** Next board click sends the hero there. */
  heroMode: boolean;
  /** Next board click aims the hero's active ability. */
  aimMode: boolean;
  heroId: HeroId;
  speed: Speed;
  paused: boolean;
  started: boolean;
}

type Listener = () => void;

export class Controller {
  sim: Sim;
  readonly ui: UiState = { tool: null, selected: null, heroMode: false, aimMode: false, heroId: 'aric', speed: 1, paused: false, started: false };
  lastVerify: VerifyResult | null = null;
  private toastFn: (msg: string, kind?: 'error' | 'info') => void = () => undefined;
  private resetListeners: Listener[] = [];

  constructor(seed = randomSeed()) {
    this.sim = new Sim({ seed, map: HOLLOW_HILLS_1, heroId: this.ui.heroId });
  }

  setToast(fn: (msg: string, kind?: 'error' | 'info') => void): void {
    this.toastFn = fn;
  }

  toast(msg: string, kind: 'error' | 'info' = 'info'): void {
    this.toastFn(msg, kind);
  }

  onReset(fn: Listener): void {
    this.resetListeners.push(fn);
  }

  /** Apply a player action; failures become a toast instead of an exception. */
  act(action: Action): ActionResult {
    let res: ActionResult;
    try {
      res = this.sim.apply(action);
    } catch (err) {
      console.error('Action crashed', action, err);
      res = { ok: false, error: 'Something went wrong (see console)' };
    }
    if (!res.ok) this.toast(res.error, 'error');
    if (res.ok && action.type === 'sell' && this.ui.selected === action.towerId) this.ui.selected = null;
    return res;
  }

  selectTool(kind: TowerKind | null): void {
    this.ui.tool = this.ui.tool === kind ? null : kind;
    if (this.ui.tool) {
      this.ui.selected = null;
      this.ui.heroMode = false;
      this.ui.aimMode = false;
    }
  }

  toggleHeroMode(): void {
    this.ui.heroMode = !this.ui.heroMode;
    this.ui.aimMode = false;
    if (this.ui.heroMode) {
      this.ui.tool = null;
      this.ui.selected = null;
    }
  }

  /** Q / ability button: self-cast abilities fire now, aimed ones wait for a board click. */
  useAbility(): void {
    const h = this.sim.hero;
    if (ACTIVE_AIMED[h.def.active.id] === 'tile') {
      this.ui.aimMode = !this.ui.aimMode;
      this.ui.heroMode = false;
      this.ui.tool = null;
      this.ui.selected = null;
      return;
    }
    const w = this.sim.map.width;
    const tile = Math.floor(h.y / TILE) * w + Math.floor(h.x / TILE);
    this.act({ type: 'heroAbility', x: tile % w, y: Math.floor(tile / w) });
  }

  cycleSpeed(): void {
    this.ui.speed = this.ui.speed === 1 ? 2 : this.ui.speed === 2 ? 3 : 1;
  }

  togglePause(): void {
    this.ui.paused = !this.ui.paused;
  }

  /** Start a new night (optionally same seed / another hero). */
  restart(seed = randomSeed(), heroId: HeroId = this.ui.heroId): void {
    this.ui.heroId = heroId;
    this.sim = new Sim({ seed, map: HOLLOW_HILLS_1, heroId });
    Object.assign(this.ui, { tool: null, selected: null, heroMode: false, aimMode: false, paused: false, started: true } satisfies Partial<UiState>);
    this.lastVerify = null;
    for (const fn of this.resetListeners) fn();
  }

  /** Re-run the whole night from its input log and check the result matches. */
  verify(): VerifyResult {
    this.lastVerify = verifyReplay(makeReplay(this.sim));
    return this.lastVerify;
  }

  downloadReplay(): void {
    const data = JSON.stringify(makeReplay(this.sim));
    const url = URL.createObjectURL(new Blob([data], { type: 'application/json' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = `lanternfall-replay-${this.sim.seed}.json`;
    a.click();
    setTimeout(() => {
      URL.revokeObjectURL(url);
    }, 1000);
  }
}

export function randomSeed(): number {
  // The view may use real randomness to choose a seed; the sim itself never does.
  const fromUrl = new URLSearchParams(location.search).get('seed');
  if (fromUrl && /^\d+$/.test(fromUrl)) return Number(fromUrl) >>> 0;
  return Math.floor(Math.random() * 2 ** 31);
}
