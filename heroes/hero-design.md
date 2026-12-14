# Lanternfall: hero types and play styles
Draft 1, 2026-12-14. For Aidan to approve. Builds on `systems/systems-spec.md` section 4 and `systems/config/heroes.json` (the systems thread owns those). Proposed numbers live in `heroes/heroes-proposed.json`.

## 0. TL;DR
- **9 hero archetypes in 4 families** (Hold, Strike, Shape, Grow). Each one is built for a different player motivation found in the research below.
- **13 heroes**: the 5 House starters and 3 neutrals we already have, plus **5 new House heroes** (one per House) that fill the gaps: a summoner, a controller, an economy hero, a rooted wall and an artillery marksman.
- Every hero has a clear answer to blocking, light, fog and walls, and at least 2 counters among creatures.
- **Hero kits have no random rolls.** Randomness belongs to the enemy swarms (Aidan's call). Heroes are the skill tool you use to answer a random swarm.
- **Inventory:** each archetype gets a suggested build from the gear slots, so items are a choice and not only a stat climb. Ranked keeps everyone on the same fixed kit.

## 1. What the research says
| Source | Finding | What we take from it |
|---|---|---|
| **Bartle (1996)** player types: Achievers, Explorers, Socializers, Killers | Players split by acting vs interacting, on the world vs on players | PvE game, so "Killers" become **mastery and competition** players (ranked, leaderboards) |
| **Yee (2006), "Motivations for play in online games"** | 3 factors that are independent: Achievement, Social, Immersion | A player can want all three; heroes should serve more than one motive |
| **Quantic Foundry Gamer Motivation Model** (survey of 1M+ gamers) | 12 motives in 6 pairs: Action (Destruction, Excitement), Social (Competition, Community), Mastery (Challenge, Strategy), Achievement (Completion, Power), Immersion (Fantasy, Story), Creativity (Design, Discovery) | Our main map. Each archetype targets 2 or 3 motives |
| **BrainHex (Nacke, Bateman, Mandryk 2011)** 7 types: Seeker, Survivor, Daredevil, Mastermind, Conqueror, Socialiser, Achiever | Based on brain reward systems; Mastermind (planning) and Conqueror (beating hard odds) are strong fits for TD | TD players skew Mastermind; heroes should add Daredevil and Conqueror moments |
| **Šajinović & Bodroža (2024)**, 3,220 League of Legends players, HEXACO traits | Support and jungle players score higher on extraversion, empathy and coalition building. Fighter and assassin players score higher on ruthless self-promotion and are less cooperative. Mid, mage and marksman players overlap with the fighter profile, with less emotional stability | Support heroes should help **other players** (co-op, guild siege) as well as the base. Strike heroes should get **visible personal credit** (damage share, kill counts) |
| **Wang, Sapienza, Culotta, Ferrara (2019)**, 811 LoL players, Big Five | Conscientious players prefer high-control champions and stick to few. Extraverts prefer high-damage, high-mobility champions and play more of them. Open players like control + damage + utility | Offer **both** one-hero mains (deep talent and gear builds) and roster collectors (many heroes) |
| **Overwatch role design** (Blizzard dev posts; "Pillars of Hero Design") | Clear role families, each hero needs Balance, Engagement (real decisions) and Quality of Life (fair to play against) | 4 families, and every kit is built around one decision |
| **Dota 2, Warcraft 3** | Heroes have several roles (carry, support, disabler, initiator, durable, nuker, pusher). Dota uses pseudo-random procs so luck evens out | Tag each hero with 1 main and 1 side archetype. We skip procs entirely (see section 6) |
| **Kingdom Rush heroes** | Heroes block like barracks units, you move them with a tap, and they are the "reactive" tool beside fixed towers | Confirms our hero = living wall plus a tap-to-move fixer |
| **Zhang et al., input vs output randomness in card games** | Randomness shown **before** you plan (input) vs rolled **after** you act (output). Players said input-random-free versions left more room for strategy; output randomness had no clear effect on satisfaction | For the random swarms: show the swarm **before** the wave (already 1 wave ahead), so players plan around it. Keep hero results deterministic |

## 2. The 9 archetypes
| Family | Archetype | Fantasy | Core decision | Motives (QF / BrainHex / Bartle) | Difficulty |
|---|---|---|---|---|---|
| **Hold** | **Warden** (wall, tank) | "Nothing gets past me" | Where to stand, when to retreat before you fall | Challenge, Strategy / Survivor, Mastermind / Achiever | Easy |
| Hold | **Vanguard** (bruiser) | Wade in and smash | When to dive, which pack to hit | Destruction, Excitement / Daredevil, Conqueror / Killer | Easy |
| **Strike** | **Marksman** (ranged carry) | Top damage share, picks off threats | Position and target priority | Power, Challenge / Conqueror / Achiever | Medium |
| Strike | **Stalker** (assassin) | Hunt elites and hidden creatures in the fog | When to commit; dying is your fault | Excitement, Competition / Daredevil / Killer | Hard |
| **Shape** | **Binder** (controller) | Bend the path and freeze the swarm | Timing and placement of control | Strategy, Challenge / Mastermind / Explorer | Hard |
| Shape | **Seer** (amplifier) | Make every tower hit harder | Which target to mark, when to spend | Strategy, Discovery / Mastermind, Seeker / Explorer | Medium |
| **Grow** | **Mender** (support, healer) | Keep the village and allies alive | Who and what to save | Community, Strategy / Socialiser, Survivor / Socializer | Easy |
| Grow | **Caller** (summoner) | Lead a pack | Where to rally the pack | Fantasy, Power / Seeker, Achiever / Achiever | Medium |
| Grow | **Lamplighter** (economy, builder) | Greed now, power later | Invest or defend | Design, Completion, Strategy / Mastermind / Achiever | Medium |

Rules that keep this healthy:
- **Every family has an Easy hero among the free starters** (Aric, Brenna, Mossa), so new players are never locked into a hard kit.
- **Each starter House covers a different family.** The second hero of each House is a different archetype, so a House never locks your play style.
- **Personal credit for Strike heroes, shared credit for Grow heroes.** End-of-night screen shows damage share, blocks, lives saved, gold earned and allies helped, so every archetype has a number to be proud of.

## 3. The roster (13 heroes)
★ = new in this doc. Stats are in `heroes-proposed.json`. Existing heroes keep their kits; I only add an archetype tag and difficulty.

| Hero | House | Archetype (side) | Body | Passive | Active | Ultimate |
|---|---|---|---|---|---|---|
| Aric Dawnmantle | Aldervane gold | Warden (Seer) | 3 | Blocked creatures take +15% from gold | Sunshield: blind within 2 tiles | Dawnstand: light 3 circle, +25% damage taken |
| ★ **Ottoline Brightpurse** | Aldervane gold | Lamplighter (Seer) | 1 | **Ledger:** +1 gold for each creature killed inside her aura, max 15 per wave | **Lamp Post:** place a post on an empty tile: permanent light 1, radius 1, gold. Max 3; a 4th moves the oldest | **Gilded Hour:** 8 s, kills anywhere drop double gold and Glow |
| Brenna Ashgrip | Brannock red | Vanguard | 2 | Hits strip armor | Anvil Drop: leap, strip all armor | Fogforge: burning ground |
| ★ **Rook Embersire** | Brannock red | Caller (Warden) | 1 + hounds | **Pack:** 2 Cinderhounds (120 HP, block 1 tile each). A downed hound returns after 8 s | **Rally Horn:** send the hounds to a tile within 5 tiles; they hold there and draw attacks | **Wildfire Pack:** +2 hounds for 10 s; all hounds leave a red burning trail |
| Quill Vantry | Vantry blue | Marksman (Binder) | 1 | +1 range on lit tiles | Frost Volley | Still Shot: map-wide freeze line |
| ★ **Isolde Frostglass** | Vantry blue | Binder | 1 | **Rime:** hits slow 10%, stacks to 30%, 2 s | **Glass Wall:** raise a 3-tile ice wall for 5 s. Obeys wall rules: if it would close the last route, the middle tile does not rise (preview shows this) | **Mirror Prison:** freeze all in a 2-tile circle 3 s (bosses: 50% slow); frozen creatures take +20% from blue |
| Old Mossa | Thornwood green | Mender (Binder) | 1 | +20% Glow in aura | Rootbind | Glowgarden: +2 lives, moss tiles |
| ★ **Hob Thornback** | Thornwood green | Warden | 2 (4 rooted) | **Barkskin:** creatures that hit him take 3 damage per hit | **Take Root:** toggle. Rooted = body 4 tiles, 30% less damage, can't move; uprooting takes 1.5 s | **Bramble Line:** 5-tile thorn line for 8 s. Not solid: creatures crossing it are slowed 60% and take 10 dps |
| Ves Elsmere | Elsmere violet | Seer | 1 | Hits mark: +15% damage taken | Starmark | Small Starfall |
| ★ **Corvin Skyreader** | Elsmere violet | Marksman (artillery) | 1 | **Reckoning:** +25% damage to creatures on light 2+ tiles | **Comet Lane:** aim a line; 1.5 s later a comet sweeps it, 80 damage, paints violet | **Constellation:** tap 3 points: inside the triangle for 6 s, creatures are revealed and take +20% |
| Sable (neutral) | none | Stalker | 1 | Unseen in fog 2+ | Mirror Step blink strike | Shadow Drill: reveal all |
| Tobble Brasswick (neutral) | none | Lamplighter (builder) | 1 | Nearby towers +10% speed | Pocket Turret | Overclock |
| Warden Maren Gale (neutral) | none | Warden (gate) | 3 | Leaks beside her cost 1 fewer life | Last Lantern | Vow of the Wick |

Corvin's attacks are slow, lobbed and land 1 s later (min range 1.5 tiles), so he has to **lead** moving targets. That is our high-skill aim hero for phone players who want Challenge.

### Coverage by House
| House | Starter | Second hero | Families covered |
|---|---|---|---|
| Aldervane | Aric (Hold) | Ottoline (Grow) | Wall + economy |
| Brannock | Brenna (Hold) | Rook (Grow) | Bruiser + summoner |
| Vantry | Quill (Strike) | Isolde (Shape) | Carry + control |
| Thornwood | Mossa (Grow) | Hob (Hold) | Healer + wall |
| Elsmere | Ves (Shape) | Corvin (Strike) | Amplifier + artillery |

## 4. How each archetype uses blocking, light, fog and walls
| Archetype | Blocking | Light | Fog | Walls (systems thread) |
|---|---|---|---|---|
| Warden | Main job. Wide body plugs a lane; may fully block because HP runs out | Aura herds creatures off the lane edges | Stands in fog to farm Glow while blocking | **Plugs the one gap walls must leave open**: walls funnel, the Warden closes. This is the signature Hold play |
| Vanguard | Blocks 2, but wants to move to packs | Burn zones paint red for beam mixing | Burns fog fast (Fogforge) | Fights at wall choke points where splash hits most |
| Marksman | Doesn't block; must be guarded by towers or walls | Quill +range on lit tiles; Corvin +25% on light 2+ | Fog cuts damage 15% per density, so clear fog first | Stands behind walls; walls give safe lines of fire |
| Stalker | Doesn't block by choice; creatures ignore Sable in fog | Wants dark; light reveals her too | Lives in fog 2+ | Hunts creatures funneled by walls |
| Binder | Isolde's ice walls redirect instead of blocking | Ice wall tiles take the beam colour that passes through (blue ice + red beam = violet) | Freezing holds creatures in fog so towers burn it | **Temporary walls** that obey the same never-fully-close rule |
| Seer | Doesn't block | Marks and triangles make lit zones deadlier | Reveals hidden creatures (Veilers) | Marks the creatures that pile up at walls |
| Mender | Light block (1 tile) | Moss tiles = permanent light | Best Glow farmer | Heals the hero that plugs a wall gap |
| Caller | Hounds block 1 tile each; the pack can fully block (they have HP and fall) | Trails paint red | Hounds burn no fog (keeps the hero's aura special) | Hounds rally at wall gaps; a cheap plug that comes back |
| Lamplighter | Doesn't block | Lamp Posts = player-built light, extends herding and colour mixing | Posts burn fog for steady Glow | Posts go beside walls to light the funnel |

## 5. Counterplay (every hero has 2+ creature counters, every creature has 2+ hero answers)
| Creature | Hard on | Answered by |
|---|---|---|
| Mistling (crawler) | nobody | anyone; Vanguard and Caller farm them |
| Skitter (runner) | Corvin (outruns delay), Hob rooted (goes around) | Isolde (slow), Quill (pierce), Rook (hounds chase) |
| Shellback (armored) | Ottoline, Rook's hounds, Corvin mid-hits | Brenna (strip armor), Ves (marks) |
| Murkwing (flyer, snuffs light) | all blockers; snuffs Ottoline's posts | Quill, Corvin, Ves, Tobble's turret |
| Twinnie (splitter) | Wardens (2 bodies to block per kill) | Brenna and Corvin splash, Rook's trails |
| Veiler (hidden) | Marksman (can't see) | Sable, Ves (talent), Corvin's Constellation, Ottoline's posts (lit = visible) |
| Gloamhound (eats light) | Ottoline, Mossa moss tiles | Aric blind, Isolde freeze |
| Hushwyrm (burrows in fog) | Wardens (passes under), Isolde walls | Mossa and Brenna (burn fog), Ottoline posts |
| Mirefaced Colossus (immune to slow) | Isolde, Quill volley | Brenna, Ves, Hob rooted (it can't stop thorns) |

## 6. Randomness: swarms yes, heroes no
Aidan's call: RNG lives in the **enemy swarms**, not in heroes.
- **Hero kits are deterministic.** No crit chance, no proc chance, no random targets. (Quill's "first hit crits x2" talent is fine: it always happens.) This keeps ranked fair and replays exact.
- **Swarms should be random as input, not output** (Zhang et al.; Keith Burgun's view that randomness the player sees before deciding adds strategy, while randomness that decides the result after you act feels like luck). The 1-wave-ahead preview already does this. Suggestion to the systems thread: also preview the **gate** and the **elite**.
- **Heroes are the answer to a random swarm.** Towers are fixed, the hero moves. A random runner wave means Isolde slows, Rook rallies, Quill repositions. That is where skill shows.
- No paid rerolls of anything random (from `player-psychology.md`).

## 7. Ranked balance
- **Power budget:** every hero's base line sits near the same value of `sqrt(HP x DPS) x range factor` (melee 1.0, mid range 0.85, long range 0.7). Utility is paid for by lower HP or DPS. Proposed new heroes are set inside the band of the current 8.
- **Targets:** win rate 48-52% per hero in ranked; ban one if a hero has over 60% pick rate for 2 weeks or wins over 54%.
- **2v2 draft:** no duplicate hero on a team. Heroes are picked after the tower ban, in view of both teams (already in the spec).
- **Economy hero:** Ottoline is out of ranked for now (Aidan). In PvE her bonus gold is capped at 15 per wave (about 8% of a night's gold).
- **Caller cap:** hounds count as summons, not towers, and a hero can't have more than 4 bodies on the field.
- **Each kit has one decision a skilled player does better** (Hob: when to root; Corvin: leading shots; Isolde: wall angles; Rook: rally spots; Ottoline: invest vs defend). Raw stats can't buy those.

## 8. Inventory: builds per archetype (Aidan's note)
Inventory is where paying speeds things up and free players earn the same items through progression (systems thread designs the store and drop sources). Ranked stays on the fixed kit. The idea here: **items change how a hero plays, not just how hard it hits**, so a whale gets more options sooner, but a free player with the right build can still beat them.

Current gear (`heroes.json`): weapon (Keeper Spear, Ember Blade, Lens Bow), charm (Moss Charm, Star Charm, Ward Charm), lantern (Brass Lantern, Glow Lantern, House Lantern).

| Archetype | Suggested build | Proposed new items (ideas for the systems thread) |
|---|---|---|
| Warden | Keeper Spear, Moss Charm (HP), Brass Lantern (bigger herding aura) | **Bulwark Plate** (charm): +1 body width. **Taunt Bell** (weapon): blocked creatures can't target others |
| Vanguard | Ember Blade, Ward Charm (faster respawn, so dive more), House Lantern | **Leaping Boots** (charm): -20% active cooldown |
| Marksman | Lens Bow, Star Charm (faster ult), House Lantern | **Long Lens** (lantern): +25% damage vs creatures 4+ tiles away |
| Stalker | Ember Blade, Ward Charm, Glow Lantern | **Hush Cloak** (charm): stay unseen 2 s after leaving fog |
| Binder | Lens Bow, Star Charm, Brass Lantern | **Frost Prism** (lantern): control lasts +0.5 s |
| Seer | Lens Bow, Star Charm, House Lantern | **Oracle's Eye** (charm): marks last +2 s |
| Mender | Lens Bow, Moss Charm, Glow Lantern | **Kinship Locket** (charm): heals spill over to a co-op ally's hero |
| Caller | Keeper Spear, Moss Charm (hounds share 50% of it), Brass Lantern | **Pack Collar** (charm): summons +25% HP |
| Lamplighter | Lens Bow, Star Charm, Glow Lantern | **Lamp Kit** (lantern): +1 Lamp Post (max 4) |

Rules I'd keep: items are **fixed stats, no random rolls** (already the rule); every item is **earnable for free**; paid speeds the craft, never sells the only copy; ranked uses the **fixed ranked kit** per hero.

## 9. Release plan (Aidan: release heroes 1 by 1)
**Launch:** the 5 House starters (Aric, Brenna, Quill, Mossa, Ves) plus Maren (Act 1 finale reward). That covers Hold, Strike, Shape and Grow from day 1.
**Then one new hero each season (42 days), as the season hero** (free pass tier 40, early with gems in week 1). The hero joins the ranked pool 4 weeks after it can be earned for free.

| Season | Hero | Why this order |
|---|---|---|
| 1 | Rook (red summoner) | Adds a new type (summoner), easy to read, big "pack" fantasy for marketing |
| 2 | Isolde (blue controller) | Shows off the new walls system; gives hard-mode players a skill hero |
| 3 | Tobble (neutral builder) | Workshop 6 unlock lands around here for most players |
| 4 | Hob (green rooted wall) | A second wall once players know blocking well |
| 5 | Sable (neutral assassin) | Act 2 story release; Veilers and elites are common by then |
| 6 | Corvin (violet artillery) | Hardest aim hero, for the experienced ranked crowd |
| 7 | Ottoline (gold economy) | Last; PvE only (out of ranked for now) |

Each House gets its second hero spread across the year, so no House waits more than ~7 months. Swap order freely; the only fixed rule is "earnable free before ranked".

## 10. Decided: economy hero out of ranked
Aidan (14 Dec 2026): Ottoline is **banned from ranked for now**. She stays in all PvE modes. Revisit once there is PvE data on how much her extra gold snowballs.

## Sources
- [Šajinović & Bodroža 2024, LoL role preference and personality](https://doaj.org/article/5e07ea4295f54b3ebda5d0d622eb3353)
- [Wang, Sapienza, Culotta, Ferrara, Personality and Behavior in Role-based Online Games](https://arxiv.org/pdf/1905.08418)
- [Quantic Foundry, Gamer Motivation Model](https://quanticfoundry.com/2015/07/20/how-we-developed-the-gamer-motivation-profile-v2/)
- [BrainHex (Nacke, Bateman, Mandryk 2011)](https://www.doi.org/10.1007/978-3-642-24500-8_31)
- [Zhang et al., Input-output randomness in collectable card games](https://arxiv.org/pdf/2107.08437)
- [Randomness and game design (Game Developer)](https://gamedeveloper.com/design/randomness-and-game-design)
- [Pillars of Hero Design](https://docs.google.com/presentation/d/1D1pWJy1TPM4ghzWA4f2tpVzMIW3yK5dc2aeJgYk1LT8/htmlpresent)
- [Overwatch dev AMA on hero balance](https://overwatch.blizzard.com/en-us/news/23746965/)
- [Dota 2 pseudo-random distribution](https://liquipedia.net/dota2/Random_Number_Generation)
- Bartle (1996) "Hearts, Clubs, Diamonds, Spades"; Yee (2006) "Motivations for play in online games", CyberPsychology & Behavior 9(6).
