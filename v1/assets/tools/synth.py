"""Lanternfall audio: every sound is synthesized from scratch here (sine/saw/noise math), so all output is original.
Run: python3 synth.py <outdir>. Writes .wav then converts to .ogg with ffmpeg."""
import numpy as np, wave, subprocess, sys, os
SR = 44100
rng = np.random.default_rng(7)

def T(d): return np.arange(int(d * SR)) / SR
def hz(n): return 440.0 * 2 ** ((n - 69) / 12)  # midi -> Hz
def expdec(n, tau): return np.exp(-np.arange(n) / (tau * SR))
def adsr(n, a=0.01, d=0.1, s=0.7, r=0.1):
    e = np.ones(n) * s
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = max(1, min(na, n)); e[:na] = np.linspace(0, 1, na)
    nd = max(1, min(nd, n - na)); e[na:na + nd] = np.linspace(1, s, nd)
    nr = max(1, min(nr, n)); e[-nr:] *= np.linspace(1, 0, nr)
    return e
def fade(x, a=0.003, r=0.01):
    na, nr = int(a * SR), int(r * SR)
    if na: x[:na] *= np.linspace(0, 1, na)
    if nr: x[-nr:] *= np.linspace(1, 0, nr)
    return x

def spec_filter(x, lo=None, hi=None, order=2):
    n = len(x); X = np.fft.rfft(x, 2 * n); f = np.fft.rfftfreq(2 * n, 1 / SR)
    g = np.ones_like(f)
    if hi: g *= 1 / np.sqrt(1 + (f / hi) ** (2 * order))
    if lo: g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
    return np.fft.irfft(X * g)[:n]
def noise(d): return rng.standard_normal(int(d * SR))
def onepole_sweep(x, f0, f1):  # time-varying lowpass (short sounds only)
    n = len(x); fc = np.geomspace(f0, f1, n); a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros(n); z = 0.0
    for i in range(n):
        z = (1 - a[i]) * x[i] + a[i] * z; y[i] = z
    return y

