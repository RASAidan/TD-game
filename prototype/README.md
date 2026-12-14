# Lanternfall prototype (Phase 0)

Light-and-fog tower defense. Original IP; working name. Phaser 4 + TypeScript.
One 15-wave night on **Hollow Hills: Wickhall Gate** (~8 minutes at 1x).

## Play it

**No install:** double-click `play/index.html` (one self-contained file, works offline).

**Dev server (hot reload):** needs [Node.js 20+](https://nodejs.org) (LTS installer is fine).
```
cd D:\game\tower-defense\prototype
npm install
npm run dev
```
Then open the URL it prints (usually http://localhost:5173). Add `?seed=123` to replay a specific night.

| Command | What it does |
|---|---|
| `npm run dev` | Dev server with hot reload |
| `npm test` | Unit tests for the simulation (60 tests: rules, economy, wave calling, mixes, heroes, config validation, replays, 300-enemy stress) |
| `npm run lint` | ESLint (strict, type-checked). Also blocks `Math.random`, `Date.now` and Phaser imports inside `src/sim` |
| `npm run typecheck` | TypeScript strict mode |
| `npm run check` | All three of the above |
| `npm run build` | Web build to `dist/` |
| `npm run build:single` | Rebuild the one-file `play/index.html` |
| `npm run playtest` | A scripted bot plays 10 nights headless and prints how far it got (balance check) |

## How to play
- **Towers** (keys 1-4): Gold Beacon, Ember Lens (red), Frost Prism (blue), Wick Lamp. Start with Gold; pick new lights after waves 3, 6, 9, 12.
- **Light is range.** Creatures in fog can't be targeted. Waves 11-15 are deep fog: every light shrinks by 1 tile, so Lamps matter.
- **Combos:** beams paint the tiles they cross. Red+Blue = Violet (slow + burn), Red+Gold = Amber (burst on death), Blue+Gold = Green (armour break), all three = White (bonus damage, reveals Veilers, staggers bosses).
- **Veilers** are only visible on tiles lit by two lights, or in White light.
- **Hero:** pick one of the 5 starters on the start screen (Aric, Brenna, Quill, Old Mossa, Ves; stats from `config/heroes.json`). Click the hero or press H, then click a tile; right-click also sends it. It walks around rocks, auto-attacks, and melee heroes **block** creatures (they stop and hit back). Its 1.5-tile aura lifts fog and **paints its House colour**, which mixes with beams (Aric's gold + a red beam = Amber). **Q** uses its active (Sunshield, Anvil Drop, Frost Volley, Rootbind, Starmark). It levels up from nearby kills (+8% per level). If it falls it costs no lives and returns to the gate after 10+ s. The village lantern at the gate also shoots.
- **Economy** (`config/economy.json`): start 150 gold, kill gold = 2 x threat, wave bonus 30 + 4 per wave, Lantern Oil (5% interest, max 50), wick-keepers (50 gold, +10 each, +8 per wave, max 8). Sell: 100% between waves, 70% during a wave.
- **Calling waves:** in the build phase for +1 gold per second skipped (max 15). During a wave once every creature has spawned and **5 or fewer** are left (+15, the wave pays out on the spot, leftovers stay). **After wave 10**, once a wave has run **5 minutes**, you can call the next one whatever is left. All three numbers are in config.
- **Lives:** 20. Hollowbeasts (waves 5 and 10) cost 5; the Dusk Lord (Old Cragmaw, wave 15) costs 20.
- Keys: Space call wave, U upgrade, S sell, T target mode (First/Last/Strong), F speed (1x/2x/3x), P pause, Esc cancel, Shift-click to keep building.

## Architecture
```
src/sim/      Pure TypeScript game rules. No Phaser, no DOM, no floats in state, no wall clock.
  fixed.ts      Fixed-point units: 1 tile = 1024 units, hp x100, 20 ticks/s
  rng.ts        Seeded PRNG (mulberry32)
  config.ts     Loads + validates config/*.json (systems spec): heroes, economy, waves, creatures, main base
  data.ts       Prototype balance tables (towers, enemy HP/speed, waves, mixes, boons) + values from config
  hero.ts       Hero movement, blocking, combat, levels, downed/respawn, aura, actives
  map.ts        Map parsing/validation + BFS flow field
  enemies.ts    Struct-of-typed-arrays enemy pool
  actions.ts    Every player action + runtime validation for untrusted input
  sim.ts        The fixed-step simulation (spawns, movement, light, beams, mixes, hero, economy)
  replay.ts     Replay files + verifyReplay() for server-side anti-cheat
  bot.ts        Scripted player for tests and balance runs
src/view/     Phaser 4 scene (rendering, input, juice) + DOM HUD. Talks to the sim only via actions.
tests/        Vitest suites
scripts/      Headless playtest
```
**Determinism:** same seed + same action log = same state hash on any machine. The end screen re-runs your whole night from its input log and shows "Replay verified". A run with edited memory (e.g. gold) fails the check, which is how Fog Raids and ranked can be verified server-side later.

**Tuning:** spec numbers live in `config/*.json` (copied from `systems/config`; see `config/README.md`), prototype-only numbers in `src/sim/data.ts`. Change, then `npm run playtest` and `npm test`. Units match the spec: 1000 = 1 tile, 20 ticks/s.

## Known gaps (on purpose for Phase 0)
- Placeholder art from `design/assets`; no sound; fonts fall back to system fonts.
- One map; no meta progression, shop, accounts or servers.
- Heroes: no ultimates, talents, gear, meta rank, idle return to Post or herding yet. Bosses' hit damage on a blocking hero is a placeholder (not in creatures.json).
- Towers still use the prototype beam model, not `towers.json` (there the red Flare is a non-painting splash lob, which would remove red beam mixing; that needs a design call). Creature HP/armour and the threat-budget wave generator follow from that, so they wait too. Waves are hand-authored.
- Not yet built from `unique-mechanics.md` (Light Herding, Hush Tide, Hush Learns, Waking, House Oaths): the flow field and per-tile light map are ready for them.
