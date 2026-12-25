"""First-person arms: 9k triangles each, every finger on its own three bones.
Space: wrist at the origin, fingers toward -y, thumb toward -z, palm toward -x on the right hand."""
from people import *
import core
PR = np.array([0, .1, 1, .47, 0, 0, 0, .3, .5, 0, .2, 0, 1.0, 1.0])
@njit(fastmath=True)
def fp(x, y, z, p):
    t = 0.525 - y; w = -x * p[13]; a = arm(t, w, z, 0.0); d = a
    if t > 0.48: d = smin(a, hand(t, w, z), 0.014)
    m = 1.0; s = a - 0.0155 - 0.004 * ss(0.44, 0.30, t); s = smax(s, t - 0.470, 0.007); s = smin(s, tor(w, t, z, 0, 0.452, 0, 0.0290, 0.0135), 0.007); s = smax(s, -(max(a - 0.0035, 0.462 - t)), 0.003)
    if abs(s) < 0.03: s -= 0.0060 * ss(0.29, 0.42, t) * ss(0.452, 0.435, t) * ridge(t * 30 + noise(w * 20, z * 20, 2.0), w * 7, z * 7 + 2) + 0.0034 * ridge(t * 6, w * 16, z * 16) * ss(0.45, 0.42, t)
    if t > 0.434: s -= 0.0007 * math.cos(math.atan2(z, w) * 46)
    if s < d: d = s; m = 2.0
    return d, m
@njit(fastmath=True)
def fpaint(x, y, z, nx, ny, nz, m, p):
    t = 0.525 - y; w = -x * p[13]; return paint(SX + t * SA - w * CA, SY - t * CA - w * SA, SZ + z, 0.0, 0.0, -1.0, m, p)
@njit(fastmath=True)
def fheight(x, y, z, m, p):
    t = 0.525 - y; w = -x * p[13]; return height(SX + t * SA - w * CA, SY - t * CA - w * SA, SZ + z, m, p)
FB = ["fore", "hand"] + [f"{f}{k}" for f in ("i", "m", "r", "p") for k in (1, 2, 3)] + ["t1", "t2", "t3"]
def fp_weights(V, FMv, side):
    q = lambda t, w, z: np.array((-w * side, .525 - t, z)); B = [(0, q(.20, 0, 0), q(.500, 0, 0), .030), (1, q(.548, 0, 0), q(.600, 0, 0), .028)]
    for i in range(4):
        a, b, z = FT[i], 0.0, FZ[i]
        for k in range(3): a2 = a + math.cos(CURL[i, k]) * FLN[i, k]; b2 = b + math.sin(CURL[i, k]) * FLN[i, k]; z2 = z + FZ[i] * .1 * FLN[i, k] * 8; B.append((2 + i * 3 + k, q(a + (.007 if k == 0 else .003), b, z), q(a2, b2, z2), FR[i, k] * .95)); a, b, z = a2, b2, z2
    B += [(14, q(.552, .010, -.028), q(.580, .0165, -.046), .013), (15, q(.586, .018, -.049), q(.607, .0235, -.0600), .0110), (16, q(.612, .0247, -.0615), q(.631, .030, -.0685), .0092)]
    D = np.stack([np.linalg.norm(V - a - np.clip(((V - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)[:, None] * (b - a), axis=1) - r for _i, a, b, r in B], 1); R = np.array([b[3] for b in B])
    o = np.argsort(D, 1)[:, :3]; d = np.take_along_axis(D, o, 1); w = np.exp(-(d - d[:, :1]) / (R[o[:, 0]] * .24 + .0008)[:, None]); w[w < .04] = 0; w /= w.sum(1)[:, None]
    return np.c_[o[:, 0] + 64.0 * o[:, 1], o[:, 2], w[:, 1], w[:, 2]].astype(np.float32)
def wp(V):
    g = np.clip((.0 - V[:, 1]) / .04, 0, 1); return V * (1 + 1.1 * g[:, None]) + np.array([0, -.3, 0]) * g[:, None]
if __name__ == "__main__":
    for n, s in (("fp_r", 1.0), ("fp_l", -1.0)):
        p = PR.copy(); p[13] = s; V, F, N = sculpt(fp, p, (-.09, -.215, -.10), (.09, .27, .09), .00115, 9000, wp); core.weights = lambda V, M, B: fp_weights(V, M, s); finish(n, fp, p, V, F, N, np.full(len(V), -1.0), fpaint, fheight, 1024, .00115, .022, True)
    # joint positions the game needs
    for i in range(4):
        a, b, z = FT[i], 0.0, FZ[i]; pts = []
        for k in range(3): pts.append((round(-b, 5), round(.525 - a, 5), round(z, 5))); a += math.cos(CURL[i, k]) * FLN[i, k]; b += math.sin(CURL[i, k]) * FLN[i, k]; z += FZ[i] * .1 * FLN[i, k] * 8
        print("finger", i, pts)
