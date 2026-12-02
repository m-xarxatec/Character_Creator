"""Short de cuero negro de talle alto con fruncido y ligas al muslo (ficha: planos/fichas/short_cuero.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_short_cuero.py [--ref CARPETA]
Escribe godot/packs/claude_short_cuero/: una sola pieza (ranura «ropa_piernas») con mapa del cuerpo.
Con --ref escribe además en CARPETA la misma pieza sin mapa (formas horneadas) para comparar_mapa.
- Tela: la piel recortada (pretina al bajo, por ángulo del muslo) y separada 2,5 mm SIN alisar (entra en el surco y
  la ingle: alisada hacía puente); fruncido delante (base, canal y 8 pliegues por lado) por desplazamiento.
- Pretina en V: otra hoja a 4 mm con canto redondo (escalón sobre la tela). Dobladillo que abraza el bajo.
- Costuras y pespuntes en relieve. Ligas, tirantes y lengüetas: tiras con grosor que dan la vuelta a las anillas.
- Anillas: rígidas, con la piel de su centro.
Zonas (COLOR_0): (0,0,0) tela, r acabados (pretina, dobladillo), g ligas, b metal, r+g costuras.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_traje_top"))
import generar_traje_top as tt

lm, v3, v2, bl, sud, tr, bk, ct, tf = tt.lm, tt.v3, tt.v2, tt.bl, tt.sud, tt.tr, tt.bk, tt.ct, tt.tf
P0, F0, unit, smooth = tt.P0, sud.F0, tt.unit, tt.smooth
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_short_cuero"
PID, NAME = "short_cuero", "Short de cuero con ligas"
ZONES = {"tela": (0, 0, 0, 1), "acabados": (1, 0, 0, 1), "ligas": (0, 1, 0, 1), "metal": (0, 0, 1, 1),
         "costuras": (1, 1, 0, 1)}
GAP, GAP_HEM, GAP_PRE = 0.0025, 0.0030, 0.0040
AXIS_Z = [(0.90, 0.020), (0.97, 0.045), (1.22, 0.045)]
PHI = [0, 15, 30, 45, 60, 90, 120, 150, 165, 180]
TOP = [1.022, 1.023, 1.025, 1.027, 1.029, 1.030, 1.030, 1.028, 1.027, 1.026]     # canto de arriba de la pretina
BOT = [0.935, 0.950, 0.963, 0.972, 0.978, 0.983, 0.982, 0.979, 0.976, 0.972]     # canto de abajo (V delante)
V_ROUND = 3.0                    # grados: punta de la V redondeada (~6 mm)
OVERLAP = 0.005                  # la tela sigue bajo la pretina
TH = [0, 45, 90, 135, 180, 225, 270, 315, 360]
HEM = [0.756, 0.749, 0.744, 0.747, 0.752, 0.763, 0.772, 0.765, 0.756]           # bajo por θ del muslo
LEG_C = [(0.685, 0.1095, 0.045), (0.72, 0.105, 0.043), (0.75, 0.101, 0.038)]    # centro del muslo (y, |x|, z)
# fruncido
FR_Y = [0.805, 0.820, 0.840, 0.860, 0.880, 0.900, 0.920, 0.935]
FR_W = [0.018, 0.030, 0.040, 0.045, 0.045, 0.038, 0.026, 0.008]
FR_Y0 = [0.925, 0.909, 0.893, 0.877, 0.861, 0.845, 0.829, 0.813]
FR_L = [0.024, 0.033, 0.038, 0.042, 0.042, 0.038, 0.030, 0.018]
FR_BASE, FR_CANAL, FR_H, FR_S, FR_RISE = 0.0015, 0.0015, 0.0028, 0.003, 0.012
# ligas, tirantes, anillas
LIGA_Y, LIGA_W, LIGA_T, LIGA_GAP = 0.685, 0.013, 0.0022, 0.0015
TIR_W, TIR_T, TIR_Y0, TIR_Y1 = 0.011, 0.0018, 0.7535, 0.700
LEN_W, LEN_H, LEN_Y0, LEN_Y1 = 0.013, 0.0018, 0.742, 0.764
RING_B = dict(theta=0, y=LIGA_Y, h=0.0060, R=0.00925, r=0.00175, n=24, m=8)     # h: centro de la sección
RING_S = dict(theta=90, y=0.692, h=0.0050, R=0.0044, r=0.0011, n=16, m=6)
FLAP = 0.008                     # presilla de la liga
BRIDGE_X, BRIDGE_DIP, BRIDGE_Y = 0.045, 0.006, (0.782, 0.800, 0.935, 0.960)   # puente del surco del glúteo
SHEET = [None]                   # la hoja de la tela, para las costuras
TRUNK_T = (sud.arm_w < 0.3) & ~sud.hand_like & (sud.main_bone != "Head")


def table(x, xs, ys):
    return np.interp(x, xs, ys)


def axis_z(y):
    return np.interp(y, *zip(*AXIS_Z))


def phi(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - axis_z(p[:, 1])))


def top_y(f):
    return table(f, PHI, TOP)


def bot_y(f):
    return table(np.sqrt(np.asarray(f) ** 2 + V_ROUND ** 2), PHI, BOT)


def leg_c(y):
    y = np.asarray(y, float)
    return np.interp(y, [r[0] for r in LEG_C], [r[1] for r in LEG_C]), np.interp(y, [r[0] for r in LEG_C],
                                                                                 [r[2] for r in LEG_C])


def theta(p):
    """Ángulo alrededor del muslo de su lado: 0 delante, 90 por fuera, 180 detrás, 270 por dentro."""
    s = np.where(p[:, 0] >= 0, 1.0, -1.0)
    cx, cz = leg_c(p[:, 1])
    return (90 - np.degrees(np.arctan2(p[:, 2] - cz, s * p[:, 0] - cx))) % 360


def hem_y(p):
    return table(theta(p), TH, HEM)


# ---------------- superficie ----------------
def fr_out(p):
    """Distancia por fuera del contorno del fruncido (< 0 dentro)."""
    x, y = np.abs(p[:, 0]), p[:, 1]
    w = np.interp(y, FR_Y, FR_W, left=0, right=0)
    d = np.maximum.reduce([x - w, y - FR_Y[-1], FR_Y[0] - y])
    return np.where(p[:, 2] > 0.03, d, 1.0)


def fruncido(p):
    x, y = p[:, 0], p[:, 1]
    d = fr_out(p)
    base = FR_BASE * smooth(1 - np.maximum(d, 0) / 0.010)
    inner = smooth(0.5 - d / 0.006)
    in_y = smooth((FR_Y[-1] - y) / 0.004) * smooth((y - FR_Y[0]) / 0.004)
    canal = -FR_CANAL * np.exp(-(x / 0.0017) ** 2) * in_y
    ridge = np.zeros(len(p))
    for y0, L in zip(FR_Y0, FR_L):
        y0 = np.where(x < 0, y0 - 0.004, y0)
        u = np.abs(x) / L
        yc = y0 + FR_RISE * u ** 2
        h = FR_H * np.clip(1 - u, 0, 1) * np.exp(-((y - yc) / FR_S) ** 2)
        ridge = np.maximum(ridge, h)
    return base + (canal + ridge) * inner


def cloth_gap(p):
    """Separación de la tela sobre la piel en cada punto de piel."""
    g = GAP + (GAP_HEM - GAP) * smooth((hem_y(p) + 0.010 - p[:, 1]) / 0.003)
    return g + fruncido(p)


def surf_gap(p):
    """Altura de la superficie de fuera (tela o pretina) sobre la piel."""
    return np.where(p[:, 1] > bot_y(phi(p)), GAP_PRE, cloth_gap(p))


# ---------------- cortes ----------------
def legs_off(V):
    return np.where(np.maximum(V[:, 4], V[:, 5]) > 0.5, 1.0, -1.0)


def cut_tela(V):
    p = V[:, :3]
    return np.maximum.reduce([p[:, 1] - (bot_y(phi(p)) + OVERLAP), hem_y(p) - p[:, 1], legs_off(V)])


def cut_pre(V):
    p = V[:, :3]
    f = phi(p)
    return np.maximum.reduce([p[:, 1] - top_y(f), bot_y(f) - p[:, 1], legs_off(V)])


def tela():
    V, F, _ = ct.cut_skin([cut_tela], (0.70, 1.06))
    for _ in range(2):                              # rejilla fina en el fruncido
        near = lambda A: np.where(fr_out(A[:, :3]) < 0.012, 0.0, 1.0)
        V, F = ct.refine_near(V, F, near, 0.5)
        V = bk.on_skin(V)[0]
    q, si, sw, n = bk.on_skin(V)
    g = cloth_gap(q)
    O = bridge(bk.push_out(q + n * g[:, None], np.full(len(q), GAP)))
    si, sw = lm.cloth_anchors(O, GAP)               # en el puente, colgada de los dos glúteos
    return O, F, sud.boundary_loops(F), si, sw


def bridge(O):
    """Solo en el surco del glúteo: la tela no entra; queda BRIDGE_DIP por debajo de la recta entre los glúteos
    (si entra, al crecer las nalgas el surco se cierra y la tela queda dentro). La ingle y las piernas, sin alisar."""
    y = np.linspace(0.78, 0.98, 41)
    z = np.mean([hit(np.c_[np.full(41, sg * BRIDGE_X), y, np.zeros(41)], np.tile([0, 0, -1.0], (41, 1)),
                     TRUNK_TRIS, True)[0][:, 2] for sg in (1, -1)], 0)       # lo más atrás del glúteo
    x, yy = O[:, 0], O[:, 1]
    zb = np.interp(yy, y, z) - GAP + BRIDGE_DIP * np.clip(1 - (x / BRIDGE_X) ** 2, 0, 1)
    w = smooth((yy - BRIDGE_Y[0]) / (BRIDGE_Y[1] - BRIDGE_Y[0])) * smooth((BRIDGE_Y[3] - yy) / (BRIDGE_Y[3] - BRIDGE_Y[2]))
    w = w * (np.abs(x) < BRIDGE_X) * (O[:, 2] < 0)
    O = O.copy()
    O[:, 2] = np.where(w > 0, np.minimum(O[:, 2], O[:, 2] + (zb - O[:, 2]) * w), O[:, 2])
    return O


def pretina():
    V, F, loops = ct.cut_skin([cut_pre], (0.90, 1.06))
    q, si, sw, n = bk.on_skin(V)
    O = bk.push_out(q + n * GAP_PRE, GAP_PRE)
    return O, F, loops, si, sw


# ---------------- puntos sobre la piel ----------------
def tris(mask_v):
    return P0[F0[mask_v[F0].all(1)]]


TRUNK_TRIS = tris(TRUNK_T & (P0[:, 1] > 0.70) & (P0[:, 1] < 1.10))


def leg_tris(s):
    return tris((bk.leg_weight() > 0.5) & (np.sign(P0[:, 0]) == s) & (P0[:, 1] > 0.62) & (P0[:, 1] < 0.80))


LEG_TRIS = {s: leg_tris(s) for s in (1, -1)}


def hit(o, d, T, last=False):
    t = tf.cast(o, d, T, last)
    ok = ~np.isnan(t)
    assert ok.sum() > 0.8 * len(t), "rayo sin piel"
    t = np.interp(np.arange(len(t)), np.where(ok)[0], t[ok])
    q, _, _, n = bk.on_skin(o + d * t[:, None])
    return q, n


def trunk_at(f, y):
    """Piel del tronco a φ grados con signo (+ izquierda) y altura y."""
    f, y = np.broadcast_arrays(np.radians(np.asarray(f, float)), np.asarray(y, float))
    o = np.c_[np.zeros(len(y)), y, axis_z(y)]
    return hit(o, np.c_[np.sin(f), np.zeros(len(y)), np.cos(f)], TRUNK_TRIS, True)


def leg_at(th, y, s):
    """Piel del muslo del lado s a θ grados y altura y."""
    th, y = np.broadcast_arrays(np.radians(np.asarray(th, float)), np.asarray(y, float))
    cx, cz = leg_c(y)
    o = np.c_[s * cx, y, cz]
    return hit(o, np.c_[s * np.sin(th), np.zeros(len(y)), np.cos(th)], LEG_TRIS[s])


def tri(w, h):
    return [(-0.0004, -w / 2), (h, -w / 4), (h, w / 4), (-0.0004, w / 2)]


def strap_prof(w, t, m=10):
    a = np.linspace(0, 2 * math.pi, m, endpoint=False)
    pw = lambda v: np.sign(v) * np.abs(v) ** 0.35
    return list(zip(t / 2 * pw(np.sin(a)), w / 2 * pw(np.cos(a))))


def seam(q, n, h, prof, closed=False):
    p = q + n * h[:, None]
    return bl.closed_tube(p, n, prof) if closed else tr.sweep(p, n, prof)


# ---------------- costuras ----------------
def seams():
    out = []
    # centro: delante (por el canal) – entrepierna – detrás (hasta el canto de la pretina)
    a = np.radians(np.linspace(55, -235, 150))
    o = np.tile([0.0, 0.90, 0.02], (len(a), 1))
    q, n = hit(o, np.c_[np.zeros(len(a)), np.sin(a), np.cos(a)], TRUNK_TRIS)
    keep = np.where(q[:, 2] > 0.02, q[:, 1] < bot_y(0) - 0.001, q[:, 1] < top_y(180) - 0.001)
    q, n = q[keep], n[keep]
    p = q + n * surf_gap(q)[:, None]
    on = q[:, 1] < bot_y(phi(q))
    p[on], n[on] = SHEET[0].on(p[on])                # en el surco, sobre el puente
    out.append((seam(p, n, np.full(len(p), 0.0001), tri(0.0016, 0.0007)), "costuras"))
    # entrepierna, transversal
    x = np.linspace(-0.020, 0.020, 12)
    o = np.c_[x, np.full(12, 0.85), np.full(12, 0.010)]
    q, n = hit(o, np.tile([0.0, -1.0, 0.0], (12, 1)), TRUNK_TRIS)
    k = q[:, 1] > hem_y(q) + 0.007                  # sin pasar del bajo (los rayos de los lados caen al muslo)
    out.append((seam(q[k], n[k], surf_gap(q[k]) + 0.0001, tri(0.0016, 0.0007)), "costuras"))
    # alrededor: unión pretina-tela y pespunte bajo la pretina
    f = np.linspace(-180, 180, 151)[:-1]
    for dy, prof in ((-0.0010, tri(0.0016, 0.0007)), (-0.004, tri(0.0008, 0.0005))):
        q, n = trunk_at(f, bot_y(np.abs(f)) + dy)
        out.append((seam(q, n, cloth_gap(q) + 0.0001, prof, True), "costuras"))
    for s in (1, -1):
        # costado: de la pretina al bajo
        y = np.linspace(top_y(95) - 0.001, 0.74, 90)
        T = TRUNK_TRIS[(TRUNK_TRIS[:, :, 0] * s).min(1) > 0.005]
        o = np.c_[np.zeros(90), y, axis_z(y)]
        q, n = hit(o, np.tile([s * math.sin(math.radians(95)), 0, math.cos(math.radians(95))], (90, 1)), T, True)
        k = q[:, 1] > hem_y(q) + 0.006
        out.append((seam(q[k], n[k], surf_gap(q[k]) + 0.0001, tri(0.0016, 0.0007)), "costuras"))
    return out


# ---------------- ligas, tirantes, lengüetas ----------------
def path_2d(points, step=0.0015):
    """Camino en (u, h) repartido por igual."""
    p = np.asarray(points, float)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    u = np.linspace(0, s[-1], max(int(s[-1] / step), 4) + 1)
    return np.stack([np.interp(u, s, p[:, 0]), np.interp(u, s, p[:, 1])], 1)


def strap_mesh(P, Nk, Ak, uh, w, t):
    """Tira de ancho w y grosor t por el camino uh (u, h): P(u) piel, Nk(u) normal, Ak(u) dirección de u."""
    u, h = uh[:, 0], uh[:, 1]
    q, n, a = P(u), Nk(u), Ak(u)
    p = q + n * h[:, None]
    b = unit(np.cross(n, a))                         # a lo ancho de la tira
    up = unit(np.cross(unit(np.gradient(p, axis=0)), b))   # gira con la tira al dar la vuelta a la barra
    return tr.sweep(p, up, strap_prof(w, t, 8))


def leg_sampler(s, y, th0, th1, k=400):
    """Funciones de θ (grados) → piel, normal y tangente del muslo a la altura y."""
    th = np.linspace(th0, th1, k)
    q, n = leg_at(th, np.full(k, y), s)
    for _ in range(4):
        n = unit(v2.relax(n, 1, False))
    a = unit(np.gradient(q, axis=0))
    f = lambda A: (lambda u: np.stack([np.interp(u, th, A[:, c]) for c in range(3)], 1))
    return f(q), f(n), f(a), np.linalg.norm(q[k // 2] - np.r_[s * leg_c(y)[0], y, leg_c(y)[1]])


def liga(s):
    """Banda del muslo: abierta delante, cada extremo da la vuelta a la barra de la anilla grande."""
    P, N, A, r = leg_sampler(s, LIGA_Y, -40, 400)
    deg = lambda m: math.degrees(m / r)
    c = LIGA_GAP + LIGA_T / 2
    hb, rr = RING_B["h"], RING_B["r"] + LIGA_T / 2 + 0.0003
    ub = deg(RING_B["R"])
    flap_h = c + LIGA_T + 0.0002
    a = np.radians(np.linspace(90, 270, 12))
    start = [(ub + deg(FLAP), flap_h)] + [(ub + deg(rr) * math.cos(x), hb + rr * math.sin(x)) for x in a]
    end = [(360 - ub - deg(rr) * math.cos(x), hb + rr * math.sin(x)) for x in a[::-1]] + [(360 - ub - deg(FLAP), flap_h)]
    pts = start + [(ub + deg(0.003), c), (360 - ub - deg(0.003), c)] + end
    # repartido en metros (u en grados → metros por r)
    uh = path_2d([(math.radians(u) * r, h) for u, h in pts], 0.006)
    uh[:, 0] = np.degrees(uh[:, 0] / r)
    mesh = strap_mesh(P, N, A, uh, LIGA_W, LIGA_T)
    # pespuntes a 2 mm de los cantos, por la parte de fuera
    th = np.linspace(ub + deg(0.004), 360 - ub - deg(0.004), 90)
    st = []
    for dy in (LIGA_W / 2 - 0.002, -(LIGA_W / 2 - 0.002)):
        q, n = leg_at(th, np.full(len(th), LIGA_Y + dy), s)
        st.append(seam(q, n, np.full(len(q), LIGA_GAP + LIGA_T + 0.0001), tri(0.0008, 0.0005)))
    return mesh, st


def vertical_sampler(s, th, y0, y1, k=200):
    y = np.linspace(y0, y1, k)
    q, n = leg_at(np.full(k, th), y, s)
    for _ in range(4):
        n = unit(v2.relax(n, 1, False))
    a = unit(np.gradient(q, axis=0))
    f = lambda A: (lambda u: np.stack([np.interp(u, y, A[:, c]) for c in range(3)], 1))
    return f(q), f(n), f(a)


def tirante(s):
    """Del bajo (bajo la lengüeta) a la anilla pequeña: da la vuelta a su barra de arriba y sube por encima."""
    P, N, A = vertical_sampler(s, 90, 0.680, 0.770)
    yb = RING_S["y"] + RING_S["R"]
    hb, rr = RING_S["h"], RING_S["r"] + TIR_T / 2 + 0.0002
    c0, c1 = 0.0045 + TIR_T / 2, 0.0026 + TIR_T / 2
    a = np.radians(np.linspace(-90, -270, 12))
    pts = [(TIR_Y0, c0), (0.744, c0)] + [(y, c0 + (c1 - c0) * (0.744 - y) / (0.744 - TIR_Y1)) for y in (0.725, TIR_Y1)]
    pts += [(yb + rr * math.cos(x), hb + rr * math.sin(x)) for x in a]
    pts += [(yb + 0.006, c1 + TIR_T + 0.0002)]
    return strap_mesh(P, N, A, path_2d(pts, 0.002), TIR_W, TIR_T)


def lengueta(s):
    """Rectángulo cosido sobre la tela y el dobladillo, encima del tirante; con su pespunte."""
    y = np.linspace(LEN_Y0, LEN_Y1, 30)
    q, n = leg_at(np.full(30, 90.0), y, s)
    hem = hem_y(q)
    base = GAP_HEM + 0.0015 * smooth((hem + 0.007 - y) / 0.002)
    base = np.maximum(base, (0.0045 + TIR_T + 0.0002) * smooth((TIR_Y0 + 0.002 - y) / 0.003))
    for _ in range(4):
        base = v2.relax(base[:, None], 1, False)[:, 0]
    mesh = tr.sweep(q + n * (base + LEN_H / 2)[:, None], n, strap_prof(LEN_W, LEN_H))
    r = np.linalg.norm(q[15] - np.r_[s * leg_c(q[15, 1])[0], q[15, 1], leg_c(q[15, 1])[1]])
    dth = math.degrees((LEN_W / 2 - 0.0015) / r)
    corners = [(90 - dth, LEN_Y0 + 0.0015), (90 + dth, LEN_Y0 + 0.0015), (90 + dth, LEN_Y1 - 0.0015),
               (90 - dth, LEN_Y1 - 0.0015), (90 - dth, LEN_Y0 + 0.0015), (90 + dth, LEN_Y1 - 0.0015)]
    uh = path_2d([(math.radians(t) * r, yy) for t, yy in corners], 0.0015)
    th, yy = np.degrees(uh[:, 0] / r), uh[:, 1]
    q2, n2 = leg_at(th, yy, s)
    h2 = np.interp(yy, y, base) + LEN_H + 0.0001
    return mesh, seam(q2, n2, h2, tri(0.0008, 0.0005))


def ring(s, R):
    q, n = leg_at(np.array([float(R["theta"])]), np.array([R["y"]]), s)
    U, V, N = tt.frame(n[0])
    c = q[0] + N * R["h"]
    a = np.linspace(0, 2 * math.pi, R["n"], endpoint=False)
    path = c + np.outer(np.cos(a), U) * R["R"] + np.outer(np.sin(a), V) * R["R"]
    b = np.linspace(0, 2 * math.pi, R["m"], endpoint=False)
    prof = list(zip(R["r"] * np.cos(b), R["r"] * np.sin(b)))
    mesh = bl.closed_tube(path, np.tile(N, (len(path), 1)), prof)
    _, si, sw, _ = bk.on_skin(c[None])
    return mesh, (si[0], sw[0])


# ---------------- comprobaciones ----------------
COMBOS = {"músculo+peso": {"muscle_incr": 1, "weight_incr": 1}, "mujer+pecho": {"gender_decr": 1, "breast_volume_incr": 1},
          "flaco": {"weight_decr": 1, "muscle_decr": 1}, "hombre+peso": {"gender_incr": 1, "weight_incr": 1},
          "cadera": {"hip_width_incr": 1, "buttocks_volume_incr": 1, "thigh_incr": 1}}


def combo(active):
    """Desplazamiento de la piel con esas formas y sus correctoras (las que solo usan formas activas)."""
    d = np.zeros_like(P0)
    for name, t in sud.B["targets"].items():
        parts = name.split("*")
        if all(p in active for p in parts):
            d += t * np.prod([active[p] for p in parts])
    return d


def on_body(X, P):
    """bk.on_skin sobre la piel deformada P (punto del triángulo más cercano y su normal)."""
    old = bk.P0, bk.TRI_TREE, bk.SKIN_N
    try:
        bk.P0, bk.TRI_TREE, bk.SKIN_N = P, cKDTree(P[F0].mean(1)), sud.vertex_normals(P, F0)
        q, _, _, n = bk.on_skin(X)
    finally:
        bk.P0, bk.TRI_TREE, bk.SKIN_N = old
    return ((X - q) * n).sum(1)


def heights(label, V, I, W, H, mask):
    """Altura sobre la piel deformada, en reposo y con los cuerpos extremos (con las correctoras)."""
    out = []
    for name, act in [("reposo", {})] + list(COMBOS.items()):
        P = P0 + combo(act)
        n = bk.normal_at(sud.vertex_normals(P, F0), I[mask], W[mask])
        n0 = bk.normal_at(bk.SKIN_N, I[mask], W[mask])
        # como el mapa: reposo + lo que se mueven las anclas + el giro de la normal por la altura (rígidas: H = 0)
        X = V[mask] + ((P - P0)[I[mask]] * W[mask][..., None]).sum(1) + (n - n0) * H[mask][:, None]
        h = on_body(X, P)
        k = h.argmin()
        out.append("%s %.1f" % (name, 1000 * h[k]) + ("" if h[k] >= 0 else " en (%.3f, %.3f, %.3f)" % tuple(X[k])))
    print("MEDIDA %s, mín sobre la piel (mm): %s" % (label, "; ".join(out)))


# ---------------- montaje ----------------
def main():
    ref = Path(sys.argv[sys.argv.index("--ref") + 1]) if "--ref" in sys.argv else None
    parts = []

    def skin(mesh, zone, tight=True):
        mv = np.asarray(mesh[0], float)
        _, si, sw, _ = bk.on_skin(mv)
        parts.append((mv, mesh[1], zone, (si, sw), tight, None, None, None))

    def rigid(mesh, zone, anc):
        mv = np.asarray(mesh[0], float)
        parts.append((mv, mesh[1], zone, (np.tile(anc[0], (len(mv), 1)), np.tile(anc[1], (len(mv), 1))), False,
                      None, None, None))

    # tela
    O, F, loops, si, sw = tela()
    hems = [lp for lp in loops if O[lp, 1].mean() < 0.80]
    assert len(hems) == 2, "bajos: %d" % len(hems)
    hem_pts = O[np.concatenate(hems)]
    inner = cKDTree(hem_pts).query(O)[0] < 0.008
    v, f, src = v2.edge_sheet(O, F, inner, 0.0015)
    parts.append((v, f, "tela", (si[src], sw[src]), True, sud.vertex_normals(v, f), None, None))
    print("MEDIDA tela: %d vértices de hoja, %d con grosor; bajo de y = %.3f a %.3f" % (
        len(O), len(v), hem_pts[:, 1].min(), hem_pts[:, 1].max()))
    sheet = v2.Sheet(O, F)
    # pretina
    Op, Fp, lp_p, sip, swp = pretina()
    top_loop = max(lp_p, key=lambda lp: Op[lp, 1].mean())
    inner = cKDTree(Op[top_loop]).query(Op)[0] < 0.010
    v, f, src = v2.edge_sheet(Op, Fp, inner, 0.0020)
    parts.append((v, f, "acabados", (sip[src], swp[src]), True, sud.vertex_normals(v, f), None, None))
    sheet_p = v2.Sheet(Op, Fp)
    for a in (95, -95, 180):
        y = np.linspace(bot_y(abs(a)) + 0.001, top_y(abs(a)) - 0.001, 16)
        q, n = trunk_at(np.full(16, a), y)
        skin(seam(q, n, np.full(16, GAP_PRE + 0.0001), tri(0.0016, 0.0007)), "costuras")
    # dobladillos y su pespunte
    for lp in hems:
        p = v3.smooth_path(O[lp], 0.006, 6, 0.5)
        n, sd = tt.edge_frame(sheet, p)
        skin(tt.band(p + sd * 0.0025, n, sd, 0.007, 0.0015, 0.002, True, 8), "acabados")
        q, m = sheet.on(p + sd * 0.006)
        for _ in range(3):
            m = unit(v2.relax(m, 1, True))
        skin(bl.closed_tube(q + m * 0.0014, m, tri(0.0008, 0.0005)), "costuras")
    cloth = tf.Cloth(O, F, si, sw)
    SHEET[0] = sheet
    for mesh, zone in seams():                       # sobre la tela: con sus anclas (siguen al puente)
        mv = np.asarray(mesh[0], float)
        parts.append((mv, mesh[1], zone, cloth.anchors(mv), True, None, None, None))
    # ligas, tirantes, lengüetas, anillas
    for s in (1, -1):
        mesh, st = liga(s)
        skin(mesh, "ligas")
        for m_ in st:
            skin(m_, "costuras")
        skin(tirante(s), "ligas")
        mesh, st = lengueta(s)
        skin(mesh, "ligas")
        skin(st, "costuras")
        for R in (RING_B, RING_S):
            mesh, anc = ring(s, R)
            rigid(mesh, "metal", anc)

    for zone in ZONES:
        print("   %-9s %6d vértices" % (zone, sum(len(p[0]) for p in parts if p[2] == zone)))
    lm.write(parts, OUT, PID, "claude_short_cuero", "Short de cuero (pruebas)", NAME, [0.12, 0.12, 0.12], ZONES)
    pj = OUT / "pack.json"
    pack = json.loads(pj.read_text(encoding="utf-8"))
    pack["piezas"][0]["ranura"] = "ropa_piernas"
    pack["piezas"][0].pop("cubre", None)
    pj.write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")

    # alturas en reposo y con cuerpos extremos
    V = np.concatenate([p[0] for p in parts])
    I = np.concatenate([ct.pad8(p[3][0]) for p in parts])
    W = np.concatenate([ct.pad8(p[3][1]) for p in parts])
    H = np.concatenate([((p[0] - (P0[ct.pad8(p[3][0])] * ct.pad8(p[3][1])[..., None]).sum(1))
                         * bk.normal_at(bk.SKIN_N, ct.pad8(p[3][0]), ct.pad8(p[3][1]))).sum(1) if p[4]
                        else np.zeros(len(p[0])) for p in parts])
    zone = np.concatenate([np.full(len(p[0]), p[2] if isinstance(p[2], str) else "tela") for p in parts])
    rigid_v = np.concatenate([np.full(len(p[0]), not p[4]) for p in parts])
    first = len(parts[0][0])
    tela_mask = np.zeros(len(V), bool)
    tela_mask[:first] = True
    tela_mask[:first] &= cKDTree(hem_pts).query(V[:first])[0] > 0.006
    heights("tela", V, I, W, H, tela_mask)
    heights("pretina", V, I, W, H, (zone == "acabados") & ~tela_mask & (V[:, 1] > 0.9))
    heights("ligas", V, I, W, H, zone == "ligas")
    heights("anillas", V, I, W, H, rigid_v)
    if ref:
        ref.mkdir(parents=True, exist_ok=True)
        bk.OUT = ref
        Z = np.concatenate([np.tile(ZONES[p[2]], (len(p[0]), 1)) for p in parts])
        Fs, base = [], 0
        for p in parts:
            Fs.append(np.asarray(p[1]) + base)
            base += len(p[0])
        bk.write(V, np.concatenate(Fs), Z, I, W, H, PID, np.full(len(V), lm.MIN_MOVE), own=None)
        print("REFERENCIA", ref / (PID + ".glb"))


if __name__ == "__main__":
    main()
