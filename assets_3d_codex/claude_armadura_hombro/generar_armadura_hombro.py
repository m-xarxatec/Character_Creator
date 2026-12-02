"""Armadura de hombros de acero (ficha: planos/fichas/armadura_hombro.md), **ceñida** (decidido por el responsable:
~2 cm de aire sobre el brazo, no cabe una manga abullonada debajo).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_armadura_hombro.py
Escribe godot/packs/claude_armaduras_hombro/: armadura_hombro, **una sola pieza** en la ranura «accesorio», con mapa
del cuerpo.
- Gola (con arista, cordón y remaches) y aletas: rígidas con `UpperChest`. Superficie medida desde un punto del pecho:
  la piel + 1,2 cm, alisada.
- Copa y fila 1: rígidas con `Shoulder`; filas 2 a 4: con `UpperArm`. Copa, fila 1 y fila 2 son esferas centradas en
  la articulación del brazo (J), una dentro de otra: al girar el brazo, la fila 2 entra bajo la 1 sin tocarla. Filas 3
  y 4: superficies de revolución alrededor del brazo. 5 placas por fila con marco, triángulo y remaches.
- Zonas en COLOR_0: (0,0,0) acero, r ribete, g remaches, b cuero.
- Lado izquierdo y su espejo. Formas con el mapa del cuerpo (anclas de su zona de piel; cada placa, en bloque).
Usa la infraestructura de los guanteletes (pesos, .glb y mapa) y del casco medieval (parches, superficies, remaches).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_guanteletes", "claude_casco_medieval"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_guanteletes as dg
import generar_casco_medieval as md

sud, tr = dg.sud, dg.tr
unit, slab, tube, smooth = md.unit, md.slab, md.tube, md.smooth
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_armaduras_hombro"
PID = "armadura_hombro"
ZONES = {"acero": (0, 0, 0), "ribete": (1, 0, 0), "remaches": (0, 1, 0), "cuero": (0, 0, 1)}
D = math.radians

# ---------------- cuerpo ----------------
P0 = sud.P0
J = sud.joint_pos("LeftUpperArm")
ELBOW = sud.joint_pos("LeftLowerArm")
NECK = sud.joint_pos("Neck")
U = unit(ELBOW - J)
L_ARM = np.linalg.norm(ELBOW - J)
E_F = unit(np.array([0, 0, 1.0]) - U * U[2])                   # a = +90°: delante
E_O = np.cross(E_F, U)                                         # a = 0: fuera y arriba
if E_O[1] < 0:
    E_O = -E_O
ARMW = sud.bone_weight(["LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"])
HEADW = sud.bone_weight(["Head"])

# ---------------- medidas (metros) ----------------
STEEL = 0.0022
R_CAP, R_ROW1, R_ROW2 = 0.110, 0.104, 0.098                    # caras de dentro (esferas en J): paso 6 mm
ROWS = [  # (hueso, tipo, arriba, abajo, cara de dentro)
    ("LeftShoulder", "esfera", D(92), D(72), R_ROW1),
    ("LeftUpperArm", "esfera", D(76), D(56), R_ROW2),
    ("LeftUpperArm", "revol", 0.22, 0.36, (0.075, 0.078)),
    ("LeftUpperArm", "revol", 0.32, 0.46, (0.071, 0.074)),
]
A_SPAN, N_PLATES, OVERLAP = D(100), 5, D(1.5)
PLATE_STEP = 0.0015                                            # la placa del centro encima de sus vecinas
GOLA_GAP, GOLA_T = 0.012, 0.003
O_GOLA = np.array([0.0, 1.33, 0.0])                            # desde aquí se mide la gola


def adir(a, beta):
    """Dirección desde J: β con el eje del brazo, a alrededor de él (0 fuera y arriba, +90° delante)."""
    a, beta = np.broadcast_arrays(np.asarray(a, float), np.asarray(beta, float))
    radial = np.cos(a)[..., None] * E_O + np.sin(a)[..., None] * E_F
    return np.cos(beta)[..., None] * U + np.sin(beta)[..., None] * radial


# piel vista desde J (para la copa) y desde el pecho (para la gola)
_d = P0 - J
_r = np.linalg.norm(_d, axis=1)
_beta = np.arccos(np.clip(_d @ U / _r, -1, 1))
_rad = _d - np.outer(_d @ U, U)
_a = np.arctan2(_rad @ E_F, _rad @ E_O)
_near = (_r < 0.25) & (HEADW < 0.3) & (P0[:, 0] > -0.02)
SKIN_J = md.bins_field(_a[_near], _beta[_near], _r[_near], D(4), 0.0, D(4), 46)

_g = P0 - O_GOLA
_gr = np.linalg.norm(_g, axis=1)
_gaz, _gel = np.arctan2(_g[:, 0], _g[:, 2]), np.arcsin(_g[:, 1] / _gr)
_gm = ((ARMW < 0.3) | (np.abs(P0[:, 0]) < 0.17)) & (HEADW < 0.3) & (P0[:, 1] > 1.20) & (P0[:, 1] < 1.48)
SKIN_G = md.bins_field(_gaz[_gm], _gel[_gm], _gr[_gm] + GOLA_GAP, D(3), -math.pi / 2, D(3), 61)


def gdir(az, el):
    return np.stack([np.cos(el) * np.sin(az), np.sin(el), np.cos(el) * np.cos(az)], -1)


def gola_r(az, el):
    """Radio de la gola (piel + hueco); donde no hay piel (el brazo, quitado), no baja de 7 cm."""
    return np.maximum(SKIN_G(az, el), 0.07)


GOLA = md.Surf(lambda az, el: O_GOLA + gdir(az, el) * gola_r(az, el)[..., None], lambda p: O_GOLA)


def on_gola(p_from, p_to, n=40):
    """Punto de la gola en el segmento de p_from (dentro) a p_to (fuera): bisección."""
    lo, hi = np.zeros(len(p_from)), np.ones(len(p_from))
    for _ in range(n):
        m = (lo + hi) / 2
        q = p_from + (p_to - p_from) * m[:, None]
        d = q - O_GOLA
        r = np.linalg.norm(d, axis=1)
        inside = r < gola_r(np.arctan2(d[:, 0], d[:, 2]), np.arcsin(d[:, 1] / r))
        lo, hi = np.where(inside, m, lo), np.where(inside, hi, m)
    q = p_from + (p_to - p_from) * lo[:, None]
    d = q - O_GOLA
    r = np.linalg.norm(d, axis=1)
    az, el = np.arctan2(d[:, 0], d[:, 2]), np.arcsin(d[:, 1] / r)
    return GOLA(az, el), GOLA.normal(az, el)


# ---------------- 4.1 gola ----------------
def y_neck(p):
    a = np.degrees(np.abs(np.arctan2(p[..., 0], p[..., 2] - NECK[2])))
    return np.interp(a, [0, 35, 90, 180], [1.378, 1.418, 1.432, 1.448])


def y_low(p):
    x = np.abs(p[..., 0])
    front = 1.255 + 0.080 * np.clip(x / 0.150, 0, 1)
    back = np.interp(x, [0, 0.055, 0.115, 0.150], [1.262, 1.305, 1.280, 1.290])
    return np.where(p[..., 2] > NECK[2], front, back)


def gola_region(p):
    return np.maximum(np.maximum(p[..., 1] - y_neck(p), y_low(p) - p[..., 1]), np.abs(p[..., 0]) - 0.135)


def ridge(p):
    w = np.clip(1 - np.abs(p[..., 0]) / 0.030, 0, 1) ** 1.5
    return np.where(p[..., 2] > NECK[2], 0.006, 0.003) * w


def gola():
    az = np.linspace(-math.pi, math.pi, 72, endpoint=False)
    el = np.arange(D(-40), D(70), D(3))
    return md.patch(GOLA, az, el, gola_region, lambda p: GOLA_T + ridge(p), 0.0, K=3, inner=True, wrap=True)


def gola_edges():
    """Puntos del borde del cuello y del bajo sobre la cara de fuera de la gola, en orden (|x| ≤ 0,135)."""
    neck = []
    for a in np.radians(np.linspace(-150, 150, 120)):
        y = float(y_neck(np.array([math.sin(a), 0, math.cos(a) + NECK[2]])))
        d = np.array([math.sin(a), 0, math.cos(a)])
        neck.append((np.array([0, y, NECK[2]]) + d * 0.02, np.array([0, y, NECK[2]]) + d * 0.25))
    a, b = map(np.array, zip(*neck))
    pn, nn = on_gola(a, b)
    keep = np.abs(pn[:, 0]) <= 0.135
    xs = np.linspace(-0.135, 0.135, 90)
    out = []
    for side in (1, -1):
        y = y_low(np.stack([xs, 0 * xs, np.full_like(xs, side)], -1))
        pa = np.stack([xs * 0.3, y, np.full_like(xs, NECK[2])], -1)
        pb = np.stack([xs, y, np.full_like(xs, NECK[2] + side * 0.25)], -1)
        out.append(on_gola(pa, pb))
    return (pn[keep], nn[keep]), out


def cord(p, n, r=0.0035):
    """Cordón con muescas cada 12 mm (radio 0,0022 en tramos de 3 mm)."""
    p = md.v2.catmull(p, max(len(p) * 2, 8))
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    notch = np.exp(-((np.mod(s, 0.012) - 0.006) / 0.0015) ** 2)
    rr = r - (r - 0.0022) * notch
    t = unit(np.gradient(p, axis=0))
    ref = np.array([0, 1.0, 0])
    b = unit(np.cross(t, ref))
    m = np.cross(b, t)
    th = np.linspace(0, 2 * math.pi, 8, endpoint=False)
    return tube(np.stack([p + rr[:, None] * (math.cos(a) * m + math.sin(a) * b) for a in th], 1))


# ---------------- 4.8 aletas ----------------
def fin():
    zs = np.linspace(-0.035, 0.065, 15)
    x0 = 0.100
    base, _ = on_gola(np.stack([np.full_like(zs, x0), np.full_like(zs, 1.33), zs], -1),
                      np.stack([np.full_like(zs, x0), np.full_like(zs, 1.50), zs], -1))
    w = np.linspace(-1, 1, len(zs))
    h = 0.060 * (1 - w ** 2) ** 0.6
    v = np.linspace(0, 1, 10)
    lean = np.clip(v - 0.5, 0, None) * math.tan(D(12)) * 2
    pts = base[:, None] + np.array([0, 1.0, 0]) * (v[None] * h[:, None])[..., None] \
        + np.array([1.0, 0, 0]) * (lean[None] * h[:, None])[..., None]
    pts[:, :, 1] -= 0.004                                     # la base entra en la gola
    F = md.cs.faces(len(zs), len(v), False, False)
    O = (pts + np.array([0.0014, 0, 0])).reshape(-1, 3)
    I = (pts - np.array([0.0014, 0, 0])).reshape(-1, 3)
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if fn[:, 0].sum() < 0:
        F = F[:, ::-1]
    sail = slab(O, I, F, K=2, inner=True)
    top = pts[:, -1]
    rim = md.v2.tube(np.stack([top + 0.003 * (math.cos(a) * np.array([1.0, 0, 0]) + math.sin(a) * np.array([0, 1.0, 0]))
                               for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)], 1))
    inner = pts[2:-2, 1:-2] - np.array([0.0016, 0, 0])
    Fi = md.cs.faces(inner.shape[0], inner.shape[1], False, False)
    Oi = inner.reshape(-1, 3)
    Ii = Oi + np.array([0.0012, 0, 0])
    fn = np.cross(Oi[Fi[:, 1]] - Oi[Fi[:, 0]], Oi[Fi[:, 2]] - Oi[Fi[:, 0]])
    if fn[:, 0].sum() > 0:
        Fi = Fi[:, ::-1]
    lining = slab(Oi, Ii, Fi, K=1, inner=True)
    return sail, rim, lining


def rivet(p, n, r, h):
    """Remache ligero: casquete de 8 lados y 3 anillos, embebido 0,5 mm."""
    th = np.linspace(0, math.pi / 2, 4)
    prof = [(0.0005, -0.0005)] + [(r * math.cos(a), h * math.sin(a)) for a in th[:-1]] + [(0.0005, h)]
    return md.cs.lathe(prof, p, n, 8)


# ---------------- 4.3 copa y 4.5 filas ----------------
def _cap_floor(gap=0.024, step=D(2)):
    """Radio mínimo de la copa en cada (a, β): se empuja hacia fuera hasta que el punto queda a gap de la piel
    (distancia de verdad, no por casillas: cerca del cuello los rayos desde J rozan el trapecio)."""
    from scipy.interpolate import RegularGridInterpolator
    from scipy.ndimage import maximum_filter, uniform_filter
    aa = np.arange(-A_SPAN - D(14), A_SPAN + D(14.1), step)
    bb = np.arange(D(78), D(179), step)
    A, B = np.meshgrid(aa, bb, indexing="ij")
    d = adir(A, B)
    R = np.maximum(R_CAP * (1 - smooth(D(125), D(150), B)), SKIN_J(A, B) + 0.030)
    tree = cKDTree(P0[HEADW < 0.3])
    for _ in range(60):
        dist, _ = tree.query((J + d * R[..., None]).reshape(-1, 3))
        R = R + np.where(dist.reshape(R.shape) < gap, 0.0015, 0.0)
    R = uniform_filter(maximum_filter(R, 5, mode="nearest"), 3, mode="nearest")
    return RegularGridInterpolator((aa, bb), R, bounds_error=False, fill_value=None)


_CAPF = _cap_floor()


def cap_R(a, beta):
    a, beta = np.broadcast_arrays(np.asarray(a, float), np.asarray(beta, float))
    return _CAPF(np.stack([a, beta], -1))


CAP = md.Surf(lambda a, beta: J + adir(a, beta) * cap_R(a, beta)[..., None], lambda p: J)


def cap():
    def region(p):
        d = p - J
        beta = np.arccos(np.clip((unit(d) * U).sum(-1), -1, 1))
        rad = d - (d * U).sum(-1, keepdims=True) * U
        a = np.arctan2((rad * E_F).sum(-1), (rad * E_O).sum(-1))
        return np.maximum(np.maximum((D(88) - beta) * 0.11, 0.115 - p[..., 0]), (np.abs(a) - A_SPAN) * 0.11)
    a = np.arange(-A_SPAN - D(6), A_SPAN + D(6.1), D(5))
    beta = np.arange(D(84), D(175), D(3))
    return md.patch(CAP, a, beta, region, STEEL, 0.0, K=2, inner=True)


def row_point(row, a, s, h=0.0):
    """Punto de la superficie guía de una fila: s de 0 (arriba) a 1 (abajo)."""
    bone, kind, top, bot, R = row
    if kind == "esfera":
        beta = top + (bot - top) * s
        d = adir(a, beta)
        return J + d * (R + np.broadcast_to(np.asarray(h, float), d.shape[:-1]))[..., None], d
    t = top + (bot - top) * s
    rho = R[0] + (R[1] - R[0]) * s
    radial = np.cos(a)[..., None] * E_O + np.sin(a)[..., None] * E_F
    base = J + U * (t * L_ARM)[..., None]
    return base + radial * (rho + np.broadcast_to(np.asarray(h, float), radial.shape[:-1]))[..., None], radial


def plates(row_i):
    """Las 5 placas de una fila: (malla de la placa, marco, triángulo, remaches, centro)."""
    row = ROWS[row_i]
    width = 2 * A_SPAN / N_PLATES
    out = []
    for k in range(N_PLATES):
        c = -A_SPAN + width * (k + 0.5)
        lift = PLATE_STEP * (2 - abs(k - 2))
        a = np.linspace(c - width / 2 - OVERLAP, c + width / 2 + OVERLAP, 10)
        s = np.linspace(0, 1, 7)
        A, S = np.meshgrid(a, s)
        bulge = 0.004 * np.sin(np.pi * (A - a[0]) / (a[-1] - a[0])) * np.sin(np.pi * S)
        O, n = row_point(row, A, S, lift + STEEL + bulge)
        I, _ = row_point(row, A, S, lift + bulge)
        F = md.cs.faces(len(s), len(a), False, False)
        O, I = O.reshape(-1, 3), I.reshape(-1, 3)
        F = md.v2.outward(O, F, J)
        plate = slab(O, I, F, K=2, inner=True)
        # marco: tira por el borde, 2 mm dentro
        ia, ib = a[0] + D(1.2), a[-1] - D(1.2)
        loop_a = np.concatenate([np.linspace(ia, ib, 10), np.full(5, ib), np.linspace(ib, ia, 10), np.full(5, ia)])
        loop_s = np.concatenate([np.full(10, 0.06), np.linspace(0.06, 0.94, 5), np.full(10, 0.94), np.linspace(0.94, 0.06, 5)])
        bl = 0.004 * np.sin(np.pi * (loop_a - a[0]) / (a[-1] - a[0])) * np.sin(np.pi * loop_s)
        pp, nn = row_point(row, loop_a, loop_s, lift + STEEL + bl)
        frame = ribbon_loop(pp, nn, 0.006, -0.0005, 0.0012)
        # triángulo con la punta abajo, en el centro
        side = 0.020 - 0.001 * row_i
        cp, cn = row_point(row, np.array(c), np.array(0.5), lift + STEEL + 0.004)
        cn = unit(cp - (J if row[1] == "esfera" else J + U * (U @ (cp - J))))
        down = unit(row_point(row, np.array(c), np.array(0.6))[0] - row_point(row, np.array(c), np.array(0.4))[0])
        across = np.cross(cn, down)
        tri = [cp - down * side * 0.29 + across * side / 2, cp - down * side * 0.29 - across * side / 2, cp + down * side * 0.58]
        tv = np.array(tri + [q + cn * 0.0010 for q in tri]) - cn * 0.0004
        tf = np.array([[0, 1, 2], [3, 5, 4], [0, 3, 4], [0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 3], [2, 3, 0]])
        trig = md.cs.orient_closed(tv, tf)
        # remaches: 4 esquinas y 2 en los bordes largos
        rv = []
        for ra, rs in ((ia + D(2), 0.15), (ib - D(2), 0.15), (ia + D(2), 0.85), (ib - D(2), 0.85), (c, 0.12), (c, 0.88)):
            bl = 0.004 * math.sin(math.pi * (ra - a[0]) / (a[-1] - a[0])) * math.sin(math.pi * rs)
            rp, rn = row_point(row, np.array(ra), np.array(rs), lift + STEEL + bl + 0.0012)
            rn = unit(rp - (J if row[1] == "esfera" else J + U * (U @ (rp - J))))
            rv.append(rivet(rp, rn, 0.0032, 0.0018))
        out.append((plate, frame, trig, rv, cp))
    return out


def ribbon_loop(p, n, width, h0, h1):
    keep = np.r_[True, np.linalg.norm(np.diff(p, axis=0), axis=1) > 1e-6]   # sin puntos repetidos (esquinas)
    p, n = p[keep], n[keep]
    if np.linalg.norm(p[-1] - p[0]) < 1e-6:
        p, n = p[:-1], n[:-1]
    p = np.concatenate([p, p[:1]])
    n = np.concatenate([n, n[:1]])
    t = unit(np.gradient(p, axis=0))
    b = unit(np.cross(t, n))
    prof = [(-1, h0), (1, h0), (1, h1), (-1, h1)]
    return tube(np.stack([p + b * (width / 2 * s) + n * h for s, h in prof], 1))


def beta_at_x(a, x, lo=D(93), hi=D(178)):
    """β de la copa donde su x vale x, en cada acimut a (bisección; x baja al subir β)."""
    lo, hi = np.full_like(a, lo), np.full_like(a, hi)
    for _ in range(30):
        m = (lo + hi) / 2
        out = CAP(a, m)[..., 0] > x
        lo, hi = np.where(out, m, lo), np.where(out, hi, m)
    return (lo + hi) / 2


def cap_frame():
    """Marco de la copa (tira 10 mm dentro del borde: abajo, delante, detrás y junto al cuello) y 12 remaches."""
    a0, a1 = -A_SPAN + D(6), A_SPAN - D(6)
    top = lambda a: beta_at_x(np.asarray(a, float), 0.125)
    side = lambda a: np.linspace(D(93), float(top(np.array([a]))[0]), 12)
    a = np.concatenate([np.linspace(a0, a1, 30), np.full(12, a1), np.linspace(a1, a0, 30), np.full(12, a0)])
    bt = np.concatenate([np.full(30, D(93)), side(a1), top(np.linspace(a1, a0, 30)), side(a0)[::-1]])
    p = CAP(a, bt) + CAP.normal(a, bt) * STEEL
    n = CAP.normal(a, bt)
    frame = ribbon_loop(p, n, 0.008, -0.0005, 0.0015)
    rv = [rivet(p[i] + n[i] * 0.0015, n[i], 0.0035, 0.002) for i in range(0, len(p), 7)]
    return frame, rv


# ---------------- pesos, mapa y pack ----------------
def anchors(points, bones_mask):
    return sud.nearest_skin(points, 8, bones_mask)


def mask_of(names):
    return sud.bone_weight(names) > 0.3


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    jn = sud.JN.index
    parts = []          # (v, f, zona, hueso, máscara de piel, rígida en bloque, centro)
    m_gola = mask_of(["Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder"]) & (P0[:, 1] < 1.45)
    m_sh = mask_of(["LeftShoulder"]) | (mask_of(["LeftUpperArm"]) & ((P0 - J) @ U < 0.25 * L_ARM))
    m_arm = mask_of(["LeftUpperArm"])
    g = gola()
    parts.append((g, "acero", "UpperChest", m_gola, False))
    (pn, nn), lows = gola_edges()
    parts.append((cord(pn, nn), "ribete", "UpperChest", m_gola, False))
    for (pl, nl) in lows:
        parts.append((cord(pl, nl), "ribete", "UpperChest", m_gola, False))
        for k in range(1, len(pl) - 1, 9):
            parts.append((rivet(pl[k] + nl[k] * (GOLA_T - 0.0005) + np.array([0, 0.010, 0]), nl[k], 0.0035, 0.002),
                          "remaches", "UpperChest", m_gola, True))
    left = []
    sail, rim, lining = fin()
    left += [(sail, "acero", "UpperChest", m_gola, True), (rim, "ribete", "UpperChest", m_gola, True),
             (lining, "cuero", "UpperChest", m_gola, True)]
    left.append((cap(), "acero", "LeftShoulder", m_sh, True))
    fr, rv = cap_frame()
    left.append((fr, "ribete", "LeftShoulder", m_sh, True))
    left += [(r, "remaches", "LeftShoulder", m_sh, True) for r in rv]
    for i, row in enumerate(ROWS):
        m = m_sh if row[0] == "LeftShoulder" else m_arm
        for plate, frame, trig, rvs, _ in plates(i):
            left += [(plate, "acero", row[0], m, True), (frame, "ribete", row[0], m, True), (trig, "acero", row[0], m, True)]
            left += [(r, "remaches", row[0], m, True) for r in rvs]
    for (v, f), z, bone, m, rigid in left:
        parts.append(((v, f), z, bone, m, rigid))
        mr = {"LeftShoulder": "RightShoulder", "LeftUpperArm": "RightUpperArm"}.get(bone, bone)
        parts.append((md.mirror((v, f)), z, mr, None, rigid))
    V, Fs, C, bones, SI, SW, base = [], [], [], [], [], [], 0
    for (v, f), z, bone, m, rigid in parts:
        v = np.asarray(v, float)
        if not np.isfinite(v).all():
            print("AVISO pieza con NaN:", z, bone, rigid, len(v), np.isnan(v).any(1).sum())
        if m is None:                                          # espejo: máscara del lado derecho
            names = {"RightShoulder": ["RightShoulder"], "RightUpperArm": ["RightUpperArm"]}.get(bone)
            m = mask_of(names) if names else mask_of(["Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder"]) & (P0[:, 1] < 1.45)
            if bone == "RightShoulder":
                Jr = sud.joint_pos("RightUpperArm")
                Ur = unit(sud.joint_pos("RightLowerArm") - Jr)
                m = m | (mask_of(["RightUpperArm"]) & ((P0 - Jr) @ Ur < 0.25 * L_ARM))
        if rigid:
            si, sw = anchors(v.mean(0)[None], m)
            si, sw = np.repeat(si, len(v), 0), np.repeat(sw, len(v), 0)
        else:
            si, sw = anchors(v, m)
        V.append(v)
        Fs.append(np.asarray(f, int) + base)
        C.append(np.tile(ZONES[z] + (1,), (len(v), 1)))
        bones.append(np.full(len(v), jn(bone)))
        SI.append(si)
        SW.append(sw)
        base += len(v)
    V, Fs, C = np.concatenate(V), np.concatenate(Fs), np.concatenate(C).astype(float)
    bones, SI, SW = np.concatenate(bones), np.concatenate(SI), np.concatenate(SW)
    d, _ = cKDTree(P0).query(V)
    print("MEDIDA acero a la piel: mín %.1f mm" % (d.min() * 1000))
    print("MEDIDA ancho: x %.3f…%.3f m, y %.3f…%.3f m" % (V[:, 0].min(), V[:, 0].max(), V[:, 1].min(), V[:, 1].max()))
    dg.OUT, dg.PID = OUT, PID
    sha, _, mapa = dg.write(V, Fs, C, SI, SW, bones, own=())
    cards = [tr.card(PID, "Armadura de hombros de acero", sha, [0.56, 0.58, 0.60], "accesorio", "accesorio", mapa=mapa)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_armaduras_hombro",
            "nombre": "Armaduras de hombro (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
