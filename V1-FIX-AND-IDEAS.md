# Lanternfall V1 - Things to fix + planned ideas (notes only, no code touched)
Date 2026-12-15. Companion to V1-DEV-HANDOVER.md. Ideas are NOT V1 scope unless marked "V1-safe"; anything V2+ stays parked per the locked spec.

## A. Things to fix (priority order)

### A1. Must verify first (built, never seen working)
1. Kills, leaks, core steal, carrier recovery (CoreService/EnemyService). Check core count never goes negative, carrier timer matches HUD, Defeat triggers at 0 cores.
2. Draft on waves 3/6/9: vote counts, 15 s timer, majority + deterministic tie-break, modifiers actually applied (Modifiers.luau), leavers' votes ignored.
3. Siege Warden: shield arc, breaker telegraph, phase thresholds 66%/33%, boss wave locked at 1x, boss leak costs 3 cores.
4. Results screen + reward grant: valid win pays 1 BRU, loss 25%, host-left 0; idempotent by matchId (reload/rejoin must not double pay).
5. Hero: auto-attack in Mobile and Wall modes, Wall blocking and taking damage, Bash, Horse mount/recover, HP label, death/respawn behaviour.
6. Tower upgrade visuals + panel (Upgrade/Target/Sell), sell refund 70%, max 16 towers, placement ghost matches server validity, click accuracy after the inset fix.
7. Kingdom: Build/Upgrade (cost deduction via Profile.apply), Daily Reward claim, offline production with 8 h cap, storage clamp, save/load in a PUBLISHED place (DataStore needs API access on).
8. Rejoin: non-host returns within 90 s, keeps slot, towers, cooldowns; host leaving ends match; late joiners kicked from live match.
9. Spawn pad: confirm it is not floating (config says it is inside the arena).

### A2. Known functional gaps
- Siege Warden Advance phase now has war drums (untested in play). Tower line of sight added (obstacles block shots, Config.LOS; untested in play).
- Towers have no line of sight (obstacles do not block shots).
- HandoffService/RejoinService are skeletons: no party validation, ticket expiry/version/unknown-player rejection, loadout snapshot, teleport-failure UI, hero HP restore, host-rejoin policy.
- Blacksmith and Stable only cost resources, they do nothing. Town Hall tiers have no effect. No production-rate display in the Kingdom UI. No Rare materials, research or decorations (handout sinks).
- Kingdom has no "return from battle" arrival flow or reward summary screen.
- No sound anywhere. No loading/transition screens. Placeholder part visuals everywhere.
- Hero skills trimmed on purpose (Config.HERO.disabled: attack, cry, charge). Owner to tune later. Keyboard binds unreliable per owner ("fine for now").

### A3. Robustness / security
- Re-audit every Request type for type/range validation (x, z, id, index, speed) and rate limit coverage on the Kingdom remotes (0.15 s there vs 0.08 s Battle).
- Confirm Profile.apply is the only writer of resources (grep for direct writes before any trading work).
- Studio-only helpers must stay gated by RunService:IsStudio(): free 1000 resources, DebugLog, DebugOverlay, SERVER ERROR toast. Verify none leak to a published server.
- DataStore budget: profile saves on every grant? Check request counts at 4 players, add write coalescing if needed. Session-lock steal at 120 s: test crash recovery.
- Telemetry summary save must be idempotent and not block match end on DataStore failure.
- Remote spam: State broadcast is 5 Hz to all; check payload size with 40 enemies.

### A4. Performance (needs a real baseline phone from the owner)
- Targets to define with the owner: 4 players, 40 enemies, 16 towers, stable frame time on the baseline phone.
- Enemy/tower models are Parts built per spawn: pool/reuse, avoid per-enemy BillboardGui churn (Juice HP bars), cap simultaneous pops/bursts.
- Anchored moves via CFrame at 20 Hz: consider client interpolation, or one folder-level update, if the phone struggles.
- Scheduler maxCatchup = 3: confirm no death spiral under load.

### A5. UX
- Owner called the HUD "super confusing": redesigned (3 pills + hint line), awaiting confirmation. Still to simplify: bottom-right button stack (Start/Speed, hero Bash/Horse/Wall), the left tower panel, the draft panel readability, results text wall (make it a proper table).
- Mobile: touch targets >= 44 px checked on the build bar only. Verify hero buttons, panel buttons, camera pan vs tap-to-place conflicts (tapMaxMovePx = 10).
- Camera: confirm Tab/ButtonY toggle, pan limits so the player can't lose the arena, zoom limits.
- First-time player has no tutorial. A one-line hint exists per phase; consider a 3-step guided first wave.
- Camera button label wraps on narrow screens; widened to 190 px, recheck on phone.

### A6. Code hygiene
- Analyzer nits: SameLineStatement KingdomService ~line 100; ImplicitReturn TowerService.find; CameraController type warnings (standalone analyzer lacks Roblox types).
- Hud.luau is --!nonstrict and growing (215 lines): split into TopBar / TowerBar / Panels / Draft / Results modules before adding more.
- MatchService.request is a long if/elseif chain: table-dispatch it.
- No automated tests exist. Add a headless Luau test for Config sanity (all enemies/towers/waves referenced exist), Profile.apply idempotency/never-negative, and production settle maths.
- Legacy `prototype/` folder (paid-advantage items) is not part of V1: remove or archive.
- build_place.py is custom; if the partner prefers Rojo, `default.project.json` already exists, verify it matches the generator's mapping.

### A7. Process
- Nothing committed since 7f6ef47. Many local changes; when the owner allows, commit in logical chunks (kingdom economy; Battle HUD/juice; hero changes; kingdom place + build script; docs), staging only v1/ and docs.
- Milestone report (spec section 31) not written. Fairness harness not built.

