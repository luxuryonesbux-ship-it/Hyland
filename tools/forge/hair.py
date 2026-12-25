"""Hair, beards and headgear, sculpted around the shared skull from people.py."""
from core import *
from people import head
P0 = np.zeros(13); P0[7] = .4; P0[8] = .5; P0[12] = 1
@njit(**FM)
def strand(x, y, z, f, tw): return ridge(math.atan2(x, z + 0.0) * f + noise(x * 14, y * 14, z * 14) * tw, y * 7, 3.0)
@njit(fastmath=True)
def hair(x, y, z, p):
    k = p[0]; ax = abs(x); q = np.zeros(1)
    sk = ell(x, y, z, 0, 1.732, 0.020, 0.104, 0.117, 0.124); fr = 1.768 - 0.10 * ss(-0.02, 0.06, z) - 0.06 * ss(0.06, 0.12, z) + 0.012 * math.cos(x * 40) - 0.05 * ss(0.080, 0.100, ax) * ss(0.03, -0.03, z)
    if k == 0:      # short crop
        d = sk - 0.013 - 0.010 * ss(1.80, 1.86, y) - 0.0045 * ridge(x * 30 + z * 8, y * 9, z * 22); d = smax(d, fr - y, 0.010)
    elif k == 1:    # curls
        d = sk - 0.016; c = 9.0
        for i in range(74):
            a = i * 2.39996; u = 1 - i / 74.0 * 1.35; r = math.sqrt(max(0.0, 1 - u * u)); cx = 0.109 * r * math.cos(a); cy = 1.732 + 0.125 * u; cz = 0.022 + 0.127 * r * math.sin(a)
            fy = 1.762 - 0.10 * ss(-0.02, 0.06, cz) - 0.05 * ss(0.06, 0.12, cz)
            if cy > fy: c = smin(c, sph(x, y, z, cx, cy, cz, 0.0245 + 0.005 * h3(i, 3, 5)), 0.010)
        d = smin(smax(d, fr - y, 0.01), c, 0.012) - 0.0025 * math.sin(x * 210 + noise(x * 40, y * 40, z * 40) * 4) * math.sin(y * 210) * math.sin(z * 210)
    elif k == 2:    # swept back
        d = sk - 0.014; d = smin(d, ell(x, y - 0.35 * (z + 0.05) * 0.0, z, 0.010, 1.842, -0.030, 0.078, 0.034, 0.095), 0.035); d = smin(d, ell(x, y, z, 0.0, 1.690, 0.120, 0.075, 0.075, 0.032), 0.04)
        d -= 0.0065 * ridge((x + 0.02 * math.sin(z * 30)) * 42, y * 5, z * 5); d = smax(d, fr - y - 0.004, 0.010)
    elif k == 3:    # long
        d = sk - 0.016; w = 0.118 - 0.018 * ss(1.55, 1.40, y); side = ell(ax, y, z, 0.098, 1.600, 0.030, 0.030, 0.190, 0.062); back = ell(x, y, z, 0, 1.590, 0.108, w, 0.210, 0.042)
        d = smax(d, fr - y, 0.012); d = smin(d, smin(side, back, 0.05), 0.035); d = smax(d, 1.405 + 0.012 * math.sin(x * 60) - y, 0.02); d -= 0.0060 * ridge(math.atan2(x, z) * 9 + noise(x * 9, y * 9, z * 9), y * 3.0, z * 4)
    elif k == 4:    # bun
        d = smax(sk - 0.012, fr - y, 0.010) - 0.0035 * ridge(x * 26, y * 6 + z * 14, 2.0); bn = ell(x, y, z, 0, 1.862, 0.060, 0.046, 0.042, 0.046); an = math.atan2(z - 0.060, x); bn -= 0.004 * math.sin(an * 3 + (y - 1.86) * 90); d = smin(d, bn, 0.014)
    elif k == 5:    # receding ring
        d = sk - 0.013 - 0.004 * ridge(x * 30, y * 9, z * 30); d = smax(d, y - 1.775 - 0.02 * ss(0.05, 0.12, z), 0.012); d = smax(d, fr - 0.004 - y, 0.010); d = smax(d, -(z + 0.018 - 0.4 * (1.72 - y)), 0.012)
    elif k == 6:    # full beard
        hd, _o = head(x, y, z, P0); d = hd - 0.0125 - 0.010 * gs_(y, 1.555, 0.03) * ss(-0.03, -0.08, z) - 0.0040 * ridge(x * 46, y * 11, z * 34)
        d = smax(d, y - 1.655 + 0.032 * ss(0.075, 0.03, ax) * 0 - 0.36 * max(0.0, z + 0.035), 0.008); d = smax(d, z - 0.012, 0.012); d = smax(d, 1.520 - y, 0.012); d = smax(d, -ell(x, y, z, 0, 1.6000, -0.125, 0.0295, 0.0150, 0.040), 0.005); d = smax(d, -sph(x, y, z, 0, 1.655, -0.150, 0.029), 0.006)
    else:           # moustache
        d = cap(ax, y, z, 0.004, 1.6170, -0.1215, 0.0300, 1.6090, -0.1060, 0.0078, 0.0058); d = smin(d, cap(ax, y, z, 0.0300, 1.6090, -0.1060, 0.0400, 1.5960, -0.0960, 0.0056, 0.0030), 0.006); d -= 0.0014 * math.sin(ax * 1000 + y * 420)
    return d * 0.8, 1.0
