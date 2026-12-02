"""Conjunto gris y rojo: chaleco corto de cuello alto, short y mangas abullonadas (ficha: planos/fichas/vestido_mangas_3.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_vestido_mangas_3.py
Escribe godot/packs/claude_vestido_mangas_3/: una sola pieza (ranura «ropa_torso», cubre «ropa_piernas») con mapa del
cuerpo; las formas del pecho, propias. Usa las herramientas de ../claude_vestido_mangas_2.
- Chaleco de la piel recortada (abierto delante, bajos redondos, sisa en gota, espalda corta) sobre una banda bajo el
  pecho que cierra los costados; cuello alto abierto con puente.
- Short de la piel recortada con abertura en cada cadera y cinturilla sobre la envolvente.
- Ribetes rojos: cada uno es una tira que abraza el canto (el del chaleco sigue por el cuello).
- Mangas sueltas por el eje del brazo, de sección ovalada: volante en pie, globo, puño liso y dos volantes.
Zonas (COLOR_0): (0,0,0) tela, r mangas, g ribetes, b bandas, r+g puños.
"""
import math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_vestido_mangas_2"))
import generar_vestido_mangas_2 as v2

vm, vq, bl, ct, cs, sud, tr, bk = v2.vm, v2.vq, v2.bl, v2.ct, v2.cs, v2.sud, v2.tr, v2.bk
P0, F0, ZC, env = v2.P0, v2.F0, v2.ZC, v2.env
table, smooth, unit, phi_of, rays = v2.table, v2.smooth, v2.unit, v2.phi_of, v2.rays
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_vestido_mangas_3"
PID, NAME = "vestido_mangas_3", "Conjunto gris y rojo con mangas abullonadas"
ZONES = {"tela": (0, 0, 0, 1), "mangas": (1, 0, 0, 1), "ribetes": (0, 1, 0, 1), "bandas": (0, 0, 1, 1),
         "punos": (1, 1, 0, 1)}
THICK = 0.002
# chaleco: borde de la abertura y del bajo (y, |x|), costado de delante (y, φ), bajo y costado de la espalda
X_IN = [(1.154, 0.112), (1.157, 0.104), (1.165, 0.087), (1.177, 0.0714), (1.190, 0.0565), (1.202, 0.0450), (1.215, 0.0360),
        (1.228, 0.0300), (1.240, 0.0260), (1.253, 0.0235), (1.278, 0.0190), (1.303, 0.0170), (1.328, 0.0147),
        (1.354, 0.0126), (1.386, 0.0100)]
PHI_OUT = [(1.154, 50), (1.157, 56), (1.165, 64), (1.177, 70), (1.190, 74.3), (1.202, 76.4), (1.228, 79), (1.242, 81)]
BACK_LOW = [(0, 1.155), (0.060, 1.152), (0.115, 1.144), (0.14, 1.140)]
BACK_Z = [(1.140, -0.046), (1.175, -0.040), (1.205, -0.033), (1.242, -0.031)]
ARM_Z1 = [(1.228, 0.015), (1.242, 0.059), (1.265, 0.070), (1.290, 0.076), (1.313, 0.078), (1.341, 0.073), (1.366, 0.053),
          (1.378, 0.033), (1.385, 0.009)]
ARM_Z0 = [(1.228, 0.015), (1.242, -0.031), (1.265, -0.046), (1.290, -0.057), (1.313, -0.060), (1.341, -0.054),
          (1.366, -0.035), (1.378, -0.016), (1.385, 0.009)]
ARM_X = [(1.228, 0.160), (1.242, 0.152), (1.265, 0.154), (1.290, 0.158), (1.313, 0.162), (1.341, 0.168), (1.385, 0.173)]
ARM_XMIN = [(1.228, 0.120), (1.240, 0.135), (1.273, 0.143), (1.308, 0.152), (1.341, 0.160), (1.385, 0.168)]
NECK = [(0, 1.386), (10, 1.386), (35, 1.394), (90, 1.412), (135, 1.413), (180, 1.412)]
C_TOP = [(0, 1.427), (10, 1.427), (35, 1.437), (90, 1.452), (135, 1.458), (180, 1.462)]
C_R0 = [(0, 0.056), (10, 0.056), (35, 0.062), (90, 0.079), (135, 0.072), (180, 0.066)]
C_R1 = [(0, 0.062), (35, 0.063), (90, 0.063), (135, 0.060), (180, 0.056)]
BAND_LOW = [(0, 1.168), (30, 1.166), (45, 1.161), (60, 1.150), (75, 1.141), (90, 1.132), (125, 1.130), (180, 1.138)]
BAND_TOP, CRADLE = 1.190, 1.228
WAIST = ([(0, 1.009), (90, 1.021), (180, 1.007)], [(0, 1.042), (90, 1.053), (180, 1.043)])
PHI_F = [(0.876, 90), (0.908, 84), (0.921, 80), (0.934, 75.5), (0.946, 70), (0.959, 64), (0.971, 60), (0.984, 58.3),
         (1.04, 58)]
