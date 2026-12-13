"""Vestido menta y negro con fajín, lazo, paneles en punta y mangas abullonadas (ficha: planos/fichas/vestido_mangas_4.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_vestido_mangas_4.py
Escribe godot/packs/claude_vestido_mangas_4/: una sola pieza (ranura «ropa_torso», cubre «ropa_piernas») con mapa del
cuerpo; las formas del pecho, propias. Usa las herramientas de ../claude_vestido_mangas_2 y ../claude_vestido_mangas_3.
- Corpiño de la piel recortada con abertura en almendra (pechera debajo, ribete), sisas con ribete redondeado, cuello mao.
- Fajín sobre la envolvente; dos paneles en punta (delante y detrás) con ribete; lazo con nudo, aletas y colas.
- Mangas sueltas: goma, cresta, dos lengüetas, globo, puño ancho y dos volantes.
Zonas (COLOR_0): (0,0,0) menta, r mangas, g puños, b pechera, r+g ribetes, r+b fajín y lazo, g+b gasa.
D6b: «fisica», un anillo de cadenas bajo la cadera (como el vestido 2): solo lleva los paneles, por donde hay tela.
"""
import math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_vestido_mangas_3"))
import generar_vestido_mangas_3 as v3

v2, vm, bl, cs, sud, tr = v3.v2, v3.vm, v3.bl, v3.cs, v3.sud, v3.tr
P0, ZC, env, table, smooth, unit, phi_of, rays = v3.P0, v3.ZC, v3.env, v3.table, v3.smooth, v3.unit, v3.phi_of, v3.rays
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_vestido_mangas_4"
PID, NAME = "vestido_mangas_4", "Vestido menta y negro con lazo y mangas abullonadas"
ZONES = {"menta": (0, 0, 0, 1), "mangas": (1, 0, 0, 1), "punos": (0, 1, 0, 1), "pechera": (0, 0, 1, 1),
         "ribetes": (1, 1, 0, 1), "fajin": (1, 0, 1, 1), "gasa": (0, 1, 1, 1)}
THICK = 0.002
NECK = [(0, 1.378), (12, 1.379), (35, 1.388), (90, 1.405), (180, 1.410)]
v2.NECK, v2.C_EPS, v2.C_N, v2.C_M = NECK, 8.0, 60, 6
v2.C_TOP = [(0, 1.392), (8, 1.393), (12, 1.415), (35, 1.434), (90, 1.452), (180, 1.462)]
v2.C_R0 = [(0, 0.054), (12, 0.055), (35, 0.060), (90, 0.072), (180, 0.066)]
v2.C_R1 = [(0, 0.062), (12, 0.062), (35, 0.061), (90, 0.057), (180, 0.055)]
ARMHOLE = (0.015, 1.304, 0.060, 0.079)
ARM_X = [(1.225, 0.157), (1.255, 0.152), (1.285, 0.150), (1.330, 0.146), (1.360, 0.143), (1.385, 0.150)]
ARM_XMIN = [(1.225, 0.100), (1.260, 0.125), (1.300, 0.130), (1.385, 0.130)]
Y_LOW = 1.062
X_OPEN = [(1.060, 0.0100), (1.102, 0.0116), (1.116, 0.0158), (1.137, 0.0190), (1.158, 0.0210), (1.180, 0.0230),
          (1.190, 0.0230), (1.221, 0.0220), (1.242, 0.0210), (1.263, 0.0189), (1.284, 0.0168), (1.305, 0.0147),
          (1.326, 0.0105), (1.347, 0.0084), (1.360, 0.0078), (1.378, 0.0070)]
