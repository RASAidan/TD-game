/**
 * Enemies stored as a struct of typed arrays (data-oriented, per physics-mechanics.md section 4).
 * Cheap on phones, trivial to hash for replays. Slots are reused through a free list; `uid`
 * gives each spawned enemy a stable identity across slot reuse.
 */
import type { EnemyKind } from './data.ts';

export const ENEMY_KINDS: readonly EnemyKind[] = [
  'mistling',
  'skitter',
  'shellback',
  'twinnie',
  'twinlet',
  'veiler',
  'hollowbeast',
  'cragmaw',
];
export const enemyKindIndex = (k: EnemyKind): number => ENEMY_KINDS.indexOf(k);

export class EnemyPool {
  capacity: number;
  /** Highest slot ever used + 1. Loops run to here. */
  used = 0;
  aliveCount = 0;

  alive!: Uint8Array;
  kind!: Uint8Array;
  uid!: Int32Array;
  x!: Int32Array;
  y!: Int32Array;
  /** Position at the start of the last tick, for render interpolation. */
  px!: Int32Array;
  py!: Int32Array;
  hp!: Int32Array;
  maxHp!: Int32Array;
  waypoint!: Int32Array;
  slowTicks!: Int32Array;
  slowPct!: Int32Array;
  dotTicks!: Int32Array;
  kindledTicks!: Int32Array;
  shredTicks!: Int32Array;
  staggerTicks!: Int32Array;
  staggerCd!: Int32Array;
  /** Light mask of the enemy's tile this tick (for effects and rendering). */
  mask!: Uint8Array;
  /** 1 if some tower can see it this tick. Render hint for hidden enemies. */
  seen!: Uint8Array;
  hitTicks!: Uint8Array;
  /** 1 while the hero holds this creature in place. */
  blocked!: Uint8Array;
  /** Marked creatures take markPct% more damage. */
  markTicks!: Int32Array;
  markPct!: Int32Array;

  private free: number[] = [];

  constructor(capacity = 256) {
    this.capacity = capacity;
    this.allocate(capacity);
  }

  private allocate(cap: number): void {
    const grow = <T extends Uint8Array | Int32Array>(old: T | undefined, make: (n: number) => T): T => {
      const arr = make(cap);
      if (old) arr.set(old);
      return arr;
    };
    const u8 = (n: number) => new Uint8Array(n);
    const i32 = (n: number) => new Int32Array(n);
    // `as` casts: fields are undefined only during the very first allocate() call.
    const self = this as Partial<EnemyPool>;
    this.alive = grow(self.alive, u8);
    this.kind = grow(self.kind, u8);
    this.uid = grow(self.uid, i32);
    this.x = grow(self.x, i32);
    this.y = grow(self.y, i32);
    this.px = grow(self.px, i32);
    this.py = grow(self.py, i32);
    this.hp = grow(self.hp, i32);
    this.maxHp = grow(self.maxHp, i32);
    this.waypoint = grow(self.waypoint, i32);
    this.slowTicks = grow(self.slowTicks, i32);
    this.slowPct = grow(self.slowPct, i32);
    this.dotTicks = grow(self.dotTicks, i32);
    this.kindledTicks = grow(self.kindledTicks, i32);
    this.shredTicks = grow(self.shredTicks, i32);
    this.staggerTicks = grow(self.staggerTicks, i32);
    this.staggerCd = grow(self.staggerCd, i32);
    this.mask = grow(self.mask, u8);
    this.seen = grow(self.seen, u8);
    this.hitTicks = grow(self.hitTicks, u8);
    this.blocked = grow(self.blocked, u8);
    this.markTicks = grow(self.markTicks, i32);
    this.markPct = grow(self.markPct, i32);
    this.capacity = cap;
  }

  /** Returns the slot of a new zeroed enemy. Grows the pool if needed. */
  add(): number {
    let slot = this.free.pop();
    if (slot === undefined) {
      if (this.used >= this.capacity) this.allocate(this.capacity * 2);
      slot = this.used++;
    }
    this.alive[slot] = 1;
    this.slowTicks[slot] = 0;
    this.slowPct[slot] = 0;
    this.dotTicks[slot] = 0;
    this.kindledTicks[slot] = 0;
    this.shredTicks[slot] = 0;
    this.staggerTicks[slot] = 0;
    this.staggerCd[slot] = 0;
    this.mask[slot] = 0;
    this.seen[slot] = 0;
    this.hitTicks[slot] = 0;
    this.blocked[slot] = 0;
    this.markTicks[slot] = 0;
    this.markPct[slot] = 0;
    this.aliveCount++;
    return slot;
  }

  remove(slot: number): void {
    if (this.alive[slot] !== 1) throw new Error(`EnemyPool.remove: slot ${slot} is not alive`);
    this.alive[slot] = 0;
    this.aliveCount--;
    // Push so the lowest freed slot is reused last; order only needs to be deterministic.
    this.free.push(slot);
  }

  isAlive(slot: number): boolean {
    return slot >= 0 && slot < this.used && this.alive[slot] === 1;
  }
}
