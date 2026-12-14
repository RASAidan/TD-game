import { describe, expect, it } from 'vitest';
import {
  ConfigError,
  HEROES,
  HERO_RULES,
  HP_SCALE,
  Light,
  STARTER_HEROES,
  START_LIVES,
  Sim,
  TILE,
  evalLinear,
  heroDamage,
  secs,
  tileCenter,
  xpForNext,
  type EnemyKind,
  type HeroId,
  type WaveDef,
} from '../src/sim/index.ts';
import { __parse } from '../src/sim/config.ts';
import heroesJson from '../config/heroes.json' with { type: 'json' };
import { LANE, stepUntil } from './helpers.ts';

/** Lane with a wide open field so heroes can stand on the path. */
const FIELD = { id: 'field', name: 'Field', rows: ['##########', 'S........E', '##########', '##~#######'] };

const wave = (kind: EnemyKind, count = 1, every = 0.5): WaveDef => ({ theme: kind, groups: [{ kind, count, every: secs(every), delay: 0 }] });
/** Order the hero to a tile and wait until it gets there (build phase, nothing spawns). */
function walk(sim: Sim, x: number, y: number): void {
  const r = sim.apply({ type: 'moveHero', x, y });
  if (!r.ok) throw new Error(r.error);
  stepUntil(sim, () => sim.hero.x === tileCenter(x) && sim.hero.y === tileCenter(y), 1000);
}
const hsim = (heroId: HeroId, waves?: WaveDef[]): Sim => new Sim(waves ? { seed: 1, map: FIELD, heroId, waves } : { seed: 1, map: FIELD, heroId });

describe('hero config', () => {
  it('loads all five starters from heroes.json', () => {
    expect(STARTER_HEROES).toHaveLength(5);
    expect(HEROES.aric).toMatchObject({ hp: 600, damage: 18, cooldown: 16, blocks: 3, melee: true, paint: Light.Gold });
    expect(HEROES.quill).toMatchObject({ range: 5000, pierce: 2, blocks: 0, melee: false });
    expect(HEROES.mossa.paint).toBe(Light.Blue | Light.Gold); // green = a mixed light
    expect(HEROES.ves.paint).toBe(Light.Red | Light.Blue); // violet
    expect(HERO_RULES.auraRadius).toBe(1500);
  });

  it('rejects broken hero configs with a clear path', () => {
    const bad = structuredClone(heroesJson) as { heroes: { hp: unknown }[] };
    bad.heroes[0]!.hp = 'lots';
    expect(() => __parse.parseHeroes(bad)).toThrow(ConfigError);
    expect(() => __parse.parseHeroes(bad)).toThrow(/heroes\.heroes\[0\]\.hp/);
  });
});

describe('hero movement', () => {
  it('starts next to the gate, walks to ordered tiles and avoids rocks', () => {
    const sim = hsim('aric');
    expect(sim.hero.x).toBe(tileCenter(9));
    expect(sim.apply({ type: 'moveHero', x: 2, y: 3 }).ok).toBe(false); // rock
    expect(sim.apply({ type: 'moveHero', x: 99, y: 0 }).ok).toBe(false);
    expect(sim.apply({ type: 'moveHero', x: 2, y: 2 }).ok).toBe(true);
    sim.step();
    expect(sim.hero.x).toBeLessThan(tileCenter(9));
    stepUntil(sim, () => sim.hero.x === tileCenter(2) && sim.hero.y === tileCenter(2), 2000);
  });

  it('carries light: the fog lifts around the hero', () => {
    const sim = hsim('aric');
    sim.step();
    expect(sim.isLit(1 * 10 + 9)).toBe(true);
    expect(sim.isLit(1 * 10 + 0)).toBe(false);
  });
});