SASH = (1.058, 1.102)
PANEL = [(1.066, 0.113, 0.112), (1.058, 0.114, 0.113), (1.017, 0.120, 0.115), (0.992, 0.125, 0.122), (0.967, 0.129, 0.127),
         (0.942, 0.132, 0.132), (0.917, 0.135, 0.135), (0.891, 0.137, 0.136), (0.841, 0.139, 0.137), (0.790, 0.137, 0.135),
         (0.740, 0.135, 0.134), (0.690, 0.133, 0.131), (0.640, 0.131, 0.130), (0.592, 0.129, 0.128), (0.586, 0.1275, 0.1265),
         (0.564, 0.120, 0.117), (0.539, 0.099, 0.096), (0.514, 0.075, 0.072), (0.489, 0.048, 0.046), (0.463, 0.020, 0.018),
         (0.449, 0.0012, 0.0012)]
Z_F = [(0.449, 0.153), (0.50, 0.156), (0.60, 0.158), (0.85, 0.158), (0.90, 0.156), (0.95, 0.153), (1.00, 0.149), (1.06, 0.146)]
Z_B = [(0.449, -0.100), (0.50, -0.102), (0.60, -0.104), (0.85, -0.104), (0.90, -0.092), (0.95, -0.074), (1.00, -0.057),
       (1.06, -0.047)]
WING = [(0.0, 0.010, 1.386, 0.012), (0.15, 0.026, 1.382, 0.020), (0.35, 0.043, 1.363, 0.027), (0.60, 0.057, 1.342, 0.031),
        (1.0, 0.076, 1.308, 0.033)]
TAIL = [(1.372, 0.012, 0.012), (1.347, 0.019, 0.018), (1.326, 0.024, 0.021), (1.305, 0.028, 0.023), (1.284, 0.0315, 0.025),
        (1.263, 0.034, 0.025), (1.242, 0.035, 0.025), (1.221, 0.036, 0.025), (1.196, 0.036, 0.026)]
GLOBE = [(0.55, 0.055), (0.62, 0.064), (0.68, 0.069), (0.79, 0.077), (0.91, 0.084), (1.04, 0.091), (1.21, 0.100),
         (1.32, 0.107), (1.44, 0.112), (1.56, 0.116), (1.67, 0.119), (1.75, 0.117), (1.80, 0.114), (1.85, 0.110), (1.90, 0.102)]
T_GUM, T_CREST, T_CUFF, T_V1, T_V2 = (0.525, 0.550), 0.385, (1.90, 2.11), (2.10, 2.295), (2.22, 2.395)
TABS = [(25, 0.040, 0.004, 15), (75, 0.050, 0.011, 20)]         # ángulo (hacia atrás), largo, separación, corte


# ---------------- corpiño ----------------
def arm_field(p):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    zc, yc, rz, ry = ARMHOLE
    e = np.sqrt(((z - zc) / rz) ** 2 + ((y - yc) / ry) ** 2)
    f = np.minimum((1 - e) * rz, x - table(y, ARM_XMIN))
    return np.where(y > 1.21, np.maximum(f, x - table(y, ARM_X)), x - 0.165)


def bodice_keep(V):
    p = V[:, :3]
    x, y, phi = np.abs(p[:, 0]), p[:, 1], phi_of(p)
    open_ = np.where(phi < 90, x - table(y, X_OPEN) - 0.003, 1.0)
    arm = np.where((y < 1.21) & (np.maximum(V[:, 4], V[:, 5]) > 0.4), 1.0, arm_field(p))
    return np.minimum.reduce([y - Y_LOW, open_, -arm, table(phi, NECK) - y])


def bodice():
    V, F, loops = v3.skin_cut(bodice_keep, 1.03, 1.45)
    return v3.lay(V, F, loops, lambda p: np.full(len(p), 0.004 + THICK), 40), F, loops


def bib():
    def keep(V):
        p = V[:, :3]
        k = np.minimum.reduce([table(p[:, 1], X_OPEN) + 0.012 - np.abs(p[:, 0]), p[:, 1] - 1.080, 1.372 - p[:, 1]])
        return np.where(phi_of(p) < 80, k, -1.0)
    V, F, loops = v3.skin_cut(keep, 1.04, 1.42, (0.004,))
    return v3.lay(V, F, loops, lambda p: np.full(len(p), 0.0025), 60), F, loops


