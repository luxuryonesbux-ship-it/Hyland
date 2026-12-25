"""Full-body people: one continuous ~15k-triangle mesh each, five separate fingers per hand."""
from core import *
from PIL import ImageDraw, ImageFont
# prm: 0 female 1 belly 2 top(0 tee 1 hoodie 2 shirt 3 jacket) 3 sleeve len 4 vest(1 police 2 swat) 5 cargo 6 boots 7 jaw 8 nose 9 stubble 10 age 11 gloves 12 eyes-open
A = 0.70; SA, CA = math.sin(A), math.cos(A)
SX, SY, SZ = 0.182, 1.405, 0.008
EX, EY, EZ, ER = 0.0405, 1.692, -0.0775, 0.0275
def _text():
    im = Image.new("L", (192, 48), 0); d = ImageDraw.Draw(im); f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 40); w = d.textlength("POLICE", font=f); d.text((96 - w / 2, 0), "POLICE", font=f, fill=255); return np.array(im).astype(np.float64) / 255
TXT = _text()
FZ = np.array([-0.0305, -0.0100, 0.0105, 0.0290]); FT = np.array([0.622, 0.628, 0.622, 0.607])
FLN = np.array([[0.041, 0.026, 0.0215], [0.046, 0.029, 0.0225], [0.042, 0.0265, 0.0215], [0.033, 0.0195, 0.0185]])
FR = np.array([[0.0104, 0.0094, 0.0084, 0.0068], [0.0106, 0.0096, 0.0085, 0.0069], [0.0102, 0.0092, 0.0081, 0.0066], [0.0090, 0.0081, 0.0072, 0.0060]])
CURL = np.array([[0.16, 0.42, 0.62], [0.22, 0.52, 0.78], [0.26, 0.58, 0.86], [0.24, 0.56, 0.84]])

@njit(fastmath=True)
def hand(t, w, z):
    """hand in arm space: t along the arm, w toward the palm, z thumb side negative"""
    d = 9.0
    for i in range(4): d = smin(d, cap(t, w, z, 0.530, 0.0, FZ[i] * 0.55, FT[i], 0.0, FZ[i], 0.0145, 0.0118), 0.014)
    d = smin(d, ell(t, w, z, 0.568, 0.011, -0.022, 0.034, 0.0135, 0.018), 0.012); d = smin(d, ell(t, w, z, 0.572, 0.009, 0.020, 0.034, 0.012, 0.015), 0.012)
    d = smax(d, -ell(t, w, z, 0.592, 0.0235, 0.002, 0.024, 0.0085, 0.018), 0.012)       # cupped palm
    for i in range(4):
        d = smin(d, sph(t, w, z, FT[i] - 0.002, -0.0045, FZ[i], 0.0098), 0.008)            # knuckles
    f = 9.0
    for i in range(4):
        a = t * 0 + FT[i]; b = 0.0; zz = FZ[i]; g = 9.0; sp = FZ[i] * 0.10
        for s in range(3):
            c = CURL[i, s]; l = FLN[i, s]; a2 = a + math.cos(c) * l; b2 = b + math.sin(c) * l; z2 = zz + sp * l * 8
            g = smin(g, cap(t, w, z, a, b, zz, a2, b2, z2, FR[i, s], FR[i, s + 1]), 0.0035); a = a2; b = b2; zz = z2
            if s < 2: g = smin(g, sph(t, w, z, a - 0.001, b - 0.0012, zz, FR[i, s + 1] * 1.04), 0.004)
        c = CURL[i, 2]; nx = a - math.cos(c) * 0.004 + math.sin(c) * 0.0052; ny = b - math.sin(c) * 0.004 - math.cos(c) * 0.0052
        g = smin(g, ell(t, w, z, nx, ny, zz, 0.0062, 0.0030, 0.0048), 0.0012)               # nail plate
        f = min(f, g)
    d = smin(d, f, 0.0065)
    h = cap(t, w, z, 0.546, 0.007, -0.023, 0.582, 0.017, -0.047, 0.0150, 0.0122)
    h = smin(h, cap(t, w, z, 0.582, 0.017, -0.047, 0.609, 0.024, -0.0605, 0.0116, 0.0106), 0.004); h = smin(h, cap(t, w, z, 0.609, 0.024, -0.0605, 0.631, 0.030, -0.0685, 0.0104, 0.0080), 0.004)
    h = smin(h, ell(t, w, z, 0.6275, 0.0235, -0.0735, 0.0068, 0.0055, 0.0045), 0.0015)
    return smin(d, h, 0.011)

@njit(fastmath=True)
def arm(t, w, z, fem):
    k = 1.0 - 0.14 * fem
    d = cap(t, w, z, 0.0, 0.0, 0.0, 0.275, 0.0, 0.002, 0.050 * k, 0.0385 * k)
    d = smin(d, ell(t, w, z, 0.055, -0.004, 0.0, 0.085, 0.046 * k, 0.051 * k), 0.03); d = smin(d, ell(t, w, z, 0.150, 0.012, -0.010, 0.078, 0.036 * k, 0.036 * k), 0.03)
    d = smin(d, ell(t, w, z, 0.170, -0.012, 0.010, 0.085, 0.034 * k, 0.034 * k), 0.03); d = smin(d, sph(t, w, z, 0.278, -0.014, 0.006, 0.026 * k), 0.022)
    d = smin(d, cap(t, w, z, 0.275, 0.0, 0.0, 0.530, 0.0, 0.0, 0.038 * k, 0.0215 * k), 0.02); d = smin(d, ell(t, w, z, 0.350, 0.002, -0.006, 0.090, 0.040 * k, 0.041 * k), 0.03)
    return smin(d, ell(t, w, z, 0.520, 0.0, 0.0, 0.034, 0.0195 * k, 0.0270 * k), 0.02)

