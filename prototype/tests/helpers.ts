import { Sim, type MapDef, type WaveDef } from '../src/sim/index.ts';

/** A tiny straight lane: spawn on the left, exit on the right, ground above and below. */
export const LANE: MapDef = {
  id: 'test-lane',
  name: 'Test lane',
  rows: ['##########', 'S........E', '##########'],
};

export function makeSim(waves?: readonly WaveDef[], seed = 7, map: MapDef = LANE): Sim {
  return new Sim(waves ? { seed, map, waves } : { seed, map });
}

/** Step until a predicate holds, or fail after `max` ticks. */
export function stepUntil(sim: Sim, pred: () => boolean, max = 20_000): void {
  for (let i = 0; i < max; i++) {
    if (pred()) return;
    sim.step();
  }
  throw new Error(`stepUntil: condition not met in ${max} ticks (tick ${sim.tick}, phase ${sim.phase})`);
}
