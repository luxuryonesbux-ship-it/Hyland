"""Sculpting toolkit: signed-distance modelling -> mesh -> UVs -> baked paint/normal/AO maps.
Every character, gun, item and car in the game is sculpted from code with this file."""
import numpy as np, math, struct, os, sys, time
from numba import njit, prange
from skimage.measure import marching_cubes
from scipy.spatial import cKDTree
import xatlas
from PIL import Image
RAW = "/tmp/forge"
FM = dict(fastmath=True, inline="always")

# ------------------------------------------------------------------ scalar SDF primitives
@njit(**FM)
def L3(x, y, z): return math.sqrt(x * x + y * y + z * z)
@njit(**FM)
def cl(x, a, b): return a if x < a else (b if x > b else x)
@njit(**FM)
def ss(a, b, x):
    t = cl((x - a) / (b - a), 0.0, 1.0); return t * t * (3 - 2 * t)
@njit(**FM)
def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25
@njit(**FM)
def smax(a, b, k): return -smin(-a, -b, k)
@njit(**FM)
def sph(x, y, z, cx, cy, cz, r): return L3(x - cx, y - cy, z - cz) - r
@njit(**FM)
def ell(x, y, z, cx, cy, cz, rx, ry, rz):
    x -= cx; y -= cy; z -= cz
    k0 = L3(x / rx, y / ry, z / rz); k1 = L3(x / rx / rx, y / ry / ry, z / rz / rz)
    return k0 * (k0 - 1.0) / max(k1, 1e-9) if k0 > 1e-6 else -min(rx, min(ry, rz))
@njit(**FM)
def cap(x, y, z, ax, ay, az, bx, by, bz, ra, rb):
    """capsule with a radius that changes along its length"""
    px = x - ax; py = y - ay; pz = z - az; dx = bx - ax; dy = by - ay; dz = bz - az
    t = cl((px * dx + py * dy + pz * dz) / (dx * dx + dy * dy + dz * dz), 0.0, 1.0)
    return L3(px - dx * t, py - dy * t, pz - dz * t) - (ra + (rb - ra) * t)
@njit(**FM)
def box(x, y, z, cx, cy, cz, hx, hy, hz, r):
    qx = abs(x - cx) - hx + r; qy = abs(y - cy) - hy + r; qz = abs(z - cz) - hz + r
    return L3(max(qx, 0.0), max(qy, 0.0), max(qz, 0.0)) + min(max(qx, max(qy, qz)), 0.0) - r
@njit(**FM)
def cylz(x, y, z, cx, cy, z0, z1, r, e):
    """cylinder along z with edge rounding e"""
    a = math.hypot(x - cx, y - cy) - r + e; b = abs(z - (z0 + z1) * 0.5) - (z1 - z0) * 0.5 + e
    return math.hypot(max(a, 0.0), max(b, 0.0)) + min(max(a, b), 0.0) - e
@njit(**FM)
def cylx(x, y, z, cy, cz, x0, x1, r, e): return cylz(z, y, x, cz, cy, x0, x1, r, e)
@njit(**FM)
def cyly(x, y, z, cx, cz, y0, y1, r, e): return cylz(x, z, y, cx, cz, y0, y1, r, e)
@njit(**FM)
def tor(x, y, z, cx, cy, cz, R, r):
    """ring lying in the xz plane"""
    a = math.hypot(x - cx, z - cz) - R; return math.hypot(a, y - cy) - r
@njit(**FM)
def rot(a, b, t):
    c = math.cos(t); s = math.sin(t); return a * c - b * s, a * s + b * c
@njit(**FM)
def h3(i, j, k):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 * 3 + 1013904223) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0
@njit(**FM)
def noise(x, y, z):
    i = math.floor(x); j = math.floor(y); k = math.floor(z); u = x - i; v = y - j; w = z - k
    i = int(i); j = int(j); k = int(k)
    u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w)
    a = h3(i, j, k) * (1 - u) + h3(i + 1, j, k) * u; b = h3(i, j + 1, k) * (1 - u) + h3(i + 1, j + 1, k) * u
    c = h3(i, j, k + 1) * (1 - u) + h3(i + 1, j, k + 1) * u; d = h3(i, j + 1, k + 1) * (1 - u) + h3(i + 1, j + 1, k + 1) * u
    return ((a * (1 - v) + b * v) * (1 - w) + (c * (1 - v) + d * v) * w) * 2 - 1
