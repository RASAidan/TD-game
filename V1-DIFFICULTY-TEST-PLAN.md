# Difficulty test plan (drafted 2026-12-15, run next week)
Goal: decide if solo Normal is right, then design Hard/Nightmare. Pre-register before any run; judge the family of results, never the best cell. "Needs no change" is an acceptable answer.

## Status of the questions
- Normal solo: sim says ~97% win (archers, 500 cash) but omits hero/horse/Rally/draft/carrier recovery; owner playtest said "kinda easy". Real play decides.
- Hard/Nightmare: `Config.DIFFICULTY` (1.0/1.3/1.65) only scales rewards (`MatchService.luau:94`). No enemy stat reads it. Nothing to test until a design exists (Track B).

## Pre-registered lines (DRAFT: Aidan confirms or edits BEFORE Day 1; then frozen)
Normal, solo, new-ish player (first 3 runs):
- Win rate 50-80%. Above 90% = too easy, below 30% = too hard.
- Cores left on a win: median 3-7 of 10. 10/10 or 1/10 are both flags.
- Unspent cash at wave 10 under 300 (747 was the "too easy" signal).
- Waves 1-2 leak 0-1 cores (opening must feel "easy but alive").
- Boss wave: killed by 70%+ of players who reach it; leaks 2-6 cores.
- Pressure then relief shape kept: leaks cluster waves 3-5, relief at wave 6 (SIM-REPORT finding 2).
Normal 2-4 players: win 50-85%, no party size below 40% or above 90%.
Hard (once designed): competent player wins 25-50%. Nightmare: 5-20%.
Null/placebo: no-upgrade policy and "place nothing for 2 waves" must lose on every tier; if they win, the tier is too soft.

## Track A: playtest (the real evidence)
Who: Aidan plus 4-6 others if possible. Tag each tester: new / has played TD. Do not coach during a run.
Runs: min 20 solo Normal total, 5 each of 2p/3p/4p if people are available. Fixed config (no tuning between runs; if a bug forces a patch, restart the counter and log it).
Capture per run (telemetry `[V1Telemetry]` / `V1MatchSummaries` already log result; add a note sheet for the rest):
- result, cores left, wave reached, party size, tester tag, run length
- per-wave leaks, cash on hand at wave start (spend discipline), towers built and tower mix
- hero mode used (wall/mobile), horse used, draft picks
- one-line "felt: bored / right / stressed / unfair" after waves 2, 5, 10 and the point they first wanted to quit
Check first that telemetry already records per-wave leaks and cash; if not, add before the week (small logging change in `MatchService`).

## Track B: sim (cheap, many runs)
Order: (1) extend `sim.luau` with hero, horse, Rally, draft, carrier recovery, importing the game's real damage maths; (2) re-run Normal 1-4p and compare to Track A; (3) only then test Hard/Nightmare candidates.
Candidate multipliers to compare (pre-registered family, not best cell): enemy HP x1.3/1.65; enemy count +30%/+65%; speed +10%/+20%; start cash -20%. Each judged against the Hard/Nightmare lines above.
Validity gate: sim Normal solo must land within the Track A band (+-15 pts win rate) or the sim is not trusted for Hard/Nightmare.
Seeds: add real variance (spawn timing, placement jitter, policy noise) so we do not get binary results; 1000+ seeds per cell.

## Schedule (proposed)
- Day 0: confirm lines, check telemetry, freeze build.
- Days 1-3: Track A solo Normal runs (all testers); Aidan logs. Track B extension in parallel.
- Day 4: read Track A against lines; decide Normal change or none (one change at a time, then retest).
- Day 5: Track B Hard/Nightmare candidates; pick 1-2 for a short playtest.
- Day 6-7: 2-4p runs, short Hard playtest, write result.
Output: `SIM-REPORT.md` update plus a one-page verdict: what was measured, what was assumed, what changes, what remains unknown.

## Risks
- Small sample (tens of runs) cannot show fine differences; report counts, not just rates.
- Testers learn the game; tag run number and compare first-run vs later.
- Studio cannot save or teleport; solo Studio runs are fine for difficulty, party runs need real servers or Team Test.
- Never present sim output as a forecast.

