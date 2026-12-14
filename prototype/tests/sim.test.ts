import { describe, expect, it } from 'vitest';
import {
  BUILD_TICKS,
  CALL_EARLY_GOLD_MAX,
  ENEMIES,
  FIRST_BUILD_TICKS,
  INTEREST_CAP,
  KEEPER_COST,
  KEEPER_COST_STEP,
  KEEPER_GOLD,
  Light,
  START_GOLD,
  START_LIVES,
  TOWERS,
  secs,
  waveBonus,
  type WaveDef,
} from '../src/sim/index.ts';
import { LANE, makeSim, stepUntil } from './helpers.ts';

const one = (kind: WaveDef['groups'][number]['kind'], count = 1): WaveDef => ({
  theme: kind,
  groups: [{ kind, count, every: secs(0.5), delay: 0 }],
});

describe('building and economy', () => {
  it('builds on ground only, charges gold and logs only valid actions', () => {
    const sim = makeSim();
    expect(sim.apply({ type: 'build', kind: 'beacon', x: 3, y: 1 }).ok).toBe(false); // path
    expect(sim.apply({ type: 'build', kind: 'beacon', x: 30, y: 0 }).ok).toBe(false); // off map
    expect(sim.apply({ type: 'build', kind: 'ember', x: 3, y: 0 })).toEqual({ ok: false, error: expect.stringMatching(/not unlocked/) as unknown });
    expect(sim.apply({ type: 'build', kind: 'beacon', x: 3, y: 0 }).ok).toBe(true);
    expect(sim.apply({ type: 'build', kind: 'beacon', x: 3, y: 0 }).ok).toBe(false); // occupied
    expect(sim.gold).toBe(START_GOLD - TOWERS.beacon.cost);
    expect(sim.log).toHaveLength(1);
  });

  it('refunds 100% in build phase and 70% during a wave', () => {
    const sim = makeSim([one('mistling', 50)]);
    sim.apply({ type: 'build', kind: 'beacon', x: 0, y: 0 });
    sim.apply({ type: 'sell', towerId: 1 });
    expect(sim.gold).toBe(START_GOLD);
    sim.apply({ type: 'build', kind: 'beacon', x: 0, y: 0 });
    sim.apply({ type: 'callWave' });
    sim.step();
    const before = sim.gold;
    sim.apply({ type: 'sell', towerId: 2 });
    expect(sim.gold - before).toBe(Math.floor((TOWERS.beacon.cost * 70) / 100));
  });

  it('pays early-call gold, wave bonus, capped interest and keepers at wave end', () => {
    const sim = makeSim([one('mistling'), one('mistling')]);
    sim.apply({ type: 'build', kind: 'beacon', x: 5, y: 0 });
    sim.apply({ type: 'hireKeeper' });
    expect(sim.keepers).toBe(1);
    sim.gold = 5000;
    sim.apply({ type: 'callWave' });
    expect(sim.gold).toBe(5000 + Math.min(CALL_EARLY_GOLD_MAX, Math.floor(FIRST_BUILD_TICKS / 20)));
    const g0 = sim.gold;
    stepUntil(sim, () => sim.phase === 'build');
    const end = sim.drainEvents().find((e) => e.type === 'waveEnd');
    expect(end).toMatchObject({ wave: 1, interest: INTEREST_CAP, keepers: KEEPER_GOLD, bonus: waveBonus(1) });
    expect(sim.gold).toBeGreaterThanOrEqual(g0 + INTEREST_CAP + KEEPER_GOLD + waveBonus(1));
    expect(sim.buildTicksLeft).toBe(BUILD_TICKS);
  });

  it('refuses keepers without gold; each keeper costs more', () => {
    const sim = makeSim();
    sim.gold = KEEPER_COST - 1;
    expect(sim.apply({ type: 'hireKeeper' }).ok).toBe(false);
    sim.gold = 1000;
    sim.apply({ type: 'hireKeeper' });
    sim.apply({ type: 'hireKeeper' });
    expect(sim.gold).toBe(1000 - KEEPER_COST * 2 - KEEPER_COST_STEP);
  });
});