def osc(freq, d, kind="sine", harm=12, vib=0.0, vibf=5.5, phase=0.0):
    t = T(d)
    f = np.broadcast_to(np.asarray(freq, float), t.shape) if np.ndim(freq) else np.full(t.shape, float(freq))
    if vib: f = f * (1 + vib * np.sin(2 * np.pi * vibf * t) * np.clip(t / 0.3, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    if kind == "sine": return np.sin(ph)
    out = np.zeros_like(t)
    nyq = SR / 2
    for k in range(1, harm + 1):
        if kind == "square" and k % 2 == 0: continue
        amp = 1 / k
        mask = (f * k) < nyq
        out += amp * np.sin(k * ph) * mask
    return out * (0.6 if kind == "saw" else 0.8)

def sweep(f0, f1, d, curve="exp"):
    n = int(d * SR)
    return np.geomspace(f0, f1, n) if curve == "exp" else np.linspace(f0, f1, n)

# ---------- instruments ----------
def bell(freq, d=1.2, bright=1.0, tau=0.5):
    t = T(d); out = np.zeros_like(t)
    for r, a, td in ((1, 1, 1), (2.01, 0.5, 0.6), (2.76, 0.35 * bright, 0.45), (5.4, 0.2 * bright, 0.25), (8.93, 0.1 * bright, 0.15)):
        out += a * np.sin(2 * np.pi * freq * r * t) * expdec(len(t), tau * td)
    return fade(out, 0.001, 0.02) * 0.5
def pluck(freq, d=0.8, tone=0.6, tau=0.35):
    t = T(d); out = np.zeros_like(t)
    for k in range(1, 14):
        if freq * k > SR / 2.2: break
        out += (tone ** (k - 1)) / k ** 0.6 * np.sin(2 * np.pi * freq * k * t + rng.uniform(0, 6)) * expdec(len(t), tau / (1 + 0.35 * (k - 1)))
    return fade(out, 0.002, 0.03) * 0.35
def pad(freq, d, a=0.6, r=0.8, bright=4000, voices=3):
    out = np.zeros(int(d * SR))
    for v in range(voices):
        det = 1 + (v - (voices - 1) / 2) * 0.006
        out += osc(freq * det, d, "saw", harm=16, phase=rng.uniform(0, 6))
    out = spec_filter(out, hi=bright, order=2)
    return out * adsr(len(out), a, 0.3, 0.85, r) * 0.18
def brass(freq, d, a=0.05, bright=1.0, vib=0.006):
    n = int(d * SR); env = adsr(n, a, 0.15, 0.8, min(0.15, d * 0.3))
    raw = osc(freq, d, "saw", harm=24, vib=vib)
    # brightness follows the envelope (brass "blat")
    lo = spec_filter(raw, hi=700 * bright); hi_ = spec_filter(raw, hi=3200 * bright)
    return (lo * (1 - env) + hi_ * env) * env * 0.35
def bass(freq, d, tau=0.4):
    t = T(d)
    x = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(4 * np.pi * freq * t) + 0.12 * osc(freq, d, "saw", harm=6)
    return fade(x * expdec(len(t), tau), 0.003, 0.02) * 0.45
def kick(d=0.45, f0=130, f1=42):
    f = sweep(f0, f1, d); ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * expdec(len(f), 0.16) + 0.25 * spec_filter(noise(d), hi=2500) * expdec(len(f), 0.006)
    return fade(x, 0.0005, 0.02) * 0.9
def snare(d=0.3):
    n = noise(d); n = spec_filter(n, lo=900, hi=7000)
    t = T(d)
    x = 0.55 * n * expdec(len(t), 0.07) + 0.5 * np.sin(2 * np.pi * 185 * t) * expdec(len(t), 0.05)
    return fade(x, 0.0005, 0.02) * 0.6
def hat(d=0.08, open_=False):
    n = spec_filter(noise(d if not open_ else 0.35), lo=7000)
    return fade(n * expdec(len(n), 0.025 if not open_ else 0.12), 0.0005, 0.01) * 0.25
def shaker(d=0.09):
    n = spec_filter(noise(d), lo=4500, hi=11000)
    e = np.minimum(np.linspace(0, 1, len(n)) * 6, 1) * expdec(len(n), 0.03)
    return n * e * 0.18
def taiko(freq=70, d=0.8):
    f = sweep(freq * 1.6, freq, d); ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * expdec(len(f), 0.25)
    skin = spec_filter(noise(d), lo=80, hi=900) * expdec(len(f), 0.05)
    return fade(body + 0.5 * skin, 0.0008, 0.03) * 0.9
def cym(d=1.4):
    n = spec_filter(noise(d), lo=5000)
    return fade(n * expdec(len(n), 0.45), 0.001, 0.05) * 0.18

def place(buf, x, at, gain=1.0, pan=0.0):
    i = int(at * SR)
    if i >= buf.shape[-1]: return
    x = x[: buf.shape[-1] - i] * gain
    if buf.ndim == 1: buf[i:i + len(x)] += x
    else:
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        buf[0, i:i + len(x)] += x * l * 1.41; buf[1, i:i + len(x)] += x * r * 1.41

def reverb(x, size=2.0, mix=0.25, damp=5000, seed=1):
    r = np.random.default_rng(seed)
    n = int(size * SR)
    def ir():
        v = r.standard_normal(n) * np.exp(-np.arange(n) / (size / 6.9 * SR))
        v = spec_filter(v, hi=damp); v[: int(0.012 * SR)] = 0
        return v / np.sqrt(np.sum(v ** 2))
    def conv(sig, h):
        L = len(sig) + len(h) - 1; N = 1 << (L - 1).bit_length()
        return np.fft.irfft(np.fft.rfft(sig, N) * np.fft.rfft(h, N), N)[:L]
    if x.ndim == 1:
        wet = conv(x, ir()); out = np.zeros(len(wet)); out[:len(x)] = x
        return out * (1 - mix * 0.5) + wet * mix
    wl, wr = conv(x[0], ir()), conv(x[1], ir())
    out = np.zeros((2, len(wl))); out[:, : x.shape[1]] = x
    return out * (1 - mix * 0.5) + np.vstack([wl, wr]) * mix

def master(x, peak=0.89, drive=1.4):
    x = x / (np.max(np.abs(x)) + 1e-9)
    x = np.tanh(x * drive) / np.tanh(drive)
    return x / (np.max(np.abs(x)) + 1e-9) * peak

def write(path_noext, x):
    x = np.atleast_2d(x) if x.ndim == 2 else x
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    ch = 1 if data.ndim == 1 else 2
    if ch == 2: data = data.T.copy()
    with wave.open(path_noext + ".wav", "wb") as w:
        w.setnchannels(ch); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path_noext + ".wav", "-c:a", "libvorbis", "-q:a", "6", path_noext + ".ogg"], check=True)
    os.remove(path_noext + ".wav")