## Applied 2026-12-15 (Day 0 prep, no lines changed)
- Telemetry already logs per-wave leaks, cash at wave start/end, cores, tower mix, draft picks (`V1MatchSummaries`). Added `context` to the summary: build, difficulty, hpMult, incomeMult, startCash, maxTowers, plus final coresLeft, cashLeft, towersAlive. Still NOT logged: hero mode, horse use, per-wave tester "felt" notes (use the note sheet).
- `Config.DIFFICULTY` is now `{reward, hp, startCash}` per tier and the match reads it (enemy HP x, opening cash x). Hard = hp 1.3, Nightmare = hp 1.65 and cash x0.8. These are an untested first candidate from the Track B family, not offered to players; `Config.MATCH_DIFFICULTY` stays Normal.
- Normal solo already carries the owner's "kinda easy" fix: partyHpMult solo 1.3 (this changes the Track A baseline; log it as build 0.1.0 + hp1.3).
- Sim null policies added (`noUpgrade`, `nothing`). Result, 30 seeds, solo: noUpgrade 6.7% win, nothing 0% win. Placebo gate passes (both lose). Balanced/archers still show 100% win in the sim, above the 90% flag, but the sim omits hero/horse/Rally/draft/carriers and was too hard before the owner's real win, so it is NOT trusted until it passes the validity gate (Track B step 1-2).
- Still open: Aidan confirms or edits the pre-registered lines (draft, not yet frozen), then freeze the build. Track B step 1 (hero/horse/Rally/draft/carrier in the sim) not started.

## Steps 2-7 (planned 2026-12-15; Step 1 = Day 0 prep above, done)
TERMINOLOGY (fixed 2026-12-15): in this file the schedule uses **Step N**. The word **stage** is reserved for GAME LEVELS (stage 1 = current Hollow Hills arena, stage 2 = Glasswater Marsh ...; see `V1-STAGES-PLAN.md`). Everything in this plan so far is about stage 1 only. Nothing here changes the pre-registered lines. Each step has an entry gate and an exit output; do not start the next until the gate passes.

