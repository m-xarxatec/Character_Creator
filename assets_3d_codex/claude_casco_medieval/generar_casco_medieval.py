"""Casco medieval de rejilla con cresta y ala (ficha: planos/fichas/casco_medieval.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_casco_medieval.py
Escribe godot/packs/claude_cascos_medievales/: casco_medieval, **una sola pieza** en la ranura «cabeza»
(`cubre: ["pelo"]`: quita el peinado sin física de pelo).
- Ejes del proyecto respecto al centro de la cabeza C (Y arriba, mirando a +Z, +X izquierda); ceñido: pared de 2 cm.
- Dos superficies: la cúpula (radio desde D0 en (az, el)) y el cerramiento bajo (secciones superelípticas por
  altura, en (φ, y)); las dos se apartan de la piel lo que pida la ficha (el mayor entre su forma y piel + hueco).
- Encima, parches con grosor (rejilla perforada, placas, cinta, cierres, borde de las placas), barridos (ala, borde
  del ala, marco de la cresta), la cresta, el medallón y los remaches.
- Zonas en COLOR_0: (0,0,0) carcasa, r ribete, g rejilla, b forro, r+g adornos.
- 100 % del hueso Head; formas afines de la caja de la cabeza (como el casco felino v2).
- M47b: el .glb sale sin formas; su caja por forma va en «rigida» de la ficha (herramientas/rigida_pack.py).
Usa las herramientas genéricas del casco felino v2 (slab, contornos, tubos) y la infraestructura de claude_casco y
claude_traje (cuerpo, formas y .glb).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator

HERE = Path(__file__).parent
for d in ("claude_casco", "claude_traje", "claude_casco_felino_v2"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_casco as cs
import generar_traje as tr
import generar_casco_felino_v2 as v2
sys.path.insert(0, str(HERE.parent / "herramientas"))
import rigida_pack  # M47b

OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_cascos_medievales"
D = math.radians
unit, smooth, slab, sd_poly, sd_line, tube, mirror, catmull = (v2.unit, v2.smooth, v2.slab, v2.sd_poly, v2.sd_line,
                                                               v2.tube, v2.mirror, v2.catmull)
ZONES = {"carcasa": (0, 0, 0), "ribete": (1, 0, 0), "rejilla": (0, 1, 0), "forro": (0, 0, 1), "adornos": (1, 1, 0)}
FORMA_MIN = 0.002
EMBED = 0.0015

# ---------------- medidas de la ficha (metros, respecto a C) ----------------
D0 = np.array([0.0, 0.010, -0.010])          # centro de la cúpula (4.1)
DOME_AX = np.array([0.092, 0.125, 0.120])
Y_BASE = 0.030                               # base de la cúpula: cinta y arranque del ala
ESCALA = 0.84                                # todo el diseño, alrededor de C (más junto: pedido del responsable)
WALL, WALL_NECK = 0.015 / ESCALA, 0.015 / ESCALA   # exterior sobre la piel real (cabeza y cuello: placa + 12 mm)
LINER_GAP, NECK_GAP = 0.004 / ESCALA, 0.012 / ESCALA
SHELL, PLATE = 0.006, 0.003
TABLE = np.array([                           # 4.3: y, semiancho x, zf (delante), zb (nuca)
    (+0.030, 0.091, 0.108, -0.128), (+0.010, 0.103, 0.110, -0.124), (-0.010, 0.104, 0.116, -0.120),
    (-0.030, 0.100, 0.121, -0.110), (-0.060, 0.092, 0.115, -0.100), (-0.090, 0.086, 0.106, -0.096),
    (-0.120, 0.084, 0.098, -0.100), (-0.150, 0.076, 0.088, -0.100)])
SUPER = 2.3
Y_TOP_LOW = 0.036                            # el cerramiento y la rejilla suben bajo la cinta
GRILLE_AZ = D(58)
CREST = [(0.095, 0.082), (0.190, 0.084), (0.188, 0.040), (0.178, 0.000), (0.160, -0.045), (0.130, -0.090),
         (0.090, -0.122), (0.045, -0.130)]   # 4.8: borde de fuera (y, z)

# ---------------- piel cerca del casco ----------------
_P = (cs.P0 - cs.C) / ESCALA                 # piel en el tamaño del diseño
_near = np.linalg.norm(_P, axis=1) < 0.30
SKIN, _hw = _P[_near], cs.HW[_near]
SKIN = SKIN[SKIN[:, 1] > -0.165]
_hw = _hw[_P[_near][:, 1] > -0.165]
HEADP = _hw > 0.3


SHAPE_SKIN = []
for _name, (_s, _t, _c, _) in cs.shape_fields().items():
    _q = (_c + (cs.P0 + cs.B["targets"][_name] - _c - _t) / (1 + _s) - cs.C) / ESCALA
    _m = (cs.HW > 0.3) & (np.linalg.norm(_q, axis=1) < 0.30)
    SHAPE_SKIN.append(_q[_m])
SKIN = np.concatenate([SKIN] + SHAPE_SKIN)
HEADP = np.concatenate([HEADP] + [np.ones(len(x), bool) for x in SHAPE_SKIN])


def az_of(p):
    return np.arctan2(p[..., 0], p[..., 2])


def bins_field(ang_u, ang_v, val, u_step, v0, v_step, nv, wrap=True):
    """Mayor valor por casilla (u, v), dilatado a las vecinas y suavizado; devuelve una función bilineal."""
    nu = int(round(2 * math.pi / u_step))
    iu = np.floor((ang_u + math.pi) / u_step).astype(int) % nu
    iv = np.clip(np.floor((ang_v - v0) / v_step).astype(int), 0, nv - 1)
    g = np.zeros((nv, nu))
    np.maximum.at(g, (iv, iu), val)
    for _ in range(3):                                              # dilatar (3 casillas: lo que alcanzan las dos
        p = np.pad(g, ((1, 1), (0, 0)), mode="edge")
        g = np.max([np.roll(p[1 + a:1 + a + nv], b, 1) for a in (-1, 0, 1) for b in (-1, 0, 1)], 0)
    for _ in range(2):                                              # medias y la interpolación: así no baja de lo
        p = np.pad(g, ((1, 1), (0, 0)), mode="edge")               # pedido en ningún punto)
        g = np.mean([np.roll(p[1 + a:1 + a + nv], b, 1) for a in (-1, 0, 1) for b in (-1, 0, 1)], 0)

    def f(u, v):
        x = (np.asarray(u) + math.pi) / u_step - 0.5
        y = np.clip((np.asarray(v) - v0) / v_step - 0.5, 0, nv - 1.001)
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - x0, y - y0
        a, b = x0 % nu, (x0 + 1) % nu
        return ((g[y0, a] * (1 - fx) + g[y0, b] * fx) * (1 - fy) + (g[y0 + 1, a] * (1 - fx) + g[y0 + 1, b] * fx) * fy)
    return f


# ---------------- 4.1 cúpula: radio desde D0 ----------------
def ddir(A, E):
    return np.stack([np.cos(E) * np.sin(A), np.sin(E), np.cos(E) * np.cos(A)], -1)


_ds = SKIN - D0
_dr = np.linalg.norm(_ds, axis=1)
_da, _de = np.arctan2(_ds[:, 0], _ds[:, 2]), np.arcsin(_ds[:, 1] / _dr)
_up = _ds[:, 1] > Y_BASE - D0[1] - 0.03
SKIN_DOME = bins_field(_da[_up], _de[_up], (_dr + np.where(HEADP, WALL, WALL_NECK))[_up], D(3), -math.pi / 2, D(3), 61)
SKIN_LINER = bins_field(_da[_up], _de[_up], (_dr + np.where(HEADP, LINER_GAP, NECK_GAP))[_up], D(3), -math.pi / 2,
                        D(3), 61)


def dome_r(A, E):
    u = ddir(A, E)
    r_e = 1 / np.sqrt(((u / DOME_AX) ** 2).sum(-1))
    return np.maximum(r_e, SKIN_DOME(A, E))


class Surf:
    """Superficie paramétrica (u, v) → punto, con su normal hacia fuera (lejos de center(p))."""
    def __init__(self, fn, center):
        self.fn, self.center = fn, center

    def __call__(self, u, v):
        return self.fn(np.asarray(u, float), np.asarray(v, float))

    def normal(self, u, v, e=1e-4):
        pu = self(u + e, v) - self(u - e, v)
        pv = self(u, v + e) - self(u, v - e)
        p = self(u, v)
        n = unit(np.cross(pu, pv))
        s = np.sign((n * (p - self.center(p))).sum(-1, keepdims=True))
        return n * np.where(s == 0, 1, s)


DOME = Surf(lambda A, E: D0 + ddir(A, E) * dome_r(A, E)[..., None], lambda p: D0)


def dome_el_at_y(A, y):
    """Elevación de la cúpula a la altura y en cada acimut (bisección)."""
    lo, hi = np.full_like(A, -1.2), np.full_like(A, 1.4)
    for _ in range(40):
        m = (lo + hi) / 2
        above = DOME(A, m)[..., 1] > y
        hi, lo = np.where(above, m, hi), np.where(above, lo, m)
    return (lo + hi) / 2


# ---------------- 4.3 cerramiento bajo: secciones por altura ----------------
_ty = TABLE[::-1, 0]
_HX, _ZF = PchipInterpolator(_ty, TABLE[::-1, 1]), PchipInterpolator(_ty, TABLE[::-1, 2])
_ZB = PchipInterpolator(_ty, TABLE[::-1, 3])


def section(y):
    y = np.clip(y, -0.155, Y_TOP_LOW + 0.01)
    hx, zf, zb = _HX(y), _ZF(y), _ZB(y)
    return hx, (zf + zb) / 2, (zf - zb) / 2


def spow(x):
    return np.sign(x) * np.abs(x) ** (2 / SUPER)


def low_table(F, Y):
    hx, zc, hz = section(Y)
    return np.stack([hx * spow(np.sin(F)), Y, zc + hz * spow(np.cos(F))], -1)


_, _zc_s, _ = section(SKIN[:, 1])
_ps = np.arctan2(SKIN[:, 0], SKIN[:, 2] - _zc_s)
_lo = SKIN[:, 1] < Y_TOP_LOW + 0.01
SKIN_LOW = bins_field(_ps[_lo], SKIN[_lo, 1], (np.hypot(SKIN[:, 0], SKIN[:, 2] - _zc_s)
                                               + np.where(HEADP, WALL, WALL_NECK))[_lo], D(3), -0.17, 0.005, 44)


def low_point(F, Y):
    """Punto del cerramiento: el de la tabla, apartado hasta piel + hueco si hace falta."""
    q = low_table(F, Y)
    _, zc, _ = section(Y)
    d = np.stack([q[..., 0], q[..., 2] - zc], -1)
    r = np.linalg.norm(d, axis=-1)
    need = SKIN_LOW(np.arctan2(d[..., 0], d[..., 1]), Y)
    k = np.maximum(r, need) / np.maximum(r, 1e-9)
    return np.stack([q[..., 0] * k, Y + 0 * k, zc + d[..., 1] * k], -1)


LOW = Surf(low_point, lambda p: np.stack([0 * p[..., 0], p[..., 1], section(p[..., 1])[1]], -1))


# ---------------- parches sobre una superficie ----------------
def patch(S, u, v, region, h_out, h_in, K=3, inner=False, wrap=False):
    """Parche con grosor sobre S: rejilla u × v (arrays), caras con los tres vértices en region(p) ≤ 0 y el borde
    llevado al contorno con Newton en (u, v)."""
    U, V = [x.ravel() for x in np.meshgrid(u, v)]
    F = cs.faces(len(v), len(u), False, wrap)
    inside = region(S(U, V)) <= 0
    full = inside[F].all(1)
    kept = F[full]
    if not len(kept):
        raise ValueError("parche vacío")
    cut = np.intersect1d(kept.ravel(), F[~full].ravel())
    a, b = U[cut].copy(), V[cut].copy()
    eu, ev = 1e-5, 1e-6
    for _ in range(10):
        f0 = region(S(a, b))
        gu = (region(S(a + eu, b)) - f0) / eu
        gv = (region(S(a, b + ev)) - f0) / ev
        g2 = gu * gu + gv * gv + 1e-12
        a, b = a - f0 * gu / g2, b - f0 * gv / g2
    U, V = U.copy(), V.copy()
    U[cut], V[cut] = a, b
    used, inv = np.unique(kept, return_inverse=True)
    kept = inv.reshape(kept.shape)
    p, n = S(U[used], V[used]), S.normal(U[used], V[used])
    ho = h_out(p) if callable(h_out) else np.full(len(p), h_out)
    hi = h_in(p) if callable(h_in) else np.full(len(p), h_in)
    O, I = p + n * ho[:, None], p + n * hi[:, None]
    fn = np.cross(O[kept[:, 1]] - O[kept[:, 0]], O[kept[:, 2]] - O[kept[:, 0]])
    if (fn * n[kept].mean(1)).sum() < 0:
        kept = kept[:, ::-1]
    return slab(O, I, kept, K, inner)


def arange(a, b, step):
    return np.arange(a, b + step / 2, step)


def frame_low(az0, y0):
    """Punto del cerramiento en el acimut az0 y altura y0, con su normal, su horizontal (hacia +az) y arriba."""
    F = phi_at_az(np.array([az0]), y0)[0]
    p, n = LOW(F, y0), LOW.normal(F, y0)
    t = unit(LOW(F + 1e-4, y0) - LOW(F - 1e-4, y0))
    return p, n, t, unit(np.cross(n, t))


def phi_at_az(az, y):
    """φ del cerramiento cuyo punto tiene acimut az (alrededor de C) a la altura y (bisección)."""
    lo, hi = az - 1.2, az + 1.2
    for _ in range(40):
        m = (lo + hi) / 2
        a = az_of(LOW(m, np.full_like(m, y)))
        d = np.angle(np.exp(1j * (a - az)))
        hi, lo = np.where(d > 0, m, hi), np.where(d > 0, lo, m)
    return (lo + hi) / 2


# ---------------- contornos del cerramiento ----------------
R_REF = 0.105                                 # para pasar acimut a metros en los contornos


def y_bottom(az):
    """Borde de abajo: −0,120 de |az| = 60° a la nuca; delante baja en coseno a −0,150."""
    s = np.clip(np.abs(np.angle(np.exp(1j * az))) / D(60), 0, 1)
    return -0.150 + 0.030 * (1 - np.cos(s * math.pi / 2))


def grille_bottom(az):
    return -0.040 + 0.004 * np.clip(np.abs(az) / GRILLE_AZ, 0, 1)


def notch(p):
    tri = [(-0.009, -0.165), (0.009, -0.165), (0.009, -0.150), (0.0, -0.128), (-0.009, -0.150)]
    return np.where(p[..., 2] > 0, sd_poly(np.stack([p[..., 0], p[..., 1]], -1), tri), 1.0)


def nape_slot(p):
    return np.where(p[..., 2] < 0, sd_line(np.stack([p[..., 0], p[..., 1]], -1), [(0, -0.135), (0, -0.040)], 0.002), 1.0)


def bottom_sd(p):
    """≤ 0 dentro, contando solo el borde de abajo, la muesca y la ranura (para el borde enrollado)."""
    return np.maximum(np.maximum(y_bottom(az_of(p)) - p[..., 1], -notch(p)), -nape_slot(p))


def grille_hole(p):
    az = az_of(p)
    return np.maximum((np.abs(az) - GRILLE_AZ) * R_REF, grille_bottom(az) + 0.008 - p[..., 1])


def closure_region(p):
    return np.maximum(np.maximum(bottom_sd(p), p[..., 1] - Y_TOP_LOW), -grille_hole(p))


def closure():
    F = np.linspace(-math.pi, math.pi, 80, endpoint=False)
    Y = np.linspace(-0.160, Y_TOP_LOW + 0.004, 36)
    return patch(LOW, F, Y, closure_region, 0.0, -PLATE, K=3, inner=True, wrap=True)


def bottom_band():
    """4.7: borde enrollado de las placas bajas (también la muesca y la ranura): banda que abraza el canto."""
    region = lambda p: np.maximum(np.maximum(bottom_sd(p), -(bottom_sd(p) + 0.004)), p[..., 1] + 0.030)
    F = np.linspace(-math.pi, math.pi, 180, endpoint=False)
    Y = np.arange(-0.160, -0.030, 0.0018)
    return patch(LOW, F, Y, region, 0.0015, -PLATE - 0.0015, K=4, inner=True, wrap=True)


# ---------------- 4.4 rejilla ----------------
HOLES = []
for i, yh in enumerate((0.014, -0.006, -0.026)):
    for j, a in enumerate((9, 21, 33, 45)):
        for s in (1, -1):
            HOLES.append((s * D(a), yh, "circulo" if (i + j) % 2 == 0 else "estrella"))


def star(n=16, r_out=0.0065, r_in=0.0028):
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    w = np.abs(np.cos(2 * t)) ** 1.6                                  # puntas a 0°, 90°…; lados cóncavos
    r = r_in + (r_out - r_in) * w
    return np.stack([r * np.sin(t), r * np.cos(t)], -1)


STAR = star(32)


def hole_sd(p):
    """≤ 0 dentro de algún agujero (en el plano tangente de cada uno, aproximado por (arco, y))."""
    az = az_of(p)
    out = np.full(p.shape[:-1], 1.0)
    for a, yh, kind in HOLES:
        q = np.stack([(az - a) * R_REF, p[..., 1] - yh], -1)
        d = np.hypot(q[..., 0], q[..., 1]) - 0.0055 if kind == "circulo" else sd_poly(q, STAR)
        out = np.minimum(out, d)
    return out


def grille_region(p):
    az = az_of(p)
    plate = np.maximum(np.maximum((np.abs(az) - GRILLE_AZ) * R_REF, grille_bottom(az) - p[..., 1]),
                       p[..., 1] - Y_TOP_LOW)
    return np.maximum(plate, -hole_sd(p))


def grille():
    F = arange(-D(64), D(64), 0.0022 / 0.11)
    Y = arange(-0.046, Y_TOP_LOW + 0.002, 0.0022)
    return patch(LOW, F, Y, grille_region, 0.0015, -0.0015, K=2, inner=True)


def rib():
    """Nervio central: tira de 8 mm, 3 mm sobre la rejilla, de la cinta a 4 mm bajo la rejilla."""
    Y = np.linspace(Y_TOP_LOW, -0.044, 30)
    p, n = LOW(np.zeros_like(Y), Y), LOW.normal(np.zeros_like(Y), Y)
    x = np.array([1.0, 0, 0])
    prof = [(-0.004, 0.0), (0.004, 0.0), (0.004, 0.0035), (0.0025, 0.0045), (-0.0025, 0.0045), (-0.004, 0.0035)]
    rings = np.stack([p + x * w + n * h for w, h in prof], 1)
    return tube(rings)


# ---------------- 4.5 placas laterales y 4.11 cierres ----------------
def side_plate():
    poly = [(D(52) * R_REF, 0.026), (D(74) * R_REF, 0.026), (D(72) * R_REF, -0.052), (D(54) * R_REF, -0.044)]
    region = lambda p: sd_poly(np.stack([az_of(p) * R_REF, p[..., 1]], -1), poly)
    F = arange(D(40), D(86), D(1.2))
    Y = arange(-0.060, 0.032, 0.002)
    return patch(LOW, F, Y, region, 0.004, 0.0, K=3)


def plate_rivets():
    out = []
    for yy in (0.026 - 0.007, -0.048 + 0.007):
        p, n, _, _ = frame_low(D(63), yy)
        out.append(rivet(p + n * 0.004, n, 0.003, 0.002))
    return out


def clasp():
    """Pletina en T a az = +17° con pasador y dos remaches."""
    az0 = D(17)
    pc, n, t, up = frame_low(az0, -0.044)
    def region(p):
        q = np.stack([(az_of(p) - az0) * R_REF, p[..., 1]], -1)
        arm = sd_line(q, [(0, -0.030 + 0.003), (0, -0.058 + 0.003)], 0.003)
        bar = sd_line(q, [(-0.0065, -0.052), (0.0065, -0.052)], 0.0025)
        return np.minimum(arm, bar)
    F = arange(D(5), D(29), D(0.5))
    Y = arange(-0.064, -0.024, 0.0012)
    h_out = lambda p: 0.003 + 0 * p[..., 0]
    parts = [(patch(LOW, F, Y, region, h_out, -0.001, K=3), "adornos")]
    p, n, t, _ = frame_low(az0, -0.040)
    c = p + n * (0.003 + 0.0016)
    parts.append((cs.lathe([(0.0005, -0.005), (0.0018, -0.005), (0.0018, 0.005), (0.0005, 0.005)], c, t, 12), "adornos"))
    for yy in (-0.034, -0.052):
        p, n, _, _ = frame_low(az0, yy)
        parts.append((rivet(p + n * 0.003, n, 0.0025, 0.0015), "adornos"))
    return parts


def rivet(p, n, r, h):
    """Casquete (torno) sobre la superficie, embebido 0,5 mm."""
    th = np.linspace(0, math.pi / 2, 5)
    prof = [(0.0005, -0.0005)] + [(r * math.cos(a), h * math.sin(a)) for a in th[:-1]] + [(0.0005, h)]
    return cs.lathe(prof, p, n, 10)


# ---------------- 4.1 cúpula, 4.2 forro, 4.7 cinta ----------------
def dome_grid(step=D(4.5)):
    A1 = np.linspace(-math.pi, math.pi, int(round(2 * math.pi / step)), endpoint=False)
    eb = dome_el_at_y(A1, Y_BASE)
    top = math.pi / 2 - D(1.5)
    rows = int(math.ceil((top - eb.min()) / step)) + 1
    t = np.linspace(0, 1, rows)[:, None]
    E = eb[None, :] + t * (top - eb[None, :])
    A = np.broadcast_to(A1, E.shape)
    Fc = cs.faces(rows, len(A1), False, True)
    last = (rows - 1) * len(A1) + np.arange(len(A1))
    Fc = np.concatenate([Fc, np.stack([last, np.roll(last, -1), np.full(len(A1), rows * len(A1))], -1)])
    return np.append(A.ravel(), 0.0), np.append(E.ravel(), math.pi / 2), Fc, len(A1)


def dome():
    A, E, F, _ = dome_grid()
    p, n = DOME(A, E), DOME.normal(A, E)
    F = v2.outward(p, F, D0)
    return slab(p, p - n * SHELL, F, K=3, inner=False)


def liner():
    """Una cara mirando a la cabeza (piel + 4 mm, sin pasar de la carcasa) y el anillo que la une, en la base, con
    la cara de dentro del cerramiento y de la rejilla."""
    A, E, F, ncol = dome_grid(D(6))
    u = ddir(A, E)
    r = np.minimum(SKIN_LINER(A, E), dome_r(A, E) - SHELL - 0.001)
    inn = D0 + u * r[:, None]
    inn[:ncol, 1] = Y_BASE                                          # la base, a ras
    F = v2.outward(inn, F, D0)[:, ::-1]                             # mirando hacia dentro
    edge = inn[:ncol]
    _, zc, _ = section(Y_BASE)
    psi_e = np.arctan2(edge[:, 0], edge[:, 2] - zc)
    Fs = np.linspace(-math.pi, math.pi, 720, endpoint=False)
    ring = LOW(Fs, np.full_like(Fs, Y_BASE)) - LOW.normal(Fs, np.full_like(Fs, Y_BASE)) * 0.002
    psi_r = np.arctan2(ring[:, 0], ring[:, 2] - zc)
    o = np.argsort(psi_r)
    outer = np.stack([np.interp(psi_e, psi_r[o], ring[o, k], period=2 * math.pi) for k in range(3)], -1)
    m = ncol
    i = np.arange(m)
    j = (i + 1) % m
    shelf_v = np.concatenate([edge, outer])
    shelf_f = np.concatenate([np.stack([i, j, j + m], -1), np.stack([i, j + m, i + m], -1)])
    fn = np.cross(shelf_v[shelf_f[:, 1]] - shelf_v[shelf_f[:, 0]], shelf_v[shelf_f[:, 2]] - shelf_v[shelf_f[:, 0]])
    if fn[:, 1].sum() > 0:                                          # mirando hacia abajo (se ve desde el cuello)
        shelf_f = shelf_f[:, ::-1]
    thin = (SKIN_LINER(A, E) > dome_r(A, E) - SHELL - 0.001).mean()
    print("MEDIDA forro: %.0f %% de la cúpula sin sitio para piel + 4 mm (manda la carcasa)" % (thin * 100))
    return (inn, F), (shelf_v, shelf_f)


def band():
    """Cinta de y = +0,026 a +0,042 alrededor de la cúpula, 2 mm sobre ella."""
    A1 = np.linspace(-math.pi, math.pi, 120, endpoint=False)
    E1 = np.linspace(D(-2), D(26), 16)
    region = lambda p: np.maximum(0.026 - p[..., 1], p[..., 1] - 0.042)
    return patch(DOME, A1, E1, region, 0.002, -EMBED, K=3, wrap=True)


def dome_rivets():
    out = []
    for a in (40, 80, 120, 160):
        for s in (1, -1):
            A = np.array([s * D(a)])
            E = dome_el_at_y(A, 0.056)
            p, n = DOME(A, E)[0], DOME.normal(A, E)[0]
            out.append(rivet(p + n * 0.002, n, 0.004, 0.0025))
    return out


# ---------------- 4.6 ala ----------------
def brim():
    A1 = np.linspace(-math.pi, math.pi, 72, endpoint=False)
    base = DOME(A1, dome_el_at_y(A1, Y_BASE))
    tg = np.roll(base, -1, 0) - np.roll(base, 1, 0)
    up = np.array([0, 1.0, 0])
    out = unit(np.cross(tg, up))
    out *= np.sign(((base - D0) * out).sum(1, keepdims=True))
    t = np.linspace(0, 1, 9)
    P0, Pc, P1 = np.array([-0.002, 0.0]), np.array([0.010, -0.016]), np.array([0.048, -0.024])
    B = ((1 - t) ** 2)[:, None] * P0 + (2 * (1 - t) * t)[:, None] * Pc + (t ** 2)[:, None] * P1
    dB = (2 * (1 - t))[:, None] * (Pc - P0) + (2 * t)[:, None] * (P1 - Pc)
    nb = unit(np.stack([-dB[:, 1], dB[:, 0]], -1))                    # normal del perfil (hacia fuera y arriba)
    pts = lambda h: base[:, None] + out[:, None] * (B[None, :, 0] + h * nb[None, :, 0])[..., None] \
        + up * (B[None, :, 1] + h * nb[None, :, 1])[..., None]
    top, bot = pts(0.0015), pts(-0.0015)
    F = cs.faces(len(A1), len(t), True, False)
    def oriented(v, sign):
        v = v.reshape(-1, 3)
        fn = np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]])
        ref = (out[:, None] * nb[None, :, 0, None] + up * nb[None, :, 1, None]).reshape(-1, 3)
        return v, (F if sign * (fn * ref[F[:, 0]]).sum() > 0 else F[:, ::-1])
    # borde: tubo de radio 3,5 mm en el canto
    edge = B[-1]
    tan = unit(dB[-1])
    th = np.linspace(0, 2 * math.pi, 8, endpoint=False)
    ring = [(edge + 0.0035 * (math.cos(a) * tan + math.sin(a) * nb[-1])) for a in th]
    rings = np.stack([base + out * q[0] + up * q[1] for q in ring], 1)
    rim = cs.orient_closed(rings.reshape(-1, 3), cs.faces(len(A1), len(th), True, True))
    return oriented(top, 1), oriented(bot, -1), rim


# ---------------- 4.8 cresta ----------------
def crest_curve(n=64):
    yz = catmull(np.array([(0.0, y, z) for y, z in CREST]), n)[:, 1:]
    return yz


def dome_r_plane(y, z):
    """Punto de la cúpula en x = 0 en la dirección de (y, z) desde D0, y su radio."""
    d = np.stack([np.zeros_like(y), y - D0[1], z - D0[2]], -1)
    A, E = np.arctan2(0 * y, d[:, 2]), np.arcsin(d[:, 1] / np.linalg.norm(d, axis=1))
    A = np.where(d[:, 2] >= 0, 0.0, math.pi)
    return DOME(A, E)


def crest():
    yz = crest_curve()
    outer = np.stack([np.zeros(len(yz)), yz[:, 0], yz[:, 1]], -1)
    base = dome_r_plane(outer[:, 1], outer[:, 2])
    base = base - unit(base - D0) * 0.003                            # embebida 3 mm
    nt = 7
    t = np.linspace(0, 1, nt)
    w = 0.004 - 0.001 * t
    x = np.array([1.0, 0, 0])
    side = lambda s: [base + (outer - base) * ti + x * s * wi for ti, wi in zip(t, w)]
    rings = np.stack(side(1) + side(-1)[::-1], 1)                      # (n, 2·nt, 3)
    lam = tube(rings)
    # marco: sección redondeada barrida por el borde delantero y el de arriba
    s = np.linspace(0, 1, len(outer))
    post = 1 / (len(CREST) - 1)
    wid = np.where(s <= post, 0.014, 0.009 - 0.002 * smooth(post, 1, s))
    dep = np.where(s <= post, 0.010, 0.005 - 0.001 * smooth(post, 1, s))
    tg = unit(np.gradient(outer, axis=0))
    nrm = unit(np.cross(tg, x))
    nrm *= np.sign(((outer - D0) * nrm).sum(1, keepdims=True))
    th = np.linspace(0, 2 * math.pi, 12, endpoint=False)
    c = outer - nrm * (dep * 0.35)[:, None]
    fr = np.stack([c + x * (wid / 2 * np.cos(a))[:, None] + nrm * (dep / 2 * np.sin(a))[:, None] for a in th], 1)
    frame = tube(fr)
    # estrías: 6 por cara, de la base hacia el borde de arriba en abanico
    flutes = []
    for k in range(6):
        sb = 0.10 + 0.13 * k
        so = min(0.18 + 0.15 * k, 0.92)
        ib, io = int(sb * (len(outer) - 1)), int(so * (len(outer) - 1))
        a = base[ib] + unit(outer[ib] - base[ib]) * 0.004
        b = outer[io] - unit(outer[io] - base[io]) * 0.008
        for sx in (1, -1):
            L = np.linspace(0, 1, 10)[:, None]
            line = a + (b - a) * L
            wx = (0.004 - 0.001 * L) * sx
            dirn = unit(b - a)
            perp = unit(np.cross(dirn, x))
            prof = [(-0.001, 0.0), (0.001, 0.0), (0.001, 0.0008), (-0.001, 0.0008)]
            rr = np.stack([line + perp * pw + x * (wx + sx * (ph - 0.0004)) for pw, ph in prof], 1)
            flutes.append(tube(rr))
    return lam, frame, flutes


# ---------------- 4.9 medallón ----------------
def medallion():
    A = np.array([0.0])
    E = dome_el_at_y(A, 0.068)
    p, n = DOME(A, E)[0], DOME.normal(A, E)[0]
    disc = cs.lathe([(0.0005, -0.003), (0.015, -0.003), (0.015, 0.0012), (0.0138, 0.002), (0.0005, 0.002)], p, n, 40)
    up = unit(np.array([0, 1.0, 0]) - n * n[1])
    rt = np.cross(up, n)
    th = np.linspace(0, 2 * math.pi, 84, endpoint=False)
    r_out = 0.0138 + 0.0012 * np.cos(14 * th)
    sec = [(0.009, 0.0018), (1, 0.0018), (1, 0.0032), (0.009, 0.0032)]
    rings = np.stack([p + (rt * np.cos(th)[:, None] + up * np.sin(th)[:, None]) * (r_out if rr == 1 else np.full_like(th, rr))[:, None]
                      + n * h for rr, h in sec], 1)
    mane = cs.orient_closed(rings.reshape(-1, 3), cs.faces(len(th), 4, True, True))
    ax = (rt, up, n)
    face = [rbox8(p + n * 0.0026, ax, (0.0075, 0.0078, 0.0012)),         # cara
            rbox8(p + up * 0.0035 + n * 0.0036, ax, (0.006, 0.002, 0.0009)),  # frente y cejas
            rbox8(p - up * 0.0012 + n * 0.0042, ax, (0.004, 0.003, 0.0012)),  # hocico
            rbox8(p + up * 0.0005 + n * 0.0052, ax, (0.0018, 0.0012, 0.0006)),  # nariz
            rbox8(p - up * 0.0052 + n * 0.0034, ax, (0.0025, 0.0012, 0.0006))]  # barbilla bajo la boca
    return [disc, mane] + face


def rbox8(c, axes, half):
    return v2.rbox(c, axes, half, n=8)


# ---------------- comprobaciones y .glb ----------------
def clearance(fields, names):
    """Hueco de la piel a la cara de dentro (cúpula: carcasa − 6 mm; abajo: placa − 3 mm), en reposo y con cada
    forma; la piel de la cabeza y la del cuello aparte."""
    def gaps(P):
        q = (P - cs.C) / ESCALA
        d = q - D0
        r = np.linalg.norm(d, axis=1)
        A, E = np.arctan2(d[:, 0], d[:, 2]), np.arcsin(d[:, 1] / r)
        g = np.full(len(q), np.inf)
        up = q[:, 1] >= Y_BASE
        g[up] = dome_r(A[up], E[up]) - SHELL - r[up]
        lo = ~up & (q[:, 1] > y_bottom(az_of(q)) + 0.003)
        _, zc, _ = section(q[lo, 1])
        dd = np.stack([q[lo, 0], q[lo, 2] - zc], -1)
        psi = np.arctan2(dd[:, 0], dd[:, 1])
        F = phi_from_psi(psi, q[lo, 1])
        w = LOW(F, q[lo, 1])
        g[lo] = np.hypot(w[:, 0], w[:, 2] - zc) - PLATE - np.linalg.norm(dd, axis=1)
        inside = r < 0.25
        hw = cs.HW > 0.3
        return g[inside & hw].min(), g[inside & ~hw].min()

    h, nk = gaps(cs.P0)
    print("MEDIDA hueco a la cara de dentro (reposo): cabeza %.1f mm, cuello %.1f mm" % (h * 1000 * ESCALA, nk * 1000 * ESCALA))
    worst = []
    for k in names:
        s, t, c, _ = fields[k]
        h, nk = gaps(c + (cs.P0 + cs.B["targets"][k] - c - t) / (1 + s))
        worst.append((min(h, nk), k, h, nk))
    worst.sort()
    print("MEDIDA hueco con cada forma, peores: %s" % ", ".join(
        "%s (cabeza %.1f, cuello %.1f mm)" % (k, h * 1000 * ESCALA, nk * 1000 * ESCALA) for _, k, h, nk in worst[:3]))


def phi_from_psi(psi, y):
    """φ cuyo punto del cerramiento está en la dirección psi desde el centro de su sección (tabla monótona)."""
    Fs = np.linspace(-math.pi, math.pi, 1441)
    out = np.empty_like(psi)
    for yy in np.unique(np.round(y, 3)):
        m = np.round(y, 3) == yy
        q = low_table(Fs, np.full_like(Fs, yy))
        _, zc, _ = section(yy)
        ps = np.arctan2(q[:, 0], q[:, 2] - zc)
        o = np.argsort(ps)
        out[m] = np.interp(psi[m], ps[o], Fs[o], period=2 * math.pi)
    return out


def deltas(pos, field):
    s, t, c, _ = field
    return (s * (pos - c) + t).astype(np.float32)


def parts():
    out = [(dome(), "carcasa"), (band(), "ribete"), (closure(), "carcasa"), (bottom_band(), "ribete"),
           (grille(), "rejilla"), (rib(), "ribete")]
    lin, shelf = liner()
    out += [(lin, "forro"), (shelf, "forro")]
    plate = side_plate()
    out += [(plate, "carcasa"), (mirror(plate), "carcasa")]
    for r in plate_rivets():
        out += [(r, "adornos"), (mirror(r), "adornos")]
    out += [(r, "adornos") for r in dome_rivets()]
    for vf, z in clasp():
        out += [(vf, z), (mirror(vf), z)]
    top, bot, rim = brim()
    out += [(top, "carcasa"), (bot, "forro"), (rim, "ribete")]
    lam, frame, flutes = crest()
    out += [(lam, "carcasa"), (frame, "ribete")] + [(f, "carcasa") for f in flutes]
    out += [(m, "adornos") for m in medallion()]
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    v, f, c, base, count = [], [], [], 0, {}
    for (pv, pf), zone in parts():
        v.append(cs.C + ESCALA * np.asarray(pv, float))
        f.append(np.asarray(pf, int) + base)
        c.append(np.tile(ZONES[zone] + (1,), (len(pv), 1)))
        base += len(pv)
        count[zone] = count.get(zone, 0) + len(pf)
    v, f, c = np.concatenate(v), np.concatenate(f), np.concatenate(c).astype(float)
    print("MEDIDA triángulos por zona: %s" % ", ".join("%s %d" % kv for kv in count.items()))
    q = v - cs.C
    print("MEDIDA casco (respecto a C): x %.3f…%.3f, y %.3f…%.3f, z %.3f…%.3f m" % (
        q[:, 0].min(), q[:, 0].max(), q[:, 1].min(), q[:, 1].max(), q[:, 2].min(), q[:, 2].max()))
    fields = cs.shape_fields()
    names = [k for k, fl in fields.items() if np.abs(deltas(v, fl)).max() > FORMA_MIN]
    clearance(fields, names)
    head = tr.RIG_JN.index("Head")
    jr = np.tile(np.array([head, 0, 0, 0]), (len(v), 1))
    w = np.tile(np.array([1.0, 0, 0, 0]), (len(v), 1))
    pid = "casco_medieval"
    rigid = rigida_pack.separar(v, {k: deltas(v, fields[k]) for k in names})  # M47b: en la ficha, no en el .glb
    sha = tr.write_glb(OUT / (pid + ".glb"), v, cs.vertex_normals(v, f), f, jr, w, {}, pid, c)
    print("MEDIDA %s: %d vértices, %d triángulos, %d formas, %.2f MB" % (
        pid, len(v), len(f), len(names), (OUT / (pid + ".glb")).stat().st_size / 1e6))
    cards = [tr.card(pid, "Casco medieval de rejilla", sha, [0.17, 0.18, 0.19], "accesorio", "cabeza",
                     cubre=["pelo"])]
    cards[0]["rigida"] = rigid
    pack = {"formato": "gamemolde-pack", "version": 2, "id": "claude_cascos_medievales",
            "nombre": "Cascos medievales (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES, {"carcasa": "metal"})
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (pid + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