@njit(**FM)
def fbm(x, y, z): return noise(x, y, z) * 0.55 + noise(x * 2.1 + 5, y * 2.1, z * 2.1) * 0.28 + noise(x * 4.3, y * 4.3 + 9, z * 4.3) * 0.17
@njit(**FM)
def ridge(x, y, z):
    a = 1 - abs(noise(x, y, z)) * 2.0; b = 1 - abs(noise(x * 2.0 + 3, y * 2.0, z * 2.0 + 7)) * 2.0
    return a * abs(a) * 0.7 + b * 0.3

# ------------------------------------------------------------------ drivers
@njit(parallel=True, fastmath=True)
def ev(f, P, prm, D, M):
    for i in prange(P.shape[0]): D[i], M[i] = f(P[i, 0], P[i, 1], P[i, 2], prm)
@njit(parallel=True, fastmath=True)
def grad(f, P, prm, e, N):
    for i in prange(P.shape[0]):
        x, y, z = P[i, 0], P[i, 1], P[i, 2]
        a = f(x + e, y - e, z - e, prm)[0]; b = f(x - e, y - e, z + e, prm)[0]; c = f(x - e, y + e, z - e, prm)[0]; d = f(x + e, y + e, z + e, prm)[0]
        gx = a - b - c + d; gy = -a - b + c + d; gz = -a + b - c + d
        l = max(L3(gx, gy, gz), 1e-12); N[i, 0] = gx / l; N[i, 1] = gy / l; N[i, 2] = gz / l
@njit(parallel=True, fastmath=True)
def ao(f, P, N, prm, R, O):
    for i in prange(P.shape[0]):
        x, y, z = P[i]; nx, ny, nz = N[i]; s = 0.0; wt = 0.0
        for k in range(9):
            if k == 0: dx, dy, dz = nx, ny, nz
            else:
                a = k * 2.399963; u = 1 - (k + 0.5) / 9.0 * 1.2; r = math.sqrt(max(0.0, 1 - u * u))
                dx = r * math.cos(a) + nx * 1.05; dy = u + ny * 1.05; dz = r * math.sin(a) + nz * 1.05; l = L3(dx, dy, dz) + 1e-9; dx /= l; dy /= l; dz /= l
            c = max(0.05, dx * nx + dy * ny + dz * nz); oc = 1.0
            for q in (0.12, 0.35, 0.7, 1.2):
                t = R * q; d = f(x + dx * t + nx * R * 0.03, y + dy * t + ny * R * 0.03, z + dz * t + nz * R * 0.03, prm)[0]; oc = min(oc, cl(d / t * 1.5 + 0.08, 0.0, 1.0))
            s += oc * c; wt += c
        O[i] = s / wt
def normals(f, P, prm, e):
    N = np.zeros_like(P); grad(f, P, prm, e, N); return N
def mats(f, P, prm):
    D = np.zeros(len(P)); M = np.zeros(len(P)); ev(f, P, prm, D, M); return D, M
def project(f, P, prm, e, it=3):
    for _ in range(it):
        D, _m = mats(f, P, prm); P = P - normals(f, P, prm, e) * np.clip(D, -e * 6, e * 6)[:, None]
    return P

