"""Casco felino neón v2: hecho desde cero con la ficha planos/fichas/casco_felino.md (para comparar con el v1).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_casco_felino_v2.py
Escribe godot/packs/claude_cascos_felinos_v2/: casco_felino_v2, **una sola pieza** en la ranura «cabeza» (cubre «pelo»).
- Medidas de la ficha (todo × ESCALA, más junto a la cabeza: pedido del responsable), en sus ejes (x izquierda del personaje, y atrás, z arriba; origen = centro de la cabeza C);
  al final se pasan al .glb (Y arriba, mirando a +Z).
- Piezas de la ficha: carcasa, forro con almohadillas, tapa con cresta, orejas con cuenco y marco de neón, aletas,
  tomas de aire, visor con lengüetas, pivotes con emblema y tornillos, mentonera con pico y rejilla de lamas en V,
  barra de luz, galones y franjas, labio trasero, costuras, correa y hebilla. Todo encima de la carcasa: cada capa
  es un «parche» con grosor sobre la superficie de la carcasa (rejilla en ángulos, borde ajustado a su contorno).
- Zonas en COLOR_0 (los materiales de la ficha agrupados): (0,0,0) carcasa, r visor, g neón, b galones,
  r+g oscuro (tomas, rejilla, forro, correa, hebilla), r+b franjas rosas (y panel de la oreja), g+b metal.
- 100 % del hueso Head; con cada forma se estira y se mueve como la caja de la cabeza (como el v1).
- M47b: el .glb sale sin formas; su caja por forma va en «rigida» de la ficha (herramientas/rigida_pack.py).
Usa de otros generadores solo la infraestructura: cuerpo y formas (claude_casco) y el .glb (claude_traje).
"""
import json, math, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
for d in ("claude_casco", "claude_traje"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_casco as cs
import generar_traje as tr
sys.path.insert(0, str(HERE.parent / "herramientas"))
import rigida_pack  # M47b

OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_cascos_felinos_v2"
D = math.radians
ZONES = {"carcasa": (0, 0, 0), "visor": (1, 0, 0), "neon": (0, 1, 0), "galon": (0, 0, 1), "oscuro": (1, 1, 0),
         "franja": (1, 0, 1), "metal": (0, 1, 1)}
FORMA_MIN = 0.002

# ---------------- medidas de la ficha (metros, sus ejes) ----------------
C0 = np.array([0.0, 0.005, 0.005])                    # centro del elipsoide exterior (4.0)
AX, AY, AZ = 0.122, 0.148, 0.150                      # semiejes de arriba
AZ_LOW, AY_CHIN, Q_LOW = 0.160, 0.012, 4.0            # abajo más ancho (la mentonera y la nuca bajan rectas)
PLANE = ((-0.10, -0.130), (0.12, -0.100))             # corte de abajo: dos puntos (y, z) del plano (4.1.2)
SHELL = 0.006                                         # grosor de la carcasa
LINER_GAP, LINER_MIN = 0.001, 0.004                  # forro: hueco a la carcasa y grosor mínimo
ESCALA = 0.84                                        # todo el diseño, más junto a la cabeza (pedido del responsable)…
MUEVE = np.array([0.0, 0.005, 0.010])                # …y movido atrás y arriba (el cráneo sale más por ahí): holgura pareja
SKIN_GAP, NECK_GAP = 0.004 / ESCALA, 0.012 / ESCALA   # hueco a la piel: cabeza y cuello (el casco baja con la cabeza)
HUECO = (0.085, 0.105, 0.125)                         # hueco interior de la ficha (se agranda si la piel no cabe)
CAP = (0.002, 0.010)                                  # tapa: de dentro y de fuera sobre la carcasa (4.3)
EMBED = 0.0015                                        # lo que entra cada parche en lo de debajo (sin rendijas)
PASO = D(4.5)


def bake(p):
    """Ejes de la ficha → .glb."""
    p = np.asarray(p, float)
    p = ESCALA * p + MUEVE
    return cs.C + np.stack([p[..., 0], p[..., 2], -p[..., 1]], -1)


def unit(x):
    return x / np.linalg.norm(x, axis=-1, keepdims=True)


def direction(A, E):
    """az 0 = delante (−y), + = izquierda (+x); el 0 = horizontal."""
    return np.stack([np.cos(E) * np.sin(A), -np.cos(E) * np.cos(A), np.sin(E)], -1)


def angles(p):
    d = np.asarray(p, float) - C0
    return np.arctan2(d[..., 0], -d[..., 1]), np.arcsin(d[..., 2] / np.linalg.norm(d, axis=-1))


# ---------------- carcasa: superficie implícita ----------------
def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def g_shell(p):
    """< 0 dentro. Arriba, elipsoide de la ficha; abajo se ensancha (exponente 2 → Q_LOW) y la mentonera sale."""
    d = p - C0
    low = smooth(0.0, -0.10, d[..., 2])
    ay = AY + AY_CHIN * low * (d[..., 1] < 0)
    az = np.where(d[..., 2] > 0, AZ, AZ + (AZ_LOW - AZ) * low)
    q = 2 + (Q_LOW - 2) * low
    h = np.hypot(d[..., 0] / AX, d[..., 1] / ay)
    return (h ** q + np.abs(d[..., 2] / az) ** q) ** (1 / q) - 1


def r_shell(A, E):
    """Radio de la carcasa desde C0 en (A, E) (bisección)."""
    u = direction(A, E)
    lo, hi = np.full(u.shape[:-1], 0.03), np.full(u.shape[:-1], 0.40)
    for _ in range(40):
        m = (lo + hi) / 2
        out = g_shell(C0 + u * m[..., None]) > 0
        hi, lo = np.where(out, m, hi), np.where(out, lo, m)
    return (lo + hi) / 2


def normal(p):
    e = 1e-4
    g = np.stack([g_shell(p + e * np.eye(3)[k]) - g_shell(p - e * np.eye(3)[k]) for k in range(3)], -1)
    return unit(g)


def surf(A, E):
    """Punto de la cara de fuera de la carcasa y su normal."""
    p = C0 + direction(A, E) * r_shell(A, E)[..., None]
    return p, normal(p)


def plane_z(y):
    (y0, z0), (y1, z1) = PLANE
    return z0 + (y - y0) * (z1 - z0) / (y1 - y0)


def e_bottom(A):
    """Elevación del corte de abajo en cada azimut (bisección sobre la superficie)."""
    lo, hi = np.full_like(A, -1.4), np.full_like(A, 0.3)
    for _ in range(40):
        m = (lo + hi) / 2
        p, _ = surf(A, m)
        above = p[..., 2] > plane_z(p[..., 1])
        hi, lo = np.where(above, m, hi), np.where(above, lo, m)
    return (lo + hi) / 2


# ---------------- mallas ----------------
def faces(n, m, wrap_i):
    return cs.faces(n, m, False, wrap_i)


def boundary(F):
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    keys = set(map(tuple, e.tolist()))
    return np.array([x for x in e.tolist() if (x[1], x[0]) not in keys]).reshape(-1, 2)


def slab(O, I, F, K=4, inner=True):
    """Lámina con grosor: cara de fuera O (con F hacia fuera), de dentro I y un labio que las une en el borde
    (media caña con K tramos; recto si K = 1). inner=False: sin la cara de dentro (parche metido en lo de debajo,
    que no se ve; ahorra vértices)."""
    bnd = boundary(F)
    n = len(O)
    if len(bnd):
        bv = np.unique(bnd)
        cen, cnt = np.zeros_like(O), np.zeros(n)
        fc = O[F].mean(1)
        for k in range(3):
            np.add.at(cen, F[:, k], fc)
            np.add.at(cnt, F[:, k], 1)
        T = O[bv] - cen[bv] / cnt[bv, None]
        nr = unit(O[bv] - I[bv])
        T = unit(T - nr * (T * nr).sum(1, keepdims=True))
    row = np.zeros((K + 1, n), int)
    row[0], row[K] = np.arange(n), n + np.arange(n)
    V, base = [O, I], 2 * n
    if len(bnd):
        half, mid = (O[bv] - I[bv]) / 2, (O[bv] + I[bv]) / 2
        for k in range(1, K):
            th = math.pi * k / K
            V.append(mid + half * math.cos(th) + T * np.linalg.norm(half, axis=1, keepdims=True) * math.sin(th))
            row[k, bv] = base + np.arange(len(bv))
            base += len(bv)
    Fs = [F, F[:, ::-1] + n] if inner else [F]
    if len(bnd):
        a, b = bnd[:, 0], bnd[:, 1]
        for k in range(K):
            Fs += [np.stack([row[k, b], row[k, a], row[k + 1, a]], -1),
                   np.stack([row[k, b], row[k + 1, a], row[k + 1, b]], -1)]
    return cs.compact(np.concatenate(V), np.concatenate(Fs))


def outward(v, f, center=C0):
    """Las caras de fuera de una lámina mirando lejos de center."""
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return f if (fn * (v[f].mean(1) - center)).sum() > 0 else f[:, ::-1]


def mirror(vf):
    v, f = vf
    return v * np.array([-1.0, 1, 1]), f[:, ::-1]


def patch(center, ext, region, h_out, h_in, step=D(1.2), K=4, inner=False):
    """Parche con grosor sobre la carcasa: rejilla (az, el) alrededor de center (az, el) ± ext; se quedan las caras
    con los tres vértices dentro de region(p) ≤ 0 y su borde se lleva al contorno (Newton en (az, el)).
    h_out, h_in: alturas sobre la carcasa (número o función de p)."""
    a0, e0 = center
    A1 = np.arange(a0 - ext[0], a0 + ext[0] + step / 2, step)
    E1 = np.arange(e0 - ext[1], e0 + ext[1] + step / 2, step)
    A, E = [x.ravel() for x in np.meshgrid(A1, E1)]
    F = faces(len(E1), len(A1), False)
    inside = region(surf(A, E)[0]) <= 0
    full = inside[F].all(1)
    kept = F[full]
    if not len(kept):
        raise ValueError("parche vacío en %s" % (center,))
    cut = np.intersect1d(kept.ravel(), F[~full].ravel())
    A, E = A.copy(), E.copy()
    a, e = A[cut], E[cut]
    for _ in range(8):                                      # borde sobre el contorno
        f0 = region(surf(a, e)[0])
        da = (region(surf(a + 1e-5, e)[0]) - f0) / 1e-5
        de = (region(surf(a, e + 1e-5)[0]) - f0) / 1e-5
        g2 = da * da + de * de + 1e-12
        a, e = a - f0 * da / g2, e - f0 * de / g2
    A[cut], E[cut] = a, e
    return slab(*lift(A, E, kept, h_out, h_in), K, inner)


def lift(A, E, F, h_out, h_in):
    """Caras de fuera y de dentro de un parche: la carcasa subida h_out y h_in (sin los vértices que no usa F)."""
    used, inv = np.unique(F, return_inverse=True)
    F = inv.reshape(F.shape)
    p, n = surf(A[used], E[used])
    ho = h_out(p) if callable(h_out) else np.full(len(p), h_out)
    hi = h_in(p) if callable(h_in) else np.full(len(p), h_in)
    O, I = p + n * ho[:, None], p + n * hi[:, None]
    return O, I, outward(O, F)


# ---------------- contornos 2D (≤ 0 dentro, en metros) ----------------
def sd_poly(P, poly):
    """Distancia con signo de los puntos P (..., 2) al polígono (cerrado)."""
    poly = np.asarray(poly, float)
    d = np.full(P.shape[:-1], np.inf)
    s = np.ones(P.shape[:-1])
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        e, w = b - a, P - a
        t = np.clip((w @ e) / (e @ e), 0, 1)
        d = np.minimum(d, np.linalg.norm(w - t[..., None] * e, axis=-1))
        c1 = P[..., 1] >= a[1]
        c2 = P[..., 1] < b[1]
        c3 = e[0] * w[..., 1] - e[1] * w[..., 0] > 0
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(flip, -s, s)
    return s * d


def sd_line(P, pts, half):
    """Tira de media anchura half a lo largo de la polilínea pts."""
    pts = np.asarray(pts, float)
    d = np.full(P.shape[:-1], np.inf)
    for a, b in zip(pts[:-1], pts[1:]):
        e, w = b - a, P - a
        t = np.clip((w @ e) / (e @ e), 0, 1)
        d = np.minimum(d, np.linalg.norm(w - t[..., None] * e, axis=-1))
    return d - half


class Frame:
    """Plano tangente a la carcasa en la dirección de q (punto de la ficha): u horizontal, v hacia arriba."""
    def __init__(self, q, turn=0.0):
        self.a, self.e = angles(np.asarray(q, float))
        self.p, self.n = surf(self.a, self.e)
        up = np.array([0, 0, 1.0]) if abs(self.n[2]) < 0.95 else np.array([0, -1.0, 0])
        u = unit(np.cross(up, self.n))
        v = np.cross(self.n, u)
        c, s = math.cos(turn), math.sin(turn)
        self.u, self.v = u * c + v * s, v * c - u * s

    def uv(self, p):
        d = p - self.p
        return np.stack([d @ self.u, d @ self.v], -1)

    def at(self, u, v, h=0.0):
        return self.p + self.u * u + self.v * v + self.n * h


def decal(q, shape, h_out, h_in, turn=0.0, size=0.06, fine=0.004):
    """Parche plano (galón, franja…) con contorno shape(uv) ≤ 0 en el plano tangente de q; fine: paso máximo de la
    rejilla en metros (un tercio de lo más estrecho del contorno)."""
    fr = Frame(q, turn)
    ext = size / np.linalg.norm(fr.p - C0)
    return patch((fr.a, fr.e), (ext / max(math.cos(fr.e), 0.2), ext), lambda p: shape(fr.uv(p)), h_out, h_in,
                 step=min(D(2), ext / 6, fine / np.linalg.norm(fr.p - C0)), K=3)


def strip(pts, half, h_out, h_in, n=40):
    """Tira fina (costura, línea) de media anchura half sobre la carcasa, por la polilínea pts (puntos de la ficha
    que se llevan a la superficie); h_out, h_in como en patch. Puntas cerradas."""
    pts = np.asarray(pts, float)
    t = np.linspace(0, 1, n)
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    q = np.stack([np.interp(t * seg[-1], seg, pts[:, k]) for k in range(3)], -1)
    p, nr = surf(*angles(q))
    tg = unit(np.gradient(p, axis=0))
    b = unit(np.cross(tg, nr))
    ho = h_out(p) if callable(h_out) else np.full(n, h_out)
    hi = h_in(p) if callable(h_in) else np.full(n, h_in)
    prof = [(-1, hi), (1, hi), (1, ho), (-1, ho)]
    rings = np.stack([p + b * (half * sw) + nr * hh[:, None] for sw, hh in prof], 1)
    return tube(rings)


def para(w, h, slant):
    """Paralelogramo de w × h con los lados cortos inclinados slant."""
    k = h / 2 * math.tan(slant)
    return [(-w / 2 - k, -h / 2), (w / 2 - k, -h / 2), (w / 2 + k, h / 2), (-w / 2 + k, h / 2)]


def rotate(pts, ang):
    c, s = math.cos(ang), math.sin(ang)
    return [(x * c - y * s, x * s + y * c) for x, y in pts]


# ---------------- cuerpo: piel cerca del casco ----------------
_P = (cs.P0 - cs.C - np.array([MUEVE[0], MUEVE[2], -MUEVE[1]])) / ESCALA  # piel en el tamaño del diseño
SKIN = np.stack([_P[:, 0], -_P[:, 2], _P[:, 1]], 1)            # piel en los ejes de la ficha
_near = np.linalg.norm(SKIN - C0, axis=1) < 0.30
SKIN_ALL, _hw = SKIN[_near], cs.HW[_near]                               # para la correa
_in = SKIN_ALL[:, 2] > plane_z(SKIN_ALL[:, 1]) - 0.01                   # dentro del casco
SKIN, SKIN_PAD = SKIN_ALL[_in], np.where(_hw[_in] > 0.3, SKIN_GAP, NECK_GAP)


def skin_radius(A, E, bins=D(3)):
    """Radio desde C0 de la piel más su hueco en (A, E): el mayor de su casilla y de las vecinas (0 sin piel)."""
    sa, se = angles(SKIN)
    sr = np.linalg.norm(SKIN - C0, axis=1) + SKIN_PAD
    na, ne = int(round(2 * math.pi / bins)), int(round(math.pi / bins)) + 1
    ia, ie = np.floor((sa + math.pi) / bins).astype(int) % na, np.clip(((se + math.pi / 2) / bins).astype(int), 0, ne - 1)
    grid = np.zeros((ne, na))
    np.maximum.at(grid, (ie, ia), sr)
    g = grid.copy()
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            g = np.maximum(g, np.roll(np.roll(np.pad(grid, ((1, 1), (0, 0)))[1 + di:1 + di + ne], dj, 1), 0, 0))
    ja = np.floor((A + math.pi) / bins).astype(int) % na
    je = np.clip(((E + math.pi / 2) / bins).astype(int), 0, ne - 1)
    return g[je, ja]


# ---------------- 4.1 carcasa y 4.2 forro ----------------
def shell_grid(step=PASO, top=math.pi / 2 - D(1.5)):
    A1 = np.linspace(-math.pi, math.pi, int(round(2 * math.pi / step)), endpoint=False)
    eb = e_bottom(A1)
    rows = int(math.ceil((top - eb.min()) / step)) + 1
    t = np.linspace(0, 1, rows)[:, None]
    E = eb[None, :] + t * (top - eb[None, :])
    A = np.broadcast_to(A1, E.shape)
    F = faces(rows, len(A1), True)
    last = (rows - 1) * len(A1) + np.arange(len(A1))                # tapa del polo
    apex = rows * len(A1)
    F = np.concatenate([F, np.stack([last, np.roll(last, -1), np.full(len(A1), apex)], -1)])
    A, E = np.append(A.ravel(), 0.0), np.append(E.ravel(), math.pi / 2)
    return A, E, F, len(A1)


def shell():
    A, E, F, _ = shell_grid()
    p, n = surf(A, E)
    hidden = (cap_edge(p) - p[:, 2] < -0.008) | ((chin_region(p) < -0.008) & (p[:, 2] > plane_z(p[:, 1]) + 0.012))
    F = outward(p, F[~hidden[F].all(1)])                          # sin lo que tapan del todo la tapa y la mentonera
    v, f = cs.compact(np.concatenate([p, p - n * SHELL]), np.concatenate([F, F + len(p)]))
    k = len(v) // 2
    return slab(v[:k], v[k:], f[:len(F)])


def hueco(A, E):
    """Radio de la cara de dentro del forro: el hueco de la ficha, la piel + SKIN_GAP, almohadillas y acolchado."""
    u = direction(A, E)
    r_h = 1 / np.sqrt(((u / np.array(HUECO)) ** 2).sum(-1))
    p = u * r_h[..., None]
    # almohadillas de las mejillas (4.2.3): bultos de 14 mm hacia dentro en (±0,072, −0,035, −0,085)
    pad = 0.014 * np.exp(-(((np.abs(p[..., 0]) - 0.072) / 0.04) ** 2 + ((p[..., 1] + 0.035) / 0.035) ** 2
                           + ((p[..., 2] + 0.085) / 0.025) ** 2) ** 2)
    quilt = 0.002 * (np.cos(A * 6) * np.cos(E * 8)) ** 2             # acolchado en paneles (6 × 4)
    return np.maximum(r_h - pad - quilt, skin_radius(A, E))


def liner():
    A, E, F, ncol = shell_grid(D(7))
    p, n = surf(A, E)
    out = p - n * (SHELL + LINER_GAP)
    r_out = np.linalg.norm(out - C0, axis=1)
    r_in = np.minimum(hueco(A, E), r_out - LINER_MIN)
    thin = (hueco(A, E) > r_out - LINER_MIN).mean()
    inn = C0 + direction(A, E) * r_in[:, None]
    # el borde de abajo sube 2 mm (queda dentro de la carcasa)
    bot = np.arange(ncol)
    out[bot] += np.array([0, 0, 0.002])
    inn[bot] += np.array([0, 0, 0.002])
    F = outward(out, F)
    v, f = slab(inn, out, F[:, ::-1], K=1)                      # la cara que se ve es la de dentro
    ring = roll_ring(inn[bot], out[bot])
    print("MEDIDA forro: grosor %.1f–%.1f mm; %.0f %% con el mínimo (la piel no deja más)" % (
        (r_out - r_in).min() * 1000 * ESCALA, (r_out - r_in).max() * 1000 * ESCALA, thin * 100))
    return (v, f), ring


def roll_ring(inn, out, r=0.006):
    """4.2.4: borde enrollado sobre el contorno de abajo del forro."""
    m = len(inn)
    c = inn + unit(out - inn) * r * 0.6 + np.array([0, 0, r * 0.3])
    t = unit(np.roll(c, -1, 0) - np.roll(c, 1, 0))
    nz = unit(np.cross(t, unit(out - inn)))
    nr = np.cross(nz, t)
    th = np.linspace(0, 2 * math.pi, 10, endpoint=False)
    rings = c[:, None] + r * (np.cos(th)[None, :, None] * nr[:, None] + np.sin(th)[None, :, None] * nz[:, None])
    v = rings.reshape(-1, 3)
    return cs.orient_closed(v, cs.faces(m, len(th), True, True))


def back_lip():
    """4.1.6: el borde de abajo, entre y = +0,04 y la nuca, sale 8 mm y baja 6 mm."""
    A1 = np.linspace(D(118), D(242), 64)
    a1 = np.where(A1 > math.pi, A1 - 2 * math.pi, A1)
    p, n = surf(a1, e_bottom(a1))
    w = np.sin(np.linspace(0, math.pi, len(A1))) ** 0.5                         # se afina en las puntas
    w = np.where(p[:, 1] > 0.04, w, w * smooth(0.0, 0.04, p[:, 1]))
    nh = unit(n * np.array([1, 1, 0.0]))
    prof = [(0.0, 0.004), (0.0, -0.002), (0.6, -0.006), (1.0, -0.004), (1.0, 0.004)]  # (fuera × w, z)
    rings = np.stack([p - nh * 0.004 + nh * (x * 0.008 * w)[:, None] + np.array([0, 0, 1.0]) * (z * (w if z < 0 else np.ones_like(w)))[:, None]
                      for x, z in prof], 1)
    v = rings.reshape(-1, 3)
    m = len(prof)
    f = cs.faces(len(A1), m, False, True)
    i = np.arange(m)
    c0, c1 = len(v), len(v) + 1
    v = np.concatenate([v, [rings[0].mean(0), rings[-1].mean(0)]])
    f = np.concatenate([f, np.stack([np.full(m, c0), i, (i + 1) % m], -1),
                        np.stack([np.full(m, c1), (len(A1) - 1) * m + (i + 1) % m, (len(A1) - 1) * m + i], -1)])
    return cs.orient_closed(v, f)


def seams():
    """4.1.7: costuras como líneas oscuras finas: una en la nuca y una a cada lado del pivote a la mentonera."""
    out = [strip([(-0.09, 0.16, -0.075), (0.0, 0.17, -0.075), (0.09, 0.16, -0.075)], 0.001, 0.0003, -EMBED)]
    side = strip([(0.126, 0.002, -0.022), (0.126, 0.022, -0.084)], 0.001, 0.0003, -EMBED, n=16)
    return out + [side, mirror(side)]


# ---------------- 4.3 tapa ----------------
def cap_edge(p):
    """z del borde de la tapa: ceja a 0,066 delante (con punta en V a 0,056 en el centro), 0,025 detrás."""
    x, y = p[..., 0], p[..., 1]
    back = 0.060 + (np.clip(y, -0.15, 0.15) + 0.15) / 0.30 * (0.025 - 0.060)
    brow = 0.066 - 0.010 * np.clip(1 - np.abs(x) / 0.02, 0, 1)
    front = smooth(0.06, -0.06, y)                                  # delante manda la ceja
    return brow * front + back * (1 - front)


def cap_h(p):
    """Cara de fuera de la tapa, con la cresta central (4.3.4)."""
    return CAP[1] + 0.002 * np.exp(-(p[..., 0] / 0.008) ** 2)


def top_cap():
    A1 = np.linspace(-math.pi, math.pi, int(round(2 * math.pi / D(4))), endpoint=False)
    E1 = np.arange(D(-12), math.pi / 2 - D(2), D(4))
    A, E = [x.ravel() for x in np.meshgrid(A1, E1)]
    F = faces(len(E1), len(A1), True)
    last = (len(E1) - 1) * len(A1) + np.arange(len(A1))
    F = np.concatenate([F, np.stack([last, np.roll(last, -1), np.full(len(A1), len(A))], -1)])
    A, E = np.append(A, 0.0), np.append(E, math.pi / 2)
    region = lambda p: cap_edge(p) - p[..., 2]
    inside = region(surf(A, E)[0]) <= 0
    full = inside[F].all(1)
    kept = F[full]
    cut = np.intersect1d(kept.ravel(), F[~full].ravel())
    for _ in range(8):                                              # el borde sube por el meridiano hasta la ceja
        f0 = region(surf(A[cut], E[cut])[0])
        de = (region(surf(A[cut], E[cut] + 1e-5)[0]) - f0) / 1e-5
        E[cut] -= f0 / de
    return slab(*lift(A, E, kept, cap_h, CAP[0] - EMBED), K=4, inner=False)


# ---------------- 4.4 y 4.5 orejas ----------------
EAR = dict(base=(0.072, 0.005, 0.130), alto=0.088, ancho=0.082, fondo=0.045, cuenco=0.014, borde=0.005,
           bombeo=0.004, fuera=D(18), atras=D(8), baja=0.045)


def ear_frame():
    """Ejes de la oreja izquierda: up (base → punta), w (ancho, hacia fuera), d (fondo, hacia atrás)."""
    o = EAR
    a, b = o["fuera"], o["atras"]
    Ry = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    Rx = np.array([[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]])
    R = Rx @ Ry
    return np.array(o["base"]), R @ [0, 0, 1.0], R @ [1.0, 0, 0], R @ [0, 1.0, 0]


def ear_half_width(s):
    """Media anchura del triángulo a la altura s (0 base, 1 punta), lados abombados (4.4.1)."""
    o = EAR
    s = np.clip(s, 0, 1)
    return (o["ancho"] / 2) * (1 - s) + o["bombeo"] * np.sin(math.pi * s)


def bowl_depth(x, s):
    """Lo que entra el cuenco a la anchura x y la altura s (0 fuera del borde)."""
    o = EAR
    inner = max(ear_half_width(s) - o["borde"], 1e-6)
    return o["cuenco"] * max(1 - (x / inner) ** 2, 0) * np.clip((s - 0.05) / 0.1, 0, 1) * np.clip((0.88 - s) / 0.1, 0, 1)


def ear_section(s, m=28):
    """Sección (w, d): delante el cuenco (d > 0 entra), detrás el lomo convexo, que se estrecha a 0,6 arriba."""
    o = EAR
    hw = max(ear_half_width(s), 0.0012)
    back = o["fondo"] * (1 - 0.4 * np.clip(s, 0, 1)) * max(1 - np.clip(s, 0, 1) ** 3, 0.08)
    t = np.linspace(0, 2 * math.pi, m, endpoint=False)
    w = hw * np.cos(t)
    d = np.where(np.sin(t) > 0, back * np.abs(np.sin(t)) ** 0.7, 0.0)            # detrás: lomo
    inner = max(hw - o["borde"], 0)                                     # delante: cuenco con su borde
    bowl = np.where(np.abs(w) < inner, o["cuenco"] * (1 - (w / max(inner, 1e-6)) ** 2), 0.0)
    bowl *= np.clip((s - 0.05) / 0.1, 0, 1) * np.clip((0.88 - s) / 0.1, 0, 1)
    d = np.where(np.sin(t) <= 0, bowl, d)
    return np.stack([w, d], -1)


def ear():
    o = EAR
    base, up, w, dd = ear_frame()
    h = np.concatenate([np.linspace(-o["baja"], 0, 6), np.linspace(0, 1, 36)[1:] ** 0.9 * o["alto"]])
    secs = np.stack([ear_section(x / o["alto"]) for x in h])
    rings = base + up * h[:, None, None] + w * secs[..., 0:1] + dd * secs[..., 1:2]
    return tube(rings)


def ear_panel():
    """Panel del fondo del cuenco (zona franja): lámina de 1 mm delante del fondo, dentro del borde."""
    o = EAR
    base, up, w, dd = ear_frame()
    s = np.linspace(0.12, 0.82, 20)
    k = np.linspace(-1, 1, 15)
    O, I = [], []
    for si in s:
        inner = max(ear_half_width(si) - o["borde"] - 0.0015, 0)
        ww = k * inner
        bowl = o["cuenco"] * (1 - (ww / max(inner + 0.0015, 1e-6)) ** 2) * np.clip((si - 0.05) / 0.1, 0, 1) \
            * np.clip((0.88 - si) / 0.1, 0, 1)
        pt = base + up * (si * o["alto"]) + w * ww[:, None] + dd * bowl[:, None]
        O.append(pt - dd * 0.0009)
        I.append(pt + dd * 0.0003)
    O, I = np.concatenate(O), np.concatenate(I)
    F = faces(len(s), len(k), False)
    F = F if (np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]]) @ -dd).sum() > 0 else F[:, ::-1]
    return slab(O, I, F, K=2)