@njit(**FM)
def gs_(x, m, s): q = (x - m) / s; return math.exp(-q * q)
@njit(fastmath=True)
def hp(x, y, z, nx, ny, nz, m, p): 
    s = 0.40 + 0.16 * noise(math.atan2(x, z) * 60, y * 14, z * 30) + 0.08 * fbm(x * 30, y * 30, z * 30)
    if p[0] == 1: s = 0.40 + 0.18 * fbm(x * 90, y * 90, z * 90)
    return s, s, s, 0.52, 1, 0, 0, 0
@njit(fastmath=True)
def hh(x, y, z, m, p):
    if p[0] == 1: return 0.0009 * noise(x * 260, y * 260, z * 260)
    return 0.0011 * noise(math.atan2(x, z) * 95 if p[0] != 2 else x * 700, y * 34, z * 40)
@njit(fastmath=True)
def hat(x, y, z, p):
    k = p[0]; ax = abs(x); sk = ell(x, y, z, 0, 1.732, 0.020, 0.108, 0.121, 0.128); m = 1.0
    if k == 0:      # beanie: ribbed, slouchy, folded cuff
        d = smin(sk - 0.012, ell(x, y, z, 0.006, 1.825, 0.045, 0.092, 0.070, 0.095), 0.05) - 0.0022 * math.sin(math.atan2(x, z - 0.02) * 44) - 0.004 * noise(x * 22, y * 16, z * 22); lo = 1.765 - 0.10 * (z - 0.02)
        d = max(d, -(sk - 0.003)); d = smax(d, lo - y, 0.006); c = smax(abs(sk - 0.0165) - 0.0085, abs(y - lo - 0.022) - 0.023, 0.007) - 0.0016 * math.sin(math.atan2(x, z - 0.02) * 44); d = smin(d, c, 0.004)
    elif k == 1:    # bucket hat
        r = math.hypot(x / 0.96, z - 0.018); d = max(r - (0.128 - 0.10 * (y - 1.78)), abs(y - 1.815) - 0.050); d = smax(d, y - 1.862 + 0.6 * max(0.0, r - 0.08) * 0, 0.02); d = max(d, -(max(r - 0.118, y - 1.852))); by = 1.768 - 0.55 * (r - 0.12); br = max(abs(y - by) - 0.0035, max(0.118 - r, r - 0.190)); d = smin(d, br - 0.0012, 0.010)
    elif k == 2:    # peaked police cap
        r = math.hypot(x / 0.98, (z - 0.018) / 1.02); yy = y + 0.10 * (z - 0.02); band = max(abs(r - 0.121) - 0.006, abs(yy - 1.795) - 0.024); t = ss(1.815, 1.850, yy); cr = smax(r - 0.123 - 0.040 * t, abs(yy - 1.838) - 0.030, 0.018); cr = smax(cr, -(r - 0.112 - 0.04 * t) if yy < 1.845 else -9.0, 0.004); d = smin(band, cr, 0.004); d -= 0.003 * noise(x * 14, y * 14, z * 14) if yy > 1.82 else 0.0
        vz = z + 0.112; v = math.hypot(x / 1.02, z + 0.040) - 0.128; vs = max(max(v, -(r - 0.119)), abs(y - 1.772 - 0.55 * (z + 0.115) + 2.2 * x * x) - 0.0035); vs = max(vs, z + 0.055) - 0.0012
        if vs < d: d = vs; m = 2.0
        bd = ell(x, yy, z, 0, 1.832, -0.143, 0.020, 0.024, 0.010)
        if bd < d: d = bd; m = 3.0
        st = max(abs(r - 0.128) - 0.003, abs(yy - 1.778) - 0.004); st = max(st, z + 0.03)
        if st < d: d = st; m = 3.0
    elif k == 3:    # tactical helmet
        d = smin(ell(x, y, z, 0, 1.742, 0.022, 0.130, 0.138, 0.148), ell(ax, y, z, 0.112, 1.700, 0.030, 0.030, 0.045, 0.040), 0.02); d = max(d, -(sk - 0.004)); lo = 1.758 - 0.085 * ss(-0.05, 0.02, z); d = smax(d, lo - y, 0.008); rim = max(abs(d + 0.004) - 0.006, abs(y - lo - 0.004) - 0.005)
        d = min(d, rim); g = box(x, y, z, 0, 1.812, -0.138, 0.024, 0.018, 0.014, 0.004)
        if g < d: d = g; m = 2.0
        rl = box(ax, y, z, 0.130, 1.760, 0.020, 0.006, 0.010, 0.050, 0.003)
        if rl < d: d = rl; m = 2.0
        gg = smax(abs(sph(x, y, z, 0, 1.700, -0.02, 0.118)) - 0.004, abs(y - 1.692) - 0.034, 0.006); gg = smax(gg, z + 0.045, 0.004)
        if gg < d: d = gg; m = 4.0
        for i in range(2):
            stp = max(abs(ell(x, y, z, 0, 1.660, -0.010, 0.108, 0.135, 0.100 - 0.0 * i)) - 0.0025, abs(z - 0.02 + 0.06 * i * 0 + (1.7 - y) * 0.30) - 0.008); stp = max(stp, y - 1.735)
            if stp < d: d = stp; m = 2.0
    else:           # bandana with a knot
        d = sk - 0.0085 - 0.0030 * ridge(x * 16, y * 26, z * 16); lo = 1.778 - 0.32 * max(0.0, z + 0.02); d = smax(d, lo - y, 0.006); kn = ell(x, y, z, 0.010, 1.715, 0.150, 0.022, 0.018, 0.016); kn = smin(kn, cap(x, y, z, 0.012, 1.71, 0.152, 0.050, 1.610, 0.165, 0.010, 0.018), 0.012); kn = smin(kn, cap(x, y, z, 0.006, 1.71, 0.152, -0.020, 1.590, 0.168, 0.010, 0.017), 0.012); d = smin(d, kn - 0.002 * noise(x * 60, y * 60, z * 60), 0.012)
    return d * 0.75, m