@njit(fastmath=True)
def head(x, y, z, p):
    fem = p[0]; ax = abs(x)
    d = ell(x, y, z, 0, 1.732, 0.020, 0.104, 0.117, 0.124)
    jw = 0.080 + 0.013 * p[7] - 0.007 * fem
    d = smin(d, ell(x, y, z, 0, 1.640, -0.020, jw, 0.104, 0.091), 0.05)
    d = smin(d, sph(x, y, z, 0, 1.556, -0.078, 0.027 - 0.004 * fem), 0.045); d = smin(d, cap(ax, y, z, 0.018, 1.560, -0.070, 0.064 + 0.012 * p[7], 1.618, 0.004, 0.014 + 0.006 * p[7], 0.016 + 0.010 * p[7]), 0.035)
    d = smin(d, ell(ax, y, z, 0.053, 1.643, -0.073, 0.030, 0.026, 0.027), 0.035); d = smin(d, cap(ax, y, z, 0.012, 1.727, -0.107, 0.066, 1.728, -0.080, 0.014, 0.013), 0.026)
    d = smax(d, -ell(ax, y, z, EX + 0.001, EY, -0.128, 0.030, 0.021, 0.026), 0.030)       # sockets
    n = 0.82 + 0.36 * p[8] - 0.12 * fem
    d = smin(d, cap(x, y, z, 0, 1.712, -0.103, 0, 1.662, -0.112 - 0.026 * n, 0.0115, 0.0145 * n), 0.020)
    nz = -0.112 - 0.030 * n; q = smin(sph(x, y, z, 0, 1.6505, nz, 0.0195 * n), sph(ax, y, z, 0.0165 * n, 1.6465, nz + 0.012, 0.0120 * n), 0.010)
    q = smax(q, -ell(ax, y, z, 0.0085 * n, 1.6345, nz + 0.004, 0.0048 * n, 0.0060, 0.0072), 0.004); d = smin(d, q, 0.013)
    fl = 1.0 + 0.28 * fem
    d = smin(d, cap(ax, y, z, 0.003, 1.6045, -0.1130, 0.0265, 1.6005, -0.0985, 0.0066 * fl, 0.0028), 0.009)
    lo = cap(ax, y, z, 0, 1.5920, -0.1110, 0.0225, 1.5960, -0.0985, 0.0082 * fl, 0.0036)
    d = smin(d, lo, 0.0055); d = smax(d, -cap(ax, y, z, 0, 1.5988, -0.1235, 0.0290, 1.5985, -0.1055, 0.0022, 0.0012), 0.003)
    d = smin(d, cap(x, y, z, 0, 1.430, 0.022, 0, 1.590, 0.018, 0.058 - 0.010 * fem, 0.053 - 0.009 * fem), 0.030); d = smin(d, cap(ax, y, z, 0.016, 1.440, -0.028, 0.062, 1.625, 0.030, 0.012, 0.014), 0.022)   # neck + sternomastoid
    if fem < 0.5: d = smin(d, sph(x, y, z, 0, 1.512, -0.036, 0.011), 0.016)
    # ears
    ex = ax - 0.1085; ey = y - 1.683; ez = z - 0.020; ex, ez = rot(ex, ez, -0.42); ey, ez = rot(ey, ez, 0.16)
    e = ell(ex, ey, ez, 0.004, 0, 0.004, 0.0125, 0.0350, 0.0235); e = smax(e, -ell(ex, ey, ez, 0.0165, 0.003, 0.0015, 0.0115, 0.0225, 0.0135), 0.005); e = smin(e, ell(ex, ey, ez, 0.0085, 0.002, 0.010, 0.0042, 0.0150, 0.0036), 0.004); e = smin(e, sph(ex, ey, ez, 0.003, -0.030, -0.006, 0.0088), 0.009)
    d = smin(d, e, 0.009)
    # eye cavity, then lids as a shell with an almond opening
    dx = ax - EX; dy = y - EY; r = L3(dx, dy, z - EZ); d = smax(d, -(r - ER - 0.0006), 0.003)
    u = dx / ER; o = p[12]
    up = (0.0128 + 0.0022 * fem) * o * (1 - 0.62 * u * u) + 0.0012 * u; lw = -0.0116 * o * (1 - 0.72 * u * u) + 0.0012 * u
    opn = max(dy - up, lw - dy)
    if z > EZ: opn = 0.01
    lid = smax(r - ER - 0.0034, -opn, 0.0026); lid = max(lid, -(r - ER - 0.0004))
    return smin(d, lid, 0.010), opn

@njit(**FM)
def gs(x, m, s): q = (x - m) / s; return math.exp(-q * q)