def ear_neon():
    """4.5: marco triangular de neón 3 mm dentro del borde del cuenco y 2 mm por delante del fondo."""
    o = EAR
    base, up, w, dd = ear_frame()
    s0, s1 = 0.08, 0.86
    hw = lambda s: ear_half_width(s) - o["borde"] - 0.003
    pts = []
    for s in np.linspace(s0, s1, 16):                                  # lado de fuera
        pts.append((hw(s), s))
    for s in np.linspace(s1, s0, 16)[1:]:                              # lado de dentro
        pts.append((-hw(s), s))
    for x in np.linspace(-hw(s0), hw(s0), 12)[1:-1]:                   # abajo
        pts.append((x, s0))
    path = np.array([base + up * (s * o["alto"]) + w * x + dd * (bowl_depth(x, s) - 0.0012) for x, s in pts])
    t = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0))
    nz = unit(np.cross(t, -dd))
    th = np.linspace(0, 2 * math.pi, 8, endpoint=False)
    r = 0.0018
    rings = path[:, None] + r * (np.cos(th)[None, :, None] * -dd + np.sin(th)[None, :, None] * nz[:, None])
    return cs.orient_closed(rings.reshape(-1, 3), cs.faces(len(path), len(th), True, True))


def tube(rings):
    n, m = rings.shape[:2]
    v, f = rings.reshape(-1, 3), cs.faces(n, m, False, True)
    i = np.arange(m)
    c0, c1 = len(v), len(v) + 1
    v = np.concatenate([v, [rings[0].mean(0), rings[-1].mean(0)]])
    f = np.concatenate([f, np.stack([np.full(m, c0), i, (i + 1) % m], -1),
                        np.stack([np.full(m, c1), (n - 1) * m + (i + 1) % m, (n - 1) * m + i], -1)])
    return cs.orient_closed(v, f)


