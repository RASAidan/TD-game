# Tower defense: player research (Dec 2026)
Replaces the hill-driving concept. Platform and monetization research in `..\launch-plan.md` and `..\research-plan.md` still applies.

## 1. The genre is big, with three markets
- **Roblox:** one of the biggest genres, with roughly 150K players online at once across TD games. Leaders: Anime Vanguards (~54K concurrent, 1.8B visits, ~32 min sessions), All Star Tower Defense (7.7B visits), Toilet Tower Defense, Tower Defense Simulator.
  - https://rowatcher.com/news/tower-defense-is-thriving-on-roblox-inside-the-genre-s-renaissance
- **Mobile:** top earners are hybrid "roguelike TD" games (Kingdom Guard, Watcher of Realms, Raid Rush, Wittle Defender, Galaxy Defense), each making ~$130K–$265K a week in US iOS alone at peak.
  - https://sensortower.com/blog/2025-q4-ios-top-5-tower-defense-games-revenue-us-6012932d241bc16eb85e0db8
- **Web/PC:** classic premium TD (e.g. the balloon-popping leader) sells on depth and no pay-to-win; web portals have many small free TD games.
- **Numbers vs other casual genres:** TD sessions are about twice as long as idle or platformer games, and revenue per payer and per daily player is higher.
  - https://gameanalytics.com/blog/metrics-behind-successful-tower-defense-games/

## 2. What makes TD fun
- **A placement puzzle:** where you put a tower and which one you pick must clearly matter. If placement doesn't matter, the game feels passive.
- **Distinct tower roles:** single target, splash, slow, anti-armor, anti-air, support/buff. Fun comes from combos between them.
- **Enemies that counter strategies:** armored, fast, flying, splitting, shielded, bosses. Forces players to mix towers instead of spamming one.
- **Rhythm:** a short build phase, then an assault wave that ramps up. Downtime between waves to rethink.
- **Scarce gold:** each wave is a trade-off (new tower vs upgrade).
- **Upgrade paths:** branching upgrades per tower are a big part of the hook.
- **Speed-up button and short levels** for mobile (3–8 min).
  - https://bugnet.io/blog/how-to-design-a-tower-defense-game

## 3. What players want now (trends)
- **Roguelike runs:** pick 1 of 3 random upgrades between waves, so every run is different. This is what the top mobile TD games share.
- **Collecting heroes/units** and levelling them up (the main spending hook on Roblox and mobile).
- **Frequent updates:** a new tower or unit about monthly, limited-time events, battle pass.
- **Co-op:** on Roblox, playing with friends is a major draw.
- **Endless / infinite mode** for top players to chase records.

## 4. What players hate
- **Pay-to-win walls:** forced to pay to pass mid-game levels (top complaint for mobile roguelike TD).
- **Ads:** forced ads, ads that freeze the game, expensive "no ads".
- **Luck-based power gaps:** gacha pulls deciding who is strong; time-limited units you can never get again.
- **Grind:** slow middle game where power stops growing.
  - https://marlvel.ai/apps/wittle-defender/reviews
  - https://dungeonpath.com/posts/pillar/roblox-tower-defense-games-compared/

## 5. What this means for our pay-to-win game
- TD fits pay-to-win well: it is **PvE**, so paying makes *you* stronger without beating a free player head to head (the main backlash in the driving research).
- **Sell power and speed:** stronger towers/heroes, upgrade skips, extra lives, run boosts. Keep every tower earnable by play.
- **Avoid a hard wall:** a soft difficulty curve, with paying making it faster, not possible.
- **No random loot boxes:** restricted in several countries (see launch plan). Use fixed-price packs and shard progress, and show exactly what you get.
- **Sell new towers first, then make them earnable** after a few weeks (works as a paid playtest).
- **Ads optional only,** rewarded (revive, 2x gold, extra pick).
- **Roblox matters more than for driving:** TD is a top Roblox genre. Still start on web for speed, but move Roblox earlier if the web build retains.