@njit(fastmath=True)
def man(x, y, z, p):
    fem = p[0]; bel = p[1]; ax = abs(x); best = 9.0; mat = 1.0
    # ---- head + neck
    if y > 1.40:
        d, _o = head(x, y, z, p); best = d
    # ---- arms
    qx = ax - SX; qy = y - SY; t = qx * SA - qy * CA; w = -qx * CA - qy * SA; zz = z - SZ
    da = arm(t, w, zz, fem)
    if t > 0.49:
        dh = hand(t, w, zz)
        if p[11] > 0.5: dh -= 0.0022
        da = smin(da, dh, 0.014)
    if da < best: best = da; mat = 11.0 if (p[11] > 0.5 and t > 0.50) else 1.0
    # ---- torso volume
    b = ell(x, y, z, 0, 1.265, 0.004, 0.152 - 0.022 * fem, 0.205, 0.103 - 0.010 * fem); b = smin(b, cap(ax, y, z, 0.02, 1.425, 0.020, 0.165 - 0.02 * fem, 1.396, 0.008, 0.050, 0.046), 0.07)
    b = smin(b, ell(x, y, z, 0, 1.085, 0.002 - 0.02 * bel, 0.130 - 0.018 * fem + 0.045 * bel, 0.150, 0.094 + 0.062 * bel), 0.07); b = smin(b, ell(x, y, z, 0, 0.955, 0.006, 0.158 + 0.012 * bel, 0.115, 0.112 + 0.02 * bel), 0.07)
    b = smin(b, ell(ax, y, z, 0.070, 0.905, 0.050, 0.082, 0.088, 0.076), 0.05)
    if fem > 0.5: b = smin(b, ell(ax, y, z, 0.066, 1.262, -0.078, 0.060, 0.062, 0.050), 0.035)
    else: b = smin(b, ell(ax, y, z, 0.070, 1.315, -0.062, 0.076, 0.058, 0.042), 0.04)
    # ---- legs / trousers
    lx = ax - 0.092; ln = cap(ax, y, z, 0.092, 0.900, 0.002, 0.103, 0.500, -0.006, 0.090, 0.0585); ln = smin(ln, ell(ax, y, z, 0.104, 0.500, -0.026, 0.044, 0.055, 0.040), 0.03)
    ln = smin(ln, cap(ax, y, z, 0.103, 0.500, 0.000, 0.108, 0.085, 0.012, 0.0560, 0.0520), 0.03); ln = smin(ln, ell(ax, y, z, 0.104, 0.350, 0.026, 0.050, 0.120, 0.050), 0.04)
    pd = smin(ln, smax(b, y - 0.985, 0.01), 0.045) - 0.007 - 0.004 * p[5]
    if p[6] > 0.5: pd = smax(pd, 0.205 - y, 0.008)
    else: pd = smax(pd, 0.058 + 0.02 * ss(-0.02, -0.06, z) - y, 0.006)
    if abs(pd) < 0.03 and y < 1.0:
        s = 1.0 if x > 0 else 7.0
        fo = 0.0075 * gs(y, 0.500, 0.085) * ridge(x * 7 + s, y * 25 + noise(x * 9, y * 5, z * 9) * 1.2, z * 7) + 0.0095 * gs(y, 0.130, 0.075) * ridge(x * 6 + s, y * 31 + noise(x * 8, s, z * 8) * 1.4, z * 6)
        fo += 0.0050 * ridge(x * 13 + s, y * 2.6, z * 13) * ss(0.95, 0.80, y) + 0.0065 * gs(y, 0.865, 0.050) * ridge(ax * 9 + y * 19, y * 9, z * 9 + s) + 0.003 * noise(x * 14, y * 14, z * 14)
        pd -= fo
    if p[5] > 0.5 and y > 0.55 and y < 0.80: pd = smin(pd, box(ax, y, z, 0.178, 0.680, 0.010, 0.012, 0.075, 0.055, 0.010), 0.010)
    if pd < best: best = pd; mat = 3.0
    # ---- top
    tp = p[2]; loose = (0.013 if p[4] < 0.5 else 0.006) + (0.010 if tp == 1 and p[4] < 0.5 else 0.0) + (0.008 if tp == 3 else 0.0)
    hem = 0.900 if tp != 2 else 0.955
    s = (smin(b, ell(x, y, z, 0, 1.090, -0.006 - 0.02 * bel, 0.150 - 0.012 * fem + 0.045 * bel, 0.300, 0.108 + 0.055 * bel), 0.05) if p[4] < 0.5 else b) - loose
    s = smax(s, hem + 0.012 * math.cos(x * 9.0) - y, 0.008)
    if fem < 0.5 or tp != 0: nk = 0.0
    else: nk = 0.018
    s = smax(s, -ell(x, y, z, 0, 1.492 - nk * 0.4, -0.012 - nk, 0.074 + nk, 0.062 + nk * 1.6, 0.078 + nk), 0.008)
    sl = p[3]; ta = arm(t, w, zz, fem) - loose * (0.70 if t < 0.10 else (0.95 if sl > 0.3 else 1.0))
    if sl < 0.3: ta = smin(ta, cap(t, w, zz, 0.06, 0.004, 0, sl, 0.006, 0, 0.060 - 0.007 * fem, 0.058 - 0.008 * fem), 0.03)
    ta = smax(ta, t - sl, 0.007)
    if tp == 1 or tp == 3: ta = smin(ta, tor(w, t, zz, 0, sl - 0.018, 0, 0.0285, 0.0135), 0.007)       # cuffs
    s = smin(s, ta, 0.045)
    if tp == 0: s = smin(s, tor(x, y + (z + 0.01) * -0.42, z, 0, 1.452 - nk * 1.5, 0.004, 0.0775 + nk, 0.0062), 0.006)
    if tp == 1:   # hood, pocket, ribbed hem
        hd = tor(x, (y - 1.448) * 0.9 - (z - 0.02) * 0.42 + 1.448, z, 0, 1.452, 0.020, 0.090, 0.0300); hd = smin(hd, ell(x, y, z, 0, 1.405, 0.112, 0.092, 0.070, 0.038), 0.04); s = smin(s, hd, 0.016)
        s = smin(s, box(x, y, z, 0, 1.010, -0.128 - 0.07 * bel, 0.092 + (1.07 - y) * 0.25, 0.062, 0.018, 0.012), 0.010); s = smin(s, tor(x / 1.45, y, z / 1.02, 0, 0.922, 0.0, 0.1155, 0.0150), 0.012)
    if tp == 2 or tp == 3:   # collar
        cy = y - 1.462 + (z - 0.01) * 0.36; cr = math.hypot(x, z - 0.012); co = max(abs(cr - 0.076 - (0.02 - cy) * 0.35) - 0.0052, abs(cy) - 0.023) ; gap = 0.010 + max(0.0, -cy + 0.02) * 0.9
        if z < 0: co = smax(co, gap - ax, 0.004)
        s = smin(s, co - 0.002, 0.006)
    if abs(s) < 0.035:
        q = 1.0 if x > 0 else 4.0; k = 1.25 if tp == 1 else (0.8 if tp == 2 else 1.0)
        fo = 0.0062 * ridge(x * 11 + 3, y * 3.1, z * 11) * ss(1.34, 1.05, y) + 0.0070 * gs(y, hem + 0.075, 0.055) * ridge(x * 5, y * 23 + noise(x * 7, y * 3, z * 7) * 1.3, z * 5)
        ang = math.atan2(y - 1.290, ax - 0.170); rr = math.hypot(y - 1.290, ax - 0.170); fo += 0.0042 * gs(rr, 0.065, 0.040) * ss(0.012, 0.045, rr) * math.sin(ang * 6 + noise(x * 9, y * 9, z * 9) * 2.4)
        if t > 0.05: fo = fo * ss(0.14, 0.05, t) + ss(0.05, 0.16, t) * (0.0070 * gs(t, 0.285, 0.075) * ridge(t * 27, w * 8 + q, zz * 8) + 0.0060 * ss(sl - 0.16, sl - 0.03, t) * ridge(t * 30 + noise(w * 20, zz * 20, q), w * 7, zz * 7 + q) * (1.0 if sl > 0.3 else 0.35) + 0.0035 * ridge(t * 5, w * 16, zz * 16 + q))
        s -= fo * k
    if s < best: best = s; mat = 2.0
    if tp == 1:
        ds = min(cap(ax, y, z, 0.030, 1.425, -0.106, 0.034, 1.255, -0.1505, 0.0046, 0.0046), cap(ax, y, z, 0.034, 1.255, -0.1505, 0.034, 1.232, -0.1525, 0.0060, 0.0062)) + (0.0 if p[4] < 0.5 else 9.0)
        if ds < best: best = ds; mat = 10.0
    # ---- belt
    if p[4] > 0.5 or tp == 2:
        bt = smax(b - 0.021, abs(y - 0.958) - 0.021, 0.006)
        if p[4] > 0.5:
            bt = smin(bt, box(ax, y, z, 0.155, 0.930, -0.060, 0.026, 0.040, 0.030, 0.010), 0.006); bt = smin(bt, box(x, y, z, 0.196, 0.865, 0.010, 0.022, 0.095, 0.036, 0.014), 0.006); bt = smin(bt, box(x, y, z, -0.186, 0.915, 0.025, 0.020, 0.045, 0.028, 0.010), 0.006)
        if bt < best: best = bt; mat = 6.0
        bk = box(x, y, z, 0, 0.958, -0.136 - 0.085 * bel, 0.025, 0.018, 0.010, 0.005)
        if bk < best: best = bk; mat = 8.0
    # ---- vest
    if p[4] > 0.5:
        v = b - 0.036 - 0.006 * (p[4] - 1); lo = 1.005
        v = smax(v, lo - y, 0.018); v = smax(v, y - 1.385 + 0.9 * ss(0.05, 0.0, abs(ax - 0.095)) * 0.0 - 0.055 * ss(0.050, 0.075, ax) * ss(0.145, 0.115, ax), 0.014); v = smax(v, -cyly_x(ax, y, z), 0.016)
        v = smax(v, -ell(x, y, z, 0, 1.480, -0.050, 0.082, 0.115, 0.110), 0.014)
        for c in range(3): v = smin(v, box(x, y, z, (c - 1) * 0.088, 1.075, -0.158, 0.036, 0.046, 0.020, 0.010), 0.004)
        v = smin(v, box(x, y, z, 0.0, 1.245, -0.136, 0.098, 0.030, 0.012, 0.005), 0.003); v = smin(v, box(x, y, z, 0.0, 1.265, 0.142, 0.110, 0.036, 0.012, 0.005), 0.003)
        v = smin(v, box(x, y, z, 0.112, 1.335, -0.098, 0.018, 0.036, 0.016, 0.006), 0.004); v = smin(v, cap(x, y, z, 0.120, 1.365, -0.098, 0.122, 1.432, -0.090, 0.0042, 0.0034), 0.004)
        if p[4] > 1.5: v = smin(v, ell(ax, y, z, 0.205, 1.395, 0.006, 0.062, 0.070, 0.074), 0.02) if ax > 0.13 else v
        if abs(v) < 0.02: v -= 0.0015 * noise(x * 30, y * 30, z * 30) + 0.0016 * (1.0 if (y < 1.21 and math.sin(y * 170) > 0.72) else 0.0)
        if v < best: best = v; mat = 7.0
    if p[4] > 1.5:
        kp = ell(ax, y, z, 0.104, 0.515, -0.060, 0.056, 0.080, 0.036)
        if kp < best: best = kp; mat = 7.0
    # ---- shoes
    if y < 0.34:
        fx = ax - 0.110; fx2, fz2 = rot(fx, z, 0.10); up = cap(fx2, y, fz2, 0, 0.066, 0.030, 0, 0.050, -0.110, 0.046, 0.038); up = smin(up, ell(fx2, y, fz2, 0.0, 0.055, -0.120, 0.047, 0.038, 0.062), 0.03); up = smin(up, ell(fx2, y, fz2, 0, 0.060, 0.045, 0.041, 0.052, 0.045), 0.03)
        up = smin(up, cap(fx2, y, fz2, 0, 0.075, 0.018, 0, 0.250 if p[6] > 0.5 else 0.105, 0.020, 0.048, 0.057 if p[6] > 0.5 else 0.046), 0.03); up = smax(up, 0.022 - y, 0.004)
        if p[6] < 0.5: up = smin(up, box(fx2, y - 0.105 - fz2 * 0.45, fz2, 0, 0, -0.030, 0.024, 0.010, 0.042, 0.008), 0.010)   # tongue
        sw = 0.0455 + 0.006 * math.sin((fz2 + 0.02) * 20) * 0.6; r2 = max(0.0, abs(fz2 + 0.045) - 0.092); so = math.hypot(max(0.0, abs(fx2) - sw + 0.030), r2) - 0.034; so = smax(so, abs(y - 0.0165) - 0.0165, 0.006)
        if up < best: best = up; mat = 4.0
        if so < best: best = so; mat = 5.0
        if fz2 < 0.0 and fz2 > -0.10 and y > 0.07:
            lc = 9.0; yy = up
            for c in range(4 if p[6] < 0.5 else 0): lc = min(lc, max(abs(fz2 + 0.022 + c * 0.0170) - 0.0036, abs(up) - 0.0042, abs(fx2) - 0.026))
            if lc < best: best = lc; mat = 10.0
    return best, mat

