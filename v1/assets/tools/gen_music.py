"""Lanternfall music loops: chord progressions and melodies are composed here from a seeded generator (original)."""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import synth
from synth import *
out = sys.argv[1]; os.makedirs(out, exist_ok=True)

def chord_notes(root, kind):  # midi triad
    return [root, root + (4 if kind == "M" else 3), root + 7]

def melody_for(prog, scale, rr, rhythm_bank, low=67, high=84, motif_bars=2):
    """Motif-based melody: a 2-bar rhythm+contour motif repeated over the progression with variation."""
    notes = []
    bars = len(prog)
    motif = [rhythm_bank[rr.integers(len(rhythm_bank))] for _ in range(motif_bars)]
    contour = rr.integers(-2, 3, size=16)
    prev = (low + high) // 2
    for bi, (root, kind) in enumerate(prog):
        rhythm = motif[bi % motif_bars]
        if bi % 8 >= 6: rhythm = rhythm_bank[rr.integers(len(rhythm_bank))]  # variation near phrase end
        ct = chord_notes(root, kind)
        pos = 0.0
        for k, dur in enumerate(rhythm):
            if dur < 0: pos += -dur; continue
            strong = (pos % 1.0) == 0
            if strong:
                cands = [n + 12 * o for n in ct for o in range(-1, 4) if low <= n + 12 * o <= high]
            else:
                cands = [n for n in scale if low <= n <= high]
            target = prev + contour[k % 16]
            n = min(cands, key=lambda c: abs(c - target) + rr.uniform(0, 1.5))
            notes.append((bi * 4 + pos, dur, n)); prev = n; pos += dur
        if bi % 4 == 3: contour = rr.integers(-2, 3, size=16)
    return notes

def scale_notes(root, steps):
    out = []
    for o in range(-2, 4):
        for s in steps: out.append(root + 12 * o + s)
    return sorted(out)
MAJ, DOR, MIN, PHR = [0, 2, 4, 5, 7, 9, 11], [0, 2, 3, 5, 7, 9, 10], [0, 2, 3, 5, 7, 8, 10], [0, 1, 3, 5, 7, 8, 10]

def render(name, bpm, prog, parts, bars_tail=2.5, seed=1, rev=(2.2, 0.28)):
    beat = 60 / bpm; L = len(prog) * 4 * beat
    tail = bars_tail * 4 * beat
    buf = np.zeros((2, int((L + tail) * SR)))
    for p in parts: p(buf, beat, prog)
    buf = reverb(buf, *rev)[:, : buf.shape[1]]
    n = int(L * SR)
    loop = buf[:, :n].copy(); loop[:, : buf.shape[1] - n] += buf[:, n:]  # fold tail into start = seamless loop
    write(os.path.join(out, name), master(loop, 0.85, 1.6))
    print(name, round(L, 1), "s")

