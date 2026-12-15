"""Lanternfall data collector. Reads [V1Telemetry] / [V1Feedback] lines, keeps one row per match, prints a report vs the pre-registered lines.

Usage (from v1/):
  python tools/collect.py                      # scans Roblox Studio logs under %LOCALAPPDATA%\\Roblox\\logs
  python tools/collect.py output.txt more.log  # or any saved Output / server-log text (copy from Studio Output or Creator Hub logs)
  python tools/collect.py --tester aidan       # tag NEW runs found in this pass (tag is kept; existing runs keep theirs)
Writes v1/data/runs.csv (one row/match), waves.csv (one row/wave), notes.csv (felt, tutorial steps), feedback.csv, runs.jsonl (raw, dedup by matchId),
sessions.csv + events.csv (player-level [V1Session]/[V1Event] lines: return cohorts D1/D7, town build, offline collection, spin, device).
Measured only: counts from real play. Small samples: read counts, not rates. Never a forecast.
"""
import csv, glob, json, os, statistics, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")
os.makedirs(DATA, exist_ok=True)
RAW = os.path.join(DATA, "runs.jsonl")
FB = os.path.join(DATA, "feedback.jsonl")


def scan(paths):
    runs, fbs = [], []
    for p in paths:
        try:
            with open(p, encoding="utf-8", errors="ignore") as f:
                for line in f:
                    for tag, out in (("[V1Telemetry] ", runs), ("[V1Feedback] ", fbs)):
                        i = line.find(tag)
                        if i >= 0:
                            try:
                                out.append(json.loads(line[i + len(tag):]))
                            except ValueError:
                                pass
        except OSError:
            pass
    return runs, fbs


def scan_short(paths):
    """Rebuild runs from the short [V1Run]/[V1Wave]/[V1Note] lines (Studio logs cut lines at ~940 chars)."""
    runs = {}
    for p in paths:
        try:
            for line in open(p, encoding="utf-8", errors="ignore"):
                for tag in ("[V1Run] ", "[V1Wave] ", "[V1Note] "):
                    i = line.find(tag)
                    if i < 0: continue
                    try: d = json.loads(line[i + len(tag):])
                    except ValueError: break
                    r = runs.setdefault(d["mid"], {"matchId": d["mid"], "waves": [], "notes": [], "context": {}})
                    if tag == "[V1Wave] ":
                        r["waves"] = [w for w in r["waves"] if w["wave"] != d["w"]] + [{"wave": d["w"], "leaks": d["leaks"], "kills": d["kills"], "cashStart": d["c0"], "cashEnd": d["c1"], "coresStart": d["k0"], "coresEnd": d["k1"], "clearSeconds": d["sec"]}]
                    elif tag == "[V1Note] ":
                        r["notes"].append({"t": d["t"], "k": d["k"], "d": d["d"]})
                    else:  # latest run line wins (InProgress -> final)
                        r.update({"startedAt": d["at"], "partySize": d["party"], "result": d["result"], "reason": d["reason"], "durationSec": d["dur"],
                                  "wavesCleared": d["waves"], "leaks": d["leaks"], "peakEnemies": d["peak"], "counts": d.get("counts") or {}, "leakBy": d.get("leakBy") or {},
                                  "byTower": {k: {"built": v} for k, v in (d.get("mix") or {}).items()}})
                        r["context"] = {"build": d.get("build"), "hpMult": d.get("hp"), "startCash": d.get("cash0"), "coresLeft": d.get("coresLeft"), "cashLeft": d.get("cashLeft")}
                    break
        except OSError:
            pass
    return [r for r in runs.values() if "result" in r]


def scan_player(paths):
    """[V1Session] (one per join) and [V1Event] (town actions, device) lines. Dedup by the exact line content."""
    out = {"[V1Session] ": {}, "[V1Event] ": {}}
    for p in paths:
        try:
            for line in open(p, encoding="utf-8", errors="ignore"):
                for tag, bucket in out.items():
                    i = line.find(tag)
                    if i < 0: continue
                    try: d = json.loads(line[i + len(tag):])
                    except ValueError: break
                    bucket[json.dumps(d, sort_keys=True)] = d
                    break
        except OSError:
            pass
    return list(out["[V1Session] "].values()), list(out["[V1Event] "].values())


def save_jsonl(path, new):
    """Append-dedup store so sessions/events survive Studio log rotation."""
    have = {}
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            try: d = json.loads(line); have[json.dumps(d, sort_keys=True)] = d
            except ValueError: pass
    for d in new: have.setdefault(json.dumps(d, sort_keys=True), d)
    with open(path, "w", encoding="utf-8") as f:
        for d in have.values(): f.write(json.dumps(d) + "\n")
    return list(have.values())