@njit(**FM)
def cyly_x(ax, y, z):
    """armhole cutter for the vest"""
    return ell(ax, y, z, 0.232, 1.335, 0.004, 0.092, 0.125, 0.110)

@njit(**FM)
def w_(ax, y): return -(ax - SX) * CA - (y - SY) * SA

@njit(fastmath=True)
def paint(x, y, z, nx, ny, nz, m, p):
    fem = p[0]; ax = abs(x); n1 = fbm(x * 24, y * 24, z * 24); n2 = noise(x * 210, y * 210, z * 210); n3 = noise(x * 5, y * 5, z * 5 + 11)
    if m == 20.0:     # eyeball
        a = math.acos(cl(-nz, -1.0, 1.0)); an = math.atan2(ny, nx); i0 = 0.47; 
        if a < 0.205: return 0.012, 0.012, 0.015, 0.05, 0, 0, 0, 0
        if a < i0:
            f = (a - 0.205) / (i0 - 0.205); st = 0.72 + 0.5 * noise(an * 9, f * 1.5, 3.0) + 0.3 * noise(an * 23, f * 3, 8.0); k = st * (1.15 - 0.85 * f * f * f); 
            return 0.26 * k, 0.13 * k, 0.045 * k, 0.05, 0, 0, 0, 0
        v = ss(0.75, 1.35, a); e = ss(i0, i0 + 0.05, a); q = (0.55 + 0.45 * e); return 0.93 * q, (0.915 - 0.16 * v) * q, (0.89 - 0.18 * v) * q, 0.07, 0, 0, 0, 0
    if m == 22.0:     # brow hair
        k = 0.40 + 0.10 * noise(ax * 420 + y * 500, y * 90, z * 40); return k, k, k, 0.75, 0, 0, 0, 1
    if m == 1.0 or m == 21.0:
        r = g = b = 0.5 * (1 + n1 * 0.07 + n3 * 0.045); ro = 0.56 + n2 * 0.05
        if y > 1.40:
            q = 0.9 * gs(L3(ax - 0.058, y - 1.640, z + 0.090), 0, 0.030) + 0.85 * gs(L3(x, y - 1.650, z + 0.140), 0, 0.024) + 0.45 * ss(0.098, 0.115, ax) * ss(1.62, 1.66, y) + 0.25 * gs(y, 1.556, 0.02) * ss(-0.08, -0.1, z)
            r *= 1 + 0.03 * q; g *= 1 - 0.085 * q; b *= 1 - 0.075 * q; ro -= 0.13 * gs(L3(x, y - 1.66, z + 0.135), 0, 0.03) + 0.06 * ss(1.70, 1.76, y)
            up = cap(ax, y, z, 0.003, 1.6045, -0.1130, 0.0265, 1.6005, -0.0985, 0.0066, 0.0028); lo = cap(ax, y, z, 0, 1.5920, -0.1110, 0.0225, 1.5960, -0.0985, 0.0082, 0.0036); l = ss(0.0026, -0.0002, min(up, lo)); lk = 0.55 + 0.45 * fem
            r *= 1 - 0.02 * l; g *= 1 - 0.20 * l * lk; b *= 1 - 0.16 * l * lk; ro = ro * (1 - l) + 0.34 * l; c = gs(y, 1.5988, 0.0016) * ss(0.030, 0.026, ax) * ss(-0.09, -0.10, z); r *= 1 - 0.62 * c; g *= 1 - 0.72 * c; b *= 1 - 0.72 * c
            e = L3(ax - EX, y - EY, z - EZ); s = ss(0.048, 0.030, e) * ss(-0.05, -0.08, z); r *= 1 - 0.07 * s; g *= 1 - 0.10 * s; b *= 1 - 0.07 * s
            if m == 1.0 and e < 0.0335 and z < EZ:
                _d, op = head(x, y, z, p); la = ss(0.0024, 0.0004, abs(op)) * (1.0 if y > EY else 0.45 + 0.3 * fem); r *= 1 - 0.86 * la; g *= 1 - 0.88 * la; b *= 1 - 0.88 * la
            if p[9] > 0.01:
                bd = ss(1.646, 1.612, y - 0.42 * max(0.0, z + 0.03)) * ss(1.525, 1.555, y) * (1 - l) * ss(0.055, 0.02, z); sp = 0.72 + 0.5 * noise(x * 640, y * 640, z * 640); bd *= p[9] * sp
                r *= 1 - 0.27 * bd; g *= 1 - 0.23 * bd; b *= 1 - 0.18 * bd
        else:
            qx = ax - SX; qy = y - SY; t = qx * SA - qy * CA; w = -qx * CA - qy * SA; q = 0.0
            if t > 0.60: q = 0.55 * gs(w, -0.010, 0.010) * gs(t, 0.622, 0.012) + 0.6 * ss(0.660, 0.70, t)
            if t > 0.53: q += 0.35 * ss(0.004, 0.014, w)
            q += 0.5 * gs(L3(t - 0.278, w + 0.03, 0), 0, 0.03); r *= 1 + 0.02 * q; g *= 1 - 0.065 * q; b *= 1 - 0.06 * q
            if t > 0.61 and w < 0.06:      # finger nails
                for i in range(4):
                    a = FT[i]; bb = 0.0; zz = FZ[i]
                    for s in range(3): a += math.cos(CURL[i, s]) * FLN[i, s]; bb += math.sin(CURL[i, s]) * FLN[i, s]; zz += FZ[i] * 0.10 * FLN[i, s] * 8
                    c = CURL[i, 2]; k = ell(t, w, z - SZ, a - math.cos(c) * 0.004 + math.sin(c) * 0.0052, bb - math.sin(c) * 0.004 - math.cos(c) * 0.0052, zz, 0.0068, 0.0040, 0.0053)
                    if k < 0.0004: r *= 1.12; g *= 1.10; b *= 1.12; ro = 0.28
                k = ell(t, w, z - SZ, 0.6275, 0.0235, -0.0735, 0.0075, 0.0065, 0.0052)
                if k < 0.0004: r *= 1.12; g *= 1.10; b *= 1.12; ro = 0.28
        return r, g, b, ro, 1, 0, 0, 0
    if m == 2.0:
        k = 0.5 * (1 + n1 * 0.018 + n2 * 0.018 + n3 * 0.022); ro = 0.93
        qx = ax - SX; qy = y - SY; t = qx * SA - qy * CA; hem = 0.900 if p[2] != 2 else 0.955
        if p[2] == 0: k *= 1 - 0.20 * gs(y, hem + 0.026, 0.0018) - (0.20 * gs(t, p[3] - 0.022, 0.0018) if (t > 0.08 and math.hypot(w_(ax, y), z) < 0.085) else 0.0) - 0.10 * gs(math.hypot(x, z - 0.004), 0.0855, 0.002) * ss(1.40, 1.42, y)
        if p[2] == 1 or p[2] == 3:
            if y < 0.945 and t < 0.1: k *= 0.90 + 0.12 * math.sin(math.atan2(x, z) * 95)
            if t > p[3] - 0.045: k *= 0.90
        if p[2] == 1 and z < -0.08 and y < 1.08 and y > 0.94: k *= 1 - 0.22 * gs(abs(ax - (0.092 + (1.07 - y) * 0.25)), 0.006, 0.002)
        if p[2] == 2:
            if z < 0 and t < 0.12:
                k *= 1 - 0.18 * gs(ax, 0.014, 0.0014); 
                if ax < 0.006 and abs((y * 14.0) % 1.0 - 0.5) < 0.075: return 0.86, 0.85, 0.80, 0.35, 0, 0, 0, 0
            if x < 0 and L3(x + 0.085, (y - 1.300) * 0.85, 0) < 0.019 and z < 0 and p[4] < 0.5: return 0.85, 0.62, 0.18, 0.30, 0, 0, 0, 0
        if p[2] == 3:
            ro = 0.42 + 0.10 * n1; k *= 1 + 0.10 * ridge(x * 40, y * 40, z * 40); 
            if z < 0 and ax < 0.0060 and y < 1.45 and t < 0.1: s = 0.45 + 0.35 * (1.0 if math.sin(y * 1500) > 0 else 0.0); return s, s, s * 0.96, 0.30, 0, 0, 0, 0
            if z < 0: k *= 1 - 0.25 * gs(ax, 0.020, 0.0016)
        return k, k, k, ro, 0, 1, 0, 0
    if m == 3.0:
        sd = ax - 0.092 - 0.012 * ss(0.9, 0.1, y); fd = 0.16 * gs(y, 0.70, 0.13) * ss(-0.02, -0.07, z) + 0.14 * gs(y, 0.500, 0.06) * ss(-0.02, -0.05, z) + 0.10 * gs(y, 0.86, 0.06) * ss(0.02, 0.07, z)
        tw = 0.0; k = 0.5 * (1 + n1 * 0.045 + n2 * 0.08 + tw + (fd if p[5] < 0.5 else fd * 0.3)); ro = 0.95
        se = gs(z, 0.012, 0.0016) * ss(0.02, 0.04, abs(sd)); k *= 1 - 0.30 * se; k *= 1 - 0.28 * gs(y, 0.092, 0.0016) * (1 if p[6] < 0.5 else 0)
        if y > 0.80 and z < -0.04: k *= 1 - 0.32 * gs(math.hypot(ax - 0.150, y - 0.985), 0.075, 0.0016); k *= 1 - 0.34 * gs(ax, 0.0, 0.0016) * ss(0.80, 0.84, y)
        if y > 0.80 and z > 0.05 and abs(abs(ax - 0.080) - 0.044) < 0.0016 and abs(y - 0.895) < 0.055: k *= 0.70
        return k, k, k, ro, 0, 0, 1, 0
    if m == 4.0:
        if p[6] > 0.5 or p[4] > 0.5: k = 0.085 * (1 + n1 * 0.3); return k, k, k * 1.05, 0.38 + n1 * 0.1, 0, 0, 0, 0
        k = 1 + n1 * 0.05; st = 1.0 if (abs((z + 0.02) * 0.9 + (y - 0.06) * 1.3) < 0.010 and y < 0.09 and z > -0.08) else 0.0
        if st > 0: return 0.30, 0.31, 0.34, 0.5, 0, 0, 0, 0
        return 0.80 * k, 0.79 * k, 0.76 * k, 0.62, 0, 0, 0, 0
    if m == 5.0:
        if p[6] > 0.5 or p[4] > 0.5: return 0.05, 0.05, 0.055, 0.7, 0, 0, 0, 0
        k = (0.90 if y > 0.010 else 0.45) * (1 - 0.16 * ss(0.02, 0.0, y) + n1 * 0.10); k *= 1 - 0.3 * gs(y, 0.021, 0.0012); return k, k * 0.985, k * 0.95, 0.7, 0, 0, 0, 0
    if m == 6.0: k = 0.075 * (1 + n1 * 0.35); return k, k * 0.95, k * 0.92, 0.42, 0, 0, 0, 0
    if m == 7.0:
        k = 0.115 * (1 + n1 * 0.18 + n2 * 0.16); 
        u = x; tv = -1.0
        if z < 0 and abs(y - 1.245) < 0.026 and ax < 0.092: tv = (1.271 - y) / 0.052; tu = (x / 0.184 + 0.5); tu = 1 - tu
        if z > 0 and abs(y - 1.265) < 0.032 and ax < 0.104: tv = (1.297 - y) / 0.064; tu = (x / 0.208 + 0.5)
        if tv >= 0:
            i = int(cl(tv * 47, 0, 47)); j = int(cl(tu * 191, 0, 191)); q = TXT[i, j]; return k * (1 - q) + 0.90 * q, k * (1 - q) + 0.91 * q, k * 1.05 * (1 - q) + 0.93 * q, 0.8 - 0.3 * q, 0, 0, 0, 0
        return k, k * 1.03, k * 1.14, 0.88, 0, 0, 0, 0
    if m == 8.0: k = 0.72 + n1 * 0.12; return k, k * 0.90, k * 0.62, 0.25, 0, 0, 0, 0
    if m == 10.0: k = 0.88 + n2 * 0.08; return k, k, k * 0.97, 0.85, 0, 0, 0, 0
    if m == 11.0: k = 0.10 * (1 + n1 * 0.3); return k, k, k * 1.05, 0.7, 0, 0, 0, 0
    return 0.5, 0.5, 0.5, 0.6, 0, 0, 0, 0

