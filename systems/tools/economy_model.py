"""Lanternfall economy model (v1).

Reads ../config/*.json and simulates day by day how fast three player types
progress: free, VIP + pass (~$10/month), and whale (~$300/month).
Checks the store rule: free time-to-progress <= 1.5x the VIP+pass player.

Run:  python economy_model.py            (prints the summary table)
      python economy_model.py --tables   (also prints cost tables used in the spec)

It is a rough model, not a forecast. Skill is the same for all three players;
stars come from clearing tiers the player's tower level can handle.
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
CFG = os.path.join(HERE, "..", "config")


def load(name):
    with open(os.path.join(CFG, name + ".json"), encoding="utf-8") as f:
        return json.load(f)


def curve(c, x):
    """Evaluate a curve object from the config (see systems-spec.md section 2)."""
    t = c["type"]
    x0 = c.get("x0", 0)
    if t == "linear":
        v = c["a"] + c["b"] * (x - x0)
    elif t == "exp":
        v = c["a"] * c["b"] ** (x - x0)
    elif t == "pow":
        v = c.get("plus", 0) + c["a"] * x ** c["b"]
    else:
        raise ValueError(t)
    r = c.get("round")
    if r:
        v = round(v / r) * r
    if "max" in c:
        v = min(v, c["max"])
    if "min" in c:
        v = max(v, c["min"])
    return v


eco, tow, pro, sto, her = load("economy"), load("towers"), load("progression"), load("store"), load("heroes")
LH = pro["lighthouse"]["levels"]
LVL = tow["metaLevel"]["upgradeCost"]
REC = load("waves")["tiers"]["recommendedTowerLevel"]
OIL = pro["buildings"][0]


def tower_cost(level):
    return curve(LVL["coins"], level), curve(LVL["shards"], level), curve(LVL["timerSeconds"], level)


def gem_skip(seconds):
    return 0 if seconds <= 60 else math.ceil(20 * (seconds / 3600) ** 0.75)


PLAYERS = {
    # nights/day, oil collections/day, coin mult on nights, $ per month, uses daily shard bundles
    "free": dict(nights=4, collects=3, nightMult=1.0, usdMonth=0, passPremium=False),
    "vip_pass": dict(nights=4, collects=3, nightMult=1.5, usdMonth=10, passPremium=True),
    "whale": dict(nights=4, collects=3, nightMult=1.5, usdMonth=300, passPremium=True),
}


CORE = 8  # towers a player actually levels (loadout 4 + swaps)


def simulate(kind, days=400):
    P = PLAYERS[kind]
    lh, oil = 1, 1
    towers = {t["id"]: 1 for t in tow["towers"] if t["unlock"]["lighthouse"] == 1}
    coins, shards, gems, stars = 0, {k: 0 for k in towers}, 0, 0
    lh_busy = 0          # seconds left on the Lighthouse timer
    wk_busy = 0          # seconds of workshop queue left (1-3 slots)
    reached = {1: 0}
    snap = {}
    stars_taken = set()
    usd_day = P["usdMonth"] / 30
    for day in range(1, days + 1):
        # unlock towers
        for t in tow["towers"]:
            if t["unlock"]["lighthouse"] <= lh and t["id"] not in towers:
                towers[t["id"]] = 1
                shards[t["id"]] = 0
        avg = sum(towers.values()) / len(towers)
        # nights: play the hardest tier you can 3-star, new stars first
        regions = 1 + (lh >= 4) + (lh >= 6) + (lh >= 7) + (lh >= 8) + (lh >= 9) + (lh >= 10)
        max_tier = max([i + 1 for i, r in enumerate(REC) if r <= avg + 1] or [1])
        for _ in range(P["nights"]):
            new = None
            for reg in range(1, regions + 1):
                for m in range(1, 6):
                    for tier in range(1, max_tier + 1):
                        if (reg, m, tier) not in stars_taken:
                            new = (reg, m, tier)
                            break
                    if new: break
                if new: break
            if new:
                stars_taken.add(new); stars += 3
                reg, tier = new[0], new[2]
            else:
                reg, tier = regions, max_tier
            c = round((30 + 10 * tier) * (1 + 0.2 * (reg - 1)) / 5) * 5
            coins += c * P["nightMult"]
            sh = 4 + 2 * tier
            core = sorted(towers)[:CORE]  # player focuses a core set of towers
            for k in core:
                shards[k] += sh / len(core)
            if new:
                gems += 5 + 5
        # oil press, dailies, pass
        rate = curve(OIL["coinsPerHour"], oil)
        coins += rate * min(24, P["collects"] * 4)
        coins += 150 * 3
        gems += 15
        pass_coins = 2500 if P["passPremium"] else 1000   # per season of 42 days
        coins += pass_coins / 42
        gems += (450 if P["passPremium"] else 150) / 42
        if P["passPremium"]:
            gems += 20  # VIP daily gems
        # money
        if usd_day:
            spend = usd_day
            if kind == "whale":
                # daily shard bundle for up to 2 towers, rest as gems for skips and coins
                for k in sorted(sorted(towers)[:CORE], key=towers.get)[:2]:
                    if spend >= 2.99:
                        shards[k] += 60; spend -= 2.99
                gems += spend / 19.99 * 2400 * 0.5
                coins += spend / 9.99 * 20000 * 0.5
            else:
                spend -= 10 / 30  # VIP + pass already modelled
        # timers tick a day
        lh_busy = max(0, lh_busy - 86400)
        wk_slots = 1 + (lh >= 4) + (lh >= 8)
        wk_busy = max(0, wk_busy - 86400 * wk_slots)
        # skip timers with gems
        for _ in range(2):
            if lh_busy and gems >= gem_skip(lh_busy):
                gems -= gem_skip(lh_busy); lh_busy = 0
        # spend coins: Lighthouse first
        if lh < 10 and lh_busy == 0:
            nxt = LH[lh]
            if stars >= nxt["stars"] and coins >= nxt["coins"]:
                coins -= nxt["coins"]; lh_busy = nxt["timerSeconds"]
                if gems >= gem_skip(lh_busy):
                    gems -= gem_skip(lh_busy); lh_busy = 0
                lh += 1
                reached[lh] = day + (1 if lh_busy else 0)
        if oil < lh:
            c = curve(OIL["upgrade"]["coins"], oil + 1)
            if coins >= c:
                coins -= c; oil += 1
        # tower levels: lowest first, workshop queue limits a day's timers
        cap = LH[lh - 1]["maxTowerLevel"]
        for _ in range(30):
            core = sorted(towers)[:CORE]
            k = min(core, key=towers.get)
            L = towers[k] + 1
            if L > cap: break
            c, s, t = tower_cost(L)
            if coins < c or shards[k] < s: break
            if wk_busy > 86400 * wk_slots:
                if gems >= gem_skip(t):
                    gems -= gem_skip(t)
                else:
                    break
            else:
                wk_busy += t
            coins -= c; shards[k] -= s; towers[k] = L
        if day in (30, 90, 180):
            core = sorted(towers)[:CORE]
            snap[day] = (lh, round(sum(towers[k] for k in core) / len(core), 1))
    return reached, snap


def main():
    res = {k: simulate(k) for k in PLAYERS}
    print("Days to reach Lighthouse level (model v2)")
    print("LH  free  vip+pass  whale  free/vip")
    for lv in range(2, 11):
        f = res["free"][0].get(lv); v = res["vip_pass"][0].get(lv); w = res["whale"][0].get(lv)
        ratio = f"{f / v:.2f}" if f and v else "-"
        flag = "  <-- over 1.5x" if f and v and f / v > 1.5 else ""
        print(f"{lv:>2}  {f!s:>4}  {v!s:>8}  {w!s:>5}  {ratio:>8}{flag}")
    print("\nLighthouse / average tower level on day 30, 90, 180")
    for k in PLAYERS:
        print(f"{k:>9}", "  ".join(f"d{d}: LH{v[0]} avg L{v[1]}" for d, v in sorted(res[k][1].items())))
    if "--tables" in sys.argv:
        print("\nTower/hero level cost table (to reach level L)")
        print("L  coins  shards  timer   | hero coins sigils timer")
        HC = her["metaRank"]["upgradeCost"]
        for L in range(2, 16):
            c, s, t = tower_cost(L)
            hc, hs, ht = curve(HC["coins"], L), curve(HC["sigils"], L), curve(HC["timerSeconds"], L)
            print(f"{L:>2} {c:>6} {s:>6} {t/3600:>6.1f}h  | {hc:>6} {hs:>5} {ht/3600:>6.1f}h")
        print("\nGem skip:", {h: gem_skip(h * 3600) for h in (1, 4, 8, 24, 48)})
        print("Oil Press coins/hour:", [curve(OIL['coinsPerHour'], l) for l in range(1, 11)])


if __name__ == "__main__":
    main()