# ---------------- fajín y paneles ----------------
def sash():
    NA, NR = 88, 4
    a = -math.pi + 2 * math.pi * np.arange(NA) / NA
    ys = np.linspace(*SASH, NR)
    r = np.array([env(a, np.full(NA, y), gap=False) for y in ys]).max(0) + 0.0125
    for _ in range(4):
        r = np.maximum(r, 0.5 * r + 0.25 * (np.roll(r, 1) + np.roll(r, -1)))
    d = np.c_[np.sin(a), np.zeros(NA), np.cos(a)]
    O = np.vstack([np.c_[r * d[:, 0], np.full(NA, y), ZC + r * d[:, 2]] for y in ys])
    F = cs.faces(NR, NA, False, True)
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * (O[F].mean(1) - [0, 0, ZC]) * [1, 0, 1]).sum() < 0:
        F = F[:, ::-1]
    v, f, _ = tr.thick_sheet(O, F, 0.003)
    parts = [(v, f)]
    for y in (SASH[0] + 0.003, SASH[1] - 0.003):
        parts.append(v2.ribbon(np.c_[r * d[:, 0], np.full(NA, y), ZC + r * d[:, 2]], d, 0.0012, -0.0003, 0.0003, True))
    return parts


def panel(front):
    """Hoja del panel: por filas, el arco de la envolvente hasta su media anchura; bajo y = 0,80 cae recta."""
    H = 9
    s = 1.0 if front else -1.0
    zt = Z_F if front else Z_B
    rows = []
    for y, wf, wb in PANEL:
        W = wf if front else wb
        yy = max(y, 0.80)
        a = np.linspace(0, math.pi / 2, 400)
        aa = a if front else math.pi - a
        r = env(aa, np.full(400, yy)) + 0.004
        x, z = r * np.sin(aa), ZC + r * np.cos(aa)
        k = 1 - 0.4 * float(smooth(np.float64((0.80 - y) / 0.20)))
        z = z[0] + (z - z[0]) * k
        z = z + s * max(s * (table(y, zt) - z[0]), 0)
        m = int(x.argmax())
        x, z = x[:m + 1], z[:m + 1]
        W = min(W, x[-1] * 0.995)
        keep = x <= W
        x, z = np.r_[x[keep], W], np.r_[z[keep], np.interp(W, x, z)]
        l = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(z)))]
        g = np.linspace(0, l[-1], H)
        xs, zs = np.interp(g, l, x), np.interp(g, l, z)
        if front:
            zs = zs + 0.004 * np.sin(2 * math.pi * np.clip((0.589 - y) / 0.14, 0, 1))
        rows.append(np.c_[np.r_[-xs[:0:-1], xs], np.full(2 * H - 1, y), np.r_[zs[:0:-1], zs]])
    O = np.vstack(rows)
    M = 2 * H - 1
    i, j = np.meshgrid(np.arange(M - 1), np.arange(len(rows) - 1))
    q = (j * M + i).ravel()
    F = np.concatenate([np.stack([q, q + 1, q + M], -1), np.stack([q + 1, q + M + 1, q + M], -1)])
    if np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])[:, 2].sum() * s < 0:
        F = F[:, ::-1]
    O = v3.vq.keep_out(O, 0.008)
    return O, F


