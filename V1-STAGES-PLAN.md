# Battle stages 2+ (design + test plan, drafted 2026-12-15)
Stage 1 = the current arena (Config `ROUTE`, `OBSTACLES`, `WAVES`, Siege Warden at wave 10). This extends `V1-DIFFICULTY-TEST-PLAN.md`: same rules (pre-register lines, judge the family, placebos must lose, no sim-as-forecast). Everything below is a DRAFT for Aidan to confirm or edit before any build.

## Principles
- Stage 1 stays the tuning anchor. It is not finished (Normal not yet validated), so stages 2+ are designed now but BUILT only after the Normal verdict (Step 4) of the difficulty plan. TERMINOLOGY: "stage" = game level; the difficulty plan's schedule uses "Step N". Otherwise we tune three maps on an unvalidated baseline.
- One new idea per stage, introduced on a roster the player already knows. Stage N reuses stage N-1 towers/enemies and adds exactly one twist.
- Keep the shape: pressure waves 3-5, relief at wave 6, boss wave 10 (or a stage's own finale). Do not flatten it.
- Difficulty tier (Normal/Hard/Nightmare) and stage are separate axes. A stage has a base Normal difficulty; tiers multiply on top. Tiers are not offered until the difficulty plan verdict.

## Proposed stages, tied to the lore regions (DRAFT; lore source: `world-and-story.md` sections 9-10)
Each stage = one region's first map (lore has 5 maps per region; we do one per region for now). Region mechanic becomes the stage's single twist. Names and look follow the bible; game numbers are provisional and "clean up later" per Aidan.
| Stage | Region (House) | Twist (region mechanic, simplified for v1) | Enemy flavour (v1 type -> lore name) | Boss |
|---|---|---|---|---|
| 1 | **Hollow Hills** (Aldervane) | None, teaches basics. Current arena | Grunt=Mistling, Runner=Skitter, Brute=Shellback | Hollowbeast **Old Cragmaw** (mechanics name Siege Warden; lore name now in `Config.ENEMIES`) |
| 2 | **Glasswater Marsh** (Thornwood) | Still water: two lanes either side of a lake, merging near the gate; towers on the shore get a small range bonus ("water reflects beams"). Coverage choice | Skitter share up (~45%); marsh Mistlings | **Nerissa of the Reeds** (Warden stats, reed-lane escorts) |
| 3 | **Cinderpine Woods** (Brannock) | Emberwood trees: a few lit-tree spots give nearby towers a temporary boost, then burn out (use or lose). Armoured Shellbacks in packs, so Siege/Marksman/frost matter | Shellback armour 2 on Grunts, Brute packs | **The Charred Stag** (a Brute stampede finale with a Stag lead) |
| 4 | **Frostbell Peaks** (Vantry) | Bells and ice: bell zones slow enemies, ice patches speed them. Walls block line of sight, so placement is the puzzle | Runner swarms on ice, escorts | **Old Hoarfrost** (Warden stats, frost aura) |
| 5 | **Sunken Aurelan** (contested) | Repair ruined Aurelan lamps mid-run for light/cash; long 15-wave capstone, two bosses | Full roster | Two bosses; the second is **Castor the Gilded**, the Dusk Lord |
Later (not planned yet): 6 Starfall Crater (crystals split beams), 7 Hushlands (endless, fog thickness shifts each wave).
Lore alignment notes: hero is a Keeper/Wick Order defender; draft picks at waves 3/6/9 map to Lesser Lights; Old Light patron powers and Glory are not in v1 and stay out. Mythic Hushborn (nightmare twins) are NOT stage bosses (lore keeps them for Guild Sieges/events); Dusk Lords are.
Each stage still adds exactly one idea on the roster the player knows; no new enemy types are needed for stages 2-4 (armour and counts are config).

## Config shape (code change, not yet done)
Replace the single-arena globals with `C.STAGES = { [1] = { route, obstacles, waves, waveCount, startCash, enemyOverrides, partyHpMult? }, ... }` and `C.MATCH_STAGE = 1`; `Placement`, `EnemyService`, `MatchService`, `BossService` read `Config.STAGES[stage]`. Stage 1 data is the current values, copied unchanged so nothing regresses. Arena geometry (walls, spawn, gate) also needs per-stage build in `tools/build_place.py` (this is the large cost: map art/layout per stage). Rewards: stage multiplier on BRU, provisional x1.0/1.1/1.2/1.3/1.5, cap noted for the economy guards (`V1-ECONOMY-GUARDS.md`).

## Unlocks and progression (proposal)
Win stage N on Normal to unlock stage N+1. Failed matches still pay the partial reward. Stage choice is a lobby/host setting; party size scales as now.

## Pre-registered lines (DRAFT, freeze before first run)
Same shape as Normal stage 1, with a ramp so later stages are harder for the same player:
| Stage | Solo win target | Cores left on win (median) | Notes |
|---|---|---|---|
| 1 | 50-80% | 3-7 | per difficulty plan |
| 2 (Marsh) | 45-75% | 3-6 | waves 1-2 leak 0-1 |
| 3 | 40-70% | 2-6 | needs frost/siege; archers-only should fail |
| 4 | 35-65% | 2-5 | placement quality matters |
| 5 | 25-55% | 1-5 | capstone; two bosses each leak 2-6 |
Party 2-4p: win 40-85%, no party size under 35% or above 90%.
Flags: >90% = too easy, <20% = too hard on any stage. A stage must not be easier than the one before for the same testers (monotonic ramp), checked on testers who played both.
Null/placebo on every stage: `noUpgrade` and `nothing` policies must lose. "Wrong counter" policy per stage: archers-only on stage 3, no-frost on stage 4 should lose or clearly underperform, else the twist is not real.
Fun checks: relief wave exists, each stage feels different (tester one-liner after each: "same as last / different"), no stage where one tower wins everything (win-rate spread across 3 builds under 30 pts).

## Test method
1. Sim first (cheap): `sim.luau` takes a stage definition; run the placebos and 3 build policies, 1000+ seeds, per stage. Only trusted after it passes the ±15 pt validity gate against stage 1 playtest (difficulty plan Step 4).
2. Playtest: per new stage 8-10 solo runs by testers who cleared stage 1; then 3-5 runs each at 2p-4p. Fixed config per stage, no tuning mid-batch, a bug patch restarts that stage's counter.
3. Tune one lever per stage at a time, re-run. Log build id, stage id, hp mult, tier in telemetry `context` (add `stage`).

## Order of work
1. Wait for the difficulty-plan Normal verdict (stage 1 baseline + sim validity).
2. Code: `C.STAGES`, stage-aware services, telemetry `stage`. Stage 1 must replay identically (regression check on sim results).
3. Stage 2 (config + geometry), sim, playtest, tune. Then 3, 4, 5, one at a time.
4. Hard/Nightmare per stage only after Normal of that stage passes.
5. Verdict per stage into `SIM-REPORT.md`.

## Risks
- Map geometry is the biggest cost (`build_place.py`, LOS obstacles, placement ghost, mobile camera). Estimate per stage is days, not hours; stage 4 (LOS puzzle) is the riskiest.
- Enemy HP scaling by party size already exists; stage multipliers stack with it, so keep a single place that multiplies.
- Small samples again: report counts. Do not call a stage balanced from sim alone.

## Questions for Aidan
- Are these 5 stages and twists right, or do you have stage ideas (themes, enemy types, a story order)?
- Build stages only after the Normal verdict (recommended), or start stage 2 code now in parallel?
- Per-stage rewards: bigger BRU for later stages, or flat?
