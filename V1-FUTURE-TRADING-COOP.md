# Plan: open trading + wider co-op later, without a rebuild (NOT built in V1)

Rule from the handover: no deferred V2+ features in V1. So V1 only gets cheap *seams*; no trade UI, no trade remotes, no listings.

## Seams done now (V1, no new feature)
1. **Single economy door** `Profile.apply(userId, delta, reason, txId)`: idempotent, never negative, journaled (`ledger`, last 100).
   Match rewards, Treasury and (later) building spends and trades all use it. A trade is just two `apply` calls under one trade id.
2. **Schema version + field migration** on load (`SCHEMA`, defaults filled), so adding `items`, `tradeHistory`, `blocks` later never breaks saves.
3. **Session lock** already prevents two servers editing one profile (the hard part of safe trading).
4. **Server authority everywhere**; clients only send requests. Co-op is already userId-based (towers owned by `ownerUserId`, contributions per userId, rejoin slots, tickets with partyUserIds).
5. **Battle cash is never persistent**, so it can never be traded (handout rule).

## Seams to add during Phase 3 (kingdom), still no trading
- Item model: every equipment/cosmetic instance gets `{ id = GUID, def = "...", tradable = false }`. Default non-tradable; flipping a flag later enables it per item type, no data rewrite.
- `Config.TRADABLE = {}` (resources + item defs allowed to trade; empty in V1). One config switch + server check, nothing else.
- Kingdom place keeps players in one server with the profile lock held there, so a trade can be two in-memory `apply` calls + two saves (no cross-server transactions needed in the first version).

## When trading is approved (V2 plan)
- Scope v1 trade: **same Kingdom server, two players, direct swap**, resources + approved items. No marketplace, no Robux, no offline trades, no auctions.
- Flow: propose -> both see identical server-built offer -> both lock -> 5 s cooldown -> both confirm -> server runs `apply` for both (rollback if either save fails) -> journal row on both sides.
- Safety: account-age and play-time gate, daily value/count caps, new-item hold period (e.g. 24 h), block/report, full audit log, tradable flag per item, kill switch in config.
- Compliance: no real-money or Robux trade of progression items; no gambling-like randomness in trades; follow current Roblox trading/economy policies before launch.
- Economy checks: inflation and duplication simulation (handout §7/8) re-run with trading on; resource flows only move between players, never create value.

## Wider co-op later (V2+)
- Parallel lanes and extra enemy types need the wave/route code to take a `lane` argument: keep `Route` and `EnemyService` data-driven (already config-driven) and do not hard-code a single route in new code.
- Kingdom co-op (visiting/helping builds) reuses the same `apply` door and ownership by userId.
- Match ticket carries `version`; bump it when party rules change.

## Open questions for Aidan
1. Trading scope when it comes: resources only, or items/equipment too?
2. Any items that must never be tradable (starter gear, cosmetics bought with Robux)?
3. Is "co-op later" Kingdom co-op (visit/build together) or more battle players/lanes?