@njit(fastmath=True)
def height(x, y, z, m, p):
    ax = abs(x)
    if m == 1.0:
        h = 0.00016 * noise(x * 520, y * 520, z * 520) + 0.00028 * noise(x * 150, y * 150, z * 150)
        if y > 1.5:
            if z < -0.05: h -= (0.0008 + 0.0009 * p[10]) * (gs(y, 1.768 + 0.004 * math.sin(x * 60), 0.0022) + gs(y, 1.784 + 0.003 * math.sin(x * 50 + 1), 0.0022)) * ss(0.065, 0.04, ax) + (0.0012 + 0.0010 * p[10]) * gs(ax - 0.026 - (1.650 - y) * 0.50, 0.0, 0.0030) * ss(1.592, 1.606, y) * ss(1.652, 1.640, y)
            e = math.hypot(ax - EX, y - EY); 
            if z < EZ and y < EY: h -= 0.0009 * gs(e, 0.0345, 0.0018)
            if z < -0.09 and abs(y - 1.598) < 0.014: h += 0.0003 * math.sin(x * 1400 + noise(x * 300, y * 300, 0.0) * 2)
        else:
            qx = ax - SX; qy = y - SY; t = qx * SA - qy * CA; w = -qx * CA - qy * SA
            if t > 0.60:
                for i in range(4):
                    if abs(z - SZ - FZ[i] * 1.05) < 0.010:
                        k1 = FT[i] + FLN[i, 0] * math.cos(CURL[i, 0]); k2 = k1 + FLN[i, 1] * math.cos(CURL[i, 1])
                        for c in range(3): h -= 0.00055 * (gs(t, k1 + (c - 1) * 0.0030, 0.0008) + gs(t, k2 + (c - 1) * 0.0025, 0.0007))
            elif t > 0.53 and w > 0: h -= 0.0008 * (gs(w * 0 + (t - 0.585) - 0.35 * (z - 0.0), 0.0, 0.0012) + gs((t - 0.602) + 0.25 * z, 0.0, 0.0012))
        return h
    if m == 2.0 or m == 3.0:
        h = 0.00011 * noise(x * 420, y * 420, z * 420) + 0.00016 * ridge(x * 38, y * 38, z * 38)
        if p[2] == 1 and m == 2.0 and y < 0.945: h += 0.0010 * math.sin(math.atan2(x, z) * 95)
        return h
    if m == 7.0: return 0.0004 * math.sin(x * 900) * math.sin(y * 900) + 0.0003 * noise(x * 300, y * 300, z * 300)
    if m == 6.0 or m == 11.0 or m == 4.0: return 0.0004 * noise(x * 260, y * 260, z * 260)
    if m == 22.0: return 0.00035 * math.sin(ax * 1100 + y * 1500 + noise(x * 200, y * 200, z * 200) * 3)
    return 0.0