# ---------------- lazo ----------------
def flat_rings(c, side, n, w, t0, t1):
    """Cinta: en cada punto c, sección rectangular de ancho w (dirección side) y grosor de t0 a t1 (dirección n)."""
    hw = (w / 2)[:, None] * side
    G = np.stack([c - hw + n * t0, c + hw + n * t0, c + hw + n * t1, c - hw + n * t1], 1)
    k, m = G.shape[:2]
    v = G.reshape(-1, 3)
    f = cs.faces(k, m, False, True)
    mid = np.repeat(G.mean(1), m, 0)
    fn = lambda t: np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (fn(f) * (v[f].mean(1) - mid[f].mean(1))).sum() < 0:
        f = f[:, ::-1]
    caps = np.array([[0, 1, 2], [0, 2, 3]])
    for c0, out in ((0, G[0].mean(0) - G[1].mean(0)), ((k - 1) * m, G[-1].mean(0) - G[-2].mean(0))):
        t = caps + c0
        f = np.concatenate([f, t if (fn(t) @ out).sum() > 0 else t[:, ::-1]])
    return v, f


def bow(front):
    """Piezas del lazo: (malla, anclas)."""
    out = []
    # nudo
    p, n = front.flat([[0.016, 1.381], [-0.016, 1.381]], 1)
    c = p.mean(0) + [0, 0, 0.005]
    th, ph = np.linspace(0, 2 * math.pi, 16, endpoint=False), np.linspace(0, math.pi, 8)
    pw = lambda q: np.sign(q) * np.abs(q) ** 0.6
    G = np.stack([pw(np.sin(ph))[:, None] * pw(np.cos(th))[None] * 0.0105,
                  np.repeat(pw(np.cos(ph))[:, None] * 0.013, 16, 1),
                  pw(np.sin(ph))[:, None] * pw(np.sin(th))[None] * 0.007], -1)
    G[..., 2] += 0.0008 * np.cos(G[..., 0] / 0.0105 * 3 * math.pi) * (G[..., 2] > 0.003)
    v = G.reshape(-1, 3) + c
    f = cs.faces(8, 16, False, True)
    v, f = cs.orient_closed(v, f)
    out.append(((v, f), np.tile(c, (len(v), 1))))
    for s in (1, -1):
        u = np.linspace(0, 1, 12)
        uu, x, y, w = zip(*WING)
        X, Y, Wd = (PchipInterpolator(uu, q)(u) for q in (x, y, w))
        base, nn = front.flat(np.c_[s * X, Y], 1)
        base = v2.relax(base, 4, False)
        nn = unit(v2.relax(nn, 6, False))
        tg = unit(np.gradient(base, axis=0))
        side = unit(np.cross(nn, tg))
        low = base + nn * (0.0045 + 0.002 * u)[:, None]
        sep = (0.003 + 0.005 * u + 0.0015 * np.sin(math.pi * np.clip(u / 0.4, 0, 1)))[:, None]
        top = low + nn * sep
        tip = low[-1] + nn[-1] * sep[-1] / 2 + tg[-1] * 0.004
        path = np.vstack([low, tip[None], top[::-1]])
        k = np.r_[np.arange(12), 11, np.arange(12)[::-1]]
        t2 = unit(np.gradient(path, axis=0))
        nrm = unit(np.cross(t2, side[k]))
        out.append((flat_rings(path, side[k], nrm, Wd[k], -0.00075, 0.00075), np.repeat(base[k], 4, 0)))
        y, x, w = (np.array(q) for q in zip(*TAIL))
        yy = np.linspace(1.376, 1.196, 14)
        xx, ww = table(yy, list(zip(y[::-1], x[::-1]))), table(yy, list(zip(y[::-1], w[::-1])))
        base, nn = front.flat(np.c_[s * xx, yy], 1)
        base = v2.relax(base, 3, False)
        nn = unit(v2.relax(nn, 6, False))
        side = unit(np.cross(nn, unit(np.gradient(base, axis=0))))
        # la cinta es más ancha que el hueco: se apoya en lo más alto de lo que tiene debajo
        h = np.zeros(14)
        for q in (-0.5, -0.25, 0.25, 0.5):
            pq = base + side * (ww * q)[:, None]
            hq, _ = front.on(pq)
            h = np.maximum(h, ((hq - base) * nn).sum(1))
        h = v2.relax(h[:, None], 3, False)[:, 0]
        out.append((flat_rings(base + nn * (h + 0.0025)[:, None], side, nn, ww, 0.0, 0.0015), np.repeat(base, 4, 0)))
    return out


