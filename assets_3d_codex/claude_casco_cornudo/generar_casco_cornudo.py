"""Casco cornudo medieval (ficha: planos/fichas/casco_cornudo.md), por ahora **sin la gola** (4.11, 4.12 y sus
remaches: la ficha pide preguntar al responsable antes, porque seguiría a la piel y no a la cabeza).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_casco_cornudo.py
Escribe godot/packs/claude_cascos_cornudos/: casco_cornudo, **una sola pieza** en la ranura «cabeza»
(`cubre: ["pelo"]`).
- Ejes del proyecto respecto a C. Cúpula y cara de dentro: las del casco medieval. Debajo, la envolvente ENV en
  (ψ, y): cada altura, el mayor entre la cúpula y la sección superelíptica de la tabla (con la falda de la nuca),
  nunca a menos de piel + 2 cm; sobre ella, cerramiento, rejilla en escudo con agujeros en tresbolillo, frontal con
  vuelo y arista, placas laterales con filigrana, ribetes, florón, remate y remaches. Cuernos: tubo por la curva.
- Zonas en COLOR_0: (0,0,0) carcasa, r ribete, g rejilla, b cuernos, r+g adornos.
- 100 % del hueso Head; formas afines de la caja de la cabeza (como el medieval).
- M47b: el .glb sale sin formas; su caja por forma va en «rigida» de la ficha (herramientas/rigida_pack.py).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_casco_medieval"))
import generar_casco_medieval as md
sys.path.insert(0, str(HERE.parent / "herramientas"))
import rigida_pack  # M47b

cs, tr, v2 = md.cs, md.tr, md.v2
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_cascos_cornudos"
D = math.radians
unit, smooth, sd_poly, sd_line, tube, mirror, catmull, patch = (md.unit, md.smooth, md.sd_poly, md.sd_line, md.tube,
                                                                md.mirror, md.catmull, md.patch)
ZONES = {"carcasa": (0, 0, 0), "ribete": (1, 0, 0), "rejilla": (0, 1, 0), "cuernos": (0, 0, 1), "adornos": (1, 1, 0)}
R_REF, EMBED, PLATE, SUPER = md.R_REF, md.EMBED, md.PLATE, md.SUPER
Y_BASE, Y_TOP_LOW = md.Y_BASE, md.Y_TOP_LOW
FORMA_MIN = 0.002

TABLE = np.array([
    (+0.030, 0.091, 0.108, -0.128), (+0.010, 0.103, 0.110, -0.124), (-0.010, 0.104, 0.116, -0.120),
    (-0.030, 0.100, 0.121, -0.110), (-0.060, 0.092, 0.115, -0.100), (-0.090, 0.086, 0.106, -0.096),
    (-0.120, 0.084, 0.098, -0.100), (-0.140, 0.080, 0.092, -0.100)])
GRILLE = [(0, 0.026), (40, 0.026), (42, -0.020), (36, -0.070), (24, -0.105), (10, -0.128), (0, -0.140)]
HORN = [(0.082, 0.075, -0.005), (0.112, 0.090, -0.010), (0.140, 0.118, -0.016), (0.158, 0.158, -0.024),
        (0.164, 0.200, -0.034), (0.158, 0.240, -0.044), (0.144, 0.276, -0.052), (0.126, 0.302, -0.058)]
HORN_R = [(0, 0.020), (0.15, 0.0185), (0.35, 0.0155), (0.55, 0.0120), (0.75, 0.0080), (0.90, 0.0045), (1.0, 0.0008)]
PLATE_H = 0.004                              # cara de fuera de las placas laterales sobre la envolvente


def az_of(p):
    return np.arctan2(p[..., 0], p[..., 2])


def uy(p):
    """Coordenadas de los contornos: (arco = az · R_REF, y)."""
    return np.stack([az_of(p) * R_REF, p[..., 1]], -1)


def half_to_full(half):
    """Contorno simétrico desde su mitad izquierda (az en grados, de x = 0 a x = 0)."""
    left = [(D(a) * R_REF, y) for a, y in half]
    right = [(-u, y) for u, y in left[::-1]][1:-1]
    return left + right


# ---------------- envolvente: cúpula y secciones ----------------
_ty = TABLE[::-1, 0]
_HX, _ZF, _ZB = (PchipInterpolator(_ty, TABLE[::-1, k]) for k in (1, 2, 3))


def section(y):
    y = np.clip(y, TABLE[-1, 0], TABLE[0, 0])
    hx, zf, zb = _HX(y), _ZF(y), _ZB(y)
    return hx, (zf + zb) / 2, (zf - zb) / 2


_, _zc_s, _ = section(md.SKIN[:, 1])
_ps = np.arctan2(md.SKIN[:, 0], md.SKIN[:, 2] - _zc_s)
_lo = md.SKIN[:, 1] < Y_TOP_LOW + 0.01
SKIN_LOW = md.bins_field(_ps[_lo], md.SKIN[_lo, 1], (np.hypot(md.SKIN[:, 0], md.SKIN[:, 2] - _zc_s)
                                                     + np.where(md.HEADP, md.WALL, md.WALL_NECK + 0.002 / md.ESCALA))[_lo],
                         D(3), -0.17, 0.005, 44)


def rho_low(psi, y):
    hx, zc, hz = section(y)
    p = SUPER
    r_t = 1 / (np.abs(np.sin(psi) / hx) ** p + np.abs(np.cos(psi) / hz) ** p) ** (1 / p)
    flare = 0.008 * smooth(-0.095, -0.120, y) * smooth(D(70), D(90), np.abs(np.angle(np.exp(1j * psi))))
    return np.maximum(r_t, SKIN_LOW(psi, y)) + flare


def rho_dome(psi, y):
    """Radio horizontal de la cúpula a la altura y en la dirección psi desde el eje de la sección (0 si no llega)."""
    _, zc, _ = section(y)
    lo, hi = np.zeros(np.broadcast(psi, y).shape), np.full(np.broadcast(psi, y).shape, 0.25)
    for _ in range(30):
        m = (lo + hi) / 2
        q = np.stack([m * np.sin(psi), y + 0 * m, zc + m * np.cos(psi)], -1) - md.D0
        r = np.linalg.norm(q, axis=-1)
        inside = r < md.dome_r(np.arctan2(q[..., 0], q[..., 2]), np.arcsin(q[..., 1] / np.maximum(r, 1e-9)))
        lo, hi = np.where(inside, m, lo), np.where(inside, hi, m)
    return lo


def env_point(psi, y):
    psi, y = np.broadcast_arrays(np.asarray(psi, float), np.asarray(y, float))
    rd = np.where(y >= Y_BASE, rho_dome(psi, y), 0.0)
    rho = np.where(y < Y_TOP_LOW, np.maximum(rho_low(psi, y), rd), rd)
    _, zc, _ = section(y)
    return np.stack([rho * np.sin(psi), y, zc + rho * np.cos(psi)], -1)


ENV = md.Surf(env_point, lambda p: np.stack([0 * p[..., 0], p[..., 1], section(p[..., 1])[1]], -1))


def psi_at_az(az, y):
    az, y = np.broadcast_arrays(np.asarray(az, float), np.asarray(y, float))
    lo, hi = az - 0.6, az + 0.6
    for _ in range(30):
        m = (lo + hi) / 2
        d = np.angle(np.exp(1j * (az_of(env_point(m, y)) - az)))
        hi, lo = np.where(d > 0, m, hi), np.where(d > 0, lo, m)
    return (lo + hi) / 2


def on_env(u, y, h=0.0):
    """Punto de la envolvente en (arco, y) más h por su normal, y la normal."""
    psi = psi_at_az(np.asarray(u) / R_REF, y)
    return ENV(psi, y) + ENV.normal(psi, y) * np.asarray(h)[..., None], ENV.normal(psi, y)


def resample(pts, step):
    pts = np.asarray(pts, float)
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    n = max(int(seg[-1] / step), 2)
    t = np.linspace(0, seg[-1], n)
    return np.stack([np.interp(t, seg, pts[:, k]) for k in range(pts.shape[1])], -1)


def ribbon(path, nrm, width, h0, h1):
    """Tira de sección rectangular por path (sobre una superficie de normal nrm), de h0 a h1 sobre ella."""
    t = unit(np.gradient(path, axis=0))
    b = unit(np.cross(t, nrm))
    h0, h1 = np.broadcast_to(h0, len(path)), np.broadcast_to(h1, len(path))
    prof = [(-1, h0), (1, h0), (1, h1), (-1, h1)]
    return tube(np.stack([path + b * (width / 2 * s) + nrm * h[:, None] for s, h in prof], 1))


def pipe(path, r, ref, sides=6):
    t = unit(np.gradient(path, axis=0))
    b = unit(np.cross(t, ref))
    n = np.cross(b, t)
    r = np.broadcast_to(r, len(path))
    th = np.linspace(0, 2 * math.pi, sides, endpoint=False)
    return tube(np.stack([path + r[:, None] * (math.cos(a) * n + math.sin(a) * b) for a in th], 1))


# ---------------- contornos ----------------
def y_bottom(az):
    a = np.abs(np.angle(np.exp(1j * az)))
    return np.where(a >= D(60), -0.120, -0.140 + 0.020 * np.clip(a / D(60), 0, 1) ** 0.6)


GRILLE_POLY = half_to_full(GRILLE)


def front_bottom(az):
    a = np.abs(az)
    return np.where(a <= D(28), 0.004 + 0.020 * a / D(28), 0.024)


FRONT_TOP = catmull(np.array([(D(75) * R_REF, 0.070, 0), (D(50) * R_REF, 0.088, 0), (D(25) * R_REF, 0.104, 0),
                              (0.0, 0.112, 0)]), 24)[:, :2]
FRONT_HALF = [(D(0) * R_REF, 0.004), (D(28) * R_REF, 0.024), (D(75) * R_REF, 0.024)] + [tuple(q) for q in FRONT_TOP]
FRONT_POLY = FRONT_HALF[:-1] + [(-u, y) for u, y in FRONT_HALF[::-1]][:-1]


def plate_poly():
    a = lambda d, y: (D(d) * R_REF, y)
    front = [a(36, 0.028), a(36, -0.020), a(30, -0.070), a(18, -0.105), a(4, -0.136)]
    bottom = [a(d, float(y_bottom(D(d))) + 0.004) for d in np.linspace(6, 78, 13)]
    fest = catmull(np.array([(D(d) * R_REF, y, 0) for d, y in [(80, -0.116), (84, -0.085), (98, -0.065), (96, -0.040),
                                                               (106, -0.020), (100, 0.005), (108, 0.020), (102, 0.050)]]),
                   40)[:, :2]
    lobe = catmull(np.array([(D(d) * R_REF, y, 0) for d, y in [(102, 0.050), (93, 0.058), (80, 0.052), (76, 0.030)]]),
                   12)[1:, :2]
    return front + bottom + [tuple(q) for q in fest] + [tuple(q) for q in lobe]


PLATE_POLY = plate_poly()


def front_h(p):
    """Altura del frontal sobre la envolvente: vuelo de 16 mm abajo, arista central."""
    az = az_of(p)
    a = np.abs(az)
    top = np.interp(a * R_REF, FRONT_TOP[::-1, 0], FRONT_TOP[::-1, 1])
    bot = front_bottom(az)
    s = np.clip((top - p[..., 1]) / np.maximum(top - bot, 1e-4), 0, 1)
    h = 0.0015 + 0.0145 * s * s
    h = np.minimum(h, 0.0015 + (0.016 - 0.0015 + (0.004 - 0.016) * smooth(D(60), D(75), a)))
    return h + 0.004 * np.clip(1 - a * R_REF / 0.030, 0, 1)


# ---------------- partes ----------------
def closure():
    region = lambda p: np.maximum(np.maximum(y_bottom(az_of(p)) - p[..., 1], p[..., 1] - Y_TOP_LOW),
                                  -(sd_poly(uy(p), GRILLE_POLY) + 0.006))
    psi = np.linspace(-math.pi, math.pi, 80, endpoint=False)
    y = np.linspace(-0.150, Y_TOP_LOW + 0.004, 36)
    return patch(ENV, psi, y, region, 0.0, -PLATE, K=3, inner=True, wrap=True)


def holes():
    out = []
    for k, yc in enumerate(np.arange(0.016, -0.140, -0.010)):
        us = np.arange(-0.12, 0.12 + 1e-9, 0.0115) + (0 if k % 2 == 0 else 0.0115 / 2)
        for uc in us:
            c = np.array([uc, yc])
            if sd_poly(c, GRILLE_POLY) > -(0.0045 + 0.004):
                continue
            if yc + 0.0045 + 0.003 > front_bottom(uc / R_REF) or sd_poly(np.array([abs(uc), yc]), PLATE_POLY) < 0.0075:
                continue
            out.append(c)
    return np.array(out)


HOLES = holes()


def grille():
    def region(p):
        q = uy(p)
        d = np.min(np.linalg.norm(q[..., None, :] - HOLES, axis=-1), -1) - 0.0045
        return np.maximum(sd_poly(q, GRILLE_POLY), -d)
    psi = np.arange(-D(48), D(48) + 1e-9, 0.0024 / 0.11)
    y = np.arange(-0.146, 0.032, 0.0024)
    return patch(ENV, psi, y, region, 0.0015, -0.0015, K=2, inner=True)


def frontal():
    region = lambda p: sd_poly(uy(p), FRONT_POLY)
    psi = np.arange(-D(82), D(82) + 1e-9, D(1.5))
    y = np.arange(-0.002, 0.118, 0.0025)
    return patch(ENV, psi, y, region, front_h, -EMBED, K=1)


def side_plate():
    region = lambda p: sd_poly(uy(p), PLATE_POLY)
    psi = np.arange(0.0, D(114), D(2.2))
    y = np.arange(-0.146, 0.064, 0.004)
    return patch(ENV, psi, y, region, PLATE_H, 0.0, K=3)


def offset_poly(poly, d):
    """Polígono metido d hacia dentro (por la normal de cada vértice)."""
    P = np.asarray(poly, float)
    t = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    n = unit(np.stack([t[:, 1], -t[:, 0]], -1))
    c = P.mean(0)
    s = np.sign(((P - c) * n).sum(1, keepdims=True))
    return P - n * s * d


def filigree():
    out = []
    border = offset_poly(PLATE_POLY, 0.0045)
    path = resample(np.concatenate([border, border[:1]]), 0.003)
    p, n = on_env(path[:, 0], path[:, 1], PLATE_H)
    out.append(ribbon(p, n, 0.003, -0.0006, 0.0012))
    starts = []
    for k, (d, yc, r0) in enumerate([(90, 0.038, 0.009), (62, 0.006, 0.011), (78, -0.050, 0.010), (48, -0.092, 0.008)]):
        sgn = 1 if k % 2 == 0 else -1
        th = np.linspace(0, 3 * math.pi, 36)
        r = r0 * (1 - 0.75 * th / th[-1])
        q = np.stack([D(d) * R_REF + sgn * r * np.cos(th + math.pi / 2), yc + r * np.sin(th + math.pi / 2)], -1)
        starts.append(q[0])
        pp, nn = on_env(q[:, 0], q[:, 1], PLATE_H)
        out.append(pipe(pp, 0.0013 * np.linspace(1, 0.5, len(pp)), nn[len(nn) // 2]))
    stem = catmull(np.array([(u, y, 0) for u, y in starts + [(D(8) * R_REF, -0.128)]]), 45)[:, :2]
    pp, nn = on_env(stem[:, 0], stem[:, 1], PLATE_H)
    out.append(ribbon(pp, nn, 0.0025, -0.0006, 0.0012))
    return out


def horn():
    axis = catmull(np.array(HORN), 48)
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(axis, axis=0), axis=1))])
    s = seg / seg[-1]
    r = PchipInterpolator([a for a, _ in HORN_R], [b for _, b in HORN_R])(s)
    t = unit(np.gradient(axis, axis=0))
    ref = np.array([0, 0, 1.0])
    nrm = [unit(np.cross(np.cross(t[0], ref), t[0]))]
    for k in range(1, len(axis)):                                   # marcos de transporte paralelo
        v = nrm[-1] - t[k] * (nrm[-1] @ t[k])
        nrm.append(unit(v))
    nrm = np.array(nrm)
    b = np.cross(t, nrm)
    th = np.linspace(0, 2 * math.pi, 16, endpoint=False)
    rings = np.stack([axis + r[:, None] * (math.cos(a) * nrm + math.sin(a) * b) for a in th], 1)
    print("MEDIDA cuerno: eje de %.3f m" % seg[-1])
    return tube(rings)


def ribetes():
    out = []
    # borde del vuelo: tubo bajo el canto del frontal
    half = [(D(75) * R_REF, 0.024), (D(28) * R_REF, 0.024), (0.0, 0.004)]
    edge = resample(np.array(half + [(-u, y) for u, y in half[::-1]][1:]), 0.002)
    p0, n0 = on_env(edge[:, 0], edge[:, 1])
    h = front_h(p0) - 0.0025
    out.append(pipe(p0 + n0 * h[:, None], 0.0025, np.array([0, 1.0, 0])))
    # borde de arriba del frontal (lados y arriba)
    top = [(D(75) * R_REF, 0.024), (D(75) * R_REF, 0.070)] + [tuple(q) for q in FRONT_TOP[1:]]
    top = resample(np.array(top + [(-u, y) for u, y in top[::-1]][1:]), 0.002)
    p, n = on_env(top[:, 0], top[:, 1])
    hb = front_h(p)
    out.append(ribbon(p, n, 0.007, hb - 0.001, hb + 0.0015))
    # tira central por la cúpula (x = 0), del remate a la nuca
    out.append(center_strip())
    # cinta trasera y banda de la falda (parches sobre la envolvente)
    psi = np.linspace(-math.pi, math.pi, 120, endpoint=False)
    reg = lambda p: np.maximum(np.maximum(0.026 - p[..., 1], p[..., 1] - 0.040), D(100) * R_REF - np.abs(az_of(p)) * R_REF)
    out.append(patch(ENV, psi, np.arange(0.020, 0.046, 0.002), reg, 0.002, -EMBED, K=3, wrap=True))
    reg = lambda p: np.maximum(np.maximum(-0.120 - p[..., 1], p[..., 1] + 0.108), D(80) * R_REF - np.abs(az_of(p)) * R_REF)
    out.append(patch(ENV, psi, np.arange(-0.126, -0.102, 0.002), reg, 0.002, -EMBED, K=3, wrap=True))
    # borde inferior: banda que abraza el canto
    bsd = lambda p: y_bottom(az_of(p)) - p[..., 1]
    reg = lambda p: np.maximum(np.maximum(bsd(p), -(bsd(p) + 0.004)), p[..., 1] + 0.100)
    psi = np.linspace(-math.pi, math.pi, 200, endpoint=False)
    out.append(patch(ENV, psi, np.arange(-0.152, -0.100, 0.0016), reg, PLATE_H + 0.0015, -PLATE - 0.0015, K=4,
                     inner=True, wrap=True))
    return out


def dome_xy(x, y, side):
    """Punto de la cúpula con esa x e y, delante (side = 1) o detrás (−1), y su normal."""
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
    lo, hi = np.zeros(x.shape), np.full(x.shape, 0.25)
    for _ in range(30):
        m = (lo + hi) / 2
        q = np.stack([x, y, md.D0[2] + side * m], -1) - md.D0
        r = np.linalg.norm(q, axis=-1)
        A, E = np.arctan2(q[..., 0], q[..., 2]), np.arcsin(q[..., 1] / r)
        inside = r < md.dome_r(A, E)
        lo, hi = np.where(inside, m, lo), np.where(inside, hi, m)
    q = np.stack([x, y, md.D0[2] + side * lo], -1) - md.D0
    r = np.linalg.norm(q, axis=-1)
    A, E = np.arctan2(q[..., 0], q[..., 2]), np.arcsin(q[..., 1] / r)
    return md.DOME(A, E), md.DOME.normal(A, E)


def center_strip():
    """Tira central de 10 mm × 2,5 mm por x = 0, de y = +0,112 delante a y = +0,074 detrás."""
    pf, _ = dome_xy(0.0, 0.112, 1)
    pb, _ = dome_xy(0.0, 0.074, -1)
    a0 = math.atan2(pf[1] - md.D0[1], pf[2] - md.D0[2])
    a1 = math.atan2(pb[1] - md.D0[1], pb[2] - md.D0[2])
    a = np.linspace(a0, a1, 70)
    A = np.where(np.cos(a) >= 0, 0.0, math.pi)
    E = np.where(np.cos(a) >= 0, a, math.pi - a)
    p, n = md.DOME(A, E), md.DOME.normal(A, E)
    return ribbon(p, n, 0.010, -EMBED, 0.0025)


def floron_and_crest():
    out = []
    leaf = [(0, 0.042), (0.005, 0.058), (0, 0.074), (-0.005, 0.058)]
    region = lambda p: np.where(p[..., 2] < 0, np.minimum(sd_poly(p[..., :2], leaf),
                                                          sd_line(p[..., :2], [(-0.010, 0.068), (0.010, 0.068)], 0.002)), 1.0)
    A1 = np.linspace(math.pi - D(30), math.pi + D(30), 60)
    E1 = np.arange(D(10), D(45), D(0.7))
    out.append(patch(md.DOME, A1, E1, region, 0.0015, -EMBED, K=2))
    for s in (1, -1):
        th = np.linspace(0, 2.5 * math.pi, 40)
        r = 0.007 * (1 - 0.7 * th / th[-1])
        x = s * (0.011 + r * np.cos(th))
        y = 0.058 + r * np.sin(th)
        p, n = dome_xy(x, y, -1)
        out.append(pipe(p + n * 0.0006, 0.0013, n[20]))
    # remate de la frente: tres lóbulos y una gota, sobre el ribete del frontal
    def lobes(p):
        q = p[..., :2]
        d = np.min([np.hypot(q[..., 0] - cx, q[..., 1] - cy) - 0.005 for cx, cy in [(0, 0.119), (0.008, 0.112),
                                                                                  (-0.008, 0.112)]], 0)
        drop = sd_poly(q, [(-0.004, 0.110), (0.004, 0.110), (0.0, 0.100)])
        return np.where(p[..., 2] > 0, np.minimum(d, drop), 1.0)
    A1 = np.linspace(-D(25), D(25), 60)
    E1 = np.arange(D(20), D(60), D(0.6))
    out.append(patch(md.DOME, A1, E1, lobes, 0.0075, 0.0, K=2))
    return out


def rivets():
    out = []
    for y, azs in ((0.033, (115, 140, 160)), (-0.114, (100, 130, 155))):
        for a in azs:
            for s in (1, -1):
                p, n = on_env(np.array([s * D(a) * R_REF]), np.array([y]), 0.002)
                out.append(md.rivet(p[0], n[0], 0.0035, 0.002))
        p, n = on_env(np.array([math.pi * R_REF * 0.999]), np.array([y]), 0.002)
        out.append(md.rivet(p[0], n[0], 0.0035, 0.002))
    for y in (0.105, 0.088):
        p, n = dome_xy(0.0, y, -1)
        out.append(md.rivet(p + n * 0.0025, n, 0.003, 0.002))
    return out


# ---------------- comprobaciones y .glb ----------------
def clearance(fields, names):
    def gaps(P):
        q = (P - cs.C) / md.ESCALA
        d = q - md.D0
        r = np.linalg.norm(d, axis=1)
        A, E = np.arctan2(d[:, 0], d[:, 2]), np.arcsin(d[:, 1] / r)
        g = np.full(len(q), np.inf)
        up = q[:, 1] >= Y_BASE
        g[up] = md.dome_r(A[up], E[up]) - md.SHELL - r[up]
        lo = ~up & (q[:, 1] > y_bottom(az_of(q)) + 0.003)
        _, zc, _ = section(q[lo, 1])
        psi = np.arctan2(q[lo, 0], q[lo, 2] - zc)
        g[lo] = rho_low(psi, q[lo, 1]) - PLATE - np.hypot(q[lo, 0], q[lo, 2] - zc)
        inside = r < 0.25
        hw = cs.HW > 0.3
        return g[inside & hw].min(), g[inside & ~hw].min()

    h, nk = gaps(cs.P0)
    print("MEDIDA hueco a la cara de dentro (reposo): cabeza %.1f mm, cuello %.1f mm" % (h * 1000 * md.ESCALA, nk * 1000 * md.ESCALA))
    worst = []
    for k in names:
        s, t, c, _ = fields[k]
        h, nk = gaps(c + (cs.P0 + cs.B["targets"][k] - c - t) / (1 + s))
        worst.append((min(h, nk), k, h, nk))
    worst.sort()
    print("MEDIDA hueco con cada forma, peores: %s" % ", ".join(
        "%s (cabeza %.1f, cuello %.1f mm)" % (k, h * 1000 * md.ESCALA, nk * 1000 * md.ESCALA) for _, k, h, nk in worst[:3]))


def parts():
    out = [(md.dome(), "carcasa"), (closure(), "carcasa"), (grille(), "rejilla"), (frontal(), "carcasa")]
    lin, shelf = md.liner()
    out += [(lin, "carcasa"), (shelf, "carcasa")]
    plate = side_plate()
    out += [(plate, "carcasa"), (mirror(plate), "carcasa")]
    for f in filigree():
        out += [(f, "adornos"), (mirror(f), "adornos")]
    h = horn()
    out += [(h, "cuernos"), (mirror(h), "cuernos")]
    out += [(r, "ribete") for r in ribetes()]
    out += [(f, "adornos") for f in floron_and_crest()]
    out += [(r, "adornos") for r in rivets()]
    print("MEDIDA agujeros de la rejilla: %d" % len(HOLES))
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    v, f, c, base, count = [], [], [], 0, {}
    for (pv, pf), zone in parts():
        v.append(cs.C + md.ESCALA * np.asarray(pv, float))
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
    names = [k for k, fl in fields.items() if np.abs(md.deltas(v, fl)).max() > FORMA_MIN]
    clearance(fields, names)
    head = tr.RIG_JN.index("Head")
    jr = np.tile(np.array([head, 0, 0, 0]), (len(v), 1))
    w = np.tile(np.array([1.0, 0, 0, 0]), (len(v), 1))
    pid = "casco_cornudo"
    rigid = rigida_pack.separar(v, {k: md.deltas(v, fields[k]) for k in names})  # M47b: en la ficha, no en el .glb
    sha = tr.write_glb(OUT / (pid + ".glb"), v, cs.vertex_normals(v, f), f, jr, w, {}, pid, c)
    print("MEDIDA %s: %d vértices, %d triángulos, %d formas, %.2f MB" % (
        pid, len(v), len(f), len(names), (OUT / (pid + ".glb")).stat().st_size / 1e6))
    cards = [tr.card(pid, "Casco cornudo medieval", sha, [0.36, 0.38, 0.40], "accesorio", "cabeza", cubre=["pelo"])]
    cards[0]["rigida"] = rigid
    pack = {"formato": "gamemolde-pack", "version": 2, "id": "claude_cascos_cornudos",
            "nombre": "Cascos cornudos (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES, {"carcasa": "metal"})
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (pid + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
