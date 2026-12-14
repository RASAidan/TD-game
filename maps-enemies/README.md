# Maps and enemies pass (draft 1, 14 Dec 2026)
Aidan's playtest note: right direction, but maps and enemies need much more design and uniqueness. This folder is that pass.

| File | What |
|---|---|
| `maps.md` | Region rules, 7 signature maps, all 35 map names, visual identity |
| `enemies.md` | Roster (12 core reworked, 14 regional), elites, affixes, Hollowbeasts, Dusk Lords, visual briefs |
| `mockups.html` | Open in a browser: maps drawn from the config, silhouette ink test, roster, bosses |
| `config/maps.json` | 7 grids (legend extends `S . # ~ E`), moving lanes, shrines, waves themes |
| `config/terrain.json` | Rules for every terrain letter, in ticks (20/s) |
| `config/regions.json` | Palettes, identity, 5 maps per region |
| `config/creatures-v3.json` | Patch over `systems/config/creatures.json` v2 |
| `tools/` | Generators: `python tools/genmaps.py config/maps.json` re-checks that every gate reaches the village with all moving lanes closed |

## Hand-off
**Systems thread:** merge `creatures-v3.json` into `systems/config/creatures.json` (renames: mothswarm>sootflock, gnawler>grubjaw, slipshade>seepling, spitter>glumspout, hushmender>lullmother, bulwark>lidback), add the 8 affixes to `waves.json swarmRng.affixes.pool`, add the Crowned rule, add regional creatures to the wheel per region, and add `terrain.json` + `maps.json` as config. Balance numbers are first guesses.

**Roblox thread:** after the v2 port, (1) extend `Map.luau` to read the new letters (unknown = rock works today), (2) load `hollow-hills-3` Standing Stones as map 2 with shrines (hero stands 2 s), (3) use the creature `shape` lines for part-built silhouettes and the `rule`/`counters` text for creature tooltips and the next-wave card, (4) moving lanes = dashed outline in the preview.
