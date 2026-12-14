# Lanternfall: what makes it unique (Dec 2026)
Companion to `pacing.md`, `physics-mechanics.md`, `world-and-story.md` and `design/`. Draft for Aidan to approve. All numbers are starting values for the prototype to tune.

## TL;DR
Most TD games treat light, range and fog as decoration. In Lanternfall, **light is the map, the wall, the economy and the weapon at once**. The top 5 picks:
1. **Light Herding**: creatures avoid light, so you steer them with beams instead of walls.
2. **The Hush Tide**: fog is a living resource you burn for gold; unlit tiles thicken and protect creatures.
3. **The Hush Learns**: creatures grow resistant to the color you use most, so you must keep changing your mix.
4. **Waking**: white light doesn't kill a weakened creature, it wakes it, and it fights for you for a few seconds.
5. **House Oaths**: each House breaks one core rule of the game for the run.

## 1. Clichés we avoid (what everyone already does)
| Cliché | Who does it | Our answer |
|---|---|---|
| Towers are independent range circles | Almost all TD | Beams paint tiles and combine (already planned) + light changes pathing (#1) |
| Enemies differ only by stats (fast, armored, flying) | All | Creatures react to light and color (#1, #3) |
| Fixed armor wheel shown as numbers | WC3 maps, Kingdom Rush | Resistance follows *your* play (#3) |
| Gold only from kills, plus interest | Classic and WC3 maps | Gold also from burning fog (#2) |
| Roguelike "+10% damage" cards | Top mobile roguelike TD | Picks are colors and Oaths that change rules |
| Gacha units with rarity tiers | Roblox TD | Fixed collection; Houses give rules, not just stats (#5) |
| Factions = small stat bonus | Many | House Oaths break a rule (#5) |
| Boss = big HP sponge | Most | Bosses eat light and drag fog (spec 2.4) |
| Mirrors and laser grids | Small indie and jam games (e.g. Lumen Siege on itch.io) | Not our headline; mirrors only as a map feature (Glasswater) and one House Oath |
| Kill everything to win | All | Some creatures can be woken and turned (#4) |

**Novelty check:** mirror/laser TD already exists in small indie games ([Lumen Siege](https://keirris.itch.io/lumensiege) bends light with mirrors, prisms and lenses). A quick search also turned up small light-vs-darkness TD games I didn't check in depth ([Lightline](https://billwaa.itch.io/lightline), [Darkest Defense](https://bitmancer-games.itch.io/darkest-defense), Glowkeep on CrazyGames, our planned launch portal). I found none that combine color mixing, fog as an economy, light-based pathing and adaptive color resistance. The combination is the moat, not any single piece.

## 2. Ideas ranked
Score = 2 x Fun + Novel + Cheap (each 1–5, cheap = easy to build in the planned grid sim).

| # | Idea | Fun | Novel | Cheap | Score | Pick |
|---|---|---|---|---|---|---|
| A | **Light Herding** (light adds path cost) | 5 | 5 | 4 | 19 | ✅ |
| B | **The Hush Tide** (fog density = resource and shield) | 5 | 4 | 4 | 18 | ✅ |
| C | **The Hush Learns** (adaptive color resistance) | 4 | 5 | 5 | 18 | ✅ |
| D | **Waking** (white light converts weak creatures) | 5 | 4 | 3 | 17 | ✅ |
| E | **House Oaths** (per-run rule breaks) | 4 | 4 | 3 | 15 | ✅ |
| F | Leaks dim the village (lives shown as village light) | 4 | 3 | 4 | 15 | Folded into B |
| G | Moon color per night (tints all beams) | 3 | 3 | 5 | 14 | Daily challenge modifier |
| H | Murkwings snuff towers (shrink light radius) | 3 | 3 | 4 | 13 | Folded into B as creature trait |
| I | Mirrors that bounce beams | 4 | 2 | 3 | 13 | Map feature + Vantry Oath only |
| J | Towers cast shadows creatures hide in | 3 | 4 | 2 | 12 | Later |
| K | Dawn sweep: last wave fought as sunrise crosses the map | 3 | 3 | 3 | 12 | Boss finale flavor |

## 3. Rule specs (prototype-ready)
Grid sim at 20 ticks/s (see `physics-mechanics.md`). Each tile already has a 3-bit color mask. Add two bytes per tile: **light level** (0–3) and **fog density** (0–3).

**Color model (fixes a naming gap):** primaries are **Gold, Red, Blue** (the planned mixing table used "yellow" for gold). Mixes: Red+Gold = Amber, Red+Blue = **Violet**, Blue+Gold = **Green**, all three = White. So **Elsmere (violet) and Thornwood (green) are the two "mixed light" Houses**, which gives the lore a reason why they were founded later and why they care about mixing.

### 3.1 Light Herding (A)
- **Rule:** the flow field adds a cost to lit tiles. Cost per tile = 1 + `lightLevel x fear`, where `fear` is per creature type.
- **Fear values:** Mistling 1, Skitter 2, Shellback 0 (doesn't care), Murkwing ignores pathing (flies), Twinnie 1, Veiler 3 (strongly prefers dark).
- **Guarantee:** light never fully blocks a path, it only makes it costlier. No "you can't place here" errors, unlike wall mazing.
- **Paths:** maps use **wide lanes (3–5 tiles) or 2–3 branching routes**, so steering is possible on mobile without wall mazing.
- **Blockers (kept, cheap):** a cheap **Barricade** piece (10 gold, max 4 per night) fully blocks one tile, using the standard rule that a placement is refused if any spawn can't reach the exit. Light herding is the main steering tool; blockers are the backup. *Tunable: prototype tests herding alone vs herding + blockers.*
- **Recompute:** one flow field per fear value (max 4), recomputed only when a tower is placed, sold or a fog event changes light. Cheap.
- **Player read:** while placing a tower, ghost arrows show the predicted new route.
- **Why it's fun:** the classic "maze" skill without walls. You light a decoy path to push creatures into a combo zone.
- **Test:** do testers deliberately steer creatures within their first 3 runs?

### 3.2 The Hush Tide (B)
- **Fog density** per tile: 0 (clear) to 3 (thick). Every map starts at 2 outside the village.
- **Each wave start:** every unlit tile gains +1 density (max 3). This is the tide rolling in.
- **Burning fog:** a lit tile loses 1 density every 2 s. Each density point burned gives **+1 Glow**. 10 Glow = 1 gold, paid at wave end. **Glow replaces about 30% of the end-of-wave gold** (the flat wave bonus shrinks to 70%; tune the Glow rate so an average layout earns back that 30%). Lantern Oil interest stays. *Tunable.*
- **Fog protects creatures:** damage taken x (1 – 0.15 x density). Density 3 also hides Veilers.
- **Leaks push the fog:** each leaked creature adds +1 density to the 3 village tiles nearest the gate and dims the village lantern one step. Lives stay as the hard fail count, but the player *sees* the damage as fog creeping into the village.
- **Creature traits:** Murkwing dives at the nearest tower and **snuffs** it (−1 light level for 3 s). Hollowbeast bosses **drag fog**: tiles they cross gain +1 density.
- **Why it's fun:** a new question every wave: spread light thin to farm Glow, or focus it to kill. Fog creeping toward your village is tense without being unfair.
- **Test:** do players place a tower "for the Glow" by wave 5?

### 3.3 The Hush Learns (C)
- **Track** total damage dealt per primary color (Gold, Red, Blue) during each wave. Mixed beams count toward each of their parts.
- **At wave end:** the color with the most damage becomes next wave's **Tint**. Tinted creatures take −40% from that color and +20% from its opposite mix (Gold ↔ Violet, Red ↔ Green, Blue ↔ Amber).
- **Show it one wave ahead:** creature eye tint and belly band (already in `design/towers-and-creatures.md`), plus a line: "The Hush has tasted Red."
- **Cap:** a Tint lasts one wave; the same color can't be the Tint 3 waves in a row. Bosses always take the Tint of the whole run so far.
- **Why it's fun:** stops one-color spam without a fixed armor chart. The counter is always the mix you aren't using, which pushes players into the mixing system.
- **Cost:** a few counters and a multiplier. The cheapest pick on the list.
- **Test:** do players rebuild or add a different color after seeing a Tint?

### 3.4 Waking (D)
- **Rule:** a creature that drops below 15% HP while standing on a **White** tile is woken instead of killed (bosses immune).
- **Woken creature:** turns warm (Smudge look), walks backwards along the path for 4 s, blocks and deals contact damage to Hushborn it meets (10% of its max HP per hit), then floats up as an Ember Shard (normal kill reward +50%).
- **Limit:** max 3 woken at once, so it's a highlight, not a snowball.
- **Why it's fun:** a reward moment for the hardest combo (all three colors) that fits the lore (light wakes them). Great for clips and kid-friendly.
- **Cost:** needs a "faction flip" flag and reverse path reading (flow field already gives distance; walk to the higher neighbor).
- **Test:** do testers try to build a White zone once they've seen one waking?

### 3.5 House Oaths (E)
- **Rule:** at the start of each night, pick one Oath from your House (or any House in casual modes). Each Oath **breaks one core rule** and adds a drawback. Ranked uses Oaths at fixed power, so they're skill, not pay.

| House | Oath | Rule it breaks | Drawback |
|---|---|---|---|
| Aldervane (gold) | **Unmoving Sun** | Towers never sold; each one gains a rank every 3 waves it stays | No selling or moving at all |
| Brannock (red) | **Forge Heat** | Lit tiles keep burning (damage) 3 s after a beam leaves them | Burnt tiles give no Glow |
| Vantry (blue) | **Lens Chain** | Your Prisms act as mirrors: a beam that hits one bends 90° once | −20% beam damage after a bend |
| Thornwood (green) | **Glowmoss** | A tile lit for 2 full waves grows moss: permanent light level 1, no tower needed | Shellbacks trample moss on their tiles |
| Elsmere (violet) | **Starsight** | You see the next 2 waves exactly and may swap their order once per night | Fog tide grows +1 faster on unlit tiles |

- **Why it's fun:** makes the House choice change how you play, which drives House pride and the House Cup. Each House has a "way to win" for guides and videos.
- **Cost:** 5 small rule flags. Build after A–C work.
- **Monetization note:** Oaths must never be sold. Sell skins for Oath effects instead.

## 4. How the picks fit together
Light herds creatures (A) into tiles where fog is thin (B) and colors mix (C, D). Your House bends one of those rules (E). One light map drives all of it: targeting, rendering, pathing cost, fog burn and combos. This is also the single message for the store page: *"Your light is your wall."*

## 5. Build order for the prototype
1. Light level + fog density bytes on the grid; fog render reads density.
2. **C** (The Hush Learns): counters and multipliers. 1 day.
3. **B** (Hush Tide): density tick, Glow, damage reduction. 1–2 days.
4. **A** (Light Herding): flow field costs per fear value, ghost route arrows. 2–3 days.
5. **D** (Waking) once White combos exist. 1–2 days.
6. **E** (Oaths) in the MVP, after the first playtest.

*(Day estimates are my guess for one developer, not measured.)*

## 6. Current defaults (all tunable, easy to change)
Aidan hasn't locked these in; they are starting values for the prototype, not final rules.
1. **Colors:** Gold, Red and Blue are the base Houses (Aldervane, Brannock, Vantry). Green (Thornwood) and Violet (Elsmere) are the mixed-light Houses.
2. **Steering:** light herding is the main way to steer creatures, plus a few cheap Barricades (spec 3.1). Wall mazing isn't removed. The prototype tests both.
3. **Economy:** gold from burning fog (Glow) replaces about 30% of the end-of-wave gold (spec 3.2).

Prototype: put these values in the tuning/config file so they can change without code edits.
