# Lantern Fall — Prototype Audit vs V1 Master Handover (§30)

Measured: file inventory, READMEs, grep of `roblox/src`. NOT run: Studio, headless Luau test, npm tests (no Studio/Node run this session). Assumed: nothing below is a performance claim.

## What exists
Two copies of one earlier design "Lanternfall": light-and-fog TD, 15 waves, 4 towers with beam colour mixing, 5 heroes, 1-of-3 picks after waves 3/6/9/12, interest economy, one map, ~8 min.
- `prototype/` TypeScript/Phaser sim (~2.5k lines, tests, bot playtest).
- `roblox/` Luau port: `Sim.luau` (1135 lines, pure rules), `GameSession` (server loop), `WorldView`, client Camera/Input/Hud, Monetization stubs, `.rbxlx`.
- `design/ systems/ heroes/ maps-enemies/` docs + JSON configs (not V1-aligned).
- No PROGRESS.md; no git; GitHub repo empty.

## Classification (§30 order)
| System | Status | Note |
|---|---|---|
| Camera (3rd person, tactical, transitions) | Missing | Only fixed top-down Scriptable rig (44 lines). Rebuild for Step 0. |
| Three families / six specialisations | Missing | Existing: Gold Beacon, Ember Lens, Frost Prism, Wick Lamp, colour mixing. Different design. |
| Enemy roster = exactly 4 | Missing | Existing creatures (Skitter, Shellback, Veiler, Twinnie, Mistling, Cragmaw…) don't match Grunt/Runner/Brute/Warden. |
| Siege Warden 3-phase boss | Missing | |
| Hero Wall/Mobile modes, 2 walls, shared CD | Missing | Existing hero = auto-attacking avatar, no modes. |
| Hero defeat/respawn | Partial | Prototype hero returns to gate; Roblox: creatures can't hurt hero. |
| War Horse / mount HP | Missing | |
| Core Recovery | Missing | Life model is plain 20 lives; core inventory/life rule is a spec gap (§11.5). |
| Rally Standard NPC + buff registry | Missing | |
| Draft (3/6/9, team vote, 15s, tie-break) | Partial | Picks at 3/6/9/12; "any player can choose"; no vote/timer/seeded tie-break. |
| Wave Director ±5% + fallback | Missing | Fixed waves only (acts as fallback templates). |
| Wave count / pacing | Partial | 15 waves/~8 min vs 10 waves/17 min. Wave speed 1/2/3x changes sim rate — violates §9.4 (pure pacing knob only). |
| Central scheduler | Exists, partial | Heartbeat accumulator, 20 Hz, capped catch-up (good, keep pattern). Speed scales sim time (must change). Tower eval/status rates not separate. |
| Server authority | Partial | Sim is server-run, Action remote validated by sim; needs re-audit per request type. |
| Pooling | Unknown/likely missing | Not seen in WorldView; verify. |
| Two places, reserved server, match ticket, teleport | Missing | Single place, one shared session. |
| DataStore profile, session lock, UpdateAsync | Missing | "No saving" in README. |
| Receipts | Partial/unsafe | In-memory `processed` table; ProcessReceipt set, no persistence (known TODO). |
| Rejoin 90s, host=leader, lobby/party | Missing | |
| Match cash pooled, contributions tracked | Partial | Shared gold; no per-player contribution stats, no `ownerUserId`. |
| Results screen / role contribution | Missing | |
| HUD / input priority manager | Partial | Hud 425 + Input 240 lines; not the §16 layout/state manager. |
| Kingdom, production, daily rewards, codes | Missing | Out of Phase 1 except reward service seam. |
| Config-driven, server-side | Exists | `Config.luau` / `systems/config/*.json`: good pattern; values don't match V1. |
| Fixed-point/seeded RNG, deterministic sim, headless test | Exists, keep | `Fixed`, `Rng`, `Sim` purity, replay + bot playtest are reusable. |
| Monetisation rules | Violates | Shop sells 3x speed pass, +50 gold/night, +100 gold, +5 lives: all paid advantages, prohibited (§24, handout §10). Remove/replace with cosmetics. |
| Wake-me-up docs (`design/`, `world-and-story.md`…) | Untouched | Not V1; leave, don't build from them. |

## Recommendation
Keep: `Fixed/Rng`, Heartbeat accumulator pattern, config-first approach, headless test/bot harness, flow-field/waypoint Map idea (verify vs fixed waypoints).
Rebuild with reason: tower/enemy/hero/camera/draft/wave content — the existing game is a different design (colour mixing, fog, 15 waves), so patching it would fight the V1 locks. Keep the old code in place as reference; build V1 in a new `v1/` Roblox project.
Remove: paid-advantage shop items.

## Phase 1 plan (hard-gated, in order)
0. **Camera test place**: dummy enemy, one tower, walking hero, tactical toggle, tower interaction. Gate: feels good or revert.
1. Core loop: central scheduler (20 Hz enemy, 5–10 Hz towers/status, wave speed = prep + spawn interval only), fixed waypoints, one Archer tower, Grunt, cash, match state machine, server-validated placement.
2. Full towers (3 families/6 specs), 4 enemies, boss, pooling.
3. Hero Wall/Mobile, War Horse, Rally Standard.
4. Core Recovery, 3/6/9 shared draft, Wave Director + fallback.
5. Two places, reserved-server handoff + ticket, party/host, rejoin, DataStore + idempotent rewards.
6. Mobile, stress (§23.2), fairness harness, MicroProfiler capture.

## Specification gaps (need owner answer or my proposal)
1. Core Recovery life model: starting core count, core↔life ratio, defeat threshold (§11.5).
2. Co-op/solo cash, kill rewards, tower costs: all unspecified — I'll propose and mark provisional.
3. Draft pool contents (12–15 options): design direction only.
4. Hero/ability/Wall HP, cooldown, mount values: tuning, will be provisional.
5. Baseline low-end mobile device: needs owner's actual device (I propose naming one once you say what you can test on).
6. Whether to keep `D:\game\tower-defense` as the repo root and init git / push to RASAidan/TD-game (empty).