def player_report(sess, evs):
    """Counts only. Real D1/D7 needs published-game players; Studio sessions are the developer."""
    if not sess and not evs: return
    real = [x for x in sess if not x.get("temp")]
    users = {x["u"] for x in real}
    d1 = {x["u"] for x in real if x.get("dN") == 1}
    d7 = {x["u"] for x in real if x.get("dN") == 7}
    new = {x["u"] for x in real if x.get("new")}
    print(f"\nPlayer sessions: {len(sess)} lines ({len(sess) - len(real)} temporary/Studio profiles, excluded below)")
    print(f"  users {len(users)}, first-seen here {len(new)}, returned on day 1: {len(d1 & new)}/{len(new)}, day 7: {len(d7 & new)}/{len(new)} (only users first seen in this data count)")
    kinds = {}
    for e in evs: kinds[e.get("k")] = kinds.get(e.get("k"), 0) + 1
    if kinds: print("  events: " + ", ".join(f"{k} {n}" for k, n in sorted(kinds.items())))
    dev = [e["d"] for e in evs if e.get("k") == "device"]
    if dev: print(f"  device (kingdom joins): touch {sum(1 for d in dev if d.get('touch'))}/{len(dev)}, gamepad {sum(1 for d in dev if d.get('pad'))}/{len(dev)}")


def load(p):
    out = {}
    if os.path.exists(p):
        for line in open(p, encoding="utf-8"):
            try:
                d = json.loads(line)
                out[d.get("matchId") or json.dumps(d, sort_keys=True)] = d
            except ValueError:
                pass
    return out


