import { describe, expect, it } from 'vitest';
import { HOLLOW_HILLS_1, Light, Sim, secs } from '../src/sim/index.ts';

describe('stress', () => {
  it('handles 300 enemies and 40 towers well under a 50 ms tick budget', () => {
    const waves = [{ theme: 'swarm', groups: [{ kind: 'shellback' as const, count: 300, every: 1, delay: 0 }] }];
    const sim = new Sim({ seed: 3, map: HOLLOW_HILLS_1, waves });
    sim.gold = 1_000_000;
    sim.colors.push(Light.Red, Light.Blue);
    const kinds = ['beacon', 'ember', 'prism'] as const;
    let placed = 0;
    for (let y = 0; y < sim.map.height && placed < 40; y++) {
      for (let x = 0; x < sim.map.width && placed < 40; x++) {
        if (sim.canBuildOn(x, y) && (x + y) % 2 === 0) {
          expect(sim.apply({ type: 'build', kind: kinds[placed % 3]!, x, y }).ok).toBe(true);
          placed++;
        }
      }
    }
    sim.apply({ type: 'callWave' });
    // Make every creature unkillable so the swarm builds up to full size.
    const tank = (): void => {
      for (let s = 0; s < sim.enemies.used; s++) sim.enemies.hp[s] = 1_000_000_000;
    };
    for (let i = 0; i < secs(15); i++) {
      sim.step();
      tank();
    }
    let peak = 0;
    const t0 = performance.now();
    const N = 400;
    for (let i = 0; i < N; i++) {
      sim.step();
      tank();
      peak = Math.max(peak, sim.enemies.aliveCount);
    }
    const msPerTick = (performance.now() - t0) / N;
    console.log(`stress: peak ${peak} enemies, ${placed} towers, ${msPerTick.toFixed(3)} ms/tick`);
    expect(placed).toBe(40);
    expect(peak).toBeGreaterThanOrEqual(250);
    expect(msPerTick).toBeLessThan(5);
  });
});
