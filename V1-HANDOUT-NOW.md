# Lanternfall V1 - where we are (2026-12-15)

Repo: github.com/RASAidan/TD-game, local D:\game\tower-defense, V1 code in v1/. Nothing committed since 7f6ef47 (owner said: no commits yet).

## How to run
1. `cd v1 && python tools/build_place.py` -> writes Battle.rbxlx and Kingdom.rbxlx.
2. Close Studio fully, open the file from D:\game\tower-defense\v1\, press Play (blue triangle).
3. Syntax check: D:\game\luau-tool\luau-compile.exe --text <file>.

## Built and seen working in Studio
- Battle place: lobby -> Start Match -> prep -> wave with enemies; clear HUD (Cores / Cash / Wave pills + one "what to do now" line); tower bar (dims unaffordable); camera toggle (Tab, pan/zoom).
- Kingdom place: main menu (Play Solo / My Kingdom / Daily Reward), town with 7 building pads, resource bar, Build panel.
- Studio-only: red error overlay, SERVER ERROR toast, free test resources (never in published game).

## Built, compiles, NOT yet seen working
Kills/core steal/carriers, team draft (waves 3/6/9), Siege Warden boss phases, results screen, hero auto-attack + Wall mode, HP bars/kill pops/wave banners, tower upgrade visuals, DataStore profile + ledger, daily reward claim, Kingdom build/upgrade/production/offline cap, rejoin (90 s), Back-to-Kingdom button (hidden until place IDs set).

## Known gaps / next
- Spawn pad is inside the arena by config (only looks floating from the map camera) - confirm.
- Warden "Advance" phase has no special behaviour; no tower line of sight.
- Handoff/Rejoin deep logic (party/ticket validation, hero HP restore).
- Rare materials, research, decorations, Blacksmith/Stable sinks, production rates in UI.
- Mobile + stress tests (4 players, 40 enemies, 16 towers); fairness harness; remove old paid-advantage items; milestone report.
- Hero skills intentionally trimmed (auto-attack on; Attack/Cry/Charge disabled in Config.HERO.disabled) - owner will tune later.

## Needs owner
- Roblox place IDs (Config.PLACES kingdom/battle, then enabled=true), logo asset ID (Config.ASSETS.logo).
- Real baseline phone for perf tests.
- Trade/co-op scope answers (see V1-FUTURE-TRADING-COOP.md).
- Studio Output errors if any (or the red overlay text).

## Rules held
Server authority; all tuning in shared/Config.luau marked provisional; one economy door Profile.apply; no paid advantages; no V2+ features; 4 enemies, 3 tower families x 2 specs, max 4 players, 10 waves.

## Retention handout (received 2026-12-15) vs the build: status and plan
Source: the owner's "V1 Player Retention and Gameplay Design Handout" (19 sections). Docs-only update; no code changed. Its numbers are test starting points, not approved values; nothing here is proven to retain players.

### Already matches
- Server authority, one economy door (`Profile.apply`), config-driven tuning (`shared/Config.luau`), idempotent ledger. (handout 14.1-14.3)
- 10 waves, Normal solo/co-op scaling, 8 h offline cap (`Config.PRODUCTION.offlineCapHours`), 7 buildings, daily reward. (handout 4, 6.4)
- Loss pays something: valid lost match = `PARTIAL_REWARD` 0.25 BRU, abandoned = 0; results screen with contribution shares. (handout 9, partial)
- Between-wave draft at waves 3/6/9, 3 choices, 12-option pool. (handout 4.4)
- Wave Director limited to +/-5% between waves, never reads spending (matches "assist, do not secretly punish"). (handout 8)
- Hero is important but trimmed (auto-attack, Wall/Mobile mode), mount/horse, Rally NPC, core recovery.
- No paid advantage in V1; rewards never sold. (handout 12)

### Gaps (ordered by handout priority; 1, 2, 3, 6, 9 now built in code, not yet seen in Studio)
1. **D0 first 5 minutes (handout 3):** no tutorial/onboarding exists (no Pip intro, no guided first tower). Highest retention risk. Needs a short contextual tutorial, then answer the six first-session questions.
2. **Analytics (13.2):** MOSTLY DONE build 0.4.2 (sessions/D1/D7, town build/spin/idle, device, hero ability uses; see handover "Player analytics"). Original note: telemetry has `matchStart, waveStart, waveEnd, leak, draft, coreLost/Stolen/Recovered, heroDefeated, mountDefeated, bossPhase, director, playerLeft/Rejoined, siegeBreaker, suspectMove` + `V1MatchSummaries`. Missing vs the handout list: `tutorial_*`, `first_tower_placed`, `draft_selected` (draft is logged, confirm choice is), `hero_ability_used`, `town_upgrade_started/completed`, `npc_assigned`, `idle_reward_collected`, `next_session_returned` (D1/D7 cohorts), device/platform, per-phase time. Also hero mode and horse use (already flagged in the difficulty plan).
3. **Loss feedback (9):** result screen shows contribution; add "what went wrong" hint line (e.g. armoured enemies leaked, add Siege/Marksman) and progress toward next milestone.
4. **NPC workers (7):** not built. Town has buildings and production only; no assignment, roles or ranks. Handout says start with 5 roles, server-side offline calc. Out of the locked V1 scope (no V2 features) unless Aidan widens it.
5. **Heroes (5):** one hero kit. Archetypes (Guardian/Striker/Controller/Support/Specialist) are not planned for V1; note only. Test from handout: remove the hero active and see if the match is trivial or impossible (add to the difficulty plan runs).
6. **Tower depth (4.2/4.3):** 6 specs exist; level-2/3 perks are plain multipliers (see `V1-FIX-AND-IDEAS.md`); light-colour combos from lore are not in V1 (3 families x 2 specs locked).
7. **Horse stats vs pay (11):** horse currently has HP/speed/charge stats in `Config.MOUNT`. Safe while nothing is sold; if horses are ever sold, make stats earned and sales cosmetic (decision recorded, not needed yet).
8. **Economy simulator (6.5):** `tools/econ.luau` exists (BRU vs building cost). Extend to the handout's six player types (casual/regular/active/idle/payer/optimiser) and the "no style makes the others irrelevant" check before locking costs.
9. **Economy abuse test (Phase D):** DONE build 0.4.3, see `V1-ECONOMY-ABUSE-TEST.md` (9 holes found, fixed, 29/29 pass in the harness). Original note: max offline, collect-and-spend, repeated loss, duplicate-reward attempts. Ledger idempotency covers duplicates; the rest is untested.
10. **Perf (14.4):** mobile/stress test still needs a real baseline phone.

### Where it plugs into existing plans
- Retention test phases A-D map to `V1-DIFFICULTY-TEST-PLAN.md` (Track A = Phase A) and `V1-ECONOMY-GUARDS.md` (Phase B/D). Phase C (new-player closed test, D1/D7) needs analytics gap 2 first.
- Stage work (`V1-STAGES-PLAN.md`) waits for the Normal verdict; the handout's "first milestone = one complete town-to-battle-to-town loop" is the current alpha and takes priority over more stages.
- Handout priority order (battle > town > NPC > draft > retention layer > monetisation) is the order for any new work; monetisation stays out of V1.

### Needs from owner
- Is a first-session tutorial in V1 scope now (recommended, small)? Are NPC workers V1 or later?
- Confirm that the handout's 17-minute target is what we aim for: current sim/waves suggest the match is shorter; measure real run length in Track A before changing waves.
