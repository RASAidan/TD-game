# Lantern Fall V1 — Mechanics & Build-Logic Plan (Phase 1)

Status: PLAN ONLY, no V1 code yet. All numbers are **provisional prototype tuning values** (§3.12 class 3) unless marked OWNER-LOCKED. All live in server config (`v1/shared/Config`), none hard-coded.
Existing code (`prototype/`, `roblox/`) stays as reference; V1 is built fresh in `v1/` (see AUDIT-V1.md).
Assets: owner says assets were added in Roblox Studio; I cannot see them from here. Needed: an asset list (names/IDs) or the saved .rbxl in the folder, so I can bind them by config.

## 0. Owner answers recorded
- Cores: 10 (OWNER-SET, provisional). 10 cores = 10 lives; defeat at 0.
- Economy: Claude proposes (below), flagged provisional.
- Baseline mobile device: "industry standard" → proposed **Samsung Galaxy A14 (Android 13), Low graphics**, 30 FPS target. Unverified: owner to confirm a real device before the perf gate.
- Repo: git init + push to RASAidan/TD-game.

## 1. Match state machine (server-owned, `MatchService`)
Lobby → Preparation → WaveActive → WaveComplete → (Draft if wave ∈ {3,6,9}) → Preparation → … → Victory/Defeat → Results.
- Draft happens before Preparation, does not consume it. Clients only send requests; they never advance state.
- Prep 18 s (range 15–20), wave combat target 65–80 s. 10 waves ⇒ ≈ 10×(72+18)+3×15 draft ≈ 16.5 min + results ✓ (17 min target).

## 2. Central scheduler (`Scheduler`)
One Heartbeat accumulator, configurable rates: enemy move 20 Hz, tower targeting 8 Hz, status 8 Hz, director/wave event-driven. Cap catch-up (max 3 steps/frame, drop rest). Wave speed (1/1.5/2×) scales **only** prep length and spawn interval; boss phases and sim never scale. Speed locked during draft/prep, host-only.
(Fixes the old prototype where speed scaled the whole sim.)

## 3. Core Recovery (signature)
States per core: Available → Stolen → Carried → Recovered | Lost.
- Enemy reaching gate steals 1 core (if Available). Max 2 simultaneous carriers; further leakers do not steal while 2 are out (they damage nothing; they despawn and are counted as leak — **gap: confirm**).
- Carrier walks reverse route to spawn; timer 45 s. Killed ⇒ Recovered (bonus cash + contribution to killer/tower owner). Timeout or reaches spawn ⇒ Lost, permanent, team alert.
- Recovered core gets a 10 s steal-immunity.
- Lives = Available + Carried-in-transit-count? **Decision proposed:** lives = cores not Lost; a Stolen/Carried core still counts until Lost, so defeat = 10 Lost cores. HUD, defeat and results read one `CoreLedger`.

## 4. Towers (config + behaviour modules, 3 families × 2)
| Id | Role | Distinct behaviour |
|---|---|---|
| archer_marksman | single target | +damage vs priority (Strongest/boss); slower |
| archer_rapid | single target | faster fire, falloff vs armour |
| siege_demolisher | AoE | small radius, high impact |
| siege_cluster | AoE | wide radius, low impact, 3 bomblets |
| frost_deep | control | strong slow, no damage buff |
| frost_mark | control | weak slow; marked enemies take +X% from allied towers |
Costs (provisional): base 100 / spec 150 / upgrade 80,120 / sell 70%. Targeting: First/Last/Strongest/Weakest/Closest. Line of sight via one raycast per target change, cached. Placement server-validated (grid pad, overlap, not on route, cap 16 towers initial).

## 5. Enemies (config only, exactly 4)
| | HP | Speed (studs/s) | Armour | Leak/steal |
|---|---|---|---|---|
| Grunt | 100 | 10 | 0 | steals |
| Runner | 55 | 17 | 0 | steals |
| Brute | 420 | 7 | 4 | steals |
| Siege Warden | 4000 | 6 | 6 | no steal; Phase 3 disrupts towers |
Warden: P1 Advance (>66% HP), P2 Shield (66–33%, −60% damage from front arc, 8 s stance cycles), P3 Siege Breaker (<33%): 3 s telegraph ring, disrupts towers in radius 6 s (never destroys), 20 s cooldown. Control resistance 70%, no stun/knockback chains.
Fixed waypoints, no PathfindingService. Pool: enemies, projectiles, status instances.

## 6. Hero, Wall/Mobile, War Horse, Rally Standard
- Hero: 1 basic, Shield Bash (interrupt, boss-resist), War Cry (allied +10% attack speed 6 s), passive. Server validates range/cooldown/state.
- Wall mode: 2 max per match, nearest-wall targeting, shared team cooldown 30 s, not within 8 studs of spawn/exit, HP 600, transform windup 0.8 s. Mode switch blocked in enemy contact.
- Defeat: control lost, 12 s timer, respawn at gate; tower management stays available.
- War Horse: own HP 300, mobile only, +35% speed, charge hit (collision, one hit event per enemy per charge), 25 s recovery after dismount, forced dismount on Wall switch.
- Rally Standard: +8% attack speed, 5 s, every 18 s, nearest eligible tower in radius 24, buff registry blocks stacking.

## 7. Draft
Waves 3/6/9, 3 options from pool of 12 (Offence, Defence, Hero/Mount, NPC, Economy, Special). Majority vote, 15 s, early end on majority or all voted. Tie-break `hash(matchSeed, round)` among tied options; zero votes ⇒ tie-break over all. Server records voters/abstentions/counts/tiebreak. Solo = direct pick. Effects are modifiers in a `ModifierStack` (reset per match).

## 8. Wave Director
Fixed templates first (baseline per wave/size). Adaptive layer: ±5% budget, evaluated between waves from leaks, hero deaths, clear time, boss control; toggle `useDirector=false` falls back to templates. Never reacts to spending.

## 9. Economy (provisional, match-only)
Start cash 400 (solo) / 400 pooled (co-op). Kill: Grunt 8, Runner 6, Brute 30, Warden 250. Wave clear 60 + 10×wave. Carrier recovery +40. Pooled in co-op, `ownerUserId` on towers, per-player contribution stats (damage, assists, interceptions, wall time, cores recovered).

## 10. Persistence & handoff (Phase 1 slice)
Kingdom/Battle places; ticket via MemoryStore + reserved server ID; DataStore profile with UpdateAsync-based session lock; idempotent reward record keyed by matchId+userId; rejoin 90 s for non-host with same UserId/ticket. Remove paid-advantage shop items (cosmetic stubs only).

## 11. Build order (hard gates)
0. Camera test place → gate. 1. Scheduler + match state + Archer/Grunt loop. 2. Towers/enemies/boss/pooling. 3. Hero/horse/Rally. 4. Core Recovery/draft/Director. 5. Handoff/data/rewards/rejoin. 6. Mobile + stress (4p, 40 enemies, 16 towers) + MicroProfiler + fairness harness.
Testing: pure-Luau sim modules covered by a headless bot harness (reuse old `Fixed/Rng/headless` pattern), 100k-seed wave/draft simulations before any balance claim.

## 12. Open questions still needing owner (small)
1. Leaker behaviour when 2 carriers already out (despawn-as-leak vs queue at gate).
2. Asset list / saved place from Studio.
3. Real baseline phone model.
