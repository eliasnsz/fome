"""Sintetiza todos os sons do jogo. Uso: blender -b --factory-startup -P sons.py -- <pasta de saida>"""
import sys, os, wave
import numpy as np
OUT = sys.argv[sys.argv.index("--") + 1]; SR = 44100; rng = np.random.default_rng(3)
T = lambda d: np.arange(int(SR * d)) / SR
def save(n, a, peak=.85):
    a = a / (np.abs(a).max() + 1e-9) * peak
    with wave.open(os.path.join(OUT, n + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((a * 32767).astype("<i2").tobytes())
def band(d, lo, hi, beta=0.):
    n = int(SR * d); f = np.fft.rfftfreq(n, 1 / SR); g = np.exp(-(np.maximum(lo - f, 0) / (lo * .3 + 1)) ** 2 - (np.maximum(f - hi, 0) / (hi * .3)) ** 2) * np.maximum(f, 20) ** -beta
    a = np.fft.irfft(g * np.exp(2j * np.pi * rng.random(f.size)), n); return a / a.std()
def env(d, a, r): t = T(d); return np.minimum(t / a, 1) * np.exp(-t / r)
def fade(a, d=.05): k = int(SR * d); a = a.copy(); a[-k:] *= np.linspace(1, 0, k); return a
def lfo(d, cycles, ph=0.): return .5 + .5 * np.sin(2 * np.pi * cycles * T(d) / d + ph)

d = 24.; t = T(d); amb = band(d, 30, 160, .6) * .5 + band(d, 250, 700, .5) * .10 * lfo(d, 3) + band(d, 1500, 3000) * .012 * lfo(d, 5, 2) ** 3
for f, c in ((41, 2), (43.5, 3), (61.5, 5), (87, 4)): amb += .45 * np.sin(2 * np.pi * round(f * d) / d * t) * lfo(d, c, f)
for at, f in ((5.2, 310), (13.7, 233), (19.1, 418)):     # rangidos de metal distantes
    e = T(4); g = sum(np.sin(2 * np.pi * f * m * e + 2 * np.sin(e * 3)) / m for m in (1, 2.76, 5.4)) * np.minimum(e / .6, 1) * np.exp(-e / 1.1) * .16; i = int(at * SR); amb[i:i + g.size] += g[:amb.size - i]
save("ambiente", amb, .7)
t = T(.7); b = lambda at, f, a: a * np.sin(2 * np.pi * (f * (t - at) + 22 * .05 * (1 - np.exp(-np.maximum(t - at, 0) / .05)))) * np.exp(-np.maximum(t - at, 0) / .06) * (t >= at) * np.minimum(np.maximum(t - at, 0) / .006, 1)
save("coracao", fade(b(0, 48, 1) + b(.24, 58, .7)))
for i in range(4):
    save(f"passo{i+1}", fade(band(.35, 60, 220) * env(.35, .003, .035) + band(.35, 900, 3500) * env(.35, .008, .05) * .22 + band(.35, 300, 700) * env(.35, .02, .04 + .01 * i) * .3), .6)
t = T(.5); save("brasa", fade(sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / r) for f, a, r in ((740, 1, .09), (1480, .5, .06), (2217, .3, .04), (370, .6, .12))) + band(.5, 2500, 7000) * env(.5, .002, .03) * .15), .5)
t = T(2.2); ph = 2 * np.pi * np.cumsum(110 + 330 * (t / 2.2) ** 2) / SR
save("poder", fade(sum(np.sin(ph * m) / m for m in (1, 1.5, 2, 3.01)) * np.minimum(t / .1, 1) * np.exp(-t / 1.2) + band(2.2, 500, 5000) * env(2.2, .4, .5) * .4, .4))
d = 6.; t = T(d); saw = sum(np.sin(2 * np.pi * 47 * k * t + 1.5 * np.sin(2 * np.pi * 5 * t / d * k ** .3 // 1)) / k for k in range(1, 14))
save("espectro", (band(d, 500, 1100) * .8 + band(d, 1800, 2700) * .35) * lfo(d, 3) ** 2 + saw * .55 * lfo(d, 2, 1) + band(d, 80, 200) * .5 * lfo(d, 4), .8)
t = T(2.4); s = np.zeros_like(t)
for f in (523, 587, 698, 880, 1245, 1661): s += np.sign(np.sin(2 * np.pi * np.cumsum(f * (1 + .06 * np.sin(2 * np.pi * (7 + f / 300) * t) + .25 * np.exp(-t / .08))) / SR)) * .35
save("susto", fade(np.tanh((s + band(2.4, 800, 5000) * 1.1 + 2 * np.sin(2 * np.pi * 45 * t) * np.exp(-t / .5)) * 1.4) * env(2.4, .004, .75), .3), .95)
t = T(1.8); ph = 2 * np.pi * np.cumsum(900 * np.exp(-t / .45) + 40) / SR
save("banido", fade(np.sin(ph + 3 * np.sin(ph * .51)) * np.exp(-t / .7) + band(1.8, 700, 4000) * env(1.8, .02, .4) * .7, .3))
t = T(3.5); g = band(3.5, 150, 900) * (.4 + .6 * (np.sin(2 * np.pi * 9 * t) > .2)) + sum(np.sin(2 * np.pi * f * t + 4 * np.sin(2 * np.pi * 3.3 * t)) for f in (188, 277, 431)) * .5
g *= np.minimum(t / .2, 1) * (t < 2.7); g[int(2.7 * SR):] += (band(.8, 50, 600) * env(.8, .002, .15) * 5)[:g.size - int(2.7 * SR)]; save("portao", fade(g, .1))
d = 2.; t = T(d); save("lampada", sum(np.sin(2 * np.pi * 120 * k * t) / k ** 1.2 for k in range(1, 12)) + band(d, 3000, 8000) * .15, .4)
t = T(4); save("vitoria", fade(sum(np.sin(2 * np.pi * f * t) * np.minimum(np.maximum(t - i * .28, 0) / .15, 1) * np.exp(-np.maximum(t - i * .28, 0) / 1.6) for i, f in enumerate((220, 277.2, 329.6, 440, 554.4))), .8), .7)
save("derrota", fade(sum(np.sin(2 * np.pi * np.cumsum(f * (1 - .12 * t / 4)) / SR) * np.exp(-t / 1.8) for f in (110, 116.5, 164.8, 55)) + band(4, 40, 200) * env(4, .01, 1.) * .5, .8), .8)
save("clique", fade(band(.08, 1500, 6000) * env(.08, .001, .01)), .5)
save("investida", fade(band(1., 250, 1600) * env(1., .12, .25)), .7)
t = T(1.1); f = 210 + 90 * np.sin(2 * np.pi * 1.3 * t) + 60 * lfo(1.1, 9); g = sum(np.sin(2 * np.pi * np.cumsum(f * m) / SR + 3 * np.sin(2 * np.pi * 31 * t)) / m for m in (1, 2.4, 3.9, 6.1)) * (np.sin(2 * np.pi * 23 * t + 5 * t * t) > -.3) * np.minimum(t / .08, 1) * (t < .62) * .5
g += band(1.1, 400, 2600) * .12 * (t < .62); k = int(.66 * SR); b = band(.44, 90, 900) * env(.44, .002, .06) * 3 + sum(np.sin(2 * np.pi * q * T(.44)) * np.exp(-T(.44) / .12) for q in (143, 317, 588)); g[k:k + b.size] += b[:g.size - k]; save("armario", fade(g), .75)
save("sal", fade(band(.9, 3500, 9000) * env(.9, .03, .22) + band(.9, 1200, 2500) * env(.9, .01, .08) * .5, .2), .55)
print("OK sons")
