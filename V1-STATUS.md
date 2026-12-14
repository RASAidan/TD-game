# Lanternfall V1 status (end of session 2026-12-15)

Built (all in `v1/`, build with `python v1/tools/build_place.py`, check with `D:\game\luau-tool\luau-compile.exe --text <file>`):
camera (third person + tactical pan/zoom), battle loop, 6 towers, hero/horse/Rally, Core Recovery, shared draft (waves 3/6/9),
Wave Director (+-5%, `Config.DIRECTOR.enabled=false` = fixed waves), Siege Warden phases, results screen, telemetry, session-locked
profile (5 kingdom resources, BRU x difficulty, idempotent by matchId), handoff + rejoin skeletons.

Verified: place opens and plays in Studio (HUD, start match, place tower, spawn, speed, tactical camera). All files compile.
NOT verified: kills/leaks/core steal, draft, boss phases, results screen, rejoin, DataStore (needs Studio Output errors).

Next week (Phase 3 start): 
1. Playtest in Studio, paste Output errors. 2. Set Config.PLACES ids, finish Handoff (party/ticket checks) and Rejoin restore.
3. Kingdom place: Royal Treasury (7-claim, UTC), production (8 h cap), building sinks per the economy handout.
4. Mobile/stress passes (4 players, 40 enemies, 16 towers), keyboard binds not working (known), Warden Advance behaviour, tower line of sight.
5. Upload logo/key art and set Config.ASSETS ids; get Studio asset names/IDs.