## B. Planned ideas from here (no code yet)

### B1. Next build phase (V1-safe, fundamentals first)
1. **Vertical slice test pass**: play all 10 waves solo, then with 2-4 players in a Studio multi-client test, log every bug into this file.
2. **Balance pass using telemetry**: Telemetry already logs per-wave summaries; build a small offline simulator (Python) over Config to check wave clear times (110 s slow / 70 s fast thresholds), cash curve (startCash 400, waveClear 60+10/wave), tower DPS vs enemy HP/armour, boss kill time. Pre-register pass lines before looking at results.
3. **Economy simulation** before any lock: handout benchmark (wood 15, stone 8, iron 2, gold 11, food 3 per 8 h developed) vs BRU income and building costs; check time-to-first-upgrade and that nothing inflates (COST_GROWTH 1.5).
4. **Finish the Kingdom loop**: arrival summary ("+X wood..."), production rates on each building, collect animation, Blacksmith/Stable as first real sinks (e.g. cosmetic hero banner / horse barding tied to non-power items to respect no-paid-advantage, or small convenience), Town Hall tier gating.
5. **Real two-place handoff**: publish both places, set Config.PLACES, party/ticket validation, failure/retry UI, return-to-Kingdom with reward summary.
6. **Juice and clarity pass**: hit flashes, tower fire audio, wave-start horn, core-steal alarm, boss intro, victory/defeat screen with confetti or ember effects; all lightweight for mobile.
7. **Onboarding**: guided first wave (place first tower, start wave, see a kill, spend cash), skippable.
8. **Accessibility**: colour-blind safe enemy/tower colours (don't rely on red/green), text scale option, reduced-effects toggle.

### B2. Gameplay ideas worth testing (keep inside the locked rules)
- Tower synergy hints: show a tiny icon when Frost + Siege overlap (slowed enemies take splash) to reward placement, no new tower needed.
- Placement heat overlay in prep: show lane coverage so new players see weak spots.
- Wall hero risk/reward: bonus Wall seconds already count in CONTRIB; add a visible "holding the line" meter and a short stagger on the hero when HP hits 0 instead of instant respawn.
- Draft flavour: show which option the team is leaning to and give the loser-voters a tiny cash consolation (tuning only, no new system).
- Wave previews: banner already announces enemy types; add a 3-icon preview of the next wave during Preparation.
- Boss readability: ground telegraph already exists; add a shield-arc indicator and a "break the shield from behind" hint on first encounter.
- Difficulty ladder exists in Config (Normal/Hard/Nightmare = 1/1.3/1.65): expose Hard once Normal is cleared; rewards scale by DIFFICULTY.
- Daily rhythm: Royal Treasury 7-day cycle is already specced; add a visible calendar strip and a Day 7 chest animation.

### B3. Parked (V2+, do NOT build in V1; keep hooks only)
- **Trading / open trade**: plan in V1-FUTURE-TRADING-COOP.md. Hooks already: single economy door with ledger, schema migration, tradable flag. Open questions for the owner: scope (resources vs items), never-tradable items, no Robux. Suggested first step later: same-server direct swap with both-sides confirm, server-escrowed, ledger-journaled; no auction house.
- **Co-op Kingdom / shared base**: needs cross-server ownership model; keep player kingdoms separate until the owner defines co-op.
- More enemies, towers, heroes, mounts, NPCs, maps, endless mode, PvP, guilds, battle pass (only if it stays non-pay-to-win), seasonal events, pets, cosmetics shop (Robux only for pure cosmetics, and only if the owner decides).

### B4. Questions for the owner (decisions that unblock work)
1. Place IDs and permission to enable DataStore API access, so persistence can be tested for real.
2. Logo/key art files uploaded to Roblox and their asset IDs.
3. Baseline phone model for performance targets.
4. Trade scope and what "co-op later" means.
5. Should Blacksmith/Stable be cosmetic-only sinks or small non-power conveniences?
6. Hero skill set to keep after tuning (currently: auto-attack, Wall/Mobile, Horse, Bash).
7. OK to start committing, and in what chunking?

## C. Owner playtest notes (2026-12-15, first full solo win)
Result: Victory, 10/10 cores left, 12 towers, 747 cash unspent, 179 kills, hero 483 dmg (towers 29272), Wall used 5 s. Owner: "fun, kinda easy", "towers need name tags under", "we need more work on towers and upgrades".
Done: name tag under each tower ("Marksman Lv 2"); panel shows next-upgrade Dmg/Range; solo enemy HP +30% (partyHpMult 1.3/2.0/2.7/3.4, provisional). Hero dealt <2% of damage, so the hero barely matters: consider making hero/horse matter more.
Tower and upgrade work to do (owner asked, not built): 
- Upgrades are only x1.3 damage / x1.05 range per level: give each of the 6 specs a distinct level-2 and level-3 perk (e.g. Marksman L3 pierce, Rapid Volley L3 burst, Demolisher L3 bigger blast + burn, Cluster L3 more shells, Deep Freeze L3 brief full stop, Frost Mark L3 spreads mark) so upgrade choices are interesting, not just numbers.
- Upgrade branch choice at L2 (two paths per spec) is a likely fun add but is a V1 scope question for the owner.
- Cash piled up unspent (747): add sinks or tougher mid waves so every purchase decision matters; surface "can upgrade" glow on affordable towers.
- Distinct tower visuals/projectiles per family; range ring on select; targeting mode icon.
- Re-run tools/run_sim.py after tuning; the sim said solo would be hard while real play was easy (hero, draft, Rally, carrier recovery not modelled), so trust playtests over the sim for difficulty.
