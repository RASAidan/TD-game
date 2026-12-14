/**
 * Fixed-point units for the simulation.
 *
 * The sim never uses floating point for game state: browsers and CPUs can disagree on float
 * results, which would break replays and server-side verification. Positions are integers in
 * "units", where one tile is TILE units wide. Hit points are stored x100 (HP_SCALE).
 */
export const TICK_RATE = 20; // sim ticks per second
export const TILE = 1000; // units per tile (matches the systems spec: 1000 = 1 tile)
export const HALF_TILE = TILE >> 1;
export const HP_SCALE = 100;

/** Seconds -> ticks (rounded). Only used on constant data at load time. */
export const secs = (s: number): number => Math.round(s * TICK_RATE);

/** Tiles -> units (rounded). Only used on constant data at load time. */
export const tiles = (t: number): number => Math.round(t * TILE);

/** Tiles per second -> units per tick (rounded). */
export const tilesPerSec = (t: number): number => Math.round((t * TILE) / TICK_RATE);

/** Integer percentage of a value, rounded down. */
export const pct = (value: number, percent: number): number => Math.floor((value * percent) / 100);

export const tileCenter = (t: number): number => t * TILE + HALF_TILE;
export const toTile = (u: number): number => Math.floor(u / TILE);
