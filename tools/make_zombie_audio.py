"""Every sound the Zombie Apocalypse adds, synthesised here (original work, nothing to license).
   python tools/make_zombie_audio.py            writes zombie/audio/*.wav (22 kHz mono)
Voices are a rough glottal pulse with jitter and sub-harmonics, pushed through moving vowel formants
and driven hard; the four music loops share one tempo and length so they can be cross-faded in step."""
import os, wave
import numpy as np
from scipy.signal import butter, lfilter, fftconvolve

R = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "zombie", "audio")
rng = np.random.default_rng(13)

def t(sec): return np.arange(int(R * sec)) / R
def noise(n): return rng.uniform(-1, 1, n)
def band(x, lo, hi, order=2):
    b, a = butter(order, [lo / (R / 2), min(hi, R / 2 - 100) / (R / 2)], "band"); return lfilter(b, a, x)
def low(x, f, order=2):
    b, a = butter(order, f / (R / 2)); return lfilter(b, a, x)
def high(x, f, order=2):
    b, a = butter(order, f / (R / 2), "high"); return lfilter(b, a, x)
def env(n, attack, release):
    e = np.ones(n); a = max(1, int(attack * R)); r = max(1, int(release * R))
    e[:a] = np.linspace(0, 1, a) ** 1.5; e[-r:] *= np.linspace(1, 0, r) ** 1.5; return e
def slow(n, points):
    return np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(points)), points)
def room(x, sec=0.8, wet=0.25, dark=2500):
    n = int(R * sec); ir = noise(n) * np.exp(-np.linspace(0, 7, n)); ir = low(ir, dark)
    y = fftconvolve(x, ir)[: len(x) + n // 2]; y /= max(1e-6, np.abs(y).max())
    d = np.zeros(len(y)); d[: len(x)] = x; return d * (1 - wet) + y * wet * np.abs(x).max()
def save(name, x, peak=0.85):
    x = np.asarray(x, float); x = x / max(1e-6, np.abs(x).max()) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())

def voice(sec, pitch, vowels, breath=0.25, rough=0.5, drive=3.0, jitter=0.05, attack=0.08, release=0.35):
    n = int(R * sec)
    wander = low(noise(n), 9) ; wander /= np.abs(wander).max() + 1e-9
    f = slow(n, pitch) * (1 + jitter * wander)
    ph = np.cumsum(f) / R
    saw = 2 * (ph % 1) - 1
    sub = np.sign(np.sin(np.pi * ph)) * rough                       # every other pulse weaker: a creak
    flutter = 1 - rough * 0.6 * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(slow(n, [23, 31, 19])) / R))
    src = (saw + 0.5 * sub) * flutter + noise(n) * breath * 2
    out = np.zeros(n); block = 1024; win = np.hanning(block * 2)
    vs = np.array(vowels, float); padded = np.concatenate([src, np.zeros(block * 2)])
    acc = np.zeros(n + block * 2)
    for i in range(0, n, block):
        u = i / n * (len(vs) - 1); k = min(int(u), len(vs) - 2) if len(vs) > 1 else 0
        fm = vs[k] * (1 - (u - k)) + vs[min(k + 1, len(vs) - 1)] * (u - k)
        seg = padded[i:i + block * 2] * win
        acc[i:i + block * 2] += sum(band(seg, c * 0.82, c * 1.22) * g for c, g in zip(fm, (1.0, 0.7, 0.35)))
    out = acc[:n]
    out = np.tanh(out / (np.abs(out).max() + 1e-9) * drive)
    return out * env(n, attack, release)

UH, AH, OH, EE, UR = (520, 1100, 2400), (760, 1250, 2600), (450, 820, 2300), (330, 2100, 2900), (480, 1350, 1700)