@njit(fastmath=True)
def tp(x, y, z, nx, ny, nz, m, p):
    k = 0.5 * (1 + 0.10 * fbm(x * 30, y * 30, z * 30) + 0.08 * noise(x * 300, y * 300, z * 300))
    if m == 2.0: k = 0.02 + 0.01 * noise(x * 40, y * 40, z * 40); return k, k, k, 0.25 if p[0] == 2 else 0.6, 0, 0, 0, 0
    if m == 3.0: k = 0.8 + 0.2 * noise(x * 90, y * 90, z * 90); return 0.80 * k, 0.55 * k, 0.12 * k, 0.24, 0, 0, 0, 0
    if m == 4.0: return 0.03, 0.045, 0.06, 0.08, 0, 0, 0, 0
    if p[0] == 4:   # paisley-ish dots
        a = math.sin(x * 190) * math.sin(y * 190) * math.sin(z * 190)
        if a > 0.32: return 0.62, 0.60, 0.56, 0.9, 0, 0, 0, 0
    return k, k, k, 0.92 if p[0] != 3 else 0.7, 1, 0, 0, 0
@njit(fastmath=True)
def th(x, y, z, m, p): return (0.0005 * math.sin(math.atan2(x, z - 0.02) * 176) * math.sin(y * 1300) if p[0] == 0 else 0.0) + 0.00025 * noise(x * 420, y * 420, z * 420) if m == 1.0 else 0.0
def go(n, f, k, pa, he, tris, tex=512, vox=.0026):
    p = np.array([k], float); V, F, N = sculpt(f, p, (-.21, 1.38, -.24), (.21, 1.93, .21), vox, tris); finish(n, f, p, V, F, N, np.full(len(V), -1.0), pa, he, tex, vox, .04)
H = dict(short=(hair, 0, 2200), curly=(hair, 1, 4200), swept=(hair, 2, 2600), long=(hair, 3, 3200), bun=(hair, 4, 2600), sides=(hair, 5, 1800), beard=(hair, 6, 2200), stache=(hair, 7, 700))
T = dict(beanie=(hat, 0, 2600), bucket=(hat, 1, 2000), policecap=(hat, 2, 2800), helmet=(hat, 3, 3600), bandana=(hat, 4, 2400))
if __name__ == "__main__":
    for n in (sys.argv[1:] or list(H) + list(T)):
        if n in H: go(n, H[n][0], H[n][1], hp, hh, H[n][2], vox=.0016 if n == "stache" else .0026)
        else: go(n, T[n][0], T[n][1], tp, th, T[n][2], vox=.0020)
