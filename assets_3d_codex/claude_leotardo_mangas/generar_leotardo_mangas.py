"""Leotardo blanco de cuello negro con mangas sueltas de gasa (ficha: planos/fichas/leotardo_mangas.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_leotardo_mangas.py
Escribe godot/packs/claude_leotardo_mangas/: una sola pieza (ranura «ropa_torso», cubre «ropa_piernas») con mapa del cuerpo.
- Cuerpo: piel recortada y separada 2,5 mm (sisas hondas, pierna alta, espalda cerrada), con cordón en los cantos,
  pespuntes a trazos, costuras y arrugas en relieve. Cuello inclinado con forro.
- Mangas: goma fruncida y campana de dos paños (generatrices de la cinta a la arista del brazo), apartada de la piel del
  brazo y la mano (clear_arm) y colgada de la piel del brazo con su altura (sigue al brazo si engorda); abierta por dentro entre
  dos cintas. Pesos por t. D6d: «fisica», una cadena por manga desde el codo (herramientas/fisica_pack.py).
Zonas (COLOR_0): (0,0,0) tela, r gasa, g cinta, b cuello, r+g forro, r+b costuras.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator, RegularGridInterpolator
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_vestido_mangas_4", "claude_traje_futurista"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_vestido_mangas_4 as v4
import generar_traje_futurista as tf

v3, v2, vm, vq, bl, cs, sud, tr, bk, ct = v4.v3, v4.v2, v4.vm, v4.v2.vq, v4.bl, v4.cs, v4.sud, v4.tr, v4.v2.bk, v4.v2.ct
P0, unit, smooth, table = v4.P0, v4.unit, v4.smooth, v4.table
mapa = v2.mapa
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_leotardo_mangas"
PID, NAME = "leotardo_mangas", "Leotardo blanco con mangas sueltas"
ZONES = {"tela": (0, 0, 0, 1), "gasa": (1, 0, 0, 1), "cinta": (0, 1, 0, 1), "cuello": (0, 0, 1, 1), "forro": (1, 1, 0, 1),
         "costuras": (1, 0, 1, 1)}
Z0, GAP = 0.025, 0.0025
MIN_MOVE = 0.0005
# sisa: delante y detrás (y, |x|) y, por debajo, por ángulo (y, φ)
ARM_F = [(1.237, 0.156), (1.261, 0.152), (1.284, 0.143), (1.307, 0.128), (1.330, 0.111), (1.352, 0.093), (1.376, 0.076),
         (1.401, 0.066), (1.430, 0.060)]
ARM_B = [(1.247, 0.158), (1.261, 0.155), (1.284, 0.141), (1.307, 0.127), (1.330, 0.116), (1.352, 0.104), (1.376, 0.092),
         (1.401, 0.075), (1.418, 0.070), (1.440, 0.066)]
PHI_F = [(1.141, 94), (1.150, 88), (1.165, 83), (1.191, 79), (1.214, 77), (1.237, 76), (1.26, 75)]
PHI_B = [(1.141, 94), (1.150, 99), (1.165, 104), (1.191, 108), (1.220, 112), (1.247, 118), (1.26, 120)]
LEG_F = [(0.772, 0.019), (0.792, 0.029), (0.821, 0.040), (0.849, 0.050), (0.878, 0.062), (0.907, 0.076), (0.936, 0.097),
         (0.953, 0.107), (0.962, 0.121), (0.972, 0.143), (0.976, 0.160)]
LEG_B = [(0.772, 0.020), (0.784, 0.038), (0.801, 0.057), (0.818, 0.070), (0.852, 0.093), (0.886, 0.113), (0.920, 0.129),
         (0.937, 0.136), (0.955, 0.140), (0.972, 0.146), (0.976, 0.160)]
PRIN_F = [(0.962, 0.104), (0.980, 0.099), (1.010, 0.092), (1.040, 0.086), (1.080, 0.082), (1.120, 0.083), (1.150, 0.086),
          (1.180, 0.089)]
PRIN_B = [(1.060, 0.078), (1.095, 0.084), (1.130, 0.094), (1.165, 0.106), (1.200, 0.122), (1.235, 0.143)]
WRINK = [((0.082, 1.085), (0.040, 1.055)), ((0.085, 1.055), (0.030, 1.040)), ((0.090, 1.025), (0.055, 1.050))]
# cuello por φ: y abajo, y arriba, radio abajo y arriba
NK = [(0, 1.383, 1.420, 0.050, 0.061), (30, 1.387, 1.424, 0.053, 0.058), (60, 1.396, 1.434, 0.058, 0.058),
      (90, 1.407, 1.446, 0.073, 0.062), (120, 1.416, 1.455, 0.075, 0.061), (150, 1.422, 1.460, 0.063, 0.056),
      (180, 1.424, 1.462, 0.057, 0.052)]
# manga
T0, T1, T_END = 0.300, 0.375, 2.24
TAPE = np.array([[0.181, 1.221, 0.020], [0.188, 1.109, 0.028], [0.197, 0.996, 0.036], [0.209, 0.884, 0.044],
                 [0.225, 0.771, 0.052], [0.241, 0.659, 0.060]])
Q_W = [0, 0.15, 0.30, 0.50, 0.70, 0.85, 1]
W_TAB = [[0.008, 0.028, 0.046, 0.058, 0.050, 0.030, 0], [0.014, 0.040, 0.060, 0.072, 0.066, 0.050, 0],
         [0.020, 0.054, 0.078, 0.090, 0.080, 0.058, 0], [0.027, 0.066, 0.094, 0.110, 0.096, 0.066, 0],
         [0.033, 0.078, 0.110, 0.127, 0.110, 0.074, 0]]
LEN_F = [(0, 0.547), (0.04, 0.542), (0.13, 0.508), (0.23, 0.472), (0.34, 0.464), (0.36, 0.443), (0.44, 0.431), (0.51, 0.425),
         (0.63, 0.406), (0.76, 0.411), (0.89, 0.429), (1, 0.446)]
LEN_B = [(0, 0.547), (0.04, 0.542), (0.13, 0.528), (0.21, 0.521), (0.32, 0.510), (0.43, 0.491), (0.47, 0.472), (0.60, 0.463),
         (0.73, 0.457), (0.87, 0.452), (1, 0.446)]
PLEATS = (0.12, 0.27, 0.42, 0.57, 0.76)


def phi(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - Z0))


def neck_y(p, col):
    return np.interp(phi(p), [r[0] for r in NK], [r[col] for r in NK])


# ---------------- cuerpo ----------------
def body_keep(V):
    p = V[:, :3]
    x, y, f = np.abs(p[:, 0]), p[:, 1], phi(p)
    front = smooth((94 - f) / 14 + 0.5)
    arm = table(y, ARM_F) * front + table(y, ARM_B) * (1 - front) - x
    side = np.maximum(table(y, PHI_F) - f, f - table(y, PHI_B)) * 0.0027
    side = np.where(y < 1.141, np.maximum(side, (1.141 - y) * 0.8 + 0.0003), side)
    k = smooth((y - 1.228) / 0.018)
    arm = np.where(y > 1.215, arm * k + side * (1 - k), side)
    arm = np.where((np.maximum(V[:, 4], V[:, 5]) > 0.55) | (x > 0.172), -0.02, arm)
    fl = smooth((85 - f) / 20 + 0.5)
    leg = table(y, LEG_F) * fl + table(y, LEG_B) * (1 - fl) - x
    leg = np.where(y > 0.972, np.maximum(leg, (y - 0.972) * 0.8 + 0.0003), leg)
    return np.minimum.reduce([arm, leg, y - 0.764, neck_y(p, 1) + 0.006 - y])


def cloth_anchors(O, gap):
    q, si, sw, n = bk.on_skin(O)
    t = np.clip((((O - q) * n).sum(1) - gap - 0.001) / 0.004, 0, 1)[:, None]
    ni, nw = sud.nearest_skin(O, 5)
    return np.c_[si, ni], np.c_[sw * (1 - t), nw * t]


def body():
    V, F, loops = v3.skin_cut(body_keep, 0.74, 1.46, (0.010,), 6)
    O = v3.lay(V, F, loops, lambda p: np.full(len(p), GAP), 40)
    return O, F, loops


def dashes(p, n, closed, step=0.015, on=0.012, w=0.0012, h=0.0005):
    """Trazos (pespunte): tiras cortas de perfil bajo, sin tapas."""
    q = np.vstack([p, p[:1]]) if closed else p
    m = np.vstack([n, n[:1]]) if closed else n
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    at = lambda M, u: np.stack([np.interp(u, s, M[:, k]) for k in range(3)], -1)
    V, F, b = [], [], 0
    for s0 in np.arange(0, s[-1] - on, step):
        u = np.linspace(s0, s0 + on, 3)
        P, N = at(q, u), unit(at(m, u))
        sd = unit(np.cross(N, unit(np.gradient(P, axis=0))))
        G = np.stack([P - sd * w / 2 - N * 0.0004, P + N * h, P + sd * w / 2 - N * 0.0004], 1)
        for j in range(2):
            for c in range(2):
                a0 = b + j * 3 + c
                F += [(a0, a0 + 1, a0 + 3), (a0 + 1, a0 + 4, a0 + 3)]
        f0 = np.array(F[-8])
        V.append(G.reshape(-1, 3))
        Gv = G.reshape(-1, 3)
        if np.cross(Gv[1] - Gv[0], Gv[3] - Gv[0]) @ N[0] < 0:
            F[-8:] = [t[::-1] for t in F[-8:]]
        b += 9
    return np.vstack(V), np.array(F)


def side_path(sheet, p, d):
    """Camino paralelo a un borde, metido d hacia la tela, apoyado en ella; y su normal."""
    n = sheet.near(p)[1]
    sd = unit(np.cross(n, unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))))
    miss = [np.linalg.norm(sheet.near(p + sd * k * 0.012)[0] - (p + sd * k * 0.012), axis=1).sum() for k in (1, -1)]
    sd = sd if miss[0] < miss[1] else -sd
    q, m = sheet.on(p + sd * d)
    for _ in range(3):
        m = unit(0.5 * m + 0.25 * (np.roll(m, 1, 0) + np.roll(m, -1, 0)))
    return q, m, sd


def bump(p, n, w, h):
    return tr.sweep(p, n, [(-0.0004, -w / 2), (h * 0.55, -w / 4), (h, 0), (h * 0.55, w / 4), (-0.0004, w / 2)])


# ---------------- cuello ----------------
def collar():
    NC, NR = 56, 6
    a = np.linspace(-math.pi, math.pi, NC, endpoint=False)
    f = np.degrees(np.abs(a))
    d = np.c_[np.sin(a), np.zeros(NC), np.cos(a)]
    col = lambda k: PchipInterpolator([r[0] for r in NK], [r[k] for r in NK])(f)
    y0, y1, r0, r1 = (col(k) for k in (1, 2, 3, 4))
    u = np.linspace(0, 1, NR)[:, None]
    Y, R = y0 + (y1 - y0) * u, r0 + (r1 - r0) * u
    gap = 0.003 + 0.004 * u + 0.003
    for j in range(NR):
        hit = tf.cast(np.c_[np.zeros(NC), Y[j], np.full(NC, Z0)], d, tf.NECK_T)
        hit = np.where(np.isfinite(hit) & (hit < 0.11), hit, 0)
        R[j] = np.maximum(R[j], hit + gap[j])
    for _ in range(3):
        R = np.maximum(R, 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1)))
    pos = lambda r, y: np.c_[d[:, 0] * r, y, Z0 + d[:, 2] * r]
    h = 0.0015
    th = np.linspace(0, math.pi, 5)[1:-1]
    top = [pos(R[-1] - h + h * math.cos(t), Y[-1] + h * math.sin(t)) for t in th]
    low = [pos(R[0] - h + h * math.cos(t), Y[0] - h * math.sin(t)) for t in th]
    outer = [x for x in reversed(low)] + [pos(R[j], Y[j]) for j in range(NR)] + top
    inner = [pos(R[j] - 2 * h, Y[j]) for j in reversed(range(NR))]
    G = np.array(outer + [outer[-1]] + inner)       # el forro repite el último anillo (color nítido)
    v = G.reshape(-1, 3)
    fa = cs.faces(len(G), NC, False, True)
    k = len(outer)
    ring = fa // NC
    fo, fi = fa[(ring < k).all(1)], fa[(ring >= k).all(1)]
    o = np.array([0, 0, Z0])
    m = (fo // NC >= 3).all(1) & (fo // NC < 3 + NR).all(1)
    fn = np.cross(v[fo[:, 1]] - v[fo[:, 0]], v[fo[:, 2]] - v[fo[:, 0]])
    if (fn[m] * (v[fo[m]].mean(1) - o) * [1, 0, 1]).sum() < 0:
        fo, fi = fo[:, ::-1], fi[:, ::-1]
    vo, vi = v[:k * NC], v[k * NC:]
    print("MEDIDA cuello: a la cabeza mín %.1f mm; a la piel del cuello mín %.1f mm" % (
        1000 * tf.HEAD_KD.query(v)[0].min(), 1000 * cKDTree(P0[bl.NECK_MASK]).query(v)[0].min()))
    extra = []
    for yy, rr in ((Y[0] + 0.004, None), (Y[-1] - 0.004, None)):
        r = np.array([np.interp(yy[j], Y[:, j], R[:, j]) for j in range(NC)])
        extra.append((bl.closed_tube(pos(r, yy), d, [(-0.0003, -0.0005), (0.0004, 0), (-0.0003, 0.0005)]), "cuello"))
    b = NC // 2 * 0                                  # a = −π: detrás
    P = np.array([pos(R[j], Y[j])[b] for j in range(NR)])
    N = np.tile([0, 0, -1.0], (NR, 1))
    extra.append((tr.sweep(P, N, tr.rect(-0.0004, 0.0005, 0.0008)), "cuello"))
    extra.append((tr.sweep(P - N * 2 * h, -N, tr.rect(-0.0004, 0.0005, 0.002)), "costuras"))
    yy = Y[-1] - 0.005
    r = np.array([np.interp(yy[j], Y[:, j], R[:, j]) for j in range(NC)]) - 2 * h
    extra.append((bl.closed_tube(pos(r, yy), -d, [(-0.0003, -0.0005), (0.0004, 0), (-0.0003, 0.0005)]), "costuras"))
    return [((vo, fo), "cuello"), ((vi, fi - k * NC), "forro")] + extra


# ---------------- mangas ----------------
def gum(side):
    N = 80
    a = np.linspace(-math.pi, math.pi, N, endpoint=False)
    w = np.cos(20 * a)
    sk = v2.skin_r(side, np.linspace(T0, T1, 3), a).max(0)
    for _ in range(4):
        sk = np.maximum(sk, 0.5 * sk + 0.25 * (np.roll(sk, 1) + np.roll(sk, -1)))
    R = np.maximum(sk + 0.006, 0.050)
    e = 0.0015 / bl.L_ARM
    rows_t = [T0 + 0.016, T0 - e, T0, (T0 + T1) / 2, T1, T1 + e, T1 - 0.016]
    rows_r = [R - 0.003, R - 0.0025, R + 0.00125 * w, R + 0.002 + 0.00125 * w, R + 0.00125 * w, R - 0.0025, R - 0.003]
    c, d, e1, e2 = vm.lax_at(side, np.array(rows_t))
    dirs = np.cos(a)[None, :, None] * e1[:, None] + np.sin(a)[None, :, None] * e2[:, None]
    G = c[:, None] + dirs * np.array(rows_r)[..., None]
    G[1] -= d[1] * (0.0015 * w)[:, None] * 0.5
    G[5] += d[5] * (0.0015 * w)[:, None] * 0.5
    v = G.reshape(-1, 3)
    f = cs.faces(7, N, False, True)
    m = ((f >= 2 * N) & (f < 5 * N)).all(1)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (fn[m] * (v[f[m]].mean(1) - c[3])).sum() < 0:
        f = f[:, ::-1]
    return (v, f), np.repeat(rows_t, N), (a, R)


def ray_hits(o, d, T):
    """Primer corte de cada rayo con los triángulos T: distancia (inf si no corta) e índice del triángulo."""
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    dist, tri = np.full(len(o), np.inf), np.full(len(o), -1)
    for k in range(len(o)):
        pv = np.cross(d[k], e2)
        det = (e1 * pv).sum(1)
        inv = 1 / np.where(np.abs(det) > 1e-14, det, np.inf)
        r = o[k] - T[:, 0]
        u = (r * pv).sum(1) * inv
        q = np.cross(r, e1)
        t = (q * e2).sum(1) * inv
        ok = (u >= 0) & ((q @ d[k]) * inv >= 0) & (u + (q @ d[k]) * inv <= 1) & (t > 0) & (inv != 0)
        if ok.any():
            j = np.where(ok)[0][t[ok].argmin()]
            dist[k], tri[k] = t[j], j
    return dist, tri


def clear_arm(O, F, side, gap=0.008, it=8):
    """La piel del brazo y de la mano, por dentro de la gasa: rayo del eje a cada vértice de la piel; si corta la manga
    antes de pasar el vértice más gap, el triángulo cortado y su entorno salen a lo largo del rayo."""
    NS, cols = O.shape[:2]
    m = (np.sign(P0[:, 0]) == sud.SIDES[side]) & ((sud.arm_w > 0.5) | sud.hand_like)
    ts = np.linspace(0.2, 2.6, 400)
    c = vm.lax_at(side, ts)[0]
    ci = cKDTree(c).query(P0[m])[1]
    sel = ts[ci] > T1 + 0.05
    p, o = P0[m][sel], c[ci[sel]]
    L = np.linalg.norm(p - o, axis=1)
    d = (p - o) / L[:, None]
    worst = 0
    for _ in range(it):
        dist, tri = ray_hits(o, d, O.reshape(-1, 3)[F])
        need = L + gap - dist
        bad = need > 0
        if not bad.any():
            break
        worst = max(worst, (L - dist)[bad].max())
        push = np.zeros((NS * cols, 3))
        amt = np.zeros(NS * cols)
        for k in np.where(bad)[0]:
            for vi in F[tri[k]]:
                if need[k] > amt[vi]:
                    amt[vi], push[vi] = need[k], d[k]
        A, P = amt.reshape(NS, cols), push.reshape(NS, cols, 3) * amt.reshape(NS, cols, 1)
        for _ in range(4):                           # entorno suave (filas y columnas), sin bajar lo pedido
            P2 = P.copy()
            P2[1:-1] = 0.5 * P[1:-1] + 0.25 * (P[:-2] + P[2:])
            P2[:, 1:-1] = 0.5 * P2[:, 1:-1] + 0.25 * (P2[:, :-2] + P2[:, 2:])
            keep = (A > 0)[..., None]
            P = np.where(keep & (np.linalg.norm(P, axis=-1, keepdims=True) >= np.linalg.norm(P2, axis=-1, keepdims=True)),
                         P, P2)
        P[:2] = 0
        O = O + P * 1.1
    dist, _ = ray_hits(o, d, O.reshape(-1, 3)[F])
    print("MEDIDA manga %s: piel que cruzaba la gasa hasta %.1f mm; ahora, a la gasa mín %.1f mm por dentro" % (
        side, worst * 1000, (dist - L).min() * 1000))
    return O


def sleeve(side, ring, kds):
    sx = sud.SIDES[side]
    mir = np.array([sx, 1, 1.0])
    NQ, NS = 21, 22
    q = np.r_[np.linspace(0, 1, NQ), np.linspace(1, 0, NQ)[1:]]
    fr = np.r_[np.ones(NQ), -np.ones(NQ - 1)]        # +1 delante, −1 detrás
    s = np.linspace(0, 1, NS)
    u = np.linspace(0, 1, 60)
    # arista de fuera y cinta: direcciones por s
    tt = T1 + (T_END - T1) * u
    c, d, e1, e2 = vm.lax_at(side, tt)
    edge = (c + e1 * (0.058 - 0.008 * u)[:, None]) * mir
    edge = v2.relax(edge, 20, False)
    de = unit(np.gradient(edge, axis=0))
    tape = np.stack([PchipInterpolator(np.linspace(0, 1, 6), TAPE[:, k])(u) for k in range(3)], 1)
    tape[:, 0] -= 0.008 * np.sin(math.pi * u)
    dt = unit(np.gradient(tape, axis=0))
    W = RegularGridInterpolator((np.linspace(0, 1, 5), Q_W), np.array(W_TAB))
    a, Rg = ring
    c1, _, f1, f2 = (x[0] for x in vm.lax_at(side, np.array([T1 - 0.004 / bl.L_ARM])))
    ez = np.sign(f2[2])
    O = np.zeros((NS, len(q), 3))
    for k, (qq, ff) in enumerate(zip(q, fr)):
        L = np.interp(qq, *zip(*(LEN_F if ff > 0 else LEN_B)))
        dd = dt * (1 - qq) + de * qq
        dd[:, 2] = dt[:, 2] * (1 - qq ** 2) + de[:, 2] * qq ** 2
        dd = unit(dd)
        M = tape[0] * (1 - qq) + edge[0] * qq + np.vstack([[0, 0, 0], np.cumsum((dd[1:] + dd[:-1]) / 2, 0)]) * L / 59
        nn = unit(np.cross(de, dt))
        nn = nn * np.sign(nn[:, 2:3])
        M = M + nn * (ff * W(np.c_[u, np.full(60, qq)]))[:, None]
        th = math.pi * (1 - qq) * ff * ez
        rr = np.interp(th, a, Rg, period=2 * math.pi) - 0.0005
        p0 = (c1 + (math.cos(th) * f1 + math.sin(th) * f2) * rr) * mir
        straight = p0 + np.vstack([[0, 0, 0], np.cumsum((dd[1:] + dd[:-1]) / 2, 0)]) * L / 59
        b = smooth(u / 0.22)[:, None]
        M = straight * (1 - b) + M * b
        out = unit(nn * ff + 0.0 * dd)
        f20 = 0.004 * np.cos(20 * th) * smooth(u / 0.03) * (1 - smooth((u - 0.05) / 0.25))
        pl = np.interp(u, [0, 0.1, 0.5, 1], [0, 0.004, 0.007, 0.012]) * sum(math.exp(-((qq - z) / 0.045) ** 2) for z in PLEATS)
        M = M + out * ((f20 * min(1, 4 * (1 - qq)) + pl))[:, None]
        O[:, k] = np.stack([np.interp(s, u, M[:, j]) for j in range(3)], 1)
    O = O * mir
    # separación al brazo (hacia fuera del paño) y al cuerpo
    n_out = unit(np.cross(de, dt))
    n_out = (n_out * np.sign(n_out[:, 2:3])) * mir
    n_s = np.stack([np.interp(s, u, n_out[:, j]) for j in range(3)], 1)
    arm_kd, body_kd = kds
    T = v2.arm_all(side)
    D = np.zeros((NS, len(q)))
    for k, ff in enumerate(fr):                      # el brazo y la mano, dentro: cada paño por fuera de lo que tiene delante
        d = n_s * ff
        hit = tf.cast(O[:, k] - d * 0.4, d, T, True)
        D[:, k] = np.where(np.isfinite(hit), np.maximum(hit - 0.4 + 0.012 * np.clip(s / 0.15, 0.3, 1), 0), 0)
    D[:2] = 0
    D = np.minimum(D, 0.13)
    raw = D.copy()
    for _ in range(10):
        D[1:-1] = 0.5 * D[1:-1] + 0.25 * (D[:-2] + D[2:])
        D[:, 1:-1] = 0.5 * D[:, 1:-1] + 0.25 * (D[:, :-2] + D[:, 2:])
        D = np.maximum(D, raw)
    O = O + n_s[:, None] * (D * fr[None])[..., None]
    print("MEDIDA manga %s: paños apartados del brazo hasta %.1f mm" % (side, raw.max() * 1000))
    cols = len(q)
    i, j = np.meshgrid(np.arange(cols - 1), np.arange(NS - 1))
    g = (j * cols + i).ravel()
    F = np.concatenate([np.stack([g, g + 1, g + cols], -1), np.stack([g + 1, g + cols + 1, g + cols], -1)])
    O = clear_arm(O, F, side)
    Of = O.reshape(-1, 3)
    cen = O.mean(1)
    fn = np.cross(Of[F[:, 1]] - Of[F[:, 0]], Of[F[:, 2]] - Of[F[:, 0]])
    if (fn * (Of[F].mean(1) - cen[F[:, 0] // cols])).sum() < 0:
        F = F[:, ::-1]
    print("MEDIDA manga %s: al brazo y la mano mín %.1f mm; al cuerpo mín %.1f mm" % (
        side, 1000 * arm_kd.query(O[2:].reshape(-1, 3))[0].min(), 1000 * body_kd.query(Of)[0].min()))
    t = T1 + (T_END - T1) * (np.repeat(s, cols) * np.tile(q, NS))
    S = np.repeat(s, cols)
    v, f, src = v2.edge_sheet(Of, F, S > -1, 0.0015)
    parts = [((v, f), t[src], "gasa")]
    # cintas en los dos cantos de la abertura
    c0, dax, g1, g2 = (x[0] for x in vm.lax_at(side, np.array([T0])))
    for k, nb in ((0, 1), (cols - 1, -1)):
        P = O[:, k].copy()
        top = P[0] - unit(P[1] - P[0]) * 0 + (vm.lax_at(side, np.array([T0 - 0.002]))[0][0] - vm.lax_at(side, np.array([T1]))[0][0])
        P = np.vstack([top, (top + P[0]) / 2, P, P[-1] + unit(P[-1] - P[-2]) * 0.004])
        P = v2.relax(P, 2, False)
        sd = O[:, k + 2 * nb] - O[:, k]
        sd = np.vstack([sd[4], sd[4], sd, sd[-1]])
        sd[:6] = sd[6]
        tg = unit(np.gradient(P, axis=0))
        sd = unit(sd - tg * (sd * tg).sum(1, keepdims=True))
        for _ in range(4):
            sd = unit(v2.relax(sd, 1, False))
        nr = unit(np.cross(sd, tg))
        ctr = np.vstack([cen[0], cen[0], cen, cen[-1]])
        nr = nr * np.sign(((P - ctr) * nr).sum())
        w = np.linspace(0.016, 0.018, len(P))
        lift = np.r_[0.0050, 0.0050, 0.0030, 0.0012, np.zeros(len(P) - 4)]
        P = P + nr * lift[:, None]
        parts.append((v4.flat_rings(P, sd, nr, w, -0.0024, 0.0008), np.full(4 * len(P), T1), "cinta"))
        for e in (-1, 1):
            path = P + sd * (e * (w / 2 - 0.002))[:, None] + nr * 0.0008
            dv, dfc = dashes(path, nr, False, w=0.0010, h=0.0004)
            parts.append(((dv, dfc), np.full(len(dv), T1), "cinta"))
    hem = O[-1]
    tg = unit(np.gradient(hem, axis=0))
    up = unit(np.cross(tg, n_s[-1]))
    parts.append((tr.sweep(hem, up, [(0.001, 0), (0, 0.001), (-0.001, 0), (0, -0.001)]), None, "gasa"))
    hv = parts[-1][0][0]
    th = t[-cols:][cKDTree(hem).query(hv)[1]]
    parts[-1] = (parts[-1][0], th, "gasa")
    return parts


# ---------------- montaje y escritura ----------------
def write(parts, out, pid, pack_id, pack_name, name, color, zones, min_move=MIN_MOVE, fisica=None):
    """parts: (v, f, zona, anclas (si, sw), alturas o None, normales o None, t o None y lado)."""
    out.mkdir(parents=True, exist_ok=True)
    V, Fs, C, N, SI, SW, H, J, W, M, base = [], [], [], [], [], [], [], [], [], [], 0
    for v, f, zone, (si, sw), tight, nrm, t, side in parts:
        v, f = np.asarray(v, float), np.asarray(f)
        assert np.isfinite(v).all(), "NaN"
        si, sw = ct.pad8(si), ct.pad8(sw)
        V.append(v); Fs.append(f + base); base += len(v)
        z = zones[zone] if isinstance(zone, str) else zone
        C.append(np.tile(z, (len(v), 1)) if isinstance(zone, str) else z)
        N.append(sud.vertex_normals(v, f) if nrm is None else nrm)
        SI.append(si); SW.append(sw)
        h = ((v - (P0[si] * sw[..., None]).sum(1)) * bk.normal_at(bk.SKIN_N, si, sw)).sum(1) if tight else np.zeros(len(v))
        H.append(h)
        M.append(np.full(len(v), min_move))
        j, w = sud.blend_weights(si, sw) if t is None else bl.top4(vm.bell_weights(t, side))
        J.append(j); W.append(w)
    V, Fa, C, N, SI, SW, H, M = (np.concatenate(x) for x in (V, Fs, C, N, SI, SW, H, M))
    path = out / (pid + ".glb")
    sha = vq.write_glb(path, V, N, Fa, np.concatenate(J), np.concatenate(W), {}, pid, C)
    info = (pid + ".mapa", mapa.write_map(out / (pid + ".mapa"), V, SI, SW, H, M, 0.0005, 0.0002))
    print("MEDIDA %s: %d vértices, %d triángulos, %.2f MB + mapa %.2f MB" % (
        pid, len(V), len(Fa), path.stat().st_size / 1e6, (out / (pid + ".mapa")).stat().st_size / 1e6))
    card = tr.card(pid, name, sha, color, "ropa", "ropa_torso", ["ropa_piernas"], mapa=info)
    if fisica:
        card["fisica"] = fisica                                              # D6d
    pack = {"formato": "gamemolde-pack", "version": 1, "id": pack_id, "nombre": pack_name, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": [card]}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, out, zones)
    (out / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (out / (pid + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


def measure(O, F, si, sw):
    """Tela sobre la piel, en reposo y con cada forma (lejos de los bordes)."""
    inner = cKDTree(O[np.concatenate(sud.boundary_loops(F))]).query(O)[0] > 0.006
    n0 = bk.normal_at(bk.SKIN_N, si, sw)
    h = ((O - (P0[si] * sw[..., None]).sum(1)) * n0).sum(1)
    worst = 9
    for name, d in sud.B["targets"].items():
        P = P0 + d
        n = bk.normal_at(sud.vertex_normals(P, sud.F0), si, sw)
        Os = O + (d[si] * sw[..., None]).sum(1) + (n - n0) * h[:, None]
        worst = min(worst, (((Os - (P[si] * sw[..., None]).sum(1)) * n).sum(1))[inner].min())
    print("MEDIDA tela a la piel: mín %.1f mm en reposo, %.1f mm con cada forma" % (h[inner].min() * 1000, worst * 1000))


def arm_anchor(side, v):
    """Anclas de la manga: la piel del brazo más cercana (si el brazo engorda, la gasa sale con él)."""
    m = (sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == sud.SIDES[side]) & ~sud.hand_like
    return sud.nearest_skin(v, 8, m)


def main():
    O, F, loops = body()
    print("MEDIDA cuerpo: %d bordes, %d vértices" % (len(loops), len(O)))
    si, sw = cloth_anchors(O, GAP)
    measure(O, F, si, sw)
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    parts = []
    v, f, src = v2.edge_sheet(O, F, v2.near_edge(O, F, 0.012), 0.0010)
    N = sud.vertex_normals(v, f)
    n_out = bk.normal_at(bk.SKIN_N, si, sw)
    N[:len(O)] = n_out[src[:len(O)]] if (src[:len(O)] == np.arange(len(O))).all() else N[:len(O)]
    parts.append((v, f, "tela", (si[src], sw[src]), True, N, None, None))

    def add(mesh, zone):
        mv = np.asarray(mesh[0], float)
        parts.append((mv, mesh[1], zone, cloth.anchors(mv), True, None, None, None))

    circ = [(0.001 * math.cos(x), 0.001 * math.sin(x)) for x in np.linspace(0, 2 * math.pi, 4, endpoint=False)]
    for lp in loops:
        if O[lp, 1].mean() > 1.38:
            continue
        p = v3.smooth_path(O[lp], 0.008, 6)
        n = unit(v2.relax(sheet.near(p)[1], 3, True))
        add(bl.closed_tube(p - n * 0.0004, n, circ), "tela")
        q, m, _ = side_path(sheet, p, 0.008 if O[lp, 1].mean() > 1.1 else 0.006)
        add(dashes(q, m, True), "costuras")
        if O[lp, 1].mean() > 1.1:                   # fruncido de la sisa, delante
            s = np.sign(p[:, 0].mean())
            for y in np.linspace(1.290, 1.195, 8):
                c = np.where((p[:, 2] > 0.04), np.abs(p[:, 1] - y), 9).argmin()
                _, _, sd = side_path(sheet, p, 0.006)
                g = np.linspace(0.001, 0.011, 4)[:, None]
                w, wn = sheet.on(p[c] + sd[c] * g)
                add(bump(w, wn, 0.003, 0.0008), "tela")
    flat = lambda xy, sg: cloth.flat(xy, sg)
    tri = lambda w, h: [(-0.0004, -w / 2), (h, -w / 4), (h, w / 4), (-0.0004, w / 2)]
    y = np.linspace(1.418, 0.782, 90)
    add(tr.sweep(*flat(np.c_[np.zeros(90), y], -1), tri(0.0016, 0.0007)), "costuras")
    for s in (1, -1):
        y = np.linspace(1.180, 0.966, 36)
        add(tr.sweep(*flat(np.c_[s * table(y, PRIN_F), y], 1), tri(0.0014, 0.0007)), "costuras")
        y = np.linspace(1.234, 1.060, 30)
        add(tr.sweep(*flat(np.c_[s * table(y, PRIN_B), y], -1), tri(0.0014, 0.0007)), "costuras")
        for a, b in WRINK:
            g = np.linspace(0, 1, 9)[:, None]
            xy = (np.array(a) * (1 - g) + np.array(b) * g)
            xy[:, 1] -= 0.004 * np.sin(math.pi * g[:, 0])
            p, n = flat(xy * [s, 1], -1)
            add(bump(p, n, 0.010, 0.0015), "tela")
    neck = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 1.33) & (sud.main_bone != "Head")
    for mesh, zone in collar():
        mv = np.asarray(mesh[0], float)
        parts.append((mv, mesh[1], zone, sud.nearest_skin(mv, 8, neck), False, None, None, None))
    fisica = []
    for side, s in sud.SIDES.items():
        (gv, gf), gt, ring = gum(side)
        arm = (sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == s) & ~sud.hand_like
        parts.append((gv, gf, "gasa", sud.nearest_skin(gv, 8, arm), False, None, None, None))
        m = (np.sign(P0[:, 0]) == s) & ((sud.arm_w > 0.5) | sud.hand_like)
        b = (sud.arm_w < 0.1) & ~sud.hand_like & (sud.main_bone != "Head")
        own = []
        for (mv, mf), t, zone in sleeve(side, ring, (cKDTree(P0[m]), cKDTree(P0[b]))):
            parts.append((mv, mf, zone, arm_anchor(side, mv), True, None, t, side))
            own.append(mv)
        sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
        import fisica_pack
        fisica.append(fisica_pack.manga(np.vstack(own), side, sud.joint_pos))  # D6d: la manga, desde el codo
    for k, p in enumerate(parts):
        if len(p[0]) > 400:
            print("  ", p[2], len(p[0]), len(p[1]))
    write(parts, OUT, PID, "claude_leotardo_mangas", "Leotardo con mangas sueltas (pruebas)", NAME, [0.90, 0.89, 0.93], ZONES,
          fisica=fisica)


if __name__ == "__main__":
    main()
