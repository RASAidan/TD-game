# Lanternfall: physics and core mechanics research (Dec 2026)
Companion to `product-plan.md`, `pacing.md`, `community-retention.md`. Covers how things move, hit, mix and render, and what engine to build in. Items marked *(community knowledge)* are well-known dev practice I didn't pin to one source.

## TL;DR recommendation
- **Not a physics engine.** TD "physics" is a fixed-step simulation on a grid: flow-field pathing, math-based hits, no rigid bodies. Cheaper, deterministic and easy to replay.
- **Fixed lanes for MVP, light mazing later.** Enemies follow a flow field so we can switch to mazing (blocking tiles) without rewriting.
- **Beams are hitscan; only splash towers fire visible projectiles** (and even those resolve hits with math, not collision).
- **Beam mixing = overlap zones on the grid**, not ray-vs-ray intersection.
- **Deterministic sim + input log** = free replays, server-checkable Fog Raids and ranked anti-cheat.
- **Engine: TypeScript + Phaser 4 (WebGL) for web/mobile; a separate Luau port for Roblox later.** Keep the sim in plain TS with no engine imports so it ports cleanly.

## 1. Enemy movement and pathing
| Option | Pros | Cons | Verdict |
|---|---|---|---|
| Fixed lane (waypoints) | Simplest, readable, mobile-friendly | Placement only about coverage | MVP default |
| Mazing (towers block tiles) | Deep skill; WC3 classics (Wintermaul) loved it | Must stop full blocking; harder on phones; slower runs | Later mode ("Labyrinth nights") |
| Flow field | One pass gives every tile its direction to the exit; works for 1 or 1,000 enemies; handles both modes | Small memory per map | **Use this under both** |