describe('waves, lives and phases', () => {
  it('leaking costs lives; bosses cost more; losing ends the night', () => {
    const sim = makeSim([one('mistling', 2), one('hollowbeast', 5)]);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.phase === 'build');
    expect(sim.lives).toBe(START_LIVES - 2);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.isOver);
    expect(sim.phase).toBe('lost');
    expect(sim.lives).toBe(0);
    expect(sim.apply({ type: 'callWave' }).ok).toBe(false);
  });

  it('auto-starts the wave when the build timer runs out', () => {
    const sim = makeSim([one('mistling')]);
    for (let i = 0; i < FIRST_BUILD_TICKS; i++) sim.step();
    expect(sim.phase).toBe('wave');
    expect(sim.wave).toBe(1);
  });

  it('wins after the last wave and pauses for a light pick after wave 3', () => {
    const waves = [one('mistling'), one('mistling'), one('mistling'), one('mistling')];
    const sim = makeSim(waves);
    sim.apply({ type: 'build', kind: 'beacon', x: 2, y: 0 });
    sim.apply({ type: 'build', kind: 'beacon', x: 6, y: 2 });
    for (let w = 0; w < 3; w++) {
      sim.apply({ type: 'callWave' });
      stepUntil(sim, () => sim.phase !== 'wave');
    }
    expect(sim.phase).toBe('pick');
    expect(sim.pickOptions).toHaveLength(3);
    // Two missing colours are offered first.
    expect(sim.pickOptions.filter((o) => o.kind === 'color')).toHaveLength(2);
    const t = sim.tick;
    sim.step();
    expect(sim.phase).toBe('pick'); // waits for the player
    expect(sim.tick).toBe(t + 1);
    expect(sim.apply({ type: 'callWave' }).ok).toBe(false);
    expect(sim.apply({ type: 'pick', index: 9 }).ok).toBe(false);
    expect(sim.apply({ type: 'pick', index: 0 }).ok).toBe(true);
    expect(sim.colors).toHaveLength(2);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.isOver);
    expect(sim.phase).toBe('won');
  });
});

describe('light, fog and mixing', () => {
  it('towers only hit enemies on lit tiles; Veilers need two lights', () => {
    const sim = makeSim([one('veiler')]);
    sim.gold = 1000;
    sim.apply({ type: 'build', kind: 'beacon', x: 4, y: 0 });
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.phase !== 'wave');
    expect(sim.lives).toBe(START_LIVES - 1); // invisible to a single light

    const sim2 = makeSim([one('veiler')]);
    sim2.gold = 1000;
    sim2.apply({ type: 'build', kind: 'beacon', x: 4, y: 0 });
    sim2.apply({ type: 'build', kind: 'lamp', x: 4, y: 2 });
    sim2.apply({ type: 'build', kind: 'beacon', x: 5, y: 2 });
    sim2.apply({ type: 'callWave' });
    stepUntil(sim2, () => sim2.phase !== 'wave');
    expect(sim2.lives).toBe(START_LIVES);
    expect(sim2.kills).toBe(1);
  });

  it('deep fog shrinks light radius', () => {
    const waves = Array.from({ length: 12 }, () => one('mistling'));
    const sim = makeSim(waves);
    sim.apply({ type: 'build', kind: 'beacon', x: 0, y: 0 });
    const t = sim.towers[0]!;
    const before = sim.lightRadius(t);
    sim.wave = 10; // preparing for wave 11
    expect(sim.lightRadius(t)).toBeLessThan(before);
    expect(sim.towerRange(t)).toBe(TOWERS.beacon.range);
  });

  it('red + blue beams on the same tile make violet, which slows', () => {
    const sim = makeSim([one('shellback')]);
    sim.gold = 1000;
    sim.colors.push(Light.Red, Light.Blue);
    sim.apply({ type: 'build', kind: 'ember', x: 4, y: 0 });
    sim.apply({ type: 'build', kind: 'prism', x: 4, y: 2 });
    sim.apply({ type: 'callWave' });
    const mixes: string[] = [];
    stepUntil(sim, () => {
      for (const e of sim.drainEvents()) if (e.type === 'mix') mixes.push(e.mix);
      return sim.phase !== 'wave';
    });
    expect(mixes).toContain('violet');
  });

  it('white light staggers bosses', () => {
    const sim = makeSim([one('hollowbeast')]);
    sim.gold = 5000;
    sim.colors.push(Light.Red, Light.Blue);
    sim.apply({ type: 'build', kind: 'beacon', x: 5, y: 0 });
    sim.apply({ type: 'build', kind: 'ember', x: 5, y: 2 });
    sim.apply({ type: 'build', kind: 'prism', x: 6, y: 0 });
    sim.apply({ type: 'callWave' });
    let staggered = false;
    stepUntil(sim, () => {
      if (sim.drainEvents().some((e) => e.type === 'stagger')) staggered = true;
      return sim.phase !== 'wave';
    });
    expect(staggered).toBe(true);
  });

  it('armour reduces damage and gold beams pierce half of it', () => {
    const shell = ENEMIES.shellback;
    expect(shell.armor).toBeGreaterThan(0);
    expect(TOWERS.beacon.armorPierce).toBe(50);
  });

  it('twinnies split into two on death', () => {
    const sim = makeSim([one('twinnie')]);
    sim.gold = 1000;
    for (let x = 0; x < 8; x += 2) sim.apply({ type: 'build', kind: 'beacon', x, y: 0 });
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.phase !== 'wave');
    expect(sim.kills).toBe(3);
  });
});