def main():
    args = sys.argv[1:]
    tester = None
    if "--tester" in args:
        i = args.index("--tester"); tester = args[i + 1]; del args[i:i + 2]
    paths = args or glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "logs", "**", "*.log"), recursive=True)
    runs = load(RAW); fbs = load(FB)
    new_runs, new_fbs = scan(paths)
    new_runs += scan_short(paths)
    for r in new_runs:
        if r.get('matchId') in runs and runs[r['matchId']].get('result') == 'InProgress': del runs[r['matchId']]  # upgrade partial records
    added = 0
    for r in new_runs:
        k = r.get("matchId")
        if k and k not in runs:
            r["tester"] = tester or "unknown"; runs[k] = r; added += 1
    for fb in new_fbs:
        fbs.setdefault(json.dumps(fb, sort_keys=True), fb)
    with open(RAW, "w", encoding="utf-8") as f:
        for r in runs.values(): f.write(json.dumps(r) + "\n")
    with open(FB, "w", encoding="utf-8") as f:
        for r in fbs.values(): f.write(json.dumps(r) + "\n")
    print(f"scanned {len(paths)} files, {len(new_runs)} match lines, {added} NEW runs, {len(runs)} total")

    rows, wrows, nrows = [], [], []
    for i, r in enumerate(sorted(runs.values(), key=lambda d: d.get("startedAt", 0)), 1):
        ctx, c, cnt = r.get("context") or {}, r.get("counts") or {}, {}
        waves = r.get("waves") or []
        felt = [n["d"]["v"] + "@" + n["d"]["at"] for n in (r.get("notes") or []) if n.get("k") == "felt"]
        bt = r.get("byTower") or {}
        rows.append({
            "run": i, "matchId": r.get("matchId"), "tester": r.get("tester"), "startedAt": r.get("startedAt"), "build": ctx.get("build"),
            "party": r.get("partySize"), "result": r.get("result"), "reason": r.get("reason"), "wavesCleared": r.get("wavesCleared"),
            "coresLeft": ctx.get("coresLeft"), "cashLeft": ctx.get("cashLeft"), "startCash": ctx.get("startCash"), "hpMult": ctx.get("hpMult"),
            "difficulty": ctx.get("difficulty"), "durationSec": r.get("durationSec"), "leaks": r.get("leaks"), "peakEnemies": r.get("peakEnemies"),
            "towersPlaced": c.get("towersPlaced", 0), "heroToWall": c.get("heroToWall", 0), "heroToMobile": c.get("heroToMobile", 0),
            "horseMounts": c.get("horseMounts", 0), "horseCharges": c.get("horseCharges", 0),
            "towerMix": ";".join(f"{k}:{v.get('built', 0)}" for k, v in bt.items()), "felt": " ".join(felt),
            "cashAtWave10": next((w.get("cashStart") for w in waves if w.get("wave") == 10), ""),
            "leaksW1_2": sum(w.get("leaks", 0) for w in waves if w.get("wave") in (1, 2)),
            "bossLeaks": next((w.get("leaks") for w in waves if w.get("wave") == 10), ""),
        })
        for w in waves:
            wrows.append({"matchId": r.get("matchId"), "wave": w.get("wave"), "leaks": w.get("leaks"), "kills": w.get("kills"),
                          "cashStart": w.get("cashStart"), "cashEnd": w.get("cashEnd"), "coresStart": w.get("coresStart"),
                          "coresEnd": w.get("coresEnd"), "clearSeconds": w.get("clearSeconds")})
        for n in r.get("notes") or []:
            nrows.append({"matchId": r.get("matchId"), "t": n.get("t"), "kind": n.get("k"), "data": json.dumps(n.get("d"))})

    def write(name, rs):
        if not rs: return
        with open(os.path.join(DATA, name), "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=list(rs[0].keys())); w.writeheader(); w.writerows(rs)
    write("runs.csv", rows); write("waves.csv", wrows); write("notes.csv", nrows)
    with open(os.path.join(DATA, "feedback.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f); w.writerow(["json"]); [w.writerow([json.dumps(x)]) for x in fbs.values()]

    report(rows, runs)

    ps, pe = scan_player(paths)
    sess = save_jsonl(os.path.join(DATA, "sessions.jsonl"), ps)
    evs = save_jsonl(os.path.join(DATA, "events.jsonl"), pe)
    write("sessions.csv", [{"u": x.get("u"), "place": x.get("p"), "t": x.get("t"), "new": x.get("new"), "n": x.get("n"), "days": x.get("days"),
                            "dN": x.get("dN"), "gap": x.get("gap"), "matches": x.get("matches"), "temp": x.get("temp")} for x in sess])
    write("events.csv", [{"u": x.get("u"), "place": x.get("p"), "t": x.get("t"), "kind": x.get("k"), "data": json.dumps(x.get("d"))} for x in evs])
    player_report(sess, evs)


def report(rows, runs):
    if not rows:
        print("no runs yet"); return
    for label, sel in (("SOLO", [r for r in rows if r["party"] == 1]), ("2-4P", [r for r in rows if (r["party"] or 0) > 1])):
        if not sel: continue
        wins = [r for r in sel if r["result"] == "Victory"]
        n = len(sel)
        print(f"\n[{label}] runs={n} wins={len(wins)} ({100 * len(wins) // n}%)  lines: solo win 50-80%, >90% too easy, <30% too hard")
        if wins:
            cl = [r["coresLeft"] for r in wins if r["coresLeft"] is not None]
            if cl: print(f"  cores left on win: median {statistics.median(cl)} (line 3-7), values {sorted(cl)}")
        c10 = [r["cashAtWave10"] for r in sel if r["cashAtWave10"] != ""]
        if c10: print(f"  cash at wave 10 start: median {statistics.median(c10)} (line: under 300), values {sorted(c10)}")
        print(f"  waves 1-2 leaks per run: {[r['leaksW1_2'] for r in sel]} (line 0-1)")
        bl = [r["bossLeaks"] for r in sel if r["bossLeaks"] != ""]
        if bl: print(f"  boss-wave leaks: {sorted(bl)} (line 2-6)")
        dur = [r["durationSec"] for r in sel if r["durationSec"]]
        if dur: print(f"  run length min: {round(min(dur) / 60, 1)} median {round(statistics.median(dur) / 60, 1)} max {round(max(dur) / 60, 1)} (handout target ~17)")
        print(f"  hero Wall used in {sum(1 for r in sel if r['heroToWall'])}/{n} runs, horse in {sum(1 for r in sel if r['horseMounts'])}/{n}")
        felt = {}
        for r in sel:
            for t in (r["felt"] or "").split():
                felt[t] = felt.get(t, 0) + 1
        if felt: print("  felt:", dict(sorted(felt.items())))
    # per-wave leak profile (pressure then relief shape: leaks cluster waves 3-5, relief at 6)
    byw = {}
    for r in runs.values():
        if r.get("partySize") == 1:
            for w in r.get("waves") or []:
                byw.setdefault(w.get("wave"), []).append(w.get("leaks", 0))
    if byw:
        print("\nSolo mean leaks by wave:", {k: round(sum(v) / len(v), 1) for k, v in sorted(byw.items())})
    tmix = {}
    for r in rows:
        for part in (r["towerMix"] or "").split(";"):
            if ":" in part:
                k, v = part.split(":"); tmix[k] = tmix.get(k, 0) + int(v)
    if tmix: print("Towers built (all runs):", dict(sorted(tmix.items(), key=lambda x: -x[1])))
    print("\nFiles: data/runs.csv, waves.csv, notes.csv, feedback.csv. Counts are small: do not over-read rates.")


if __name__ == "__main__":
    main()