- **How it works:** run one breadth-first search (Dijkstra if tiles have cost) from the exit; each tile stores distance and next step. Enemies just read their tile. Recompute only when a tower is placed or sold. Red Blob Games built a tower defense demo of exactly this. [Red Blob: flow field for TD](https://www.redblobgames.com/pathfinding/tower-defense/), [2024 follow-up](https://www.redblobgames.com/blog/2024-04-27-flow-field-pathfinding/)
- **Large crowds:** Supreme Commander 2's flow-field work (Elijah Emerson, *Game AI Pro*) and the "continuum crowds" research show flow fields scale to big swarms. [Game AI Pro chapter](https://www.taylorfrancis.com/books/9780429055096/chapters/10.1201/9780429055096-8), [howtorts: continuum crowds](https://howtorts.github.io/2014/01/09/continuum-crowds.html)
- **Mazing rule:** before placing a tower, test the flow field; refuse if any spawn can't reach the exit *(standard WC3 practice)*.
- **Distance-to-exit is free** from the flow field, which gives us "First/Last" targeting for nothing.
- **Fog twist:** the Hush can add *cost* to unlit tiles so some creatures prefer dark routes (a "stalker" enemy). Light becomes a pathing tool, which is our hook.
- **Separation:** light steering (push apart within a small radius) so crowds don't stack into one sprite. Skip full physics collision.

## 2. Targeting and projectiles
| Model | Use for | Notes |
|---|---|---|
| **Hitscan** (instant) | Beacon, Prism, Spark Coil beams | Our signature. Damage per tick while target in range. Perfectly deterministic |
| **Ballistic / lobbed** | Flare (splash) | Pre-compute landing spot and travel time; apply splash on arrival. No mid-air collision |
| **Homing** | Rare/legendary only | Guarantees hits; feels good but less skill |
| **Chain** | Spark Coil | Jump to nearest N enemies within radius |

- **Targeting modes** players expect from the genre leader: First, Last, Close, Strong. Add our own **"Brightest"** (target the creature most lit / least fogged). [Bloons wiki: targeting](https://www.bloonswiki.com/Targeting_option)
- **Projectiles "miss" only by design** (e.g. lobbed shell hits where the enemy *was*). Players find unfair misses frustrating *(community knowledge)*; keep misses rare and visible.

## 3. Beam mixing (the core mechanic)
**Don't intersect rays.** Instead, each beam tower "paints" its colour onto the grid tiles its beam covers this tick. An enemy standing on a tile with more than one colour gets the combo effect.

| Mix | Effect (draft) |
|---|---|
| Red + Blue = **Violet** | Slow + damage over time |
| Red + Yellow = **Amber** | Burn that spreads on death |
| Blue + Yellow = **Verdant** | Weakens armor |
| All three = **White** | Reveals hidden, bonus damage, boss stagger |

- **Why grid painting:** O(tiles) per tick, deterministic, easy to show (tinted tiles), and players can *plan* combos by placement.
- **Combo stacking rule:** a tile holds a 3-bit colour mask; strongest combo wins. No 5-way chaos.
- **Readability:** draw overlap tiles with a soft additive glow so players see where combos live before a wave.
- **Fog reveal is the same system:** any lit tile clears fog; light radius = range. One light map drives targeting, rendering and mixing.

## 4. Collision at scale
- **Spatial hash / bucket grid:** put enemies in grid buckets each tick; towers only check buckets in range. Turns O(towers x enemies) into close to O(n). [Godot TD: enemies as arrays, targeting buckets](https://forum.godotengine.org/t/tower-defense-in-gdscript-enemies-as-arrays-targeting-buckets-and-waves-built-from-a-budget/146397)
- **Data-oriented enemies:** store enemies as typed arrays (x, y, hp, speed, flags), not objects. Faster on phones and simpler to serialise for replays.
- **Budget:** 300 enemies + 40 towers at 60 fps on a mid phone is reasonable with this setup *(community knowledge; verify in prototype)*.

## 5. Determinism, replays and anti-cheat
- **Fixed timestep** (e.g. 20 sim ticks/sec, rendered at 60 fps with interpolation).
- **Seeded RNG** (one PRNG, seeded per run) for upgrade picks, crits and spawns.
- **Integer or fixed-point math** in the sim. Floating point can differ across browsers and CPUs; GDC 2024's cross-platform determinism talk covers the traps. [GDC 2024 slides](https://media.gdcvault.com/gdc2024/Slides/GDC+slide+presentations/Pollard_Bradley_CrossPlatformDeterminism+2024-03-26+09.34.19.pdf)
- **Input log = replay:** save seed + list of (tick, action). Replays are a few KB. [Lockstep overview](https://en.wikipedia.org/wiki/Lockstep_protocol), [Deterministic lockstep paper](https://hdms.bsz-bw.de/files/7106/Deterministic_Lockstep_in_Networked_Games.pdf)
- **Anti-cheat for Fog Raids and ranked:** the client sends the input log; the server re-runs the same TS sim headless (Node) and accepts the result only if it matches. No need to trust client scores. [Server-authoritative logic (AccelByte)](https://accelbyte.io/blog/server-authoritative-logic-to-prevent-cheating)
- **Async raids** are a perfect fit: the attacker plays against a snapshot of the defender's layout, the server verifies the log afterwards. No live netcode needed.
- **Co-op later:** same sim, lockstep inputs over WebSocket.

## 6. Light and fog rendering
- **Fog = low-res texture** (1 pixel per tile) scaled up with smoothing, then a shader adds soft edges and drifting noise. Cheap on mobile. [Godot fog-of-war shader example](https://godotshaders.com/?p=12123)
- **Walls that block light** (later maps): use the Red Blob visibility polygon algorithm. [Red Blob: 2D visibility](https://www.redblobgames.com/articles/visibility/), [Sight & Light](https://ncase.me/sight-and-light/)
- **Beams:** additive-blend quads with a scrolling texture. Bloom only on high settings.

## 7. Performance on web and mobile
- Object pools for projectiles, particles, damage numbers.
- Sprite atlases, one draw batch per layer. Cap particles on low-end devices.
- Pause sim on tab hidden; cap to 30 fps in battery-saver.
- Target under 10 MB first load for web portals *(community knowledge for CrazyGames/Poki-style portals)*.

## 8. Game feel ("juice")
Research and talks agree juice raises perceived quality and enjoyment, but too much hurts readability. [Hicks et al., arXiv: juiciness study](https://arxiv.org/abs/2011.09201v1), [Game feel (Wikipedia)](https://en.wikipedia.org/wiki/Game_feel)
- **Tower placed:** squash-and-stretch pop, light blooms outward, fog peels back.
- **Hit:** white flash on enemy, tiny knockback, rising damage number (toggle).
- **Combo triggered:** colour burst + distinct chime per mix; first-time combo gets a 0.2 s slow-mo.
- **Boss kill:** brief hit-stop, small screen shake, coins burst toward the HUD.
- **Sound pitch rises** with consecutive kills.
- **Rule:** shake and hit-stop only for big moments; at 4x speed, reduce effects automatically.

## 9. Engine choice
| Engine | Fit | Notes |
|---|---|---|
| **Phaser 4 (TypeScript)** | **Recommended** | Full game framework (scenes, input, audio, tweens, WebGL), tiny build, huge web/portal community, easy Capacitor wrap for Android/iOS |
| PixiJS | Good renderer | Faster raw rendering but we'd build the rest ourselves |
| Godot 4 (web export) | Good editor | Larger web download and slower start; weaker on portals |
| Unity | Overkill | Heavy WebGL builds for small web games |
[Phaser vs PixiJS 2026](https://appscale.blog/en/blog/phaser-vs-pixijs-2d-web-game-framework-comparison-2026), [Web engines compared 2026](https://app.cinevva.com/guides/web-game-engines-comparison)

**Architecture:** `sim/` (pure TS: grid, flow field, towers, enemies, RNG, no Phaser) + `view/` (Phaser rendering and input) + `server/` (Node re-runs `sim/` to verify raids). Mobile via Capacitor.

**Roblox later:** rewrite `sim/` in Luau as a server-side module (Roblox is server-authoritative, so raids/ranked verify naturally). Keep the same data tables (tower stats, waves, combos) in JSON so both versions share balance.

## 10. Prototype checklist (Phase 0)
1. Grid + flow field + 3 enemies walking a lane.
2. 3 beam towers with hitscan and grid painting; 1 combo.
3. Fog texture with light reveal.
4. Seeded RNG + input log; replay a run and confirm the same result.
5. Stress test: 300 enemies on a mid phone.
