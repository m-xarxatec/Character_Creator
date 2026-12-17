"""Vestido largo negro palabra de honor con mangas campana sueltas (ficha: planos/fichas/vestido_mangas.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_vestido_mangas.py
Escribe godot/packs/claude_vestido_mangas/: vestido_mangas, una sola pieza (ranura «ropa_torso», cubre
«ropa_piernas») con mapa del cuerpo; las formas del pecho, propias (la tela cuelga, como el qipao).
- Corpiño y falda: la envolvente del cuerpo rodaja a rodaja del qipao (../claude_vestido), de y = 1,24–1,285 (escote
  corazón, ceñido a 3 mm de la piel en el borde) al bajo (y = 0,09; por debajo de y = 0,16 cae recta). Cuatro
  aberturas hasta y = 0,93 dejan un panel delante, uno detrás y una tira en cada costado (punta en diagonal). Vivo en
  el escote y cinco costuras en relieve en el corpiño.
- Mangas sueltas: puño fruncido (piel del brazo hinchada, 18 frunces, de t = 0,30 a 0,68) y campana barrida por el
  eje suave del brazo, con radio impuesto (0,058 → 0,140) y 6 ondas en el bajo (t = 2,35), dos caras.
- Zonas en COLOR_0: (0,0,0) falda, r mangas, g tiras, b corpiño.
- D6b: «fisica», un anillo de cadenas desde las aberturas (y = Y_SLIT; herramientas/fisica_pack.py).
- D6d: y una cadena por manga campana, desde el codo (fisica_pack.manga).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_bolero_luna", "claude_vestido"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_bolero_luna as bl
import generar_vestido as vq

ct, ta, cs, sud, tr, bk = bl.ct, bl.ta, bl.cs, bl.sud, bl.tr, bl.bk
P0, F0 = vq.P0, vq.F0
unit, smoothstep, rays = bl.unit, bl.smoothstep, bl.rays
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_vestido_mangas"
PID = "vestido_mangas"
ZONES = {"falda": (0, 0, 0, 1), "mangas": (1, 0, 0, 1), "tiras": (0, 1, 0, 1), "corpino": (0, 0, 1, 1)}

# ---------------- medidas (metros) ----------------
ZC = vq.ZC
NA = 112
TOP = [(0, 1.240), (35, 1.285), (90, 1.240), (115, 1.225), (180, 1.225)]     # borde de arriba (φ, y)
BODICE = [(0, 0.975), (90, 1.000), (180, 0.985)]                             # bajo del corpiño (φ, y)
Y_HEM, Y_STRAIGHT, Y_SLIT, Y_CLOSE = 0.090, 0.160, 0.930, 0.800
PANEL_X = 0.085
STRIP_W = (0.055, 0.065)                        # ancho de la tira abajo y en y = 0,80
STRIP_TIP = (0.165, 0.120)                      # punta de la tira: canto de delante y de detrás
EDGE_GAP, EDGE_BLEND = 0.003, 0.015
RING_SEGMENTS = 8                               # D6b: huesos por cadena del anillo
THICK = 0.002
PIPE_R = 0.0025
SEAMS = [((0.075, 1.15, 0.068), (1.05, 0.060), 0.058, True), ((0.070, 1.05, 0.060), None, 0.058, False)]
CUFF_T = (0.30, 0.68)
CUFF_GAP, RUFFLE, RUFFLE_N, RUFFLE_UP = 0.010, 0.003, 18, 0.004
BELL = [(0.64, 0.052), (0.68, 0.058), (1.00, 0.075), (1.50, 0.100), (2.00, 0.125), (2.35, 0.140)]
BELL_WAVES, BELL_WAVE = 6, 0.06
BELL_CLEAR, BELL_SKIN = 0.020, 0.030
NOHEAD = vq.BODY_MASK


# ---------------- envolvente hasta el tobillo ----------------
vq.TAB_Y = np.arange(Y_HEM - 0.015, 1.43, 0.005)
vq.R_TAB, _ = vq.envelope(vq.DENSE)
_t, _r = vq.envelope(np.einsum("bk,tkc->tbc", vq._bary, (P0 + vq.TARGETS["gender_decr"] +
                                                       vq.TARGETS["breast_volume_incr"])[vq._tri]).reshape(-1, 3))
vq.HANG = _t - _r
vq.HOLD = np.zeros_like(vq.HANG)
vq.HOLD[-1] = vq.TAB_Y[-1]
for _j in range(len(vq.TAB_Y) - 2, -1, -1):
    vq.HOLD[_j] = np.where(vq.HANG[_j] > 0.001, vq.HOLD[_j + 1], vq.TAB_Y[_j])


def env(a, y, gap=True):
    return vq.radius(a, np.maximum(y, Y_STRAIGHT), gap=gap)


def phi_deg(a):
    return np.degrees(np.abs((a + math.pi) % (2 * math.pi) - math.pi))


def top_y(a):
    y = np.interp(phi_deg(a), *zip(*TOP))
    for _ in range(6):                                       # sin esquinas (la V del centro, redondeada)
        y = 0.5 * y + 0.25 * (np.roll(y, 1) + np.roll(y, -1))
    return y


# ---------------- 4.1 corpiño y falda ----------------
def levels():
    low = np.arange(Y_HEM, 0.50, 0.020)
    return np.r_[low, np.linspace(0.50, 1.240, 63)]


def grid():
    a = -math.pi + 2 * math.pi * np.arange(NA) / NA
    yt = top_y(a)
    L = levels()
    Y = Y_HEM + (L[:, None] - Y_HEM) * (yt - Y_HEM)[None] / (L[-1] - Y_HEM)
    A = np.tile(a, (len(L), 1))
    R = env(A, Y)
    b = np.clip(1 - (yt[None] - Y) / EDGE_BLEND, 0, 1)
    R = R * (1 - b) + (env(A, Y, gap=False) + EDGE_GAP + THICK) * b
    P = np.stack([R * np.sin(A), Y, ZC + R * np.cos(A)], -1)
    return A, Y, P


def arcs(P):
    """Arco (sobre la fila) desde el centro delante: S (con signo), y por fila S90 y S180."""
    i0 = NA // 2                                             # a = 0
    seg = np.linalg.norm(np.roll(P, -1, 1) - P, axis=2)      # de i a i+1
    S = np.zeros(P.shape[:2])
    for i in range(i0 + 1, NA):
        S[:, i] = S[:, i - 1] + seg[:, i - 1]
    for i in range(i0 - 1, -1, -1):
        S[:, i] = S[:, i + 1] - seg[:, i]
    S180 = 0.5 * (S[:, -1] + seg[:, -1] - S[:, 0])          # mitad del contorno
    S90 = 0.5 * (S[:, i0 + NA // 4] - S[:, i0 - NA // 4])
    return S, S90, S180


def slit_field(P, S, S90, S180, Y):
    x = np.abs(P[..., 0])
    aS = np.abs(S)
    Up0 = np.array([np.interp(PANEL_X, x[j, NA // 2:NA // 2 + NA // 4], aS[j, NA // 2:NA // 2 + NA // 4])
                    for j in range(len(P))])
    back = np.abs(S180[:, None] - aS)
    Ub0 = np.array([np.interp(PANEL_X, x[j, :NA // 4], back[j, :NA // 4]) for j in range(len(P))])
    yr = Y[:, NA // 2]
    ws = STRIP_W[0] + (STRIP_W[1] - STRIP_W[0]) * np.clip((yr - Y_HEM) / (Y_CLOSE - Y_HEM), 0, 1)
    c = np.sqrt(np.clip(1 - ((yr - Y_CLOSE) / (Y_SLIT - Y_CLOSE)) ** 2, 0, 1))
    c = np.where(yr < Y_CLOSE, 1.0, c)
    Up = (S90 - ws / 2) - ((S90 - ws / 2) - Up0) * c
    Ub = (S180 - S90 - ws / 2) - ((S180 - S90 - ws / 2) - Ub0) * c
    keep = np.max([Up[:, None] - aS, Ub[:, None] - back, ws[:, None] / 2 - np.abs(aS - S90[:, None])], 0)
    f = -keep
    f = np.where(Y < Y_SLIT, f, -1.0)
    frac = np.clip((aS - (S90 - ws / 2)[:, None]) / ws[:, None], 0, 1)
    tip = STRIP_TIP[0] + (STRIP_TIP[1] - STRIP_TIP[0]) * frac
    in_strip = np.abs(aS - S90[:, None]) < ws[:, None] / 2 + 0.02
    f = np.where(in_strip & (Y < tip + 0.02), np.maximum(f, tip - Y), f)
    return f, ws


def dress_sheet():
    A, Y, P = grid()
    S, S90, S180 = arcs(P)
    f, ws = slit_field(P, S, S90, S180, Y)
    n_r = len(P)
    V = np.c_[P.reshape(-1, 3), S.ravel(), np.repeat(S90, NA), np.repeat(ws, NA)]
    Fg = cs.faces(n_r, NA, False, True)
    V, F = tr.clip(V, Fg, f.ravel())
    pos = vq.keep_out(V[:, :3], EDGE_GAP + THICK)
    fn = np.cross(pos[F[:, 1]] - pos[F[:, 0]], pos[F[:, 2]] - pos[F[:, 0]])
    c = pos[F].mean(1)
    if (fn * (c - np.c_[np.zeros(len(c)), c[:, 1], np.full(len(c), ZC)])).sum() < 0:
        F = F[:, ::-1]
    V[:, :3] = pos
    return V, F


def split(V, F, g):
    """Corta por g = 0: (V, F) de g > 0 y de g ≤ 0 (bordes nítidos)."""
    a = tr.clip(V, F, -g)
    b = tr.clip(V, F, g)
    return a, b


def phi_of(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - ZC))


def zones_split(V, F):
    yb = np.interp(phi_of(V[:, :3]), *zip(*BODICE))
    (bod, low) = split(V, F, V[:, 1] - yb)
    Vl, Fl = low
    aS, S90, ws = np.abs(Vl[:, 3]), Vl[:, 4], Vl[:, 5]
    g = np.minimum(Y_SLIT - Vl[:, 1], ws / 2 + 0.015 - np.abs(aS - S90))
    strips, skirt = split(Vl, Fl, g)
    return {"corpino": bod, "falda": skirt, "tiras": strips}


# ---------------- 4.2 vivo y 4.3 costuras ----------------
def turn(O, F):
    """Vuelta interior: la tela de los 2 cm de debajo del escote, por dentro (el vivo tapa el canto)."""
    lp = top_loop(O, F)
    d = cKDTree(O[lp]).query(O)[0]
    near = d < 0.020
    fm = near[F].all(1)
    keep = np.unique(F[fm])
    remap = -np.ones(len(O), int); remap[keep] = np.arange(len(keep))
    nrm = tr.vertex_normals(O, F)
    return (O[keep] - nrm[keep] * THICK, remap[F[fm]][:, ::-1], "corpino", "vestido")


def top_loop(V, F):
    loops = sud.boundary_loops(F)
    return max(loops, key=lambda lp: V[lp, 1].mean())


def piping(O, F):
    lp = top_loop(O, F)
    nrm = tr.vertex_normals(O, F)
    p, n = O[lp].copy(), nrm[lp].copy()
    for _ in range(4):
        p = 0.5 * p + 0.25 * (np.roll(p, 1, 0) + np.roll(p, -1, 0))
        n = unit(0.5 * n + 0.25 * (np.roll(n, 1, 0) + np.roll(n, -1, 0)))
    circ = [(PIPE_R * math.cos(x), PIPE_R * math.sin(x)) for x in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
    return bl.closed_tube(p + n * 0.0015, n, circ), p


def seams(O, F, top_pts):
    T = O[F]
    out = []
    for (x_top, y_mid, x_mid), low, x_bot, front in SEAMS:
        for s in (1, -1):
            xt = s * x_top
            yt = top_pts[np.argmin(np.abs(top_pts[:, 0] - xt) + 10 * (top_pts[:, 2] < ZC if front else top_pts[:, 2] > ZC))][1]
            ybot = np.interp(0 if front else 180, *zip(*BODICE))
            ys = np.linspace(yt - 0.006, ybot + 0.002, 40)
            pts_y = [(yt, x_top), (y_mid, x_mid)] + ([low] if low else []) + [(ybot, x_bot)]
            yy, xx = zip(*sorted(pts_y))
            xs = s * np.interp(ys, yy, xx)
            zdir = -1.0 if front else 1.0
            o = np.c_[xs, ys, np.full(40, -zdir * 0.5)]
            d = np.tile([0, 0, zdir], (40, 1))
            hit = rays(T, o, d)
            ok = np.isfinite(hit)
            p = o[ok] + d[ok] * hit[ok, None]
            n = np.tile([0, 0, -zdir], (ok.sum(), 1)).astype(float)
            k = cKDTree(O).query(p, k=6)[1]
            n = unit(tr.vertex_normals(O, F)[k].mean(1))
            out.append(tr.sweep(p, n, tr.rect(-0.0002, 0.0008, 0.0015)))
    # central de detrás
    yt = top_pts[np.argmin(np.abs(top_pts[:, 0]) + 10 * (top_pts[:, 2] > ZC))][1]
    ys = np.linspace(yt - 0.006, np.interp(180, *zip(*BODICE)) + 0.002, 40)
    o = np.c_[np.zeros(40), ys, np.full(40, -0.5)]
    d = np.tile([0, 0, 1.0], (40, 1))
    hit = rays(T, o, d)
    ok = np.isfinite(hit)
    p = o[ok] + d[ok] * hit[ok, None]
    k = cKDTree(O).query(p, k=6)[1]
    n = unit(tr.vertex_normals(O, F)[k].mean(1))
    out.append(tr.sweep(p, n, tr.rect(-0.0002, 0.0008, 0.0015)))
    return out


# ---------------- 4.4 mangas ----------------
class LongAxis(ta.ArmAxis):
    """El eje suave del brazo del top blanco, más largo (la campana pasa de la muñeca)."""
    def __init__(self, side, n=520):
        a, s = sud.ARM[side], sud.SIDES[side]
        t = np.linspace(-0.3, 2.9, n)
        p = np.where((t <= 1)[:, None], a["upper"] + np.outer(t, a["lower"] - a["upper"]),
                     a["lower"] + np.outer(t - 1, a["hand"] - a["lower"]))
        for _ in range(90):
            p[1:-1] = 0.5 * p[1:-1] + 0.25 * (p[:-2] + p[2:])
        self.t, self.p = t, p
        self.d = ct.unit(np.gradient(p, axis=0))
        up = ct.unit(np.cross(self.d, [0, 0, s * 1.0]))
        self.e1 = up * np.sign(up[:, 1:2])
        self.e2 = np.cross(self.d, self.e1) * s
        self.kd = cKDTree(p)


AX = {}


def lax(side):
    if side not in AX:
        AX[side] = LongAxis(side)
    return AX[side]


def lax_at(side, t):
    ax = lax(side)
    t = np.atleast_1d(t)
    f = lambda M: np.stack([np.interp(t, ax.t, M[:, k]) for k in range(3)], -1)
    return f(ax.p), unit(f(ax.d)), unit(f(ax.e1)), unit(f(ax.e2))


def arm_tris(side, w=0.3):
    m = (sud.arm_w > w) & (np.sign(P0[:, 0]) == sud.SIDES[side])
    return P0[F0[m[F0].all(1)]]


def skin_radius(side, t, a, T):
    """Distancia desde el eje a la piel del brazo (la de más fuera) en cada (t, a)."""
    t, a = np.broadcast_arrays(t, a)
    c, _, e1, e2 = lax_at(side, t.ravel())
    d = np.cos(a.ravel())[:, None] * e1 + np.sin(a.ravel())[:, None] * e2
    r = rays(T, c, d, first=False).reshape(t.shape)
    return r, c.reshape(t.shape + (3,)), d.reshape(t.shape + (3,))


def fill_nan(R):
    for _ in range(50):
        bad = ~np.isfinite(R)
        if not bad.any():
            break
        nb = np.stack([np.roll(R, 1, 1), np.roll(R, -1, 1), np.r_[R[:1], R[:-1]], np.r_[R[1:], R[-1:]]])
        R = np.where(bad, np.nanmax(nb, 0), R)
    return R


def cuff(side):
    """Puño fruncido: tubo de 72 × 14 alrededor del brazo, 10 mm sobre la piel, con 18 frunces, borde de arriba
    ondulado y dos caras con canto redondo."""
    NAC, NRC = 72, 11
    a = np.linspace(-math.pi, math.pi, NAC, endpoint=False)
    wave = 0.5 + 0.5 * np.cos(RUFFLE_N * a)
    t_top = CUFF_T[0] - RUFFLE_UP / bl.L_ARM * wave
    u = np.linspace(0, 1, NRC)[:, None]
    t = t_top[None] + (CUFF_T[1] - t_top[None]) * u
    A = np.tile(a, (NRC, 1))
    r, c, d = skin_radius(side, t, A, arm_tris(side))
    r = fill_nan(r)
    for _ in range(2):
        r = 0.5 * r + 0.25 * (np.roll(r, 1, 1) + np.roll(r, -1, 1))
    R = r + CUFF_GAP + RUFFLE * wave[None]
    outer = c + d * R[..., None]
    inner = c + d * (R - THICK)[..., None]
    ax = lax_at(side, t.ravel())[1].reshape(t.shape + (3,))
    th = np.linspace(0, math.pi, 5)[1:-1]
    mid = lambda k: c[k] + d[k] * (R[k] - THICK / 2)[:, None]
    low = [mid(-1) + ax[-1] * (THICK / 2) * math.sin(x) + d[-1] * (THICK / 2) * math.cos(x) for x in th]
    high = [mid(0) - ax[0] * (THICK / 2) * math.sin(x) - d[0] * (THICK / 2) * math.cos(x) for x in th]
    G = np.concatenate([outer, np.array(low), inner[::-1], np.array(high)], 0)      # filas (perfil) × columnas
    v = np.transpose(G, (1, 0, 2)).reshape(-1, 3)
    f = cs.faces(NAC, G.shape[0], True, True)
    v, f = cs.orient_closed(v, f)
    s = sud.SIDES[side]
    si, sw = sud.nearest_skin(v, 8, (sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == s) & ~sud.hand_like)
    return (v, f), si, sw


def bell(side, dress_pts):
    NAB = 56
    ts = np.r_[np.linspace(BELL[0][0], 2.25, 20), np.linspace(2.28, BELL[-1][0], 4)]
    a = np.linspace(-math.pi, math.pi, NAB, endpoint=False)
    c, d, e1, e2 = lax_at(side, ts)
    R = np.interp(ts, *zip(*BELL))[:, None] * (1 + BELL_WAVE * smoothstep((ts[:, None] - 1.6) / 0.75)
                                                * np.cos(BELL_WAVES * a)[None])
    dirs = np.cos(a)[None, :, None] * e1[:, None] + np.sin(a)[None, :, None] * e2[:, None]
    rs, _, _ = skin_radius(side, np.repeat(ts[:, None], NAB, 1), np.tile(a, (len(ts), 1)), arm_tris(side))
    rs = fill_nan(rs)
    R = np.maximum(R, rs + BELL_SKIN)                         # a ≥ 3 cm de la piel del brazo y de la mano
    for _ in range(3):
        R = 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1))
    R = np.maximum(R, rs + BELL_SKIN)
    kd = cKDTree(dress_pts)
    for _ in range(40):                                       # lado del costado: a ≥ BELL_CLEAR del vestido
        P = c[:, None] + dirs * R[..., None]
        dist = kd.query(P.reshape(-1, 3))[0].reshape(R.shape)
        bad = dist < BELL_CLEAR + THICK
        if not bad.any():
            break
        R = np.where(bad, R - 0.002, R)
    outer = c[:, None] + dirs * R[..., None]
    inner = c[:, None] + dirs * (R - THICK)[..., None]
    th = np.linspace(0, math.pi, 6)[1:-1]
    hem_c = c[-1][None] + dirs[-1] * (R[-1] - THICK / 2)[:, None]
    hem = [hem_c + d[-1] * (THICK / 2) * math.sin(x) + dirs[-1] * (THICK / 2) * math.cos(x) for x in th]
    G = np.concatenate([outer, np.array(hem), inner[::-1]], 0)            # filas × columnas
    nr = G.shape[0]
    f = cs.faces(nr, NAB, False, True)
    v = G.reshape(-1, 3)
    a0, b0, c0 = v[f[10]]
    if np.cross(b0 - a0, c0 - a0) @ (a0 - c[0]) < 0:
        f = f[:, ::-1]
    row_t = np.r_[ts, np.full(len(th), ts[-1]), ts[::-1]]
    return (v, f), np.repeat(row_t, NAB), R


def bell_weights(t, side):
    D = np.zeros((len(t), len(vq.JN)))
    up, lo, ha = (vq.JN.index(side + b) for b in ("UpperArm", "LowerArm", "Hand"))
    k1 = smoothstep((t - 0.85) / 0.30)
    k2 = 0.3 * np.clip((t - 1.9) / 0.45, 0, 1)
    D[:, up] = 1 - k1
    D[:, lo] = k1 * (1 - k2)
    D[:, ha] = k1 * k2
    return D


# ---------------- montaje ----------------
def main():
    OUT.mkdir(parents=True, exist_ok=True)
    V, F = dress_sheet()
    pieces = zones_split(V, F)
    parts = []                                              # (v, f, zona, tipo): tipo "vestido" o (lado, t)
    O_all = []
    for z, (Vz, Fz) in pieces.items():
        O = Vz[:, :3]
        O_all.append(O)
        if z == "corpino":                                  # una cara y la vuelta de dentro bajo el escote
            parts.append((O, Fz, z, "vestido"))
            parts.append(turn(O, Fz))
            continue
        v, f, _ = tr.thick_sheet(O, Fz, THICK)
        parts.append((v, f, z, "vestido"))
    Vb, Fb = pieces["corpino"][0][:, :3], pieces["corpino"][1]
    (pv, pf), top_pts = piping(Vb, Fb)
    parts.append((pv, pf, "corpino", "vestido"))
    for sv, sf in seams(Vb, Fb, top_pts):
        parts.append((sv, sf, "corpino", "vestido"))
    dress_pts = np.vstack(O_all)
    sleeves = []
    for side in sud.SIDES:
        (cv, cf), csi, csw = cuff(side)
        sleeves.append((cv, cf, "cuff", side, csi, csw))
        (bv, bf), bt_, R = bell(side, dress_pts)
        sleeves.append((bv, bf, "bell", side, bt_, R))
    # pesos y anclas
    Vs, Fs, C, J, W, SI, SW, TG, base = [], [], [], [], [], [], [], [], 0
    dress_v = [p for p in parts]
    allv = np.vstack([p[0] for p in parts])
    joints, weights, targets, idx, w = vq.weights_and_shapes(allv, hang=True)
    own = {k: d for k, d in targets.items() if k in vq.BUST}
    nd = len(allv)
    for v, f, z, _ in parts:
        Fs.append(np.asarray(f) + base); C.append(np.tile(ZONES[z], (len(v), 1))); base += len(v)
    Vs.append(allv); J.append(joints); W.append(weights); SI.append(idx); SW.append(w)
    for v, f, kind, side, a1, a2 in sleeves:
        s = sud.SIDES[side]
        arm = (sud.arm_w > 0.5) & (np.sign(P0[:, 0]) == s)
        if kind == "cuff":
            si, sw = a1, a2
            Jc, Wc = sud.blend_weights(a1, a2)
        else:
            tq = np.minimum(a1, 1.95)
            c = lax_at(side, tq)[0]
            si, sw = sud.nearest_skin(c, 8, arm & ~sud.hand_like)
            Jc, Wc = bl.top4(bell_weights(a1, side))
        Vs.append(v); Fs.append(np.asarray(f) + base); C.append(np.tile(ZONES["mangas"], (len(v), 1)))
        J.append(Jc); W.append(Wc); SI.append(si); SW.append(sw); base += len(v)
    V, Fa, Ca = np.vstack(Vs), np.concatenate(Fs), np.vstack(C)
    J, W, SI, SW = np.vstack(J), np.vstack(W), np.vstack(SI), np.vstack(SW)
    tg = {k: np.vstack([d, np.zeros((len(V) - nd, 3), np.float32)]) for k, d in own.items()}
    if not np.isfinite(V).all():
        print("AVISO hay NaN")
    sha = vq.write_glb(OUT / (PID + ".glb"), V, vq.vertex_normals(V, Fa), Fa, J, W, tg, PID, Ca)
    sys.path.insert(0, str(HERE.resolve().parents[0] / "herramientas"))
    import mapa
    mapa_info = (PID + ".mapa", mapa.write_map(OUT / (PID + ".mapa"), V, SI, SW, None, None, 0.001, 0.0))
    # medidas
    q, _, _, n = bk.on_skin(allv)
    hgt = ((allv - q) * n).sum(1)
    print("MEDIDA vestido a la piel: mín %.1f mm; bajo y = %.3f" % (hgt.min() * 1000, allv[:, 1].min()))
    for v, f, kind, side, a1, a2 in sleeves:
        dsk = cKDTree(P0[sud.arm_w > 0.3]).query(v)[0].min()
        ddr = cKDTree(dress_pts).query(v)[0].min()
        print("MEDIDA %s %s: a la piel del brazo mín %.1f mm; al vestido mín %.1f mm" % (
            kind, side, dsk * 1000, ddr * 1000))
    print("MEDIDA %s: %d vértices, %d triángulos, %d formas propias, %.2f MB + mapa %.2f MB" % (
        PID, len(V), len(Fa), len(tg), (OUT / (PID + ".glb")).stat().st_size / 1e6,
        (OUT / (PID + ".mapa")).stat().st_size / 1e6))
    cards = [tr.card(PID, "Vestido negro con mangas campana", sha, [0.08, 0.08, 0.08], "ropa", "ropa_torso",
                     ["ropa_piernas"], mapa=mapa_info)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_vestido_mangas",
            "nombre": "Vestido con mangas campana (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0",
            "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    import fisica_pack                                                       # D6b
    cards[0]["fisica"] = [fisica_pack.anillo(allv, Y_SLIT, RING_SEGMENTS)]  # sin las mangas
    cards[0]["fisica"] += [fisica_pack.manga(np.vstack([s[0] for s in sleeves if s[3] == side and s[2] == "bell"]),
                                             side, sud.joint_pos) for side in sud.SIDES]  # D6d
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