# ---------------- mangas ----------------
def sleeve(side, kd):
    tube, mesh, out = v2.tube, v2.tube_mesh, []
    # goma
    Nc = 84
    b = np.linspace(-math.pi, math.pi, Nc, endpoint=False)
    tg = np.array([T_GUM[0], (T_GUM[0] + T_GUM[1]) / 2, T_GUM[1]])
    sk = v2.skin_r(side, tg, b)
    Rg = np.maximum(0.055, sk.max(0) + 0.008) + 0.0015 * np.cos(28 * b)
    G = np.array([Rg - 0.0008, Rg + 0.0005, Rg - 0.0008])
    out.append((*mesh(side, tube(side, tg, b, G), tg, 2), "mangas"))
    # cresta
    u = np.linspace(0, 1, 5)
    t = T_GUM[0] + (T_CREST - T_GUM[0]) * u
    U = u[:, None]
    R = (Rg - 0.0008) * (1 - U) + 0.077 * U + 0.009 * U * np.cos(9 * b) + 0.0015 * np.clip(1 - 2 * U, 0, 1) * 0
    lim = v2.skin_r(side, t, b) + 0.006
    for _ in range(30):
        bad = kd.query(tube(side, t, b, R).reshape(-1, 3))[0].reshape(R.shape) < 0.006
        new = np.where(bad & (U > 0.2), np.maximum(R - 0.0015, lim), R)
        if np.allclose(new, R):
            break
        R = new
    R[1:] = np.maximum(R[1:], np.minimum(lim[1:], 0.085))
    ax = vm.lax_at(side, t)[1]
    lift = -ax[:, None] * (0.006 * U * np.cos(9 * b + 0.8))[..., None] * 0.5
    close = np.minimum(v2.skin_r(side, np.array([0.60]), b)[0] + 0.001, Rg - 0.008)
    G = np.concatenate([tube(side, t, b, R) + lift, (tube(side, t, b, R - 0.0012) + lift)[::-1],
                        tube(side, np.array([0.60]), b, close[None])])
    out.append((*mesh(side, G, np.r_[t, t[::-1], 0.60], 2), "mangas"))
    # globo
    Ng = 50
    a = np.linspace(-math.pi, math.pi, Ng, endpoint=False)
    ts = np.r_[T_GUM[1], 0.575, np.linspace(0.62, T_CUFF[0], 18)]
    e2z = np.sign(vm.lax_at(side, np.array([0.55]))[3][0, 2])                # +1: e2 mira hacia delante
    k1 = np.clip((1.21 - ts) / 0.5, 0, 1) * np.clip((ts - 0.55) / 0.04, 0, 1)
    k2 = np.clip((ts - 1.60) / 0.2, 0, 1)
    R = PchipInterpolator(*zip(*GLOBE))(ts)[:, None] + 0.004 * k1[:, None] * np.cos(12 * a) + 0.005 * k2[:, None] * np.cos(10 * a)
    for c0 in (60, -60):
        da = (a - math.radians(c0) + math.pi) % (2 * math.pi) - math.pi
        R = R - 0.010 * k2[:, None] * np.exp(-(da / 0.22) ** 2) * np.clip((1.90 - ts) / 0.06, 0, 1)[:, None]
    lg = v2.skin_r(side, ts, a) + 0.008
    R = np.maximum(R, np.minimum(lg, R + 0.02))
    R = v2.clear_body(side, ts, a, R, kd, np.minimum(lg, R))
    R[0] = np.interp(a, b, Rg, period=2 * math.pi) - 0.0002
    R[1] = np.maximum(R[1], R[0] + 0.001)
    out.append((*mesh(side, tube(side, ts, a, R), ts, 2), "mangas"))
    # lengüetas
    for ang, L, sep, cut in TABS:
        uu, vv = np.meshgrid(np.linspace(0, 1, 7), np.linspace(-1, 1, 4), indexing="ij")
        w = (0.010 + 0.015 * uu) / 2 * vv
        tt = 0.548 + (L * uu + uu * w * math.tan(math.radians(cut))) / bl.L_ARM
        a0 = math.radians(ang) * (-e2z)
        rr = np.array([[np.interp(tk, ts, [np.interp(a0, a, R[j], period=2 * math.pi) for j in range(len(ts))]) for tk in row]
                       for row in tt])
        aa = a0 + w / rr
        rr = np.array([[max(np.interp(tk, ts, [np.interp(ak, a, R[j], period=2 * math.pi) for j in range(len(ts))]), 0)
                        for tk, ak in zip(rt, ra)] for rt, ra in zip(tt, aa)])
        rr = np.maximum(rr, rr.max(1, keepdims=True) - 0.001) + 0.0022 + sep * uu + 0.003 * (1 - vv ** 2) * uu
        c, _, e1, e2 = vm.lax_at(side, tt.ravel())
        d = np.cos(aa.ravel())[:, None] * e1 + np.sin(aa.ravel())[:, None] * e2
        O = c + d * rr.ravel()[:, None]
        i, j = np.meshgrid(np.arange(3), np.arange(6))
        q = (j * 4 + i).ravel()
        F = np.concatenate([np.stack([q, q + 1, q + 4], -1), np.stack([q + 1, q + 5, q + 4], -1)])
        if (np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]]) * d[F[:, 0]]).sum() < 0:
            F = F[:, ::-1]
        v, f, _ = tr.thick_sheet(O, F, 0.0015)
        out.append(((v, f), np.full(len(v), 0.55), "mangas"))
    # puño
    e = 0.0005
    tc = np.r_[T_CUFF[0] - e, T_CUFF[0], np.linspace(T_CUFF[0] + 0.007, T_CUFF[1] - 0.007, 3), T_CUFF[1], T_CUFF[1] + e]
    Rc = np.tile(np.linspace(0.103, 0.105, 7)[:, None] + 0.0015, (1, Ng))
    Rc = np.maximum(Rc, np.maximum(R[-1] + 0.0015, v2.skin_r(side, tc, a) + 0.0095))
    Rc[0], Rc[-1] = R[-1] + 0.0002, Rc[-1] - 0.0035
    out.append((*mesh(side, tube(side, tc, a, Rc), tc, 2), "punos"))
    for tk in (T_CUFF[0] + 0.017, T_CUFF[1] - 0.017):
        rk = np.array([np.interp(tk, tc, Rc[:, j]) for j in range(Ng)])
        p = tube(side, np.array([tk]), a, rk[None])[0]
        n = unit(p - vm.lax_at(side, np.array([tk]))[0])
        v, f = bl.closed_tube(p, n, [(-0.0003, -0.0006), (0.0003, 0.0), (-0.0003, 0.0006)])
        out.append(((v, f), np.full(len(v), tk), "punos"))
    # volantes
    Nv = 96
    c = np.linspace(-math.pi, math.pi, Nv, endpoint=False)
    t2 = np.linspace(*T_V2, 3)
    w = np.linspace(0, 1, 3)[:, None]
    R2 = 0.108 + 0.013 * w + 0.006 * w * np.tanh(1.3 * np.cos(16 * c + math.pi)) / math.tanh(1.3)
    R2 = np.maximum(R2, np.minimum(v2.skin_r(side, t2, c), 0.13) + 0.0092)
    t1 = np.linspace(*T_V1, 5)
    u = np.linspace(0, 1, 5)[:, None]
    R1 = 0.102 + 0.024 * u + 0.006 * u * np.cos(16 * c) + 0.0015 * np.clip(1 - 2 * u, 0, 1) * np.cos(32 * c)
    over = np.array([[np.interp(tk, t2, R2[:, k], left=0) for k in range(Nv)] for tk in t1])
    R1 = np.maximum(R1, np.where(over > 0, over + 0.003, 0))
    t1 = t1.copy()
    t1[0] = T_CUFF[1] + e
    R1[0] = np.interp(c, a, Rc[-1], period=2 * math.pi) + 0.0004
    wrist = v2.skin_r(side, np.array([1.98]), c) + 0.004
    ti = np.r_[t1[-1], t1[-2], t1[1], 1.98]
    Ri = np.vstack([R1[-1:] - 0.0012, R1[-2:-1] - 0.0018, R1[1:2] - 0.0018, np.minimum(wrist, R1[:1] - 0.004)])
    out.append((*mesh(side, np.concatenate([tube(side, t1, c, R1), tube(side, ti, c, Ri)]), np.r_[t1, ti], 2), "mangas"))
    te = T_V2[1] + 0.003
    G = np.concatenate([tube(side, t2, c, R2), tube(side, np.array([te - 0.0015, te]), c, np.array([R2[-1] + 0.0008, R2[-1]])),
                        tube(side, t2, c, R2 - 0.0020)[::-1]])
    out.append((*mesh(side, G, np.r_[t2, te, te, t2[::-1]], 2), "gasa"))
    print("MEDIDA manga %s: globo a la piel mín %.1f mm; al vestido mín %.1f mm; cresta al vestido mín %.1f mm" % (
        side, 1000 * (R - lg + 0.008).min(), 1000 * kd.query(out[2][0][0])[0].min(), 1000 * kd.query(out[1][0][0])[0].min()))
    return out