### Step 2: Freeze and baseline (Day 0 close, Aidan)
Gate in: Aidan confirms/edits the pre-registered lines. Then freeze: build 0.1.0 + hp1.3 solo, startCash 500, Normal.
Do: (a) confirm `[V1Telemetry]` summary prints `context` in a real Studio run; (b) add hero mode + horse-used to the summary (small `MatchService`/`HeroService` counter) or accept the note sheet; (c) make the note sheet (one row per run: tester tag, run #, result, cores, wave, length, felt@2/5/10, first-quit-wave, hero mode, horse y/n).
Out: frozen build id, lines file signed off, note sheet ready.

### Step 3: Track A solo Normal (Days 1-3)
Do: >=20 solo runs, Aidan plus 4-6 testers, first 3 runs per tester are the scored set; later runs tagged "learned". No coaching, no tuning. A bug patch restarts the counter and is logged.
Parallel (no shared files): Track B step 1 in `sim.luau`: carrier recovery, Rally, hero (wall/mobile), horse charge, draft (pool effects via the real Config), Wave Director; import real damage maths, add variance (spawn timing, placement jitter, policy noise), 1000+ seeds per cell.
Out: raw run table (counts, not just rates).

### Step 4: Read Normal, validity gate (Day 4)
Do: score Track A against the lines (win 50-80%, cores 3-7 median, cash<300 at wave 10, waves 1-2 leak 0-1, boss kill 70%+ with 2-6 leaks, leaks cluster waves 3-5 then relief at 6). Run extended sim Normal solo and compare: within +-15 pts win rate or the sim stays untrusted.
Decision: Normal needs no change / one change (one lever only, then re-run Step 3 at smaller scale). Placebos (noUpgrade, nothing) must still lose.
Out: Normal verdict. If the sim fails the gate, Step 5 becomes playtest-only (no sim-picked tiers).

### Step 5: Hard / Nightmare candidates (Day 5)
Pre-registered family, judged as a family: HP x1.3/x1.65 (current Config), enemy count +30%/+65%, speed +10%/+20%, start cash -20%. Targets: Hard 25-50% win, Nightmare 5-20%, competent policy. Placebos lose on every tier.
Do: run each in the (validated) sim, 1000+ seeds, report win rate, cores, leak-by-wave, boss outcome. Pick 1-2 candidates per tier by fit to the lines, not the best cell. Note that count/speed levers need a code path (`Config.DIFFICULTY` only has hp/startCash/reward now).
Out: shortlist for a short playtest, with what each lever does to the horde shape (relief at wave 6 must survive).

### Step 6: Party and Hard playtest (Days 6-7)
Do: 5 runs each 2p/3p/4p (real server or Team Test; Studio cannot do party saves) on Normal: win 50-85%, no size under 40% or over 90%. Short Hard playtest (8-10 runs) on the shortlist.
Out: counts per cell, flags against lines.

### Step 7: Verdict (Day 7)
Output: update `SIM-REPORT.md` plus a one-page verdict: measured, read (source), assumed, what changes, what stays unknown. Only then decide whether Hard/Nightmare are offered (`MATCH_DIFFICULTY` stays Normal until then). No sim number is presented as a forecast.

### Open questions for Aidan
- RESOLVED 2026-12-15: "stage" = game level (stage 1, stage 2). New maps and per-stage wave sets are planned in `V1-STAGES-PLAN.md`, not here; this plan covers stage 1 only.
- Who are the testers and when does the week start?
- OK to add hero-mode/horse counters to telemetry (small logging change)?

## Pre-registered 2026-12-15 (before the run): 2-player placebo fix
Finding: with the team tower limit at 20+, 2p noUpgrade wins 95-100% in the sim (placebo line fails). Lever: `partyHpMult[2]` in {2.0, 2.2, 2.4, 2.6, 2.8}, 20 seeds. Pick the SMALLEST value with 2p noUpgrade <= 30% win AND 2p balanced >= 50%. If none passes, change nothing and report. Solo is not touched (waits for Track A).
RESULT (same day): sweep not applied. The sim had a bug: it paid party income at `partyHpMult` (solo 1.3, 2p 2.0) instead of the game's `partyIncomeMult` (1.0/1.6/2.2/2.8). Fixed in `tools/sim.luau`. With real income the sim gives solo Normal 0% win for every policy, while the owner wins solo easily, so the sim fails the validity gate by a wide margin (it omits hero, horse, Rally, drafts). The earlier "2p placebo wins 95-100%" came from the overpaying sim and is withdrawn. No party scaling change. Difficulty waits for Track A data or Track B step 1 (hero/horse/draft in the sim).

## Pre-registered 2026-12-15 (before the run): hero-aware sim (Track B step 1, partial)
Added to the sim, each switchable: (1) carriers exactly as the game does (max 2, walk back, 45 s, kill = core back + cash + 10 s immunity, extra leakers while 2 are out cost nothing); (2) hero on foot, auto-attack + bash + body-block, standing at 80% of the route, can be defeated (12 s); (3) Rally Standard; (4) random draft pick at 3/6/9 (modelled mods only); (5) random perk per upgrade (dmg/range/cooldown/radius only). Horse charge is disabled in Config, so the horse is not modelled.
Only real datapoint: owner solo Normal at hp x1.0 won 10/10 cores with 747 unspent (n=1). Plausibility line: sim solo `balanced` at hp x1.0 wins >= 70% with mean cores >= 6, AND `nothing` still 0%. If it fails, the sim stays untrusted. Then report each component's effect (switch one off at a time) at the current hp x1.3. 20 seeds.
RESULT (20 seeds): plausibility line passes (solo hp1.0 balanced 100%, cores 7.2; nothing 0%). BUT every building policy wins 100% with exactly 7 cores (only the boss's -3) at every party size; noUpgrade placebo 100% => placebo line FAILS. Ablation: hero/rally/draft/perks off = no change; carriers off = solo balanced 0%. Cause: in `Core.trySteal`, an enemy that leaks while 2 carriers are out (or no core is stealable) despawns at no cost. That is the difficulty bug.
Pre-registered fix test (before running): new rule `CORE.overflowLeakCores = 1` (leak while it cannot steal = lose 1 core outright; 0 = old rule). Pass: `nothing` 0% and noUpgrade <= 30% at 1/2/4 players. `balanced` reported vs the human band 50-80% but NOT tuned on (sim is a guide).
RESULT of fix test (20 seeds): FAILS its line. noUpgrade wins 100% at 1/2/4p (cores 5.5-7). nothing 0%. Solo balanced 35% (cores 0.4), archers 80%; 2p balanced 100%; 4p balanced 100%, archers 5%. With hero off, solo noUpgrade 75%. Reading: "noUpgrade" is no longer a placebo: with a 20-tower limit and weaker upgrades (x1.15 + perks), building wide without upgrading is a strong real strategy. Only `nothing` is a true null. The overflow-leak rule is KEPT as a bug fix (free leaks), not as tuning; revert with `CORE.overflowLeakCores = 0`. Solo balanced 35% vs owner winning easily means the sim still underrates the `balanced` cluster policy; human data decides. No further tuning from the sim.