# ---------------- 4.6 aletas y 4.7 tomas de aire ----------------
def fin():
    """Aleta de 0,075 × 0,018 con la punta atrás, inclinada 35° (atrás más baja), sobre la tapa; línea de neón."""
    q = (0.112, 0.065, 0.070)
    shape = [(-0.0375, -0.009), (0.020, -0.009), (0.0375, 0.0), (0.020, 0.009), (-0.0375, 0.009)]
    turn = D(-35)                                         # u apunta hacia atrás (lado izquierdo) y baja 35°
    body = decal(q, lambda uv: sd_poly(uv, shape), lambda p: cap_h(p) + 0.006, CAP[1] - EMBED, turn, 0.05)
    line = [(-0.032, -0.0015), (0.020, -0.0015), (0.028, 0.0), (0.020, 0.0015), (-0.032, 0.0015)]
    neon = decal(q, lambda uv: sd_poly(uv, line), lambda p: cap_h(p) + 0.0067, lambda p: cap_h(p) + 0.005, turn, 0.05,
                 fine=0.001)
    return body, neon


def vents():
    """Toma frontal en forma de ojo con dos lamas, y dos ranuras arriba (zona oscuro)."""
    eye = lambda uv: np.abs(uv[..., 1]) - 0.005 * (1 - (uv[..., 0] / 0.013) ** 2)     # ojo: puntas a ±0,013
    out = [decal((0, -0.140, 0.095), eye, lambda p: cap_h(p) + 0.0025, CAP[1] - EMBED, size=0.03)]
    for dz in (-0.0016, 0.0016):                                  # lamas
        out.append(strip([(-0.010, -0.140, 0.095 + dz), (0.010, -0.140, 0.095 + dz)], 0.0006,
                         lambda p: cap_h(p) + 0.0040, lambda p: cap_h(p) + 0.001, n=12))
    slot = strip([(0.045, -0.075, 0.138), (0.045, -0.045, 0.142)], 0.002, lambda p: cap_h(p) + 0.0025,
                 CAP[1] - EMBED, n=12)
    return out + [slot, mirror(slot)]


