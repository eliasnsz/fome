"""Gera as texturas PBR do jogo. Uso: blender -b --factory-startup -P texturas.py -- <pasta de saida>"""
import sys, zlib, struct, os
import numpy as np
OUT = sys.argv[sys.argv.index("--") + 1]
rng = np.random.default_rng(7)

def png(name, a):
    a = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    if a.ndim == 2: a = a[..., None]
    h, w, c = a.shape
    raw = np.zeros((h, w * c + 1), np.uint8); raw[:, 1:] = a.reshape(h, -1)
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(os.path.join(OUT, name + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {1: 0, 3: 2}[c], 0, 0, 0))
                + ch(b"IDAT", zlib.compress(raw.tobytes(), 4)) + ch(b"IEND", b""))

def noise(h, w, beta=2.0, lo=1, hi=1e9, sx=1.0, sy=1.0):
    """Ruido fractal que repete sem emenda, normalizado em 0..1. sx/sy esticam."""
    fy = np.fft.fftfreq(h)[:, None] * h * sy; fx = np.fft.rfftfreq(w)[None] * w * sx * (h / w if w != h else 1)
    f = np.hypot(fx, fy); m = (f >= lo) & (f <= hi)
    amp = np.where(m, np.maximum(f, 1e-6) ** (-beta / 2 - .5), 0)
    n = np.fft.irfft2(amp * np.exp(2j * np.pi * rng.random(f.shape)), s=(h, w))
    n -= n.mean(); n /= n.std() * 5
    return np.clip(n + .5, 0, 1)

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t):
    return a + (b - a) * (t[..., None] if np.ndim(t) == 2 else t)
def col(*c): return np.array(c, float)
def normal(hm, s):
    dx = (np.roll(hm, -1, 1) - np.roll(hm, 1, 1)) * s; dy = (np.roll(hm, -1, 0) - np.roll(hm, 1, 0)) * s
    n = np.dstack([-dx, dy, np.ones_like(hm)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * .5 + .5

def tijolo():                       # cobre 6 m x 3 m, topo da imagem = teto
    H, W = 1024, 2048; rows, cols = 24, 20
    y, x = np.mgrid[0:H, 0:W].astype(float)
    x += (noise(H, W, 1.6, 4, 60) - .5) * 22; y += (noise(H, W, 1.6, 4, 60) - .5) * 16
    v = y / H * rows; r = np.floor(v).astype(int) % rows
    u = x / W * cols + (r % 2) * .5; c = np.floor(u).astype(int) % cols
    fu, fv = u - np.floor(u), v - np.floor(v)
    ex = np.minimum(fu, 1 - fu) * W / cols; ey = np.minimum(fv, 1 - fv) * H / rows
    d = np.minimum(ex, ey) + (noise(H, W, .8, 30) - .5) * 5
    m = smooth(2, 7, d)
    rnd = rng.random((rows, cols, 4)); R = rnd[r, c]
    fine, mid, big = noise(H, W, .7, 20), noise(H, W, 1.6, 4), noise(H, W, 2.4, 1, 12)
    broken = smooth(.60, .68, noise(H, W, 1.8, 5)) * m
    hm = m * (.55 + .3 * R[..., 0] + .22 * (fine - .5) + .2 * (mid - .5)) - broken * .3 + (1 - m) * .12 * fine
    brick = mix(col(.30, .15, .11), col(.19, .115, .095), R[..., 1]) * (.7 + .6 * R[..., 2])[..., None] * (.6 + .8 * mid)[..., None]
    a = mix(col(.21, .20, .18) * (.6 + .8 * fine)[..., None], brick, m)
    plaster = smooth(.57, .60, noise(H, W, 2.0, 2) + (.05 - .1 * np.abs(np.linspace(-1, 1, H)))[:, None])   # reboco que sobrou
    a = mix(a, col(.33, .34, .29) * (.55 + .5 * mid + .3 * fine)[..., None], plaster); hm = hm * (1 - plaster) + plaster * (.98 + .1 * (fine - .5))
    yy = np.linspace(0, 1, H)[:, None]
    drip = smooth(.5, .75, noise(H, W, 1.6, 3, sy=6)) * smooth(.75, 0, yy + .3 * (big - .5))
    wet = np.clip(smooth(.72, 1.0, yy + .35 * (big - .5)) + .75 * drip, 0, 1)
    a = mix(a, a * col(.28, .31, .25), wet)
    a *= (.45 + .55 * smooth(.05, .55, hm))[..., None]
    png("parede_cor", a ** (1 / 1.5)); png("parede_nor", normal(hm, 7)); png("parede_rug", np.clip(.93 - .5 * wet + .12 * (fine - .5), 0, 1))

def piso():                         # 6 m x 6 m
    N = 2048; k = 6; y, x = np.mgrid[0:N, 0:N].astype(float)
    x += (noise(N, N, 1.6, 4, 60) - .5) * 14; y += (noise(N, N, 1.6, 4, 60) - .5) * 14
    u, v = x / N * k, y / N * k; r, c = np.floor(v).astype(int) % k, np.floor(u).astype(int) % k
    fu, fv = u - np.floor(u), v - np.floor(v)
    d = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)) * N / k + (noise(N, N, .8, 30) - .5) * 9
    m = smooth(2, 9, d); R = rng.random((k, k, 3))[r, c]
    fine, mid, big = noise(N, N, .7, 20), noise(N, N, 1.6, 4), noise(N, N, 2.6, 1, 10)
    crack = smooth(.010, .002, np.abs(noise(N, N, 1.9, 2) - .5)) * smooth(.5, .6, noise(N, N, 2.2, 1))
    hm = m * (.6 + .16 * R[..., 0] + .12 * (fine - .5) + .22 * (mid - .5)) - crack * .35
    pud = smooth(.56, .62, big + .25 * (.5 - hm))
    a = mix(col(.17, .165, .15), col(.25, .24, .215), R[..., 1]) * (.5 + .7 * mid + .3 * fine)[..., None]
    a = mix(col(.055, .05, .045), a, m * (1 - crack)); a = mix(a, a * .38, pud)
    hm = hm * (1 - pud) + pud * .55
    png("piso_cor", a ** (1 / 1.5)); png("piso_nor", normal(hm, 8)); png("piso_rug", np.clip((.85 + .2 * (fine - .5)) * (1 - pud) + .06 * pud, 0, 1))

