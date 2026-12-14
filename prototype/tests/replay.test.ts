import { describe, expect, it } from 'vitest';
import { playNight } from '../src/sim/bot.ts';
import { HOLLOW_HILLS_1, Sim, makeReplay, parseReplay, verifyReplay } from '../src/sim/index.ts';

describe('determinism and replays', () => {
  const played = playNight(new Sim({ seed: 2024, map: HOLLOW_HILLS_1 }));

  it('the scripted bot finishes a full night', () => {
    expect(played.isOver).toBe(true);
    expect(played.wave).toBeGreaterThanOrEqual(10);
    expect(played.log.length).toBeGreaterThan(20);
  });

  it('replaying the same seed and inputs gives the identical result', () => {
    const again = Sim.replay({ seed: played.seed, map: HOLLOW_HILLS_1 }, played.log, played.tick);
    expect(again.hash()).toBe(played.hash());
    expect(again.summary()).toEqual(played.summary());
  });

  it('two live runs stay in lockstep tick by tick', () => {
    const a = new Sim({ seed: 5, map: HOLLOW_HILLS_1 });
    const b = new Sim({ seed: 5, map: HOLLOW_HILLS_1 });
    for (const s of [a, b]) {
      s.apply({ type: 'build', kind: 'beacon', x: 6, y: 2 });
      s.apply({ type: 'callWave' });
    }
    for (let i = 0; i < 2000; i++) {
      a.step();
      b.step();
      if (i % 100 === 0) expect(a.hash()).toBe(b.hash());
    }
  });

  it('replay files survive JSON and verify; tampering is caught', () => {
    const file = parseReplay(JSON.parse(JSON.stringify(makeReplay(played))));
    expect(verifyReplay(file).ok).toBe(true);

    const faked = { ...file, result: { ...file.result, hash: 'deadbeef' } };
    expect(verifyReplay(faked).ok).toBe(false);

    // Dropping an action changes the outcome (or makes the log impossible).
    const edited = { ...file, log: file.log.filter((_, i) => i !== 3) };
    expect(verifyReplay(edited).ok).toBe(false);
  });

  it('a different seed gives different light picks', () => {
    const seen = new Set<string>();
    for (let seed = 1; seed <= 12; seed++) {
      const s = playNight(new Sim({ seed, map: HOLLOW_HILLS_1 }), {}, 20 * 60 * 3);
      seen.add(JSON.stringify(s.boons) + JSON.stringify(s.colors));
    }
    expect(seen.size).toBeGreaterThan(1);
  });

  it('catches cheating: gold edited mid-run makes the log impossible to replay', () => {
    const sim = new Sim({ seed: 11, map: HOLLOW_HILLS_1 });
    sim.gold = 10_000; // a memory edit, not a logged action
    for (let i = 0; i < 8; i++) sim.apply({ type: 'build', kind: 'beacon', x: i, y: 0 });
    sim.step();
    const v = verifyReplay(makeReplay(sim));
    expect(v.ok).toBe(false);
    expect(v.error).toMatch(/Need .* gold/);
  });

  it('rejects malformed replay files', () => {
    expect(() => parseReplay({ version: 99 })).toThrow(/version/);
    const base = { version: 2, seed: 1, mapId: 'nowhere', heroId: 'aric', log: [], result: { ticks: 1 } };
    expect(() => parseReplay(base)).not.toThrow();
    expect(() => parseReplay({ ...base, heroId: 'gandalf' })).toThrow(/heroId/);
    expect(() => verifyReplay(parseReplay(base))).toThrow(/Unknown map/);
  });
});
