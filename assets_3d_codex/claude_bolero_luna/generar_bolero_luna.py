"""Bolero negro de cuello alto con mangas abullonadas y dije de luna (ficha: planos/fichas/hombreras.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_bolero_luna.py
Escribe godot/packs/claude_bolero_luna/: bolero_luna, una sola pieza (ranura «ropa_exterior») con mapa del cuerpo.
- Cuerpo y mangas: la piel recortada (escote, abertura en V delante, bajo y mangas en t = 0,70), separada 8 mm,
  alisada, con la espalda tensa y grosor de 2 mm. Las mangas se hinchan desde el eje del brazo (mucho por fuera, poco
  hacia el costado, siempre a ≥ 1,5 cm del tronco), con 7 pliegues en la copa y 14 sobre el puño.
- Puños: banda lisa con cantos redondos (rígida con UpperArm). Costura en relieve en el centro de la espalda.
- Cuello alto: banda por rayos desde el eje del cuello, baja donde la cabeza queda a menos de 8 mm; cordón arriba.
- Correa del cuello con extremo redondo, hebilla con rodillos, dos broches, anilla, asa y luna (rígidos como bloque).
- Zonas en COLOR_0: (0,0,0) tela, r herrajes, g correa, b puños.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_bodysuits", "claude_casco"):
    sys.path.insert(0, str(HERE.parent / d))
import cortes as ct
import generar_top_arnes as ta
import generar_casco as cs

sud, tr, bk, P0, F0 = ct.sud, ct.tr, ct.bk, ct.P0, ct.F0
unit = ct.unit
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_bolero_luna"
PID = "bolero_luna"
ZONES = {"tela": (0, 0, 0), "herrajes": (1, 0, 0), "correa": (0, 1, 0), "punos": (0, 0, 1)}

# ---------------- medidas (metros) ----------------
ZC = 0.035                                      # eje del tronco (x = 0, z = ZC) para φ (0 delante, 180 detrás)
GAP, THICK = 0.008, 0.002
NECK = (1.425, 0.35, 0.062, 0.058, 0.020)       # escote: plano y − 0,35·z y elipse alrededor del cuello
OPEN_HW = [(1.130, 0.110), (1.250, 0.080), (1.330, 0.045), (1.400, 0.012), (1.600, 0.012)]   # abertura (y, |x|)
HEM_BACK, HEM_FRONT = 1.150, 1.130
SLEEVE_T = 0.70
HOLD = [(0.0, 0.015), (0.12, 0.030), (0.30, 0.044), (0.45, 0.047), (0.56, 0.034), (0.62, 0.012), (0.70, 0.006)]
SIDE_FAC = [(0.0, 1.0), (math.pi / 2, 0.85), (math.pi, 0.35)]
TORSO_MIN = 0.015                               # la manga, a esto de la piel del tronco
CUFF = (0.62, 0.78, 0.004, 0.008)               # puño: de t a t, grosor, hueco a la piel
COLLAR_T, COLLAR_CORD = 0.0025, 0.00125
COLLAR_GAP = (0.006, 0.010)                     # hueco a la piel del cuello: en la base y arriba
HEAD_MIN = 0.008
STRAP = (-0.018, 0.045, 0.018, 0.010, 0.0015)   # correa: arco de/a (desde el centro), alto del centro, media altura, grosor
BUCKLE_S = -0.012
SNAPS = (0.018, 0.060)
MOON = (0.015, 0.0125, 0.007, 0.002, 0.0035, 0.0012)   # luna: R, r, desplazamiento del corte (x, y), grosor, canto
MOON_LIFT = 0.0115                              # cara de atrás de la luna sobre la piel (pasa por encima de la tela)

JN = sud.JN
ARMW = sud.arm_w
NOHEAD = (sud.main_bone != "Head") & ~sud.hand_like
NECK_MASK = NOHEAD & (ARMW < 0.3) & (P0[:, 1] > 1.33)
TORSO_MASK = NOHEAD & (ARMW < 0.3)
HEAD_KD = cKDTree(P0[sud.main_bone == "Head"])
SKIN_KD = cKDTree(P0)
L_ARM = float(np.linalg.norm(sud.ARM["Left"]["lower"] - sud.ARM["Left"]["upper"]))


def smoothstep(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def phi_of(p):
    return np.degrees(np.arctan2(np.abs(p[..., 0]), p[..., 2] - ZC))


# ---------------- brazo ----------------
def arm_info(p):
    """Para cada punto (sobre o cerca de la piel): peso del brazo, lado (±1), t y ángulo alrededor del brazo."""
    k = SKIN_KD.query(p)[1]
    w = ARMW[k]
    side = np.where(p[:, 0] >= 0, 1, -1)
    t, ang = np.zeros(len(p)), np.zeros(len(p))
    for name, s in sud.SIDES.items():
        m = side == s
        if m.any():
            tt, _, aa = ta.axis(name).frame(p[m])
            t[m], ang[m] = tt, aa
    return w, side, t, ang


def axis_at(side, t):
    """Eje del brazo interpolado (sin escalones): punto, e1, e2."""
    ax = ta.axis(side)
    t = np.atleast_1d(t)
    f = lambda A: np.stack([np.interp(t, ax.t, A[:, k]) for k in range(3)], -1)
    return f(ax.p), unit(f(ax.e1)), unit(f(ax.e2))


def rays(T, o, d, first=True):
    """Distancia por el rayo o + d·s al primer (o último) triángulo de T; nan si no toca."""
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    out = np.full(len(o), np.nan)
    for k in range(len(o)):
        pv = np.cross(d[k], e2)
        det = (e1 * pv).sum(1)
        inv = 1 / np.where(np.abs(det) > 1e-12, det, np.inf)
        r = o[k] - T[:, 0]
        u = (r * pv).sum(1) * inv
        q = np.cross(r, e1)
        v = (q @ d[k]) * inv
        s = (q * e2).sum(1) * inv
        ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (s > 0)
        if ok.any():
            out[k] = s[ok].min() if first else s[ok].max()
    return out


# ---------------- 4.1 cuerpo ----------------
def cuts():
    arm = lambda V: np.maximum(V[:, 4], V[:, 5]) > 0.5

    def opening(V):
        hw = np.interp(V[:, 1], *zip(*OPEN_HW))
        front = (V[:, 2] > 0.0) & (phi_of(V[:, :3]) < 90) & ~arm(V)
        return np.where(front, hw - np.abs(V[:, 0]), -1.0)

    def hem(V):
        phi = phi_of(V[:, :3])
        y_b = HEM_FRONT + (HEM_BACK - HEM_FRONT) * smoothstep((phi - 50) / 40)
        return np.where(arm(V), -1.0, y_b - V[:, 1])

    return [ct.neck_round(*NECK), ct.sleeve("Left", SLEEVE_T), ct.sleeve("Right", SLEEVE_T), opening, hem]


def refine_field(V):
    """< 0 (casi) donde hacen falta más vértices: el abullonado bajo y la copa de la manga (pliegues)."""
    w, _, t, ang = arm_info(V[:, :3])
    low = np.abs(t - 0.55) - 0.17
    cap = np.maximum(t - 0.16, np.abs(ang) - math.radians(85))
    f = np.maximum(np.minimum(low, cap), 0) * L_ARM + 1e-6
    return np.where(w > 0.3, f, 1.0)


def body_sheet():
    V, F, _ = ct.cut_skin(cuts(), (1.08, 1.55))
    for _ in range(2):
        V, F = ct.refine_near(V, F, refine_field, 0.002)
    loops = sud.boundary_loops(F)
    q, si, sw, n = bk.on_skin(V)
    H = GAP + THICK
    O = bk.push_out(q + n * H, H)
    edge = np.zeros(len(O), bool)
    edge[np.concatenate(loops)] = True
    O = bk.push_out(sud.taubin(O, F, edge, 12), H)
    # espalda tensa: sin meterse en el surco de la columna
    back = (phi_of(O) > 140) & (O[:, 1] > 1.20) & (O[:, 1] < 1.40)
    adj, deg = sud.laplacian(F, len(O))
    for _ in range(25):
        O[back] = ((adj @ O) / deg[:, None])[back]
        O = bk.push_out(O, H, 2)
    q, si, sw, n = bk.on_skin(O)
    return O, F, loops, q, si, sw


# ---------------- 4.2 mangas ----------------
def shape_sleeves(O, F, loops, q):
    w, side, t, ang = arm_info(q)
    u = smoothstep((w - 0.05) / 0.6)
    fac = np.interp(np.abs(ang), *zip(*SIDE_FAC))
    hold = np.interp(t, *zip(*HOLD)) * fac
    dT = ta.TORSO_KD.query(q)[0]
    hold = np.minimum(hold, np.maximum(dT - TORSO_MIN, GAP + THICK))
    radial = unit(O - axis_point(side, t))
    cur = np.linalg.norm(O - q, axis=1)
    D = radial * ((hold + THICK - cur) * u)[:, None]
    D[u <= 0] = 0
    adj, deg = sud.laplacian(F, len(O))
    free = u > 0
    free[np.concatenate(loops)] = False
    def smooth(X):
        X = X.copy()
        for _ in range(30):
            X[free] = ((adj @ X) / deg[:, None])[free]
        return X
    X = D.copy()
    for _ in range(4):                                             # el alisado no se come el volumen de la tabla
        X = X + 0.8 * (D - smooth(X))
    D = smooth(X)
    O = O + D
    # fruncido de la copa (7 pliegues) y de abajo (14, más fuertes hacia el puño)
    a_cap = np.radians(70)
    cap = 0.004 * np.cos(7 * 2 * math.pi * (ang + a_cap) / (2 * a_cap) - math.pi) * \
        smoothstep((a_cap - np.abs(ang)) / np.radians(15)) * (1 - smoothstep((t - 0.06) / 0.06))
    grow = smoothstep((t - 0.50) / 0.10) * (1 - smoothstep((t - 0.63) / 0.04))
    amp = (0.002 + 0.003 * smoothstep((t - 0.52) / 0.10)) * np.interp(np.abs(ang), [0, 2.0, math.pi], [1, 1, 0.4])
    low = amp * grow * np.cos(14 * ang)
    O = O + radial * ((cap + low) * u * (w > 0.3))[:, None]
    O = bk.push_out(O, GAP + THICK, 2)
    arm = (u > 0.5)
    d_torso = ta.TORSO_KD.query(O[arm])[0]
    print("MEDIDA manga: a la piel del tronco mín %.1f mm; radio máx desde el eje %.3f" % (
        d_torso.min() * 1000, np.linalg.norm(O - axis_point(side, t), axis=1)[arm & (t > 0.2) & (t < 0.6)].max()))
    return O, t, side, u


def axis_point(side, t):
    out = np.zeros((len(t), 3))
    for name, s in sud.SIDES.items():
        m = side == s
        if m.any():
            out[m] = axis_at(name, t[m])[0]
    return out


# ---------------- 4.3 puños ----------------
def cuff(side, O, F, arm_u, arm_side):
    s = sud.SIDES[side]
    am = (ARMW > 0.5) & (np.sign(P0[:, 0]) == s) & ~sud.hand_like
    Tskin = P0[F0[am[F0].all(1)]]
    cm = (arm_u > 0.5) & (arm_side == s)
    Tcl = O[F[cm[F].all(1)]]
    NA = 56
    a = np.linspace(-math.pi, math.pi, NA, endpoint=False)
    ts = np.linspace(CUFF[0] - 0.005, CUFF[1] + 0.005, 24)
    R = np.zeros((len(ts), NA))
    for i, t in enumerate(ts):
        c, e1, e2 = axis_at(side, t)
        d = np.cos(a)[:, None] * e1 + np.sin(a)[:, None] * e2
        o = np.repeat(c, NA, 0)
        rs = rays(Tskin, o, d, first=False)
        rc = rays(Tcl, o, d, first=False) if t < SLEEVE_T + 0.01 else np.full(NA, np.nan)
        R[i] = np.fmax(rs + CUFF[3], rc + 0.002)
    for _ in range(3):
        R = np.maximum(R, 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1)))
    R = np.max([R, np.r_[R[:1], R[:-1]], np.r_[R[1:], R[-1:]]], 0)              # sin escalón a lo largo
    W, TH = (CUFF[1] - CUFF[0]) * L_ARM, CUFF[2]
    rc = TH / 2
    prof = [(x, 0.0) for x in np.linspace(rc, W - rc, 9)]
    prof += [(W - rc + rc * math.sin(th), rc - rc * math.cos(th)) for th in np.linspace(0, math.pi, 7)[1:-1]]
    prof += [(x, TH) for x in np.linspace(W - rc, rc, 9)]
    prof += [(rc - rc * math.sin(th), rc + rc * math.cos(th)) for th in np.linspace(0, math.pi, 7)[1:-1]]
    prof = np.array(prof)
    tp = CUFF[0] + prof[:, 0] / L_ARM
    c, e1, e2 = axis_at(side, tp)
    Rp = np.stack([np.interp(tp, ts, R[:, j]) for j in range(NA)], 0)         # (NA, P)
    d = np.cos(a)[:, None, None] * e1[None] + np.sin(a)[:, None, None] * e2[None]
    v = c[None] + d * (Rp + prof[None, :, 1])[..., None]
    return cs.orient_closed(v.reshape(-1, 3), cs.faces(NA, len(prof), True, True))


# ---------------- 4.4 costura de la espalda ----------------
def back_seam(O, F, y_top):
    T = O[F]
    ys = np.arange(HEM_BACK + 0.004, y_top - 0.004, 0.003)
    o = np.c_[np.zeros(len(ys)), ys, np.full(len(ys), -0.4)]
    s = rays(T, o, np.tile([0, 0, 1.0], (len(ys), 1)))
    ok = np.isfinite(s)
    p = o[ok] + np.array([0, 0, 1.0]) * s[ok, None]
    k = cKDTree(O).query(p, k=6)[1]
    n = unit(tr.vertex_normals(O, F)[k].mean(1))
    prof = [(-0.0003 + 0.0011 * math.sin(a), 0.00075 * math.cos(a)) for a in np.linspace(0, math.pi, 7)]
    return tr.sweep(p, n, prof)


# ---------------- 4.5 cuello alto ----------------
NK0, NK1 = sud.joint_pos("Neck"), sud.joint_pos("Head")
NECK_TRI = P0[F0[(NOHEAD & (ARMW < 0.3) & (P0[:, 1] > 1.34) & (P0[:, 1] < 1.53))[F0].all(1)]]


def neck_center(y):
    s = (np.asarray(y) - NK0[1]) / (NK1[1] - NK0[1])
    return NK0 + np.multiply.outer(s, NK1 - NK0)


def ndir(psi):
    return np.stack([np.sin(psi), 0 * psi, np.cos(psi)], -1)


class Collar:
    NA, NR = 96, 9

    def __init__(self, O, loops):
        lp = np.concatenate(loops)
        P = O[lp]
        plane = NECK[0] - NECK[1] * P[:, 2]
        c = neck_center(P[:, 1])
        r = np.hypot(P[:, 0] - c[:, 0], P[:, 2] - c[:, 2])
        P, c, r = P[(P[:, 1] > plane - 0.008) & (r < 0.095)], c[(P[:, 1] > plane - 0.008) & (r < 0.095)], \
            r[(P[:, 1] > plane - 0.008) & (r < 0.095)]
        psi_l = np.arctan2(P[:, 0] - c[:, 0], P[:, 2] - c[:, 2])
        o = np.argsort(psi_l)
        self.psi = np.linspace(-math.pi, math.pi, self.NA, endpoint=False)
        per = 2 * math.pi
        yb = np.interp(self.psi, psi_l[o], P[o, 1], period=per)
        rb = np.interp(self.psi, psi_l[o], r[o], period=per) - THICK
        for _ in range(4):
            yb = 0.5 * yb + 0.25 * (np.roll(yb, 1) + np.roll(yb, -1))
            rb = 0.5 * rb + 0.25 * (np.roll(rb, 1) + np.roll(rb, -1))
        self.yb, self.rb = yb, rb
        z = neck_center(yb)[:, 2] + rb * np.cos(self.psi)
        back = smoothstep((np.abs(self.psi) - math.radians(120)) / math.radians(60))
        self.yt = 1.470 - 0.35 * z + 0.008 * back
        self.u = np.linspace(0, 1, self.NR)
        self.build()
        for _ in range(60):                                         # baja donde la cabeza queda cerca
            bad = self.head_dist() < HEAD_MIN
            if not bad.any():
                break
            self.yt[bad] -= 0.001
            self.build(bad)
        for _ in range(3):
            self.yt = np.minimum(self.yt, 0.5 * self.yt + 0.25 * (np.roll(self.yt, 1) + np.roll(self.yt, -1)))
        self.build()
        print("MEDIDA cuello: alto delante %.3f, detrás %.3f; a la cabeza mín %.1f mm" % (
            self.yt[self.NA // 2] - self.yb[self.NA // 2], self.yt[0] - self.yb[0], self.head_dist().min() * 1000))

    def build(self, cols=None):
        cols = np.arange(self.NA) if cols is None else np.where(cols)[0]
        if not hasattr(self, "R"):
            self.R = np.zeros((self.NA, self.NR))
            self.Y = np.zeros((self.NA, self.NR))
        for j in cols:
            y = self.yb[j] + self.u * (self.yt[j] - self.yb[j])
            c = neck_center(y)
            d = np.tile(ndir(np.array(self.psi[j])), (self.NR, 1))
            rr = rays(NECK_TRI, c, d) + COLLAR_GAP[0] + (COLLAR_GAP[1] - COLLAR_GAP[0]) * self.u
            rr = np.where(np.isfinite(rr), rr, self.rb[j])
            s = smoothstep(self.u / 0.35)
            self.R[j] = self.rb[j] * (1 - s) + np.maximum(rr, self.rb[j] * 0.85) * s
            self.Y[j] = y
        if cols is None or len(cols) == self.NA:
            for _ in range(3):
                self.R = 0.5 * self.R + 0.25 * (np.roll(self.R, 1, 0) + np.roll(self.R, -1, 0))

    def point(self, R, Y, psi):
        c = neck_center(Y)
        d = ndir(psi)
        return np.stack([c[..., 0] + R * d[..., 0], Y, c[..., 2] + R * d[..., 2]], -1)

    def head_dist(self):
        P = self.point(self.R + COLLAR_T + COLLAR_CORD, self.Y, self.psi[:, None])
        return HEAD_KD.query(P.reshape(-1, 3))[0].reshape(self.NA, self.NR).min(1)

    def outer(self):
        return self.point(self.R + COLLAR_T, self.Y, self.psi[:, None])          # (NA, NR, 3)

    def mesh(self):
        ps = self.psi[:, None]
        inner = self.point(self.R, self.Y, ps)
        outer = self.outer()
        th = np.linspace(0, math.pi, 7)[1:-1]
        rt, yt = self.R[:, -1:], self.Y[:, -1:]
        arc = self.point(rt + COLLAR_CORD - COLLAR_CORD * np.cos(th)[None], yt + COLLAR_CORD * np.sin(th)[None], ps)
        G = np.concatenate([inner, arc, outer[:, ::-1]], 1)
        f = cs.faces(self.NA, G.shape[1], True, False)
        v = G.reshape(-1, 3)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        col = f[:, 0] % G.shape[1]
        outer_f = col > self.NR + 5
        cen = v[f[outer_f]].mean(1)
        rad = cen - neck_center(cen[:, 1])
        if (fn[outer_f] * rad).sum(1).mean() < 0:
            f = f[:, ::-1]
        return v, f

    # superficie de fuera, para la correa y los herrajes
    def at(self, s_arc, h):
        """Punto de la cara de fuera a un arco s (desde el centro delante, + hacia +X) y altura h sobre la base."""
        per = 2 * math.pi
        pf = np.linspace(-math.pi, math.pi, 1441)
        rm = np.interp(pf, self.psi, self.R[:, self.NR // 2], period=per) + COLLAR_T
        arc = np.r_[0, np.cumsum(0.5 * (rm[1:] + rm[:-1]) * np.diff(pf))]
        arc -= np.interp(0.0, pf, arc)
        s_arc = np.atleast_1d(np.asarray(s_arc, float))
        psi = np.interp(s_arc, arc, pf)
        yb = np.interp(psi, self.psi, self.yb, period=per)
        yt = np.interp(psi, self.psi, self.yt, period=per)
        u = np.clip(np.broadcast_to(np.asarray(h, float), psi.shape) / (yt - yb), 0, 1)
        rows = np.stack([np.interp(psi, self.psi, self.R[:, i], period=per) for i in range(self.NR)], 1)
        x = u * (self.NR - 1)
        i0 = np.minimum(x.astype(int), self.NR - 2)
        fr = x - i0
        R = rows[np.arange(len(psi)), i0] * (1 - fr) + rows[np.arange(len(psi)), i0 + 1] * fr
        return self.point(R + COLLAR_T, yb + u * (yt - yb), psi), psi

    def frame(self, s_arc, h):
        P = self.at(s_arc, h)[0][0]
        e = 0.001
        right = unit(self.at(s_arc + e, h)[0][0] - self.at(s_arc - e, h)[0][0])
        up = unit(self.at(s_arc, h + e)[0][0] - self.at(s_arc, h - e)[0][0])
        n = unit(np.cross(right, up))
        up = np.cross(n, right)
        return P, n, right, up


# ---------------- 4.6 correa ----------------
def extrude(top, f, bot):
    """Lámina cerrada: cara de arriba (top, f), de abajo (bot) y paredes por el borde."""
    n = len(top)
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    key = np.sort(e, 1)
    _, inv, cnt = np.unique(key, axis=0, return_inverse=True, return_counts=True)
    b = e[cnt[inv.ravel()] == 1]
    a_, b_ = b[:, 0], b[:, 1]
    walls = np.concatenate([np.stack([b_, a_, a_ + n], 1), np.stack([b_, a_ + n, b_ + n], 1)])
    return np.vstack([top, bot]), np.concatenate([f, f[:, ::-1] + n, walls])


def strap(col):
    s0, s1, hc, hh, th = STRAP
    rc = hh
    ns, nr = 44, 7
    S = np.linspace(s0, s1 - 0.0004, ns)
    half = np.where(S < s1 - rc, hh, np.sqrt(np.maximum(rc ** 2 - (S - (s1 - rc)) ** 2, 0)))
    v = np.linspace(-1, 1, nr)
    Sg, Hg = np.meshgrid(S, v, indexing="ij")
    Hg = hc + Hg * half[:, None]
    P, _ = col.at(Sg.ravel(), Hg.ravel())
    nrm = P - neck_center(P[:, 1])
    nrm[:, 1] = 0
    nrm = unit(nrm)
    f = cs.faces(ns, nr, False, False)
    top, bot = P + nrm * (0.0003 + th), P + nrm * 0.0003
    a, b, c = top[f[0]]
    if np.cross(b - a, c - a) @ nrm[f[0, 0]] < 0:
        f = f[:, ::-1]
    return extrude(top, f, bot)


# ---------------- 4.7–4.9 herrajes ----------------
def closed_tube(path, up, prof):
    t = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0))
    u = unit(up - t * (up * t).sum(1, keepdims=True))
    b = np.cross(t, u)
    prof = np.asarray(prof)
    v = path[:, None] + u[:, None] * prof[None, :, :1] + b[:, None] * prof[None, :, 1:]
    return cs.orient_closed(v.reshape(-1, 3), cs.faces(len(path), len(prof), True, True))


def round_rect(hx, hy, r, m=6):
    pts = []
    for cx, cy, a0 in ((hx - r, hy - r, 0), (-hx + r, hy - r, 90), (-hx + r, -hy + r, 180), (hx - r, -hy + r, 270)):
        for a in np.radians(np.linspace(a0, a0 + 90, m)):
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return np.array(pts)


def lathe_cyl(c, axis, r, L, cap=0.0003):
    prof = [(1e-4, -L / 2 - 0.0005), (r + cap, -L / 2 - 0.0005), (r + cap, -L / 2), (r, -L / 2), (r, L / 2),
            (r + cap, L / 2), (r + cap, L / 2 + 0.0005), (1e-4, L / 2 + 0.0005)]
    return cs.lathe(prof, c, axis, 14)


def buckle(col):
    P, n, right, up = col.frame(BUCKLE_S, STRAP[2])
    base = P + n * (0.0003 + STRAP[4] + 0.00125)
    hx, hy = (0.009 - 0.0025) / 2, (0.024 - 0.0025) / 2
    rr = round_rect(hx, hy, 0.002)
    path = base + rr[:, :1] * right + rr[:, 1:] * up
    sq = round_rect(0.00125, 0.00125, 0.0005, 3)
    parts = [closed_tube(path, np.tile(n, (len(path), 1)), sq)]
    rollers = []
    for sy in (1, -1):
        c = base + up * sy * hy + n * 0.0008
        parts.append(lathe_cyl(c, right, 0.0020, 0.011))
        rollers.append(c)
    return parts, rollers[1], (n, right, up)


def snap(col, s):
    P, n, _, _ = col.frame(s, STRAP[2])
    on_strap = STRAP[0] < s < STRAP[1]
    base = P + n * (0.0003 + (STRAP[4] if on_strap else 0))
    dome = [(0.0045 * math.cos(a), 0.0008 + 0.0022 * math.sin(a)) for a in np.radians([15, 35, 55, 75])]
    prof = [(1e-4, -0.0003), (0.0055, -0.0003), (0.0055, 0.0008), (0.0047, 0.0008)] + dome + [(1e-4, 0.0030)]
    return cs.lathe(prof, base, n, 24)


def box(a, b, right, wx, wz):
    ax = unit(b - a)
    r = unit(right - ax * (right @ ax))
    z = np.cross(ax, r)
    v = np.array([p + r * sx * wx / 2 + z * sz * wz / 2 for p in (a, b) for sx in (-1, 1) for sz in (-1, 1)])
    f = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1],
                  [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
    return cs.orient_closed(v, f)


def crescent():
    """Contorno 2D de la luna: arco de fuera y de dentro, de punta a punta (mismo número de puntos)."""
    R, r, dx, dy = MOON[:4]
    c1 = np.array([dx, dy])
    d = np.linalg.norm(c1)
    a = (R * R - r * r + d * d) / (2 * d)
    h = math.sqrt(R * R - a * a)
    base = c1 / d * a
    perp = np.array([-c1[1], c1[0]]) / d
    A, B = base + perp * h, base - perp * h
    def arc(center, rad, inside_other):
        ta_, tb = [math.atan2(*(p - center)[::-1]) for p in (A, B)]
        for t1 in (tb, tb + 2 * math.pi, tb - 2 * math.pi):
            mid = (ta_ + t1) / 2
            m = center + rad * np.array([math.cos(mid), math.sin(mid)])
            if inside_other(m) and abs(t1 - ta_) < 2 * math.pi:
                th = np.linspace(ta_, t1, 40)
                return center + rad * np.stack([np.cos(th), np.sin(th)], -1)
    outer = arc(np.zeros(2), R, lambda m: np.linalg.norm(m - c1) > r)
    inner = arc(c1, r, lambda m: np.linalg.norm(m) < R)
    return outer, inner


def moon(top_anchor, right):
    R, r, dx, dy, T, rc = MOON
    outer, inner = crescent()
    ytop = max(outer[:, 1].max(), inner[:, 1].max())
    p_sk = np.array([[top_anchor[0], top_anchor[1] - R, top_anchor[2]]])
    n = bk.on_skin(p_sk)[3][0]
    n = unit(n * [1, 0.35, 1])
    rx = unit(right - n * (right @ n))
    uy = np.cross(n, rx)
    center = top_anchor - uy * (ytop - 0.0005)
    def build(center):
        cols = []
        M = 14
        for o2, i2 in zip(outer, inner):
            po, pi = center + o2[0] * rx + o2[1] * uy, center + i2[0] * rx + i2[1] * uy
            w = np.linalg.norm(pi - po)
            e = (pi - po) / w if w > 1e-9 else rx
            m = (po + pi) / 2
            a, b = w / 2, T / 2
            c = min(rc, a * 0.999, b * 0.999)
            pr = round_rect(max(a, 1e-5), b, max(c, 1e-6), M // 4 + 1)
            cols.append(m + pr[:, :1] * e + pr[:, 1:] * n)
        G = np.array(cols)
        v = G.reshape(-1, 3)
        f = cs.faces(len(cols), G.shape[1], False, True)
        nP = G.shape[1]
        caps = []
        for k, cen in ((0, G[0].mean(0)), (len(cols) - 1, G[-1].mean(0))):
            ci = len(v) + len(caps)
            caps.append(cen)
            idx = k * nP + np.arange(nP)
            f = np.vstack([f, np.stack([np.full(nP, ci), idx, np.roll(idx, -1)], 1)])
        v = np.vstack([v, caps])
        # orientación coherente: las tapas al revés que la rejilla en un extremo
        f[-nP:] = f[-nP:, ::-1]
        return cs.orient_closed(v, f)
    v, f = build(center)
    for _ in range(40):                                       # que la cara de atrás pase sobre la tela
        q, _, _, nn = bk.on_skin(v)
        h = ((v - q) * nn).sum(1)
        if h.min() >= MOON_LIFT:
            break
        v = v + n * (MOON_LIFT - h.min() + 0.0002)
    return (v, f), v[np.argmax(v @ uy)]


# ---------------- pesos y escritura ----------------
def dense(si, sw):
    J, W = sud.blend_weights(si, sw)
    D = np.zeros((len(si), len(JN)))
    np.put_along_axis(D, J, W, 1)
    return D


def top4(D):
    J = np.argsort(-D, 1)[:, :4]
    W = np.take_along_axis(D, J, 1)
    return J, W / W.sum(1, keepdims=True)


def cloth_weights(O, F, si, sw, t, side, u):
    D = dense(si, sw)
    region = (O[:, 1] > 1.22) & (np.abs(O[:, 0]) > 0.09) & ((u < 0.98) | (t < 0.25))
    adj, deg = sud.laplacian(F, len(O))
    for _ in range(15):
        D[region] = ((adj @ D) / deg[:, None])[region]
    k = smoothstep(t / 0.15) * (u > 0.5)
    for name, s in sud.SIDES.items():
        m = (side == s) & (k > 0)
        one = np.zeros(len(JN))
        one[JN.index(name + "UpperArm")] = 1
        D[m] = D[m] * (1 - k[m, None]) + one * k[m, None]
    return D


def write(parts):
    V, Fs, C, SI, SW, D, base = [], [], [], [], [], [], 0
    for (v, f), z, si, sw, dw in parts:
        V.append(v); Fs.append(np.asarray(f) + base); C.append(np.tile(ZONES[z] + (1,), (len(v), 1)))
        SI.append(ct.pad8(si)); SW.append(ct.pad8(sw)); D.append(dw)
        base += len(v)
    V, Fs, C = np.concatenate(V), np.concatenate(Fs), np.concatenate(C).astype(float)
    SI, SW, D = np.concatenate(SI), np.concatenate(SW), np.concatenate(D)
    J, W = top4(D)
    to_rig = np.array([tr.RIG_JN.index(n) if n in tr.RIG_JN else -1 for n in JN])
    jr = to_rig[J]
    W = np.where(jr < 0, 0, W); W /= W.sum(1, keepdims=True)
    jr = np.where(jr < 0, 0, jr)
    path = OUT / (PID + ".glb")
    sha = tr.write_glb(path, V, sud.vertex_normals(V, Fs), Fs, jr, W, {}, PID, C)
    sys.path.insert(0, str(HERE.resolve().parents[0] / "herramientas"))
    import mapa
    mapa_info = (PID + ".mapa", mapa.write_map(OUT / (PID + ".mapa"), V, SI, SW, None, None, 0.0005, 0.0))
    print("MEDIDA %s: %d vértices, %d triángulos, %.2f MB + mapa %.2f MB" % (
        PID, len(V), len(Fs), path.stat().st_size / 1e6, (OUT / (PID + ".mapa")).stat().st_size / 1e6))
    return sha, mapa_info, V


def rigid(v, mask, anchor=None):
    p = v.mean(0)[None] if anchor is None else anchor[None]
    si, sw = sud.nearest_skin(p, 8, mask)
    si, sw = np.repeat(si, len(v), 0), np.repeat(sw, len(v), 0)
    return si, sw, np.repeat(dense(si[:1], sw[:1]), len(v), 0)


def follow(v, mask):
    si, sw = sud.nearest_skin(v, 8, mask)
    return si, sw, dense(si, sw)


def one_bone(n, name):
    D = np.zeros((n, len(JN)))
    D[:, JN.index(name)] = 1
    return D


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    O, F, loops, q, si, sw = body_sheet()
    O, t, side, u = shape_sleeves(O, F, loops, q)
    Dc = cloth_weights(O, F, si, sw, t, side, u)
    v, f, src = tr.thick_sheet(O, F, THICK)
    parts = [((v, f), "tela", si[src], sw[src], Dc[src])]
    hq = bk.on_skin(v)
    hh = ((v - hq[0]) * hq[3]).sum(1)
    print("MEDIDA tela (cara de dentro) a la piel: mín %.1f mm" % (hh.min() * 1000))
    for name, s in sud.SIDES.items():
        cv, cf = cuff(name, O, F, u, side)
        am = (ARMW > 0.5) & (np.sign(P0[:, 0]) == s) & ~sud.hand_like
        a_si, a_sw = sud.nearest_skin(cv, 8, am)
        parts.append(((cv, cf), "punos", a_si, a_sw, one_bone(len(cv), name + "UpperArm")))
    col = Collar(O, loops)
    neck_y_back = col.yb[0]
    sv, sf = back_seam(O, F, neck_y_back)
    parts.append(((sv, sf), "tela", *follow(sv, TORSO_MASK)))
    cv, cf = col.mesh()
    parts.append(((cv, cf), "tela", *follow(cv, NECK_MASK)))
    stv, stf = strap(col)
    parts.append(((stv, stf), "correa", *follow(stv, NECK_MASK)))
    anchor = col.frame(BUCKLE_S, STRAP[2])[0]
    hw = []
    bparts, roller, (n, right, up) = buckle(col)
    hw += [(p, "herrajes") for p in bparts]
    hw += [(snap(col, s), "herrajes") for s in SNAPS]
    ring_c = roller - up * 0.0003 + n * 0.0005
    hw.append((ta.torus(ring_c, right, 0.0030, 0.0007, m=20, k=6), "herrajes"))
    ring_bot = ring_c - up * 0.0037
    (mv, mf), mtop = moon(ring_bot - up * 0.006, right)
    hw.append(((mv, mf), "herrajes"))
    hw.append((box(ring_bot + up * 0.001, mtop - up * 0.0008, right, 0.004, 0.003), "correa"))
    for (pv, pf), z in hw:
        parts.append(((pv, pf), z, *rigid(np.asarray(pv), NECK_MASK, anchor)))
    sha, mapa_info, V = write(parts)
    hq = bk.on_skin(mv)
    print("MEDIDA luna: sobre la piel mín %.1f mm; centro (%.3f, %.3f, %.3f)" % (
        (((mv - hq[0]) * hq[3]).sum(1)).min() * 1000, *mv.mean(0)))
    cards = [tr.card(PID, "Bolero negro con luna", sha, [0.08, 0.08, 0.08], "ropa", "ropa_exterior", mapa=mapa_info)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_bolero_luna", "nombre": "Bolero con luna (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
