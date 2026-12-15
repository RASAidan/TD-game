# Lanternfall V1 - Developer Handover

Date: 2026-12-15. Owner: Aidan (RAS.Labs). Repo: https://github.com/RASAidan/TD-game (local `D:\game\tower-defense`, all V1 code in `v1/`).
Roblox medieval kingdom + tower defence. Specs: "V1 Master Handover" and "Daily Rewards & Kingdom Economy handout" (owner holds the originals; summarised in `V1-PLAN.md`, `AUDIT-V1.md`).

**Git state:** last pushed commit is `7f6ef47`. Everything after it is LOCAL and UNCOMMITTED, because the owner said "we don't commit anything yet". Do not commit or push until the owner says so. Never `git add -A` (the repo root contains owner-private files, `FREELANCER-BRIEF.*` is gitignored); stage only `v1/` and the docs you created. Commit trailer used so far: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## 1. What the game is (locked V1 decisions, do not change)
- Two places: **Kingdom** (persistent town, menu, economy) and **Battle** (reserved server, the match). Players move Kingdom -> Battle via teleport with a ticket, and back.
- Max 4 players. 10 waves (~17 min). Host leaves = match ends. Non-host who disconnects can rejoin within 90 s.
- Exactly 4 enemies: Grunt, Runner, Brute, Siege Warden (boss, always normal speed 1x).
- 3 tower families x 2 specs: Archer (Marksman, Rapid Volley), Siege (Demolisher, Cluster Shot), Frost (Deep Freeze, Frost Mark).
- Hero + War Horse only mount. Rally Standard is the only NPC. Hero can stand on the lane as a "wall" (blocks, takes damage).
- Team draft after waves 3/6/9: 3 options of 12, 15 s, majority vote, deterministic tie-break.
- Wave Director: bounded +/-5% adjustment between waves, with fallback to fixed templates (`Config.DIRECTOR.enabled=false`).
- Core Recovery: 10 cores; leaking enemies can steal a core (max 2 carriers, 45 s to recover).
- Server authority for everything gameplay and economy. All tuning numbers live in `shared/Config.luau` and are PROVISIONAL unless commented owner-locked. No paid advantages, no Robux-linked rewards. No V2+ features.

## 2. How to build, run, check
```
cd D:\game\tower-defense\v1
python tools/build_place.py          # writes Battle.rbxlx and Kingdom.rbxlx from src/
```
There is no Rojo; `tools/build_place.py` is a custom generator. Layout mapping: `src/shared` -> ReplicatedStorage/V1; `src/server` -> ServerScriptService/V1Server; `src/client` -> StarterPlayerScripts/V1Client. `.server.luau` = Script, `.client.luau` = LocalScript, anything else = ModuleScript. Kingdom place gets `src/kingdom/*` plus a subset of server modules (ProfileService, KingdomService, TreasuryService, HandoffService, DebugLog) and DebugOverlay.
- Open the .rbxlx in Studio, press Play. **Close Studio fully before reopening a rebuilt file**: Studio kept showing a stale copy and Start Match appeared dead until it was reopened.
- Syntax check: `D:\game\luau-tool\luau-compile.exe --text <file>`; lint: `luau-analyze.exe` (Roblox globals show as "Unknown global", ignore those). Both installed by the owner's approval.
- Studio-only debugging aids: `DebugLog` mirrors server errors to `ReplicatedStorage.V1DebugServer`; `DebugOverlay` shows a red box bottom-left; `Main.server` sends a "SERVER ERROR" toast on failed requests; `ProfileService` gives 1000 of each resource when the DataStore is unavailable in Studio (never outside Studio).
- Studio Output is not visible to the previous agent; use the overlay or ask the user for Output text.

## 3. Repo map (`v1/`)
Server (Battle): `Main.server` (wiring, remote rate limit, Scheduler registration), `Scheduler` (central Heartbeat, fixed rates), `MatchService` (state machine + `Match.request` dispatcher + HUD broadcast), `Arena` (ground, lane, obstacles, spawn pad, gate), `EnemyService` (spawn, move along `ROUTE`, damage, carriers), `TowerService` (placement validation, targeting, attacks, upgrade/sell, disruption), `HeroService` (modes Mobile/Wall, auto-attack, bash, horse, cooldowns), `NPCService` (Rally Standard), `CoreService`, `DraftService`, `Modifiers` (draft effects), `BossService` (Warden), `Telemetry`, `RejoinService`, `HandoffService`, `DebugLog`, `ProfileService`, `TreasuryService`, `KingdomService`.
Client (Battle): `Main.client` (input, placement ghost, remote handlers, Fx), `Hud`, `HeroControls`, `CameraController` (third person default; Tab/ButtonY toggles tactical map camera; right-mouse/touch drag pan, wheel zoom), `Juice` (HP billboards, kill pops, bursts), `DebugOverlay`.
Kingdom: `src/kingdom/server/KingdomMain.server.luau`, `src/kingdom/client/KingdomMain.client.luau`.
Shared: `Config` (all tuning), `Net` (creates/gets remotes `Request`, `State`, `Fx` in `ReplicatedStorage/V1Remotes`), `Placement` (shared validity check used by ghost AND server), `Route`.
Docs (repo root): `V1-STATUS.md`, `V1-PLAN.md`, `AUDIT-V1.md`, `V1-FUTURE-TRADING-COOP.md`, `V1-HANDOUT-NOW.md`, `SIM-REPORT.md`, `V1-DIFFICULTY-TEST-PLAN.md`, `reports/Tower defense difficulty tuning methods.md` (+ notes in `research_notes/`), this file.
Tools (`v1/tools/`): `run_sim.py` runs `sim.luau` against the real `Config.luau` with `D:\game\luau-tool\luau.exe`; `econ.luau` Kingdom economy sim; `_config_sim.luau` / `_n.luau` are helper/scratch files.

## 4. Architecture rules to keep
- **Server authority.** Client sends intents only (`Request` remote, a table with `type`), server validates everything. Per-player rate limit `Config.MATCH.requestMinInterval` (0.08 s). Client only does camera, input, UI, previews, FX.
- **Request types** handled in `Match.request`: `start`, `nextWave`, `vote`, `setSpeed`, `place`, `upgrade`, `sell`, `target`, `attack/bash/cry/mode/mount/charge` (hero), `leave`, `restart`. Hero requests are refused for skills listed in `Config.HERO.disabled`.
- **State push:** `Match.broadcast` at 5 Hz -> `State` remote (phase, wave, cash, cores, carriers, enemies, timeLeft, speed, hostId, draft, results...). `Hud:setState` renders it. `Fx` remote: "toast", "pop", "telegraph", "shot", "charge", etc.
- **Scheduler rates** (Config.SCHED): enemies + match 20 Hz; towers, hero, boss, NPC 8 Hz; HUD 5 Hz. Everything runs off one Heartbeat, no per-entity loops.
- **Match phases:** Lobby -> Preparation -> WaveActive -> (Draft on waves 3/6/9) -> ... -> Victory | Defeat. Boss wave forces 1x and locks the speed button. `end_` defers enemy clearing via `s.clearEnemies` (clearing inside the tick corrupted the loop earlier; do not "simplify" that).
- **Economy single door:** `Profile.apply(userId, delta, reason, txId)` - idempotent by txId, never negative, journals a ledger (last 100) and txIds (last 200). All resource changes (battle rewards, treasury claim, kingdom build, production) must go through it. Never write `profile.resources` directly. See `V1-FUTURE-TRADING-COOP.md` for why (future trading/co-op without a rebuild).
- **Profile persistence:** DataStore `V1Profiles`, key `p_<userId>`, session lock via UpdateAsync (120 s lock timeout), retry with backoff, in-memory temporary fallback (the Kingdom shows "Saving unavailable: progress will not be kept"). Schema version `SCHEMA=1`; `load` migrates by filling missing fields. Match summaries go to DataStore `V1MatchSummaries` (idempotent by matchId) and a `[V1Telemetry]` JSON log line.
- **Rewards:** server grants after a valid result only. One Battle Reward Unit (BRU) = one completed Normal battle (`Config.BRU`); loss pays `PARTIAL_REWARD` 25%; abandoned (host left) pays 0; per-tier table `Config.DIFFICULTY[tier] = {reward, hp, startCash}` (reward scales BRU; hp and startCash are read by `MatchService` at match start). `MATCH_DIFFICULTY` stays "Normal"; Hard/Nightmare are untested candidates, not offered to players (see section 9).
- **Kingdom economy** (`KingdomService`): 7 buildings (`Config.BUILDINGS`, handout section 6.1 costs), offline production settled on join/leave, capped at 8 h (`PRODUCTION.offlineCapHours`), storage cap from `STORAGE` + Housing level, fractional carry stored in `kingdom.frac`. `snapshot()` is what the client panel shows. Upgrade cost grows x1.5 per level (`COST_GROWTH`).
- **Royal Treasury** (`TreasuryService`): 7 fixed daily claims, one per UTC day, missed days never reset; rolls back and removes the txId if the save fails so it can retry.
- **Handoff / Rejoin:** skeletons. `HandoffService` builds a ticket `{matchId, hostUserId, partyUserIds, createdAt, version=1}`, `sendToBattle` reserves a server and teleports, `returnToKingdom` exists; all disabled while `Config.PLACES.enabled=false` / ids are 0. `RejoinService` holds a non-host slot 90 s; `HeroService.saved` carries cooldowns across rejoin.

