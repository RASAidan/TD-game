# Lanternfall V1: design decisions (2026-12-15, build 0.9.0)

Alisa asked for the open design items to be decided and built ("you build"). Each answer below is **built into the game** unless it says otherwise. Every one can be changed later, and each says where. Numbers are provisional until real players have tried them. The sim is a guide, not a forecast (see `V1-DIFFICULTY-TEST-PLAN.md`).

Sources: `plan/24-GAP-LIST.md` (P0/P1 gaps), `plan/HANDOVER-PLANNING-2026-12-15.md` section 4, `plan/ART-60-FIRST-PASS-SPECS.md` section 9, `plan/DES-20-WAVES-1-5.md`, `plan/15-MONETISATION-RETENTION.md` section 7, `V1-DEV-HANDOVER.md`.

## Decided and built

| # | Question | Decision | Why | Change it in |
|---|---|---|---|---|
| D1 | Enemy HP baseline: master 60/40/200/1200 or Config 100/55/420/4000 (gap P0 #1) | **Keep the Config HP.** | Aidan's own playtest said Normal solo was "kinda easy" with Config HP. Master HP is about 1.7x easier still. | `Config.ENEMIES[*].hp` |
| D2 | Use the authored waves 1-5 sheet (gap P1 #10) | **On.** Waves 1-5 now follow DES-20 exactly: spawn times, live-enemy caps, authored bursts (waves 2, 3, 5), wave 4 = 4 Shellbacks alone, prep 30/20/20/20/35 s. The Director never touches these waves. Waves 6-10 stay on `Config.WAVES`. | It is the designed teach-and-hold stretch, with the Shellback lesson in wave 4. In the sim (20 seeds, solo), waves 1-2 leak less than the old waves (0.2 vs 1.9 and 0.0 vs 4.0 average leaks), because spawns are spread out. | `Config.WAVE_SHEET.enabled` (false = old waves 1-5) |
| D3 | Match length: 13-18 min target vs 5-10 min phone sessions (P0 #2) | **Keep 10 waves** (a locked V1 rule). Estimate, not measured: about 13-15 min. | Changing the wave count breaks a locked rule. `Telemetry` records real match length, so measure it before changing anything. | `Config.MODES.Normal.waves`, prep times in `Config.WAVE_SHEET` / `MATCH.prepSeconds` |
| D4 | Match format: 10, 15 or 100 waves (P0 #3) | **Normal 10 waves at launch; Endless (100) as a separate mode the host picks.** Already DECIDED by Aidan; recorded here. | | `Config.MODES`, `DEFAULT_MODE` |
| D5 | Brute armour (P0 #5) | **4, cracking to 2 at 50% HP.** DECIDED by Aidan; built in 0.8.0. | | `Config.ENEMIES.Brute.crack` |
| D6 | Wave 10 escort is bigger than DES-21 allows (P1 #6) | **Keep it as a finale exception** (boss + 4 Shellbacks + 16 Mistlings). | Normal was found easy, and the last wave should be the peak. | `Config.WAVES[10]` |
| D7 | Waves 6-10 sheet (P1 #6) | **Keep the `Config.WAVES` groups.** The fast Skitter rushes in waves 6, 8 and 9 count as bursts and get the 3 s warning. | They are already playtested by Aidan. A new sheet would need its own sim first. | `Config.WAVES`, `Config.BURST` |
| D8 | Tower number sheet (DES-10, P1 #7) | **`Config.TOWERS` + `Config.PERKS` are the sheet.** Marksman 150 cost/30 dmg/1.4 s, Rapid Volley 150/9/0.35 s, Demolisher 200/60 splash 6, Cluster Shot 200/28 splash 11, Deep Freeze 175/45% slow, Frost Mark 175/+20% mark. Lv2-3 = a perk pick (18 perks). | It is what Aidan has been playing. | `Config.TOWERS`, `Config.PERKS`, `Config.UPGRADE` |
| D9 | Draft pool (DES-40, P1 #7) | **The 12 options in `Config.DRAFT`**, every one a trade-off, 3 offered after waves 3/6/9. | | `Config.DRAFT` |
| D10 | Old Cragmaw boss design (P1 #12) | **Keep the 3 phases already built:** war drums (Bash to silence), shield from the front, then the Siege Breaker with a 3 s telegraph. 4000 HP, armour 6, always 1x speed. It must be beatable with no Second Wind. | It already has counterplay for the hero in every phase. | `Config.BOSS`, `Config.ENEMIES.SiegeWarden` |
| D11 | Royal Treasury 7-claim vs the "no login streak" rule (P1 #13) | **Resolved: Daily Spin**, one per UTC day. Nothing resets or is lost for missing a day. | Matches the rule; Aidan already switched to the spin. | `Config.WHEEL` |
| D12 | Second Wind numbers (plan 15 section 7) | **Built, earned only.** Cap 3. Earned for the first win at each difficulty, the first flawless win, then every 20th win (about 1 per 15-25 matches for a regular player). A holder brings it from the lobby. If the team runs out of cores on a boss wave, it is used once and 3 cores come back. One per team per match. **Not for sale in V1** (soft launch is free). | Matches the owner's rules: ultra rare, milestones only, never offered after a defeat, the boss stays beatable without it. | `Config.SECOND_WIND` |
| D13 | Rematch: should "everyone ready" start without the host? (ART-60 Q2) | **No. The host starts.** Others tap Ready, and the host sees "2/3 ready". | Keeps the locked "host runs the match" rule. | `MatchService` "ready" request |
| D14 | Shellback name card: first 3 matches or only the first? (ART-60 Q3) | **First 3 matches** that have a Shellback, then the sound cue only. | | `Config.INTRO.cards` |
| D15 | Hard / Nightmare tiers (P1 #15) | **Not offered at launch.** Players get Normal + Endless + the voluntary Wave Dare for extra challenge. | Tiers need Normal data first (test plan). | `Config.DIFFICULTY`, `MATCH_DIFFICULTY` |
| D16 | Gilded enemy vs the "exactly 4 enemies" rule | **Keep it.** It is a gold variant of the same 4 enemies, not a new enemy. | It adds a chase moment and no new rules to learn. | `Config.FUN.gilded.enabled` |
| D17 | Phone performance | **Effect budget per client:** at most 40 beams, 12 hit numbers and 10 bursts per second. Extra cosmetic effects are skipped. Warnings, toasts and kill cash are never dropped. Gameplay is identical on every device. | Handover rule: only client cost drops. | `Config.FX_BUDGET` |
| D18 | Accessibility (gap P2 #24) | **Reduce effects and Vibration toggles** in the match Settings. Every warning works with the sound off. No flashing above 2 per second. | | `Config.UI`, Settings button |

## Decided, not built (needs art, sound or later phases)
- **Colour-blind cue for House colours** (ART-60 Q2): beam pattern per House (solid, dashed, double, wavy, dotted). Houses are not in Phase 1 matches, so this waits for Phase 2.
- **Last-stand music** (ART-64): there is no music in the game yet. When music lands, crossfade to drums + one lantern motif at 2 cores or fewer. The glow is already built.
- **Cosmetics** (banners, saddles, trails): wait for art. One palette table, 4 colour slots, never the House colours.
- **Shop, Zebra/Lion paid mounts, buying Second Wind:** after the free soft launch (Aidan's decision).

## Still needs Aidan or Alisa (cannot be decided from the repo)
1. **Resources 4 and 5.** The planning session recorded Aidan's decision as "Iron and Renown, battle-only". The code has had wood, stone, iron, gold and **food** since 0.4 (the Farm makes food). Switching food to Renown changes the Farm, saves and the economy sim. Which one is right?
2. Publish both places, set `Config.PLACES`, turn on API access.
3. Upload a logo, a burst horn, Shellback plate sounds, enemy head icons and music.
4. Pick the two test devices (a low-end phone and an entry tablet), and check the 44 px and safe-area layout on them.
5. Roblox age questionnaire, store page, thumbnail.
