# Config

Copies of `D:\game\tower-defense\systems\config\*.json` (the systems spec). The prototype loads
these at build time and validates them in `src/sim/config.ts`; a bad value fails fast with the
file and field named. To retune, edit here (and in `systems\config` so the spec stays the source
of truth), then run `npm run check` and `npm run playtest`.

Used now:
- `heroes.json`: the 5 starter heroes' stats, actives, in-run levels, downed/respawn, regen, light aura.
- `economy.json` (`run`): start gold, lives, kill gold per threat, wave bonus, Lantern Oil, keepers,
  sell refunds, early call (incl. `maxEnemiesLeft`).
- `waves.json` (`formats.standard`): build timers, light-pick waves, boss waves.
- `creatures.json`: leak cost, threat (kill gold + hero XP), how hard creatures hit a blocking hero.
- `towers.json` (`mainBase` only): the village lantern's shot.

Not used yet (see the prototype README for why): the 6 tower stats in `towers.json`, creature HP/armour
and the threat-budget wave generator, Glow, Glory, meta progression, store, modes, matchmaking.