@njit(fastmath=True)
def brow(x, y, z, p):
    ax = abs(x); y0 = y + 0.0035 * (1 - p[0]); d = smin(cap(ax, y0, z, 0.0165, 1.7345, -0.1165, 0.0430, 1.7430, -0.1090, 0.0055, 0.0066), cap(ax, y0, z, 0.0430, 1.7430, -0.1090, 0.0680, 1.7325, -0.0885, 0.0066, 0.0032), 0.004)
    return d * (1.0) + 0.0008 * noise(x * 300 + y * 300, y * 60, z * 60) + 0.0018 * p[0], 22.0

def warp(V):
    """importance map for the mesh reducer: big = keep more triangles (face and fingers win over trouser folds)"""
    h = np.clip((V[:, 1] - 1.48) / 0.08, 0, 1); f = h * np.clip((0.0 - V[:, 2]) / 0.05, 0, 1); k = 1 + 1.0 * h + 1.25 * f; c = np.array([0, 1.66, 0.0]); W = c + (V - c) * k[:, None]; W[:, 1] += 2.0 * h
    lo = np.clip((0.95 - V[:, 1]) / 0.05, 0, 1); W[:, 1] = np.where(V[:, 1] < 0.95, 0.95 + (V[:, 1] - 0.95) * (1 - 0.35 * lo), W[:, 1])
    for s in (-1, 1):
        qx = V[:, 0] * s - SX; qy = V[:, 1] - SY; t = qx * SA - qy * CA; w = -qx * CA - qy * SA; g = np.clip((t - 0.36) / 0.19, 0, 1); g = g * g * (np.hypot(w, V[:, 2]) < 0.13) * (V[:, 0] * s > 0.33); w0 = np.array([s * (SX + SA * 0.5), SY - CA * 0.5, SZ])
        W = np.where(g[:, None] > 0, w0 + (V - w0) * (1 + 3.2 * g[:, None]) + np.array([s * 0.9, 0, 0]) * g[:, None], W)
    return W

