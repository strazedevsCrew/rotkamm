"""Pneumatic pit tools. Deterministic synthesised spot effects, no recordings."""
from pathlib import Path
import math
import wave
import numpy as np

P = Path(__file__).resolve().parents[1] / "game/assets/audio"
sr = 32000
rng = np.random.default_rng(763824)
tau = 2 * math.pi

def time(sec):
    return np.arange(round(sec * sr)) / sr

def band(t, low, high):
    f = np.fft.rfftfreq(len(t), 1 / sr)
    gain = (1 + (low / np.maximum(f, 1))**6 + (f / high)**8)**-.5
    x = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * gain, n=len(t))
    return x / x.std()

def hit(t, when, rubber=False):
    dt = np.maximum(0., t - when)
    env = (1 - np.exp(-dt * 5900))
    modes = ((82, 19, .73), (162, 34, .51), (238, 42, .3)) if rubber else (
        (315, 39, .33), (663, 49, .24), (1416, 69, .41), (2142, 54, .12), (3883, 125, .13))
    z = sum(np.sin(tau * dt * f) * a * np.exp(-dt * k) for f,k,a in modes)
    z += .49 * band(t, 94, 1350 if rubber else 5350) * np.exp(-dt * 111)
    return z * env

def save(name, y):
    x = y.copy()
    # Garage reflections. No wraparound at the beginning of each hit.
    for sec, gain in ((.009, .15), (.018, .11), (.029, -.067), (.049, .048), (.068, .034)):
        n = round(sec * sr)
        x[n:] += y[:-n] * gain
    x = np.tanh(x * 1.22)
    x -= x.mean()
    x[:65] *= np.linspace(0, 1, 65)
    x[-640:] *= np.linspace(1, 0, 640)
    x *= .805 / np.max(np.abs(x))
    pcm = (32767 * x).round().astype("<i2")
    with wave.open(str(P / (name + ".wav")), "wb") as w:
        w.setparams((1, 2, sr, 0, "NONE", "not compressed"))
        w.writeframes(pcm.tobytes())
    assert np.isfinite(x).all() and .015 < x.std() < .32
    print(name, len(x)/sr, "peak", int(np.max(np.abs(pcm))), "rms", round(float(x.std()), 3))

for tightening in (False, True):
    t = time(.81)
    load = np.exp(-((t - (.44 if tightening else .169)) / .196)**4)
    flow = (1 - np.exp(-t*47)) * np.exp(-np.maximum(t-.53, 0)*13)
    f = flow * (227 + 9 * band(t, 7, 23) - 109 * load)
    u = tau * np.cumsum(f) / sr
    whirr = .12*np.sin(u) + .059*np.sin(3*u) + .095*np.sin(5*u + .24) + .048*np.sin(8*u)
    y = flow * (whirr + .076*band(t, 1350, 6620) + .061*band(t, 321, 1200))
    y += hit(t, .018)*.62
    for i in range(10):
        when = (.273 if tightening else .045)+.0311*i+rng.uniform(-.0021, .0021)
        y += hit(t, when) * rng.uniform(.53, .78)
    save("gun_on" if tightening else "gun_off", y)

t = time(.93)
open_valve = (1 - np.exp(-t*84)) * np.exp(-np.maximum(0, t-.16)*5.05)
hiss = band(t, 670, 4830) * .192 + band(t, 102, 447) * .127
save("jack", open_valve * hiss + .61*hit(t, .032) + .58*hit(t, .712, True))
t = time(.44)
save("hub", .87*hit(t, .027, True) + .68*hit(t, .029) + .27*hit(t, .076, True))
save("tyre_drop", .95*hit(t, .025, True) + .45*hit(t, .17, True) + .174*hit(t, .283, True))