# ---------------- 4.8 visor, 4.9–4.11 pivotes ----------------
PIVOT = np.array([0.126, 0.0, 0.010])
VISOR_H = (0.006, 0.009)


def visor_region(p):
    """Banda delante: arriba 0,064 (baja a la lengüeta), abajo de −0,048 a −0,015 en los lados; lengüetas de
    radio 0,022 en los pivotes; agujero de pivote r 0,005 y dos agujeros de 0,0015 delante de cada uno."""
    a, _ = angles(p)
    s = np.clip(np.abs(a) / D(90), 0, 1)
    z = p[..., 2]
    top0 = cap_edge(p) + 0.004                                          # se mete bajo la ceja de la tapa
    top = top0 - (top0 - 0.032) * smooth(0.55, 1.0, s)
    bot = -0.048 + 0.033 * s ** 1.5
    band = np.maximum(np.maximum(z - top, bot - z), (np.abs(a) - D(90)) * 0.12)
    yz = lambda c: np.hypot(p[..., 1] - c[1], p[..., 2] - c[2])
    tabs = np.minimum(yz(PIVOT) - 0.022, 1.0) + np.where(np.abs(p[..., 0]) > 0.09, 0, 1.0)
    reg = np.minimum(band, tabs)
    holes = yz(PIVOT) - 0.005
    for dy in (-0.012, -0.017):
        holes = np.minimum(holes, np.hypot(p[..., 1] - dy, p[..., 2] - 0.012) - 0.0015)
    holes = np.where(np.abs(p[..., 0]) > 0.09, holes, 1.0)
    return np.maximum(reg, -holes)


