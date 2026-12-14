# Lanternfall maps: making each region play differently (draft 1, 14 Dec 2026)
Config: `config/maps.json` (7 signature grids, checked so every spawn can reach the gate even with every moving lane closed), `config/terrain.json` (feature rules in ticks), `config/regions.json` (palettes + all 35 map names). Mockups: `mockups.html`.

## 1. The problem we're fixing
The MVP map is a 1-tile lane on flat grass: every TD has that. The fix is one rule: **every region changes what light does on the map**, so a player who learned region 1 has to think again in region 2. The map is the puzzle, the creatures test it, the Dusk Lord breaks it.

| Cliché | Our answer |
|---|---|
| Single fixed lane, build on both sides | Forks, loops, switchbacks over chasms, inward spirals, lanes that open and close |
| Terrain is decoration | Every terrain tile has a light rule (shine, bend, split, ignite, ring, melt, repair) |
| Map changes = random | Every change is on a schedule or player-triggered, **shown a wave ahead** (same rule as swarms) |
| Bigger maps = harder | Harder = a new rule, not more tiles. Grids stay 24-26 x 13-15 for phones |

## 2. Grid format (backward compatible)
Same letters as the prototype and Roblox `Map.luau` (`S . # ~ E`), plus new letters. An old parser that treats unknown letters as rock still loads every new map.

`w` water (shines when a beam crosses), `=` boardwalk, `m` mirror (90° bend, hero can turn it), `x` crystal (splits beam), `c` chasm (beams and flyers cross, ground and hero can't), `f` fog well, `h` shrine (hero-activated), `t` emberwood tree, `b` bell, `i` ice path, `l` ruined lamp, `g` moving-lane tile, `L` landmark, `a` ash clearing.

Multiple `S` = multiple gates (the swarm roll's pincer shape now has maps to use it).

## 3. The seven regions
| # | Region | Light rule it adds | Feels like | Signature map |
|---|---|---|---|---|
| 1 | Hollow Hills | **Shrines**: the hero lights standing stones to herd | Learning to steer | Standing Stones |
| 2 | Glasswater Marsh | **Water shines + lift-boardwalks** you raise/lower | Choosing the route | Reedmother's Mere |
| 3 | Cinderpine Woods | **Ignite trees** (light now, ash and smoke later) | Spending the map | The Kindling Grove |
| 4 | Frostbell Peaks | **Ice speeds, bells slow, red melts**; chasm switchbacks | Timing and angles | Bellwalk Pass |
| 5 | Sunken Aurelan | **Tide lanes + repairable lamps + gilded mirrors** | Investing in the map | The Drowned Causeway |
| 6 | Starfall Crater | **Crystals split beams**, village in the middle | Geometry | The Splintered Bowl |
| 7 | The Hushlands | **Lanes drift every wave** (seeded, shown ahead) | Adapting | The Drift (endless) |

## 4. Signature maps
**Standing Stones (R1).** Two equal routes round Barrow Hill. The hero stands on a standing stone for 2 s: it lights (r2, level 2) and creatures prefer the other route. Two lit stones = *Old Song*, towers +10%. Teaches herding with the hero, before towers. Landmark: grassy barrow with three sun-whale stones.

**Reedmother's Mere (R2, Dusk Lord).** A shore route always open; two lift-boardwalks across the mere. Each build phase the hero raises or lowers one for free. Beams over water make it shine, which surfaces Glimmerkoi. Reed-mirrors bend beams across the lake. Fog wells in the water. Landmark: a drowned stilt-village; Nerissa's reed throne rises from it.

**The Kindling Grove (R3).** A 2-wide switchback lined with emberwood trees, two spawns. Red/amber ignites a tree: a free light for 2 waves, then **ash** (a new, better build spot). Burning trees smoke (beams through smoke -30%). Do you burn early for light, or save trees for the late waves? Landmark: the Old Charcoal Kiln.

**Bellwalk Pass (R4).** Three ice switchbacks separated by chasms: towers on a ledge hit two lanes, creatures walk the long way. Bells ring when a beam or the hero hits them (40% slow). Red melts ice to slush. The **Avalanche Chute** opens waves 8-11 as a shortcut (cracks warn a wave ahead). Landmark: the Grandsire Bell in the gate arch.

**The Drowned Causeway (R5).** Two long high roads, two short low causeways. Tide floods the causeways on even waves. Six ruined lamps on the central island can be repaired (40 gold each) into fixed gold lights that herd and farm Glow. Landmark: Castor's toppled statue, lantern hand raised.

**The Splintered Bowl (R6).** The village sits in the crater's middle; four rim gates spiral in and cross a ring of fissures by two stone necks. Crystals split beams. Every 5th wave a falling star lands on a marked tile and becomes a new crystal (a tower there is returned at full value). Landmark: the Starfall Observatory.

**The Drift (R7, endless).** Rock islands in the fog sea. The straight Drift Lane is always there; two loop lanes open or close each wave from the seed, shown a wave ahead. Every 3rd wave Morrow breathes (+2 fog tide). Landmark: Morrow's eye far below.

## 5. All 35 maps
Each region: map 1 teaches the rule, 2-3 twist it, map 3 or 4 is the Hollowbeast's den, map 5 is the Dusk Lord. Full list with one-line twists in `config/regions.json`.

## 6. Visual identity rules
- **One region, one ground colour family, one accent.** Palettes in `regions.json`, picked from `design/design-tokens.json`.
- **Landmark per map**, 3-6x the size of a tower (the AoM scale trick from `design/mythic-layer.md`). It blocks beams, so it is part of the puzzle too.
- **Interactive terrain glows on hover/tap** and shows its rule in one line (for the Roblox tooltip work).
- **The fog's colour changes per region** (smoky violet in Cinderpine, teal in Glasswater) but its density read (0-3) stays identical everywhere.
- **Moving lanes always show their next state** in the wave preview card: a dotted outline = opens next wave, a red X = closes.

## 7. Current defaults (tunable, open for Aidan to change)
1. **The hero controls boardwalks and mirrors** (raise/lower, rotate) in the build phase, free. Alternative: towers control them.
2. **Village in the middle only on Starfall Crater maps**; every other region keeps the usual edge-to-edge read.