# ---------------- montaje ----------------
def build():
    body, arms = [], []

    def add(mesh, zone, anchor=None):
        v = np.asarray(mesh[0], float)
        body.append((v, np.asarray(mesh[1]), zone, v if anchor is None else anchor))

    O, F, loops = bodice()
    print("MEDIDA corpiño: %d bordes" % len(loops))
    sh = v2.Sheet(O, F)
    ne = v2.near_edge(O, F, 0.015) & (O[:, 1] > 1.10) | v2.near_edge(O, F, 0.028) & (np.abs(O[:, 0]) > 0.11) & (O[:, 1] > 1.2)
    v, f, _ = v2.edge_sheet(O, F, ne)
    add((v, f), "menta")
    bO, bF, _ = bib()
    add((bO, bF), "pechera")
    cO, cF = v2.collar_sheet()
    v, f, _ = tr.thick_sheet(cO, cF, THICK)
    print("MEDIDA cuello: a la cabeza mín %.1f mm" % (1000 * v2.HEAD_KD.query(v)[0].min()))
    add((v, f), "ribetes")
    # tapeta trasera
    y = np.linspace(1.414, 1.448, 7)
    cs_ = v2.Sheet(cO, cF)
    q, n = cs_.flat(np.c_[np.zeros(7), y], -1)
    prof = [(-0.001, -0.007), (0.003, -0.007), (0.004, -0.0055), (0.004, 0.0055), (0.003, 0.007), (-0.001, 0.007)]
    add(tr.sweep(q, n, prof), "ribetes")
    q, n = cs_.flat(np.c_[np.full(7, -0.0085), y], -1)
    add(tr.sweep(q, n, tr.rect(-0.0005, 0.0004, 0.0006)), "ribetes")
    # ribete de la abertura
    for s in (1, -1):
        y = np.linspace(1.3755, 1.075, 46)
        x = table(y, X_OPEN) + 0.007
        x = v2.relax(x[:, None], 6, False)[:, 0]
        q, n = sh.flat(np.c_[s * x, y], 1)
        n = unit(v2.relax(n, 6, False))
        add(tr.sweep(v2.relax(q, 4, False) + n * 0.0004, n, tr.rect(-0.0050, 0.0015, 0.007)), "ribetes")
    # ribetes de sisa
    rnd = [(-0.0035, -0.0055), (0.001, -0.0055), (0.0024, -0.003), (0.003, 0), (0.0024, 0.003), (0.001, 0.0055), (-0.0035, 0.0055)]
    for s in (1, -1):
        lp = max((l for l in loops if abs(O[l, 0].mean()) > 0.08 and np.sign(O[l, 0].mean()) == s), key=len)
        p = v3.smooth_path(O[lp], 0.0075)
        n = sh.near(p)[1]
        t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
        sd = unit(np.cross(n, t))
        miss = [np.linalg.norm(sh.near(p + sd * k * 0.012)[0] - (p + sd * k * 0.012), axis=1).sum() for k in (1, -1)]
        sd = sd if miss[0] < miss[1] else -sd
        q, m = sh.on(p + sd * 0.0045)
        for _ in range(3):
            m = unit(0.5 * m + 0.25 * (np.roll(m, 1, 0) + np.roll(m, -1, 0)))
        add(bl.closed_tube(q, m, rnd), "ribetes")
    # costuras
    thin = tr.rect(-0.0004, 0.0004, 0.00075)
    strip = lambda sheet, xy, side: add(tr.sweep(*sheet.flat(xy, side), thin), "menta")
    for s in (1, -1):
        y = np.linspace(1.284, 1.095, 34)
        strip(sh, np.c_[s * np.interp(y, [1.102, 1.160, 1.215, 1.250, 1.270, 1.288], [0.094, 0.098, 0.107, 0.121, 0.130, 0.137]), y], 1)
        y = np.linspace(1.275, 1.095, 32)
        strip(sh, np.c_[s * np.interp(y, [1.102, 1.180, 1.230, 1.270], [0.082, 0.093, 0.102, 0.109]), y], -1)
        g = np.linspace(0, 1, 12)[:, None]
        q = np.array([s * 0.076, 1.45, 0.02]) * (1 - g) + np.array([s * 0.138, 1.45, 0.015]) * g
        hit = rays(sh.T, q, np.tile([0, -1.0, 0], (12, 1)))
        ok = np.isfinite(hit)
        q = q[ok] - np.outer(hit[ok], [0, 1.0, 0])
        add(tr.sweep(q, sh.near(q)[1], thin), "menta")
    strip(sh, np.c_[np.zeros(40), np.linspace(1.404, 1.095, 40)], -1)
    # fajín, paneles y lazo
    for k, m in enumerate(sash()):
        add(m, "fajin")
    for fr in (True, False):
        pO, pF = panel(fr)
        v, f, _ = tr.thick_sheet(pO, pF, THICK)
        add((v, f), "menta")
        ps = v2.Sheet(pO, pF)
        lp = max(sud.boundary_loops(pF), key=len)
        p = v3.smooth_path(pO[lp], 0.008, 4)
        n = np.tile([0, 0, 1.0 if fr else -1.0], (len(p), 1))
        n = unit(0.2 * n + ps.near(p)[1])
        add(v3.edge_ribbon(ps, p, n), "ribetes")
        if not fr:
            strip(ps, np.c_[np.zeros(44), np.linspace(1.056, 0.463, 44)], -1)
    fO = [(O, F), (bO, bF), (cO, cF)]
    k = np.cumsum([0] + [len(o) for o, _ in fO])
    front = v2.Sheet(np.vstack([o for o, _ in fO]), np.concatenate([g + k[i] for i, (_, g) in enumerate(fO)]))
    for m, anchor in bow(front):
        add(m, "fajin", anchor)
    kd = cKDTree(np.vstack([b[0] for b in body]))
    for side in sud.SIDES:
        for (tv, tf), t, zone in sleeve(side, kd):
            arms.append((tv, tf, zone, side, t, None))
    return body, arms


if __name__ == "__main__":
    v2.write(*build(), OUT, PID, "claude_vestido_mangas_4", "Vestido menta y negro (pruebas)", NAME, [0.64, 0.78, 0.75], ZONES, v2.RING)
