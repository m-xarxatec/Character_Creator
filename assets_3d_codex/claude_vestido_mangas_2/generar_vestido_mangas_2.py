"""Vestido blanco y negro con peto de cuello mao, volantes y mangas abullonadas (ficha: planos/fichas/vestido_mangas_2.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_vestido_mangas_2.py
Escribe godot/packs/claude_vestido_mangas_2/: una sola pieza (ranura «ropa_torso», cubre «ropa_piernas») con mapa del
cuerpo; las formas del pecho, propias (la tela cuelga, como el qipao).
- Peto y espalda: piel del tronco recortada (ojiva en el pecho, dos faldones en punta, sisas, espalda corta, tira bajo el
  brazo); los faldones caen por la envolvente (../claude_vestido_mangas), por fuera de la falda.
- Cuello mao abierto delante, vivos de sisa, costuras y volantes de hombro que nacen en la sisa.
- Falda de dos paneles sobre la envolvente, abierta a los lados, con cinta, ribetes y cordones cruzados.
- Mangas sueltas por el eje suave del brazo: puño fruncido, globo, volante negro y volante blanco.
Zonas (COLOR_0): (0,0,0) falda, r mangas, g volantes, b corpiño, r+g ribetes.
D6b: «fisica», un anillo de cadenas bajo la cadera (RING; herramientas/fisica_pack.py), también en el vestido 4.
D6d: con el anillo, una cadena por manga desde el codo (fisica_pack.manga).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_vestido_mangas", "herramientas"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_vestido_mangas as vm
import mapa

vq, bl, ct, cs, sud, tr, bk = vm.vq, vm.bl, vm.ct, vm.cs, vm.sud, vm.tr, vm.bk
P0, F0, ZC, env = vm.P0, vm.F0, vm.ZC, vm.env
unit, smooth, rays = vm.unit, vm.smoothstep, vm.rays
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_vestido_mangas_2"
PID, NAME = "vestido_mangas_2", "Vestido blanco y negro con mangas abullonadas"
ZONES = {"falda": (0, 0, 0, 1), "mangas": (1, 0, 0, 1), "volantes": (0, 1, 0, 1), "corpino": (0, 0, 1, 1),
         "ribetes": (1, 1, 0, 1)}
THICK, GAP = 0.002, 0.004
# peto: borde de dentro (ojiva y faldón) y de fuera, por altura
X_IN = [(0.948, 0.067), (0.971, 0.045), (1.050, 0.050), (1.140, 0.055), (1.210, 0.060), (1.257, 0.060), (1.282, 0.043),
        (1.310, 0.022), (1.333, 0.000)]
X_OUT = [(0.948, 0.067), (0.971, 0.099), (1.060, 0.114), (1.145, 0.122), (1.200, 0.128), (1.240, 0.135)]
LOW = [(0, 1.245), (50, 1.240), (70, 1.208), (90, 1.190), (110, 1.178), (180, 1.176)]   # bajo fuera del faldón (φ, y)
NECK = [(0, 1.378), (90, 1.405), (180, 1.410)]
ARMHOLE = (0.015, 1.304, 0.060, 0.079)          # sisa: centro (z, y) y semiejes
ARM_X = [(1.20, 0.157), (1.30, 0.152), (1.36, 0.143), (1.385, 0.150)]       # |x| máximo (y, x)
# cuello (φ): alto y radio
C_EPS, C_N, C_M = 0.9, 64, 6                    # media abertura delante (grados), columnas y filas
C_TOP = [(0, 1.420), (12, 1.427), (35, 1.434), (90, 1.452), (180, 1.462)]
C_R0 = [(0, 0.054), (90, 0.072), (180, 0.066)]
C_R1 = [(0, 0.062), (90, 0.057), (180, 0.055)]
# falda
Y_TOP, Y_BAND, Y_TIP = 1.140, 1.129, 1.050
X_F = [(1.010, 0.116), (0.970, 0.110), (0.900, 0.112), (0.800, 0.117), (0.540, 0.122)]
X_B = [(1.010, 0.104), (0.970, 0.097), (0.900, 0.102), (0.800, 0.112), (0.540, 0.115)]
HEM = {1: (0.550, 0.562), -1: (0.566, 0.570)}   # bajo: centro y esquinas, delante (1) y detrás (−1)
Y_STRAIGHT = 0.80
RING = (0.93, 6)                                # D6b: anillo de cadenas desde la cadera (y) y huesos por cadena
RIB_W, RIB_T = 0.011, 0.0012
LACES = [(1.013, 0.950), (0.950, 0.862), (0.862, 0.785)]
# volante de hombro (θ en grados, largo)
RUF_L = [(-125, 0.012), (-110, 0.045), (-80, 0.085), (-45, 0.100), (0, 0.094), (45, 0.100), (80, 0.085), (110, 0.045),
         (125, 0.012)]
# mangas
CUFF = (0.50, 0.66, 0.006, 0.0025, 22)
GLOBE = [(0.640, 0.056), (0.66, 0.0565), (0.80, 0.060), (1.00, 0.075), (1.22, 0.090), (1.44, 0.105), (1.56, 0.107),
         (1.73, 0.098), (1.85, 0.080), (1.95, 0.062)]
T_WAIST, T_BLACK, T_WHITE = 1.95, 2.11, (2.06, 2.30)


def table(x, tab):
    return np.interp(x, [p[0] for p in tab], [p[1] for p in tab])


def phi_of(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - ZC))


def senv(a, y, gap=True):
    return env(a, np.maximum(y, Y_STRAIGHT), gap=gap)


def edge_sheet(O, F, inner, thick=THICK):
    """Hoja con grosor solo donde se ve por dentro: cara de fuera entera, cara de dentro en las caras marcadas (inner por
    vértice) y canto redondo en todos los bordes."""
    v, f, src = tr.thick_sheet(O, F, thick)
    n = len(O)
    m = inner[src]
    back = ((f >= n) & (f < 2 * n)).all(1)
    keep = ~back | m[f].all(1)
    f = f[keep]
    used, inv = np.unique(f, return_inverse=True)
    return v[used], inv.reshape(f.shape), src[used]


def near_edge(O, F, d):
    return cKDTree(O[np.concatenate(sud.boundary_loops(F))]).query(O)[0] < d


# ---------------- peto y espalda ----------------
def bodice_keep(V):
    """> 0 donde hay tela (metros, más o menos)."""
    p = V[:, :3]
    x, y, phi = np.abs(p[:, 0]), p[:, 1], phi_of(p)
    front = smooth((95 - phi) / 10)
    flap = np.minimum.reduce([table(y, X_OUT) - x, (y - 0.948) * 2, 1.26 - y, (90 - phi) * 0.002])
    body = np.maximum((y - table(phi, LOW)) * 0.95, flap)
    hole = np.where(y < 1.345, (table(y, X_IN) - x) - np.maximum(y - 1.333, 0) * 0.9, -1.0)
    hole = np.where(phi < 90, hole, -1.0)
    zc, yc, rz, ry = ARMHOLE
    e = np.sqrt(((p[:, 2] - zc) / rz) ** 2 + ((y - yc) / ry) ** 2)
    arm = np.where(x > 0.09, (1 - e) * rz, -1.0)
    arm = np.where(y > 1.17, np.maximum(arm, x - table(y, ARM_X)), arm)
    arm = np.where((y <= 1.17) & (np.maximum(V[:, 4], V[:, 5]) > 0.3), 1.0, arm)
    return np.minimum.reduce([body, -hole, -arm, table(phi, NECK) - y])


def relax_loops(p, loops, it, keep=None):
    for lp in loops:
        for _ in range(it):
            q = 0.5 * p[lp] + 0.25 * (np.roll(p[lp], 1, 0) + np.roll(p[lp], -1, 0))
            p[lp] = q if keep is None else np.where(keep[lp][:, None], p[lp], q)
    return p


def bodice():
    V = ct.skin_attrs()
    ok = (P0[:, 1] > 0.92) & (P0[:, 1] < 1.45) & ~sud.hand_like & (sud.main_bone != "Head")
    V, F = bk._compact(V, F0[ok[F0].all(1)])
    f = lambda A: -bodice_keep(A)
    for band in (0.008,):
        V, F = ct.refine_near(V, F, f, band)
    V, F = tr.clip(V, F, f(V))
    V, F = tr.largest_part(V, F)
    V, F = bk._compact(V[:, :3], F)
    loops = sud.boundary_loops(F)
    V = relax_loops(V, loops, 3)
    q, _, _, n = bk.on_skin(V)
    O = q + n * (GAP + THICK)
    adj, deg = sud.laplacian(F, len(O))
    free = np.ones(len(O), bool)
    free[np.concatenate(loops)] = False
    for _ in range(25):                            # tela tensa
        O[free] = (0.5 * O + 0.5 * (adj @ O) / deg[:, None])[free]
        O = bk.push_out(O, GAP + THICK, 1)
    a, y = np.arctan2(O[:, 0], O[:, 2] - ZC), O[:, 1]
    w = smooth((1.25 - y) / 0.06) * smooth((80 - phi_of(O)) / 25)
    out = senv(a, y) + THICK + 0.004 * smooth((1.17 - y) / 0.04)           # el faldón cae por fuera de la falda
    r = np.hypot(O[:, 0], O[:, 2] - ZC)
    r = r + w * np.maximum(out - r, 0)
    low = y < 1.18                                 # y, recto del todo, sin seguir a la piel
    r = np.where(low, r * (1 - w) + out * w, r)
    O = np.c_[r * np.sin(a), y, ZC + r * np.cos(a)]
    for _ in range(10):                            # sin escalón en el cambio
        m = free & (y > 1.13) & (y < 1.27)
        O[m] = (0.5 * O + 0.5 * (adj @ O) / deg[:, None])[m]
    O = bk.push_out(O, GAP + THICK * 0.5, 3)
    a, y, r = np.arctan2(O[:, 0], O[:, 2] - ZC), O[:, 1], np.hypot(O[:, 0], O[:, 2] - ZC)
    k = smooth((1.20 - y) / 0.04) * (phi_of(O) < 85)                       # siempre por fuera de la falda y la cinta
    r = r + k * np.maximum(senv(a, y) + 2 * THICK + 0.0045 - r, 0)
    return np.c_[r * np.sin(a), y, ZC + r * np.cos(a)], F, loops


# ---------------- apoyo sobre una hoja ----------------
class Sheet:
    def __init__(self, O, F):
        self.O, self.F, self.n, self.T = O, F, tr.vertex_normals(O, F), O[F]
        self.kd, self.kt = cKDTree(O), cKDTree(O[F].mean(1))

    def on(self, p, k=24):
        """Punto más cercano de la hoja (sobre sus triángulos) y normal interpolada."""
        c = self.kt.query(p, k=k)[1]
        T = self.T[c]
        e1, e2, r = T[:, :, 1] - T[:, :, 0], T[:, :, 2] - T[:, :, 0], p[:, None] - T[:, :, 0]
        d11, d12, d22 = (e1 * e1).sum(-1), (e1 * e2).sum(-1), (e2 * e2).sum(-1)
        r1, r2 = (r * e1).sum(-1), (r * e2).sum(-1)
        den = np.maximum(d11 * d22 - d12 ** 2, 1e-20)
        v, w = (d22 * r1 - d12 * r2) / den, (d11 * r2 - d12 * r1) / den
        b = np.clip(np.stack([1 - v - w, v, w], -1), 0, None)
        b /= b.sum(-1, keepdims=True)
        q = (T * b[..., None]).sum(2)
        j = np.linalg.norm(p[:, None] - q, axis=-1).argmin(1)
        i = np.arange(len(p))
        return q[i, j], unit((self.n[self.F[c[i, j]]] * b[i, j][..., None]).sum(1))

    def near(self, p):
        d, i = self.kd.query(p, k=6)
        w = 1 / (d + 1e-4)
        w /= w.sum(1, keepdims=True)
        return (self.O[i] * w[..., None]).sum(1), unit((self.n[i] * w[..., None]).sum(1))

    def flat(self, xy, s):
        xy = np.asarray(xy, float)
        o = np.c_[xy, np.full(len(xy), s * 0.6)]
        hit = rays(self.T, o, np.tile([0, 0, -float(s)], (len(xy), 1)))
        ok = np.isfinite(hit)
        p = o[ok] - np.outer(hit[ok], [0, 0, s])
        return p, self.near(p)[1]


def resample(p, step, closed=False):
    q = np.vstack([p, p[:1]]) if closed else p
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    u = np.linspace(0, s[-1], max(int(round(s[-1] / step)), 3) + 1)
    r = np.stack([np.interp(u, s, q[:, k]) for k in range(3)], 1)
    return r[:-1] if closed else r


def relax(p, it, closed):
    for _ in range(it):
        q = 0.5 * p + 0.25 * (np.roll(p, 1, 0) + np.roll(p, -1, 0))
        if not closed:
            q[0], q[-1] = p[0], p[-1]
        p = q
    return p


def ribbon(p, n, width, z0, z1, closed):
    """Tira de sección rectangular: p (camino), n (normal de la tela), de z0 a z1 sobre ella."""
    prof = tr.rect(z0, z1, width / 2)
    return bl.closed_tube(p, n, prof) if closed else tr.sweep(p, n, prof)


def inner_path(sheet, loop, d, step, it=4):
    """Camino paralelo al borde loop, metido d hacia la tela."""
    p = relax(resample(sheet.O[loop], step, True), it, True)
    n = sheet.near(p)[1]
    t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    side = unit(np.cross(n, t))
    # hacia dentro: donde hay más tela cerca
    test = np.linalg.norm(sheet.near(p + side * 0.008)[0] - (p + side * 0.008), axis=1)
    test2 = np.linalg.norm(sheet.near(p - side * 0.008)[0] - (p - side * 0.008), axis=1)
    side = side * (1 if test.sum() < test2.sum() else -1)
    q = p + side * d
    return q, n


# ---------------- cuello ----------------
NECK_TRI = bl.NECK_TRI
HEAD_KD = bl.HEAD_KD


def collar_sheet():
    NC, NR = C_N, C_M
    eps = math.radians(C_EPS)
    a = np.linspace(eps, 2 * math.pi - eps, NC)
    ph = np.degrees(np.minimum(a, 2 * math.pi - a))
    d = np.c_[np.sin(a), np.zeros(NC), np.cos(a)]
    bot, top = table(ph, NECK) - 0.003, table(ph, C_TOP)
    for _ in range(3):
        top[1:-1] = 0.5 * top[1:-1] + 0.25 * (top[:-2] + top[2:])
    u = np.linspace(0, 1, NR)[:, None]
    Y = bot + u * (top - bot)
    r0, r1 = table(ph, C_R0), table(ph, C_R1)
    R = r0 + u * (r1 - r0)
    for j in range(NR):
        hit = rays(NECK_TRI, np.c_[np.zeros(NC), Y[j], np.full(NC, ZC)], d)
        hit = np.where(np.isfinite(hit), hit, 0)
        hit = np.where(hit > 0.11, 0, hit)
        R[j] = np.maximum(R[j], hit + 0.006 + THICK)
    for _ in range(4):
        R[:, 1:-1] = np.maximum(R[:, 1:-1], 0.5 * R[:, 1:-1] + 0.25 * (R[:, :-2] + R[:, 2:]))
    O = np.stack([R * d[None, :, 0], Y, ZC + R * d[None, :, 2]], -1).reshape(-1, 3)
    i, j = np.meshgrid(np.arange(NC - 1), np.arange(NR - 1))
    q = (j * NC + i).ravel()
    F = np.concatenate([np.stack([q, q + 1, q + NC], -1), np.stack([q + 1, q + NC + 1, q + NC], -1)])
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * (O[F].mean(1) - [0, 0, ZC]) * [1, 0, 1]).sum() < 0:
        F = F[:, ::-1]
    return O, F


def collar():
    v, f, _ = tr.thick_sheet(*collar_sheet(), THICK)
    print("MEDIDA cuello: a la cabeza mín %.1f mm; a la piel del cuello mín %.1f mm" % (
        1000 * HEAD_KD.query(v)[0].min(), 1000 * cKDTree(P0[bl.NECK_MASK]).query(v)[0].min()))
    return v, f


# ---------------- falda ----------------
def edge_angle(tab, front):
    """Ángulo (desde delante o desde detrás) del borde del panel por altura; en la punta, 90°."""
    ks = [(Y_TIP, math.pi / 2)]
    for y, x in tab:
        g = np.linspace(0.2, math.pi / 2, 400)
        aa = g if front else math.pi - g
        xs = senv(aa, np.full(400, y)) * np.sin(aa)
        ks.append((y, float(np.interp(x, xs[:xs.argmax() + 1], g[:xs.argmax() + 1]))))
    yy, gg = zip(*ks)
    f = PchipInterpolator(np.sqrt(np.maximum(Y_TIP - np.array(yy), 0)), gg)
    return lambda y: f(np.sqrt(np.clip(Y_TIP - y, 0, None)))


def skirt():
    NA = 96
    a = -math.pi + 2 * math.pi * np.arange(NA) / NA
    ys = np.r_[np.linspace(0.540, 0.95, 12), np.linspace(0.968, Y_TOP, 13)]
    A, Y = np.meshgrid(a, ys)
    R = senv(A, Y) + THICK
    P = np.stack([R * np.sin(A), Y, ZC + R * np.cos(A)], -1).reshape(-1, 3)
    F = cs.faces(len(ys), NA, False, True)
    V = np.c_[P, A.ravel()]
    ef, eb = edge_angle(X_F, True), edge_angle(X_B, False)

    def field(V):
        g, y = np.abs(V[:, 3]), V[:, 1]
        r = np.hypot(V[:, 0], V[:, 2] - ZC)
        keep = np.maximum(ef(y) - g, g - (math.pi - eb(y))) * r
        keep = np.where(y > Y_TIP, np.maximum(keep, (y - Y_TIP) * 0.6 + 0.0005), keep)
        s = np.where(g < math.pi / 2, 1, -1)
        for k, (c, e) in HEM.items():
            wx = np.clip(np.abs(V[:, 0]) / 0.12, 0, 1) ** 2
            keep = np.where(s == k, np.minimum(keep, y - (c + (e - c) * wx)), keep)
        return -keep
    # afinar la rejilla junto a la línea de la abertura (la costura de ±180° se trata aparte: no la cruza ninguna línea)
    V, F = tr.clip(V, F, field(V))
    O = vq.keep_out(V[:, :3], GAP)
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * (O[F].mean(1) - [0, 0, ZC]) * [1, 0, 1]).sum() < 0:
        F = F[:, ::-1]
    return O, F, ef, eb


def skirt_trim(sk, ef, eb):
    parts = []
    a = np.linspace(-math.pi, math.pi, 96, endpoint=False)
    y = np.full(96, (Y_TOP + Y_BAND) / 2)
    r = senv(a, y) + THICK
    n = np.c_[np.sin(a), np.zeros(96), np.cos(a)]
    parts.append((ribbon(np.c_[r * n[:, 0], y, ZC + r * n[:, 2]], n, Y_TOP - Y_BAND + 0.0006, -THICK - 0.0005, 0.0015, True),
                  "ribetes"))
    loops = sud.boundary_loops(sk.F)
    for lp in loops:
        if sk.O[lp, 1].mean() > 1.1:
            continue
        p, n = trim_path(sk, lp)
        parts.append((ribbon(p, n, RIB_W, -THICK - 0.0008, RIB_T, True), "ribetes"))
    # cordones
    for s in (1, -1):
        def cord(yf, yb, bump):
            u = np.linspace(-0.06, 1.06, 18)
            y = yf + (yb - yf) * u
            g0, g1 = ef(np.float64(yf)), math.pi - eb(np.float64(yb))
            g = (g0 + (g1 - g0) * u) * s
            r = np.maximum(senv(g, y, gap=False), 0) + 0.0015 + bump * np.exp(-((u - 0.5) / 0.14) ** 2)
            p = np.c_[r * np.sin(g), y, ZC + r * np.cos(g)]
            q = vq.keep_out(p, 0.0025)
            n = np.c_[np.sin(g), np.zeros(18), np.cos(g)]
            return ribbon(q, n, 0.008, 0, 0.0015, False)
        for y0, y1 in LACES:
            parts.append((cord(y0, y1, 0.0018), "ribetes"))
            parts.append((cord(y1, y0, 0.0), "ribetes"))
        parts.append((cord(0.785, 0.785, 0.0), "ribetes"))
    # costuras: laterales y centrales
    T = Sheet(sk.O, sk.F)
    for s in (1, -1):
        y = np.linspace(Y_BAND, Y_TIP + 0.010, 14)
        r = senv(np.full(14, s * math.pi / 2), y) + THICK
        p = np.c_[s * r, y, np.full(14, ZC)]
        parts.append((tr.sweep(p, np.tile([float(s), 0, 0], (14, 1)), tr.rect(-0.0003, 0.0004, 0.00075)), "falda"))
        p, n = T.flat(np.c_[np.zeros(20), np.linspace(Y_BAND, 1.0, 20)], s)
        parts.append((tr.sweep(p, n, tr.rect(-0.0003, 0.0004, 0.00075)), "falda"))
    return parts


def trim_path(sk, lp):
    """Borde de la falda, repartido y alisado sin perder esquinas ni puntas, metido media tira hacia la tela."""
    p = resample(sk.O[lp], 0.010, True)
    t0, t1 = unit(p - np.roll(p, 2, 0)), unit(np.roll(p, -2, 0) - p)
    corner = (t0 * t1).sum(1) < 0.75
    for _ in range(8):
        q = 0.5 * p + 0.25 * (np.roll(p, 1, 0) + np.roll(p, -1, 0))
        p = np.where(corner[:, None], p, q)
    n = sk.near(p)[1]
    t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    side = unit(np.cross(n, t))
    miss = [np.linalg.norm(sk.near(p + side * k * 0.012)[0] - (p + side * k * 0.012), axis=1).sum() for k in (1, -1)]
    side = side if miss[0] < miss[1] else -side
    return vq.keep_out(p + side * (RIB_W / 2 - 0.001), 0.0055), n


# ---------------- volantes de hombro ----------------
def shoulder_ruffle(sheet, loop, s):
    NT, NR = 89, 6
    p = relax(resample(sheet.O[loop], 0.003, True), 8, True)
    zc, yc = ARMHOLE[0], ARMHOLE[1]
    th = np.degrees(np.arctan2(p[:, 2] - zc, p[:, 1] - yc))
    o = np.argsort(th)
    tt = np.linspace(-125, 125, NT)
    base = np.stack([np.interp(tt, th[o], p[o, k]) for k in range(3)], 1)
    base[1:-1] = 0.5 * base[1:-1] + 0.25 * (base[:-2] + base[2:])
    g = np.radians(tt)
    d = unit(np.c_[np.full(NT, s * 1.0), 0.56 * np.cos(g) ** 2 - 0.12 * np.sin(g) ** 2, 0.36 * np.sin(g)])
    nrm = np.c_[np.zeros(NT), np.cos(g), np.sin(g)]
    nrm = unit(nrm - d * (nrm * d).sum(1, keepdims=True))
    L = table(tt, RUF_L)
    L = relax(L[:, None], 6, False)[:, 0]
    fr = L / L.max()
    u = np.linspace(0, 1, NR)
    phase = (tt + 125) / 250
    rows = []
    for k, uk in enumerate(u):
        wave = 0.012 * fr * uk ** 1.3 * np.sin(2 * math.pi * 9 * phase)
        fold = 0.0015 * fr * np.clip(1 - uk * L / 0.030, 0, 1) * min(uk * 8, 1) * np.cos(2 * math.pi * 22 * phase)
        q = base + d * (L * uk)[:, None] + nrm * (wave + fold)[:, None] + nrm * (0.012 * math.sin(uk * math.pi / 2) * fr)[:, None]
        if k:
            gap = np.minimum(0.010, uk * L * 0.9)
            for _ in range(4):
                sk, _, _, sn = bk.on_skin(q)
                h = ((q - sk) * sn).sum(1)
                q = q + sn * np.clip(gap + 0.0012 - h, 0, 0.02)[:, None]
        else:
            q = q - d * 0.002
        rows.append(q)
    O = np.vstack(rows)
    i, j = np.meshgrid(np.arange(NT - 1), np.arange(NR - 1))
    q = (j * NT + i).ravel()
    F = np.concatenate([np.stack([q, q + 1, q + NT], -1), np.stack([q + 1, q + NT + 1, q + NT], -1)])
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * np.tile(nrm[:1] * 0, (len(F), 1))).sum() == 0 and (fn * nrm[(F[:, 0] % NT)]).sum() < 0:
        F = F[:, ::-1]
    v, f, src = tr.thick_sheet(O, F, 0.0012)
    return v, f, base[src % NT]


# ---------------- mangas ----------------
HAND_T = {}


def arm_all(side):
    """Triángulos del brazo con la mano y los dedos."""
    if side not in HAND_T:
        m = (np.sign(P0[:, 0]) == sud.SIDES[side]) & ((sud.arm_w > 0.3) | sud.hand_like)
        HAND_T[side] = P0[F0[m[F0].all(1)]]
    return HAND_T[side]


def tube(side, ts, a, R):
    c, d, e1, e2 = vm.lax_at(side, ts)
    dirs = np.cos(a)[None, :, None] * e1[:, None] + np.sin(a)[None, :, None] * e2[:, None]
    return c[:, None] + dirs * R[..., None]


def skin_r(side, ts, a):
    r, _, _ = vm.skin_radius(side, np.repeat(ts[:, None], len(a), 1), np.tile(a, (len(ts), 1)), arm_all(side))
    return vm.fill_nan(r)


def tube_mesh(side, G, rows_t, outward_rows):
    """Malla de anillos; la cara de las primeras filas mira hacia fuera del eje."""
    nr, na = G.shape[:2]
    f = cs.faces(nr, na, False, True)
    v = G.reshape(-1, 3)
    first = (f < 2 * na).all(1)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    c = vm.lax_at(side, np.repeat(rows_t, na)[f[first][:, 0]])[0]
    if (fn[first] * (v[f[first]].mean(1) - c)).sum() < 0:
        f = f[:, ::-1]
    return (v, f), np.repeat(rows_t, na)


def arm_cuff(side):
    t0, t1, gap, h, nf = CUFF
    NAc = nf * 4
    a = np.linspace(-math.pi, math.pi, NAc, endpoint=False)
    wave = 0.5 + 0.5 * np.cos(nf * a)
    u = np.linspace(0, 1, 5)[:, None]
    top = t0 - 0.003 / bl.L_ARM * wave
    t = top + (t1 - top) * u
    r, c, d = vm.skin_radius(side, t, np.tile(a, (5, 1)), vm.arm_tris(side))
    r = vm.fill_nan(r)
    for _ in range(3):
        r = np.maximum(r, 0.5 * r + 0.25 * (np.roll(r, 1, 1) + np.roll(r, -1, 1)))
    R = r + gap + THICK + h * wave
    rows = [(c[k] + d[k] * R[k][:, None]) for k in range(5)]
    ti = t0 + 0.010 / bl.L_ARM * np.array([0.0, 2.0])
    ax = vm.lax_at(side, t[0])[1]
    lip = c[0] + d[0] * (R[0] - 0.001)[:, None] - ax * 0.0008
    inn = [lip, c[0] + d[0] * (R[0] - THICK)[:, None]]
    r2, c2, d2 = vm.skin_radius(side, np.full((1, NAc), ti[1]), a[None], vm.arm_tris(side))
    inn.append(c2[0] + d2[0] * (vm.fill_nan(r2)[0] + 0.003)[:, None])
    G = np.array(inn[::-1] + rows)
    v = G.reshape(-1, 3)
    f = cs.faces(len(G), NAc, False, True)
    m = (f >= 4 * NAc).all(1)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    cc = np.broadcast_to(c[3].mean(0), (m.sum(), 3))
    if (fn[m] * (v[f[m]].mean(1) - cc)).sum() < 0:
        f = f[:, ::-1]
    s = sud.SIDES[side]
    si, sw = sud.nearest_skin(v, 8, (sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == s) & ~sud.hand_like)
    return (v, f), si, sw, (a, R[-1])


def clear_body(side, ts, a, R, kd, lim):
    for _ in range(60):
        bad = kd.query(tube(side, ts, a, R).reshape(-1, 3))[0].reshape(R.shape) < 0.020
        new = np.where(bad, np.maximum(R - 0.002, lim), R)
        if np.allclose(new, R):
            break
        R = new
    for _ in range(3):
        R = np.minimum(R, 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1)) + 0.0005)
    return np.maximum(R, lim)


def sleeve(side, kd, cuff_end):
    out = []
    NAg = 48
    a = np.linspace(-math.pi, math.pi, NAg, endpoint=False)
    ts = np.r_[GLOBE[0][0], np.linspace(CUFF[1] - 0.004, T_WAIST, 18)]
    prof = PchipInterpolator(*zip(*GLOBE))
    lim = skin_r(side, ts, a) + 0.008
    up = np.clip((1.0 - ts) / 0.34, 0, 1) * np.clip((ts - 0.66) / 0.05, 0, 1)
    dn = np.clip((ts - 1.73) / 0.2, 0, 1)
    R = prof(ts)[:, None] + 0.003 * up[:, None] * np.cos(10 * a) + 0.004 * dn[:, None] * np.cos(14 * a)
    R = clear_body(side, ts, a, np.maximum(R, np.minimum(lim, R + 0.02)), kd, np.minimum(lim, R))
    end = np.interp(a, *cuff_end, period=2 * math.pi) - 0.0006         # nace justo bajo el filo del puño, sin hueco
    k = np.clip(1 - (ts - CUFF[1]) / 0.12, 0, 1)[:, None]
    R = np.where(ts[:, None] <= CUFF[1], end, np.maximum(R, end * k + R * (1 - k)))
    out.append((*tube_mesh(side, tube(side, ts, a, R), ts, 2), "mangas"))
    # volantes
    NAv = 70
    b = np.linspace(-math.pi, math.pi, NAv, endpoint=False)
    tw = np.linspace(*T_WHITE, 4)
    uw = np.linspace(0, 1, 4)[:, None]
    Rw = 0.070 + 0.031 * uw + 0.010 * uw * np.cos(12 * b + math.pi)
    lw = skin_r(side, tw, b)
    for _ in range(6):
        lw = np.maximum(lw, 0.5 * lw + 0.25 * (np.roll(lw, 1, 1) + np.roll(lw, -1, 1)))
    Rw = np.maximum(Rw, np.minimum(lw, 0.11) + 0.008 + 0.0012)
    tb = np.linspace(T_WAIST, T_BLACK, 5)
    ub = np.linspace(0, 1, 5)[:, None]
    gl = np.interp((b + math.pi) % (2 * math.pi), np.r_[a + math.pi, 2 * math.pi], np.r_[R[-1], R[-1, 0]])
    Rb = 0.062 + 0.018 * ub + 0.006 * ub * np.cos(14 * b)
    Rb[0] = gl
    over = np.array([[np.interp(t, tw, Rw[:, k], left=0) for k in range(NAv)] for t in tb])
    Rb = np.maximum(Rb, np.where(over > 0, over + 0.003, 0))
    th = np.linspace(0, math.pi, 4)[1:-1]
    wrist = skin_r(side, np.array([1.96]), b) + 0.004                      # por dentro se cierra hasta la muñeca
    ti = np.r_[tb[-1], tb[-2], tb[1], 1.96]
    Ri = np.vstack([Rb[-1:] - 0.0012, Rb[-2:-1] - 0.0018, Rb[1:2] - 0.0018, np.minimum(wrist, Rb[:1] - 0.004)])
    G = np.concatenate([tube(side, tb, b, Rb), tube(side, ti, b, Ri)])
    out.append((*tube_mesh(side, G, np.r_[tb, ti], 2), "mangas"))
    G = np.concatenate([tube(side, tw, b, Rw), tube(side, tw, b, Rw - 0.0012)[::-1]])
    out.append((*tube_mesh(side, G, np.r_[tw, tw[::-1]], 2), "volantes"))
    print("MEDIDA manga %s: globo a la piel mín %.1f mm; al cuerpo del vestido mín %.1f mm" % (
        side, 1000 * (R - lim + 0.008).min(), 1000 * kd.query(out[0][0][0])[0].min()))
    return out


# ---------------- montaje ----------------
def build():
    """Piezas: (v, f, zona, anclas en v) del tronco y la falda; y las de los brazos."""
    body, arms = [], []
    O, F, loops = bodice()
    bsh = Sheet(O, F)
    v, f, _ = edge_sheet(O, F, near_edge(O, F, 0.030) & (np.abs(O[:, 0]) > 0.10) & (O[:, 1] > 1.2) | near_edge(O, F, 0.010) & ((O[:, 1] > 1.13) | (phi_of(O) > 80)) | (O[:, 1] < 1.25) & (np.abs(phi_of(O) - 90) < 28))
    body.append((v, f, "corpino", v))
    add = lambda mesh, zone: body.append((np.asarray(mesh[0], float), mesh[1], zone, np.asarray(mesh[0], float)))
    add(collar(), "corpino")
    circ = [(0.0025 * math.cos(x), 0.0025 * math.sin(x)) for x in np.linspace(0, 2 * math.pi, 6, endpoint=False)]
    neck_loop = max(loops, key=lambda lp: O[lp, 1].mean())
    for s in (1, -1):
        lp = max((l for l in loops if abs(O[l, 0].mean()) > 0.08 and np.sign(O[l, 0].mean()) == s), key=len)
        p = relax(resample(O[lp], 0.008, True), 4, True)
        n = bsh.near(p)[1]
        add(bl.closed_tube(p + n * 0.001, relax(n, 4, True), circ), "corpino")
        q, n = inner_path(bsh, lp, 0.007, 0.009)
        q, n = bsh.near(q)
        add(bl.closed_tube(relax(q, 3, True) + n * 0.0002, n, tr.rect(-0.0004, 0.0006, 0.00125)), "corpino")
        rv, rf, base = shoulder_ruffle(bsh, lp, s)
        body.append((rv, rf, "volantes", base))
    prof = tr.rect(-0.0004, 0.0006, 0.00125)
    strip = lambda xy, s: add(tr.sweep(*bsh.flat(xy, s), prof), "corpino")
    strip(np.c_[np.zeros(12), np.linspace(1.374, 1.336, 12)], 1)
    strip(np.c_[np.zeros(44), np.linspace(1.406, 1.180, 44)], -1)
    x = np.linspace(-0.130, 0.130, 50)
    strip(np.c_[x, np.full(50, 1.1835)], -1)
    yy = np.linspace(1.257, 1.333, 24)
    og = np.r_[np.c_[table(yy, X_IN) + 0.006, yy], [[0.0, 1.341]]]
    og = np.r_[og, (og * [-1, 1])[:-1][::-1]]
    og = relax(np.c_[og, np.zeros(len(og))], 3, False)[:, :2]
    strip(og, 1)
    q, n = inner_path(bsh, neck_loop, 0.002, 0.007)
    add(bl.closed_tube(q + n * 0.0002, n, prof), "corpino")
    sO, sF, ef, eb = skirt()
    v, f, _ = edge_sheet(sO, sF, near_edge(sO, sF, 0.015) | (sO[:, 1] < 1.0))
    body.append((v, f, "falda", v))
    for m, z in skirt_trim(Sheet(sO, sF), ef, eb):
        add(m, z)
    kd = cKDTree(np.vstack([b[0] for b in body if b[2] != "volantes"]))
    for side in sud.SIDES:
        (cv, cf), si, sw, end = arm_cuff(side)
        arms.append((cv, cf, "mangas", side, si, sw))
        for (tv, tf), t, zone in sleeve(side, kd, end):
            arms.append((tv, tf, zone, side, t, None))
    return body, arms


def write(body, arms, out, pid, pack_id, pack_name, name, color, zones, ring=None):
    out.mkdir(parents=True, exist_ok=True)
    allv = np.vstack([b[0] for b in body])
    anchors = np.vstack([b[3] for b in body])
    joints, weights, targets, idx, w = vq.weights_and_shapes(anchors, hang=True)
    own = {k: d for k, d in targets.items() if k in vq.BUST}
    Vs, Fs, C, J, W, SI, SW, base = [allv], [], [], [joints], [weights], [idx], [w], 0
    for v, f, z, _ in body:
        Fs.append(np.asarray(f) + base); C.append(np.tile(zones[z], (len(v), 1))); base += len(v)
    for v, f, z, side, a1, a2 in arms:
        if a2 is not None:
            si, sw = a1, a2
            Jc, Wc = sud.blend_weights(a1, a2)
        else:
            c = vm.lax_at(side, np.minimum(a1, 1.95))[0]
            m = (sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == sud.SIDES[side]) & ~sud.hand_like
            si, sw = sud.nearest_skin(c, 8, m)
            Jc, Wc = bl.top4(vm.bell_weights(a1, side))
        Vs.append(v); Fs.append(np.asarray(f) + base); C.append(np.tile(zones[z], (len(v), 1)))
        J.append(Jc); W.append(Wc); SI.append(si); SW.append(sw); base += len(v)
    V, Fa, Ca = np.vstack(Vs), np.concatenate(Fs), np.vstack(C)
    assert np.isfinite(V).all(), "NaN"
    tg = {k: np.vstack([d, np.zeros((len(V) - len(allv), 3), np.float32)]) for k, d in own.items()}
    path = out / (pid + ".glb")
    sha = vq.write_glb(path, V, vq.vertex_normals(V, Fa), Fa, np.vstack(J), np.vstack(W), tg, pid, Ca)
    info = (pid + ".mapa", mapa.write_map(out / (pid + ".mapa"), V, np.vstack(SI), np.vstack(SW), None, None, 0.001, 0.0))
    q, _, _, n = bk.on_skin(allv)
    h = ((allv - q) * n).sum(1)
    print("MEDIDA tronco y falda a la piel: mín %.1f mm (%d vértices a menos de 1 mm)" % (h.min() * 1000, (h < 0.001).sum()))
    k = 0
    for v, f, z, _ in body:
        hh = h[k:k + len(v)]; k += len(v)
        print("  ", z, len(v), len(f), "mín %.1f mm" % (hh.min() * 1000))
    for v, f, z, side, *_ in arms:
        print("  ", side, z, len(v), len(f))
    print("MEDIDA %s: %d vértices, %d triángulos, %.2f MB + mapa %.2f MB" % (
        pid, len(V), len(Fa), path.stat().st_size / 1e6, (out / (pid + ".mapa")).stat().st_size / 1e6))
    card = tr.card(pid, name, sha, color, "ropa", "ropa_torso", ["ropa_piernas"], mapa=info)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": pack_id, "nombre": pack_name, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": [card]}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, out, zones)
    if ring:                                                                 # D6b: (arriba, segmentos)
        import fisica_pack
        card["fisica"] = [fisica_pack.anillo(allv, *ring)]                   # sin las mangas
        card["fisica"] += [fisica_pack.manga(np.vstack([a[0] for a in arms if a[3] == side]), side, sud.joint_pos)
                           for side in sud.SIDES]                            # D6d: las mangas, desde el codo
    (out / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (out / (pid + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    write(*build(), OUT, PID, "claude_vestido_mangas_2", "Vestido blanco y negro (pruebas)", NAME, [0.90, 0.89, 0.91], ZONES, RING)
