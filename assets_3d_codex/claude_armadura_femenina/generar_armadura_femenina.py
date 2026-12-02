"""Coraza femenina de acero (ficha: planos/fichas/armadura_femenina.md). Decidido por el responsable: ranura
«ropa_exterior», sin hombreras, copas que siguen al pecho del personaje (sin abombado fijo) y ceñida (1,2 cm de aire).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_armadura_femenina.py
Escribe godot/packs/claude_armaduras_femeninas/: armadura_femenina, una sola pieza con mapa del cuerpo.
- Chapa (peto y espaldar en una, sisas a distancia del brazo): la piel del tronco recortada, separada 1,2 cm, alisada
  poco (sigue el pecho) y con grosor; el bajo se abre un poco para que las láminas y la banda entren debajo.
  Arista del peto y costura del espaldar: crestas barridas sobre la chapa. Sigue a la piel.
- Gorjal: collar que nace de la chapa alrededor del cuello, rígido con UpperChest; 16 remaches.
- Láminas (3, delante) y banda baja (detrás): superficies de revolución alrededor del eje del tronco sobre la piel
  alisada; cada una entra bajo la de encima. Rígidas (Spine, Spine, Hips; banda con Hips).
- Placas laterales (sobre todo lo anterior), tirantes, correas y lengüetas de cuero con puntadas, bordes enrollados.
- Zonas en COLOR_0: (0,0,0) acero, r ribete, g remaches, b cuero, r+g costura.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import maximum_filter, uniform_filter, maximum_filter1d, uniform_filter1d

HERE = Path(__file__).parent
for d in ("claude_bodysuits", "claude_guanteletes", "claude_casco_medieval"):
    sys.path.insert(0, str(HERE.parent / d))
import cortes as ct
import generar_guanteletes as dg
import generar_casco_medieval as md

sud, tr, bk, P0 = ct.sud, ct.tr, ct.bk, ct.P0
cs, unit, slab, mirror = md.cs, md.unit, md.slab, md.mirror
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_armaduras_femeninas"
PID = "armadura_femenina"
ZONES = {"acero": (0, 0, 0), "ribete": (1, 0, 0), "remaches": (0, 1, 0), "cuero": (0, 0, 1), "costura": (1, 1, 0)}
D = math.radians

# ---------------- medidas (metros) ----------------
ZC = 0.035                                      # eje del tronco (x = 0, z = ZC); φ: 0 delante, 90 costado izquierdo
NZ = 0.022                                      # eje del cuello (z)
GAP, STEEL, GORJ_T = 0.012, 0.0025, 0.003
FLARE, FLARE_H = 0.011, 0.040                   # el bajo de la chapa se abre (las láminas entran debajo)
ARM_CLEAR = 0.030                               # la chapa (piel) a esto del brazo en reposo
SHOULDER_X = 0.125                              # la banda del hombro llega hasta aquí
UNDER = 0.0040                                  # hueco entre una placa y la de encima (cabe su borde enrollado)
LAMES = [  # (arriba centro, arriba φ=66, bajo centro, bajo φ=66, h arriba, h bajo, hueso)
    (1.152, 1.177, 1.090, 1.118, 0.014, 0.018, "Spine"),
    (1.102, 1.130, 1.035, 1.063, 0.014, 0.018, "Spine"),
    (1.047, 1.075, 0.975, 0.995, 0.018, 0.022, "Hips"),
]
LAME_PHI = 66.0
BAND_PHI = 94.0                                 # la banda baja va de aquí a la espalda (sus puntas, bajo las placas)
PLATE_PHI = (62.0, 98.0)
PIPE_BIG, PIPE_SMALL = 0.004, 0.003
STRAP_W, STRAP_T, STRAP_X = 0.032, 0.004, 0.095
BELT_W, BELT_T, BELT_Y, BELT_PHI = 0.024, 0.0035, 1.065, (38.0, 128.0)
TAB_W, TAB_PHI, TAB_Y = 0.022, 58.0, (1.075, 0.945)

ARMW = sud.arm_w
LEGW = bk.leg_weight()
TORSO = (ARMW < 0.3) & ~sud.hand_like & (sud.main_bone != "Head") & (P0[:, 1] < 1.425) & (LEGW < 0.5)
ARM_KD = cKDTree(P0[ARMW > 0.5])


def smoothstep(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def phi_of(p):
    return np.degrees(np.arctan2(np.abs(p[..., 0]), p[..., 2] - ZC))


def radial_point(phi, y, r):
    a = np.radians(phi)
    phi, y, r = np.broadcast_arrays(a, y, r)
    return np.stack([r * np.sin(phi), y, ZC + r * np.cos(phi)], -1)


def radial_dir(phi):
    a = np.radians(phi)
    return np.stack([np.sin(a), 0 * a, np.cos(a)], -1)


# ---------------- chapa ----------------
def y_neck(psi):
    return 1.405 - 0.017 * np.cos(psi)


def y_bottom(phi):
    """Bajo de la chapa: V bajo el peto, baja hasta 0,99 bajo la placa lateral, recto detrás."""
    phi = np.abs(phi)
    front = 1.140 + (1.165 - 1.140) * np.clip(phi / 62, 0, 1)
    side = 1.165 + (0.990 - 1.165) * smoothstep((phi - 68) / 2)
    back = 0.990 + (1.040 - 0.990) * smoothstep((phi - 94) / 2)
    return np.where(phi < 62, front, np.where(phi < 81, side, back))


def chapa_cuts():
    def neck(V):
        psi = np.arctan2(V[:, 0], V[:, 2] - NZ)
        rn = np.hypot(V[:, 0], V[:, 2] - NZ)
        return np.minimum(V[:, 1] - y_neck(psi), (0.095 - rn) * 0.5)

    def arm(V):
        d, _ = ARM_KD.query(V[:, :3])
        return np.maximum(np.where(np.maximum(V[:, 4], V[:, 5]) > 0.5, 1.0, -1.0), ARM_CLEAR - d)

    shoulder = lambda V: np.where(V[:, 1] > 1.30, np.abs(V[:, 0]) - SHOULDER_X, -1.0)
    low = lambda V: y_bottom(phi_of(V[:, :3])) - V[:, 1]
    return [neck, arm, shoulder, low]


def chapa():
    V, F, loops = ct.cut_skin(chapa_cuts(), (0.96, 1.47))
    q, si, sw, n = bk.on_skin(V)
    lift = y_bottom(phi_of(V)) + FLARE_H - V[:, 1]
    h = GAP + FLARE * smoothstep(lift / FLARE_H)
    O = bk.push_out(q + n * h[:, None], GAP)
    edge = np.zeros(len(O), bool)
    edge[np.concatenate(loops)] = True
    O = bk.push_out(sud.taubin(O, F, edge, 8), GAP)
    v, f, _ = tr.thick_sheet(O, F, STEEL)
    nrm = tr.vertex_normals(O, F)
    kinds = {}
    for lp in loops:
        c = O[lp].mean(0)
        k = "cuello" if c[1] > 1.36 and abs(c[0]) < 0.06 else ("sisa" if abs(c[0]) > 0.06 else "bajo")
        kinds.setdefault(k, []).append(lp)
    print("MEDIDA chapa: %d vértices; bordes %s; y de %.3f a %.3f" % (
        len(O), {k: len(x) for k, x in kinds.items()}, O[:, 1].min(), O[:, 1].max()))
    for lp in kinds.get("sisa", []):
        print("MEDIDA sisa: fondo y = %.3f, |x| máx %.3f" % (O[lp, 1].min(), np.abs(O[lp, 0]).max()))
    return (v, f), O, F, nrm, kinds


class RadialSurf:
    """Radio (alrededor del eje del tronco) de una superficie dada por puntos, en (φ, y): media de los 4 más cercanos."""
    def __init__(self, pts, pick=np.mean):
        self.phi = np.degrees(np.arctan2(pts[:, 0], pts[:, 2] - ZC))
        self.r = np.hypot(pts[:, 0], pts[:, 2] - ZC)
        self.kd = cKDTree(np.c_[np.radians(self.phi) * 0.12, pts[:, 1]])
        self.pick = pick

    def __call__(self, phi, y):
        phi, y = np.broadcast_arrays(np.asarray(phi, float), np.asarray(y, float))
        _, i = self.kd.query(np.c_[np.radians(phi.ravel()) * 0.12, y.ravel()], k=4)
        return self.pick(self.r[i], axis=1).reshape(phi.shape)


# ---------------- piel alisada para las láminas ----------------
PH = np.arange(-180, 180.1, 2.0)
YY = np.arange(0.90, 1.32, 0.004)


def skin_table():
    """Radio de la piel del tronco por (y, φ): lo más lejano de cada casilla, dilatado y alisado fuerte (nunca por
    debajo de la piel)."""
    tri = sud.F0[TORSO[sud.F0].all(1)]
    bary = np.array([(i, j, 4 - i - j) for i in range(5) for j in range(5 - i)], float) / 4
    pts = np.einsum("bk,tkc->tbc", bary, P0[tri]).reshape(-1, 3)
    phi = np.degrees(np.arctan2(pts[:, 0], pts[:, 2] - ZC))
    r = np.hypot(pts[:, 0], pts[:, 2] - ZC)
    iy = np.round((pts[:, 1] - YY[0]) / 0.004).astype(int)
    ip = np.round((phi - PH[0]) / 2.0).astype(int)
    ok = (iy >= 0) & (iy < len(YY))
    raw = np.zeros((len(YY), len(PH)))
    np.maximum.at(raw, (iy[ok], ip[ok]), r[ok])
    for j in range(len(YY)):                                    # casillas vacías: la vecina
        row = raw[j]
        if (row == 0).any() and (row > 0).any():
            good = np.where(row > 0)[0]
            raw[j] = row[good[np.abs(np.arange(len(row))[:, None] - good[None]).argmin(1)]]
    raw = maximum_filter(raw, (3, 3), mode=("nearest", "wrap"))
    s = raw.copy()
    for _ in range(3):
        s = uniform_filter(s, (9, 7), mode=("nearest", "wrap"))
    return np.maximum(s, raw)


SKIN_R = skin_table()


def skin_r(phi, y):
    phi = (np.asarray(phi, float) + 180) % 360 - 180
    fy = np.clip((np.asarray(y, float) - YY[0]) / 0.004, 0, len(YY) - 1.001)
    fp = np.clip((phi - PH[0]) / 2.0, 0, len(PH) - 1.001)
    y0, p0 = fy.astype(int), fp.astype(int)
    ty, tp = fy - y0, fp - p0
    T = SKIN_R
    return (T[y0, p0] * (1 - ty) * (1 - tp) + T[y0 + 1, p0] * ty * (1 - tp) + T[y0, p0 + 1] * (1 - ty) * tp
            + T[y0 + 1, p0 + 1] * ty * tp)


# ---------------- placas de revolución (láminas, banda, placas laterales) ----------------
def grid_faces(nr, nc):
    return cs.faces(nr, nc, False, False)


def radial_plate(phis, top, bot, r_in_fn, thick=STEEL, rows=7, K=3):
    """Rejilla (filas de bot(φ) a top(φ), columnas phis) con radio de dentro r_in_fn(φ, y); grosor hacia fuera."""
    t = np.linspace(0, 1, rows)[:, None]
    PHI = np.tile(phis, (rows, 1))
    Y = bot(phis)[None] + t * (top(phis) - bot(phis))[None]
    RI = r_in_fn(PHI, Y)
    I = radial_point(PHI, Y, RI).reshape(-1, 3)
    O = radial_point(PHI, Y, RI + thick).reshape(-1, 3)
    F = grid_faces(rows, len(phis))
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * radial_dir(PHI.ravel())[F[:, 0]]).sum() < 0:
        F = F[:, ::-1]
    v, f = slab(O, I, F, K, True)
    return (v, f), (PHI, Y, RI)


def lame_line(c, s):
    return lambda phi: c + (s - c) * np.clip(np.abs(phi) / LAME_PHI, 0, 1)


def keel(phi, r):
    x = np.radians(phi) * r
    return 0.005 * np.clip(1 - np.abs(x) / 0.030, 0, 1) ** 1.5


def under(r_in, upper_in, upper_bot, phi, y):
    """Bajo la de encima: donde se solapan, la cara de fuera queda UNDER por dentro de su cara de dentro."""
    lim = upper_in(phi, y) - UNDER - STEEL
    near = y > upper_bot(phi) - 0.004
    return np.where(near, np.minimum(r_in, lim), r_in)


def lames(chapa_in):
    out, prev_in, prev_bot = [], chapa_in, lambda p: y_bottom(p)
    surfs = []
    phis = np.linspace(-LAME_PHI, LAME_PHI, 45)
    for tc, ts, bc, bs, h0, h1, bone in LAMES:
        top, bot = lame_line(tc, ts), lame_line(bc, bs)
        pin, pbot = prev_in, prev_bot

        def r_in(phi, y, top=top, bot=bot, h0=h0, h1=h1, pin=pin, pbot=pbot):
            t = np.clip((top(phi) - y) / (top(phi) - bot(phi)), 0, 1)
            r = skin_r(phi, y) + h0 + (h1 - h0) * t
            r = r + keel(phi, r)
            return np.maximum(under(r, pin, pbot, phi, y), skin_r(phi, y) + 0.004)

        (v, f), (PHI, Y, RI) = radial_plate(phis, top, bot, r_in)
        gap = (RI - skin_r(PHI, Y)).min()
        print("MEDIDA lámina %.3f: cara de dentro a ≥ %.1f mm de la piel alisada" % (tc, gap * 1000))
        pipe = pipe_open(radial_point(PHI[0], Y[0], RI[0] + STEEL / 2), radial_dir(PHI[0]), PIPE_SMALL)
        surf = RadialSurf(radial_point(PHI, Y, RI + STEEL).reshape(-1, 3))
        out.append(((v, f), pipe, bone, surf))
        prev_in = RadialSurf(radial_point(PHI, Y, RI).reshape(-1, 3))
        prev_bot = bot
        surfs.append(surf)
    return out


def band(chapa_in):
    us = np.linspace(BAND_PHI, 360 - BAND_PHI, 49)
    phis = (us + 180) % 360 - 180
    top = lambda p: np.full(np.shape(p), 1.052)
    bot = lambda p: 0.995 - 0.010 * np.clip(1 - np.abs(np.abs(p) - 180) / (180 - BAND_PHI), 0, 1)
    bot_back = lambda p: np.full(np.shape(p), 1.040)

    def r_in(phi, y):
        t = np.clip((1.052 - y) / (1.052 - bot(phi)), 0, 1)
        r = skin_r(phi, y) + 0.018 + 0.004 * t
        return np.maximum(under(r, chapa_in, bot_back, phi, y), skin_r(phi, y) + 0.006)

    # columnas en orden de u (de un costado, por la espalda, al otro); radial_plate usa phis tal cual
    (v, f), (PHI, Y, RI) = radial_plate(phis, top, bot, r_in, rows=6)
    pipe = pipe_open(radial_point(PHI[0], Y[0], RI[0] + STEEL / 2), radial_dir(PHI[0]), PIPE_SMALL)
    return (v, f), pipe, RadialSurf(radial_point(PHI, Y, RI + STEEL).reshape(-1, 3))


# ---------------- tubos ----------------
def ring_sweep(pts, nrm, r, m=8, closed=True):
    t = unit(np.roll(pts, -1, 0) - np.roll(pts, 1, 0)) if closed else unit(np.gradient(pts, axis=0))
    n = unit(nrm - t * (nrm * t).sum(1, keepdims=True))
    b = np.cross(t, n)
    th = np.linspace(0, 2 * math.pi, m, endpoint=False)
    rings = pts[:, None] + r * (np.cos(th)[None, :, None] * n[:, None] + np.sin(th)[None, :, None] * b[:, None])
    if closed:
        return cs.orient_closed(rings.reshape(-1, 3), cs.faces(len(pts), m, True, True))
    return md.tube(rings)


def pipe_open(pts, nrm, r):
    return ring_sweep(pts, nrm, r, 8, closed=False)


def smooth_loop(p, it=4, closed=True):
    p = p.copy()
    for _ in range(it):
        if closed:
            p = 0.5 * p + 0.25 * (np.roll(p, 1, 0) + np.roll(p, -1, 0))
        else:
            p[1:-1] = 0.5 * p[1:-1] + 0.25 * (p[:-2] + p[2:])
    return p


def edge_pipe(O, nrm, lp, r, keep=None):
    """Borde enrollado sobre el canto de la chapa (lp: lazo de O); keep: tramo (máscara) para un tubo abierto."""
    c = smooth_loop(O[lp] - nrm[lp] * STEEL / 2)
    n = unit(smooth_loop(nrm[lp]))
    if keep is None:
        return ring_sweep(c, n, r)
    k = keep(O[lp])
    s = int(np.argmin(k))                                          # empieza fuera del tramo
    c, n, k = np.roll(c, -s, 0), np.roll(n, -s, 0), np.roll(k, -s)
    idx = np.where(k)[0]
    return ring_sweep(c[idx[0]:idx[-1] + 1], n[idx[0]:idx[-1] + 1], r, 8, closed=False)


def plane_section(O, F, x0):
    """Puntos donde la malla corta el plano x = x0."""
    out = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        pa, pb = O[F[:, a]], O[F[:, b]]
        da, db = pa[:, 0] - x0, pb[:, 0] - x0
        m = da * db < 0
        t = (da[m] / (da[m] - db[m]))[:, None]
        out.append(pa[m] + (pb[m] - pa[m]) * t)
    return np.unique(np.round(np.concatenate(out), 6), axis=0)


def crest(O, F, nrm, front, h, w):
    """Arista (delante) o costura (detrás): perfil en tejado barrido por x = 0 sobre la chapa."""
    p = plane_section(O, F, 0.0)
    p = p[(p[:, 2] > ZC) == front]
    p = p[np.argsort(-p[:, 1])]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    q = np.arange(0.004, s[-1] - 0.004, 0.004)
    p = np.stack([np.interp(q, s, p[:, k]) for k in range(3)], 1)
    p = smooth_loop(p, 6, closed=False)
    _, i = cKDTree(O).query(p, k=4)
    n = unit(nrm[i].mean(1))
    t = unit(np.gradient(p, axis=0))
    b = unit(np.cross(t, n))
    hh = np.full(len(p), h)
    if front:
        hh = h + 0.002 * smoothstep((1.27 - p[:, 1]) / 0.03) * smoothstep((p[:, 1] - 1.16) / 0.03)
    prof = [(-0.001, -w), (0.3, -0.45 * w), (0.75, -0.15 * w), (1.0, 0.0), (0.75, 0.15 * w), (0.3, 0.45 * w),
            (-0.001, w)]
    rings = np.stack([p + n * (a * hh[:, None] if a > 0 else a) + b * c for a, c in prof], 1)
    return md.tube(rings)


# ---------------- gorjal ----------------
def gorjal(O, neck_loop):
    Q = O[neck_loop]                                               # borde del cuello de la chapa
    psi_q = np.arctan2(Q[:, 0], Q[:, 2] - NZ)
    o = np.argsort(psi_q)
    psi_q, yq, rq = psi_q[o], Q[o, 1], np.hypot(Q[o, 0], Q[o, 2] - NZ)
    neck = (P0[:, 1] > 1.36) & (P0[:, 1] < 1.50) & (np.hypot(P0[:, 0], P0[:, 2] - NZ) < 0.10) & (ARMW < 0.3)
    N = P0[neck]
    kn = cKDTree(np.c_[np.arctan2(N[:, 0], N[:, 2] - NZ) * 0.07, N[:, 1]])
    rn = np.hypot(N[:, 0], N[:, 2] - NZ)
    psi = np.linspace(-math.pi, math.pi, 72, endpoint=False)
    yb = np.interp(psi, psi_q, yq, period=2 * math.pi) - 0.003
    yt = 1.44575 - 0.0235 * np.cos(psi) - 0.00425 * np.cos(2 * psi)
    rb = np.interp(psi, psi_q, rq, period=2 * math.pi) + 0.003
    re = 1 / np.sqrt((np.sin(psi) / 0.069) ** 2 + (np.cos(psi) / 0.068) ** 2)
    rows = 8
    t = np.linspace(0, 1, rows)[:, None]
    Y = yb[None] + t * (yt - yb)[None]
    R = rb[None] + (re - rb)[None] * smoothstep(t * 1.6)
    _, j = kn.query(np.c_[np.tile(psi, rows) * 0.07, Y.ravel()], k=6)
    R = np.maximum(R, rn[j].max(1).reshape(R.shape) + 0.016)
    R = R + 0.003 * np.clip(1 - np.abs(psi) / 0.25, 0, 1)[None] * t
    d = np.stack([np.sin(psi), 0 * psi, np.cos(psi)], -1)
    ring = lambda r: (np.array([0, 0, NZ]) + d[None] * r[..., None] + np.stack([0 * Y, Y, 0 * Y], -1)).reshape(-1, 3)
    I, Ov = ring(R), ring(R + GORJ_T)
    F = cs.faces(rows, len(psi), False, True)
    fn = np.cross(Ov[F[:, 1]] - Ov[F[:, 0]], Ov[F[:, 2]] - Ov[F[:, 0]])
    if (fn * np.tile(d, (rows, 1))[F[:, 0]]).sum() < 0:
        F = F[:, ::-1]
    parts = [(slab(Ov, I, F, 3, True), "acero")]
    top = np.array([0, 0, NZ]) + d * (R[-1] + GORJ_T / 2)[:, None] + np.stack([0 * yt, yt, 0 * yt], -1)
    parts.append((ring_sweep(smooth_loop(top, 2), d, PIPE_BIG), "ribete"))
    for k in range(16):
        a = -math.pi + (k + 0.5) * 2 * math.pi / 16
        ii = int(np.argmin(np.abs((psi - a + math.pi) % (2 * math.pi) - math.pi)))
        yr = yt[ii] - 0.012
        rr = np.interp(yr, Y[:, ii], R[:, ii]) + GORJ_T
        p = np.array([math.sin(a) * rr, yr, NZ + math.cos(a) * rr])
        parts.append((md.rivet(p, np.array([math.sin(a), 0, math.cos(a)]), 0.004, 0.0022), "remaches"))
    print("MEDIDA gorjal: radio de dentro %.3f–%.3f; alto delante %.3f, detrás %.3f" % (
        R.min(), R.max(), yt[36] - yb[36], yt[0] - yb[0]))
    return parts


# ---------------- placa lateral (lado izquierdo) ----------------
def side_plate(sisa_loops, O, surfs):
    sis = np.concatenate([O[lp] for lp in sisa_loops])
    sis = sis[sis[:, 0] > 0]
    sphi = phi_of(sis)
    phis = np.linspace(PLATE_PHI[0], PLATE_PHI[1], 13)
    top_y = np.array([sis[np.abs(sphi - p) < 3, 1].min() if (np.abs(sphi - p) < 3).any() else 1.25 for p in phis])
    top_y = np.minimum(top_y - 0.012, 1.25)
    top_y = uniform_filter1d(top_y, 3, mode="nearest")
    rc = 0.008
    span = np.radians(PLATE_PHI[1] - PLATE_PHI[0]) * 0.13

    def bot(p):
        s = np.minimum(p - PLATE_PHI[0], PLATE_PHI[1] - p) / (PLATE_PHI[1] - PLATE_PHI[0]) * span
        return 0.990 + rc * (1 - np.sqrt(np.clip(1 - (np.clip(rc - s, 0, rc) / rc) ** 2, 0, 1)))

    top = lambda p: np.interp(p, phis, top_y)
    rows, cols = 24, 13
    t = np.linspace(0, 1, rows)[:, None]
    PHI = np.tile(phis, (rows, 1))
    Y = bot(phis)[None] + t * (top(phis) - bot(phis))[None]
    base = np.max([s(PHI, Y) for s in surfs], 0)
    base = maximum_filter(base, (3, 3), mode="nearest") + 0.0008
    (v, f), _ = radial_plate(phis, top, bot, lambda P, YY_: base, rows=rows)
    rv = []
    for y in (1.170, 1.095):
        r = float(np.max([s(80.0, y) for s in surfs])) + 0.0008 + STEEL
        rv.append(md.rivet(radial_point(80.0, y, r), radial_dir(80.0), 0.0035, 0.0022))
    print("MEDIDA placa lateral: de y = %.3f a %.3f" % (0.99, top_y.max()))
    return (v, f), rv, RadialSurf(radial_point(PHI, Y, base + STEEL).reshape(-1, 3))


# ---------------- cuero ----------------
def box8(c, t, b, n, half):
    s = np.array([[i, j, k] for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)], float)
    v = c + s[:, :1] * t * half[0] + s[:, 1:2] * b * half[1] + s[:, 2:] * n * half[2]
    f = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1],
                  [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
    return cs.orient_closed(v, f)


def resample(p, step):
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    q = np.linspace(0, s[-1], max(int(s[-1] / step), 2) + 1)
    return np.stack([np.interp(q, s, p[:, k]) for k in range(3)], 1), s[-1]


def strap(c, n, w, t, gap=0.0005, cols=5):
    """Tira de cuero con las dos puntas redondas sobre la línea c (normales n), con puntadas. Devuelve la tira y las
    puntadas."""
    c, L = resample(c, 0.004)
    _, i = cKDTree(c).query(c)
    n = unit(np.array([np.interp(np.arange(len(c)), np.linspace(0, len(c) - 1, len(n)), n[:, k]) for k in range(3)]).T)
    tg = unit(np.gradient(c, axis=0))
    n = unit(n - tg * (n * tg).sum(1, keepdims=True))
    b = unit(np.cross(tg, n))
    s = np.linspace(0, L, len(c))
    R = w / 2
    e = np.minimum(s, L - s)
    hw = R * np.sqrt(np.clip(1 - (np.clip(R - e, 0, R) / R) ** 2, 0.04, 1))
    u = np.linspace(-1, 1, cols)
    G = c[:, None] + b[:, None] * (hw[:, None, None] * u[None, :, None])
    I = (G + n[:, None] * gap).reshape(-1, 3)
    Ov = (G + n[:, None] * (gap + t)).reshape(-1, 3)
    F = grid_faces(len(c), cols)
    fn = np.cross(Ov[F[:, 1]] - Ov[F[:, 0]], Ov[F[:, 2]] - Ov[F[:, 0]])
    if (fn * np.repeat(n, cols, 0)[F[:, 0]]).sum() < 0:
        F = F[:, ::-1]
    body = slab(Ov, I, F, 2, True)
    # puntadas: por el contorno, 4 mm por dentro, cada 7 mm
    inset = np.maximum(hw - 0.004, 0)
    side = lambda sg: c + b * (sg * inset)[:, None]
    loop = np.concatenate([side(1), side(-1)[::-1]])
    loop, Ll = resample(np.concatenate([loop, loop[:1]]), 0.007)
    loop = loop[:-1]
    _, ii = cKDTree(c).query(loop)
    stitches = []
    lt = unit(np.roll(loop, -1, 0) - np.roll(loop, 1, 0))
    for k in range(len(loop)):
        nn = n[ii[k]]
        bb = unit(np.cross(lt[k], nn))
        stitches.append(box8(loop[k] + nn * (gap + t + 0.0002), lt[k], bb, nn, (0.002, 0.0006, 0.00045)))
    return body, stitches


def shoulder_strap(O, F, nrm):
    p = plane_section(O, F, STRAP_X)
    p = p[p[:, 1] > 1.25]
    ang = np.arctan2(p[:, 1] - 1.25, p[:, 2] - 0.025)
    p = p[np.argsort(ang)]
    keep = np.where(p[:, 2] > 0.025, p[:, 1] >= 1.290, p[:, 1] >= 1.300)
    p = p[keep]
    p = smooth_loop(resample(p, 0.004)[0], 4, closed=False)
    _, i = cKDTree(O).query(p, k=4)
    n = unit(nrm[i].mean(1))
    return strap(p, n, STRAP_W, STRAP_T)


def max_surf(surfs, phi, y):
    return np.max([s(phi, y) for s in surfs], 0)


def tab(surfs):
    """Lengüeta (lado izquierdo): vertical en TAB_PHI, sobre las láminas y colgando por debajo del bajo."""
    ys = np.arange(TAB_Y[0], TAB_Y[1] - 1e-9, -0.004)
    hw = TAB_W / 2 / 0.13
    r = np.max([max_surf(surfs, TAB_PHI + d, ys) for d in np.linspace(-np.degrees(hw), np.degrees(hw), 5)], 0)
    low = 0.975 + (0.995 - 0.975) * TAB_PHI / LAME_PHI
    last = r[ys >= low + 0.004][-1]
    r = np.where(ys < low + 0.004, last + 0.004, r)
    r = uniform_filter1d(maximum_filter1d(r, 7, mode="nearest"), 5, mode="nearest")
    c = radial_point(TAB_PHI, ys, r)
    body, st = strap(c, radial_dir(np.full(len(ys), TAB_PHI)), TAB_W, BELT_T)
    outer = RadialSurf(np.concatenate([c + radial_dir(np.full(len(ys), TAB_PHI)) * (0.0005 + BELT_T)] +
                                      [c + radial_dir(np.full(len(ys), TAB_PHI)) * (0.0005 + BELT_T)
                                       + np.cross(np.array([0, 1.0, 0]), radial_dir(np.full(len(ys), TAB_PHI))) * s
                                       for s in (-TAB_W / 2, TAB_W / 2)]))
    return body, st, outer


def belt(surfs):
    phis = np.arange(BELT_PHI[0], BELT_PHI[1] + 0.01, 1.0)
    r = np.max([max_surf(surfs, phis, BELT_Y + d) for d in (-0.012, -0.006, 0, 0.006, 0.012)], 0)
    r = uniform_filter1d(maximum_filter1d(r, 9, mode="nearest"), 5, mode="nearest")
    c = radial_point(phis, BELT_Y, r)
    return strap(c, radial_dir(phis), BELT_W, BELT_T)


# ---------------- montaje ----------------
def anchors(v, rigid):
    if rigid:
        si, sw = sud.nearest_skin(v.mean(0)[None], 8, TORSO)
        return np.repeat(si, len(v), 0), np.repeat(sw, len(v), 0)
    return sud.nearest_skin(v, 8, TORSO)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    parts = []                                                     # ((v, f), zona, hueso o None, en bloque)
    sheet, O, F, nrm, kinds = chapa()
    parts.append((sheet, "acero", None, False))
    parts.append((crest(O, F, nrm, True, 0.004, 0.012), "acero", None, False))
    parts.append((crest(O, F, nrm, False, 0.0015, 0.006), "acero", None, False))
    for lp in kinds.get("sisa", []):
        parts.append((edge_pipe(O, nrm, lp, PIPE_BIG), "ribete", None, False))
    for lp in kinds.get("bajo", []):
        parts.append((edge_pipe(O, nrm, lp, PIPE_SMALL, keep=lambda p: (phi_of(p) < 61) & (p[:, 2] > ZC)),
                      "ribete", None, False))
    for vf, z in gorjal(O, kinds["cuello"][0]):
        parts.append((vf, z, "UpperChest", True))
    I_chapa = O - nrm * STEEL
    chapa_in = RadialSurf(I_chapa, np.min)
    chapa_out = RadialSurf(O, np.max)
    lam = lames(chapa_in)
    for (vf, pipe, bone, _) in lam:
        parts += [(vf, "acero", bone, True), (pipe, "ribete", bone, True)]
    bvf, bpipe, band_out = band(chapa_in)
    parts += [(bvf, "acero", "Hips", True), (bpipe, "ribete", "Hips", True)]
    surfs = [chapa_out, band_out] + [x[3] for x in lam]
    left = []
    pl, prv, plate_out = side_plate(kinds.get("sisa", []), O, surfs)
    left.append((pl, "acero", None, False))
    left += [(r, "remaches", None, True) for r in prv]
    tb, tst, tab_out = tab([s for s in surfs] + [plate_out])
    left.append((tb, "cuero", "Hips", True))
    left += [(s, "costura", "Hips", True) for s in tst]
    bl, bst = belt(surfs + [plate_out, tab_out])
    left.append((bl, "cuero", None, False))
    left += [(s, "costura", None, False) for s in bst]
    sh, sst = shoulder_strap(O, F, nrm)
    left.append((sh, "cuero", None, False))
    left += [(s, "costura", None, False) for s in sst]
    for vf, z, bone, rigid in left:
        parts.append((vf, z, bone, rigid))
        parts.append((mirror(vf), z, bone, rigid))
    jn = sud.JN.index
    V, Fs, C, bones, SI, SW, base = [], [], [], [], [], [], 0
    stitches = 0
    for (v, f), z, bone, rigid in parts:
        v = np.asarray(v, float)
        if not np.isfinite(v).all():
            print("AVISO pieza con NaN:", z, bone, len(v))
        si, sw = anchors(v, rigid)
        V.append(v)
        Fs.append(np.asarray(f, int) + base)
        C.append(np.tile(ZONES[z] + (1,), (len(v), 1)))
        bones.append(np.full(len(v), jn(bone) if bone else -1))
        SI.append(si)
        SW.append(sw)
        base += len(v)
        stitches += z == "costura"
    V, Fs, C = np.concatenate(V), np.concatenate(Fs), np.concatenate(C).astype(float)
    bones, SI, SW = np.concatenate(bones), np.concatenate(SI), np.concatenate(SW)
    d, _ = cKDTree(P0[TORSO]).query(V)
    da, _ = ARM_KD.query(V)
    print("MEDIDA acero a la piel del tronco: mín %.1f mm; a los brazos: mín %.1f mm; %d puntadas" % (
        d.min() * 1000, da.min() * 1000, stitches))
    print("MEDIDA tamaño: x %.3f…%.3f, y %.3f…%.3f, z %.3f…%.3f" % (
        V[:, 0].min(), V[:, 0].max(), V[:, 1].min(), V[:, 1].max(), V[:, 2].min(), V[:, 2].max()))
    dg.OUT, dg.PID = OUT, PID
    sha, _, mapa = dg.write(V, Fs, C, SI, SW, bones, own=())
    cards = [tr.card(PID, "Coraza femenina de acero", sha, [0.54, 0.56, 0.58], "ropa", "ropa_exterior", mapa=mapa)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_armaduras_femeninas",
            "nombre": "Armaduras femeninas (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
