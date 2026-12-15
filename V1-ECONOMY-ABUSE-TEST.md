# Lanternfall V1 - Economy abuse test (retention handout gap 9 / Phase D)

Harness: `v1/tools/abuse.luau`, run with `python v1/tools/run_abuse.py`. It loads the REAL `ProfileService`, `KingdomService`,
`TreasuryService` and `Config` with stand-ins for Roblox (in-memory DataStore with UpdateAsync semantics, fake clock, fake
servers with their own JobId). It tests the server code paths only; it does not prove the live DataStore behaves the same.

## Pre-registered 2026-12-15, BEFORE the harness existed or ran
Hard line (any failure = a bug to fix before real players): **no scenario may create resources that were not earned**
(duplicate pay, a claim counted twice, production above the cap). Second line: **no earned reward may be silently lost**
in a normal flow (handoff, crash after a match, save failure). Everything else is reported as a count.

Suspects written down from reading the code before running (S = expected to fail):

| # | Attack / flow | Pass line |
|---|---|---|
| A1 | Same matchId granted twice on one server | pays once |
| A2 | Same txId applied twice | applies once |
| A3 | Old matchId replayed after 25 more matches and 300 production ticks (S: `recentMatchIds` keeps 20, `txIds` keeps 200) | pays once. Server-only risk (matchId is a server GUID) |
| A4 | Daily spin twice in one UTC day | one claim |
| A5 | Spin when the save fails | no reward kept, claim can be retried |
| A6 | Spin while saving keeps failing, 5 tries in one day (S: rollback txId reused on the 2nd failure) | no reward kept |
| A7 | Spin near the hard cap and the save fails (S: rollback subtracts more than was clamped in) | no reward kept |
| B1 | NaN, +inf, -inf, unknown resource, non-number delta | refused, or clamped at the hard cap |
| B2 | Spend more than owned in one resource of a multi-resource cost | whole tx refused, nothing changes |
| C1 | Away 30 days | at most 8 h of production |
| C2 | Storage full | never above the storage cap |
| C3 | Join/leave every minute for 8 h (settle spam) | total <= continuous total x1.01 + 1 per resource |
| C4 | Server clocks 60 s apart, player hops servers every 5 min for 8 h | total <= continuous total x1.01 + 1 per resource |
| D1-D8 | <90 s match, loss at wave 2, loss at wave 4, idle player, 11th match of the day, 13th in an hour, 5 flags, over hard cap | 0, 0, 25%, 0, 25%, refused + flagged, frozen, clamped |
| D9 | Loss farm (lose at wave 4 on purpose) vs honest wins, per day for 1-10 h of play, family grid of match lengths (win 6/9/12/15 min, loss 1.6/2.5/4 min) | honest wins earn more per day in EVERY cell |
| D10 | Endless vs Normal per minute (assume equal seconds per wave) | Endless never more per minute than Normal |
| E1 | Two servers load the same profile at the same time | second gets a temporary (unsaved) profile, never a second live copy |
| E2 | Kingdom -> Battle: Battle loads before Kingdom has released (S: no wait on a fresh lock) | Battle gets the real profile after a short wait |
| E3 | Battle match longer than 120 s, then Kingdom loads before Battle releases (S: lock heartbeat only in memory, so the lock looks dead) | Kingdom never takes a lock from a live server; the match reward is kept |
| E4 | `Profile.save` after the lock was taken (S: returns true when UpdateAsync was cancelled) | returns false |
| E5 | Battle server crashes after paying a match (no release) (S: rewards only written on release) | reward is in the store |

Match lengths in D9/D10 are ASSUMED (no real run lengths yet: Track A has 0 runs). The grid is judged as a family.

## Results (2026-12-15, same day, after the pre-registration above)
Measured: the harness runs the real server modules with fake Roblox services. Read: nothing external. Assumed: match lengths
in D9 (no real run lengths yet), equal seconds per wave in D10, and that the live DataStore behaves like the fake
(UpdateAsync gets a copy; returning nil cancels the write).

**Run 1 (code as it was): 20/29 pass, 9 fail.** Every pre-registered suspect failed, plus one I had not suspected (C4).
| # | What happened | Kind |
|---|---|---|
| A3 | Old matchId paid again: production ticks and builds used random txIds that pushed real keys out of the 200 window; `recentMatchIds` kept 20 | duplicate pay (server-only path) |
| A6 | 5 spins while saving fails: +50 kept. The rollback reused one txId, so from the 2nd failure the rollback was refused as a duplicate and the reward stayed; released later on leave | **duplicate, player-reachable during a DataStore outage** |
| A7 | Spin at the hard cap, save fails: -7. The rollback took back the full prize although the cap had clamped it | loss |
| C4 | Servers 60 s apart: +10-15% production on a 5 min hop (pre-registered cell), ~2x on a 30 s hop (extra cell). Settle moved `lastSettle` backwards, so skew was paid twice | **unearned production** (needs clock skew; Roblox clocks are usually close) |
| E2 | Kingdom -> Battle: Battle loaded before Kingdom released, got a temporary profile at once: the whole match unpaid and unsaved | loss |
| E3 | Match > 120 s: the lock "heartbeat" only changed memory, so the store's lock looked dead; Kingdom took it, Battle's release (with the match reward) was refused | loss of the match reward |
| E4 | `Profile.save` said true when the write was cancelled (lock held elsewhere) | wrong signal (made A-style rollbacks skip) |
| E5 | Battle crash after paying: reward only written on leave, so lost | loss |

**Fixes (build 0.4.3), all in the real code:**
- `ProfileService`: heartbeat now autosaves every 60 s, which writes the lock time to the store. Load waits up to 20 s (2 s polls) for another server to release before falling back to a temporary profile. `saveId`/`save` return true only if the store took the write. `grant` saves right after paying and keeps 100 matchIds. `apply(..., txId = nil)` = internal, not an idempotency key (production, builds). New `Profile.undo(userId, txId)`: exact undo of what was applied.
- `TreasuryService`: failed save uses `Profile.undo` (exact, repeatable) instead of a negative re-apply.
- `KingdomService`: settle never moves `lastSettle` backwards; production/build pass `txId = nil`; join waits up to 30 s for the profile (load may wait for a handoff). `Analytics` waits the same.

**Run 2 (fixed code): 29/29 pass.** C4 hop cells now 15/14 wood: at most one skew window (60 s) is gained once, inside the x1.01+1 line.
D9 reference (BRU per day, assumed lengths): 2 h of wins at 9 min = 10.75 vs loss-farming at 1.6 min = 3.34; 10 h of wins at 6 min = 32.5 vs 9.1.
Honest wins beat loss-farming in 48/48 cells. Endless never pays more per wave than Normal (max 0.100 = equal at exactly 10 waves).

**Not covered / still open:** the real DataStore (throttling, budgets, cross-server timing) is not tested here; check a published
two-place handoff once place ids exist. A player who joins while their lock is held for more than 20 s (e.g. the old server
crashed less than 120 s ago) still plays on a temporary profile that is never saved. Since build 0.4.4 the player is told (red banner in both places, plus a line on the results screen).
Rerun `python v1/tools/run_abuse.py` after any change to Profile/Kingdom/Treasury or `Config.ECON`.
