# Lanternfall: game logic systems spec (v2, Dec 2026)
PvE, PvP, heroes, upgrades and progression. Builds on `product-plan.md`, `pacing.md`, `community-retention.md`, `player-psychology.md`, `physics-mechanics.md`, `unique-mechanics.md`, `world-and-story.md` (draft 4) and `design/`. **Every number lives in `config/*.json`** so the prototype can load it and tune without code changes. All numbers are starting values. Draft for Aidan to approve.

## 0. TL;DR
- **One rule for money:** paying buys **time**, never **access** and never **ranked**. Coins, shards and gem skips speed up tower levels, hero ranks and the village. **Stars** (skill) gate the Lighthouse, and the Lighthouse caps tower levels (max = Lighthouse + 5), so a whale is at most a few levels ahead at the same Lighthouse.
- **Heroes:** every player starts with 1 hero, the one for their House. It walks the field and is the only thing besides the main base that fights without a tower. **Its body is a wall with HP**, so creatures go around it or stop and attack it. Holding a gap between walls (a **Gatehold**) is the core tactic. The hero's **inventory** is the main pay-to-win lever, but every item can be earned.
- **Units:** 14 towers (Gold, Red and Blue are all beams; Ember Mortar is the splash tower), walls with ranks and branches, and in-run upgrades for everything (tower Rank IV A/B, wall branches, hero kit and ability picks). There are 12 creature types, including ones that hunt or slip past the hero.
- **Swarm RNG:** waves are rolled from a seed (mix, shape, gates, elite affixes, surges) and **shown a wave ahead**, so luck creates the problem and skill solves it.
- **PvE:** campaign nights (7 regions x 5 maps x 10 tiers), Daily Quick Night, the Long Night (endless), **Pilgrimage** (roguelike run of 12 nodes), Dusk Lord rematches, co-op, the weekly **Guild Siege** against Old Light "dark twin" titans, and events.
- **PvP:** async **Fog Raids** (attack a player's layout by sending creatures), live **2v2 Fog Sending**, and **Ranked**, where every tower is level 9 and every hero is rank 9 with the same kit, and all of them are lent to everyone. Skill decides it.
- **Progression:** leveled towers (combo towers take their parents' level; Mythic towers come from House Renown). Hero rank 1-15 plus a 5-slot inventory with fixed-stat items, tiers capped by Lighthouse. Lighthouse 1-10. House Renown 1-20 unlocks Oaths, patrons, heroes and Mythic towers, and can't be bought.
- **Model check** (`tools/economy_model.py`): a free player reaches Lighthouse 10 in about **190 days**, a VIP + pass player ($10/month) in about **170**, so free is **1.0-1.2x** slower (target ≤1.5x). A $300/month whale gets there in about 78 days.

## 0b. Release phasing (Aidan, 14 Dec: leaderboard first)
| Phase | Systems | PvP |
|---|---|---|
| **v1** | Campaign region 1 (+2 later in v1), starter hero + Maren, 14 towers phased by Lighthouse, walls, Rank IV branches, village (Lighthouse, Oil Press, Workshop), hero items (craft + store), battle pass, **leaderboards** (`config/leaderboards.json`) | None: compete on boards |
| v1.x | Pilgrimage, Daily Quick Night board, guilds + Guild Siege, co-op, events | None |
| v2 | **Fog Raids** (async, server-verified) | Async |
| v3 | Fog Sending 2v2 casual | Live |
| v4 | **Ranked** | Live, normalized |

## 0c. v1 leaderboards
- **Lantern Trial (main board):** one weekly seeded night. Everyone gets the same map, seed, moon modifier and 6-tower pool, with **fair power**: everything at level 9, hero rank 9, the Ranked armory, and no boosts, VIP, consumables or ads. Unlimited tries, best score counts, resets Monday 00:00 UTC.
- **Score:** `wavesCleared x 1000 + livesLeft x 200 + perfectWaves x 150 + Glow/10 + boss bonus (500 / 1500) + max(0, par - seconds) x 2`. Ties go to the faster time, then the earlier submit. Anything above the week's theoretical max is rejected.
- **Rewards by percentile band** (top 1/5/10/25/50%), so everyone has a reachable goal. Cosmetics and at most 100 gems a week, never items. Bands also feed the House Cup.
- **Long Night:** a **fair** endless board (featured map, reset each season, top 10 go into the Hall of Lamps) and an **Open** board with your own power, tagged "Open", for collectors and payers to show off. It gets cosmetic titles only.
- **Season standings:** your best 4 weekly Trial percentiles, turned into points, over the 42-day season.
- **Paid items:** they never count on fair boards. On web, top scores are verified by re-running the input log on the server; on Roblox the server sim is authoritative.

## 1. Principles
| Rule | How the systems do it |
|---|---|
| Moderate paid edge (psychology doc, Imperial pay-to-win model) | Lighthouse caps levels; daily limits on shard and sigil bundles; VIP is +50% night coins, not 2x |
| Every night clearable free | Recommended tower level per tier (`waves.json`) sits below the free player's curve |
| No paid randomness | Rewards are fixed. Shards are split by damage share. Hero items have fixed stats. Rerolls are free or come from an optional ad |
| Earned-only power | Stars, House Renown, Glory, Invocations and siege tickets are never sold |
| Ranked is pure skill | Normalized power, lent pool, no boosts (`modes.json` powerRules) |
| Youth mode (DFA risk) | Power items, boosts, early access and tier skips are hidden. The Youth pass is cosmetic-only and needs a parent's OK |
| Deterministic | Integer sim at 20 ticks/s, seeded RNG, and input logs the server can re-run for raids and ranked |

## 2. Config files and the curve format
| File | Holds |
|---|---|
| `config/economy.json` | Currencies, the run economy (gold, Glow, interest, keepers, Glory, Invocation), night rewards, dailies, gem skip, spend guards |
| `config/towers.json` | 14 towers with Rank IV branches, walls, meta levels 1-15, combo and Mythic rules, the main base |
| `config/creatures.json` | Creatures, elites, bosses, HP scaling by wave and tier, fog and Tint numbers |
| `config/heroes.json` | Hero rules (body-block), 8 heroes, in-run level and kit, meta rank, inventory and items, unlocks, ranked armory |
| `config/waves.json` | Night formats, threat budget, composition, swarm RNG and fairness bounds, tiers, modifiers |
| `config/modes.json` | Every PvE and PvP mode with its rules and rewards |
| `config/progression.json` | Lighthouse, builders, buildings, Houses and Renown, patrons, Lesser Lights, Lantern Power |
| `config/season.json` | Battle pass, quests, House Cup |
| `config/matchmaking.json` | Raid trophies, casual Elo, ranked Glicko-2, leagues |
| `config/store.json` | Catalog, boosts, ads, the paid-edge levers |
| `config/leaderboards.json` | v1 boards: weekly Lantern Trial, Long Night fair and open, season standings, verification |
| `tools/economy_model.py` | Reads the configs and prints days to each Lighthouse level for free, VIP and whale players |

**Curve object** (the prototype needs one ~20-line evaluator):
```
{ "type": "linear", "a", "b", "x0" }  -> a + b*(x - x0)
{ "type": "exp",    "a", "b", "x0" }  -> a * b^(x - x0)
{ "type": "pow",    "a", "b", "plus"} -> plus + a * x^b
optional: "round": n (nearest multiple), "min", "max"
```
Fields ending `_bp` are basis points (10000 = 100%). Ticks are 1/20 s. Distances are tile units (1000 = 1 tile). The sim keeps integers. Do multiplications in bp and round down once per hit.

## 3. Inside a night (run economy)
**Gold sources:** kills (2 x threat), the end-of-wave bonus (`30 + 4 x (wave-1)`, of which 70% is paid flat and 30% is replaced by Glow), Lantern Oil interest (5% of banked gold, cap 50), keepers (+8 per wave each, cost 50 then +10 each, max 8), calling a wave early (+1 per second skipped, max 15).
**Gold sinks:** towers, ranks II/III (x1.0 and x1.75 of base cost), Barricades (10, max 4), keepers, combo upgrades (140, Dawnheart 260), and creature sends in versus.
**Selling:** 100% back in the build phase, 70% during a wave.
**Glory:** +1 per perfect wave, +3 per Hollowbeast, +5 per Dusk Lord. A Mythic tower costs 8 Glory, the second one 12 (2 per night from Lighthouse 7).
**Invocation:** charges after 60 threat of kills. One per night (two from Lighthouse 9). Strength is +2% per Renown level, max +40%.
**Damage order per hit:** base x rank x meta level x (hero bond / marks / Tint) x fog `(1 - 0.15 x density)`, then subtract armor (min 1).
**Calling early (Aidan's rule):** the next wave can be called during the build phase, or during a wave once all of its creatures have spawned and **5 or fewer** are left on the field (`economy.json` `callWaveEarly.maxEnemiesLeft`). A mid-wave call ends the current wave on the spot (wave bonus, interest and keepers pay out), skips the whole build phase and pays the max early bonus. Leftover creatures stay on the field. **Late night:** after the first 10 waves, once the current wave has run for 5 minutes (counted per wave; `anytimeAfterWave`, `anytimeAfterWaveTicks`), the next wave can be called whatever is left on the field; creatures still spawning keep coming. Note: standard waves last about 30 s, so this only matters in long or stalled waves (endless, bosses).
**Waves:** threat budget `8 + 2.2 x wave^1.2` (wave 1 = 10, wave 15 = 65). Each wave puts 60% of its budget on the theme creature, shown one wave ahead. HP is x`1.12^(wave-1)` x`1.2^(tier-1)`. Tiers scale HP rather than creature count, so phones aren't flooded. Elites from wave 11.

## 4. Heroes
Aidan's rules: every player starts with one hero. **The hero fights on the field and is the only character that fights creatures without a tower** (the main base also fights). **The hero is a living wall with HP.** The inventory is the main pay-to-win lever, and every item can also be earned. Story roster and looks: `world-and-story.md` section 8b.

### 4.1 How a hero plays
| Topic | Rule |
|---|---|
| Control | Tap a tile and the hero walks there on its own A* path. After 3 s idle it returns to its **Post** tile. Auto-attacks in range |
| **Body = wall** | No special mode. The hero's body is solid to ground creatures, and is `bodyWidth` tiles wide across the lane (Aric 3, Maren 3, Brenna 2, others 1). After it stands still for 10 ticks, its tiles get +20 flow-field cost and the field is recomputed. Creatures **walk around if they can, and otherwise stop and attack it**. Every creature touching the body hits it. Flyers fly over |
| Closing the path | **Only the hero may close the last route** (it has HP, so it can't stall forever). Walls never may |
| **Gatehold** | The hero standing in a 1-tile gap between walls: everything queues on the hero, and towers deal +15% to the queue. This is the core "hold" tactic |
| **Shieldwall** | Walls next to the hero take -30% damage, and the hero takes -10% per adjacent wall (max -20%) |
| Support | Mender Lantern heals it and repairs walls, Wardstone shields it, Sunburst (Halo) heals it, and Bell Tower (Recall) knocks attackers off it. The Flare, Twin Beam, Grounding Rod and Ember Mortar branches punish creatures held at the hero |
| Light aura | 1.5-tile aura at light level 1. It burns fog (Glow), paints the House colour so it mixes with beams, and herds creatures with local steering |
| Downed | At 0 HP: **no lives lost**, its tiles clear and queued creatures move on. Respawns at the village lantern after 10 s + 1 s per run level (or at a Rebirth Lamp). Keeps its ultimate charge |
| In-run level | 1-10 from nearby kills (+8% HP and damage each). At levels 3/6/9, pick 1 of 2 upgrades for the active, passive or ultimate |
| In-run kit | Bought with gold at the village lantern: Armor, Weapon and Lantern, 3 levels each (60/120/220 gold). A quick respawn costs 40. Choosing between gold for the hero and gold for towers is a real decision |
| Bond | If the night's patron is the hero's Old Light: +10% damage and Invocation charges 15% faster |

**The tank-vs-damage choice:** Wardplate or Thornmail plus Armor kit means a long hold for Ember Mortar to shell. Weapon kit plus a damage relic means a short hold and a fast kill. Healers, Gnawlers and Spitters punish holds that last too long.

### 4.2 Roster (stats in `heroes.json`)
| Hero | House / Light | Role | Body | Active | Ultimate |
|---|---|---|---|---|---|
| **Aric Dawnmantle** | Aldervane / Solenne | Tank | 3 | **Sunshield:** blind within 2 tiles for 3 s | **Dawnstand:** light level 3 circle, +25% damage taken |
| **Brenna Ashgrip** | Brannock / Vharak | Bruiser | 2 | **Anvil Drop:** leap, 120 damage, strip armor | **Fogforge:** burning ground |
| **Quill Vantry** | Vantry / Ilyth | Marksman | 1 | **Frost Volley:** slow 40% | **Still Shot:** map-wide line freeze |
| **Old Mossa** | Thornwood / Bramm | Support | 1 | **Rootbind:** root 2.5 s | **Glowgarden:** +2 lives, moss light tiles |
| **Ves Elsmere** | Elsmere / Oruun | Caster | 1 | **Starmark:** +25% damage taken | **Small Starfall:** meteors, strip boss shield |
| **Sable**, **Tobble**, **Maren** | Neutral | Assassin / engineer / gate guardian | 1 / 1 / 3 | See `heroes.json` | |
Plus 5 new House heroes from the hero-types thread (Ottoline, Rook, Isolde, Hob, Corvin; `heroes/hero-design.md`), merged into `heroes.json` with 9 archetypes. Weapon class follows archetype. Unlock: House Renown 8 or 80 Sigils. **Release:** launch with the 5 starters + Maren, then one hero per season (Rook, Isolde, Tobble, Hob, Sable, Corvin, Ottoline). Ottoline (economy) stays out of ranked for now.

### 4.3 Hero progression and inventory
- **Meta rank 1-15:** +5% HP and damage per rank. Costs coins, that hero's **Sigils** and a timer. Max rank = Lighthouse + 5. Sigils come from nights with that hero and from House quests. Other starters unlock with 60 Sigils or House Renown 5. Gems only make it sooner.
- **Inventory:** 5 equip slots: weapon and armor (LH1), charm (LH3), lantern (LH4), relic (LH6). A belt for consumables (1 slot at LH2, 2 at LH5). A shared stash of 40 + 5 per Lighthouse.
- **Item tiers:** Wood, Brass, Silver, Gold, Old Light (x1.0 / 1.4 / 1.9 / 2.5 / 3.2 stats). **Max tier = Lighthouse / 2.** Temper +1 to +10 (+4% each, never fails, max = Lighthouse). All stats are fixed, with **no random rolls**.
- **Earned:** crafted from Boss Relics + coins + timer; named items from boss first clears and Pilgrimage bosses (shown before the fight); 2 items + 1 relic on each season's free pass; the guild shop; events.
- **Bought (adult only, main pay-to-win lever):** a chosen item at your max tier ($4.99, 1 a day), temper packs ($2.99, 1 a day), gem craft skips, early season relics. **Never:** random items, paid rerolls, or anything above your Lighthouse cap.
- **Consumables** (Healing Draught, Ember Bomb, Ward Scroll, Oil Flask, Smoke Vial): coins only, max 2 per night, PvE and casual only.
- **Ranked:** rank 9 and the **Ranked armory**, where anyone can pick any items at tier 3 temper 5, relics at fixed power, no consumables. Knowing the items is skill, and owning them gives no edge.

### 4.4 Asks for other threads
- **Story:** names for the 6 new creatures (placeholders), 7 new towers, 9 Lesser Lights and 4 relics.
- **Design:** hero field sprites (idle, walk, attack, hit, downed), the body-width outline, the Gatehold highlight, wall ranks I-III and the Lantern/Thorn/Mirror looks, Rank IV crowns per tower branch, inventory screen (5 slots, belt, stash), item icons (20 items x 5 tiers), and a wave-preview card (theme, shape, gates, affixes).

## 4b. Units: towers, walls and in-run upgrades
**14 towers** (`towers.json`). Gold, Red and Blue base towers are all **beams that paint**, so mixing works from night 1.
| Tower | Colour | Role | Unlock |
|---|---|---|---|
| Beacon | Gold | Single-target beam | LH1 |
| Flare | Red | **Burn beam** (red is a beam again) | LH1 |
| Prism | Blue | Slow cone | LH1 |
| **Ember Mortar** | Red | **The splash tower**: ground-only lob, min range 1.5 tiles, doesn't paint | LH1 |
| Sunburst | Gold | Anti-armor pulse | LH2 |
| **Glowcap Garden** | Green | Economy: gold per wave, light for Glow | LH2 |
| Spark Coil | Violet | Chain | LH3 |
| **Kite Lantern** | Gold | Anti-air only | LH3 |
| **Mender Lantern** | Green | Heals the hero, repairs walls | LH3 |
| Bellows | Green | Clears fog, reveals hidden | LH4 |
| **Cinder Trap** | Red | On path tiles; the hero is immune | LH4 |
| **Bell Tower** | Blue | Stun pulse, peels creatures off the hero | LH4 |
| **Wardstone** | Violet | Shields the hero and walls, buffs towers | LH5 |
| **Mirror Post** | Blue | Bends beams | LH6 |
**In-run unit upgrades** (gold, reset each night): towers go from Rank I to II to III (cost x1 / x1 / x1.75, damage x1 / 1.8 / 3.2), then **Rank IV branch A or B** (x2.5 cost, x4.5 damage plus the branch effect, e.g. Flare A *Wildfire* or B *Hero's Cover*). Walls go **Barricade (10g, 200 HP) to Stone (25g, 600 HP) to Iron (50g, 1,200 HP)**, then branch into **Lantern Wall** (light that herds and burns fog), **Thorn Wall** (reflects 25% of each hit) or **Mirror Wall** (bends beams). 8 walls a night (12 from LH5). Walls never fully close the path, and are repaired free in the build phase. The hero has its kit and ability picks (4.1).

## 4c. Creatures and swarm RNG
**12 creature types.** New ones (placeholder names) test the hero wall: **Mothswarm** (a flying cloud that ignores the hero; splash and Kite Lantern answer it), **Gnawler** (breaks walls and the hero, x3 damage to them), **Slipshade** (phases through the hero or a wall once), **Spitter** (shoots the hero from 2 tiles), **Hushmender** (heals the queue, punishing long holds), **Bulwark** (a front beam shield that drops while it is blocked, rewarding holds).
**Swarm RNG (Aidan: random swarms, skill still decides).** The design uses **input randomness** (rolled, then shown, then you react) rather than **output randomness** (dice deciding results after you act), which is the standard way to keep luck exciting without taking skill away ([Game Developer: 2 types of randomness](https://www.gamedeveloper.com/game-platforms/the-2-types-of-randomness-and-how-to-apply-them-to-your-board-game), [Skeleton Code Machine](https://www.skeletoncodemachine.com/p/input-output-randomness-part-1), Costikyan, *Uncertainty in Games*, MIT Press 2013; on measuring skill vs luck: [Seeding for Success, arXiv 2025](https://arxiv.org/abs/2503.02686)).
- **Rolled each wave:** the theme from a shuffle bag (every type once before repeats, never twice in a row), theme share 50-70%, a 1-3 type mix, **shape** (stream, clumps, rush or pincer), **gate split**, **elite affixes** (from wave 6: Swift, Armored, Shrouded, Splitting, Gnawing, Mending, Hunting, Lightproof), and **Surges** (15% from wave 4, a telegraphed bonus swarm worth +25% budget that pays +50% gold).
- **Fair:** the threat budget never rolls, and affixes cost budget. Each roll is scored with fixed weights and rerolled if it lands outside ±10% of the target. There are no stacks of hero-bypassers before wave 11. After a 5+ life leak, the next wave can't roll an affix or surge. **The next wave is shown in full during the build phase.** Tower damage has no crits or misses.
- **Deterministic:** separate seeded streams for waves, picks and cosmetics, so choices never change future waves. Daily, ranked and versus modes share the wave seed across all players and teams.

## 5. PvE modes
| Mode | Format | Power | Unlock | Core rule | Rewards |
|---|---|---|---|---|---|
| **Campaign** | 15 waves | Own | LH1 | 7 regions x 5 maps x 10 tiers. The next tier needs 2 stars. Dusk Lord on each region's map 5 | Coins, shards, sigils, stars, Renown, first-clear gems and relics |
| **Daily Quick Night** | 8 waves | Own (board: fair) | LH2 | One seed and moon modifier per day, 3 tries | 200 coins, 300 season XP, House Cup points |
| **The Long Night** | Endless | Own, plus a fair board | LH3 | HP x1.15 per wave after wave 15 | Per 5 waves; Hall of Lamps uses the fair board |
| **Pilgrimage** (roguelike) | 12 nodes | Own (daily seed: fair) | LH4 | Branching map: nights, elites, shrines (Lesser Lights), caravans (Charms), rests, mysteries. Lives carry across the run. Bosses at nodes 4/8/12 | Coins per node, relics and wild embers per boss, 20 gems for a full clear |
| **Dusk Lord rematch** | 8 waves | Own | Region clear | Any beaten Dusk Lord, tiers 1-10 | 2 relics per week |
| **Co-op 2-4** | 20 waves | Own | LH4 | Lanes merge at a shared gate, shared lives and kill gold | Campaign x1.2 |
| **Guild Siege** | 8 waves vs titan | Own | Guild | 3 tickets a day (never sold). Damage fills the guild bar. Titans rotate weekly | By tickets used, **not damage**, so payers help but don't take more loot |
| **Events** | Varies | Own | Varies | Modifiers + event tokens (play only) + track + shop | Event track |

**Bosses:** Hollowbeasts (waves 5 and 10) drag fog and take the run's Tint. **Dusk Lords** (wave 15) have 3 phases: they summon, then **eat light** (towers within 2 tiles lose a light level), then raise a shield that only White light or Starfall breaks. That makes the boss a test of light mixing, not only DPS. Siege titans are the Old Lights' dark twins.

## 6. PvP modes
### 6.1 Fog Raids (async, LH5)
- **Defender:** builds a layout on the **Defense ring** (40 tiles at LH5, up to 80 at LH10) within a build-point budget **set by league**, so layouts are comparable. Towers come at their own levels (max 1 Mythic). The hero is an AI guard, there are 3 village lanterns, and the patron's Invocation fires at a trigger tile the defender picks.
- **Attacker:** picks an 8-card creature deck. Creature level = the attacker's average tower level, so one progression drives both sides. Over 10 waves (~4 min) the attacker spends send points per wave and picks a gate for each send. **Stars = lanterns snuffed.** Light herding matters: the attacker reads the defender's light to find dark routes.
- **Nothing is stolen.** Attack rewards are generated, and a defense that holds pays the defender 50% of the attacker's reward. 5 tickets (1 per 3 h, +1 with VIP). A layout can be defended at most 6 times a day.
- **Anti-cheat:** seed + input log, re-run headless on the server.

### 6.2 Fog Sending (live 2v2, LH5)
Two teams of two, each player with a lane into the team's **village lantern (50 HP)**. Spend gold on sends (Mistling 10 up to Shellback 40, plus a Gloamhound for 150 from wave 10). Every send raises your per-wave income by 12% of its cost, so each wave asks: **defend, invest or attack?** 20 waves. From wave 21, sends cost half and leaks do double damage. A bot takes over a disconnected lane after 15 s. Casual uses own power, matched by Lantern Power.

### 6.3 Ranked (LH6)
- Queues: duo 2v2, solo 2v2, duel 1v1. Ban 1 tower, then pick 4 towers + a hero, and both teams see the picks.
- **Normalized:** towers at level 9, hero at rank 9 with the Ranked kit, Oaths and Light Powers at fixed power. **The pool** is every tower and hero that has been earnable for 4+ weeks, lent to everyone. Early-access items stay out until they're free. No VIP, no boosts.
- Rewards: season cosmetics by best league and at most 250 gems a season.

## 7. Upgrade and progression
**Collection:** 6 leveled towers at launch, plus 1 new tower a month. **Combo towers** use the average level of their parents, and **Mythic towers** use `Renown / 2`, so the coin and shard grind stays on 6 towers plus your heroes.
**Meta tower level 1-15:** +6% damage per level (L15 = 1.84x). L5 gives +0.25 range, and L10 and L15 give talent choices. Cost: coins + **that tower's shards** + a Workshop timer. Shards from a night are split across your loadout by damage share, so the towers you use are the ones that grow.
**Lighthouse 1-10** (account level, status badge): needs stars + coins + a timer, and unlocks options. Tower and hero max level = Lighthouse + 5. Hero item max tier = Lighthouse / 2.
| LH | Stars | Coins | Timer | Unlocks |
|---|---|---|---|---|
| 2 | 6 | 500 | 30 m | Sunburst, Quick Night, Kindling |
| 3 | 15 | 1.5k | 2 h | Spark Coil, Long Night, guilds, Oaths |
| 4 | 30 | 4k | 6 h | Bellows, Pilgrimage, co-op, region 2, any patron |
| 5 | 50 | 9k | 12 h | Fog Raids, Fog Sending, 3rd builder, item T3 |
| 6 | 80 | 18k | 1 d | Ranked, region 3, tower talents |
| 7 | 120 | 35k | 1.5 d | 2 Mythic towers per night, region 4, item T4 |
| 8 | 170 | 60k | 2 d | Wonder, 4th builder, region 5 |
| 9 | 230 | 100k | 3 d | 2 Invocations per night, region 6, item T5 |
| 10 | 300 | 160k | 4 d | Hushlands, Lord Keeper title |
**Village:** the Oil Press makes `30 x 1.3^(L-1)` coins an hour (L10 = 318/h) and fills in 4 h. The Workshop gives 1/2/3 upgrade slots (levels 1/4/8) and cuts timers 3% per level. The House Hall gives 1-3 House quests a day. The Wonder is looks only. Village builders: 2, a 3rd at LH5, a 4th at LH8 (gems can buy the 4th early).
**Houses:** chosen by the Kindling. One free switch, then a 14-day cooldown. Renown stays with the House it was earned in. **Renown 1-20** (`100 x level^1.3` XP each) comes from nights (x1.5 for your own House's patron) and House quests, and **can't be bought**. It unlocks: R1 Oath, R3 that House's patron everywhere, R5 that House's starter hero, R8 a second Lesser Light set, R10 the Mythic tower, R12 Oath 2, R15 a Herald summon, R20 a Wonder skin.
**Patrons:** pick one at night start. Its Light Power is once per night. At the light-pick waves (3/6/9/12) choose 1 of 2 **Lesser Lights** from that patron's set of 7-8. Each gives a colour, a passive and a second power. That is the AoM "age up" moment merged with the colour pick.

## 8. Economy flow
```
           PLAY (nights, raids, sends, siege, events)
              |                 |                  |
            coins        tower shards/sigils     stars, Renown (skill, never sold)
              |                 |                  |
   Oil Press -+-> tower levels <-+                 +--> Lighthouse --> caps levels, unlocks modes
   dailies ---+-> hero ranks                            |
   pass ------+-> village upgrades --(timers)--> gems skip timers
              +-> hero items (+ boss relics)
   Money --> gems / coins / bundles / VIP / pass  (adult mode only; never ranked)
```
| Currency | Main sources | Main sinks |
|---|---|---|
| Coins | Nights, Oil Press, dailies, pass, raids, packs | Tower levels, hero ranks, village, Lighthouse, hero items |
| Gems | First clears, 3-stars, dailies, achievements, pass, VIP, packs | Timer skips, early access, run boosts, 4th builder, tier skips |
| Tower shards | Nights (by damage share), Pilgrimage, bundles (1 per tower per day) | Tower levels |
| Wild embers | Pass, guild shop, events, first clears | Any tower or hero |
| Hero sigils | Nights with that hero, House quests, bundles | Hero rank, unlocking heroes |
| Boss relics | Boss first clears, weekly rematch, Pilgrimage bosses | Hero items |
| Stars / Renown | Play only | Lighthouse gate / House unlocks |
| Guild marks | Siege tickets, donations | Guild shop (cosmetics, wild embers) |

## 9. Curves (to reach level L; produced by `economy_model.py --tables`)
| L | Tower coins | Shards | Timer | Hero coins | Sigils | Timer |
|---|---|---|---|---|---|---|
| 2 | 50 | 5 | 2 m | 80 | 5 | 3 m |
| 4 | 110 | 10 | 6 m | 180 | 10 | 9 m |
| 6 | 255 | 19 | 17 m | 405 | 19 | 25 m |
| 8 | 570 | 38 | 48 m | 910 | 38 | 1.2 h |
| 10 | 1,280 | 74 | 2.3 h | 2,050 | 74 | 3.5 h |
| 12 | 2,885 | 145 | 6.7 h | 4,615 | 145 | 10 h |
| 14 | 6,485 | 283 | 19 h | 10,380 | 283 | 24 h |
| 15 | 9,730 | 397 | 24 h | 15,570 | 397 | 24 h |
Total to max one tower: ~29k coins and ~1,380 shards. Gem skip: `ceil(20 x hours^0.75)`, so 1 h = 20, 4 h = 57, 24 h = 217 gems (about $2.17). Night coins: `(30 + 10 x tier) x (1 + 0.2 x (region-1))` x a star factor (1/2/3 stars = 60/80/100%). Renown XP: `100 x level^1.3`. Pass: 50 tiers x 1,000 XP, starting 200 XP in (endowed progress).

## 10. Battle pass, quests, House Cup
- **Season = 42 days.** Free track: coins, embers, sigils, 150 gems, the season hero at tier 40. Premium ($4.99): more of the same, 450 gems, skins, the season hero at tier 1. **Youth premium: cosmetics only.** Tier skip is 150 gems (adult only). Season XP has no paid boosters.
- Pacing: an engaged free player finishes around day 20, a casual one around day 40.
- Quests: 3 daily, 5 weekly and 1-3 House quests, with 1 free reroll. No streak penalties.
- **House Cup:** points from stars, Quick Nights, House quests, siege tickets, raid stars and ranked wins. Each House's score is divided by √(active members) so the biggest House doesn't win on size.

## 11. Matchmaking
| Queue | Rating | Window | Extra |
|---|---|---|---|
| Fog Raids | Trophies (Elo-style, +40/-20 cap) | ±100 trophies at first, Lighthouse ±1, Lantern Power ±10-25% | Not your guild, not a recent target. Bot "drills" fill thin pools at 75% rewards. Monthly soft reset |
| Fog Sending casual | Hidden Elo | ±100 to 500 over 30 s; team Lantern Power within 15-40% | Bot after 45 s (50% rewards, no rating change) |
| Ranked | Glicko-2 per queue | ±50 to 400 over 60 s | Team rating = mean + 0.15 x spread. Duo handicap. No bots. Soft reset (60/40). Leagues Ember to Morrow, then the top 100 Lanternlords |
**Lantern Power** (matchmaking and display): `sum(top 6 tower levels) x 100 + hero rank x 150 + item tiers x 50 + temper x 10 + Lighthouse x 200`.

## 12. What money does, and doesn't
| Money buys | Bound | Off in |
|---|---|---|
| **Hero items** (bundles, temper, craft skips): the main lever | Tier = LH/2, temper = LH, 1 a day | Ranked (armory), fair boards, Youth |
| Coins, shard and sigil bundles | Level cap = Lighthouse + 5; bundles 1 per tower or hero per day | Ranked, fair boards, Youth |
| Gem timer skips | Lighthouse needs stars | Youth |
| VIP: +50% night coins, extra pick, +1 raid ticket, no ads | | Ranked, fair boards |
| Early access (tower ~4 weeks, hero ~a season) | Not in the ranked pool until free | Youth |
| Run boosts (+gold, +lives, 4-card picks) | 1 of each per night, PvE only | Raids, ranked, boards, Youth |
| **Never sold:** stars, Renown, Glory, Invocations, siege tickets, Oaths, rerolls, random items | | |
**Model result v2** (`python tools/economy_model.py`; the player levels a core of 8 towers):
| LH | Free | VIP + pass | Whale | Free / VIP |
|---|---|---|---|---|
| 5 | 14 | 12 | 5 | 1.17 |
| 7 | 55 | 46 | 19 | 1.20 |
| 10 | 190 | 170 | 78 | 1.12 |
Average core tower level at day 30: free L7.9, VIP L8.0, whale L12 (the cap at LH7). By day 180 everyone is at about L14-15. So the whale's edge is big early and fades, and the Lighthouse cap bounds it. Hero items aren't in the model yet. They have the same caps (tier = LH/2, 1 bundle a day).

## 13. For the prototype thread
Build order: (1) the curve evaluator and config loader, (2) the run economy and waves from the budget, (3) the hero: move, attack, body-block with flow-field cost, Gatehold, aura, downed, then walls and Rank IV branches, then swarmRng with separate PRNG streams, (4) the meta save: tower levels, hero rank, Lighthouse and Oil Press, (5) Pilgrimage, (6) Fog Raid snapshots and replay verification. The sim must stay engine-free, because the server re-runs it for raids and ranked.

## 14. Defaults Aidan can change
1. A hero can be downed but never costs lives. Only the hero may fully close a path; walls can't.
2. Ranked uses normalized level 9, not "capped at 9" (cap-only would still let low-level players be weaker).
3. Fog Raids never steal resources.
4. Guild Siege rewards follow tickets used, not damage.
5. Combo towers aren't leveled separately (less grind). Night tower shards raised to 4 + 2 x tier so 14 towers stay levelable.
7. Swarm RNG is input-only (rolled and shown); tower hits never roll.
6. VIP is +50% night coins, not the 2x in `product-plan.md`, to keep free within 1.5x.