## 5. Current status (verified vs not)
**Seen working in Studio (2026-12-15):** Battle loads; Start Match -> Preparation timer -> wave 1 spawns 6 enemies; HUD (three stat pills + context hint line + tower bar + camera button); tower selection and placement ghost; speed button; tactical camera; hero HP label; Kingdom main menu, My Kingdom town with 7 pads, resource bar, building panel, Daily Reward button label.
**Compiles (luau-compile clean on all files) but NOT yet seen working** (test these first): kills/leaks/core steal and carrier recovery; draft vote; Siege Warden phases (shield, breaker telegraph); results screen and rewards; hero auto-attack, Wall mode, Bash, Horse; HP bars/kill pops/wave banners; tower upgrade visuals; placement accuracy fix (ghost vs click offset); Kingdom Build/Upgrade; daily claim; offline production; DataStore save/load in a published place; rejoin; Back-to-Kingdom button (hidden until place IDs set).
**Last user complaints:** HUD was "super confusing" (redesigned, awaiting confirmation); "I keep falling from the sky" (could not reproduce; Kingdom ground/spawn now create before requires; the Battle spawn pad (-60,0.5,60) is inside the 160x160 arena by config, so it should not float; it only looks that way from the tactical camera - confirm); tower placement inaccurate (fixed, unverified); hero too many skills (cut to auto-attack + Wall/Mobile toggle + Horse + Bash; Attack/Cry/Charge disabled via `Config.HERO.disabled`; owner will tune later).

## 6. Known gaps / TODO (suggested order)
1. Playtest everything in "not yet seen" above, fix what breaks. Fix the spawn pad position/floating.
2. DONE (stale note): Advance has war drums + Bash counterplay (build 0.7.1); tower line of sight exists (`Config.LOS`). Both untested in play.
3. Handoff deep logic: party validation, expired/mismatched ticket rejection, loadout snapshot, teleport failure UI, hero HP restore on rejoin, host-rejoin policy.
4. Kingdom: show production rates in UI, Rare materials, research, decorations, Blacksmith/Stable sinks DONE as gear sidegrades (0.7.2), Town Hall tier effects DONE (0.7.3).
5. CHECKED 2026-12-15: V1 has no paid items (no MarketplaceService/Robux code in `v1/`); `prototype/` is a separate web prototype, never shipped. Nothing to remove.
6. Mobile and stress tests: 4 players, 40 enemies, 16 towers; needs a real baseline phone from the owner. Fairness harness. Milestone report (spec section 31).
7. Keyboard binds DONE in code (0.7.4), see the section at the end.
8. Replace placeholder visuals (parts/billboards) and add real assets; logo needs upload -> `Config.ASSETS.logo`.
9. Analyzer nits: `SameLineStatement` at `KingdomService.luau` ~line 100, ImplicitReturn in `TowerService.find`, some CameraController type warnings (missing Roblox types in the standalone analyzer).

## 7. Needs from the owner (blocking real publish)
- Roblox place IDs: set `Config.PLACES.kingdom`, `.battle`, then `enabled = true`. Both places need API/DataStore access enabled in Game Settings.
- Logo/key-art asset IDs (`Config.ASSETS.logo`; key art not on disk yet).
- Real baseline phone for performance targets.
- Trade scope (resources vs items), never-tradable items, and what "co-op later" means (see `V1-FUTURE-TRADING-COOP.md`). Plan only: no trading/co-op in V1, but the economy door, schema migration and tradable flag are laid out so it won't need a rebuild.

## 8. Gotchas learned the hard way
- Studio stale file: close fully before reopening a rebuilt .rbxlx. A "File in use / read-only" warning on reopen is harmless.
- A script error in the Kingdom server script used to leave no ground (players fall forever); ground/spawn are now created first. Keep it that way.
- `GetDataStore` can throw in unpublished places; it is pcall-wrapped. DataStore calls without API access fail quietly into the temporary profile.
- UI click vs ghost position: use `viewportPos()` in `Main.client` (accounts for GuiInset); mixing `GetMouseLocation` and `input.Position` caused a ~36 px placement offset.
- Hero buttons only worked in Preparation/WaveActive until `heroOk` allowed Lobby practice.
- Don't count wallSeconds per enemy (over-counted); once per tick.
- Roblox chat and Backpack overlap the HUD, so both are disabled in `Main.client` and `KingdomMain.client`.
- `luau-analyze` flags every Roblox global as unknown; filter, do not "fix".

## 9. Difficulty research and test (2026-12-15; test runs next week)
**Where it stands:** research done, test plan written, Day 0 prep applied, nothing frozen and no Track A/B results yet.
- **Plan:** `V1-DIFFICULTY-TEST-PLAN.md` (schedule Steps 1-7; covers game stage 1 only). Pre-registered lines are DRAFT until Aidan confirms them; then freeze the build (solo, Normal, startCash 500, partyHpMult solo 1.3, tag as build 0.1.0 + hp1.3). Judge the family, never the best cell; "no change" is a valid result.
- **Research:** `reports/Tower defense difficulty tuning methods.md`. Key points: no source documents reward-only tiers (real tiers change enemy HP/speed/lives/cost); co-op scaling examples are Orcs Must Die Deathtrap (-25% enemy HP/damage per missing player), Tower Craft (0.7/1/1.25/1.5x), Dungeon Defenders II (cut +50% to +25% per player); sims rank wave designs well but do not predict absolute human win rates; at n=20 an observed 50% means a true rate of about 30-70% (Wilson), so 50 to 100 runs per condition to tell 50% from 70%. Many wiki/forum pages were blocked, so tier numbers are fan-sourced or search-summary only. The sim-vs-playtest gate (+-15 pts) is our proposal, not sourced.
- **Code changed for this:** `Config.DIFFICULTY` per-tier `{reward, hp, startCash}` and `MatchService` reads it; `Telemetry.setContext` adds build, difficulty, hpMult, incomeMult, startCash, maxTowers (+ coresLeft, cashLeft, towersAlive) to the match summary; `sim.luau` has null policies `noUpgrade` and `nothing` (30 seeds solo: 6.7% and 0% win, placebo gate passes). Balanced/archers still show 100% in the sim, which is NOT trusted until it passes the validity gate.
- **Known breakage to check:** `v1/tools/econ.luau:45` still does `C.DIFFICULTY.Normal * ...`; `Normal` is now a table, so that line will error. Change it to `C.DIFFICULTY.Normal.reward`. Also `_config_sim.luau` looks like a copy of Config; confirm how `run_sim.py` builds it so it does not go stale.
- **Not logged yet:** hero mode, horse use, and per-run "felt" notes (use the note sheet). Adding hero/horse counters to telemetry awaits Aidan's OK.
- **Not started:** Track B step 1 (hero, horse, Rally, draft, carrier recovery in the sim, variance, 1000+ seeds); count/speed difficulty levers (need a code path; only hp/startCash/reward exist).
- **Open for Aidan:** confirm or edit the lines; testers and start date; OK to add hero/horse telemetry; per-stage reward scaling and the five stage twists (section 11). Terminology (Aidan, 2026-12-15): "stage" = game level (stage 1, stage 2 ...) and `V1-STAGES-PLAN.md` is the level plan; the test plan's schedule now says "Step N" so the two never mix.

