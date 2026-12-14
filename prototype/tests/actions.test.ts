import { describe, expect, it } from 'vitest';
import { parseAction, parseLog } from '../src/sim/index.ts';

describe('parseAction', () => {
  it('accepts valid actions', () => {
    expect(parseAction({ type: 'build', kind: 'beacon', x: 1, y: 2 })).toEqual({ type: 'build', kind: 'beacon', x: 1, y: 2 });
    expect(parseAction({ type: 'callWave' })).toEqual({ type: 'callWave' });
    expect(parseAction({ type: 'setTargeting', towerId: 3, mode: 'strong' })).toMatchObject({ mode: 'strong' });
  });

  it.each([
    null,
    'build',
    { type: 'explode' },
    { type: 'build', kind: 'laser', x: 1, y: 1 },
    { type: 'build', kind: 'beacon', x: 1.5, y: 1 },
    { type: 'sell', towerId: '3' },
    { type: 'setTargeting', towerId: 1, mode: 'random' },
    { type: 'pick' },
  ])('rejects %j', (raw) => {
    expect(() => parseAction(raw)).toThrow(TypeError);
  });

  it('rejects logs that go back in time', () => {
    expect(() => parseLog([{ tick: 5, action: { type: 'callWave' } }, { tick: 4, action: { type: 'callWave' } }])).toThrow(/backwards/);
  });
});