def sculpt(f, prm, lo, hi, vox, tris, warp=None):
    """narrow-band marching cubes, then quadric decimation in an importance-warped space"""
    lo = np.array(lo, float) - vox * np.array([.137, .281, .419]); hi = np.array(hi, float); B = 8     # off-grid so flat faces never land exactly on samples
    nb = np.ceil((hi - lo) / vox / B).astype(int); n = nb * B + 1
    g = np.stack(np.meshgrid(*[np.arange(k) for k in nb], indexing="ij"), -1).reshape(-1, 3)
    C = lo + (g + 0.5) * B * vox; D, _ = mats(f, C, prm)
    vol = np.ones(n, np.float32)
    big = np.kron(np.sign(D).reshape(nb), np.ones((B, B, B), np.float32)).astype(np.float32); vol[:-1, :-1, :-1] = big * vox * 4; del big
    keep = g[np.abs(D) < B * vox * 1.75]
    o = np.stack(np.meshgrid(*[np.arange(B + 1)] * 3, indexing="ij"), -1).reshape(-1, 3)
    for s in range(0, len(keep), 3000):
        I = (keep[s:s + 3000, None, :] * B + o[None]).reshape(-1, 3); D, _ = mats(f, lo + I * vox, prm); vol[I[:, 0], I[:, 1], I[:, 2]] = D
    V, F, _, _ = marching_cubes(vol, 0.0); V = lo + V * vox; F = F[:, ::-1]
    del vol
    # drop dust
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    k, lab = connected_components(coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (len(V),) * 2), False)
    cnt = np.bincount(lab); ok = cnt[lab] > max(60, cnt.max() * 0.002); F = F[ok[F].all(1)]
    W = warp(V) if warp else V
    if len(F) > tris:
        import pymeshlab
        ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(W, F))
        ms.meshing_remove_duplicate_vertices(); ms.meshing_remove_duplicate_faces(); ms.meshing_repair_non_manifold_edges()
        ms.meshing_decimation_quadric_edge_collapse(targetfacenum=int(tris), qualitythr=0.45, preservenormal=True, preservetopology=True, optimalplacement=True, planarquadric=True, autoclean=True)
        W2 = ms.current_mesh().vertex_matrix(); F2 = ms.current_mesh().face_matrix()
        if warp: V2 = V[cKDTree(W).query(W2)[1]]
        else: V2 = W2.astype(float)
    else: V2, F2 = V, F
    V2 = project(f, V2, prm, vox * 0.5, 3)
    a, b, c = V2[F2[:, 0]], V2[F2[:, 1]], V2[F2[:, 2]]; ar = np.linalg.norm(np.cross(b - a, c - a), axis=1); F2 = F2[ar > 1e-10]
    u, inv = np.unique(F2, return_inverse=True); V2 = V2[u]; F2 = inv.reshape(-1, 3)
    V2 = unfold(f, V2, F2, prm, vox); N = normals(f, V2, prm, vox * 0.8)
    a, b, c = V2[F2[:, 0]], V2[F2[:, 1]], V2[F2[:, 2]]
    if (np.einsum("ij,ij->i", np.cross(b - a, c - a), N[F2[:, 0]]) > 0).mean() > 0.5: F2 = F2[:, ::-1]   # Godot wants clockwise fronts
    return V2, F2, N

def unfold(f, V, F, prm, vox):
    """relaxes the few vertices whose triangles ended up folded against the true surface"""
    from scipy.sparse import coo_matrix
    n = len(V); A = coo_matrix((np.ones(len(F) * 6), (F[:, [0, 1, 1, 2, 2, 0]].ravel(), F[:, [1, 0, 2, 1, 0, 2]].ravel())), (n, n)).tocsr(); A.data[:] = 1; deg = np.maximum(np.asarray(A.sum(1)).ravel(), 1)
    sg = 0
    for it in range(14):
        N = normals(f, V, prm, vox * 0.8); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; g = np.cross(b - a, c - a); g /= np.linalg.norm(g, axis=1)[:, None] + 1e-12; dv = np.einsum('ij,ikj->ik', g, N[F]); d = dv.mean(1)
        if it == 0: sg = 1 if (d > 0).mean() > .5 else -1
        coh = np.linalg.norm(N[F].mean(1), axis=1); bad = ((dv * sg).max(1) < -0.05) | ((d * sg < 0.15) & (coh > 0.55))   # knife edges have opposing normals: leave those alone
        if not bad.any(): break
        m = np.zeros(n, bool); m[F[bad].ravel()] = True; V = V.copy(); V[m] = (A @ V / deg[:, None])[m] * .7 + V[m] * .3; V[m] = project(f, V[m], prm, vox * 0.5, 2)
    return V

def uvsphere(c, r, seg=20, rings=14, y0=-1.0, y1=1.0, axis=2):
    """sphere patch whose pole points along -z (axis=2) or +y (axis=1); returns V,F,N"""
    V = []; F = []
    for i in range(rings + 1):
        t = math.asin(y0) + (math.asin(y1) - math.asin(y0)) * i / rings
        for k in range(seg + 1):
            a = 2 * math.pi * k / seg; d = (math.cos(t) * math.cos(a), math.sin(t), math.cos(t) * math.sin(a))
            if axis == 2: d = (d[0], d[2], d[1])
            V.append(d)
    for i in range(rings):
        for k in range(seg):
            p = i * (seg + 1) + k; F += [(p, p + 1, p + seg + 1), (p + 1, p + seg + 2, p + seg + 1)]
    N = np.array(V, float); V = N * np.array(r) + np.array(c); N = N / np.array(r); N /= np.linalg.norm(N, axis=1)[:, None]; F = np.array(F)
    a, b, c_ = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; cr = np.cross(b - a, c_ - a); F = F[np.linalg.norm(cr, axis=1) > 1e-12]
    a, b, c_ = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    if (np.einsum("ij,ij->i", np.cross(b - a, c_ - a), N[F[:, 0]]) > 0).mean() > 0.5: F = F[:, ::-1]
    return V, F, N