## 10. Owner working preferences
Short focused updates, no wasted usage, build to the locked spec, say plainly when something is untested, "fundamental build from the handout first", fun first (juice added: HP bars, kill pops, wave banners). Never handle the owner's passwords/keys.

## 11. Game stages (levels) and lore cleanup (added 2026-12-15)
Terminology: **stage = game level/map** (stage 1 = current Hollow Hills arena). The difficulty test plan's schedule is "Step 1-7" (renamed from "Stage" to avoid confusion); it covers stage 1 only.
- `V1-DIFFICULTY-TEST-PLAN.md`: Day 0 prep applied (telemetry `context`, `Config.DIFFICULTY` = {reward, hp, startCash}, solo partyHpMult 1.3, sim null policies). New "Steps 2-7" section = the test schedule (freeze, Track A playtest, validity gate, Hard/Nightmare candidates, party runs, verdict). Pre-registered lines are still DRAFT until Aidan confirms them.
- `V1-STAGES-PLAN.md`: design for game stages 2-5 tied to the lore regions in `world-and-story.md` (Hollow Hills = current arena, Glasswater Marsh, Cinderpine Woods, Frostbell Peaks, Sunken Aurelan), one twist per stage, per-stage pre-registered lines, placebos, `C.STAGES` config shape. DESIGN ONLY: no stage code written. Aidan said not to build here and to "clean up later".
- Build order agreed in the doc: wait for the Normal verdict (stage 1 baseline + sim validity gate), then `C.STAGES` refactor (stage 1 must replay identically), then stage 2 onward one at a time.
- Lore gaps CLEANED (2026-12-15, code touched, compile + sim OK): `Config.ENEMIES` entries now carry `lore` = Mistling (Grunt), Skitter (Runner), Shellback (Brute), Old Cragmaw (SiegeWarden, the Hollowbeast that ends region 1). Ids unchanged on purpose (code, sim, saves, telemetry use them). `BossService` phase toasts now read the boss `lore` name. Docs still say "Siege Warden" as the mechanics name (it is the boss's mechanic/spec name; `Config.BOSS`). `v1/tools/_config_sim.luau` is a separate copy and was NOT touched. Still not shown in UI: enemy names on HP bars/banners (none exist). Rule kept: Mythic Hushborn are not stage bosses; Dusk Lords are.
- Open questions for Aidan: confirm the lines, tester list and start date, OK for hero/horse telemetry counters, per-stage reward scaling, whether the five stage twists are right.

## Data collector and first-session tutorial (added 2026-12-15)
- Telemetry now also records counters (towersPlaced, heroToWall/Mobile, horseMounts/Charges) and timed notes (felt, tut, towerPlaced) in each match summary.
- Client: wave-1 tutorial banner (4 steps, reported as `tut` notes); one-tap "bored/right/stressed/unfair" prompt after waves 2, 5 and at match end.
- `python v1/tools/collect.py [files] [--tester NAME]` parses `[V1Telemetry]`/`[V1Feedback]` lines (Studio logs, or saved Output/server logs) into `v1/data/*.csv` plus a report against the pre-registered lines. Weekend use: play, then Studio Output -> save to a text file -> run collect.py on it (or let it scan Roblox logs). Not yet seen running in Studio; collector tested on a fake line only.
- Results screen now shows one coaching "Tip:" line (MatchService `coachTip`: from leaks by enemy type, tower mix, unspent cash). `leakBy` is also in the telemetry summary. Rule-based, provisional wording, not yet seen in Studio.
- Pre-collection (2026-12-15): build stamp "0.1.1 data-week-1 (solo hp1.3)" = the frozen build for data runs; printed telemetry line no longer includes raw events (avoids Output truncation; DataStore keeps them); `v1/data/` gitignored; places rebuilt. Change nothing in Config between runs; if a bug forces a patch, bump the build stamp so runs stay separable.
- Daily: V1 Kingdom has NO spin wheel (only in the old `prototype/`); the Royal Treasury is the daily reward. Relabelled "Daily Login: Day N/7" and it now auto-claims once on first visit each day (server still validates, one per UTC day). No spin code existed to remove.
- Daily LOGIN reverted to a DAILY SPIN wheel (owner: "vice versa"). `Config.WHEEL` 8 weighted segments, server-side pick in `TreasuryService.claim`, one per UTC day, same ledger/rollback; EV set near the old 7-day chest average; `tools/econ.luau` uses the wheel EV. Kingdom client shows a wheel overlay (server result animated). `Config.TREASURY` kept only for reference. Compiles, not yet seen in Studio.
- ENDLESS-100 (2026-12-15, owner request): build stamp 0.2.0 endless100. `Config.MATCH.waves = 100`; waves 1-10 unchanged, 11-100 from `Config.waveGroups(n)` (counts +3.5%/wave capped 60/group, tighter gaps, Warden every 10th wave, 2 from w40, 3 from w70), enemy HP x1.09^(n-10) via `Config.waveHp` (wave 40 x13, wave 100 x2336), drafts at 3/6/9/15/20/30..90 (12 = whole pool). Sim keeps `simWaves = 10`. Data from this build is NOT comparable with the 0.1.1 Normal baseline; collector `wavesCleared` is the headline metric. Not tuned.

## RESOLVED 2026-12-15: "cannot place towers" = owner was still in the Lobby (not a code bug)
- Towers only place in Preparation/WaveActive; press START MATCH first. Fix is UX only: lobby banner now says "FIRST: press START MATCH..."; placing in the lobby shows the toast "Press START MATCH first, then place towers". Places rebuilt. Not re-tested in Studio.
- Lesson for onboarding (retention handout section 3): the first-5-minutes flow must make the Start Match step obvious.

## Owner request (2026-12-15): more ability choices for the towers (NOTE ONLY, no code yet)
- Owner wants more ability/upgrade choices per tower. Today each of the 6 specs has only plain x1.3 damage / x1.05 range per level (`Config.UPGRADE`, max level 3), so upgrades are not real choices.
- Direction (also in `V1-FIX-AND-IDEAS.md` and the retention handout sections 4.2-4.3): at level 2 and level 3 offer a pick of 2-3 perks per tower that change HOW it plays, not just numbers. Starting ideas: Marksman pierce / execute below 25% HP; Rapid Volley burst / ramping fire rate; Demolisher bigger blast + burn / armour shred; Cluster Shot more shells / lingering zone; Deep Freeze brief full stop / chill spreads; Frost Mark mark spreads / marked take bonus from all towers.
- Needs a pre-registered balance check before shipping: no perk may be best everywhere; placebo (no-upgrade) must still lose; sim must model the perks. Server must own the choice (like `upgrade`), UI = small pick card on the tower panel. Retest difficulty lines after.

## Data collection findings (2026-12-15, after first Studio session)
- Collector found 0 usable runs. Cause 1: Studio's log file CUTS every line at ~940 chars, so the full `[V1Telemetry]` JSON line is always truncated (older records from 2026-12-14 are cut mid-JSON and unparseable). Cause 2: a telemetry summary prints only when a match ENDS; the endless-100 match was stopped, so nothing printed for it. Today's session data is lost.
- Fix started (small, additive, compiles, NOT yet read by the collector or tested): `Telemetry.luau` now also prints short lines `[V1Run]` (per match; also every 5 waves and on Stop via BindToClose), `[V1Wave]` (each wave) and `[V1Note]` (felt/tut/towerPlaced), each under 900 chars with the match id `mid`. STILL TO DO: update `tools/collect.py` to rebuild runs from these lines and drop the full-line parse; then play a short test match and confirm rows appear.
- The owner also found the match easy and boring (waves 1-10 Normal, solo). Next week: difficulty work per `V1-DIFFICULTY-TEST-PLAN.md`; endless-100 curve is untuned.
- UPDATE: `tools/collect.py` now rebuilds runs from the short `[V1Run]/[V1Wave]/[V1Note]` lines (tested on a fake log only; still needs a real Studio match to confirm). Telemetry fix kept per owner.

## Owner playtest report, 2026-12-15 (NOTE ONLY, no code yet; build next week when usage resets)
1. BUG: player falls out of the map after respawn. Suspects: `HeroService.luau` ~line 57 (`defeatedUntil` / `H.respawnSeconds`) and line 355 (`CharacterAdded` resets `h.lastPos = nil`), so the respawned character has no safe position and may spawn under or outside the floor. Check where the respawn places the character (spawn point / floor height / anchored state) and give it an explicit safe CFrame on the arena after every `CharacterAdded`.
2. TUNING: tower limit too strict. `Config.luau` line 21, `maxTowers = 16`. Make it more forgiving (raise it, or a limit that grows with wave/party size, or a count by tower type), and show a clear toast when the limit is hit. Re-run the sim (`python v1/tools/run_sim.py 5`) after changing it, because the limit changes the balance.
3. Follow the retention handout (`V1-HANDOUT-NOW.md`, 10 gaps) for the full-game build. Order next week: respawn bug, tower limit, collector check on the real log, more tower ability choices, then stage 2 (`V1-STAGES-PLAN.md`).

## NEXT SESSION CHECKLIST (written 2026-12-15, build when usage resets)
Read first: this file's last 3 sections, `V1-HANDOUT-NOW.md` (retention gaps), `V1-STAGES-PLAN.md`, `V1-DIFFICULTY-TEST-PLAN.md`.
Do in order, check each with `luau-compile` + `python v1/tools/run_sim.py 5`, rebuild with `python v1/tools/build_place.py`:
1. **Data check (no code first):** play one short match on a fresh `Battle.rbxlx`, close Studio, run `python v1/tools/collect.py --tester aidan`. If 0 runs, grep the newest Studio log for `V1Run|V1Wave|V1Note` and fix the parser or the logger. Last test returned 0: the only log was the old truncated `[V1Telemetry]` (see "Data collection findings").
2. **Bug: fall out of the map after respawn** (`HeroService.luau` ~L57, ~L355). Put the character on a safe arena CFrame after every `CharacterAdded`.
3. **Tune: tower limit** (`Config.luau` L21, `maxTowers = 16`). More forgiving (raise, or scale with wave/party, or per type) plus a clear toast at the limit. Re-run the sim.
4. **Difficulty:** Normal was easy and boring. Pre-registered lines are in `V1-DIFFICULTY-TEST-PLAN.md`; the endless-100 curve (`C.waveHp`, `C.waveGroups`) is untuned. Fix `C.MATCH` for normal play, keep endless as a separate mode.
5. **More tower ability choices** (owner request, noted earlier): design, then build.
6. **Retention handout gaps:** 10 gaps in `V1-HANDOUT-NOW.md`; do the cheap ones first.
7. **Stage 2 Glasswater Marsh** (`V1-STAGES-PLAN.md`), only after the Normal verdict.
8. **Art side (separate `roblox/` project):** run `require(game.ReplicatedStorage.Lanternfall.TowerKit).buildSheet(workspace)` in Studio, check silhouettes against `plan/ART-BIBLE-P1.md` section 9.
9. **Unverified in Studio (watch for during play):** tutorial banner, felt prompt, coaching tip, hero/horse counters, daily spin overlay, short telemetry lines.
10. **Git:** everything since commit 621723a is uncommitted. Commit only `v1/` and the docs I wrote (never `git add -A`), then push on the owner's word.
Open owner questions: confirm pre-registered lines, tester list and start date, NPC workers in or out of V1, per-stage rewards.

## Session 2026-12-15 (late): checklist items 1-3 done in code, NOT seen in Studio
Build stamp now `0.2.1 endless100 towers20 (solo hp1.3)`. All files compile; places rebuilt.
1. **Data check:** newest Studio log (12:50) has only the old `[V1Telemetry]` line, 0 `V1Run/V1Wave/V1Note`; collector: 0 runs. The short-line logger has never run in a played match. Still needs one played match, then `python v1/tools/collect.py --tester aidan`.
2. **Respawn fall, root cause found:** the hero respawn did `PivotTo(CFrame.new(SPAWN_POINT))` with Y=0.5. The pivot is the HumanoidRootPart centre (~3 studs above the feet), so the legs started inside the 1-stud floor and physics could push the body through. Fix in `HeroService.luau`: `placeSafe` puts the character 4 studs above the spawn pad and zeroes velocity; it runs on hero respawn and after every `CharacterAdded`; a fall guard rescues anyone below Y=-8 (also covers walking off the 160x160 floor edge, which has no walls) and logs `fallRescue`. Speed check is now horizontal-only (a fall no longer flags `suspectMove`).
3. **Tower limit:** team limit = `Config.towerLimit(wave, party)` = 20 + 2 per extra player + 2 per 10 waves, cap 40 (solo 20, 2p 22, 4p 26). Applied each Preparation via `TowerService.limit`; snapshot/coach tip/telemetry use it. HUD has a 4th pill "Towers n/max" (red at the limit); the limit toast now says how to get slots. `sim.luau` now uses the same party limit (it used one flat number for all party sizes).
   - **Sim result (20 seeds; pass line "noUpgrade placebo wins <=30% at 2p and 4p" set AFTER seeing a first 5-seed run, so not blind):** solo barely moves (noUpgrade 10% -> 20%). Per-extra-player sweep +0/+1/+2/+3: 4p noUpgrade 0/0/20/85%, so +2 is the largest that passes. **2p fails at every value: noUpgrade wins 95-100% as soon as the base is 20.** The old 16 cap was hiding a co-op economy problem (2p income x2.0 vs HP x2.0). Fix belongs to the difficulty step (`partyHpMult`/`partyIncomeMult` for 2p), not the limit. Sim is a guide, not a forecast; hero/horse/draft not modelled.
   - Stress-test target in section 6 ("16 towers") is now up to 26 towers at 4 players (40 in late endless).
4. **Fixed known breakage:** `tools/econ.luau` read `C.DIFFICULTY.Normal` as a number; now `.reward`. Econ sim runs again. `_config_sim.luau` cannot go stale: `run_sim.py` regenerates it from `Config.luau` on every run.
Next in order: play one match to check data + respawn + limit pill, then difficulty (include the 2p co-op finding), then tower ability choices.

## Match modes (owner 2026-12-15: launch = 10-wave Normal, Endless separate). Build 0.3.0. Compiles, NOT seen in Studio
- `Config.MODES` {Normal: 10 waves, drafts 3/6/9; Endless: 100 waves, 12 drafts}, `DEFAULT_MODE = "Normal"`, `C.MATCH.waves = 10`. Waves 1-10 identical in both.
- Lobby: host taps the mode button (bottom right, Lobby only) -> `setMode` request (host + Lobby only, server-validated). Mode survives Restart. Snapshot has `mode`; telemetry context has `mode`.
- Endless reward (PROVISIONAL): cleared >= 10 waves = Normal win (counts as a win), +0.1 per further 10 waves, max x1.5; fewer = Normal loss pay. Never a better farm per minute than Normal. Profile field `bestEndlessWave` (filled by migration). Results header: "ENDLESS: reached wave N".
- Normal sim unchanged (solo 20 seeds: balanced 100%, noUpgrade 20%, nothing 0%). Endless not simulated.
- CORRECTION (later 2026-12-15): `sim.luau` paid income at `partyHpMult`, not the game's `partyIncomeMult`. Fixed. With real income the sim says solo Normal 0% win (owner wins easily), so the sim is NOT valid for tuning until hero/horse/draft are modelled. The tower-limit sim findings above (2p placebo 95-100%, +2 per player choice) came from the buggy sim; the limit values stay as an owner-requested UX change, not a sim-backed one. See `V1-DIFFICULTY-TEST-PLAN.md` end.

## Tower perks (owner request). Build 0.4.0. Compiles + lint clean, NOT seen in Studio
- `Config.PERKS[specId]` = 3 perks per spec (18 total, data-driven fields; list and field meanings at the top of the table). Each upgrade (Lv2, Lv3) needs a pick of one perk not yet taken -> a max tower has 2 of 3. `C.UPGRADE.damageMult` lowered 1.3 -> 1.15 so perks carry the rest. ALL NUMBERS PROVISIONAL.
- Server: `TowerService.upgrade(userId, id, spend, perkId)` validates the perk (untrusted), stores perk tables in `t.perks`, logs a `perk` telemetry note. `fire()` applies pierce, execute (never bosses), ramp, split shot, shred, splash slow, control aoe, slow/mark adds, stun every Nth shot (bosses immune via `EnemyService.stun`); `stat()` applies dmg/range mults; cooldown and radius mults in `fire()`.
- `EnemyService.applyMark`: a weaker mark no longer overwrites a stronger active one (was a bug: e.g. draft Frost mark 3 s replaced a Frost Mark tower's 20%).
- Client: Upgrade opens a "Choose a perk" card beside the tower panel (3 buttons, name: description); panel shows taken perks. Request `{type="upgrade", id, perk}`.
- NOT done: sim does not model perks (and the sim is invalid anyway, see correction above); the pre-registered perk check (no perk best everywhere, no-upgrade placebo still loses) needs the hero-aware sim or playtest data.

## Hero-aware sim + leak bug (build 0.4.1). Compiles, NOT seen in Studio
- `tools/sim.luau` now models carriers (as the game), hero on foot (auto-attack, bash, body-block, defeat), Rally, random draft picks, random perks (dmg/range/cd/radius only). Switches: `python tools/run_sim.py 20 hero=0 carriers=0 rally=0 draft=0 perks=0 hp1=1.0 overflow=0 heroAt=0.8` (writes `_opts.luau`).
- FOUND: leaks were free once 2 carriers were out (enemy vanished). In the sim this made every building policy win 100% with 7 cores (only the boss cost cores). Fixed: `Config.CORE.overflowLeakCores = 1` (MatchService `onLeak`). Owner can revert with 0.
- Sim results + failed pre-registered line in `V1-DIFFICULTY-TEST-PLAN.md` (end). Short: never-upgrade "wide" builds are now strong (100% win), so judge difficulty and the perk/upgrade value from real play.
- DECIDED (owner, 2026-12-15): keep `CORE.overflowLeakCores = 1` (every leak that cannot steal costs a core).

## Player analytics (retention handout gap 2). Build 0.4.2. Compiles + stub-tested, NOT seen in Studio
- New `server/Analytics.luau` (in both places; added to the Kingdom list in `tools/build_place.py`). Prints short lines: `[V1Session]` once per join (`dN` = UTC days since first seen: 1 = D1 return, 7 = D7; `gap` = days since last session; `temp` = Studio/temporary profile) and `[V1Event]` for town actions.
- Profile field `stats = {firstSeen, lastSeen, sessions, days}` (migration fills old saves). Not an economy field; `Profile.apply` stays the only resource door.
- Kingdom events: `build` (id, new level), `spin` (wheel segment), `idleCollected` (hours away, capped y/n, resources got) on join. Device (`touch/kb/pad/vr`, screen size) is client-reported, sanitised by `Analytics.cleanDevice`, analytics only: a `[V1Event] device` in Kingdom; in Battle it is noted into each match record at match start (`Telemetry.note("device")`).
- Battle: counter `heroUse_<ability>` only when an ability really fires (its cooldown started). Draft choice was already logged (`draft.picked`).
- `tools/collect.py` now also writes `data/sessions.csv` and `data/events.csv` (append-dedup jsonl stores, survive log rotation) and prints D1/D7 counts for users first seen in the data, excluding temporary profiles. Tested on a fake log only.
- Still missing vs handout 13.2: per-phase time for Preparation (wave clear time exists), `npc_assigned` (no NPC workers in V1). Real D1/D7 needs the published game; Studio sessions are the developer.

## Economy abuse test + session-lock fixes. Build 0.4.3. Harness 29/29, NOT seen in Studio
- `python v1/tools/run_abuse.py` (generates gitignored `tools/_abuse_mods.luau`, runs `tools/abuse.luau`): real Profile/Kingdom/Treasury/Config modules on fake Roblox services. Pre-registered lines + full results: `V1-ECONOMY-ABUSE-TEST.md`.
- Run 1 failed 9/29: spin duplicate while saving fails (A6), clock-skew production (C4), handoff/crash reward losses (E2/E3/E5), save reporting success after losing the lock (E4), matchId window eviction (A3), rollback over-take at cap (A7). All fixed; run 2 29/29.
- Behaviour changes to know: profile autosaves every 60 s (also the lock heartbeat); join may wait up to 20 s for the previous server to release; `Profile.apply` txId may be nil (internal); new `Profile.undo`; `Profile.saveId(userId)`; a paid match saves immediately.
- Open: real DataStore/teleport timing untested until place ids exist; a temporary (unsaved) profile is not shown to the player.
- Build 0.4.4: "PROGRESS NOT SAVED" warning when a player is on a temporary profile. Battle: red label under the Feedback button + a red line on the results screen (snapshot field `unsaved` = userIds, from `MatchService.unsavedIds`). Kingdom: persistent red banner under the resource bar (replaces the old toast that fired every 5 s and hid other messages). Compiles, NOT seen in Studio. In Studio without "Enable Studio Access to API Services" the banner is EXPECTED (no DataStore = temporary profile); turn that setting on to test real saving.

## Fun mechanics pass (build 0.5.0, 2026-12-15). Compiles, sim runs, places rebuilt, NOT seen in Studio
All under `Config.FUN`, one `enabled` switch each (false = old behaviour). Numbers PROVISIONAL; the sim models none of them.
- **Early call:** host's "Start Wave (+N)" in Preparation pays 2 cash per unused prep second (x party income; max ~36/wave solo). `MatchService` nextWave.
- **Hero Valor + Inspire aura:** every enemy dying within 22 studs of a standing hero = 1 valor; levels at 0/10/25/45/75. Per level: hero dmg +20%, max HP +10%, level-up heals 25%. Aura: towers within 18 studs of the hero (on foot, alive, Wall mode counts) fire +5% (+3%/level, L5 = +17%), shares `BUFF_CAP` 1.25 with Rally. Answers "hero barely matters" (<2% of damage) without new buttons. Hero label shows "Valor N (x/y)"; gold ring under the local hero = aura. `HeroService.onKill`, tower field `inspireUntil/inspirePct`.
- **Team combo:** kills <2 s apart chain; every 10 kills pays 12 x tier (tier max 5) x income. Centre "COMBO xN! +cash" burst, live "Combo xN" line under the banner.
- **Shatter (Frost + Siege synergy):** Siege splash +25% on enemies chilled by a FROST tower (`EnemyService.applySlow(..., frost=true)` sets `chillUntil`; Concussion/horse slows do not count). "SHATTER" pop (max 1 per tower per 1.5 s); tower panel shows the synergy line.
- **Gilded enemy:** from wave 2, 40% per wave one regular enemy turns gold (x1.6 HP, x1.3 speed, x5 bounty), seeded by match seed + wave. Toasts on spawn and catch. SPEC QUESTION for Aidan: it is a variant of the 4 locked enemies, not a new one; disable if he disagrees.
- **Clarity:** "Next: 8 Mistling, 4 Skitter" preview in Preparation; tower tags turn gold with ▲ when the team can afford that upgrade; results show best combo, early-call cash, gilded caught. Telemetry: counts `earlyCall, comboBonus, gildedSpawn, gildedKill, shatterHits, valorUp`; context `bestCombo, comboCash, earlyCash, gildedKills`.
- **Balance warning:** five of six additions help the player (more cash, stronger hero) and Normal was already "kinda easy". Data from 0.5.0 is not comparable with 0.1.1/0.4.x. Measure before tuning; if it gets easier, raise `partyHpMult` or lower `combo.cashPerTier`/`earlyCall.perSecond` rather than removing mechanics.
- Test first in Studio: a level-up pop + toast, aura ring follows the hero, a Siege+Frost pair shows SHATTER, a gilded enemy glows gold, Start Wave label counts down, combo burst on a pack kill.

## Fun pass 2 (build 0.6.0, 2026-12-15). Compiles, sim runs, places rebuilt, NOT seen in Studio
Same rules: `Config.FUN.<name>.enabled`, provisional numbers, not in the sim.
- **Wave Dare** (`FUN.dare`): each Preparation (wave 2+, never boss waves) the server rolls one seeded dare: Swift Foes (+20% speed), Thick Hides (+35% HP), Lantern Fog (towers -15% range), Iron Skins (+3 armour). Host taps the orange button (bottom right) to accept; that wave's clear pay is x2, x3 if nothing leaks. The first lever that makes the game HARDER, for teams who find Normal easy. Every wave clear now toasts "+pay (Dare xN) FLAWLESS". `MatchService` enterPrep/startWave, `EnemyService.spawn(..., dare)` (`armourAdd`, speed in `gildSpeed`), `TowerService.rangeMult`.
- **Overdrive** (`FUN.overdrive`): during a wave, select a tower and press the panel button or Q: it fires 2x for 6 s (outside BUFF_CAP). One charge per player, 40 s cooldown (player attribute `CdOverdrive`). Head glows white while active. Gives builders something to do mid-wave.
- **Veterancy** (`FUN.veteran`): tower kills tracked (`TowerService` `hit()` wraps all tower damage); 25 kills = Veteran (+10% dmg), 75 = Elite (+20%). Stars on the tag, "VETERAN/ELITE" pop, panel shows kills and next star.
- **Free undo** (`FUN.freeUndo`): cash spent on a tower during the current Preparation (build or upgrade) sells back 100% until the wave starts; older spend keeps the normal 70%. No profit path (refund rate stays < 1).
- **Placeholder sound** (`Config.SFX`): only the 11 files that ship with Roblox exist on this PC (`content/sounds`), so: explosion for splash/boss, water for frost/Shatter, slider tick for kills and rewards, low thud for core stolen/boss alerts. Throttled per sound. Swap the ids for uploaded sounds later; `SFX.enabled=false` mutes.
- Telemetry: counts `dareAccepted, dareFlawless, overdrive, vetUp`; note `dare`; context `daresTaken, daresFlawless`. Results line shows dares.
- Test in Studio: Dare button shows in Preparation from wave 2 and toggles; a dared wave feels harder and pays x2; Q on a selected tower in a wave; a tower reaching 25 kills; build then sell in the same Preparation returns full cost; sounds audible and not spammy.

## Handoff + co-op party (build 0.7.0, 2026-12-15). Compiles, stub test 32/32, places rebuilt, NOT seen in Studio or live
Handover gap 3 ("Handoff deep logic") done in code. Everything is a no-op until `Config.PLACES` ids are set and `enabled = true`.
- **Ticket is server-side:** Kingdom stores it in MemoryStore hash map `V1Tickets`, key `t_<PrivateServerId>` (TTL 3 h, includes the access code). TeleportData carries a copy without the code (Roblox docs: TeleportData passes through the client unencrypted; DevForum reports it sometimes arrives nil), used only as a fallback.
- **Kingdom party:** Party button (bottom right) -> open a party; other players in the same Kingdom server see "Join X (n/4)". Host's PLAY sends the whole party (`Config.MATCH_MAX_PLAYERS = 4`); members see "Waiting for host". Host leaving closes the party. Requests `partyOpen/partyJoin/partyLeave/rejoin`. Party is per Kingdom server only (no cross-server friend invites yet).
- **Send:** `Handoff.validateParty` (1-4, all present, unique, host included, nobody mid-teleport); 30 s travel guard against double sends; `TeleportInitFailed` retries Flooded/Failure up to 3 times, then a toast.
- **Battle join:** `Handoff.checkJoin` -> no reserved server = sent back to the Kingdom (kick after 20 s if that fails); not in the ticket's party and no rejoin slot = kicked; ticket sets host and mode. Waits up to 10 s for the ticket load.
- **Cross-place rejoin:** non-host leaving a live match writes `u_<userId>` (TTL `REJOIN.seconds`); Kingdom checks on join and every 15 s and shows REJOIN BATTLE (teleports with the stored access code). Cleared on rejoin and on match end.
- **Hero on rejoin** keeps HP ratio, valor level and the defeat timer (leaving is never a free heal); mode resets to Mobile.
- Test: `python v1/tools/run_handoff.py` (real HandoffService, fake Players/Teleport/MemoryStore; mutation-checked). Real teleports, MemoryStore budgets and the 773 teleport error the DevForum reports can only be checked in the published game.
- Owner steps to go live: publish both places in one experience, set `Config.PLACES.kingdom/battle` and `enabled = true`, enable API services, leave "direct access to places" off for Battle, rebuild, then test with 2 accounts: party -> battle -> leave mid-match -> rejoin -> results -> Back to Kingdom.

## Boss Advance phase (build 0.7.1, 2026-12-15). Compiles, stub test 8/8, sim runs, places rebuilt, NOT seen in Studio
- War drums already existed (P1, every 14 s escorts within 30 studs get +25% speed for 4 s); the old "no special behaviour" note was stale. Added counterplay:
- **Telegraph:** 2 s windup (`BOSS.advance.windup`) with the red ring (radius 30) and toast "Old Cragmaw raises the war drums! Bash it to silence them".
- **Silence:** a hero Bash that hits the boss during the windup cancels the drums ("SILENCED" pop + toast), counts as 2 stuns on the results screen. `advance.silenceable=false` = old behaviour. Gives the hero a phase-1 job to match the phase-3 breaker window.
- **Stuck detection (spec SRV-51, was missing):** a boss held by hero contact (Wall) for 5 s shoulders 5 studs on (`BOSS.stuck`), toast "...shoulders through the wall!". Its own breaker windup hold never counts. Logic in `EnemyService` movement loop; NOT covered by the stub test.
- Telemetry counts `drumRaised, drumSilenced, bossShove`. Sim does not model the boss phases. Numbers provisional.
- Test: `python v1/tools/run_boss.py` (real BossService, fake services; mutation-checked). In Studio: reach wave 10, watch for the ring + toast at ~7 s after the boss spawns, Bash it inside 2 s, and hold it with Wall mode for 5 s.

## Blacksmith + Stable gear (build 0.7.2, 2026-12-15). Compiles, harness 34/34, places rebuilt, NOT seen in Studio
- Both buildings now unlock **sidegrades** (plan 18: equipment with trade-offs, no random rolls, no paid gear; War Horse stays the only mount, so Stable gives tack, not mounts). `Config.GEAR`, all numbers provisional:
  - Blacksmith weapon: Longsword (starter) / War Hammer (Lv1: x1.5 hit, x1.45 swing time, Bash stun x1.5, Bash cd x1.25) / Spear (Lv2: x1.4 reach, x0.85 hit). Damage per second within +3.4% of the Longsword (harness G5 line: <= +5%).
  - Stable tack: Riding Saddle (starter) / Barding (Lv1: horse HP x1.4, speed x0.9) / Courser (Lv2: speed x1.15, horse HP x0.7).
- Kingdom: "Gear" button (top left, next to Menu) opens the picker; swapping is free (`equip` request -> `KingdomService.equip`, checks building level). Building a Blacksmith/Stable toasts "new hero gear: tap Gear". Analytics event `equip`.
- Battle: `HeroService` reads `Config.gearFor(profile, slot)` on every use, which re-checks the saved building levels (a tampered or stale pick falls back to the starter). Weapon affects auto-attack and Bash; tack affects horse HP, ride speed and the speed anti-cheat limit. Telemetry note `gear` per player at match start.
- Profile field `gear` (migration fills it). Not an economy field; no resource changes.
- Not done: the sim does not model gear; whether a weapon is "best everywhere" needs play data (compare `gear` notes against results). Hero gear is only for heroes, so towers and co-op balance are unchanged.
- Test in Studio: Kingdom: build Blacksmith (Studio has free test resources), open Gear, equip War Hammer. Battle: in Studio the Battle profile is a separate temporary one, so the starter gear is EXPECTED there until both places are published.

## Town Hall tiers (build 0.7.3, 2026-12-15). Compiles, harness 38/38, econ sim run, places rebuilt, NOT seen in Studio
- Plan 16 tiers (Town Hall/Housing T1, Farm/LumberMill/Quarry T2, Blacksmith/Stable T3) now gate building. `Config.BUILDINGS[id].tier`, `C.townHallNeed(id, level)`: level n needs Town Hall >= n, tier 3 needs n + 1. Every town starts with a free Town Hall Lv1 (`C.TOWNHALL_START`; migration lifts old saves at 0, never lowers). Net: all Lv1 except Blacksmith/Stable open on day 1; Lv2 upgrades and Blacksmith/Stable need Town Hall 2; their Lv2 needs Town Hall 3. Town Hall still adds +25% storage per level (everyone now gets the Lv1 +25%).
- Server refuses before spending ("Needs Town Hall Lv N"); Kingdom panel shows Locked + the need.
- Econ sim (`python v1/tools/run_sim.py econ`, now applies the same rule). Lines set BEFORE the run: P1 first purchase <= day 2 in all 6 profiles: PASS (day 1-2). P2 regular player (3/day, 80% win) Blacksmith1 day 5-9: PASS (day 7); Stable1 day 10-18 (plan 17 D14 target): FAIL (day 8). P3 nothing impossible: PASS. P4 regular all-max <= day 22 (was 18): PASS (day 17, faster because Town Hall Lv1 is free).
- DECIDED (Aidan, 2026-12-15): keep Stable Lv1 at ~day 8 (P2 Stable line waived; plan 17's D14 Stable target no longer applies). Options if Stable should land near D14: Stable Lv1 needs Town Hall 3, or a higher Stable cost. The sim assumes a player who always buys the cheapest affordable item; real players differ.
- Harness H1-H4: fresh Town Hall = 1, locked builds refused with no spend, Town Hall 2 unlocks Blacksmith, old save lifted.

## Keys and binds (build 0.7.4, 2026-12-15). Compiles, places rebuilt, NOT seen in Studio
- **Bug fixed:** Q was bound to both Overdrive and Cancel. Cancel was bound later, so it ran first and cleared the selected tower; Overdrive on Q could never fire. Cancel is now Escape / gamepad B only.
- Hero buttons now show their key: "Wall [E]", "Horse [V]", "Bash [Z]" (owner's "keyboard not bind" was probably the unlabelled keys; if E/V/Z still do nothing in Studio, click the game view first so it has keyboard focus, then report).
- Gamepad: L1 Wall/Mobile, R1 Horse, X Bash (Y camera and B cancel already existed).
- Tower bar: keys 1-6 pick a tower (labels "1 Marksman" ...), same as clicking the button.

## First design pass + release hardening (build 0.8.0, 2026-12-15). Compiles + lint clean, harnesses 39/39, 32/32, 8/8, places rebuilt, NOT seen in Studio
Branch `claude/release-ready` (from `v1-alpha-0.7`). Specs: `plan/ART-60-FIRST-PASS-SPECS.md` (ART-60..64).
- **Shellback plate crack (DECIDED, owner):** `Config.ENEMIES.Brute.crack = { atHp = 0.5, armour = 2 }`. `EnemyService.damage` sets `e.cracked` the moment HP first reaches 50% (armour 4 -> 2 for good), sets part attribute `Cracked`, counts `plateCrack`, fires Fx `crack`. All armour reads go through `EnemyService.armour(e)` / `Config.armourOf` (Marksman execute fixed to use it). `tools/sim.luau` models the crack. Sim 20 seeds before -> after: only "archers" moved (solo 80% -> 95%, 2p 80% -> 85%); every other policy identical.
- **Armoured hit numbers (ART-61):** Fx `hit` (pos, dmg, armoured) for armoured non-boss enemies, max one per enemy per 0.25 s (`Config.HITNUM`). Grey with a shield glyph when the hit did <= 2x what armour removed, else white; after the crack more numbers turn white.
- **Burst warning (ART-60):** a wave group with gap <= 0.75 s and >= 5 enemies is a burst (`Config.BURST`; today Skitter rushes in waves 6, 8, 9 and Endless). The server fires `burstWarn` 3 s ahead (server time) and HOLDS the burst's first spawn until the 3 s are up (adds up to ~3 s before each burst; the sim does not model this). Client (`client/Signals.luau`): red screen-edge vignette (2 pulses then held, never full screen), world marker on the spawn point with count, edge arrow when off screen, top banner "10 SKITTERS: INCOMING", horn (placeholder sound), haptic where supported.
- **Shellback intro (ART-61):** first Brute spawn in a match: 2-clang cue for everyone; name card "SHELLBACK: armoured. Heavy hits crack it." for a player's first 3 matches (`Config.INTRO.cards`, profile field `intro`).
- **Banner priority (section 0):** `Hud:banner(text, priority, seconds)`: 1 core stolen > 2 burst > 3 intro; a lower one waits.
- **Wave preview card (ART-62):** server sends `preview = {wave, rows={type,count,burst,boss}, boss}` (rolled counts incl. Director; during a wave it shows the next one). NEW tag from profile field `seen` (player attribute `SeenEnemies`). Tablet (short side >= 600) always open; phone: open in Preparation, collapsed chip in waves, tap to open 4 s. Head icons are colour squares until ART-15 art exists. Replaces the old one-line "Next:".
- **Results (ART-63):** title, then the gold "Next goal" strip (server rules from the spec, Endless per player from `bestEndlessWave`), stats, tip; buttons: host "Play again" = one tap to a new match (new roll), "Lobby" = back to the lobby to change mode; non-host "Ready for rematch" (host sees n/m ready) and "Back to Kingdom" when places are live. The host still decides (spec question 2 left open: no auto-start on all-ready). Telemetry note `rematch {gap}` = seconds results -> next match.
- **Last stand (ART-64):** cores <= 2 during a wave: every hero gets a breathing gold light + sparks, cores pill pulses. No music exists yet, so the music layer is not built.
- **Settings:** in-match Settings button: Reduce effects (no pulses/shards/sparks, information kept) and Vibration.
- **Hardening:** (1) Profile: a player who leaves while their load waits for a lock is released at once (before: this server kept their lock alive with the autosave and every other server put them on an unsaved profile; abuse test E6, mutation-checked). (2) Shutdown releases all profiles in parallel within ~25 s. (3) Host leaving in the lobby or on results hands the host role on (before: nobody could start or play again). (4) Live servers show "Something went wrong" on a failed request (Studio still shows the error); Kingdom requests are guarded the same way. (5) Feedback context sent `cores = nil`; fixed. (6) Phone: HUD keeps clear of notches (DeviceSafeInsets), small buttons raised to 44 px, results card scales down on short screens. (7) Analyzer nits from section 6 item 9 fixed.
- Profile fields added (migration fills them): `seen`, `intro` (not economy).

## Design decisions + wave sheet + Second Wind (build 0.9.0, 2026-12-15). Compiles + lint clean, harnesses 45/45, 32/32, 8/8, places rebuilt, NOT seen in Studio
Alisa: "finish code first", "designs too", "you build". Every open design question now has a built answer in `V1-DESIGN-DECISIONS.md` (D1-D18), each with where to change it.
- **Authored waves 1-5 ON** (`Config.WAVE_SHEET`, from `plan/waves-1-5.json`): exact spawn times, live caps 4/6/8/10/12, authored bursts (waves 2, 3, 5), wave 4 = 4 Shellbacks alone, prep 30/20/20/20/35 s, no Director. Config HP kept (D1). `C.sheetWave`, `C.prepSeconds`; `tools/sim.luau` reads the sheet (cap not modelled; `sheet=1` forces it). Wave-start toast now lists what really spawns, by lore name.
- **Burst warning is now exactly 3 s** before the burst (scheduled; only held when the gap is shorter). Authored bursts are never held back by the live cap.
- **Second Wind** (`Config.SECOND_WIND`, D12): profile `items.secondWind` (cap 3) + `milestones`; one door `Profile.item` (idempotent txId, journaled, `Profile.undo` handles it). Earned in `Profile.grant` on paid wins: first win per difficulty, first flawless, every 20th win. Lobby button "Bring Second Wind (n)" -> `secondWind` request; on a boss wave, running out of cores uses it once (3 cores back, toast, saved now). Harness S1-S6.
- **Effect budget** (`Config.FX_BUDGET`, `Juice.allow`): beams 40/s, hit numbers 12/s, bursts 10/s per client.
- Sim 20 seeds with the sheet: solo every building policy wins 100%, including the noUpgrade placebo; the "nothing" placebo still loses. The sim is still not valid for tuning (see the difficulty plan), so judge difficulty from play.
- Open for the owners: resources food vs Renown (conflict between the planning decision and the code, see the decisions doc).

## Match flow test (2026-12-16)
- New `python v1/tools/run_match.py` (`tools/match_test.luau`): REAL MatchService + Config with fake services. 29 checks: sheet prep times and live cap, wave preview (this wave in Preparation, next wave during it), exact 3 s burst warning and `spawnAt`, authored burst timing, Shellback intro once per player per match, Second Wind used once on a boss wave then Defeat, Next goal lines, rematch ready count, one-tap Play again and Lobby, host handover in the lobby. Mutation-checked (Second Wind, warning time, host handover).
- Fix found by it: spawns were scheduled from the tick time, so authored timings drifted about one tick per spawn (wave 2's burst came 0.5 s late). Now scheduled from the planned time, bounded so a lagging server never fires a catch-up burst.

## 0.9.2 audit (2026-12-16)
Deep audit before test and publish. Fixed:
- Second Wind on a boss leak deleted the boss, so the wave could be won without killing it. The boss now walks the route again (onLeak returns "restart"). Match test M18c/M19b.
- Armoured hit numbers fired for every enemy under the Iron Skins dare (+armour on all), flooding the Fx remote. Now base armour only.
- UIStroke on the burst badge and cores pill used Contextual mode (outlined the text). Now Border.
- Burst edge vignette hid before its fade-out; settings/feedback panels now sit above the "not saved" warning.
Checks: compile + lint clean; abuse 45/45, handoff 32/32, boss 8/8, match 31/31.
Test files: D:\game\Lanternfall-V1-Battle-0.9.2.rbxlx and Lanternfall-V1-Kingdom-0.9.2.rbxlx (copies of v1/Battle.rbxlx and v1/Kingdom.rbxlx).
Note: D:\game\Lanternfall-0.9.1.rbxlx is the OLD roblox/ prototype, not V1.

## 0.9.3 gameplay gap fixes (2026-12-16)
From the gameplay gap audit doc (items 1-5, 8, plus 23 and 27):
1. Back to Kingdom: hosts/solo get Lobby + Kingdom on results; "Back to Kingdom" button in the Battle lobby; `leave` accepted in Lobby.
2. Slow party members: Start waits up to MATCH.waitForPartySeconds (30) for ticket members ("Waiting 2/4 (25s)"); a ticket member who arrives after Start is let in like a rejoiner.
3. Results show "Earned +100 wood ..." or the reason nothing was paid (Profile.grant returns the bundle as a 4th value).
4. Phone HUD: new client/UiScale.luau. HUD and hero buttons live in a virtual 1220x620 canvas scaled to the screen; touch-only devices lift the right column 120 px clear of the jump button; key hints hidden without a keyboard.
5. Host leaving mid-match hands the host role on (the match continues; the old host keeps a rejoin slot).
8. Heavy Charge is left out of the draft while Charge is disabled (`needs = "charge"`); coach tips use lore names and correct boss counters (Marksman, not Frost); Horse damage line hidden at 0.
27. "+SW" on the cores pill only on boss waves.
Match test now 41 checks (M29-M38 new). Test files: D:\game\Lanternfall-V1-Battle-0.9.3.rbxlx / -Kingdom-0.9.3.rbxlx.
Not done (design calls / later): onboarding beyond wave 1 tips, tower role labels, invite button, leaver HP rescale, balance watch items.

## 0.9.5 (2026-12-16): sounds/looks merged + rest of the gap audit
- Merged claude/sounds-visuals (own SFX, music, icons, 3D looks; silent/placeholder until ids are pasted in v1/src/shared/AssetIds.luau, steps in v1/assets/UPLOAD.md). Fixed a client leak: enemy looks are dropped when the pooled part leaves the folder.
- Item 6 onboarding: wave 1 steps and one-time tips (core stolen, draft, Wall, perks, Overdrive) only while profile.matches < Config.TUTORIAL.matches (3). "Matches" player attribute set on load and after each paid match.
- Item 7: tower role line on build buttons (Config.TOWERS[*].role); panel shows damage per second and the tower's special (x1.6 vs big, splash radius, slow %).
- Item 9: "Invite friends" in the Kingdom Party panel (SocialService game invite).
- Item 10: when a leaver's rejoin slot expires (or a late party member arrives) enemy HP for new spawns follows the current player count; Standard-Bearer respawns for rejoiners.
- Item 25: HUD stamp shows a short "v0.9.5".
Match test 44 checks. Test files: D:\game\Lanternfall-V1-Battle-0.9.5.rbxlx / -Kingdom-0.9.5.rbxlx.
Still design calls (not code): items 11-21 (hero heal, Gilded in wave 4, Endless wall/leaderboard, Kingdom sinks, Hard mode).
