# Headless balance sim report (2026-12-15)
Tool: `python v1/tools/run_sim.py [seeds]` runs `v1/tools/sim.luau` with `D:\game\luau-tool\luau.exe` against the REAL `Config.luau` (stubs Vector3/Color3).

## Measured vs assumed
Measured: wave/boss outcomes of a simplified model. Assumed (all bias toward UNDER-rating real play): 1-D route; a tower covers `2*sqrt(range^2-12^2)` of the route; hero, horse, Rally, draft, Wave Director and carrier recovery are NOT simulated; leak = -1 core (-3 boss); towers placed greedily by a fixed buy order; no player skill. Only anchor jitter varies between seeds, so results are near-binary. This is a smoke test for structure, NOT a forecast and NOT a balance lock. A real-player playtest is still required.
Pre-registered lines (written before the first run): 2-4 players must not be unwinnable under every policy; a competent policy should win a clear majority with a few cores left; the unupgraded/spam policy should be able to lose.
Revision note: run 1 used evenly-spread towers (unrealistic, humans cluster); I added cluster placement and per-player income as a second pass. Both are shown below.

## Findings
1. **Structural bug found and fixed:** party HP scaled x1.6/2.2/2.8 but cash did not, so 2 and 4 players lost at wave 2 under EVERY policy (0% win). Added `Config.MATCH.partyIncomeMult` (same factors) applied to start cash, kill bounty and wave-clear pay in `MatchService`. With it: 2p 65-82% win, 4p up to 92% (balanced mix); archers-only at 4p fails at the boss. Values provisional.
2. **Horde feel (owner request: overwhelming but possible, with relief):** alive enemies escalate 6 -> 8 -> 12 -> 14 -> 12 -> 10 -> 16 -> 14 -> 18 -> 20, and in solo clustered play leaks cluster in waves 3-5 (1.4/2.9/3.5, enemies reach 98-100% of the route) then WAVE 6 drops to 0 leaks (closest enemy only 24%): that is a real pressure-then-relief rhythm. Wave 8-9 are the second lull before the finale. Keep this shape; do not flatten it.
3. **Opening is the weak spot:** a first purchase of only 2 towers (balanced mix 150+175) leaks all of wave 1-2 and loses solo. 400 start cash buys 2 towers; the first two waves are too unforgiving for a new player. Suggested (not applied, needs playtest): start cash 500, or wave 1 = 4-5 Grunts. Waves 1-2 should feel "easy but alive", the horde grows after.
4. **Boss wave (10)** is the main killer (1.4-7.7 leaks at 4p). Archer-only builds cannot stop it; frost/siege counter-play is required. That is intended, but confirm in real play that the Warden feels beatable and that the hero/horse help.
5. Upgrades matter: no-upgrade policies lose in most cells.

## Next sim work
Add hero/horse/Rally/draft/carrier recovery to the model; 100k-seed runs once variance exists; a pure-Luau module shared with the game so sim and server use identical damage maths; economy sim for the Kingdom (BRU vs building cost) per the economy handout.

## Update: opening cash 400 -> 500 (applied, provisional)
Solo archers build: wins 96.7% with ~2.9 cores left, boss wave still leaks ~4.8 (tense finish), waves 1-4 now leak ~0. The "balanced" 2-tower opening still loses solo in the sim (it ignores the hero, which real players have), so real play must confirm. Kingdom building rows now also show production per 8 h.
