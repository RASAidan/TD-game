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
2. Warden "Advance" phase has no special behaviour; towers have no line of sight.
3. Handoff deep logic: party validation, expired/mismatched ticket rejection, loadout snapshot, teleport failure UI, hero HP restore on rejoin, host-rejoin policy.
4. Kingdom: show production rates in UI, Rare materials, research, decorations, Blacksmith/Stable sinks (currently Blacksmith/Stable have no function beyond costing resources), Town Hall tier effects.
5. Remove paid-advantage items left from the old prototype (`prototype/` folder is legacy, not part of V1).
6. Mobile and stress tests: 4 players, 40 enemies, 16 towers; needs a real baseline phone from the owner. Fairness harness. Milestone report (spec section 31).
7. Keyboard binds for hero reliability (owner said "buttons on keyboard not bind, its fine for now").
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