describe('hero combat', () => {
  it('kills creatures with no towers at all', () => {
    const sim = hsim('brenna', [wave('mistling', 2, 3)]);
    walk(sim, 5, 1);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.phase !== 'wave');
    expect(sim.kills).toBe(2);
    expect(sim.lives).toBe(START_LIVES);
  });

  it('melee heroes block creatures, which hit back; a downed hero costs no lives and respawns', () => {
    const sim = hsim('aric', [wave('hollowbeast', 1), wave('hollowbeast', 1)]);
    walk(sim, 3, 1);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.hero.blocking.length > 0, 2000);
    const bx = sim.enemies.x[sim.hero.blocking[0]!];
    sim.step();
    expect(sim.enemies.x[sim.hero.blocking[0]!]).toBe(bx); // held in place
    const hp0 = sim.hero.hp;
    stepUntil(sim, () => sim.hero.hp < hp0, 100);
    const livesBefore = sim.lives;
    sim.hero.hp = 1;
    stepUntil(sim, () => sim.hero.downedTicks > 0, 100);
    expect(sim.lives).toBe(livesBefore);
    expect(sim.hero.downedTicks).toBe(evalLinear(HERO_RULES.respawn, 1));
    expect(sim.apply({ type: 'moveHero', x: 1, y: 1 }).ok).toBe(false);
    stepUntil(sim, () => sim.hero.downedTicks === 0, 1000);
    expect(sim.hero.hp).toBe(sim.hero.maxHp);
    expect(sim.hero.x).toBe(tileCenter(sim.hero.home % 10));
  });

  it('levels up from nearby kills (+8% damage per level)', () => {
    const sim = hsim('brenna', [wave('mistling', 12, 2)]);
    walk(sim, 6, 1);
    sim.gold = 1000;
    sim.apply({ type: 'build', kind: 'beacon', x: 4, y: 0 });
    const d1 = heroDamage(sim.hero);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.phase !== 'wave');
    expect(xpForNext(1)).toBe(6);
    expect(sim.hero.level).toBeGreaterThanOrEqual(2);
    expect(heroDamage(sim.hero)).toBeGreaterThan(d1);
  });

  it("the aura paints the House colour: Aric's gold under a red beam makes Amber", () => {
    const sim = hsim('aric', [wave('shellback', 1)]);
    sim.gold = 1000;
    sim.colors.push(Light.Red);
    sim.apply({ type: 'build', kind: 'ember', x: 4, y: 0 });
    sim.apply({ type: 'moveHero', x: 4, y: 2 });
    sim.apply({ type: 'callWave' });
    const mixes = new Set<string>();
    stepUntil(sim, () => {
      for (const e of sim.drainEvents()) if (e.type === 'mix') mixes.add(e.mix);
      return sim.phase !== 'wave';
    });
    expect(mixes.has('amber')).toBe(true);
  });
});

describe('hero actives', () => {
  const ready = (id: HeroId, kind: EnemyKind = 'shellback', count = 3): Sim => {
    const sim = hsim(id, [wave(kind, count, 0.3)]);
    walk(sim, 5, 2);
    sim.apply({ type: 'callWave' });
    stepUntil(sim, () => sim.enemies.aliveCount === count && sim.enemies.x[0]! >= tileCenter(4), 2000);
    return sim;
  };

  it('Aric Sunshield blinds creatures within 2 tiles, then goes on cooldown', () => {
    const sim = ready('aric');
    expect(sim.apply({ type: 'heroAbility', x: 5, y: 2 }).ok).toBe(true);
    expect(sim.enemies.staggerTicks[0]).toBeGreaterThan(0);
    const r = sim.apply({ type: 'heroAbility', x: 5, y: 2 });
    expect(r.ok).toBe(false);
    expect(sim.hero.activeCd).toBe(HEROES.aric.active.cooldownTicks);
  });

  it('Brenna Anvil Drop leaps up to 4 tiles and hits for 120', () => {
    const sim = ready('brenna');
    expect(sim.apply({ type: 'heroAbility', x: 9, y: 0 }).ok).toBe(false); // too far
    const tx = Math.floor(sim.enemies.x[0]! / TILE);
    const hp = sim.enemies.hp[0]!;
    expect(sim.apply({ type: 'heroAbility', x: tx, y: 1 }).ok).toBe(true);
    expect(sim.hero.x).toBe(tileCenter(tx));
    expect(hp - sim.enemies.hp[0]!).toBeGreaterThanOrEqual(100 * HP_SCALE);
  });

  it('Quill Frost Volley slows creatures in the aimed cone', () => {
    const sim = ready('quill', 'mistling');
    expect(sim.apply({ type: 'heroAbility', x: 2, y: 1 }).ok).toBe(true);
    expect(sim.enemies.slowPct[0]).toBe(40);
  });

  it('Mossa Rootbind roots creatures around the aimed tile', () => {
    const sim = ready('mossa');
    const tx = Math.floor(sim.enemies.x[0]! / TILE);
    expect(sim.apply({ type: 'heroAbility', x: tx, y: 1 }).ok).toBe(true);
    expect(sim.enemies.staggerTicks[0]).toBe(50);
  });

  it('Ves Starmark marks the strongest creatures (+25% damage taken)', () => {
    const sim = ready('ves');
    sim.step(); // let fog visibility settle
    expect(sim.apply({ type: 'heroAbility', x: 5, y: 2 }).ok).toBe(true);
    expect(sim.enemies.markPct[0]).toBe(25);
  });
});

describe('hero replays', () => {
  it('hero moves and abilities replay exactly', () => {
    const a = new Sim({ seed: 9, map: LANE, heroId: 'quill' });
    a.apply({ type: 'callWave' });
    for (let i = 0; i < 600; i++) {
      if (i % 37 === 0) a.apply({ type: 'moveHero', x: i % 10, y: i % 2 === 0 ? 0 : 2 });
      if (i % 90 === 45) a.apply({ type: 'heroAbility', x: 2, y: 1 });
      a.step();
    }
    const b = Sim.replay({ seed: 9, map: LANE, heroId: 'quill' }, a.log, a.tick);
    expect(b.hash()).toBe(a.hash());
  });
});
