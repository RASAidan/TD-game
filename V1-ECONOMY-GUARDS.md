# Lanternfall V1 - Economy anti-exploit system (2026-12-15)
Principle: the client can never change resources. Every change goes through `Profile.apply` (server only). Rules are data in `Config.ECON` (provisional).

## Exploits considered and the guard for each
| Exploit | Guard | Where |
|---|---|---|
| Double pay (retry, rejoin, two servers) | txId + matchId idempotency; session lock; ledger | ProfileService.apply / grant |
| Lose-fast farming (quit or leak to get the 25% loss pay) | Loss pays only if >= 3 waves cleared; any pay needs >= 90 s match | grant + MatchService.end_ |
| AFK / idle in someone else's match | Paid only if the player's contribution (tower/hero/horse damage, wall seconds, rally buffs) is >= `ECON.minContribution` (300) | MatchService.end_ |
| Host abandons / alt-account host farm | Host left = no pay; daily cap; hourly cap | MatchService, grant |
| Grinding all day for infinite stock | First 10 matches per UTC day pay in full, then 25%; hard 12 paid matches per rolling hour (refused + flagged) | grant |
| Runaway stock from any bug | Hard ceiling per resource = storage base x 4 on EVERY credit (clamped, journaled) | apply |
| Negative or NaN or unknown resource | Rejected (type, NaN, resource name checked) | apply |
| Spending more than owned | Never goes below 0, whole tx refused | apply |
| Daily reward replay / clock change | Server UTC day only; one claim per day; rollback on failed save; no grant when saving is unavailable | TreasuryService |
| Offline production abuse | Server timestamps, 8 h cap per settle, storage cap, fractional carry | KingdomService |
| Unaffordable-forever items (cap deadlock) | Found by sim: TownHall L3 cost exceeded max storage. Fixed: Housing +50%/level, TownHall +25%/level | Config.STORAGE |
| Remote spam | Per-player rate limits on every Request | Main.server, KingdomMain |
| Repeated suspicious behaviour | `Profile.flag` records it; 5 flags freezes that account's rewards (`p.frozen`) pending owner review | ProfileService |

## Abuse test (2026-12-15)
`python v1/tools/run_abuse.py` runs 29 attacks against the real modules (pass lines pre-registered in `V1-ECONOMY-ABUSE-TEST.md`). First run found 9 holes (spin dupe during save outage, clock-skew production, lost rewards on handoff/crash, lock heartbeat never written); all fixed in 0.4.3. Rerun after any economy change.

## Audit trail
Every resource change is in `profile.ledger` (last 100: time, reason, txId, applied delta). Flags in `profile.flags`. Console lines: `[V1Econ] flag ...` and `[V1Econ] no pay user=...: reason`. Match data in DataStore `V1MatchSummaries`.

## Still open (do before trading or real launch)
- Owner admin (Battle request, Creator or Studio only): `{type="admin", cmd="unfreeze"|"audit", userId=}` clears a freeze or prints ledger+flags to the server log. No UI yet; fire it from the Studio command bar/test client.
- Alt-account detection (same device) is impossible in Roblox; daily and hourly caps bound the damage.
- Trading, when added, must reuse `apply` with two-sided escrow (see V1-FUTURE-TRADING-COOP.md).
- Participation now uses damage contribution (credited to tower owner / hero by userId), not kills. Verify in play that tower damage credits the builder.
- Tune ECON numbers after real play; sim shows 3 wins/day completes the Kingdom in ~18-24 days.
- Test list: finish a match in <90 s (no pay), lose at wave 2 (no pay), lose at wave 4 (25%), idle player (no pay), 11th match of the day (25%), same matchId twice (single pay), push a resource over cap (clamped).