def visor():
    return patch((0.0, D(4)), (D(112), D(34)), visor_region, VISOR_H[1], VISOR_H[0], step=D(3.5), inner=True)


def pivot(side=1):
    """Disco r 0,026 × 0,010 con escalón (r 0,022, −2 mm); emblema: aro y cabeza de gato con ojos; tornillo."""
    a, e = angles(PIVOT)
    p, n = surf(a, e)
    ax = np.array([1.0, 0, 0])
    o = np.array([p[0] + VISOR_H[0], 0, PIVOT[2]])                    # cara de dentro, sobre el visor
    disc = cs.lathe([(0.0005, -0.012), (0.026, -0.012), (0.026, 0.0085), (0.0245, 0.010), (0.022, 0.010),
                     (0.022, 0.008), (0.0005, 0.008)], o, ax, 40)
    top = o + ax * 0.008
    ring = cs.lathe([(0.018, 0.0), (0.021, 0.0), (0.021, 0.0015), (0.018, 0.0015)], top, ax, 40)
    cat = [cat_head(top), cat_eye(top, 1), cat_eye(top, -1)]
    screw = cs.lathe([(0.0005, -0.016), (0.0018, -0.016), (0.0018, -0.002), (0.004, -0.002), (0.004, -0.0005),
                      (0.0005, 0.0)], o + ax * 0.0035, ax, 16)
    parts = [(disc, "oscuro"), (ring, "neon"), (cat[0], "neon"), (cat[1], "oscuro"), (cat[2], "oscuro"),
             (screw, "metal")]
    return parts if side > 0 else [(mirror(vf), z) for vf, z in parts]


