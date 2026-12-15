import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from synth import *
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
def buf(d): return np.zeros(int(d * SR))
S = {}

# blast: siege shell landing. Low thump + dirt spray.
b = buf(0.7); place(b, kick(0.5, 110, 38), 0)
dirt = onepole_sweep(noise(0.6), 4000, 300) * expdec(int(0.6 * SR), 0.12); place(b, dirt * 0.8, 0.005)
S["sfx_blast"] = reverb(b, 0.8, 0.12)

# frost: ice crystals forming. Glassy high partials + airy swish.
b = buf(0.8)
for i, f in enumerate([2637, 3520, 3136, 4186, 2794]):
    place(b, bell(f, 0.5, bright=0.4, tau=0.25) * 0.5, 0.025 * i)
sw = spec_filter(noise(0.5), lo=5000) * np.hanning(int(0.5 * SR)); place(b, sw * 0.25, 0)
S["sfx_frost"] = reverb(b, 1.2, 0.3, damp=9000)

# kill: a fog creature "wakes" into light. Quick rising blip + soft chime. Short (plays often).
b = buf(0.45)
f = sweep(500, 1100, 0.07); blip = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.hanning(len(f)); place(b, blip * 0.6, 0)
place(b, bell(1568, 0.4, bright=0.3, tau=0.2) * 0.7, 0.04)
S["sfx_kill"] = reverb(b, 0.6, 0.15)

# reward: two-note lantern chime, up a fifth.
b = buf(1.1); place(b, bell(1175, 0.9, tau=0.5), 0); place(b, bell(1760, 1.0, tau=0.6), 0.11)
S["sfx_reward"] = reverb(b, 1.4, 0.25)

# alarm: two low warning horn pulses with a tense minor second.
b = buf(1.3)
for at in (0, 0.5):
    place(b, brass(hz(45), 0.4, a=0.02, bright=0.8) + 0.6 * brass(hz(46), 0.4, a=0.02, bright=0.8), at)
S["sfx_alarm"] = reverb(b, 1.0, 0.2)

# boom: boss telegraph rumble.
b = buf(1.6)
r = spec_filter(noise(1.5), hi=180, order=3) * adsr(int(1.5 * SR), 0.06, 0.3, 0.5, 0.9) * 3
place(b, r, 0); place(b, kick(1.0, 70, 30) * 0.8, 0)
S["sfx_boom"] = reverb(b, 1.6, 0.2, damp=1500)

# horn: burst warning horn, swells from D3 up to A3.
b = buf(1.8)
f = np.concatenate([np.full(int(0.35 * SR), hz(50)), np.geomspace(hz(50), hz(57), int(0.15 * SR)), np.full(int(1.0 * SR), hz(57))])
d = len(f) / SR
h = osc(f, d, "saw", harm=24, vib=0.008); env = adsr(len(h), 0.12, 0.2, 0.85, 0.35)
h = spec_filter(h, hi=1800) * env * 0.5 + 0.4 * spec_filter(osc(f / 2, d, "saw", harm=12), hi=600) * env * 0.5
place(b, h, 0)
S["sfx_horn"] = reverb(b, 1.8, 0.3)

# clang / clang2: armour plate struck (Shellback cue). Inharmonic metal.
def metal(base, d, tau):
    t = T(d); x = np.zeros_like(t)
    for r_, a in ((1, 1), (2.32, 0.7), (4.25, 0.5), (6.63, 0.35), (9.38, 0.25), (12.1, 0.15)):
        x += a * np.sin(2 * np.pi * base * r_ * t + rng.uniform(0, 6)) * expdec(len(t), tau / (1 + r_ * 0.15))
    click = spec_filter(noise(0.01), lo=2000); x[: len(click)] += click * 2
    return fade(x, 0.0005, 0.03) * 0.4
S["sfx_clang"] = reverb(metal(330, 0.8, 0.35), 0.9, 0.2)
S["sfx_clang2"] = reverb(metal(262, 1.1, 0.5) + np.pad(kick(0.3, 120, 60) * 0.4, (0, int(1.1 * SR) - int(0.3 * SR))), 1.0, 0.22)