describe('map sanity for tests', () => {
  it('uses a valid lane', () => {
    expect(makeSim().map.id).toBe(LANE.id);
  });
});

describe('calling the next wave early (Aidan rules)', () => {
  const many = (n: number): WaveDef => ({ theme: 'm', groups: [{ kind: 'mistling', count: n, every: 2, delay: 0 }] });

  it('mid-wave: only once every creature has spawned and 5 or fewer are left', () => {
    const sim = makeSim([many(8), many(1)]);
    sim.apply({ type: 'callWave' });
    sim.step();
    expect(sim.apply({ type: 'callWave' })).toEqual({ ok: false, error: 'Creatures are still coming' });
    stepUntil(sim, () => sim.enemies.aliveCount === 8);
    expect(sim.apply({ type: 'callWave' }).ok).toBe(false); // 8 left
    while (sim.enemies.aliveCount > 5) {
      const s = Array.from({ length: sim.enemies.used }, (_, i) => i).find((i) => sim.enemies.alive[i] === 1)!;
      sim.enemies.hp[s] = 0;
      sim.step();
    }
    const gold = sim.gold;
    expect(sim.apply({ type: 'callWave' }).ok).toBe(true);
    expect(sim.wave).toBe(2);
    expect(sim.enemies.aliveCount).toBeGreaterThan(0); // leftovers stay
    expect(sim.gold).toBeGreaterThanOrEqual(gold + CALL_EARLY_GOLD_MAX + waveBonus(1));
    expect(sim.apply({ type: 'callWave' }).ok).toBe(false); // no wave after the last
  });

  it('a light pick interrupts a mid-wave call, then the called wave starts', () => {
    const sim = makeSim([many(1), many(1), many(1), many(1)]);
    for (let w = 0; w < 2; w++) {
      sim.apply({ type: 'callWave' });
      stepUntil(sim, () => sim.phase === 'build');
    }
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.enemies.aliveCount === 1);
    expect(sim.apply({ type: 'callWave' }).ok).toBe(true);
    expect(sim.phase).toBe('pick');
    sim.apply({ type: 'pick', index: 0 });
    expect(sim.phase).toBe('wave');
    expect(sim.wave).toBe(4);
  });

  it('after wave 10, a wave that has run 5 minutes can be skipped whatever is left', () => {
    const waves = Array.from({ length: 12 }, () => many(30));
    const sim = makeSim(waves);
    sim.wave = 10;
    sim.apply({ type: 'callWave' }); // starts wave 11
    expect(sim.wave).toBe(11);
    expect(sim.apply({ type: 'callWave' }).ok).toBe(false);
    for (let i = 0; i < 6000; i++) {
      sim.step();
      for (let s = 0; s < sim.enemies.used; s++) sim.enemies.staggerTicks[s] = 10; // hold them in place
    }
    expect(sim.enemies.aliveCount).toBeGreaterThan(5);
    expect(sim.apply({ type: 'callWave' }).ok).toBe(true);
    expect(sim.wave).toBe(12);
  });
});