def cat_outline():
    """Cabeza de gato de 0,018 × 0,017: círculo con dos orejas triangulares (contorno en (y hacia delante, z))."""
    t = np.linspace(0, 2 * math.pi, 48, endpoint=False)
    r = 0.0072
    pts = np.stack([r * np.cos(t) * 1.15, r * np.sin(t) - 0.0012], -1)
    for s in (-1, 1):                                                  # orejas: empujar hacia fuera dos picos
        ang = np.arctan2(pts[:, 1] + 0.0012, pts[:, 0] / 1.15)
        k = np.exp(-((ang - math.pi / 2 + s * D(42)) / D(16)) ** 2)
        pts = pts * (1 + 0.62 * k)[:, None]
    return pts


def cat_head(top):
    pts = cat_outline()
    ny, nz = np.array([0, -1.0, 0]), np.array([0, 0, 1.0])            # delante = −y
    ax = np.array([1.0, 0, 0])
    ring = top + ny * pts[:, 0:1] + nz * pts[:, 1:2]
    v = np.concatenate([ring, ring + ax * 0.0015, [top, top + ax * 0.0015]])
    m = len(pts)
    i = np.arange(m)
    j = (i + 1) % m
    f = np.concatenate([np.stack([np.full(m, 2 * m), j, i], -1), np.stack([np.full(m, 2 * m + 1), i + m, j + m], -1),
                        np.stack([i, j, j + m], -1), np.stack([i, j + m, i + m], -1)])
    return cs.orient_closed(v, f)


def cat_eye(top, s):
    """Ojo rasgado (rombo) un poco por encima de la cara del gato."""
    c = top + np.array([0.0012, -0.0034 * s, 0.0003])
    ny, nz, ax = np.array([0, -1.0, 0]), np.array([0, 0, 1.0]), np.array([1.0, 0, 0])
    u = unit(ny * s * math.cos(D(20)) + nz * math.sin(D(20)))
    w = np.cross(ax, u)
    q = [c + u * 0.0022, c + w * 0.0009, c - u * 0.0022, c - w * 0.0009]
    v = np.array(q + [x + ax * 0.0008 for x in q])
    f = np.array([[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5], [0, 5, 1], [1, 5, 6], [1, 6, 2],
                  [2, 6, 7], [2, 7, 3], [3, 7, 4], [3, 4, 0]])
    return cs.orient_closed(v, f)


# ---------------- 4.12 mentonera y 4.13 rejilla ----------------
VENT = dict(top=0.060, bot=0.034, z0=-0.120, z1=-0.068)


def vent_region(p):
    x, z = p[..., 0], p[..., 2]
    hw = VENT["bot"] / 2 + (z - VENT["z0"]) / (VENT["z1"] - VENT["z0"]) * (VENT["top"] - VENT["bot"]) / 2
    return np.maximum(np.maximum(np.abs(x) - hw, VENT["z0"] - z), z - VENT["z1"])


def chin_out(p):
    """Cara de fuera de la mentonera: +3 mm y el pico (12 mm en el centro, cae hasta x = ±0,040)."""
    return 0.003 + 0.012 * np.clip(1 - np.abs(p[..., 0]) / 0.040, 0, 1) * smooth(-0.046, -0.07, p[..., 2])