# crack: shell plate cracks. Sharp snap, splinter crackle, falling tone.
b = buf(0.6)
snap = spec_filter(noise(0.012), lo=1500) * 3; place(b, snap, 0)
for i in range(9):
    c = spec_filter(noise(0.02), lo=1200, hi=6000) * expdec(int(0.02 * SR), 0.004)
    place(b, c * rng.uniform(0.4, 1.0), 0.01 + i * rng.uniform(0.012, 0.03))
f = sweep(900, 220, 0.25); place(b, np.sin(2 * np.pi * np.cumsum(f) / SR) * expdec(len(f), 0.07) * 0.5, 0.005)
S["sfx_crack"] = reverb(b, 0.7, 0.15)

# place: tower set down (wood thunk) then its lantern lights (whoosh + glow chime).
b = buf(1.0)
place(b, kick(0.25, 200, 90) * 0.7, 0)
wd = spec_filter(noise(0.08), lo=300, hi=1800) * expdec(int(0.08 * SR), 0.02); place(b, wd * 0.8, 0)
ig = onepole_sweep(noise(0.3), 300, 6000) * np.hanning(int(0.3 * SR)); place(b, ig * 0.5, 0.12)
place(b, bell(880, 0.6, bright=0.3, tau=0.3) * 0.5, 0.3)
S["sfx_place"] = reverb(b, 0.9, 0.18)

# upgrade: rising D major arpeggio of chimes.
b = buf(1.4)
for i, n in enumerate([74, 78, 81, 86]): place(b, bell(hz(n), 0.9, tau=0.45) * (0.7 + 0.1 * i), 0.07 * i)
S["sfx_upgrade"] = reverb(b, 1.4, 0.25)

# sell: coins tumbling, falling in pitch.
b = buf(0.9)
for i in range(7):
    place(b, bell(rng.uniform(2500, 4200) * (1 - i * 0.05), 0.3, bright=0.6, tau=0.12) * rng.uniform(0.4, 0.8), 0.045 * i + rng.uniform(0, 0.02))
S["sfx_sell"] = reverb(b, 0.8, 0.18)

# ui_click: soft wooden tick.
b = buf(0.12)
place(b, np.sin(2 * np.pi * 1500 * T(0.04)) * expdec(int(0.04 * SR), 0.008), 0)
place(b, spec_filter(noise(0.006), lo=2000) * 0.6, 0)
S["sfx_ui_click"] = b

# wave_start: war drum hit, short horn call, cymbal.
b = buf(2.2)
place(b, taiko(65, 1.0), 0); place(b, taiko(80, 0.8) * 0.7, 0.28)
place(b, brass(hz(50), 0.3, a=0.03) * 0.8, 0.5); place(b, brass(hz(57), 0.9, a=0.03) * 0.9, 0.82)
place(b, cym(1.3) * 0.8, 0.82)
S["sfx_wave_start"] = reverb(b, 1.6, 0.25)

# victory: bright brass fanfare in D, bells on top.
b = buf(4.5)
seq = [(62, 0, 0.18), (66, 0.2, 0.18), (69, 0.4, 0.18), (74, 0.6, 1.6)]
for n, at, d in seq: place(b, brass(hz(n), d, a=0.03, bright=1.2) * 0.9, at)
for n in (62, 66, 69): place(b, brass(hz(n - 12), 2.2, a=0.2) * 0.45, 0.6)
for i, n in enumerate([86, 90, 93, 98]): place(b, bell(hz(n), 1.5, tau=0.7) * 0.35, 0.6 + 0.12 * i)
place(b, taiko(60, 1.0) * 0.8, 0.6); place(b, cym(2.0), 0.6)
S["sfx_victory"] = reverb(b, 2.2, 0.3)

# defeat: slow falling brass line in D minor over a low pad, lantern fades.
b = buf(4.8)
for n, at, d in [(69, 0, 0.7), (65, 0.7, 0.7), (62, 1.4, 2.4)]: place(b, brass(hz(n - 12), d, a=0.12, bright=0.6) * 0.8, at)
place(b, pad(hz(38), 4.2, a=0.8, r=1.5, bright=900) * 2.0, 0.1)
place(b, bell(hz(74), 2.5, tau=1.0) * 0.3, 1.4)
S["sfx_defeat"] = reverb(b, 2.5, 0.35, damp=3000)

for k, v in S.items(): write(os.path.join(out, k), master(v, 0.89, 1.2))
print(len(S), "sfx")
