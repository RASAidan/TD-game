# Pacing R&D: lessons from Warcraft 3 / StarCraft 2 custom TD maps (Dec 2026)
Companion to `research.md` and `product-plan.md`. Items marked *(from memory)* are well-known community knowledge that I couldn't confirm with a source this time; treat them as approximate.

## 1. What the classic maps did
| Map | Core idea | Pacing and economy | Why it lasted |
|---|---|---|---|
| **Wintermaul** (WC3) | Up to ~8–9 players, each lane feeds into one shared exit. Mazing (building walls of towers to lengthen the path) is a must | Shared bounty: every kill pays all players. Creep armor rotates by level (each attack type does 2x to one armor, 0.5x to another) | Co-op where one weak player hurts everyone; mazing skill; armor cycle forces mixed towers |
| **Element TD** (WC3, then standalone) | 6 elements, 42 towers. You pick elements over time and combine them into dual/triple towers | **Interest on banked gold** with a visible timer. Selling refunds 100% in co-op, so experts sell and rebuild around the interest tick. Element picks at set waves *(about every 5 waves, ~60 waves; from memory)* | The order of picks makes each game different; save vs spend tension; many modes (endless, random, fast, ranked) |
| **Legion TD** (WC3, then Legion TD 2) | Over 1M players. 2 teams of 4, each defending a lane in front of their **king**. Fighters in formation, not towers | Gold buys fighters and **workers** (a worker costs 50 gold and gives 1 mythium every 10 s). Mythium buys **mercenaries you send** to the enemy lane, and sending raises your income. Leaked creeps go on to hit the king. *About 20+ waves, ~25–35 min matches (from memory)* | "Low micro, high macro": no reflexes, all decisions and math, so it's easy to teach. Every wave asks one question: defend, invest or attack? |
| **Squadron TD** (SC2) | 2 teams of 4, Legion-style | Gas buys units; **units bought add to income**, paid out at round end. Harvesters cost 50 minerals (max 31). Round ends only when both teams clear their creeps. 31 waves (+6 hard extended waves). Options: hide enemy builds, cap stored gas | Investing vs defending each round; modes let the community tune difficulty |

**Sources:** https://www.pcgamer.com/element-td-2-is-an-artifact-from-the-golden-age-of-tower-defense , https://en.wikipedia.org/wiki/Legion_TD , https://legiontd2.wiki.gg/wiki/Worker , https://pcgamer.com/legion-td-2s-creators-on-the-return-of-a-classic-warcraft-custom-game , https://www.gameskinny.com/tips/a-new-breed-of-tower-defense-squadron-td-part-1/ , https://www.gameskinny.com/?p=2892 , https://news.softpedia.com/news/Wintermaul-Redux-149818.shtml

## 2. Patterns that made them replayable
1. **One clear economic question every wave.** Spend now (survive), invest (workers, interest, income) or attack (sends). Pure TD has only the first; the best maps always had a second.
2. **Interest and income turn waves into a clock.** Players watch the timer and plan around it. This is the "game time" feel.
3. **Choices that stack over a match.** Element order, which mercenaries you send, what you invest in. Two games never play the same.
4. **Armor/attack-type wheels** stop one tower from winning everything.
5. **Leaks don't end the game instantly.** Lives or a king with HP, so a mistake costs you but you can recover.
6. **Bosses on a fixed rhythm** (e.g. every 10 waves) mark progress and test the whole build.
7. **Co-op with shared stakes** (shared lives, shared bounty) and **versus by sending creeps**, never by attacking towers directly.
8. **Modes and options** (extended, harder early waves, hidden builds, endless) let the community choose its own difficulty and length.
9. **Low micro, high macro**: the skill is deciding, not clicking fast. Fits mobile well.

## 3. What to change for 2026 casual players
- Classic matches ran 30–60 min. Mobile and web players want **5–10 min runs**; Roblox players accept longer co-op sessions (~30 min average in the top TD game).
- Long builds and no pausing don't fit a phone. Use auto-start with a short countdown, a speed-up button and pause in solo.

## 4. Recommendations for Lanternfall
**Run length**
- **Standard night:** 15 waves, about **8 minutes** at normal speed (~5 min at 2x). Fits a break or bus ride.
- **Quick night (daily challenge):** 8 waves, ~4 min.
- **Endless "Long Night":** no wave cap, for records and leaderboards.
- **Later co-op/versus:** 20 waves, ~15 min, closer to the classic feel.

**Wave rhythm**
- Build phase: 15 s countdown (skippable, "call wave early" gives bonus gold). First build phase 30 s.
- Waves last ~20–30 s. Next wave can arrive while the last is ending once players are strong.
- **Boss every 5th wave**, a **Dusk Lord** big boss at the final wave.
- **Creature type wheel:** each wave leans to one type (armored, fast, flying, hidden-in-fog, splitter), shown one wave ahead so players can prepare.

**Economy (the "invest or survive" question)**
- **Gold** from kills and a base wave bonus.
- **Lantern Oil (interest):** at the end of each wave, earn 5% of banked gold (cap 50). Saving is strong but risky.
- **Wick-keepers (workers):** spend 50 gold on a keeper that adds gold each wave. Cap ~8 per run.
- **Sell refunds 100% during the build phase, 70% during a wave,** so rebuilding between waves is a real skill (borrowed from Element TD).
- **Light mixing = element picks:** at waves 3, 6, 9 and 12, choose a new light color. Order decides which combo towers you can make. This merges the roguelike 1-of-3 pick with Element TD's element order.

**Difficulty curve**
- Waves 1–4: teach. Each wave introduces one thing.
- Waves 5–10: pressure. Mixed types; the first boss checks your build.
- Waves 11–15: test. All types together, and fog gets thicker so coverage matters.
- **Lives, not instant loss:** 20 lives in standard; bosses take 5. A rewarded ad or gems restore 5 lives once per run (monetization hook).
- **Night tiers 1–10** per map (like the classic difficulty options). Higher tiers give more rewards and tower shards.

**Co-op and versus (phase 3+, mainly Roblox and web)**
- **Co-op (2–4 players):** each player has a lane that merges into the village gate; **shared lives and shared kill gold** (Wintermaul).
- **Versus "Fog Sending" (2v2):** spend gold to send extra fog creatures into the enemy lanes, and each send raises your gold per wave (Legion/Squadron). The village lantern has HP like a king.
- Keep monetization fair in versus: ranked versus uses **level-capped towers** so paying can't decide matches. Pay-to-win stays in solo and co-op PvE, which fits the earlier research.

## 5. Changes to the product plan
- MVP adds: interest ("Lantern Oil"), wick-keepers, light picks at waves 3/6/9/12, bosses every 5 waves, 20 lives, 15-wave nights.
- Prototype test: does "save, invest or build" feel tense within 8 minutes?
- KPI: median run length between 6–10 min; ≥60% of starts reach wave 10.