def P3(t, w, z, s): return (s * (SX + t * SA - w * CA), SY - t * CA - w * SA, SZ + z)
def skeleton():
    B = [("hips", (-.05, .93, 0), (.05, .93, 0), .11, None), ("spine", (-.04, 1.08, 0), (.04, 1.08, 0), .115, None), ("chest", (-.12, 1.33, 0), (.12, 1.33, 0), .10, None), ("neck", (0, 1.47, .015), (0, 1.52, .015), .055, None), ("head", (0, 1.62, -.02), (0, 1.76, .01), .10, None)]
    for s, n in ((-1, "l"), (1, "r")):
        B += [("arm_" + n, P3(.02, 0, 0, s), P3(.262, 0, 0, s), .046, None), ("fore_" + n, P3(.290, 0, 0, s), P3(.512, 0, 0, s), .034, None), ("hand_" + n, P3(.545, 0, 0, s), P3(.605, 0, 0, s), .030, None)]
        for i in range(4):
            a, b, z = FT[i], 0.0, FZ[i]; pts = [(a, b, z)]
            for k in range(3): a += math.cos(CURL[i, k]) * FLN[i, k]; b += math.sin(CURL[i, k]) * FLN[i, k]; z += FZ[i] * .1 * FLN[i, k] * 8; pts.append((a, b, z))
            nm = "idx" if i == 0 else "fin"; B += [(f"{nm}1_{n}", P3(pts[0][0] + .006, *pts[0][1:], s), P3(*pts[1], s), .0095, None), (f"{nm}2_{n}", P3(*pts[1], s), P3(*pts[3], s), .008, None)]
        B += [("thumb_" + n, P3(.572, .014, -.040, s), P3(.631, .030, -.0685, s), .0110, None)]
        B += [("leg_" + n, (s * .094, .86, 0), (s * .102, .525, 0), .078, None), ("shin_" + n, (s * .104, .475, 0), (s * .108, .125, .012), .052, None), ("foot_" + n, (s * .108, .055, .03), (s * .125, .035, -.13), .040, None)]
        B += [("eye_" + n, (0, 0, 0), (0, 0, 0), 0.01, (20.0, s)), ("lid_" + n, (0, 0, 0), (0, 0, 0), 0.01, (21.0, s)), ("brow_" + n, (0, 0, 0), (0, 0, 0), 0.01, (22.0, s))]
    return B
