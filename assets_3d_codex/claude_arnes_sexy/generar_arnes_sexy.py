"""Top corto de rejilla, braguita de talle alto y arnés de tiras con ligas (ficha: planos/fichas/arnes_sexy.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_arnes_sexy.py [--ref CARPETA]
Escribe godot/packs/claude_arnes_sexy/: tres piezas, cada una con su mapa del cuerpo.
Con --ref escribe además en CARPETA cada pieza sin mapa (formas horneadas) para comparar_mapa.
- Top (ranura «ropa_torso»): rejilla de rombos (paso 2 cm, hilo de 3 mm) hecha celda a celda sobre una superficie
  base (la piel recortada y separada; tensa del pecho al bajo) en coordenadas (h, s): h alrededor (periódica, sin
  costura) y s desde el bajo. Mangas aparte con su costura en la sisa. Ribetes de cuello, mangas y bajo: hojas de la
  piel con canto redondo (como la pretina del short de cuero).
- Braguita (ranura «ropa_piernas»): como el bikini y el bodysuit arnés (ct.sheet): piel separada y tensa que baja a la
  piel en los bordes (no se abre hacia la pierna); entrepierna de hilo; puente del short en el surco; cordón en los cantos.
- Arnés (ranura «accesorio»): dos bandas tensas, V bajo el top, tiras delante y detrás hasta las ligas (tensas: no
  entran en la ingle ni bajo el glúteo), ligas al muslo y pespuntes.
Zonas (COLOR_0): top (0,0,0) rejilla, r ribetes; braguita (0,0,0) tela, r cantos; arnés (0,0,0) tiras, r bandas,
g ligas, r+g pespuntes.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import ConvexHull, cKDTree

HERE = Path(__file__).parent
for d in ("claude_short_cuero", "claude_traje_sexy_neos"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_short_cuero as sc
import generar_traje_sexy_neos as ns


tt, lm, v3, v2, bl, sud, tr, bk, ct = sc.tt, sc.lm, sc.v3, sc.v2, sc.bl, sc.sud, sc.tr, sc.bk, sc.ct
cs = sc.tt.cs
P0, F0, unit, smooth = sc.P0, sc.F0, sc.unit, sc.smooth
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_arnes_sexy"
ns.OUT = OUT                                       # write_piece escribe aquí
PACK_ID, PACK_NAME = "claude_arnes_sexy", "Arnés: top de rejilla, braguita y tiras (pruebas)"
Z_TOP = {"rejilla": (0, 0, 0, 1), "ribetes": (1, 0, 0, 1)}
Z_BRIEF = {"tela": (0, 0, 0, 1), "cantos": (1, 0, 0, 1)}
Z_HARN = {"tiras": (0, 0, 0, 1), "bandas": (1, 0, 0, 1), "ligas": (0, 1, 0, 1), "pespuntes": (1, 1, 0, 1)}
Z0 = 0.025
# top
GAP_TOP, GAP_SLEEVE = 0.0020, 0.0040
CELL, THREAD, MESH_T = 0.020, 0.003, 0.0012
NECK = [(0, 1.380, 0.060), (30, 1.386, 0.064), (60, 1.398, 0.070), (90, 1.408, 0.078), (120, 1.412, 0.074),
        (150, 1.411, 0.066), (180, 1.410, 0.062)]                       # canto del cuello (φ, y, r)
NECK_W, NECK_OUT, RIB_T = 0.010, 0.0045, 0.0025
HEM_PHI, HEM_BOT = [0, 45, 90, 135, 180], [1.142, 1.143, 1.144, 1.145, 1.146]
HEM_W, HEM_OUT = 0.016, 0.0065
SISA = [(1.232, 0.155), (1.255, 0.152), (1.300, 0.141), (1.330, 0.150), (1.388, 0.165)]   # (y, |x|)
SLEEVE_T, SLEEVE_TOP_T, SLEEVE_OUT = 0.50, 0.442, 0.0075
BUST = (1.158, 0.120)                              # tensa: del pecho al canto de arriba del bajo, |x| ≤ 0,120
UNDER = 0.004                                      # la rejilla entra bajo los ribetes
# braguita (y, |x|) de abajo arriba
BR_F = [(0.778, 0.008), (0.786, 0.020), (0.800, 0.033), (0.825, 0.048), (0.855, 0.065), (0.890, 0.085), (0.925, 0.105),
        (0.955, 0.125), (0.975, 0.140), (1.05, 0.30)]
BR_B = [(0.778, 0.008), (0.785, 0.030), (0.800, 0.055), (0.825, 0.080), (0.860, 0.100), (0.900, 0.120), (0.940, 0.135),
        (0.975, 0.140), (1.05, 0.30)]
BR_TOP = [(0, 1.027), (45, 1.028), (90, 1.030), (180, 1.030)]
GAP_BR = 0.0025
# arnés
BANDS = (1.100, 1.055)
BAND_W, STRAP_T, V_W, STRAP_W, LIGA_W = 0.016, 0.002, 0.014, 0.013, 0.016
GAP_H = 0.0015
V_TOP, V_TIP = (0.084, 1.156), (0.0, 1.104)
STRAPS = {"delante": (33, (0.082, 0.900), 345), "detrás": (150, (0.070, 0.880), 200)}
LIGA_Y = 0.660
LEG_C = [(0.640, 0.115, 0.048), (0.660, 0.113, 0.047), (0.685, 0.1095, 0.045), (0.72, 0.105, 0.043), (0.75, 0.101, 0.038)]
STITCH_W = 0.0007
sc.LEG_C = LEG_C
sc.TRUNK_TRIS = sc.tris(sc.TRUNK_T & (P0[:, 1] > 0.60) & (P0[:, 1] < 1.50))   # el tronco entero


def phi(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - Z0))


def neck_y(f):
    return np.interp(f, [r[0] for r in NECK], [r[1] for r in NECK])


def hem_bot(f):
    return np.interp(f, HEM_PHI, HEM_BOT)


def x_sisa(y):
    return np.interp(y, *zip(*SISA))


def arm_v(V):
    return np.maximum(V[:, 4], V[:, 5]) > 0.5


def offset(V, gap):
    q, _, _, n = bk.on_skin(V)
    return bk.push_out(q + n * gap, gap)


# ---------------- top: superficies base ----------------
def cut_torso(V):
    p = V[:, :3]
    f, y = phi(p), p[:, 1]
    return np.maximum.reduce([hem_bot(f) - y, y - neck_y(f), np.abs(p[:, 0]) - x_sisa(y), np.where(arm_v(V), 1.0, -1.0)])


def tense_front(O):
    """Bajo el pecho la superficie va recta del punto más saliente de su columna al canto de arriba del bajo."""
    x, y = np.abs(O[:, 0]), O[:, 1]
    front = (O[:, 2] > 0.05) & (x < BUST[1]) & (y > BUST[0] - 0.003) & (y < 1.26)
    O = O.copy()
    cols = np.round(O[:, 0] / 0.004).astype(int)
    for b in np.unique(cols[front]):
        i = np.where(front & (cols == b))[0]
        pk = i[np.argmax(O[i, 2])]
        y0 = BUST[0]                                 # canto de arriba del ribete del bajo
        lo = i[np.argmin(np.abs(y[i] - y0))]
        z0 = O[lo, 2] + (HEM_OUT - RIB_T - GAP_TOP)  # al nivel de la cara de dentro del ribete
        if y[pk] <= y0 + 0.005:
            continue
        seg = i[(y[i] < y[pk]) & (y[i] > y0)]
        zl = z0 + (O[pk, 2] - z0) * (y[seg] - y0) / (y[pk] - y0)
        O[seg, 2] = np.maximum(O[seg, 2], zl)
    return O


def torso_base():
    V, F, loops = ct.cut_skin([cut_torso], (1.10, 1.46), refine=1)
    O = tense_front(offset(V, GAP_TOP))
    return O, F, loops


def sleeve_cut(side):
    s = sud.SIDES[side]
    end = ct.sleeve(side, SLEEVE_T)

    def f(V):
        p = V[:, :3]
        other = np.where(np.sign(p[:, 0]) != s, 1.0, -1.0)
        return np.maximum.reduce([x_sisa(p[:, 1]) - np.abs(p[:, 0]), end(V), other])
    return f


def sleeve_base(side):
    V, F, loops = ct.cut_skin([sleeve_cut(side)], (1.10, 1.46), refine=1)
    return offset(V, GAP_SLEEVE), F, loops


# ---------------- top: coordenadas (h, s) y rejilla ----------------
def geodesic(O, F, src):
    E = np.unique(np.sort(np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]], 1), axis=0)   # cada arista una vez (coo suma)
    w = np.linalg.norm(O[E[:, 0]] - O[E[:, 1]], axis=1)
    G = coo_matrix((np.r_[w, w], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(len(O), len(O))).tocsr()
    d = dijkstra(G, indices=src, min_only=True)
    adj, deg = sud.laplacian(F, len(O))
    free = np.ones(len(O), bool)
    free[src] = False
    for _ in range(20):                              # sin los dientes de Dijkstra
        d[free] = (0.5 * d + 0.5 * (adj @ d) / deg)[free]
    return d


class Param:
    """Superficie base con coordenadas (h, s) por vértice; h periódica de periodo P."""
    def __init__(self, O, F, h, s, P, fields):
        self.O, self.F, self.P = O, F, P
        self.N = sud.vertex_normals(O, F)
        H = h[F]
        wrap = (H.max(1) - H.min(1)) > P / 2         # triángulos que cruzan la costura de h: se duplican
        Hs = np.where(H < 0, H + P, H)
        self.uv = np.r_[np.stack([H, s[F]], -1)[~wrap], np.stack([Hs, s[F]], -1)[wrap],
                        np.stack([Hs - P, s[F]], -1)[wrap]]
        self.tri = np.r_[F[~wrap], F[wrap], F[wrap]]
        self.fields = fields
        self.kd = cKDTree(self.uv.mean(1))

    def locate(self, uv, k=16):
        c = self.kd.query(uv, k=k)[1]
        T = self.uv[c]
        e1, e2, r = T[:, :, 1] - T[:, :, 0], T[:, :, 2] - T[:, :, 0], uv[:, None] - T[:, :, 0]
        den = e1[..., 0] * e2[..., 1] - e1[..., 1] * e2[..., 0]
        den = np.where(np.abs(den) < 1e-14, 1e-14, den)
        b1 = (r[..., 0] * e2[..., 1] - r[..., 1] * e2[..., 0]) / den
        b2 = (e1[..., 0] * r[..., 1] - e1[..., 1] * r[..., 0]) / den
        B = np.stack([1 - b1 - b2, b1, b2], -1)
        j = B.min(-1).argmax(1)                      # el que lo contiene (o el más cercano, extrapolado)
        i = np.arange(len(uv))
        return self.tri[c[i, j]], B[i, j]

    def map(self, uv, height):
        f, b = self.locate(uv)
        p = (self.O[f] * b[..., None]).sum(1)
        n = unit((self.N[f] * b[..., None]).sum(1))
        vals = [(fl[f] * b).sum(1) for fl in self.fields]
        return p + n * height[:, None], vals, b.min(1)


def lattice(P, s0, s1):
    """Rejilla de rombos en (h, s): nudos (i, j)·CELL/2 con i + j par; cada celda (i + j impar), hilo alrededor de un
    hueco y su pared. Devuelve uv, altura (MESH_T arriba, 0 al pie de la pared) y caras."""
    half = CELL / 2
    ni = int(round(P / half))
    j0, j1 = int(math.floor(s0 / half)) - 1, int(math.ceil(s1 / half)) + 1
    node = {}
    uv, hgt, F = [], [], []

    def nid(i, j):
        key = (i % ni, j)
        if key not in node:
            node[key] = len(uv)
            uv.append(((i % ni) * half - P / 2, j * half)); hgt.append(MESH_T)
        return node[key]

    k = half - THREAD / 2 * math.sqrt(2)             # media diagonal del hueco
    for j in range(j0, j1 + 1):
        for i in range(ni):
            if (i + j) % 2 == 0:
                continue
            c = np.array([i * half - P / 2, j * half])
            corners = [nid(i + 1, j), nid(i, j + 1), nid(i - 1, j), nid(i, j - 1)]
            dirs = [(1, 0), (0, 1), (-1, 0), (0, -1)]
            top = []
            for dx, dy in dirs:
                top.append(len(uv)); uv.append((c[0] + dx * k, c[1] + dy * k)); hgt.append(MESH_T)
            bot = []
            for dx, dy in dirs:
                bot.append(len(uv)); uv.append((c[0] + dx * k, c[1] + dy * k)); hgt.append(0.0)
            for m in range(4):
                a, b = m, (m + 1) % 4
                F += [(corners[a], corners[b], top[b]), (corners[a], top[b], top[a])]
                F += [(top[a], top[b], bot[b]), (top[a], bot[b], bot[a])]
    uv = np.array(uv)
    uv[:, 0] = (uv[:, 0] + P / 2) % P - P / 2        # dentro de [-P/2, P/2)
    return uv, np.array(hgt), np.array(F)


def net(param, s_range, keep_field):
    uv, hgt, F = lattice(param.P, *s_range)
    V, vals, bmin = param.map(uv, hgt)
    f = keep_field(uv, vals)
    f = np.where(bmin < -0.05, np.maximum(f, 0.002), f)  # fuera de la superficie (extrapolado): fuera
    V, F = tr.clip(V, F, f)
    V, F = bk._compact(V, F)
    q, n = v2.Sheet(param.O, param.F).on(V)          # los cortes, de vuelta sobre la superficie base
    h = np.clip(((V - q) * n).sum(1), 0, MESH_T)
    return q + n * h[:, None], F


def torso_net(O, F, loops):
    ys = [O[lp, 1].mean() for lp in loops]
    hem = loops[int(np.argmin(ys))]
    neck = [lp for lp in loops if O[lp, 1].mean() > 1.37 and np.abs(O[lp, 0]).mean() < 0.06]
    sisa = [lp for lp in loops if lp is not hem and not any(lp is n_ for n_ in neck)]
    s = geodesic(O, F, hem) - HEM_W
    d_neck = geodesic(O, F, np.concatenate(neck))
    d_sisa = geodesic(O, F, np.concatenate(sisa))
    q, _, _, _ = bk.on_skin(O)
    girth = 2 * np.pi * 0.13
    N = int(round(girth / CELL))
    P = N * CELL
    a = np.degrees(np.arctan2(O[:, 0], O[:, 2] - Z0))
    h = a / 360 * P
    par = Param(O, F, h, s, P, [s, d_neck, d_sisa])
    field = lambda uv, v: np.maximum.reduce([-v[0] - UNDER, (NECK_W - UNDER) - v[1], -v[2]])
    V, Fn = net(par, (-0.01, s.max() + 0.01), field)
    print("MEDIDA rejilla del tronco: %d celdas alrededor (paso %.1f mm), %d vértices" % (N, 1000 * P / N, len(V)))
    return V, Fn


def sleeve_net(side, O, F, loops):
    a = sud.ARM[side]
    d = unit(a["lower"] - a["upper"])
    L = np.linalg.norm(a["lower"] - a["upper"])
    end = a["upper"] + d * L * SLEEVE_T
    s = (end - O) @ d                                # desde el canto de la manga hacia el hombro
    ref = unit(np.array([0, 0, 1.0]) - d * d[2])
    side_v = np.cross(d, ref)
    r = O - a["upper"]
    psi = np.degrees(np.arctan2(r @ side_v, r @ ref))
    girth = 2 * np.pi * 0.060
    N = int(round(girth / CELL))
    P = N * CELL
    hem = min(loops, key=lambda lp: s[lp].mean())
    sisa = [lp for lp in loops if lp is not hem]
    d_sisa = geodesic(O, F, np.concatenate(sisa))
    par = Param(O, F, psi / 360 * P, s, P, [s, d_sisa])
    rib = (SLEEVE_T - SLEEVE_TOP_T) * L
    field = lambda uv, v: np.maximum(rib - UNDER - v[0], -v[1])
    V, Fn = net(par, (0, s.max() + 0.01), field)
    print("MEDIDA rejilla de la manga %s: %d celdas alrededor, %d vértices" % (side, N, len(V)))
    return V, Fn


# ---------------- top: ribetes y costura ----------------
def near_loop(O, loop, d):
    return cKDTree(O[loop]).query(O)[0] < d


def ring_band(ring, w, a_out, K):
    """Ribete cerrado que abraza el canto: ring(b) → piel (q, n) de K puntos a b del canto (b hacia la prenda).
    Sección: cara de fuera a a_out, RIB_T de grueso, cantos redondos; anillo entero (sin trozos)."""
    r = RIB_T / 2
    a_mid = a_out - r
    prof = [(b, a_out) for b in np.linspace(r, w - r, 3)]
    prof += [(w - r + r * math.cos(t), a_mid + r * math.sin(t)) for t in np.radians([45, -45])]
    prof += [(b, a_out - RIB_T) for b in np.linspace(w - r, r, 3)]
    prof += [(r + r * math.cos(t), a_mid + r * math.sin(t)) for t in np.radians([-135, 135])]
    cache = {}
    G = np.zeros((len(prof), K, 3))
    for m, (b, a) in enumerate(prof):
        key = round(b, 6)
        if key not in cache:
            cache[key] = ring(b)
        q, n = cache[key]
        G[m] = q + n * a
    M = len(prof)
    i, j = np.meshgrid(np.arange(M), np.arange(K), indexing="ij")
    a0, b0 = i * K + j, i * K + (j + 1) % K
    c0, d0 = ((i + 1) % M) * K + j, ((i + 1) % M) * K + (j + 1) % K
    F = np.r_[np.stack([a0, c0, b0], -1).reshape(-1, 3), np.stack([b0, c0, d0], -1).reshape(-1, 3)]
    return cs.orient_closed(G.reshape(-1, 3), F)


def ribs():
    out = []
    f = np.linspace(-180, 180, 57)[:-1]

    def neck(b):                                     # rayos desde el eje del cuello, el primer corte
        y = neck_y(np.abs(f)) - b
        a = np.radians(f)
        return sc.hit(np.c_[np.zeros(len(f)), y, np.full(len(f), Z0)], np.c_[np.sin(a), np.zeros(len(f)), np.cos(a)],
                      sc.TRUNK_TRIS)
    out.append(ring_band(neck, NECK_W, NECK_OUT, len(f)))
    fh = np.linspace(-180, 180, 81)[:-1]
    out.append(ring_band(lambda b: sc.trunk_at(fh, hem_bot(np.abs(fh)) + b), HEM_W, HEM_OUT, len(fh)))
    for side, sg in sud.SIDES.items():
        a = sud.ARM[side]
        d = unit(a["lower"] - a["upper"])
        L = np.linalg.norm(a["lower"] - a["upper"])
        ref = unit(np.array([0, 0, 1.0]) - d * d[2])
        sv = np.cross(d, ref)
        T = sc.tris((sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == sg) & ~sud.hand_like)
        ps = np.radians(np.linspace(0, 360, 49)[:-1])
        dirs = np.outer(np.cos(ps), ref) + np.outer(np.sin(ps), sv)

        def arm_ring(b, a=a, d=d, L=L, T=T, dirs=dirs):
            o = a["upper"] + d * (L * SLEEVE_T - b)
            return sc.hit(np.tile(o, (len(dirs), 1)), dirs, T)
        out.append(ring_band(arm_ring, (SLEEVE_T - SLEEVE_TOP_T) * L, SLEEVE_OUT, len(dirs)))
    return out


def sisa_seams(O, loops):
    """Costura en la sisa: tira de 4 mm sobre la rejilla."""
    out = []
    for lp in loops:
        if O[lp, 1].mean() < 1.20 or np.abs(O[lp, 0]).mean() < 0.08:
            continue
        q, _, _, n = bk.on_skin(v3.smooth_path(O[lp], 0.004, 4, 0.3))
        out.append(bl.closed_tube(q + n * (GAP_TOP + MESH_T + 0.0010), n, sc.strap_prof(0.004, 0.0010, 6)))
    return out


# ---------------- braguita ----------------
def brief_keep(V):
    p = V[:, :3]
    top = p[:, 1] - np.interp(phi(p), *zip(*BR_TOP))
    leg = ct.bottom(BR_F, BR_B, top=1.05, leg_max=0.40, y_low=0.770)(V)
    arm = np.where(arm_v(V), 0.02, -1.0)
    return -np.max([top, leg, arm], 0)


def brief():
    """Como el bikini y el bodysuit arnés (ct.sheet): la piel separada, tensa, y en los bordes baja hasta la piel (no
    se abre hacia la pierna)."""
    O, F, loops, si, sw = ct.sheet([lambda V: -brief_keep(V)], (0.74, 1.06), gap=GAP_BR)
    O = sc.bridge(O)                                 # en el surco, el puente del short (con cadera grande no entra)
    si, sw = lm.cloth_anchors(O, GAP_BR)             # colgada de los dos glúteos
    cloth, sheet = sc.tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    parts = [(O, F, "tela", (si, sw), True, None)]
    for lp in loops:
        p = sheet.on(v3.smooth_path(O[lp], 0.008, 6, 0.5))[0]
        n, sd = tt.edge_frame(sheet, p)
        n = n * np.sign((n * bk.on_skin(p)[3]).sum(1, keepdims=True))
        p = sheet.on(p + sd * 0.0015)[0] + n * 0.0003    # sobre la tela, sin bajar del canto (que toca la piel)
        v, f = tt.band(p, n, sd, 0.0030, 0.0010, 0.0002, True, 4)
        v = bk.push_out(np.asarray(v, float), 0.0008)   # en la entrepierna y la ingle, curvas, no se mete
        parts.append(ns.anchored((v, f), "cantos", skin_anchor))     # su triángulo de piel (en la ingle, con músculo)
    return parts, O, F


# ---------------- arnés ----------------
def hull_ring(y, n=56, gap=GAP_H + STRAP_T / 2):
    """Anillo tenso alrededor del tronco a la altura y: envolvente convexa de la rodaja (no entra en el surco de la
    espalda), a gap de la piel."""
    a = np.radians(np.linspace(-180, 180, n + 1)[:-1])
    q, _ = sc.trunk_at(np.degrees(a), np.full(n, y))
    xz = q[:, [0, 2]]
    c = xz.mean(0)
    hull = xz[ConvexHull(xz).vertices]
    ang = np.arctan2(hull[:, 0] - c[0], hull[:, 1] - c[1])
    o = np.argsort(ang)
    r_h = np.interp(a, ang[o], np.linalg.norm(hull - c, axis=1)[o], period=2 * np.pi)
    r = np.maximum(r_h, np.linalg.norm(xz - c, axis=1))
    p = np.c_[c[0] + r * np.sin(a), np.full(n, y), c[1] + r * np.cos(a)]
    t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    nrm = unit(np.cross(t, [0, 1.0, 0]))
    nrm *= np.sign((nrm * np.c_[np.sin(a), np.zeros(n), np.cos(a)]).sum(1, keepdims=True))
    up = np.max([((push_skin(p + [0, dy, 0], nrm, gap) - p - [0, dy, 0]) * nrm).sum(1) for dy in (-BAND_W / 2, 0, BAND_W / 2)], 0)
    return p + nrm * np.maximum(up, 0)[:, None], nrm         # tampoco los cantos tocan la piel


def push_skin(p, n, gap):
    """Saca los puntos hasta gap sobre la piel, por la dirección n."""
    for _ in range(4):
        q, _, _, sn = bk.on_skin(p)
        h = ((p - q) * sn).sum(1)
        p = p + n * (np.maximum(gap - h, 0) / np.maximum((n * sn).sum(1), 0.3))[:, None]
    return p


def push_mesh(p, n, O, N, gap, lat_max=0.004):
    """Saca los puntos hasta gap sobre otra superficie (O, N), por n, solo donde la tienen debajo (cerca)."""
    tree = cKDTree(O)
    for _ in range(3):
        d, i = tree.query(p)
        h = ((p - O[i]) * N[i]).sum(1)
        lat = np.linalg.norm((p - O[i]) - N[i] * h[:, None], axis=1)
        under = lat < lat_max
        p = p + n * (np.where(under, np.maximum(gap - h, 0), 0))[:, None]
    return p


def stitches(p, n, w, closed, trim=0.003):
    """Dos pespuntes a 2 mm de los cantos de una tira (camino p, normal n, ancho w)."""
    t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0)) if closed else unit(np.gradient(p, axis=0))
    b = unit(np.cross(t, n))
    if not closed:
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        k = (L > trim) & (L < L[-1] - trim)
        p, n, b = p[k], n[k], b[k]
    out = []
    for sgn in (1, -1):
        q = p + b * sgn * (w / 2 - 0.002) + n * (STRAP_T / 2 + 0.0001)
        out.append(bl.closed_tube(q, n, sc.tri(STITCH_W, 0.0004)) if closed else tr.sweep(q, n, sc.tri(STITCH_W, 0.0004)))
    return out


def strap(p, n, w, closed=False):
    prof = sc.strap_prof(w, STRAP_T, 8)
    return bl.closed_tube(p, n, prof) if closed else tr.sweep(p, n, prof)


def front_surface(xy, s):
    """Piel vista de delante (s = 1) o de detrás (s = -1) en los puntos (x, y): rayos en z."""
    xy = np.asarray(xy, float)
    o = np.c_[xy, np.full(len(xy), s * 0.5)]
    T = np.r_[sc.TRUNK_TRIS, sc.LEG_TRIS[1], sc.LEG_TRIS[-1]]
    q, n = sc.hit(o, np.tile([0, 0, -float(s)], (len(xy), 1)), T)
    return q, n


def taut(q, s):
    """Tensa la línea vista de lado: envolvente convexa de z (hacia fuera) a lo largo de su recorrido."""
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q[:, :2], axis=0), axis=1))]
    z = s * q[:, 2]
    pts = np.c_[L, z]
    hull = ConvexHull(np.r_[pts, [[L[0], z.min() - 1], [L[-1], z.min() - 1]]])
    v = sorted(set(hull.vertices) - {len(pts), len(pts) + 1})
    zt = np.interp(L, L[v], z[v])
    q = q.copy()
    q[:, 2] = s * np.maximum(z, zt)
    return q


def harness(brief_O, brief_F):
    parts = []
    trunk = sc.TRUNK_T
    BN = sud.vertex_normals(brief_O, brief_F)
    band_meshes = []
    for y in BANDS:
        p, n = hull_ring(y)
        m = strap(p, n, BAND_W, True)
        band_meshes.append((p, n))
        parts.append((m, "bandas"))
        parts += [(s_, "pespuntes") for s_ in stitches(p, n, BAND_W, True)]
    band_O = np.concatenate([b[0] for b in band_meshes])
    band_N = np.concatenate([b[1] for b in band_meshes])

    def lift(p, n):
        p = push_skin(p, n, GAP_H + STRAP_T / 2)
        p = push_mesh(p, n, brief_O, BN, 0.0010 + STRAP_T / 2)
        p = push_mesh(p, n, band_O, band_N, STRAP_T + 0.0005, BAND_W / 2 + 0.003)   # sobre las bandas
        return p
    for sg in (1, -1):
        # V
        g = np.linspace(0, 1, 30)[:, None]
        xy = np.array([sg * V_TOP[0], V_TOP[1]]) * (1 - g) + np.array([sg * V_TIP[0], V_TIP[1]]) * g
        q, n = front_surface(xy, 1)
        p = lift(q + n * (GAP_H + STRAP_T / 2), n)
        m = strap(p, n, V_W)
        v, f = tr.clip(np.asarray(m[0], float), np.asarray(m[1]), -sg * np.asarray(m[0])[:, 0])   # inglete en x = 0
        parts.append(((v, f), "tiras"))
        parts += [(s_, "pespuntes") for s_ in stitches(p, n, V_W, False)]
        # tiras de delante y de detrás
        for name, (f_top, mid, th) in STRAPS.items():
            zs = 1 if name == "delante" else -1
            a, _ = sc.trunk_at(np.array([sg * float(f_top)]), np.array([BANDS[0] + BAND_W / 2]))
            b, _ = sc.leg_at(np.array([float(th)]), np.array([LIGA_Y - LIGA_W / 2]), sg)
            ctrl = np.array([a[0, :2], [sg * mid[0], mid[1]], b[0, :2]])
            xy = tt.curve(ctrl, 45)
            q, n = front_surface(xy, zs)
            q = taut(q, zs)
            n = unit(v2.relax(n, 6, False))
            p = lift(q + n * (GAP_H + STRAP_T / 2), n)
            parts.append((strap(p, n, STRAP_W), "tiras"))
            parts += [(s_, "pespuntes") for s_ in stitches(p, n, STRAP_W, False)]
        # liga
        th = np.linspace(0, 360, 57)[:-1]
        q, n = sc.leg_at(th, np.full(len(th), LIGA_Y), sg)
        p = q + n * (GAP_H + STRAP_T / 2)
        parts.append((strap(p, n, LIGA_W, True), "ligas"))
        parts += [(s_, "pespuntes") for s_ in stitches(p, n, LIGA_W, True)]
    return parts


# ---------------- comprobaciones y escritura ----------------
def check(label, parts):
    I = np.concatenate([ct.pad8(p[3][0]) for p in parts])
    W = np.concatenate([ct.pad8(p[3][1]) for p in parts])
    V = np.concatenate([p[0] for p in parts])
    H = ((V - (P0[I] * W[..., None]).sum(1)) * bk.normal_at(bk.SKIN_N, I, W)).sum(1)
    sc.heights(label, V, I, W, H, np.ones(len(V), bool))
    return V, I, W, H


def reference(ref, pid, parts, zones):
    V, I, W, H = check(pid, parts)
    ref.mkdir(parents=True, exist_ok=True)
    bk.OUT = ref
    Z = np.concatenate([np.tile(zones[p[2]], (len(p[0]), 1)) for p in parts])
    Fs, base = [], 0
    for p in parts:
        Fs.append(np.asarray(p[1]) + base)
        base += len(p[0])
    bk.write(V, np.concatenate(Fs), Z, I, W, H, pid, np.full(len(V), ns.MIN_MOVE), own=None)


def skin_anchor(v):
    _, si, sw, _ = bk.on_skin(v)
    return si, sw


def main():
    ref = Path(sys.argv[sys.argv.index("--ref") + 1]) if "--ref" in sys.argv else None
    # top
    O, F, loops = torso_base()
    top = []
    v, f = torso_net(O, F, loops)
    top.append(ns.anchored((v, f), "rejilla", lambda x: lm.cloth_anchors(x, GAP_TOP + MESH_T)))
    for m in sisa_seams(O, loops):
        top.append(ns.anchored(m, "rejilla", skin_anchor))
    for side in sud.SIDES:
        Os, Fs, ls = sleeve_base(side)
        v, f = sleeve_net(side, Os, Fs, ls)
        top.append(ns.anchored((v, f), "rejilla", skin_anchor))      # su triángulo de piel: crece con el brazo
    for m in ribs():
        top.append(ns.anchored(m, "ribetes", skin_anchor))
    # braguita
    brief_parts, bO, bF = brief()
    # arnés
    harn = [ns.anchored(m, z, lambda x: lm.cloth_anchors(x, GAP_H + STRAP_T)) for m, z in harness(bO, bF)]
    cards = []
    for pid, name, color, zones, ranura, parts in (
            ("top_rejilla", "Top corto de rejilla", [0.09, 0.09, 0.09], Z_TOP, "ropa_torso", top),
            ("braguita_arnes", "Braguita negra de talle alto", [0.08, 0.08, 0.08], Z_BRIEF, "ropa_piernas", brief_parts),
            ("arnes_tiras", "Arnés de tiras con ligas", [0.08, 0.08, 0.08], Z_HARN, "accesorio", harn)):
        for zone in zones:
            print("   %-14s %-9s %6d vértices" % (pid, zone, sum(len(p[0]) for p in parts if p[2] == zone)))
        cards.append(ns.write_piece(parts, pid, name, color, zones, ranura, []))
        check(pid, parts)
        if ref:
            reference(ref, pid, parts, zones)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": PACK_ID, "nombre": PACK_NAME, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, {"top_rejilla": Z_TOP, "braguita_arnes": Z_BRIEF, "arnes_tiras": Z_HARN})
    for card in pack["piezas"]:                                              # D22b: tiras ceñidas, sin suavizar
        if card["id"] == "arnes_tiras":
            card["holgura"] = False
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
