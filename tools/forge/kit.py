"""Shared material library for guns, items, stations and cars. Material ids are used by every SDF."""
from core import *
# 1 tint matte  2 tint gloss  3 blued steel  4 bright steel  5 light wood  6 walnut  7 black polymer  8 white plastic  9 cardboard/paper
# 10 brass  11 dark void  12 glass  13 red  14 leaf  15 white cloth  16 screen  17 orange  18 second tint  19 soil  20 concrete  21 gold
# 22 checkered walnut  23 ivory  24 rubber tread  25 headlight  26 tail light  27 cast iron  28 yellow  29 checkered ivory  30 mushroom cream
def make(f):
    @njit(fastmath=True)
    def paint(x, y, z, nx, ny, nz, m, p):
        s = p[1]; ax = int(p[2]); h = 0.0016 * s; q = 1.0 / s
        e = cl((f(x - nx * h, y - ny * h, z - nz * h, p)[0] + h) / h, 0.0, 1.0); e = ss(0.10, 0.55, e)
        n1 = fbm(x * 26 * q, y * 26 * q, z * 26 * q); n2 = noise(x * 330 * q, y * 330 * q, z * 330 * q); n3 = noise(x * 90 * q, y * 90 * q, z * 90 * q)
        w = cl(e * (0.65 + 0.9 * n1 + 0.4 * n3), 0.0, 1.0); scr = ss(0.35, 0.8, noise(x * 30 * q, y * 900 * q, z * 34 * q)) * ss(0.0, 0.5, n1) * 0.6
        if ax == 0: u, a, b = x, y, z
        elif ax == 1: u, a, b = y, x, z
        else: u, a, b = z, x, y
        if m == 1.0: k = 0.5 * (1 + 0.05 * n1 + 0.03 * n2 + 0.10 * w); return k, k, k, 0.62 - 0.08 * w, 1, 0, 0, 0
        if m == 2.0: k = 0.5 * (1 + 0.03 * n1 + 0.10 * w); return k, k, k, 0.30 + 0.05 * n1, 1, 0, 0, 0
        if m == 18.0: k = 0.5 * (1 + 0.05 * n1 + 0.08 * w); return k, k, k, 0.5, 0, 1, 0, 0
        if m == 3.0: k = 0.060 + 0.014 * n1 + 0.36 * w * w + 0.05 * scr; return k * 0.94, k * 0.98, k * 1.10, cl(0.36 - 0.10 * w + 0.06 * n3 + 0.05 * n1, 0.2, 0.6), 0, 0, 0, 0
        if m == 4.0: k = 0.40 + 0.06 * n1 + 0.22 * w - 0.05 * scr + 0.03 * n2; return k, k, k * 1.02, 0.27 + 0.08 * n1, 0, 0, 0, 0
        if m == 21.0: k = 0.84 + 0.12 * n1 + 0.28 * w; return k * 1.0, k * 0.60, k * 0.15, 0.19 + 0.06 * n1, 0, 0, 0, 0
        if m == 5.0 or m == 6.0 or m == 22.0:
            r = math.hypot(a * 1.0 + 0.012 * s * noise(u * 9 * q, a * 20 * q, b * 20 * q), b + 0.03 * s) * 300 * q; g = 0.5 + 0.5 * math.sin(r + 2.2 * noise(u * 8 * q, a * 60 * q, b * 60 * q)); f2 = noise(u * 30 * q, a * 420 * q, b * 420 * q)
            if m == 5.0: k = 0.80 + 0.16 * g + 0.14 * f2 + 0.10 * n1 + 0.15 * w; return 0.46 * k, 0.27 * k, 0.12 * k, 0.55, 0, 0, 0, 0
            k = 0.62 + 0.42 * g + 0.26 * f2 + 0.18 * n1 + 0.55 * w; return 0.21 * k, 0.088 * k, 0.038 * k, 0.40 + 0.08 * f2 + (0.2 if m == 22.0 else 0.0), 0, 0, 0, 0
        if m == 7.0: k = 0.020 + 0.006 * n1 + 0.030 * w; return k, k, k * 1.04, 0.55 + 0.05 * n2, 0, 0, 0, 0
        if m == 24.0: k = 0.017 + 0.005 * n1 + 0.02 * w; return k, k, k, 0.86, 0, 0, 0, 0
        if m == 8.0: k = 0.60 + 0.04 * n1 + 0.06 * w; return k, k * 0.99, k * 0.96, 0.42, 0, 0, 0, 0
        if m == 9.0: k = 0.85 + 0.12 * n1 + 0.08 * n2 + 0.2 * w; return 0.36 * k, 0.235 * k, 0.125 * k, 0.9, 0, 0, 0, 0
        if m == 10.0: k = 0.72 + 0.12 * n1 + 0.22 * w; return k, k * 0.62, k * 0.22, 0.23, 0, 0, 0, 0
        if m == 11.0: return 0.006, 0.006, 0.007, 0.8, 0, 0, 0, 0
        if m == 12.0: return 0.10, 0.15, 0.17, 0.06, 0, 0, 0, 0
        if m == 13.0: k = 1 + 0.1 * n1 + 0.2 * w; return 0.52 * k, 0.030 * k, 0.026 * k, 0.4, 0, 0, 0, 0
        if m == 14.0: k = 0.8 + 0.3 * n1 + 0.2 * n3; return 0.085 * k, 0.24 * k, 0.045 * k, 0.6, 0, 0, 0, 0
        if m == 15.0: k = 0.56 + 0.05 * n1 + 0.04 * n2; return k, k * 0.985, k * 0.94, 0.95, 0, 0, 0, 0
        if m == 16.0: return 0.030, 0.075, 0.10, 0.07, 0, 0, 0, 0
        if m == 17.0: k = 1 + 0.1 * n1 + 0.2 * w; return 0.62 * k, 0.15 * k, 0.020 * k, 0.45, 0, 0, 0, 0
        if m == 28.0: k = 1 + 0.06 * n1 + 0.1 * w; return 0.62 * k, 0.38 * k, 0.04 * k, 0.4, 0, 0, 0, 0
        if m == 19.0: k = 0.7 + 0.5 * n1 + 0.4 * n3; return 0.070 * k, 0.042 * k, 0.024 * k, 0.97, 0, 0, 0, 0
        if m == 20.0: k = 0.9 + 0.2 * n1 + 0.1 * n2; return 0.36 * k, 0.35 * k, 0.32 * k, 0.9, 0, 0, 0, 0
        if m == 23.0 or m == 29.0: k = 0.72 + 0.08 * n1 + 0.05 * w; return k, k * 0.93, k * 0.78, 0.36, 0, 0, 0, 0
        if m == 25.0: return 0.92, 0.93, 0.88, 0.05, 0, 0, 0, 0
        if m == 26.0: return 0.55, 0.012, 0.012, 0.08, 0, 0, 0, 0
        if m == 27.0: k = 0.030 + 0.012 * n1 + 0.010 * n2 + 0.05 * w; return k, k, k * 1.03, 0.47 + 0.10 * n1, 0, 0, 0, 0
        if m == 33.0: k = 0.75 + 0.6 * n1 + 0.4 * n3; return 0.26 * k, 0.012 * k, 0.014 * k, 0.16, 0, 0, 0, 0
        if m == 34.0: k = 0.9 + 0.2 * n1; return 0.66 * k, 0.55 * k, 0.40 * k, 0.4, 0, 0, 0, 0
        if m == 32.0: return 0.02, 0.05, 0.60, 0.12, 0, 0, 0, 0
        if m == 30.0: k = 0.80 + 0.12 * n1; return k, k * 0.88, k * 0.70, 0.7, 0, 0, 0, 0
        return 0.5, 0.5, 0.5, 0.5, 0, 0, 0, 0
    @njit(fastmath=True)
    def height(x, y, z, m, p):
        s = p[1]; q = 1.0 / s; h = 0.0
        if m == 22.0 or m == 29.0: h = 0.00042 * s * (max(abs(math.sin((y + z) * 1150 * q)), 0.25) + max(abs(math.sin((y - z) * 1150 * q)), 0.25))
        elif m == 5.0 or m == 6.0: h = 0.00008 * s * noise(x * 260 * q, y * 260 * q, z * 260 * q)
        elif m == 7.0 or m == 24.0 or m == 1.0: h = 0.00007 * s * noise(x * 620 * q, y * 620 * q, z * 620 * q)
        elif m == 27.0 or m == 20.0: h = 0.00016 * s * noise(x * 420 * q, y * 420 * q, z * 420 * q)
        elif m == 15.0 or m == 9.0: h = 0.00012 * s * noise(x * 340 * q, y * 340 * q, z * 340 * q)
        elif m == 19.0: h = 0.0012 * s * noise(x * 120 * q, y * 120 * q, z * 120 * q)
        elif m == 4.0: h = 0.00003 * s * noise(x * 90 * q, y * 900 * q, z * 90 * q)
        return h
    return paint, height
def build(name, f, lo, hi, vox, tris, tex=512, scale=1.0, axis=2, extra=0.0, masks=False):
    P = make(f); p = np.array([extra, scale, axis], float); V, F, N = sculpt(f, p, lo, hi, vox, tris)
    finish(name, f, p, V, F, N, np.full(len(V), -1.0), P[0], P[1], tex, vox, .02 * scale, masks=masks)
@njit(**FM)
def u(d, m, d2, m2): return (d2, m2) if d2 < d else (d, m)
@njit(**FM)
def tilt(y, z, cy, cz, a):
    """rotate the yz plane about a point"""
    c = math.cos(a); s = math.sin(a); y -= cy; z -= cz; return y * c - z * s, y * s + z * c
