# Product plan: tower defense line
Working title: **Lanternfall** (placeholder; check trademarks before launch). Dec 2026.
Research behind this: `research.md`. Platform details: `..\launch-plan.md` (still valid).

## 1. Vision
- **One line:** defend a lantern-lit village from creatures of the night fog. Place light towers, chain their beams, and survive until dawn.
- **Experiment goal:** same as before. Ship a free game fast and prove players will pay to get stronger and progress faster.
- **Our own hook:** light is the mechanic. Towers push back fog; overlapping beams of different colors combine into new effects (e.g. red + blue = slowing purple). Creatures hide in fog, so placement is a light-coverage puzzle.
- **Not:** a copy of any existing TD game. Original name, setting, characters, art, sounds and maps.

## 2. Target players
- **Main:** casual players 10–30 on web and phone, 5–10 min runs.
- **Payers:** collectors and progress-chasers who want the best towers and to clear hard nights faster.
- **Free players:** most of the audience; earn through play and optional ads.

## 3. Core loop
1. Pick a map (a "night") and bring 4 towers from your collection.
2. Build phase: place and upgrade towers with gold.
3. Wave phase: fog creatures attack; light reveals and damages them.
4. Between waves: pick 1 of 3 random run upgrades (roguelike).
5. Survive to dawn: earn coins, tower shards and stars.
6. Meta: level up towers, unlock new ones, then try harder nights.

## 4. MVP scope (first playable build)
**In**
- Grid map with a fixed path, 15-wave nights (~8 min), speed-up button, 20 lives. Pacing details in `pacing.md`.
- Economy: gold, interest ("Lantern Oil"), wick-keepers (workers), 100% sell refund between waves.
- Light color picks at waves 3/6/9/12; boss every 5 waves.
- 6 towers: Beacon (single target), Flare (splash), Prism (slow/color mix), Spark Coil (chain), Sunburst (anti-armor), Bellows (pushes fog/clears hidden).
- 6 enemies: crawler, runner, armored, flyer, splitter, boss.
- Light-mixing combos (3 combos).
- 1–3 run-upgrade picks between waves (about 20 upgrades).
- 1 world (Hollow Village) with 5 maps; endless mode on map 5.
- Meta: tower levels with coins + shards, 3-star ratings.
- Simple home village (Oil Press, workshop, Lighthouse level) with upgrade timers. Social and art plans in `community-retention.md`.
- Mock shop (no real payments) with tap tracking. Saves locally.

**Out (later)**
Accounts, real payments, real ads, co-op, leaderboards, events, more worlds.

## 5. Release phases
| Phase | What ships | Goal | Time |
|---|---|---|---|
| 0. Prototype | 1 map, 3 towers, 3 enemies, light/fog | Is placing light fun? 5–10 testers | Week 1 |
| 1. MVP | Full MVP scope, mock shop | Fun for 15 minutes? Shop opens? | Weeks 2–3 |
| 2. Web soft launch | CrazyGames Basic Launch, then rewarded ads + GameDistribution | Real D1/D7 and ad revenue | Weeks 4–6 |
| 3. Live ops | New tower monthly, weekend events, endless leaderboard, battle pass, 2–4 player co-op, 2v2 Fog Sending versus (level-capped), accounts, Lantern Guilds, weekly Guild Siege, async Fog Raids | Retention and revenue per player | Months 2–3 |
| 4. Expansion | Android, then iOS. Roblox rebuild with co-op (TD is a top Roblox genre) | Scale what works | Month 3+ |

## 6. Monetization catalog (rough prices)
| Item | Price | What it gives |
|---|---|---|
| Rewarded ad | Free | Revive with lives, 2x coins, reroll upgrade picks |
| Coin pack S / M / L | $0.99 / $4.99 / $9.99 | Coins for tower levels |
| Gem pack S / M / L | $1.99 / $4.99 / $19.99 | Premium currency |
| Starter pack (one time) | $1.99 | Coins, gems, an extra tower |
| New tower early access | $4.99 or gems | Get it now; earnable by play after ~4 weeks |
| Tower shard bundle | $2.99 | Fixed shards for a chosen tower (no randomness) |
| VIP pass | $4.99/month | 2x coins, no ads, extra upgrade pick per run, daily gems |
| Battle pass (season) | $4.99 | Season rewards track, exclusive skins |
| Run boosts | Gems | Start with extra gold, extra lives, 4-pick upgrades |
| Skins | $0.99–$2.99 | Lantern colors, beam effects |

**Rules:** no random loot boxes. Ads always optional. No level that can't be cleared free; paying makes it faster.

## 7. KPIs and gates
| Gate | Measure | Go if |
|---|---|---|
| After prototype | Testers replay without being asked | Most do |
| After MVP | Session length, shop open rate | ≥10 min, ≥30% open shop |
| After MVP | Run length, how far runs get | Median run 6–10 min; ≥60% of starts reach wave 10 |
| After soft launch | D1 / D7 retention | ≥35% / ≥12% |
| After soft launch | Payers, revenue per daily player | ≥2% pay, rising weekly |
| After live ops | Guild join rate, D30 | ≥40% in a guild by D7; D30 ≥8% |
| Before expansion | Value per player vs cost to get one | Value > cost |

**No-go:** if a gate fails twice after fixes, stop or pivot rather than add content.

## 8. Risks
| Risk | Mitigation |
|---|---|
| Light/fog idea is confusing | Prototype tests it first; fall back to plain range towers |
| Pay-to-win wall drives players away | Tune free curve first; sell speed, not access |
| Looks like existing TD games | Own setting, name and light mechanic; trademark check |
| Crowded genre | Stand out with light mixing and roguelike picks; short runs |
| Web IAP limited (CrazyGames invite-only) | Earn from ads on web; real IAP on mobile/Roblox |
| Roblox needs a 3D rebuild | Only after web/mobile prove the loop |