PHI_B = [(0.876, 90), (0.885, 97), (0.895, 105), (0.908, 111), (0.925, 114), (0.942, 118), (0.959, 122), (0.976, 126),
         (1.04, 127)]
# bajo: más corto que la lámina, casi en la entrepierna (pedido por el responsable)
HEM_F = [(0.014, 0.752), (0.085, 0.770), (0.130, 0.784), (0.165, 0.801), (0.182, 0.812)]
HEM_B = [(0.014, 0.749), (0.085, 0.764), (0.130, 0.778), (0.165, 0.797), (0.182, 0.812)]
RIB_W, RIB_T = 0.011, 0.0012
GLOBE = [(0.450, 0.056, 0.057), (0.667, 0.063, 0.069), (0.829, 0.075, 0.076), (0.965, 0.084, 0.080), (1.144, 0.097, 0.087),
         (1.323, 0.105, 0.095), (1.502, 0.112, 0.102), (1.613, 0.119, 0.101), (1.681, 0.118, 0.099),
         (1.750, 0.115, 0.096), (1.820, 0.109, 0.094)]
T_UP, T_ELAST, T_CUFF, T_V1, T_V2 = 0.314, 0.45, (1.82, 2.00), (2.00, 2.18), (2.10, 2.32)
v2.NECK, v2.C_TOP, v2.C_R0, v2.C_R1, v2.C_EPS, v2.C_N, v2.C_M = NECK, C_TOP, C_R0, C_R1, 10.0, 56, 6