def main():
    os.makedirs(OUT, exist_ok=True)
    for i, (p, v, s) in enumerate([([82, 96, 70], [UH, OH, UR], 2.0), ([98, 88, 104, 74], [UR, AH, UH], 2.4),
                                   ([70, 78, 62], [OH, UR], 2.2), ([120, 134, 92], [UH, AH, UR], 1.8), ([88, 70, 92, 60], [OH, UH, OH], 2.8)]):
        save(f"groan{i+1}", room(voice(s, p, v, 0.3, 0.6, 2.6, 0.07, 0.25, 0.7), 0.6, 0.15))
    for i, (p, v) in enumerate([([150, 230, 120], [UR, AH, UH]), ([130, 260, 170], [AH, EE, UR]), ([110, 190, 90], [UH, AH])]):
        save(f"snarl{i+1}", voice(0.75, p, v, 0.6, 0.8, 5.0, 0.12, 0.03, 0.3))
    for i, p in enumerate([[210, 160, 110], [170, 240, 130]]):
        save(f"pain{i+1}", voice(0.5, p, [AH, UH], 0.4, 0.7, 4.0, 0.1, 0.01, 0.25))
    for i, p in enumerate([[150, 120, 60, 38], [120, 140, 70, 30], [190, 100, 52]]):
        save(f"death{i+1}", room(voice(1.7, p, [AH, UR, OH], 0.55, 0.9, 3.5, 0.1, 0.02, 1.0), 0.5, 0.12))
    for i, p in enumerate([[320, 620, 700, 540, 300], [260, 740, 690, 760, 420]]):
        save(f"runner{i+1}", room(voice(1.5, p, [UR, AH, EE, AH], 0.5, 0.7, 6.0, 0.09, 0.05, 0.5), 1.4, 0.3, 3500))
    for i, p in enumerate([[420, 300, 480, 260], [350, 520, 380]]):
        x = voice(1.3, p, [EE, UR, EE], 1.1, 0.95, 4.0, 0.16, 0.05, 0.4)
        click = np.zeros(len(x))
        for c in np.cumsum(rng.uniform(0.03, 0.09, 14)):
            j = int(c * R)
            if j + 200 < len(click): click[j:j + 200] += noise(200) * np.exp(-np.linspace(0, 9, 200))
        save(f"wretch{i+1}", x * 0.7 + high(click, 1200) * 0.9)
    for i in range(2):
        x = voice(2.4, [46, 58, 40, 52], [OH, UH, OH], 0.35, 0.9, 3.0, 0.08, 0.2, 0.7)
        n = len(x); bub = np.zeros(n)
        for c in rng.uniform(0.1, 2.1, 34):
            j = int(c * R); m = int(R * 0.05); f = rng.uniform(140, 420)
            seg = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, m)) / R) * np.hanning(m)
            if j + m < n: bub[j:j + m] += seg * rng.uniform(0.4, 1)
        save(f"bloat{i+1}", x + low(bub, 900) * 0.8)
    # the body
    n = int(R * 0.9); x = np.zeros(n)
    for c in (0.0, 0.32, 0.5):
        j = int(c * R); m = int(R * 0.3)
        x[j:j + m] += (band(noise(m), 300, 2600) * np.hanning(m))[: n - j]
    save("drag", x)
    for i in range(2):
        n = int(R * 0.55); u = np.linspace(0, 1, n)
        wet = band(noise(n), 250, 1900) * (np.exp(-u * 9) + 0.5 * np.exp(-((u - 0.3) / 0.08) ** 2))
        snap = np.zeros(n)
        for c in rng.uniform(0.0, 0.12, 5):
            j = int(c * R); snap[j:j + 160] += noise(160) * np.exp(-np.linspace(0, 8, 160))
        save(f"tear{i+1}", np.tanh(3 * (wet + high(snap, 1500) * 0.9)))
    n = int(R * 0.6); u = np.linspace(0, 1, n)
    save("headpop", np.tanh(3 * (np.sin(2 * np.pi * np.cumsum(260 * np.exp(-u * 9) + 45) / R) * np.exp(-u * 10) + band(noise(n), 400, 5000) * np.exp(-u * 13) + 0.4 * band(noise(n), 200, 1200) * np.exp(-((u - 0.35) / 0.1) ** 2))))
    n = int(R * 1.3); u = np.linspace(0, 1, n)
    save("burst", room(np.tanh(3 * (np.sin(2 * np.pi * np.cumsum(120 * np.exp(-u * 8) + 30) / R) * np.exp(-u * 5) + band(noise(n), 150, 2200) * np.exp(-u * 6))), 0.7, 0.2))
    n = int(R * 0.35); u = np.linspace(0, 1, n)
    save("thud", np.sin(2 * np.pi * np.cumsum(95 * np.exp(-u * 6) + 34) / R) * np.exp(-u * 8) + 0.15 * low(noise(n), 500) * np.exp(-u * 14))
    n = int(R * 0.5); u = np.linspace(0, 1, n)
    save("clank", sum(np.sin(2 * np.pi * f * t(0.5)) * np.exp(-u * d) for f, d in ((830, 14), (1340, 18), (2210, 22), (3170, 28))) + noise(n) * np.exp(-u * 60))
    # far off
    n = int(R * 7); crowd = np.zeros(n)
    for _ in range(34):
        s = rng.uniform(1.2, 2.6); p = rng.uniform(70, 190); v = voice(s, [p, p * 1.15, p * 0.8], [UH, AH, UR], 0.3, 0.6, 2.0, 0.08, 0.4, 0.8)
        j = rng.integers(0, n - len(v)); crowd[j:j + len(v)] += v * rng.uniform(0.3, 1)
    save("horde_far", low(room(crowd * env(n, 1.5, 2.2), 2.0, 0.6, 900), 1100), 0.8)
    for i in range(3):
        n = int(R * 2.6); w = np.zeros(n)
        j = 0
        while j < n - 4000:
            m = int(R * rng.uniform(0.07, 0.2)); c = rng.uniform(1400, 3600)
            if j + m < n: w[j:j + m] += band(noise(m), c * 0.7, c * 1.4) * np.hanning(m) * rng.uniform(0.3, 1)
            j += int(m * rng.uniform(0.8, 1.7))
        save(f"whisper{i+1}", room(w * env(n, 0.4, 0.8), 1.6, 0.5, 5000), 0.55)
    n = int(R * 5); u = t(5)
    speech = voice(5, [118, 140, 104, 126, 98], [AH, EE, OH, UH, EE, AH, UR], 0.1, 0.1, 2.0, 0.05, 0.1, 0.3) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 3.7 * u + 2 * np.sin(u * 2.1))))
    gate = (low(noise(n), 3) > -0.01).astype(float)
    save("radio", band(np.tanh(speech * 2) * gate + noise(n) * (0.25 + 0.4 * (1 - gate)), 500, 2800) * env(n, 0.05, 0.1), 0.6)
    n = int(R * 1.0); u = np.linspace(0, 1, n)
    beat = lambda at, g: g * np.sin(2 * np.pi * np.cumsum(58 * np.exp(-np.clip(u - at, 0, 1) * 9) + 32) / R) * np.where(u > at, np.exp(-(u - at) * 16), 0)
    save("heart", beat(0.02, 1) + beat(0.3, 0.7))
    n = int(R * 2.6); u = np.linspace(0, 1, n)
    hum = np.sign(np.sin(2 * np.pi * np.cumsum(120 * (1 - u) ** 1.6 + 12) / R)) * (1 - u)
    save("power_down", room(low(hum, 900) + 0.6 * low(noise(n), 700) * np.exp(-u * 30), 1.2, 0.35), 0.8)
    hum = np.sign(np.sin(2 * np.pi * np.cumsum(12 + 108 * u ** 0.6) / R)) * np.minimum(1, u * 2) * env(n, 0.05, 0.7)
    save("power_up", low(hum, 1000), 0.7)
    n = int(R * 5)
    x = np.zeros(n)
    for _ in range(4):
        j = int(rng.uniform(0, 3.6) * R)
        for k in range(rng.integers(3, 8)):
            p = j + int(k * R * 0.095); m = int(R * 0.25)
            if p + m < n: x[p:p + m] += low(noise(m), 1300) * np.exp(-np.linspace(0, 11, m))
    save("gunfire_far", low(room(x, 2.4, 0.65, 900), 1000), 0.7)
    for i, p in enumerate([[420, 760, 880, 620], [520, 700, 940, 900, 480]]):
        save(f"cry{i+1}", low(room(voice(1.9, p, [AH, EE, AH], 0.3, 0.25, 2.5, 0.05, 0.05, 0.6), 2.4, 0.75, 1800), 2200), 0.7)
    n = int(R * 1.6); x = np.zeros(n)
    for c in (0.0, 0.3, 0.62):
        j = int(c * R); m = int(R * 0.3); x[j:j + m] += (np.sin(2 * np.pi * 70 * t(0.3)) + low(noise(m), 600)) * np.exp(-np.linspace(0, 12, m))
    save("knock", room(x, 1.0, 0.35))
    n = int(R * 1.4); x = np.zeros(n)
    for k in range(4):
        j = int(k * 0.34 * R); m = int(R * 0.12); x[j:j + m] += low(noise(m), 1400) * np.exp(-np.linspace(0, 9, m))
    save("steps", room(x, 0.8, 0.3))
    # the ritual ground: a low chord that beats against itself, breath over it
    L = 8.0; u = t(L); n = len(u)
    k = lambda f: round(f * L) / L       # whole cycles, so it loops
    x = sum(np.sin(2 * np.pi * k(f) * u + p) * g for f, p, g in ((55, 0, 1), (58.4, 1, .8), (82.5, 2, .5), (110.6, .4, .35), (155.6, 1.3, .22), (164.9, .2, .18)))
    x *= 0.8 + 0.2 * np.sin(2 * np.pi * k(0.25) * u)
    save("ritual", x + 0.25 * loop(band(noise(n + R), 300, 1100), n) * (0.5 + 0.5 * np.sin(2 * np.pi * k(0.5) * u)), 0.6)
    music()