# ---------- KINGDOM: cozy village, 84 bpm, D major ----------
def kingdom():
    rr = np.random.default_rng(11)
    prog = [(62, "M"), (59, "m"), (55, "M"), (57, "M"), (62, "M"), (55, "M"), (64, "m"), (57, "M")] * 2
    def pads(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            for n in chord_notes(r - 12, k): place(buf, pad(hz(n), beat * 4.4, a=0.8, r=1.0, bright=1800) * 0.5, i * 4 * beat, pan=rr.uniform(-.4, .4))
    def arp(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            ct = chord_notes(r, k); pat = [ct[0], ct[1], ct[2], ct[1] + 12 if False else ct[0] + 12, ct[2], ct[1], ct[2], ct[1]]
            for j, n in enumerate(pat): place(buf, pluck(hz(n), 0.9, tone=0.5) * (0.55 if j % 2 else 0.7), i * 4 * beat + j * beat / 2, pan=0.3)
    def bassline(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            place(buf, bass(hz(r - 24), beat * 1.8), i * 4 * beat); place(buf, bass(hz(r - 24 + 7), beat * 1.5) * 0.7, (i * 4 + 2.5) * beat)
    def mel(buf, beat, prog):
        bank = [[1, 1, 2], [1.5, 0.5, 2], [2, 1, 1], [1, -1, 1, 1], [3, 1], [0.5, 0.5, 1, 2]]
        notes = melody_for(prog, scale_notes(62, [0, 2, 4, 7, 9]), rr, bank, 69, 86)
        for at, d, n in notes:
            if at < 16: continue  # melody enters after 4 bars
            place(buf, bell(hz(n), d * beat + 0.8, bright=0.5, tau=0.5) * 0.55, at * beat, pan=-0.25)
    def perc(buf, beat, prog):
        for b in range(len(prog) * 4):
            if b >= 32: place(buf, shaker() * (1.0 if b % 2 else 0.6), b * beat + beat / 2, pan=0.5)
    render("music_kingdom", 84, prog, [pads, arp, bassline, mel, perc], rev=(2.6, 0.32))

# ---------- PREP: battle preparation, 96 bpm, D dorian, calm but alert ----------
def prep():
    rr = np.random.default_rng(23)
    prog = [(62, "m"), (60, "M"), (67, "M"), (62, "m"), (62, "m"), (65, "M"), (60, "M"), (57, "m")] * 2
    def pads(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            for n in chord_notes(r - 12, k): place(buf, pad(hz(n), beat * 4.3, a=0.5, r=0.8, bright=1400) * 0.45, i * 4 * beat, pan=rr.uniform(-.5, .5))
    def ost(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            ct = chord_notes(r, k)
            for j, n in enumerate([ct[0], ct[2], ct[0] + 12, ct[2], ct[1], ct[2], ct[0] + 12, ct[2]]):
                place(buf, pluck(hz(n - 12), 0.5, tone=0.4, tau=0.2) * 0.55, i * 4 * beat + j * beat / 2, pan=-0.3)
    def bassline(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            for q in (0, 1.5, 3): place(buf, bass(hz(r - 24), beat * 1.2, tau=0.25) * (1 if q == 0 else 0.6), (i * 4 + q) * beat)
    def drums(buf, beat, prog):
        for b in range(len(prog) * 4):
            if b % 4 == 0: place(buf, taiko(75, 0.6) * 0.45, b * beat)
            place(buf, shaker() * (0.9 if b % 2 else 0.5), b * beat + beat / 2, pan=0.4)
            if b >= 32 and b % 4 == 2: place(buf, taiko(110, 0.4) * 0.3, b * beat, pan=-0.2)
    def mel(buf, beat, prog):
        bank = [[2, 2], [1, 1, 2], [3, 1], [1.5, 0.5, 2]]
        for at, d, n in melody_for(prog, scale_notes(62, DOR), rr, bank, 62, 79):
            if at >= 32: place(buf, brass(hz(n - 12), d * beat * 0.95, a=0.08, bright=0.6) * 0.35, at * beat, pan=0.15)
    render("music_prep", 96, prog, [pads, ost, bassline, drums, mel], rev=(2.0, 0.25))

# ---------- BATTLE: wave active, 120 bpm, D minor, driving ----------
def battle():
    rr = np.random.default_rng(37)
    prog = [(62, "m"), (58, "M"), (60, "M"), (57, "M"), (62, "m"), (58, "M"), (65, "M"), (57, "M")] * 3
    def drums(buf, beat, prog):
        for b in range(len(prog) * 4):
            bar = b // 4
            if b % 4 in (0, 2) or (b % 8 == 7): place(buf, kick(0.4), b * beat)
            if b % 4 in (1, 3): place(buf, snare(), b * beat, pan=0.05)
            for e in (0, 0.5): place(buf, hat(), (b + e) * beat, pan=0.35)
            if bar % 8 == 7 and b % 4 == 3:  # fill
                for e in (0.25, 0.5, 0.75): place(buf, snare() * 0.6, (b + e) * beat)
            if b % 32 == 0: place(buf, cym(1.6), b * beat, pan=-0.3)
    def bassline(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            for e in range(8):
                n = r - 24 + (12 if e in (3, 7) else 0)
                place(buf, bass(hz(n), beat * 0.45, tau=0.15) * (1 if e % 2 == 0 else 0.75), (i * 4 + e * 0.5) * beat)
    def strings(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            for n in chord_notes(r - 12, k): place(buf, pad(hz(n), beat * 4.2, a=0.15, r=0.4, bright=2600) * 0.38, i * 4 * beat, pan=rr.uniform(-.6, .6))
            ct = chord_notes(r, k)  # staccato string ostinato
            for j in range(8): place(buf, pluck(hz(ct[j % 3]), 0.25, tone=0.7, tau=0.08) * 0.35, (i * 4 + j * 0.5) * beat, pan=-0.45)
    def mel(buf, beat, prog):
        bank = [[1, 1, 1, 1], [1.5, 0.5, 1, 1], [0.5, 0.5, 1, 2], [2, 1, 1], [1, 0.5, 0.5, 2]]
        for at, d, n in melody_for(prog, scale_notes(62, MIN), rr, bank, 62, 81):
            if at < 16 or 64 <= at < 72: continue
            place(buf, brass(hz(n), d * beat * 0.9, a=0.03, bright=1.1) * 0.5, at * beat, pan=0.2)
            place(buf, brass(hz(n - 12), d * beat * 0.9, a=0.03, bright=0.7) * 0.25, at * beat, pan=-0.1)
    render("music_battle", 120, prog, [drums, bassline, strings, mel], rev=(1.6, 0.2))

# ---------- BOSS: Old Cragmaw, 132 bpm, D phrygian, war drums ----------
def boss():
    rr = np.random.default_rng(53)
    prog = [(62, "m"), (63, "M"), (62, "m"), (60, "M"), (62, "m"), (63, "M"), (58, "M"), (61, "M")] * 3
    def drums(buf, beat, prog):
        pat = [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0]  # 16th-ish taiko groove over 2 beats x 8
        for b in range(len(prog) * 4):
            place(buf, kick(0.35, 120, 40) * 0.8, b * beat)
            for s in range(4):
                if pat[(b % 4) * 4 + s]: place(buf, taiko(62 + 10 * (s % 2), 0.6) * (0.9 if s == 0 else 0.55), (b + s / 4) * beat, pan=(-0.3 if s % 2 else 0.3))
            if b % 2 == 1: place(buf, snare() * 0.7, b * beat)
            place(buf, hat() * 0.8, (b + 0.5) * beat, pan=0.4)
            if b % 16 == 0: place(buf, cym(1.8) * 1.2, b * beat)
    def low(buf, beat, prog):
        for i, (r, k) in enumerate(prog):
            for n in chord_notes(r - 24, k): place(buf, pad(hz(n), beat * 4.1, a=0.05, r=0.3, bright=900, voices=4) * 0.5, i * 4 * beat)
            for e in range(8): place(buf, bass(hz(r - 24), beat * 0.4, tau=0.12), (i * 4 + e * 0.5) * beat)
            if i % 2 == 0:  # brass stabs
                for q in (0, 1.5):
                    for n in chord_notes(r - 12, k): place(buf, brass(hz(n), beat * 0.6, a=0.02, bright=1.3) * 0.32, (i * 4 + q) * beat, pan=rr.uniform(-.3, .3))
    def mel(buf, beat, prog):
        bank = [[2, 2], [1, 1, 2], [3, 1], [1.5, 0.5, 2], [0.5, 0.5, 1, 2]]
        for at, d, n in melody_for(prog, scale_notes(62, PHR), rr, bank, 62, 79):
            if at < 32: continue
            place(buf, brass(hz(n), d * beat * 0.95, a=0.05, bright=1.0) * 0.5, at * beat)
            place(buf, pad(hz(n + 12), d * beat, a=0.05, r=0.2, bright=3000, voices=2) * 0.35, at * beat, pan=0.3)
    render("music_boss", 132, prog, [drums, low, mel], rev=(1.8, 0.22))

which = sys.argv[2:] or ["kingdom", "prep", "battle", "boss"]
for w in which: globals()[w]()