def concreto():
    N = 1024; fine, mid, big = noise(N, N, .7, 20), noise(N, N, 1.6, 4), noise(N, N, 2.4, 1, 10)
    holes = smooth(.80, .88, noise(N, N, 1.1, 14, 90)); stain = smooth(.5, .72, big)
    hm = .6 + .25 * (mid - .5) + .15 * (fine - .5) - .35 * holes
    a = col(.27, .265, .24) * (.55 + .6 * mid + .3 * fine)[..., None]; a = mix(a, a * col(.45, .38, .28), stain); a = mix(a, a * .4, holes)
    png("concreto_cor", a ** (1 / 1.5)); png("concreto_nor", normal(hm, 6)); png("concreto_rug", .9 - .25 * stain)

def ferrugem():
    N = 1024; fine, mid = noise(N, N, .7, 20), noise(N, N, 1.7, 3); r = smooth(.42, .58, mid * .8 + fine * .2)
    a = mix(col(.09, .095, .10) * (.7 + .6 * fine)[..., None], mix(col(.16, .07, .035), col(.36, .16, .06), fine), r)
    png("ferro_cor", a ** (1 / 1.5)); png("ferro_nor", normal(mid * .4 + r * .25 * fine, 6)); png("ferro_rug", .38 + .5 * r + .1 * (fine - .5))

def tecido():
    N = 1024; y, x = np.mgrid[0:N, 0:N]; fine, mid = noise(N, N, .8, 20), noise(N, N, 1.8, 3)
    weave = .5 + .25 * np.sin(x * 2 * np.pi / 8) * np.sin(y * 2 * np.pi / 8)
    folds = noise(N, N, 2.0, 3, 40, sy=4)
    png("tecido_cor", (col(.30, .30, .31) * (.25 + .9 * mid * (.6 + .4 * weave) + .3 * fine)[..., None]) ** (1 / 1.3))
    png("tecido_nor", normal(folds * 1.6 + weave * .12 + fine * .15, 6))

def osso():
    N = 1024; fine, mid, v = noise(N, N, .8, 16), noise(N, N, 1.8, 3), noise(N, N, 1.9, 3)
    veins = smooth(.018, .003, np.abs(v - .5)); a = mix(col(.62, .59, .50), col(.36, .30, .24), smooth(.4, .7, mid)); a = mix(a, col(.17, .08, .08), veins * .7)
    png("osso_cor", a * (.75 + .5 * fine)[..., None]); png("osso_nor", normal(mid * .5 + fine * .3 - veins * .15, 5))

{"tijolo": tijolo, "piso": piso, "resto": lambda: (concreto(), ferrugem(), tecido(), osso())}[sys.argv[-1]]()
print("OK texturas", sys.argv[-1])
