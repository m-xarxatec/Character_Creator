"""Pantalón cargo táctico (plano: planos/Hoja técnica de pantalones cargo tácticos.png).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_cargo_tactico.py
Escribe godot/packs/claude_cargo_tactico/cargo_tactico.glb (+ .mapa, ranura «ropa_piernas») y el pack.json.
Una sola pieza, **sin figuras, flores ni dibujos** y con todos los bordes lisos (cortes por geometría y alisados):
- Pantalón: la piel copiada e hinchada desde el eje de cada pierna (usa generar_cargo.py), holgado y recogido en el
  tobillo, con paneles en diagonal que se solapan (pliegue nítido) y dos aberturas en cada pierna que dejan ver una tela
  oscura lisa debajo (con dobladillo). Bolsillo con cremallera en el muslo, cremalleras en el muslo y en la pantorrilla,
  y puño con correa y hebilla.
- Chaqueta atada a la cintura (fija, decidido por el responsable): envuelve la cadera, forro oscuro por dentro, cae
  algo más detrás; mangas colgando a los lados; cinturón con hebilla y cinta en bucle. Sin paño delante (decidido).
Zonas (COLOR_0): tela (0,0,0); r hebillas y tiradores; g tela oscura (aberturas y forro); b negro (cinturón, correas,
cremalleras).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import generar_cargo as cg

ct, eva, sud, tr, bk, P0 = cg.ct, cg.eva, cg.sud, cg.tr, cg.bk, cg.P0
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_cargo_tactico"
PID = "cargo_tactico"
WAIST_Y = 1.000
T_END = 1.865
GLOBE = [(-0.40, 0.004), (-0.25, 0.010), (-0.05, 0.024), (0.20, 0.038), (0.50, 0.046), (0.80, 0.052), (1.00, 0.056),
         (1.30, 0.060), (1.60, 0.056), (1.76, 0.034), (1.82, 0.008), (2.1, 0.008)]
INNER = 0.5
TORSO_EASE = [(0.90, 0.022), (0.95, 0.009), (1.01, 0.0055)]
SHINGLE_P, SHINGLE_A = 0.45, 0.015      # paneles en diagonal: paso (en t) y alto del escalón
SHINGLE_T = [(0.15, 0.0), (0.30, 1.0), (1.60, 1.0), (1.74, 0.0)]
# aberturas (t, grados, inclinación en grados, media longitud, media anchura) en metros
OPENINGS = [(0.86, 38, 40, 0.085, 0.024), (1.02, -140, -35, 0.075, 0.022)]
LEG_LEN = 0.39                          # metros por unidad de t (cadera-rodilla)
LEG_R = 0.085                           # radio de referencia para pasar ángulos a metros
EDGE_R = 0.0022                         # dobladillo de las aberturas
INSERT_K = 0.88                         # la tela oscura, a esta parte de la holgura
CUFF_T, CUFF_HALF = 1.84, 0.020
THICK = 0.002
SMOOTH_IT = 30
HEM_IT = 0                              # el borde ya sale liso del recorte (alisarlo dobla caras en las puntas)
JK_TOP = 1.045                          # chaqueta: borde de arriba
JK_N, JK_M = 112, 24                    # vueltas y filas de la chaqueta
SLEEVE_R = (0.040, 0.048)
BELT_Y, BELT_HALF = 0.990, 0.012
MIN_MOVE = 0.0005
ZONES = {"tela": (0, 0, 0, 1), "hebilla": (1, 0, 0, 1), "oscura": (0, 1, 0, 1), "negro": (0, 0, 1, 1)}
FORMAS_PROPIAS = ()


def smooth(x):
    return cg.smooth(x)


# ---------------- pantalón ----------------
def shingle_s(t, th):
    return t / SHINGLE_P + th / (2 * math.pi)


def opening_field(t, th, side_x, op):
    """> 0 dentro de la abertura (lente de bordes curvos)."""
    tt, ang, tilt, L, W = op
    da = np.angle(np.exp(1j * (th - math.radians(ang))))
    u, v = (t - tt) * LEG_LEN, da * LEG_R
    c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    a, b = c * u + s * v, -s * u + c * v
    return W * np.clip(1 - (a / L) ** 2, 0, None) ** 0.75 - np.abs(b) - 0.004 * (np.abs(a) > L)


def holes(V):
    t, _, _, _, th = cg.leg_frame(V[:, :3])
    return np.max([opening_field(t, th, None, op) for op in OPENINGS], 0)


def cut(V):
    t = cg.leg_frame(V[:, :3])[0]
    f = np.maximum(V[:, 1] - WAIST_Y, np.where(V[:, 3] > 0.5, t - T_END, -1.0))
    f = np.maximum(f, np.where(V[:, 3] > 0.5, holes(V), -1.0))
    return np.where(np.maximum(V[:, 4], V[:, 5]) > 0.5, 1.0, f)


def displacement(q, n, si, sw):
    L = bk.leg_weight()
    leg = np.clip(((L[si] * sw).sum(1) - 0.1) / 0.5, 0, 1)
    t, c, a, u, th = cg.leg_frame(q)
    g = np.interp(t, *zip(*GLOBE)) * (INNER + (1 - INNER) * (0.5 + 0.5 * np.cos(th)))
    D = n * ((1 - leg) * np.interp(q[:, 1], *zip(*TORSO_EASE)))[:, None] + u * (leg * g)[:, None]
    return D, leg, t, u, th


def relax_loops(O, F, loops, skip, target):
    adj, deg = sud.laplacian(F, len(O))
    for lp in loops:
        if any(lp is s for s in skip):
            continue
        for _ in range(HEM_IT):
            O[lp] = 0.5 * O[lp] + 0.25 * (np.roll(O[lp], 1, 0) + np.roll(O[lp], -1, 0))
    inner = np.ones(len(O), bool)
    inner[np.concatenate(loops)] = False
    for _ in range(8):
        O[inner] = (0.5 * O + 0.5 * (adj @ O) / deg[:, None])[inner]
    return cg.lift_to(O, target)


def pants():
    V, F, _ = ct.cut_skin([cut], (0.05, 1.06))
    V, F = bk.subdivide(V, F)
    q, si, sw, n = bk.on_skin(V)
    loops = sud.boundary_loops(F)
    D, leg, t, u, th = displacement(q, n, si, sw)
    fixed = np.zeros(len(V), bool)
    fixed[np.concatenate(loops)] = True
    adj, deg = sud.laplacian(F, len(V))
    for _ in range(SMOOTH_IT):
        D[~fixed] = (0.5 * D + 0.5 * (adj @ D) / deg[:, None])[~fixed]
    fr = np.mod(shingle_s(t, th), 1.0)             # escalón: sube despacio y cae de golpe (pliegue limpio)
    step = smooth(fr / 0.88) * (1 - smooth((fr - 0.90) / 0.08))
    O = q + D + u * (leg * SHINGLE_A * np.interp(t, *zip(*SHINGLE_T)) * step)[:, None]
    low = q[:, 1] < 0.80
    ease = np.maximum((D * n).sum(1), 0.003)
    O = cg.separate_legs(cg.lift_to(cg.separate_legs(O, low), 0.6 * ease), low)
    top = max(loops, key=lambda lp: O[lp, 1].mean())
    cuffs = [lp for lp in loops if O[lp, 1].mean() < 0.2]
    O = cg.separate_legs(relax_loops(O, F, loops, [top] + cuffs, 0.6 * ease), low)
    hole_loops = [lp for lp in loops if lp is not top and not any(lp is c for c in cuffs)]
    return O, F, si, sw, q, D, t, th, hole_loops


def inserts(O, q_shell, D):
    """La tela oscura bajo cada abertura (algo más grande que el hueco, por dentro de la tela)."""
    qs, _, _, ns = bk.on_skin(O)
    hsh = ((O - qs) * ns).sum(1)                   # altura real de la tela (con los paneles en diagonal)
    tree = cKDTree(qs)
    parts = []
    for op in OPENINGS:
        for sx in (1.0, -1.0):
            def f(V, op=op, sx=sx):
                t, _, _, _, th = cg.leg_frame(V[:, :3])
                g = -(opening_field(t, th, sx, op) + 0.045)
                return np.where((np.sign(V[:, 0]) == sx) & (V[:, 3] > 0.5), g, 1.0)
            V, F, _ = ct.cut_skin([f], (0.25, 0.75), refine=2)
            q, si, sw, n = bk.on_skin(V)
            d, i = tree.query(q, k=6)
            w = 1 / (d + 1e-4)
            w /= w.sum(1, keepdims=True)
            off = (hsh[i] * w).sum(1) * INSERT_K - 0.002
            off = np.maximum(off, 0.004)
            P = q + n * off[:, None]
            adj, deg = sud.laplacian(F, len(P))
            free = np.ones(len(P), bool)
            free[np.concatenate(sud.boundary_loops(F))] = False   # el borde quieto: no encoge
            for _ in range(20):                    # lisa, sin la forma de la rodilla
                P[free] = (0.5 * P + 0.5 * (adj @ P) / deg[:, None])[free]
                P = cg.lift_to(P, 0.8 * off)
            parts.append((P, F, si, sw))
    return parts


def loop_cord(O, F, lp, r):
    N = sud.vertex_normals(O, F)
    p = np.r_[O[lp], O[lp[:1]]]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    u = np.linspace(0, s[-1], max(12, int(s[-1] / 0.006)) + 1)
    pts = bk.spline(np.stack([np.interp(u, s, p[:, k]) for k in range(3)], 1), step=0.0025, closed=True)
    k = cKDTree(O)
    pts = pts + N[k.query(pts)[1]] * (r - THICK / 2)
    return cg.cord(pts, N[k.query(pts)[1]], r, closed=True)


def rotated(b, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return b @ np.array([[c, s], [-s, c]])


def zipper(surf, p, half_len, tilt=0.0, lift=0.0008):
    """Cremallera: cinta negra lisa (barrida por un camino alisado) y tirador."""
    n0, up, right = surf.frame(p)
    c, s_ = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    d = up * c - right * s_
    q = p + n0 * (lift + 0.0006) + np.outer(np.linspace(-half_len, half_len, 24), d)    # recta…
    for _ in range(3):                             # …sacada de la tela donde abulta, y alisada
        q = surf.clear(q, lift + 0.0006)
        q[1:-1] = 0.5 * q[1:-1] + 0.25 * (q[:-2] + q[2:])
    q = surf.clear(q, lift + 0.0006)
    tape = tr.sweep(q, np.tile(n0, (len(q), 1)), tr.rect(-0.0006, 0.0006, 0.0035))
    pull = cg.slab(surf, q[-4], rotated(cg.rounded_rect(0.0042, 0.0085, 0.003, 32), tilt), 0.0018, lift + 0.0012)
    return [(tape, "negro"), (pull, "hebilla")]


def pants_details(O, F, t, th):
    surf = cg.Surf(O, F)
    P = []
    for sx in (1.0, -1.0):
        at = lambda tt, ang: cg.at(O, t, th, sx, tt, ang)
        pc = at(0.40, 58)                          # bolsillo del muslo con cremallera en diagonal
        P.append((cg.slab(surf, pc, cg.rounded_rect(0.060, 0.078, 0.014, 72), 0.005, 0.0006), "tela"))
        zc = surf.place(pc, np.array([[0.0, 0.050]]), 0)[0][0]
        P += zipper(surf, zc, 0.042, tilt=-sx * 62, lift=0.0058)
        P += zipper(surf, at(0.38, -8), 0.065)      # muslo, por fuera
        P += zipper(surf, at(1.52, 12), 0.075)      # pantorrilla
        h, k, f = cg.LEG["Left" if sx > 0 else "Right"]
        a = cg.unit(f - k)
        cc = k + (f - k) * (CUFF_T - 1)
        sel = (np.sign(O[:, 0]) == sx) & (np.abs(t - CUFF_T) < 0.05)
        P.append((eva.band(O, sel, cc, a, CUFF_HALF, eva.bevel_prof(CUFF_HALF, 0.004), 96), "tela"))
        P.append((eva.band(O, sel, cc, a, 0.008, eva.bevel_prof(0.008, 0.0068, inner=0.003, b=0.0015), 96), "negro"))
        bp = at(CUFF_T, 5)
        P.append((cg.slab(surf, bp, cg.rounded_rect(0.012, 0.010, 0.003, 48), 0.003, 0.0068), "hebilla"))
    return P


# ---------------- chaqueta atada ----------------
def section_radius(pts, c_of):
    """Radio máximo (desde el eje de la cintura) por ángulo y altura, alisado: (función r(φ, y))."""
    c = c_of(pts[:, 1])
    d = pts[:, [0, 2]] - c
    phi = np.mod(np.arctan2(d[:, 0], d[:, 1]), 2 * math.pi)
    r = np.linalg.norm(d, axis=1)
    nb, ys = 72, np.arange(0.70, 1.10, 0.01)
    R = np.full((len(ys), nb), np.nan)
    pb = (phi / (2 * math.pi) * nb).astype(int) % nb
    yb = np.clip(((pts[:, 1] - ys[0]) / 0.01).astype(int), 0, len(ys) - 1)
    for j, i, rr in zip(yb, pb, r):
        if np.isnan(R[j, i]) or rr > R[j, i]:
            R[j, i] = rr
    k = np.arange(nb)
    for j in range(len(ys)):
        ok = ~np.isnan(R[j])
        R[j] = np.interp(k, np.r_[k[ok] - nb, k[ok], k[ok] + nb], np.tile(R[j, ok], 3)) if ok.any() else 0.12
    for _ in range(6):                             # alisado en ángulo y en altura (sin escalones)
        R = 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1))
        R[1:-1] = 0.5 * R[1:-1] + 0.25 * (R[:-2] + R[2:])
    Rp = np.hstack([R, R[:, :1]])

    def r_at(ph, y):                               # bilineal
        x = np.mod(ph, 2 * math.pi) / (2 * math.pi) * nb
        j = np.clip((y - ys[0]) / 0.01, 0, len(ys) - 1.001)
        i0, j0 = np.floor(x).astype(int), np.floor(j).astype(int)
        fx, fy = x - i0, j - j0
        return ((Rp[j0, i0] * (1 - fx) + Rp[j0, i0 + 1] * fx) * (1 - fy)
                + (Rp[j0 + 1, i0] * (1 - fx) + Rp[j0 + 1, i0 + 1] * fx) * fy)
    return r_at


def axis_c(y):
    return np.c_[np.zeros(len(y)), np.interp(y, *zip(*cg.AXIS_Z))]


def jacket(O):
    body = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 0.95) & (P0[:, 1] < 1.10)
    R = section_radius(np.vstack([O, P0[body]]), axis_c)
    phi = np.linspace(0, 2 * math.pi, JK_N, endpoint=False)
    v = np.linspace(0, 1, JK_M)
    PH, VV = np.meshgrid(phi, v)
    bot = 0.80 + 0.150 * np.cos(PH / 2) ** 2       # delante alto (0,95), costados 0,875, detrás 0,80
    Y = JK_TOP + (bot - JK_TOP) * VV
    roll = 0.006 + 0.026 * np.sin(math.pi * np.clip(VV / 0.42, 0, 1)) ** 1.5        # rollo de arriba
    body_r = np.maximum.accumulate(R(PH, Y), axis=0)                                # cae recta (no se mete)
    folds = 0.006 * np.sin(4 * PH + 2.5 * VV) * smooth((VV - 0.25) / 0.4)
    r = body_r + np.maximum(roll, 0.012 * smooth((VV - 0.3) / 0.3)) + 0.006 + folds
    c = axis_c(Y.ravel())
    pts = np.c_[c[:, 0] + (r * np.sin(PH)).ravel(), Y.ravel(), c[:, 1] + (r * np.cos(PH)).ravel()]
    F = tr.ring_faces(JK_M, JK_N, False)
    nrm = sud.vertex_normals(pts, F)
    out = np.c_[np.sin(PH).ravel(), np.zeros(pts.shape[0]), np.cos(PH).ravel()]
    if (nrm * out).sum(1).mean() < 0:
        F = F[:, ::-1]
    v, f, src = tr.thick_sheet(pts, F, 0.003)
    zone = np.array(["tela"] * len(v), object)
    zone[len(pts):2 * len(pts)] = "oscura"         # forro
    return v, f, zone, pts, F


def open_tube(pts, up, radius, thick=0.003, m=22):
    """Manga abierta por abajo: tubo de fuera, de dentro y canto; arriba cerrada (queda dentro de la chaqueta)."""
    t = cg.unit(np.gradient(pts, axis=0))
    u = cg.unit(up - t * (up * t).sum(1, keepdims=True))
    b = np.cross(t, u)
    a = np.linspace(0, 2 * math.pi, m, endpoint=False)
    ring = lambda r: pts[:, None] + r[:, None, None] * (np.cos(a)[None, :, None] * u[:, None]
                                                         + 0.85 * np.sin(a)[None, :, None] * b[:, None])
    vo, vi = ring(radius).reshape(-1, 3), ring(radius - thick).reshape(-1, 3)
    n = len(pts)
    fo = tr.ring_faces(n, m, False)
    fi = fo[:, ::-1] + len(vo)
    i = np.arange(m)
    lo, li = (n - 1) * m + i, (n - 1) * m + (i + 1) % m
    lip = [np.stack([lo, li, li + len(vo)], -1), np.stack([lo, li + len(vo), lo + len(vo)], -1)]
    cap = len(vo) * 2
    top = [np.stack([np.full(m, cap), (i + 1) % m, i], -1)]
    v = np.vstack([vo, vi, pts[:1]])
    f = np.concatenate([fo, fi] + lip + top)
    # hacia fuera: si las normales de fuera miran al eje, se dan la vuelta todas
    nrm = sud.vertex_normals(v, f)[:len(vo)]
    radial = vo - np.repeat(pts, m, 0)
    return (v, f if (nrm * radial).sum(1).mean() > 0 else f[:, ::-1])


def sleeves(jsurf):
    parts = []
    for sx in (1.0, -1.0):
        ctrl = np.array([[0.150, 0.965, 0.01], [0.222, 0.925, 0.015], [0.262, 0.820, 0.030], [0.275, 0.680, 0.040]])
        ctrl[:, 0] *= sx
        pts = eva.catmull(ctrl, 14)
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))] / 1.0
        rad = np.interp(s / s[-1], [0, 0.3, 1], [SLEEVE_R[0], SLEEVE_R[1] * 0.95, SLEEVE_R[1]])
        rad = rad * (1 + 0.05 * np.sin(2 * math.pi * s / 0.11)) + 0.005 * smooth((s / s[-1] - 0.86) / 0.06)  # puño
        up = np.tile([sx, 0.0, 0.0], (len(pts), 1))
        parts.append((open_tube(pts, up, rad), "tela"))
    return parts


def belt_and_loop(jv, jf):
    jsurf = cg.Surf(jv, jf)
    sel = np.abs(jv[:, 1] - BELT_Y) < 0.03
    c = np.array([0, BELT_Y, np.interp(BELT_Y, *zip(*cg.AXIS_Z))])
    P = [(eva.band(jv, sel, c, [0, 1, 0], BELT_HALF, eva.bevel_prof(BELT_HALF, 0.004), 144), "negro")]
    front = jv[np.argmin(np.where((np.abs(jv[:, 0]) < 0.012) & (np.abs(jv[:, 1] - BELT_Y) < 0.01), -jv[:, 2], 9))]
    P.append((cg.slab(jsurf, front, cg.rounded_rect(0.030, 0.020, 0.005, 64), 0.005, 0.0045), "hebilla"))
    P.append((cg.slab(jsurf, front, cg.rounded_rect(0.006, 0.014, 0.002, 32), 0.0015, 0.0095), "negro"))
    ctrl = front + np.array([[0.012, -0.012, 0.004], [0.030, -0.070, 0.010], [0.022, -0.140, 0.012],
                             [-0.005, -0.150, 0.012], [-0.018, -0.090, 0.010], [-0.010, -0.014, 0.004]])
    pts = jsurf.clear(eva.catmull(ctrl, 16), 0.006)
    _, n = eva.on_surface(jsurf, pts, 0)
    P.append((tr.sweep(pts, n, tr.rect(-0.0015, 0.0015, 0.008)), "negro"))
    return P


# ---------------- pieza ----------------
def main():
    O, F, si, sw, q_shell, D, t, th, hole_loops = pants()
    v, f, src = O, F, np.arange(len(O))           # de una cara: sus bordes los tapan chaqueta, puños y dobladillos
    tree = cKDTree(O)
    hips = (bk.leg_weight() < 0.5) & (P0[:, 1] > 0.75) & (P0[:, 1] < 1.12) & (sud.arm_w < 0.3)

    def on_pants(pv):
        i = tree.query(pv)[1]
        return si[i], sw[i]

    parts = [(v, f, "tela", si[src], sw[src])]
    for iv, iF, isi, isw in inserts(O, q_shell, D):
        parts.append((iv, iF, "oscura", isi, isw))   # de una cara: solo se ve desde fuera
    near = cKDTree(O[np.concatenate(hole_loops)]).query(O)[0] < 0.045
    fl = F[near[F].all(1)]                          # cara de dentro solo junto a las aberturas (lo que se ve)
    used = np.unique(fl)
    remap = -np.ones(len(O), int)
    remap[used] = np.arange(len(used))
    lv = O[used] - sud.vertex_normals(O, F)[used] * THICK
    parts.append((lv, np.vstack([remap[fl][:, ::-1], remap[fl]]), "tela", si[used], sw[used]))   # se ve por los dos lados
    for lp in hole_loops:
        pv, pf = loop_cord(O, F, lp, EDGE_R)
        parts.append((pv, pf, "tela", *on_pants(pv)))
    for (pv, pf), zone in pants_details(O, F, t, th):
        parts.append((pv, pf, zone, *on_pants(np.asarray(pv, float))))
    jv, jf, jzone, jpts, jF = jacket(O)
    ji, jw = sud.nearest_skin(jv, 8, hips)
    parts.append((jv, jf, jzone, ji, jw))
    for (pv, pf), zone in sleeves(None) + belt_and_loop(jpts, jF):
        pv = np.asarray(pv, float)
        parts.append((pv, pf, zone, *sud.nearest_skin(pv, 8, hips)))

    V, Fs, Z, I, W, base = [], [], [], [], [], 0
    for pv, pf, zone, pi, pw in parts:
        V.append(pv); Fs.append(np.asarray(pf) + base); base += len(pv)
        zl = [zone] * len(pv) if isinstance(zone, str) else zone
        Z.append(np.array([ZONES[z] for z in zl], float))
        I.append(ct.pad8(pi)); W.append(ct.pad8(pw))
    V, I, W = np.concatenate(V), np.concatenate(I), np.concatenate(W)
    q, n = (P0[I] * W[..., None]).sum(1), bk.normal_at(bk.SKIN_N, I, W)
    H = ((V - q) * n).sum(1)

    inner = O - sud.vertex_normals(O, F) * THICK
    qi, _, _, ni = bk.on_skin(inner)
    hi = ((inner - qi) * ni).sum(1)
    print("MEDIDA cargo táctico: cara de dentro a la piel mín %.1f mm (%d bajo 1 mm); %d aberturas" % (
        1000 * hi.min(), (hi < 0.001).sum(), len(hole_loops)))

    OUT.mkdir(parents=True, exist_ok=True)
    bk.OUT = OUT
    sha, _, mapa = bk.write(V, np.concatenate(Fs), np.concatenate(Z), I, W, H, PID, np.full(len(V), MIN_MOVE),
                            own=FORMAS_PROPIAS)
    card = tr.card(PID, "Pantalón cargo táctico", sha, [0.78, 0.69, 0.72], "ropa", "ropa_piernas", mapa=mapa)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_cargo_tactico",
            "nombre": "Pantalón cargo táctico (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": [card]}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    import fisica_pack                                                       # D30: las perneras se mueven
    fisica_pack.holgada(card, OUT, "perneras")
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