def order(B): return list(dict.fromkeys(b[0] for b in B))
_w = weights
def body_weights(V, FMv, B):
    """several capsules can share one bone: take the closest"""
    O = order(B); D = np.full((len(V), len(O)), 9.0); R = np.zeros(len(O))
    for nm, a, b, r, fm in B:
        i = O.index(nm); a = np.array(a); b = np.array(b); ab = b - a; t = np.clip(((V - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); d = np.linalg.norm(V - a - t[:, None] * ab, axis=1) - r
        d = np.where(FMv < 0, d, 9.0) if fm is None else np.where((FMv == fm[0]) & (np.sign(V[:, 0]) == fm[1]), -5.0, 9.0); D[:, i] = np.minimum(D[:, i], d); R[i] = r
    # hips own the shirt hem: legs only take over below it
    lo = np.clip((V[:, 1] - 0.80) / 0.10, 0, 1); 
    for n in "lr": D[:, O.index("leg_" + n)] += lo * 0.05
    o = np.argsort(D, 1)[:, :3]; d = np.take_along_axis(D, o, 1); s = R[o[:, 0]] * 0.36 + 0.0012
    w = np.exp(-(d - d[:, :1]) / s[:, None]); w[w < 0.04] = 0; w /= w.sum(1)[:, None]
    return np.c_[o[:, 0] + 64.0 * o[:, 1], o[:, 2], w[:, 1], w[:, 2]].astype(np.float32)
import core; core.weights = body_weights

#               fem  bel top slv  vest car boot jaw nose stub age glv open
VAR = {
    "man_tee":  [0, .10, 0, .175, 0, 0, 0, .3, .45, .55, .3, 0, 1.00],
    "man_hood": [0, .15, 1, .505, 0, 0, 0, .1, .60, .85, .2, 0, 0.92],
    "woman":    [1, .00, 0, .120, 0, 0, 0, 0., .10, .00, .0, 0, 1.12],
    "man_big":  [0, .95, 2, .190, 0, 1, 0, 1., .90, .70, .9, 0, 0.88],
    "cop":      [0, .25, 2, .190, 1, 1, 0, .6, .55, .45, .5, 0, 0.98],
    "swat":     [0, .10, 1, .505, 2, 1, 1, .7, .50, .60, .4, 1, 0.80],
    "goon":     [0, .20, 3, .505, 0, 0, 1, .8, .75, 1.0, .6, 0, 0.80],
}
def build(name, tex=1024, tris=13300, vox=0.0027):
    p = np.array(VAR[name], float); t0 = time.time()
    body = sculpt(man, p, (-.70, -.01, -.24), (.70, 1.88, .22), vox, tris, warp); br = sculpt(brow, p, (-.09, 1.70, -.14), (.09, 1.77, -.06), .0011, 520)
    parts = [(*body, None), (*br, 22.0)]
    for s in (-1, 1):
        parts.append((*uvsphere((s * EX, EY, EZ), (ER,) * 3, 22, 9, -1.0, 0.15), 20.0)); parts.append((*uvsphere((s * EX, EY, EZ), (ER + .0021,) * 3, 18, 8, 0.36, 1.0, 1), 21.0))
    V, F, N, M = join(parts); print(name, "sculpted", len(F), f"{time.time() - t0:.0f}s", flush=True)
    finish(name, man, p, V, F, N, M, paint, height, tex, vox, .055, skeleton())
if __name__ == "__main__":
    for n in (sys.argv[1:] or VAR): build(n)
