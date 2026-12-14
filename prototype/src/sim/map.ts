/**
 * Map parsing and the flow field.
 *
 * Legend: S spawn, E exit (village gate), '.' path, '#' buildable ground, '~' blocked (rocks).
 * Enemies never path-find: one breadth-first search from the exit gives every tile its distance
 * and next step. Enemies just read their tile. This also supports mazing later: rebuild the field
 * when towers block tiles and refuse placements that cut the spawn off.
 */

export const Tile = {
  Ground: 0,
  Path: 1,
  Rock: 2,
} as const;
export type TileType = (typeof Tile)[keyof typeof Tile];

export interface MapDef {
  readonly id: string;
  readonly name: string;
  readonly rows: readonly string[];
}

export interface GameMap {
  readonly id: string;
  readonly name: string;
  readonly width: number;
  readonly height: number;
  readonly tiles: Uint8Array; // TileType per tile
  readonly spawn: number; // tile index
  readonly exit: number; // tile index
  readonly flow: FlowField;
}

export interface FlowField {
  /** Steps to the exit, or -1 if unreachable. */
  readonly dist: Int32Array;
  /** Index of the next tile toward the exit, or -1. */
  readonly next: Int32Array;
}

export class MapError extends Error {
  override name = 'MapError';
}

export function parseMap(def: MapDef): GameMap {
  const height = def.rows.length;
  if (height === 0) throw new MapError(`Map ${def.id}: no rows`);
  const width = (def.rows[0] ?? '').length;
  if (width === 0) throw new MapError(`Map ${def.id}: empty first row`);

  const tiles = new Uint8Array(width * height);
  let spawn = -1;
  let exit = -1;

  def.rows.forEach((row, y) => {
    if (row.length !== width) {
      throw new MapError(`Map ${def.id}: row ${y} is ${row.length} wide, expected ${width}`);
    }
    for (let x = 0; x < width; x++) {
      const i = y * width + x;
      const ch = row[x];
      switch (ch) {
        case '#':
          tiles[i] = Tile.Ground;
          break;
        case '~':
          tiles[i] = Tile.Rock;
          break;
        case '.':
          tiles[i] = Tile.Path;
          break;
        case 'S':
          if (spawn >= 0) throw new MapError(`Map ${def.id}: more than one spawn`);
          spawn = i;
          tiles[i] = Tile.Path;
          break;
        case 'E':
          if (exit >= 0) throw new MapError(`Map ${def.id}: more than one exit`);
          exit = i;
          tiles[i] = Tile.Path;
          break;
        default:
          throw new MapError(`Map ${def.id}: unknown tile '${String(ch)}' at ${x},${y}`);
      }
    }
  });

  if (spawn < 0) throw new MapError(`Map ${def.id}: no spawn (S)`);
  if (exit < 0) throw new MapError(`Map ${def.id}: no exit (E)`);

  const flow = buildFlowField(width, height, (i) => tiles[i] === Tile.Path, exit);
  if ((flow.dist[spawn] ?? -1) < 0) throw new MapError(`Map ${def.id}: spawn cannot reach the exit`);

  return { id: def.id, name: def.name, width, height, tiles, spawn, exit, flow };
}

/** BFS from the exit over walkable tiles. Neighbour order is fixed so the result is deterministic. */
export function buildFlowField(
  width: number,
  height: number,
  walkable: (i: number) => boolean,
  exit: number,
): FlowField {
  const n = width * height;
  const dist = new Int32Array(n).fill(-1);
  const next = new Int32Array(n).fill(-1);
  const queue = new Int32Array(n);
  let head = 0;
  let tail = 0;
  dist[exit] = 0;
  queue[tail++] = exit;

  while (head < tail) {
    const cur = queue[head++] as number;
    const cx = cur % width;
    const cy = (cur - cx) / width;
    const d = (dist[cur] as number) + 1;
    // up, right, down, left
    const neighbours = [
      cy > 0 ? cur - width : -1,
      cx < width - 1 ? cur + 1 : -1,
      cy < height - 1 ? cur + width : -1,
      cx > 0 ? cur - 1 : -1,
    ];
    for (const nb of neighbours) {
      if (nb < 0 || dist[nb] !== -1 || !walkable(nb)) continue;
      dist[nb] = d;
      next[nb] = cur;
      queue[tail++] = nb;
    }
  }
  return { dist, next };
}

/** Hollow Hills, map 1. 18x9 to match the design grid (64 px tiles at 1280x720). */
export const HOLLOW_HILLS_1: MapDef = {
  id: 'hollow-hills-1',
  name: 'Hollow Hills: Wickhall Gate',
  rows: [
    '##################',
    'S.....############',
    '#####.###...####~#',
    '#~###.###.#.######',
    '#####.....#.######',
    '###########.....##',
    '####~##########.##',
    '###############..E',
    '######~###########',
  ],
};