def join(parts):
    """parts: [(V,F,N,mat or None)] -> merged V,F,N,forced material per vertex (-1 = ask the SDF)"""
    V = []; F = []; N = []; M = []; o = 0
    for v, f, n, m in parts: V.append(v); F.append(f + o); N.append(n); M.append(np.full(len(v), -1.0 if m is None else m)); o += len(v)
    return np.concatenate(V), np.concatenate(F), np.concatenate(N), np.concatenate(M)

@njit(fastmath=True)
def raster(uv, F, S, tid, bc):
    for t in range(F.shape[0]):
        a, b, c = F[t]; x0, y0 = uv[a] * S; x1, y1 = uv[b] * S; x2, y2 = uv[c] * S
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-9: continue
        for py in range(max(0, int(min(y0, y1, y2)) - 1), min(S, int(max(y0, y1, y2)) + 2)):
            for px in range(max(0, int(min(x0, x1, x2)) - 1), min(S, int(max(x0, x1, x2)) + 2)):
                fx = px + 0.5; fy = py + 0.5
                u = ((y1 - y2) * (fx - x2) + (x2 - x1) * (fy - y2)) / den; v = ((y2 - y0) * (fx - x2) + (x0 - x2) * (fy - y2)) / den; w = 1 - u - v
                e = min(u, min(v, w))
                if e > -0.02 or (tid[py, px] < 0 and e > -0.6): tid[py, px] = t; bc[py, px, 0] = u; bc[py, px, 1] = v; bc[py, px, 2] = w

@njit(parallel=True, fastmath=True)
def do_paint(paint, height, P, N, M, prm, e, C, X, H):
    for i in prange(P.shape[0]):
        x, y, z = P[i]; nx, ny, nz = N[i]; m = M[i]
        r, g, b, ro, t0, t1, t2, t3 = paint(x, y, z, nx, ny, nz, m, prm)
        if t0 + t1 + t2 + t3 < 0.01: r = max(r, 0.0) ** 0.4545; g = max(g, 0.0) ** 0.4545; b = max(b, 0.0) ** 0.4545    # fixed colours are written in linear light
        C[i, 0] = r; C[i, 1] = g; C[i, 2] = b; C[i, 3] = ro; X[i, 0] = t0; X[i, 1] = t1; X[i, 2] = t2; X[i, 3] = t3
        hx = (height(x + e, y, z, m, prm) - height(x - e, y, z, m, prm)) / (2 * e); hy = (height(x, y + e, z, m, prm) - height(x, y - e, z, m, prm)) / (2 * e); hz = (height(x, y, z + e, m, prm) - height(x, y, z - e, m, prm)) / (2 * e)
        d = hx * nx + hy * ny + hz * nz; H[i, 0] = hx - d * nx; H[i, 1] = hy - d * ny; H[i, 2] = hz - d * nz