def smin(a, b, k):
    """Mínimo con la esquina redonda (radio ~k)."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


# ---------------- piel recortada ----------------
def skin_cut(keep, y0, y1, bands=(0.008,), it=4):
    V = ct.skin_attrs()
    ok = (P0[:, 1] > y0) & (P0[:, 1] < y1) & ~sud.hand_like & (sud.main_bone != "Head")
    V, F = bk._compact(V, F0[ok[F0].all(1)])
    f = lambda A: -keep(A)
    for band in bands:
        V, F = ct.refine_near(V, F, f, band)
    V, F = tr.clip(V, F, f(V))
    V, F = tr.largest_part(V, F)
    V, F = bk._compact(V[:, :3], F)
    loops = sud.boundary_loops(F)
    return v2.relax_loops(V, loops, it), F, loops


def lay(V, F, loops, gap, it):
    """Tela sobre la piel: separada gap(puntos), alisada sin meterse."""
    q, _, _, n = bk.on_skin(V)
    g = gap(V)
    O = q + n * g[:, None]
    adj, deg = sud.laplacian(F, len(O))
    free = np.ones(len(O), bool)
    free[np.concatenate(loops)] = False
    for _ in range(it):
        O[free] = (0.5 * O + 0.5 * (adj @ O) / deg[:, None])[free]
        q, _, _, n = bk.on_skin(O)
        O += n * np.maximum(g - ((O - q) * n).sum(1), 0)[:, None]
    for _ in range(2):
        O = v2.relax_loops(O, loops, 2)
        q, _, _, n = bk.on_skin(O)
        O += n * np.maximum(g - ((O - q) * n).sum(1), 0)[:, None]
    return O


def edge_ribbon(sheet, p, n, closed=True, w=RIB_W, t=RIB_T, inner=0.0008):
    """Tira que abraza el canto p (la tela queda hacia side): mitad fuera y mitad dentro."""
    tg = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    side = unit(np.cross(n, tg))
    miss = [np.linalg.norm(sheet.near(p + side * k * 0.012)[0] - (p + side * k * 0.012), axis=1).sum() for k in (1, -1)]
    side = side if miss[0] < miss[1] else -side
    q, m = sheet.on(p + side * (w / 2 - 0.001))
    for _ in range(3):
        m = unit(0.5 * m + 0.25 * (np.roll(m, 1, 0) + np.roll(m, -1, 0)))
    q = q + m * 0.0004
    n = m
    return v2.ribbon(q, n, w, -THICK - inner, t, closed)


def smooth_path(p, step, it=6, limit=0.75):
    """Camino cerrado repartido y alisado, sin perder las esquinas."""
    p = v2.resample(p, step, True)
    t0, t1 = unit(p - np.roll(p, 2, 0)), unit(np.roll(p, -2, 0) - p)
    corner = (t0 * t1).sum(1) < limit
    for _ in range(it):
        q = 0.5 * p + 0.25 * (np.roll(p, 1, 0) + np.roll(p, -1, 0))
        p = np.where(corner[:, None], p, q)
    return p


# ---------------- chaleco, cuello y banda ----------------
def vest_keep(V):
    p = V[:, :3]
    x, y, z, phi = np.abs(p[:, 0]), p[:, 1], p[:, 2], phi_of(p)
    fin = x - table(y, X_IN)
    fin = np.where(y < 1.154, (y - 1.157) - 0.002, fin)
    front = np.where(y < 1.242, smin(fin, (table(y, PHI_OUT) - phi) * 0.0024, 0.012), fin)
    back = y - table(x, BACK_LOW)
    back = np.where(y < 1.242, smin(back, table(y, BACK_Z) - z, 0.024), back)
    body = np.where(phi < 90, front, np.where(y > 1.30, 0.05, back))
    body = np.where((y > 1.30) & (phi < 90), np.where(phi > 60, 0.05, fin), body)
    hole = np.where((x > 0.10) & (y > 1.2285), np.minimum(table(y, ARM_Z1) - z, z - table(y, ARM_Z0)), -1.0)
    hole = np.where(x > 0.10, np.minimum.reduce([hole, 1.385 - y, x - table(y, ARM_XMIN)]), hole)
    hole = np.where(y > 1.2285, np.maximum(hole, x - table(y, ARM_X)), np.maximum(hole, x - 0.162))
    return np.minimum.reduce([body, -hole, table(phi, NECK) - y])


def vest_gap(p):
    y = p[:, 1]
    g = 0.005 + THICK + 0.0035 * smooth((1.215 - y) / 0.03)
    return g + 0.002 * smooth((np.abs(p[:, 0]) - 0.13) / 0.03) * (y > 1.3)


def vest():
    V, F, loops = skin_cut(vest_keep, 1.12, 1.45)
    return lay(V, F, loops, vest_gap, 30), F, loops


def band():
    def keep(V):
        p = V[:, :3]
        y, phi = p[:, 1], phi_of(p)
        top = BAND_TOP + (CRADLE - BAND_TOP) * smooth((phi - 30) / 12)
        xi = X_IN[::-1]
        cover = np.where(phi < 70, np.minimum(vest_keep(V), y - table(np.abs(p[:, 0]), [(x, v) for v, x in xi])), vest_keep(V))
        k = np.minimum.reduce([y - table(phi, BAND_LOW), top - y, 0.015 - cover])
        return np.where(np.maximum(V[:, 4], V[:, 5]) > 0.6, -1.0, k)
    V, F, loops = skin_cut(keep, 1.10, 1.26)
    return lay(V, F, loops, lambda p: np.full(len(p), 0.003 + 0.0015), 40), F, loops


def opening_path(O, loops, cO):
    """Contorno del chaleco con el del cuello en vez de la costura: camino cerrado."""
    lp = max(loops, key=len)
    p = O[lp]
    neck = np.abs(p[:, 1] - table(phi_of(p), NECK)) < 0.010
    neck &= (np.hypot(p[:, 0], p[:, 2] - 0.01) < 0.10) & (p[:, 1] > 1.384)
    k = np.where(~neck)[0]                         # el tramo seguido más largo, sin partirlo
    k = k[np.argmax(np.diff(np.r_[k, k[0] + len(p)]))]
    p, neck = np.roll(p, -k, 0), np.roll(neck, -k)
    i0, i1 = 1, 1 + int(np.argmin(neck[1:]))
    i1 -= 1
    NC, NR = v2.C_N, v2.C_M
    G = cO.reshape(NR, NC, 3)
    edge = np.vstack([G[1:, 0], G[-1, 1:-1], G[1:, -1][::-1]])
    if p[i0, 0] < 0:
        edge = edge[::-1]
    return np.vstack([p[:1], edge, p[i1 + 1:]])


def waistband():
    NA, NR = 88, 5
    a = -math.pi + 2 * math.pi * np.arange(NA) / NA
    ph = np.degrees(np.abs(a))
    u = np.linspace(0, 1, NR)[:, None]
    sm = lambda t: np.interp(ph, *zip(*t))
    lo, hi = sm(WAIST[0]), sm(WAIST[1])
    for _ in range(12):
        lo, hi = (0.5 * q + 0.25 * (np.roll(q, 1) + np.roll(q, -1)) for q in (lo, hi))
    Y = lo + (hi - lo) * u
    A = np.tile(a, (NR, 1))
    R = env(A, Y) + THICK + 0.0035
    O = np.stack([R * np.sin(A), Y, ZC + R * np.cos(A)], -1).reshape(-1, 3)
    F = cs.faces(NR, NA, False, True)
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * (O[F].mean(1) - [0, 0, ZC]) * [1, 0, 1]).sum() < 0:
        F = F[:, ::-1]
    v, f, _ = tr.thick_sheet(O, F, THICK)
    parts = [((v, f), "bandas")]
    n = np.c_[np.sin(a), np.zeros(NA), np.cos(a)]
    for y in (lo + 0.003, hi - 0.003):
        r = env(a, y) + THICK + 0.0035
        parts.append((v2.ribbon(np.c_[r * n[:, 0], y, ZC + r * n[:, 2]], n, 0.0010, -0.0003, 0.0003, True), "bandas"))
    y = np.linspace(lo[0] + 0.001, hi[0] - 0.001, 6)
    r = env(np.full(6, math.pi), y) + THICK + 0.0035
    parts.append((tr.sweep(np.c_[np.zeros(6), y, ZC - r], np.tile([0, 0, -1.0], (6, 1)), tr.rect(-0.0003, 0.0005, 0.00075)),
                  "bandas"))
    return parts


# ---------------- short ----------------
def short_keep(V):
    p = V[:, :3]
    x, y, z, phi = np.abs(p[:, 0]), p[:, 1], p[:, 2], phi_of(p)
    w = smooth((z - 0.005) / 0.05)
    hem = table(x, HEM_F) * w + table(x, HEM_B) * (1 - w)
    top = table(phi, WAIST[0]) + 0.012 - y
    hip = np.maximum(table(y, PHI_F) - phi, phi - table(y, PHI_B)) * 0.0025
    hip = np.where(y < 0.876, np.maximum((0.876 - y) * 0.6, 0.0005), hip)
    k = np.minimum.reduce([y - hem, top, hip])
    return np.where(np.maximum(V[:, 4], V[:, 5]) > 0.3, -1.0, k)


def short_gap(p):
    return THICK + 0.005 + 0.005 * smooth((0.84 - p[:, 1]) / 0.08)


def short():
    V, F, loops = skin_cut(short_keep, 0.66, 1.06)
    O = lay(V, F, loops, short_gap, 40)
    low = O[:, 1] < 0.755
    sx = np.where(V[:, 0] >= 0, 1.0, -1.0)
    O[low, 0] = sx[low] * np.maximum(sx[low] * O[low, 0], 0.0035)
    return O, F, loops


# ---------------- mangas ----------------
def oval(rl, rf, a):
    return 1 / np.sqrt((np.cos(a) / np.asarray(rl)[:, None]) ** 2 + (np.sin(a) / np.asarray(rf)[:, None]) ** 2)


def sleeve(side, kd_all):
    out, tube, mesh = [], v2.tube, v2.tube_mesh
    tt, rl, rf = zip(*GLOBE)
    fl, ff = PchipInterpolator(tt, rl), PchipInterpolator(tt, rf)
    # volante de arriba
    N = 60
    b = np.linspace(-math.pi, math.pi, N, endpoint=False)
    u = np.linspace(0, 1, 5)
    ts = T_ELAST + (T_UP - T_ELAST) * u
    skin = v2.skin_r(side, ts, b)
    R = 0.056 + 0.013 * u[:, None] + 0.006 * u[:, None] * np.cos(12 * b) + 0.002 * (1 - u[:, None]) * np.cos(12 * b)
    lim = skin + 0.006
    for _ in range(40):                            # a 5 mm del chaleco
        bad = kd_all.query(tube(side, ts, b, R).reshape(-1, 3))[0].reshape(R.shape) < 0.005 + 0.0012
        new = np.where(bad & (u[:, None] > 0.2), np.maximum(R - 0.0015, lim), R)
        if np.allclose(new, R):
            break
        R = new
    R = np.maximum(R, np.minimum(lim, 0.075))
    R[0] = np.maximum(0.056, skin[0] + 0.006)
    inner = R - 0.0012
    end = np.minimum(v2.skin_r(side, np.array([0.50]), b)[0] + 0.001, R[0] - 0.006)
    G = np.concatenate([tube(side, ts, b, R), tube(side, ts[::-1], b, inner[::-1]), tube(side, np.array([0.50]), b, end[None])])
    # el anillo de arriba es el filo: de fuera (frunce → filo) y de dentro (filo → frunce → piel)
    rt = np.r_[ts, ts[::-1], 0.50]
    (v, f), t = mesh(side, G, rt, 2)
    out.append(((v, f), t, "mangas"))
    # globo
    Ng = 48
    a = np.linspace(-math.pi, math.pi, Ng, endpoint=False)
    tg = np.r_[T_ELAST, 0.475, np.linspace(0.53, T_CUFF[0], 17)]
    Rg = oval(fl(tg), ff(tg), a)
    k1 = np.clip((1.05 - tg) / 0.6, 0, 1) * np.clip((tg - 0.45) / 0.03, 0.4, 1)
    k2 = np.clip((tg - 1.05) / 0.15, 0, 1) * np.clip((1.60 - tg) / 0.15, 0, 1)
    k3 = np.clip((tg - 1.60) / 0.22, 0, 1)
    Rg = Rg + 0.004 * k1[:, None] * (0.5 + 0.5 * np.cos(16 * a)) + 0.003 * k2[:, None] * np.cos(6 * a + 0.7) + 0.004 * k3[:, None] * np.cos(10 * a)
    lg = v2.skin_r(side, tg, a) + 0.008
    Rg[0] = np.interp(a, b, R[0], period=2 * math.pi) + 0.0004
    Rg[1:] = np.maximum(Rg[1:], np.minimum(lg[1:], Rg[1:] + 0.02))
    Rg = np.r_[Rg[:1], v2.clear_body(side, tg[1:], a, Rg[1:], kd_all, np.minimum(lg[1:], Rg[1:]))]
    out.append((*mesh(side, tube(side, tg, a, Rg), tg, 2), "mangas"))
    # puño liso
    tc = np.r_[T_CUFF[0] - 0.006, T_CUFF[0], np.linspace(T_CUFF[0] + 0.006, T_CUFF[1] - 0.006, 3), T_CUFF[1], T_CUFF[1] + 0.006]
    Rc = oval(np.linspace(0.111, 0.109, 7), np.linspace(0.096, 0.093, 7), a) + 0.0035
    Rc = np.maximum(Rc, Rg[-1] + 0.002)
    Rc[0], Rc[-1] = Rg[-1] + 0.0002, Rc[-1] - 0.0035
    tc = tc.copy()
    tc[0], tc[-1] = T_CUFF[0] - 0.0005, T_CUFF[1] + 0.0005
    out.append((*mesh(side, tube(side, tc, a, Rc), tc, 2), "punos"))
    for tk in (T_CUFF[0] + 0.0125, T_CUFF[1] - 0.0125):
        rk = np.array([np.interp(tk, tc, Rc[:, j]) for j in range(Ng)])
        p = tube(side, np.array([tk]), a, rk[None])[0]
        n = unit(p - vm.lax_at(side, np.array([tk]))[0])
        v, f = bl.closed_tube(p, n, [(-0.0003, -0.0005), (0.0003, 0.0), (-0.0003, 0.0005)])
        out.append(((v, f), np.full(len(v), tk), "punos"))
    # volantes del puño
    Nv = 64
    c = np.linspace(-math.pi, math.pi, Nv, endpoint=False)
    t2 = np.linspace(*T_V2, 4)
    w = np.linspace(0, 1, 4)[:, None]
    l2 = v2.skin_r(side, t2, c)
    R2 = oval(0.118 + 0.021 * w[:, 0], 0.104 + 0.021 * w[:, 0], c) + 0.007 * w * np.cos(16 * c + math.pi)
    R2 = np.maximum(R2, np.minimum(l2, 0.13) + 0.0092)
    t1 = np.linspace(*T_V1, 5)
    u = np.linspace(0, 1, 5)[:, None]
    R1 = oval(0.107 + 0.026 * u[:, 0], 0.092 + 0.026 * u[:, 0], c) + 0.006 * u * np.cos(16 * c) + 0.002 * (1 - u) * np.cos(16 * c)
    over = np.array([[np.interp(t, t2, R2[:, k], left=0) for k in range(Nv)] for t in t1])
    R1 = np.maximum(R1, np.where(over > 0, over + 0.003, 0))
    R1[0] = np.interp(c, a, Rc[-1], period=2 * math.pi) + 0.0004
    wrist = v2.skin_r(side, np.array([1.96]), c) + 0.004
    ti = np.r_[t1[-1], t1[-2], t1[1], 1.96]
    Ri = np.vstack([R1[-1:] - 0.0012, R1[-2:-1] - 0.0018, R1[1:2] - 0.0018, np.minimum(wrist, R1[:1] - 0.004)])
    out.append((*mesh(side, np.concatenate([tube(side, t1, c, R1), tube(side, ti, c, Ri)]), np.r_[t1, ti], 2), "mangas"))
    G = np.concatenate([tube(side, t2, c, R2), tube(side, t2, c, R2 - 0.0012)[::-1]])
    out.append((*mesh(side, G, np.r_[t2, t2[::-1]], 2), "mangas"))
    print("MEDIDA manga %s: globo a la piel mín %.1f mm; al vestido mín %.1f mm; volante de arriba al vestido mín %.1f mm" % (
        side, 1000 * (Rg - lg + 0.008).min(), 1000 * kd_all.query(out[1][0][0])[0].min(),
        1000 * kd_all.query(out[0][0][0])[0].min()))
    return out


# ---------------- montaje ----------------
def build():
    body, arms = [], []

    def add(mesh, zone):
        body.append((np.asarray(mesh[0], float), mesh[1], zone, np.asarray(mesh[0], float)))

    O, F, loops = vest()
    print("MEDIDA chaleco: %d bordes" % len(loops))
    sh = v2.Sheet(O, F)
    v, f, _ = v2.edge_sheet(O, F, v2.near_edge(O, F, 0.022))
    add((v, f), "tela")
    cO, cF = v2.collar_sheet()
    v, f, _ = tr.thick_sheet(cO, cF, THICK)
    print("MEDIDA cuello: a la cabeza mín %.1f mm" % (1000 * v2.HEAD_KD.query(v)[0].min()))
    add((v, f), "tela")
    both = v2.Sheet(np.vstack([O, cO]), np.concatenate([F, cF + len(O)]))
    p = smooth_path(opening_path(O, loops, cO), 0.0065)
    n = both.near(p)[1]
    n = unit(0.5 * n + 0.25 * (np.roll(n, 1, 0) + np.roll(n, -1, 0)))
    add(edge_ribbon(both, p, n), "ribetes")
    # puente del cuello
    x = np.linspace(-0.016, 0.016, 9)
    z0 = cO.reshape(v2.C_M, v2.C_N, 3)[0, 0, 2] - 0.004
    pb = np.c_[x, np.full(9, 1.3895), np.full(9, z0)]
    add(tr.sweep(pb, np.tile([0, 0, 1.0], (9, 1)), tr.rect(-0.0012, 0.0, 0.0055)), "ribetes")
    prof = tr.rect(-0.0004, 0.0006, 0.0010)
    strip = lambda s, xy, side, zone: add(tr.sweep(*s.flat(xy, side), prof), zone)
    strip(sh, np.c_[np.zeros(40), np.linspace(1.404, 1.168, 40)], -1, "tela")
    for s in (1, -1):
        y = np.linspace(1.251, 1.185, 12)
        strip(sh, np.c_[s * np.interp(y, [1.185, 1.215, 1.251], [0.094, 0.098, 0.103]), y], 1, "tela")
        g = np.linspace(0, 1, 14)[:, None]
        q = np.array([s * 0.084, 1.45, 0.0]) * (1 - g) + np.array([s * 0.160, 1.45, 0.005]) * g
        hit = rays(sh.T, q, np.tile([0, -1.0, 0], (14, 1)))
        ok = np.isfinite(hit)
        q = q[ok] - np.outer(hit[ok], [0, 1.0, 0])
        add(tr.sweep(q, sh.near(q)[1], prof), "tela")
    # base del cuello: de canto a canto
    NC = v2.C_N
    ph = np.radians(np.linspace(12, 348, 90))
    d = np.c_[np.sin(ph), np.zeros(90), np.cos(ph)]
    y = table(np.degrees(np.minimum(ph, 2 * math.pi - ph)), NECK) - 0.0005
    G = cO.reshape(v2.C_M, NC, 3)[0]
    ga = np.linspace(10, 350, NC)
    r = np.interp(np.degrees(ph), ga, np.hypot(G[:, 0], G[:, 2] - ZC)) + 0.0012
    q = np.c_[d[:, 0] * r, y, ZC + d[:, 2] * r]
    add(tr.sweep(q, d, tr.rect(-0.0018, 0.0006, 0.0012)), "tela")
    # banda
    bO, bF, bl_ = band()
    print("MEDIDA banda: %d bordes" % len(bl_))
    v, f, _ = v2.edge_sheet(bO, bF, v2.near_edge(bO, bF, 0.008), 0.0012)
    add((v, f), "bandas")
    bs = v2.Sheet(bO, bF)
    for s in (1, -1):                              # ribete de la cuna de la sisa
        m = [q for lp in bl_ for q in bO[lp] if np.sign(q[0]) == s and q[1] > 1.2255 and -0.05 < q[2] < 0.08]
        q = np.array(sorted(m, key=lambda w: w[2]))
        q = v2.relax(v2.resample(q, 0.006), 4, False)
        nn = bs.near(q)[1]
        add(v2.ribbon(q + [0, -0.0035, 0], nn, RIB_W, -0.003, 0.0030, False), "ribetes")
    ph = np.linspace(-math.pi, math.pi, 120, endpoint=False)
    y = table(np.degrees(np.abs(ph)), BAND_LOW) + 0.022
    o = np.c_[np.sin(ph) * 0.5, y, ZC + np.cos(ph) * 0.5]
    dd = -np.c_[np.sin(ph), np.zeros(120), np.cos(ph)]
    hit = rays(bs.T, o, dd)
    ok = np.isfinite(hit) & (np.degrees(np.abs(ph)) < 100)
    i = np.where(ok)[0]
    runs = np.split(i, np.where(np.diff(i) > 1)[0] + 1)
    for run in runs:
        if len(run) > 4:
            q = o[run] + dd[run] * hit[run, None]
            add(tr.sweep(q, bs.near(q)[1], prof), "bandas")
    # short y cinturilla
    sO, sF, sl = short()
    print("MEDIDA short: %d bordes" % len(sl))
    ne = v2.near_edge(sO, sF, 0.012) | (v2.near_edge(sO, sF, 0.040) & (sO[:, 1] < 0.835))
    v, f, _ = v2.edge_sheet(sO, sF, ne)
    add((v, f), "tela")
    ss = v2.Sheet(sO, sF)
    for lp in sl:
        p = smooth_path(sO[lp], 0.008)
        nn = ss.near(p)[1]
        nn = unit(0.5 * nn + 0.25 * (np.roll(nn, 1, 0) + np.roll(nn, -1, 0)))
        add(edge_ribbon(ss, p, nn), "ribetes")
    for s in (1, -1):
        y = np.linspace(0.872, 0.820, 10)
        o = np.c_[np.full(10, s * 0.4), y, np.full(10, ZC)]
        hit = rays(ss.T, o, np.tile([-float(s), 0, 0], (10, 1)))
        ok = np.isfinite(hit)
        q = o[ok] + np.outer(hit[ok], [-float(s), 0, 0])
        add(tr.sweep(q, ss.near(q)[1], tr.rect(-0.0005, 0.0010, 0.002)), "ribetes")
        strip(ss, np.c_[np.zeros(26), np.linspace(1.004, 0.790, 26)], s, "tela")
    for m, z in waistband():
        add(m, z)
    kd = cKDTree(np.vstack([b[0] for b in body]))
    for side in sud.SIDES:
        for (tv, tf), t, zone in sleeve(side, kd):
            arms.append((tv, tf, zone, side, t, None))
    return body, arms


if __name__ == "__main__":
    v2.write(*build(), OUT, PID, "claude_vestido_mangas_3", "Conjunto gris y rojo (pruebas)", NAME, [0.20, 0.23, 0.25], ZONES)
