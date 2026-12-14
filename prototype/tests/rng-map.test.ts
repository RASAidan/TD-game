import { describe, expect, it } from 'vitest';
import { HOLLOW_HILLS_1, MapError, Tile, parseMap } from '../src/sim/index.ts';
import { Rng } from '../src/sim/rng.ts';

describe('Rng', () => {
  it('repeats the same sequence for the same seed', () => {
    const a = new Rng(99);
    const b = new Rng(99);
    for (let i = 0; i < 1000; i++) expect(a.nextU32()).toBe(b.nextU32());
  });

  it('differs between seeds and stays in range', () => {
    const a = new Rng(1);
    const b = new Rng(2);
    expect(a.nextU32()).not.toBe(b.nextU32());
    const counts = [0, 0, 0, 0];
    for (let i = 0; i < 4000; i++) counts[a.int(4)]!++;
    for (const c of counts) expect(c).toBeGreaterThan(850);
  });

  it('rejects bad input', () => {
    expect(() => new Rng(1.5)).toThrow();
    expect(() => new Rng(1).int(0)).toThrow();
  });
});

describe('parseMap and flow field', () => {
  it('parses the first Hollow Hills map and every path tile leads to the exit', () => {
    const m = parseMap(HOLLOW_HILLS_1);
    expect(m.width).toBe(18);
    expect(m.height).toBe(9);
    const { dist, next } = m.flow;
    expect(dist[m.exit]).toBe(0);
    expect(dist[m.spawn]).toBeGreaterThan(20);
    for (let i = 0; i < m.tiles.length; i++) {
      if (m.tiles[i] !== Tile.Path || i === m.exit) continue;
      const nx = next[i]!;
      expect(nx).toBeGreaterThanOrEqual(0);
      expect(dist[nx]).toBe(dist[i]! - 1);
      // Next step is an orthogonal neighbour.
      const d = Math.abs((nx % m.width) - (i % m.width)) + Math.abs(Math.floor(nx / m.width) - Math.floor(i / m.width));
      expect(d).toBe(1);
    }
  });

  it.each([
    [{ id: 'x', name: 'x', rows: [] }, /no rows/],
    [{ id: 'x', name: 'x', rows: ['S.E', '##'] }, /row 1/],
    [{ id: 'x', name: 'x', rows: ['..E'] }, /no spawn/],
    [{ id: 'x', name: 'x', rows: ['S..'] }, /no exit/],
    [{ id: 'x', name: 'x', rows: ['S#E'] }, /cannot reach/],
    [{ id: 'x', name: 'x', rows: ['S?E'] }, /unknown tile/],
    [{ id: 'x', name: 'x', rows: ['SSE'] }, /more than one spawn/],
  ])('rejects broken maps (%#)', (def, msg) => {
    expect(() => parseMap(def)).toThrow(MapError);
    expect(() => parseMap(def)).toThrow(msg);
  });
});
