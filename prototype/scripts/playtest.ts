// Headless balance check: the scripted bot plays several seeds and reports how far it gets.
// Run with: npm run playtest
import { playNight } from '../src/sim/bot.ts';
import { HOLLOW_HILLS_1, Sim, TICK_RATE } from '../src/sim/index.ts';

const seeds = [1, 2, 3, 42, 1234];
for (const keepers of [0, 3]) {
  for (const seed of seeds) {
    const sim = playNight(new Sim({ seed, map: HOLLOW_HILLS_1 }), { keepers });
    const mins = (sim.tick / TICK_RATE / 60).toFixed(1);
    console.log(
      `keepers=${keepers} seed=${seed}: ${sim.phase} at wave ${sim.wave}/${sim.totalWaves}, lives ${sim.lives}, ` +
        `gold ${sim.gold}, towers ${sim.towers.length}, kills ${sim.kills}, ${mins} min, colours ${sim.colors.join(',')}, boons ${sim.boons.join(',')}`,
    );
  }
}