def chin_region(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    tip = -0.005 * np.clip(1 - np.abs(x) / 0.03, 0, 1)                  # punta abajo en el centro (4.12.3)
    reg = np.maximum(np.maximum(z - (-0.046), plane_z(y) - 0.004 + tip - z), y - 0.020)
    return np.maximum(reg, -vent_region(p))


def chin_guard():
    return patch((0.0, D(-38)), (D(118), D(26)), chin_region, chin_out, -0.005, step=D(3.5))


def chin_vent():
    """Malla oscura de fondo y cuatro lamas en V con el vértice abajo, dentro de la abertura."""
    out = [patch((0.0, D(-40)), (D(22), D(16)), lambda p: vent_region(p) - 0.001, 0.0005, -EMBED, step=D(2))]
    for k in range(4):
        zc = -0.112 + 0.0105 * k
        line = lambda p, zc=zc: np.maximum(np.abs(p[..., 2] - (zc + 0.35 * np.abs(p[..., 0]))) - 0.002,
                                           vent_region(p) + 0.0015)
        out.append(patch((0.0, D(-40)), (D(22), D(16)), line, lambda p: chin_out(p) - 0.003, 0.0, step=D(1)))
    return out


# ---------------- 4.14 barra de luz y 4.15 decoraciones ----------------
def light_bar():
    q = (0, 0.151, -0.045)
    pill = lambda w, h: (lambda uv: sd_line(uv, [(-w / 2 + h / 2, 0), (w / 2 - h / 2, 0)], h / 2))
    frame = decal(q, pill(0.066, 0.011), 0.0006, -EMBED, size=0.05)
    bar = decal(q, pill(0.060, 0.007), 0.002, -EMBED, size=0.05)
    return frame, bar


def chevron(arm, width, ang):
    """V de dos brazos de arm × width que se juntan en el origen con ángulo ang; apunta hacia +u."""
    h = ang / 2
    pts = []
    for s in (1, -1):
        d = np.array([-math.cos(h), s * math.sin(h)])
        pts.append(d)
    a, b = pts
    def f(uv):
        da = sd_line(uv, [(0, 0), tuple(a * arm)], width / 2)
        db = sd_line(uv, [(0, 0), tuple(b * arm)], width / 2)
        return np.minimum(da, db)
    return f


def decals():
    """Tabla 4.15: (contorno, punto, giro, zona, sobre qué)."""
    deco = []
    on_cap = (lambda p: cap_h(p) + 0.002, lambda p: cap_h(p) - EMBED)
    on_body = (0.0012, -EMBED)
    on_chin = (lambda p: chin_out(p) + 0.0012, lambda p: chin_out(p) - EMBED)
    # tapa: galón en V apuntando delante; líneas delante de las orejas; línea de la ceja
    deco.append(("galon", decal((0.105, -0.040, 0.085), chevron(0.040, 0.010, D(70)), *on_cap, turn=math.pi, size=0.05)))
    p0, p1 = np.array([0.040, -0.110, 0.115]), np.array([0.085, -0.060, 0.125])
    deco.append(("franja", strip([p0, p1], 0.0015, *on_cap, n=24)))
    brow = ("franja", strip([(-0.015, -0.147, 0.072), (0.015, -0.147, 0.072)], 0.0015, *on_cap, n=12))
    # cuerpo: franja bajo el pivote, galón trasero, rombo de la nuca
    deco.append(("franja", decal((0.118, 0.040, -0.060), lambda uv: sd_poly(uv, para(0.050, 0.012, D(30))), *on_body,
                                 turn=D(-30), size=0.05)))
    deco.append(("galon", decal((0.095, 0.105, -0.010), lambda uv: sd_poly(uv, para(0.035, 0.012, D(30))), *on_body,
                                turn=D(-20), size=0.04)))
    deco.append(("galon", decal((0.060, 0.140, -0.040), lambda uv: sd_poly(uv, [(0, -0.009), (0.007, 0), (0, 0.009),
                                                                               (-0.007, 0)]), *on_body, size=0.03)))
    # mentonera: galón central (V con el vértice abajo) y dos franjas paralelas a cada lado
    chin_v = ("galon", decal((0, -0.154, -0.060), lambda uv: chevron(0.030, 0.008, D(80))(np.stack([-uv[..., 1], uv[..., 0]], -1)),
                             *on_chin, size=0.04))
    for q in ((0.100, -0.095, -0.100), (0.108, -0.075, -0.115)):
        deco.append(("franja", decal(q, lambda uv: sd_poly(uv, para(0.040, 0.010, D(35))), *on_chin, turn=D(35),
                                     size=0.04)))
    out = []
    for zone, vf in deco:
        out += [(vf, zone), (mirror(vf), zone)]
    return out + [(brow[1], "franja"), (chin_v[1], "galon")]


# ---------------- 4.16 correa y 4.17 hebilla ----------------
STRAP = [(0.080, -0.010, -0.100), (0.070, -0.020, -0.165), (0.0, -0.035, -0.185), (-0.070, -0.020, -0.165),
         (-0.080, -0.010, -0.100)]


def catmull(pts, n=60):
    P = np.asarray(pts, float)
    P = np.concatenate([[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]])
    out = []
    for i in range(1, len(P) - 2):
        for t in np.linspace(0, 1, n // (len(pts) - 1), endpoint=False):
            p0, p1, p2, p3 = P[i - 1:i + 3]
            out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    out.append(P[-2])
    return np.array(out)


def push_off_skin(path, gap=0.004 / ESCALA):
    """Aleja de la piel los puntos de la correa que quedan a menos de gap (hacia fuera del eje del cuello)."""
    path = path.copy()
    for _ in range(30):
        d = np.linalg.norm(SKIN_ALL[None] - path[:, None], axis=2)
        near = d.min(1) < gap
        if not near.any():
            break
        out = unit((path - np.array([0, 0.04, 0]) * np.array([1, 1, 0])) * np.array([1, 1, 0]))
        path[near] += out[near] * 0.001
    return path, np.linalg.norm(SKIN_ALL[None] - path[:, None], axis=2).min()


def strap():
    path, gap = push_off_skin(catmull(STRAP))
    t = unit(np.gradient(path, axis=0))
    out = unit((path - np.array([0, 0.04, path[0, 2]])) * np.array([1, 1, 0]) + np.array([0, 0, -0.3]))
    nrm = unit(out - t * (out * t).sum(1, keepdims=True))
    b = np.cross(t, nrm)
    prof = [(-0.010, 0), (0.010, 0), (0.010, 0.0025), (-0.010, 0.0025)]
    v, f = cs.sweep(path, nrm, b, prof, closed=False)
    # hebilla (lado izquierdo) en el punto de la correa más cercano a (+0,074, −0,018, −0,150)
    k = np.argmin(np.linalg.norm(path - np.array([0.074, -0.018, -0.150]), axis=1))
    buckle = rbox(path[k] + nrm[k] * 0.004, (t[k], b[k], nrm[k]), (0.016, 0.011, 0.004))
    tab = rbox(path[k] + nrm[k] * 0.0085, (t[k], b[k], nrm[k]), (0.006, 0.008, 0.001))
    print("MEDIDA correa: a %.1f mm de la piel como mínimo" % (gap * 1000 * ESCALA))
    return [((v, f), "oscuro"), (buckle, "oscuro"), (tab, "franja")]


def rbox(c, axes, half, e=0.25, n=12):
    """Caja de esquinas redondeadas (superelipsoide) de semilados half en los ejes axes."""
    u, w = np.meshgrid(np.linspace(-math.pi / 2, math.pi / 2, n), np.linspace(-math.pi, math.pi, 2 * n, endpoint=False),
                       indexing="ij")
    sp = lambda x: np.sign(x) * np.abs(x) ** e
    x, y, z = sp(np.cos(u)) * sp(np.cos(w)), sp(np.cos(u)) * sp(np.sin(w)), sp(np.sin(u))
    v = c + sum(a * h * q[..., None] for a, h, q in zip(axes, half, (x, y, z)))
    v = v.reshape(-1, 3)
    return cs.orient_closed(*cs.compact(*weld_grid(v, cs.faces(n, 2 * n, False, True))))


def weld_grid(v, f):
    key = np.round(v, 7)
    _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    f = inv.ravel()[f]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    return v[idx], f


# ---------------- comprobaciones y .glb ----------------
def clearance(fields, names, inner_r):
    """Hueco de la piel a la cara de dentro del forro, en reposo y con cada forma (piel llevada al casco en reposo)."""
    def gap(P):
        b = (np.stack([P[:, 0] - cs.C[0], -(P[:, 2] - cs.C[2]), P[:, 1] - cs.C[1]], 1) - MUEVE) / ESCALA
        A, E = angles(b)
        r = np.linalg.norm(b - C0, axis=1)
        m = (b[:, 2] > plane_z(b[:, 1]) + 0.004) & (r < r_shell(A, E) + 0.005)     # dentro del casco
        return (inner_r(A[m], E[m]) - r[m]).min()

    print("MEDIDA hueco de la piel al forro (reposo): mín %.1f mm" % (gap(cs.P0) * 1000 * ESCALA))
    worst = []
    for k in names:
        s, t, c, _ = fields[k]
        worst.append((gap(c + (cs.P0 + cs.B["targets"][k] - c - t) / (1 + s)), k))
    worst.sort()
    print("MEDIDA hueco con cada forma: peores %s" % ", ".join("%.1f mm (%s)" % (a * 1000 * ESCALA, b) for a, b in worst[:3]))


def deltas(pos, field):
    s, t, c, _ = field
    return (s * (pos - c) + t).astype(np.float32)


def parts():
    out = [(shell(), "carcasa"), (back_lip(), "carcasa"), (top_cap(), "carcasa"), (visor(), "visor"),
           (chin_guard(), "carcasa")]
    out += [(s, "oscuro") for s in seams()]
    lin, ring = liner()
    out += [(lin, "oscuro"), (ring, "oscuro")]
    for vf, zone in ((ear(), "carcasa"), (ear_panel(), "franja"), (ear_neon(), "neon")):
        out += [(vf, zone), (mirror(vf), zone)]
    body, neon = fin()
    out += [(body, "carcasa"), (mirror(body), "carcasa"), (neon, "neon"), (mirror(neon), "neon")]
    out += [(v, "oscuro") for v in vents()]
    out += pivot(1) + pivot(-1)
    out += [(v, "oscuro") for v in chin_vent()]
    frame, bar = light_bar()
    out += [(frame, "oscuro"), (bar, "neon")]
    out += decals()
    out += strap()
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    v, f, c, base, count = [], [], [], 0, {}
    for (pv, pf), zone in parts():
        if len(pf) > 1500:
            print("  pieza %s: %d triángulos" % (zone, len(pf)))
        v.append(bake(pv))
        f.append(np.asarray(pf, int) + base)
        c.append(np.tile(ZONES[zone] + (1,), (len(pv), 1)))
        base += len(pv)
        count[zone] = count.get(zone, 0) + len(pf)
    v, f, c = np.concatenate(v), np.concatenate(f), np.concatenate(c).astype(float)
    print("MEDIDA triángulos por zona: %s" % ", ".join("%s %d" % kv for kv in count.items()))
    b = np.stack([v[:, 0] - cs.C[0], -(v[:, 2] - cs.C[2]), v[:, 1] - cs.C[1]], 1)
    print("MEDIDA casco (ejes de la ficha): x %.3f…%.3f, y %.3f…%.3f, z %.3f…%.3f m" % (
        b[:, 0].min(), b[:, 0].max(), b[:, 1].min(), b[:, 1].max(), b[:, 2].min(), b[:, 2].max()))
    fields = cs.shape_fields()
    names = [k for k, fl in fields.items() if np.abs(deltas(v, fl)).max() > FORMA_MIN]
    A, E, _, _ = shell_grid()
    clearance(fields, names, lambda a, e: np.minimum(hueco(a, e), r_shell(a, e) - SHELL - LINER_GAP - LINER_MIN))
    head = tr.RIG_JN.index("Head")
    jr = np.tile(np.array([head, 0, 0, 0]), (len(v), 1))
    w = np.tile(np.array([1.0, 0, 0, 0]), (len(v), 1))
    pid = "casco_felino_v2"
    rigid = rigida_pack.separar(v, {k: deltas(v, fields[k]) for k in names})  # M47b: en la ficha, no en el .glb
    sha = tr.write_glb(OUT / (pid + ".glb"), v, cs.vertex_normals(v, f), f, jr, w, {}, pid, c)
    print("MEDIDA %s: %d vértices, %d triángulos, %d formas, %.2f MB" % (
        pid, len(v), len(f), len(names), (OUT / (pid + ".glb")).stat().st_size / 1e6))
    cards = [tr.card(pid, "Casco felino neón (v2)", sha, [0.14, 0.10, 0.13], "accesorio", "cabeza",
                     cubre=["pelo"])]                       # quita el peinado sin ser pelo (sin su física)
    cards[0]["rigida"] = rigid
    pack = {"formato": "gamemolde-pack", "version": 2, "id": "claude_cascos_felinos_v2",
            "nombre": "Cascos felinos v2 (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