def loop(x, n):
    over = len(x) - n; y = x[:n].copy(); f = np.linspace(0, 1, over)
    y[:over] = y[:over] * f + x[n:] * (1 - f); return y

def music():
    """20 s at 96 beats a minute (32 beats). Explore: air and a far bell. Threat: a pulse and a rising
    minor second. Combat: low drums and a grinding ostinato. Horde: everything, with a choir."""
    L = 20.0; n = int(R * L); u = np.arange(n) / R; beat = 60 / 96
    k = lambda f: round(f * L) / L
    pad = lambda fs, g=1.0: g * sum(np.sin(2 * np.pi * k(f * d) * u + rng.uniform(0, 6)) / (i + 1) for i, f in enumerate(fs) for d in (0.996, 1.004))
    air = loop(low(noise(n + R), 260), n) * (0.6 + 0.4 * np.sin(2 * np.pi * k(0.1) * u))
    def put(x, at, seg, g=1.0):
        j = int(at * R) % n; idx = (np.arange(len(seg)) + j) % n; np.add.at(x, idx, seg * g)
    def bell(f):
        v = t(5.0); return sum(np.sin(2 * np.pi * f * r * v) * np.exp(-v * d) * g for r, d, g in ((1, .9, 1), (2.76, 1.6, .5), (5.4, 2.6, .25), (.5, .6, .6)))
    def drum(f, d=9.0, dirt=0.3):
        v = t(0.7); return np.sin(2 * np.pi * np.cumsum(f * (1 + 2.2 * np.exp(-v * 28))) / R) * np.exp(-v * d) + dirt * low(noise(len(v)), 900) * np.exp(-v * 22)
    def scrape(sec, f0, f1):
        m = int(R * sec); f = np.linspace(f0, f1, m); s = 2 * ((np.cumsum(f) / R) % 1) - 1
        return low(s + 0.6 * noise(m), 1800) * np.hanning(m)
    explore = air * 6 + pad((36.7, 55.0, 58.3), 0.35)
    for at, f in ((1.2, 311.1), (8.7, 293.7), (15.0, 233.1)): put(explore, at, bell(f), 0.12)
    save("mus_explore", explore, 0.6)
    threat = air * 3 + pad((36.7, 38.9, 73.4), 0.4)
    for b in range(0, 32, 2):
        put(threat, b * beat, drum(44, 6, 0.1), 0.9); put(threat, b * beat + 0.24, drum(40, 7, 0.1), 0.55)
    for at in (3.7, 13.7): put(threat, at, scrape(4.5, 140, 156), 0.5)
    save("mus_threat", threat, 0.7)
    combat = pad((36.7, 38.9), 0.4)
    for b in range(64):
        if b % 8 in (0, 3, 6): put(combat, b * beat / 2, drum(52, 8, 0.5), 1.3)
        if b % 8 == 4: put(combat, b * beat / 2, band(noise(int(R * .3)), 300, 3500) * np.exp(-np.linspace(0, 12, int(R * .3))), 1.0)
        note = 73.4 * (1.0 if b % 16 < 12 else 1.0595) * (2 if b % 4 == 3 else 1)
        m = int(R * beat / 2 * 0.8); v = np.arange(m) / R
        put(combat, b * beat / 2, np.tanh(3 * low(2 * ((note * v) % 1) - 1, 700)) * np.exp(-v * 6), 0.42)
    save("mus_combat", np.tanh(combat * 0.8), 0.75)
    horde = combat * 0.8 + pad((146.8, 155.6, 220.0, 233.1), 0.16) * (0.7 + 0.3 * np.sin(2 * np.pi * k(0.2) * u))
    choir = loop(np.concatenate([voice(L, [147, 156, 147, 139, 147], [AH, OH, AH, UH], 0.15, 0.0, 1.5, 0.02, 0.2, 0.2), np.zeros(R)]), n)
    horde += choir * 0.45
    for b in range(0, 64): put(horde, b * beat / 2, drum(70 if b % 2 else 58, 12, 0.5), 0.55)
    for at in (4.2, 9.2, 14.2, 19.2): put(horde, at, scrape(1.6, 200, 420), 0.35)
    save("mus_horde", np.tanh(horde * 0.7), 0.8)

if __name__ == "__main__":
    main()