def finish(name, f, prm, V, F, N, FM_, paint, height, tex, vox, ao_r, bones=None, masks=True, hd=None):
    """UV unwrap, bake maps and write the raw file that tools/forge_import.gd turns into Godot resources"""
    t0 = time.time()
    at = xatlas.Atlas(); at.add_mesh(V.astype(np.float32), F.astype(np.uint32), N.astype(np.float32))
    co = xatlas.ChartOptions(); co.max_iterations = 1; po = xatlas.PackOptions(); po.padding = max(2, tex // 340); po.resolution = tex; po.bilinear = True; po.bruteForce = False
    at.generate(chart_options=co, pack_options=po); vm, Fi, uv = at[0]
    if at.atlas_count > 1: raise SystemExit("atlas overflow " + name)
    V = V[vm]; N = N[vm]; FMv = FM_[vm]; F = Fi.astype(np.int64)
    S = tex; tid = np.full((S, S), -1, np.int32); bc = np.zeros((S, S, 3)); raster(uv.astype(float), F, S, tid, bc)
    ok = tid >= 0; T = F[tid[ok]]; b = bc[ok]; P = (V[T] * b[..., None]).sum(1); Nv = (N[T] * b[..., None]).sum(1); Nv /= np.linalg.norm(Nv, axis=1)[:, None] + 1e-12
    fm = FMv[T[:, 0]]; sd = fm < 0
    M = fm.copy(); Nh = Nv.copy(); A = np.ones(len(P))
    if sd.any():
        Q = project(f, P[sd], prm, vox * 0.4, 2); far = np.linalg.norm(Q - P[sd], axis=1) > vox * 6; Q[far] = P[sd][far]
        nh = normals(f, Q, prm, hd or vox * 0.35); bad = (nh * Nv[sd]).sum(1) < 0.15; nh[bad] = Nv[sd][bad]
        P[sd] = Q; Nh[sd] = nh; M[sd] = mats(f, Q, prm)[1]
    a = np.zeros(len(P)); ao(f, P + Nh * vox * 0.5, Nh, prm, ao_r, a); a = np.where(M == 1.0, 0.38 + 0.62 * a, 0.18 + 0.82 * a); A = np.where(sd, a, np.clip(a * 0.5 + 0.55, 0, 1))
    C = np.zeros((len(P), 4)); X = np.zeros((len(P), 4)); H = np.zeros((len(P), 3)); do_paint(paint, height, P, Nh, M, prm, vox * 0.5, C, X, H)
    nn = Nh - H; nn /= np.linalg.norm(nn, axis=1)[:, None] + 1e-12; d = np.clip((nn - Nv) * 0.5 + 0.5, 0, 1)
    def img(ch, fill):
        I = np.zeros((S, S, ch.shape[1])); I[ok] = ch
        from scipy.ndimage import distance_transform_edt
        ix = distance_transform_edt(~ok, return_distances=False, return_indices=True); return I[ix[0], ix[1]]
    alb = img(np.c_[np.clip(C[:, :3], 0, 1), np.clip(A, 0, 1)], 0); nrm = img(np.c_[d, np.clip(C[:, 3], 0, 1)], 0)
    out = os.path.join(os.path.dirname(__file__), "../../assets/models"); os.makedirs(out, exist_ok=True)
    Image.fromarray((alb * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{out}/{name}_a.png"); Image.fromarray((nrm * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{out}/{name}_n.png")
    if masks: Image.fromarray((np.clip(img(X, 0), 0, 1).reshape(S // 2, 2, S // 2, 2, 4).mean((1, 3)) * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{out}/{name}_m.png")
    W = np.zeros((len(V), 4), np.float32)
    if bones is not None: W = weights(V, FMv, bones)
    os.makedirs(RAW, exist_ok=True)
    with open(f"{RAW}/{name}.raw", "wb") as fo:
        fo.write(struct.pack("<iii", len(V), len(F), 1 if bones is not None else 0)); fo.write(V.astype("<f4").tobytes()); fo.write(N.astype("<f4").tobytes()); fo.write(uv.astype("<f4").tobytes()); fo.write(W.astype("<f4").tobytes()); fo.write(F.astype("<i4").tobytes())
    print(f"{name}: {len(F)} tris, {len(V)} verts, uv fill {ok.mean():.0%}, {time.time() - t0:.0f}s", flush=True)

def weights(V, FMv, bones):
    """bones: [(name, a, b, radius, forced material or None)] -> packed (i0 + 64*i1, i2, w1, w2)"""
    D = np.full((len(V), len(bones)), 9.0)
    for i, (nm, a, b, r, fm) in enumerate(bones):
        a = np.array(a); b = np.array(b); ab = b - a; t = np.clip(((V - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); d = np.linalg.norm(V - a - t[:, None] * ab, axis=1) - r
        if fm is None: D[:, i] = np.where(FMv < 0, d, 9.0)
        else: D[:, i] = np.where(FMv == fm[0], np.where(np.sign(V[:, 0]) == fm[1], -5.0, 9.0), 9.0)
    o = np.argsort(D, 1)[:, :3]; d = np.take_along_axis(D, o, 1); s = np.array([b[3] for b in bones])[o[:, 0]] * 0.34 + 0.0015
    w = np.exp(-(d - d[:, :1]) / s[:, None]); w[w < 0.04] = 0; w /= w.sum(1)[:, None]
    return np.c_[o[:, 0] + 64.0 * o[:, 1], o[:, 2], w[:, 1], w[:, 2]].astype(np.float32)
