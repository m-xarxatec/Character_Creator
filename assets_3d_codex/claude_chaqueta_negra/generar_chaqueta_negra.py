"""Chaqueta corta negra con forro rojo, cuello alto y capucha (ficha: planos/fichas/chaqueta_negra.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_chaqueta_negra.py
Escribe godot/packs/claude_chaqueta_negra/: chaqueta_negra, una sola pieza (ranura «ropa_exterior») con mapa del cuerpo.
Usa las herramientas del bolero (../claude_bolero_luna/generar_bolero_luna.py).
- Cuerpo y mangas: la piel recortada (escote, abertura delante, bajo y mangas hasta el puño), separada 2,2 cm, alisada
  y con grosor de 3 mm: cara de fuera negra, de dentro roja (forro). Mangas anchas desde el eje del brazo (en globo en
  el antebrazo, poco hacia el costado) con 11 pliegues en anillo. Reborde rojo bajo el bajo.
- Puños lisos con rodete rojo; cuello alto abierto delante (fuera negro, dentro rojo, ribete) con dos ojales; capucha
  bajada (fuera negra, forro rojo).
- Cremalleras (delante, espalda, puños, bolsillos) con dientes; cursor y tirador delante (+X) y en los puños;
  bolsillos de ribete; dos cintas que cuelgan del bajo delante (rígidas; D6d: con una cadena cada una).
- Zonas en COLOR_0: (0,0,0) negro, r rojo, g metal, b cintas.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_bolero_luna", "claude_botas_medievales"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_bolero_luna as bl
import generar_botas as bt

ct, ta, cs, sud, tr, bk, P0, F0 = bl.ct, bl.ta, bl.cs, bl.sud, bl.tr, bl.bk, bl.P0, bl.F0
unit, smoothstep, phi_of, rays, axis_at = bl.unit, bl.smoothstep, bl.phi_of, bl.rays, bl.axis_at
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_chaqueta_negra"
PID = "chaqueta_negra"
ZONES = {"negro": (0, 0, 0), "rojo": (1, 0, 0), "metal": (0, 1, 0), "cintas": (0, 0, 1)}
bl.OUT, bl.PID, bl.ZONES = OUT, PID, ZONES

# ---------------- medidas (metros) ----------------
GAP, THICK = 0.022, 0.003
NECK = (1.425, 0.35, 0.062, 0.058, 0.020)
OPEN_HW = [(1.085, 0.045), (1.250, 0.038), (1.400, 0.030), (1.600, 0.030)]
HEM_BACK, HEM_FRONT = 1.070, 1.085
SLEEVE_T = 1.84                                 # la manga acaba bajo el puño (t: 0 hombro, 1 codo, 2 muñeca)
HOLD = [(0.0, 0.026), (0.3, 0.035), (0.7, 0.040), (1.0, 0.045), (1.3, 0.052), (1.55, 0.055), (1.72, 0.040),
        (1.80, 0.012), (1.84, 0.010)]
SIDE_FAC = [(0.0, 1.0), (math.pi / 2, 0.85), (math.pi, 0.35)]
TORSO_MIN = 0.015
PLEATS = (0.55, 1.78, 11)                       # fruncido: de t a t, número de pliegues
PLEAT_AMP = [(0.55, 0.0), (0.62, 0.006), (1.0, 0.008), (1.40, 0.012), (1.70, 0.012), (1.78, 0.0)]
CUFF = (1.80, 1.995, 0.004, 0.010)              # puño: de t a t, grosor, hueco a la piel
ROLL_R = 0.004                                  # rodete rojo de la boca del puño
LIP_H, LIP_T = 0.012, 0.0025                    # reborde del forro bajo el bajo: lo que asoma, grosor
COLLAR_T = 0.003
COLLAR_GAP = (0.012, 0.035)
COLLAR_H = (0.060, 0.075)                       # alto delante y detrás
COLLAR_X = (0.032, 0.055)                       # borde delantero del cuello: |x| en la base y arriba
HEAD_MIN = 0.010
HOOD_THICK, HOOD_LOW, HOOD_CLEAR = 0.007, 1.250, 0.012
ZIP_W, ZIP_H, TOOTH = 0.006, 0.0018, 0.004
POCKET = ((0.075, 1.155), (0.125, 1.105))
STRAP_X, STRAP_W, STRAP_T, STRAP_HANG, STRAP_IN = 0.080, 0.024, 0.002, 0.100, 0.018

JN = sud.JN
ARMW = sud.arm_w
NOHEAD = bl.NOHEAD
LEGW = bk.leg_weight()
TORSO_MASK = NOHEAD & (ARMW < 0.3) & (LEGW < 0.5)
NECK_MASK = bl.NECK_MASK
UPPER = NOHEAD & (ARMW < 0.3) & (P0[:, 1] > 1.20)


def arm_mask(s):
    return (ARMW > 0.5) & (np.sign(P0[:, 0]) == s) & ~sud.hand_like


# ---------------- 4.1 cuerpo y 4.2 mangas ----------------
def cuts():
    arm = lambda V: np.maximum(V[:, 4], V[:, 5]) > 0.5

    def opening(V):
        hw = np.interp(V[:, 1], *zip(*OPEN_HW))
        front = (V[:, 2] > 0.0) & (phi_of(V[:, :3]) < 90) & ~arm(V)
        return np.where(front, hw - np.abs(V[:, 0]), -1.0)

    def hem(V):
        phi = phi_of(V[:, :3])
        y_b = HEM_BACK + (HEM_FRONT - HEM_BACK) * (1 - smoothstep((phi - 15) / 75))
        return np.where(arm(V), -1.0, y_b - V[:, 1])

    return [ct.neck_round(*NECK), ct.sleeve("Left", SLEEVE_T), ct.sleeve("Right", SLEEVE_T), opening, hem]


def refine_field(V):
    w, _, t, _ = bl.arm_info(V[:, :3])
    f = np.maximum(np.abs(t - 1.20) - 0.66, 0) * bl.L_ARM + 1e-6
    return np.where(w > 0.3, f, 1.0)


def body_sheet():
    V, F, _ = ct.cut_skin(cuts(), (0.85, 1.55))
    V, F = ct.refine_near(V, F, refine_field, 0.002)
    loops = sud.boundary_loops(F)
    q, si, sw, n = bk.on_skin(V)
    w = bl.arm_info(q)[0]
    H = GAP + THICK
    # el tronco se separa 2,2 cm; el brazo, poco (lo hincha la manga): así la axila no se cruza
    h = np.where(w > 0.5, 0.008 + THICK, H)
    O = q + n * h[:, None]
    edge = np.zeros(len(O), bool)
    edge[np.concatenate(loops)] = True
    for _ in range(4):
        O = sud.taubin(O, F, edge, 5)
        hh = ((O - q) * n).sum(1)
        O = O + n * np.maximum(h - hh, 0)[:, None]
    O = sud.taubin(O, F, edge, 15)
    O = bk.push_out(O, 0.010, 3)
    q, si, sw, n = bk.on_skin(O)
    return O, F, loops, q, si, sw


def pleat_wave(t, ang):
    k = PLEATS[2]
    ph = 2 * math.pi * k * (t - PLEATS[0]) / (PLEATS[1] - PLEATS[0])
    ph += 2 * math.pi * 0.15 * np.sin(3 * ang) + 0.5 * np.sin(ang)          # no son anillos perfectos
    amp = np.interp(t, *zip(*PLEAT_AMP)) * np.interp(np.abs(ang), [0, 2.0, math.pi], [1, 1, 0.5])
    return amp * np.cos(ph)


def shape_sleeves(O, F, loops, q):
    w, side, t, ang = bl.arm_info(q)
    u = smoothstep((w - 0.05) / 0.6)
    fac = np.interp(np.abs(ang), *zip(*SIDE_FAC))
    hold = np.interp(t, *zip(*HOLD)) * fac
    dT = ta.TORSO_KD.query(q)[0]
    hold = np.minimum(hold, np.maximum(dT - TORSO_MIN, 0.010))
    hold = hold * u + (GAP) * (1 - u)
    radial = unit(O - bl.axis_point(side, t))
    cur = ((O - q) * radial).sum(1)
    D = radial * ((hold + THICK - cur) * (u > 0))[:, None]
    adj, deg = sud.laplacian(F, len(O))
    free = u > 0
    free[np.concatenate(loops)] = False

    def smooth(X):
        X = X.copy()
        for _ in range(30):
            X[free] = ((adj @ X) / deg[:, None])[free]
        return X
    X = D.copy()
    for _ in range(4):
        X = X + 0.8 * (D - smooth(X))
    O = O + smooth(X)
    O = O + radial * (pleat_wave(t, ang) * u * (w > 0.3))[:, None]
    O = bk.push_out(O, 0.010 + THICK, 2)
    arm = u > 0.5
    d_torso = ta.TORSO_KD.query(O[arm])[0]
    print("MEDIDA manga: a la piel del tronco mín %.1f mm; radio máx desde el eje %.3f" % (
        d_torso.min() * 1000, np.linalg.norm(O - bl.axis_point(side, t), axis=1)[arm & (t > 0.2)].max()))
    return O, t, side, u


def lining_lip(O, F, loop):
    """Reborde rojo: por dentro del bajo, asoma LIP_H por debajo, de borde a borde de la abertura."""
    p = O[loop]
    hemish = (p[:, 1] < max(HEM_BACK, HEM_FRONT) + 0.006) & (np.abs(p[:, 0]) > 0.0)
    start = np.where(~hemish)[0][0]
    order = np.roll(np.arange(len(loop)), -start)
    run = order[hemish[order]]
    p = p[run]
    p = bl.ta.smooth_line(p.copy(), np.zeros_like(p), 2)[0]
    n = unit(tr.vertex_normals(O, F)[loop[run]])
    tg = unit(np.gradient(p, axis=0))
    b = np.cross(tg, n)
    sgn = -1.0 if (b[:, 1].mean() > 0) else 1.0                       # b hacia abajo · sgn > 0
    prof = [(-THICK - 0.0005, -sgn * 0.004), (-THICK - 0.0005 - LIP_T, -sgn * 0.004),
            (-THICK - 0.0005 - LIP_T, sgn * (LIP_H - 0.0012)), (-THICK - 0.0005 - LIP_T / 2, sgn * LIP_H),
            (-THICK - 0.0005, sgn * (LIP_H - 0.0012))]
    return tr.sweep(p, n, prof)


# ---------------- 4.4 puños ----------------
def cuff(side, O, F, arm_u, arm_side):
    s = sud.SIDES[side]
    Tskin = P0[F0[arm_mask(s)[F0].all(1)]]
    cm = (arm_u > 0.5) & (arm_side == s)
    Tcl = O[F[cm[F].all(1)]]
    NA = 56
    a = np.linspace(-math.pi, math.pi, NA, endpoint=False)
    ts = np.linspace(CUFF[0] - 0.005, CUFF[1], 20)
    R = np.zeros((len(ts), NA))
    for i, t in enumerate(ts):
        c, e1, e2 = axis_at(side, t)
        d = np.cos(a)[:, None] * e1 + np.sin(a)[:, None] * e2
        o = np.repeat(c, NA, 0)
        rs = rays(Tskin, o, d, first=False)
        rc = rays(Tcl, o, d, first=False) if t < SLEEVE_T + 0.01 else np.full(NA, np.nan)
        R[i] = np.fmax(rs + CUFF[3], rc + 0.002)
    for i in range(len(ts)):                                         # rellena los rayos que no tocan
        bad = ~np.isfinite(R[i])
        if bad.any():
            R[i, bad] = np.nanmax(R[i]) if (~bad).any() else np.nan
    for i in range(len(ts) - 2, -1, -1):
        R[i] = np.where(np.isfinite(R[i]), R[i], R[i + 1])
    for i in range(1, len(ts)):
        R[i] = np.where(np.isfinite(R[i]), R[i], R[i - 1])
    for _ in range(3):
        R = np.maximum(R, 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1)))
    R = np.max([R, np.r_[R[:1], R[:-1]], np.r_[R[1:], R[-1:]]], 0)
    L = bl.L_ARM
    W, TH = (CUFF[1] - CUFF[0]) * L, CUFF[2]
    rc = TH / 2
    prof = [(x, 0.0) for x in np.linspace(rc, W - rc, 9)]
    prof += [(W - rc + rc * math.sin(th), rc - rc * math.cos(th)) for th in np.linspace(0, math.pi, 7)[1:-1]]
    prof += [(x, TH) for x in np.linspace(W - rc, rc, 9)]
    prof += [(rc - rc * math.sin(th), rc + rc * math.cos(th)) for th in np.linspace(0, math.pi, 7)[1:-1]]
    prof = np.array(prof)
    tp = CUFF[0] + prof[:, 0] / L
    c, e1, e2 = axis_at(side, tp)
    Rp = np.stack([np.interp(tp, ts, R[:, j]) for j in range(NA)], 0)
    d = np.cos(a)[:, None, None] * e1[None] + np.sin(a)[:, None, None] * e2[None]
    v = c[None] + d * (Rp + prof[None, :, 1])[..., None]
    band = cs.orient_closed(v.reshape(-1, 3), cs.faces(NA, len(prof), True, True))
    # rodete rojo en la boca (sobresale hacia la mano)
    te = CUFF[1]
    c, e1, e2 = axis_at(side, np.array([te]))
    ax = unit(axis_at(side, np.array([te + 0.01]))[0][0] - c[0])
    ring = c[0] + (np.cos(a)[:, None] * e1 + np.sin(a)[:, None] * e2) * (R[-1] + ROLL_R * 0.6)[:, None] + ax * 0.001
    circ = [(ROLL_R * math.cos(x), ROLL_R * math.sin(x)) for x in np.linspace(0, 2 * math.pi, 10, endpoint=False)]
    roll = bl.closed_tube(ring, np.tile(ax, (NA, 1)), circ)
    return band, roll, R, ts


# ---------------- 4.5 cuello alto abierto ----------------
class OpenCollar:
    NV, NR = 72, 10

    def __init__(self, O, loops):
        lp = np.concatenate(loops)
        P = O[lp]
        plane = NECK[0] - NECK[1] * P[:, 2]
        c = bl.neck_center(P[:, 1])
        r = np.hypot(P[:, 0] - c[:, 0], P[:, 2] - c[:, 2])
        m = (P[:, 1] > plane - 0.010) & (r < 0.11)
        P, c, r = P[m], c[m], r[m]
        psi_l = np.arctan2(P[:, 0] - c[:, 0], P[:, 2] - c[:, 2])
        o = np.argsort(psi_l)
        self.base = (psi_l[o], P[o, 1], r[o])
        self.u = np.linspace(0, 1, self.NR)
        self.v = np.linspace(0, 1, self.NV)
        self.drop = np.zeros(self.NV)
        for _ in range(60):
            self.build()
            bad = self.head_dist() < HEAD_MIN
            if not bad.any():
                break
            self.drop[bad] += 0.001
            self.drop = np.maximum(self.drop, 0.5 * self.drop + 0.25 * (np.r_[self.drop[:1], self.drop[:-1]] +
                                                                         np.r_[self.drop[1:], self.drop[-1:]]))
        H = self.Y[:, -1] - self.Y[:, 0]
        print("MEDIDA cuello: alto en el borde %.3f (y %.3f a %.3f), detrás %.3f; a la cabeza mín %.1f mm" % (
            H[0], self.Y[0, 0], self.Y[0, -1], H[self.NV // 2], self.head_dist().min() * 1000))

    def psi_at(self, v, u):
        """Columna v (0: borde de +X, 1: borde de −X, pasando por detrás) a la altura u."""
        xe = COLLAR_X[0] + (COLLAR_X[1] - COLLAR_X[0]) * u
        pe = np.arcsin(np.clip(xe / 0.075, -1, 1))
        return pe + v * (2 * math.pi - 2 * pe)

    def build(self):
        ps, ys, rs = self.base
        per = 2 * math.pi
        R, Y, PS = np.zeros((self.NV, self.NR)), np.zeros((self.NV, self.NR)), np.zeros((self.NV, self.NR))
        for j, v in enumerate(self.v):
            psi = self.psi_at(v, self.u)
            psw = (psi + math.pi) % per - math.pi
            yb = np.interp(psw, ps, ys, period=per)
            rb = np.interp(psw, ps, rs, period=per)
            back = smoothstep((np.abs(psw) - math.radians(60)) / math.radians(120))
            h = COLLAR_H[0] + (COLLAR_H[1] - COLLAR_H[0]) * back - self.drop[j]
            y = yb[0] + self.u * h                                  # el alto, desde la base de la columna
            c = bl.neck_center(y)
            d = bl.ndir(psw)
            rr = rays(bl.NECK_TRI, c, d) + COLLAR_GAP[0] + (COLLAR_GAP[1] - COLLAR_GAP[0]) * self.u ** 1.5
            rr = np.where(np.isfinite(rr), rr, rb)
            s = smoothstep(self.u / 0.3)
            R[j] = rb * (1 - s) + np.maximum(rr, rb) * s
            Y[j], PS[j] = y, psw
        for _ in range(3):
            R[1:-1] = 0.5 * R[1:-1] + 0.25 * (R[:-2] + R[2:])
        self.R, self.Y, self.PS = R, Y, PS

    def point(self, R):
        c = bl.neck_center(self.Y)
        d = bl.ndir(self.PS)
        return np.stack([c[..., 0] + R * d[..., 0], self.Y, c[..., 2] + R * d[..., 2]], -1)

    def head_dist(self):
        P = self.point(self.R + 0.0015)
        return bl.HEAD_KD.query(P.reshape(-1, 3))[0].reshape(self.NV, self.NR).min(1)

    def mesh(self):
        outer, inner = self.point(self.R), self.point(self.R - COLLAR_T)
        f = cs.faces(self.NV, self.NR, False, False)
        a, b, c = outer.reshape(-1, 3)[f[len(f) // 2]]
        rad = a - bl.neck_center(a[1])
        if np.cross(b - a, c - a) @ rad < 0:
            f = f[:, ::-1]
        v, ff = bl.extrude(outer.reshape(-1, 3), f, inner.reshape(-1, 3))
        n = self.NV * self.NR
        zones = ["negro"] * n + ["rojo"] * n
        # ribete: por el borde de +X (de abajo arriba), el canto de arriba y el borde de −X (de arriba abajo)
        mid = self.point(self.R - COLLAR_T / 2)
        path = np.vstack([mid[0, 1:], mid[1:-1, -1], mid[-1, ::-1][:-1]])
        up = path - bl.neck_center(path[:, 1])
        up[:, 1] = 0
        circ = [(0.0016 * math.cos(x), 0.0016 * math.sin(x)) for x in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
        rib = tr.sweep(path, unit(up), circ)
        return (v, ff), zones, rib

    def frame(self, j, i):
        P = self.point(self.R)
        p = P[j, i]
        right = unit(P[min(j + 1, self.NV - 1), i] - P[max(j - 1, 0), i])
        up = unit(P[j, min(i + 1, self.NR - 1)] - P[j, max(i - 1, 0)])
        n = unit(np.cross(right, up))
        if n @ (p - bl.neck_center(p[1])) < 0:
            n = -n
        return p, n


def eyelets(col):
    out = []
    P = col.point(col.R)
    for j in (0, col.NV - 1):
        arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, -1], axis=0), axis=1))]
        jj = int(np.argmin(np.abs(arc - 0.012))) if j == 0 else int(np.argmin(np.abs(arc[-1] - arc - 0.012)))
        H = col.Y[jj, -1] - col.Y[jj, 0]
        ii = int(np.argmin(np.abs(col.u * H - (H - 0.012))))
        p, n = col.frame(jj, ii)
        prof = [(0.002, -0.0004), (0.0045, -0.0004), (0.0045, 0.0007), (0.0038, 0.0012), (0.0025, 0.0012),
                (0.002, 0.0007)]
        out.append((cs.lathe(prof, p, n, 24), "metal", p))
        out.append((cs.lathe([(1e-4, -0.0002), (0.0021, -0.0002), (0.0021, 0.0002), (1e-4, 0.0002)], p, n, 16),
                    "rojo", p))
    return out


# ---------------- 4.6 capucha ----------------
def hood(col, O, F):
    m, rows = 64, 15
    v0 = np.linspace(0.12, 0.88, m)                                  # parte de atrás del cuello
    P = col.point(col.R)
    base = np.array([np.interp(v0, col.v, P[:, 2, k]) for k in range(3)]).T
    out = base - bl.neck_center(base[:, 1])
    out[:, 1] = 0
    out = unit(out)
    back = np.clip(-out[:, 2], 0, 1) ** 1.3
    side = np.abs(out[:, 0])
    rings = []
    y0 = base[:, 1]
    for k in range(rows):
        t = k / (rows - 1)
        h = (0.030 + 0.045 * back) * math.sin(math.pi * min(t / 0.55, 1) / 2)
        w = (0.030 + 0.080 * back + 0.020 * side) * math.sin(math.pi * t / 2)
        drop = ((y0 + 0.06 * back - HOOD_LOW) * back + 0.02) * max(0, (t - 0.40) / 0.60) ** 1.4
        rings.append(base + out * w[:, None] + np.c_[np.zeros(m), h - drop, np.zeros(m)])
    outer = np.stack(rings)
    kd = cKDTree(O)
    nrmO = tr.vertex_normals(O, F)
    flat = outer.reshape(-1, 3)
    for _ in range(30):                                              # sobre la espalda, sin tocarla
        d, i = kd.query(flat - 0 * flat)
        hgt = ((flat - O[i]) * nrmO[i]).sum(1)
        need = HOOD_CLEAR + HOOD_THICK - hgt
        if need.max() <= 0:
            break
        flat = flat + nrmO[i] * np.maximum(need, 0)[:, None] * 0.7
    outer = flat.reshape(outer.shape)
    for _ in range(3):
        outer[1:-1] = 0.5 * outer[1:-1] + 0.25 * (outer[:-2] + outer[2:])
    fg = cs.faces(rows, m, False, False)
    nrm = sud.vertex_normals(outer.reshape(-1, 3), fg)
    if np.einsum("ij,ij->", nrm, outer.reshape(-1, 3) - [0, 1.35, bl.ZC]) < 0:
        nrm = -nrm
    inner = outer - (nrm * HOOD_THICK).reshape(outer.shape)
    hv, hf = bt.grid_slab(outer, inner)
    zones = ["negro"] * (rows * m) + ["rojo"] * (len(hv) - rows * m)
    print("MEDIDA capucha: baja hasta y = %.3f" % outer[..., 1].min())
    return (hv, hf), zones


# ---------------- 4.7–4.11 cremalleras ----------------
def zipper(p, n, w=ZIP_W, h=ZIP_H, tooth=TOOTH):
    """Cinta de la cremallera y dientes encima, cada `tooth`."""
    keep = np.r_[True, np.linalg.norm(np.diff(p, axis=0), axis=1) > 5e-4]
    p, n = p[keep], unit(n[keep])
    tape = tr.sweep(p + n * 0.0003, n, tr.rect(0, 0.0006, w / 2))
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    out = [tape]
    tg = unit(np.gradient(p, axis=0))
    for x in np.arange(tooth / 2, s[-1] - tooth / 4, tooth):
        k = np.searchsorted(s, x)
        k = min(max(k, 1), len(p) - 1)
        c = p[k] + n[k] * 0.0009
        a, b = c - tg[k] * tooth * 0.3, c + tg[k] * tooth * 0.3
        out.append(bl.box(a, b, np.cross(n[k], tg[k]), w * 0.8, h - 0.0006))
    return out


def merge(parts):
    V, F, base = [], [], 0
    for v, f in parts:
        V.append(v); F.append(np.asarray(f) + base); base += len(v)
    return np.vstack(V), np.concatenate(F)


def surface_rays(T, o, d):
    s = rays(T, o, d)
    ok = np.isfinite(s)
    p = o[ok] + d[ok] * s[ok, None]
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    fn = unit(np.cross(e1, e2))
    cen = T.mean(1)
    k = cKDTree(cen).query(p)[1]
    n = fn[k] * np.sign((fn[k] * -d[ok]).sum(1))[:, None]
    return p, n, ok


def front_zippers(O, F, loop):
    out, cursor = [], None
    nrm = tr.vertex_normals(O, F)
    for s in (1, -1):
        p = O[loop]
        hw = np.interp(p[:, 1], *zip(*OPEN_HW))
        m = (np.abs(np.abs(p[:, 0]) - hw) < 0.004) & (p[:, 2] > 0.02) & (np.sign(p[:, 0]) == s) & \
            (p[:, 1] > HEM_FRONT + 0.004) & (p[:, 1] < 1.395)
        idx = loop[m]
        idx = idx[np.argsort(-O[idx, 1])]
        pts, nn = O[idx].copy(), nrm[idx].copy()
        pts = pts + np.array([s, 0, 0]) * (ZIP_W / 2 - 0.001)
        pts, nn = bl.ta.smooth_line(pts, nn, 6)
        out += zipper(pts, nn)
        if s == 1:
            k = int(np.argmin(np.abs(pts[:, 1] - (HEM_FRONT + 0.013))))
            cursor = (pts[k], nn[k])
    return out, cursor


def slider(c, n, down, body=(0.010, 0.014, 0.005), tab=(0.012, 0.032, 0.002), hole=(0.005, 0.010)):
    """Cursor (caja) y tirador colgante con agujero arriba, unidos por un eje."""
    right = unit(np.cross(down, n))
    up = -down
    c0 = c + n * (body[2] / 2 + 0.0008)
    parts = [bl.box(c0 - up * body[1] / 2, c0 + up * body[1] / 2, right, body[0], body[2])]
    pin = c0 + n * (body[2] / 2 + 0.0012) - up * (body[1] / 2 - 0.002)
    parts.append(bl.lathe_cyl(pin, right, 0.0012, body[0] * 0.8))
    top = pin - up * 0.0005
    hx = tab[0] / 2 - 0.0015
    hy = (hole[1] + 0.003) / 2
    cf = top - up * hy + n * 0.0012
    rr = bl.round_rect(hx, hy, 0.0012)
    path = cf + rr[:, :1] * right + rr[:, 1:] * up
    sq = bl.round_rect(0.0015, tab[2] / 2, 0.0004, 3)
    parts.append(bl.closed_tube(path, np.tile(n, (len(path), 1)), sq))
    a = cf - up * hy
    parts.append(bl.box(a, a - up * (tab[1] - 2 * hy), right, tab[0], tab[2]))
    return parts


def back_zipper(O, F, y_top):
    ys = np.arange(HEM_BACK + 0.004, y_top, 0.003)
    o = np.c_[np.zeros(len(ys)), ys, np.full(len(ys), -0.4)]
    p, n, _ = surface_rays(O[F], o, np.tile([0, 0, 1.0], (len(ys), 1)))
    return zipper(p, n)


def cuff_zipper(side, O, F, u, arm_side, cuff_v, cuff_f):
    s = sud.SIDES[side]
    cm = (u > 0.5) & (arm_side == s)
    T = np.concatenate([O[F[cm[F].all(1)]], cuff_v[cuff_f]])
    a = math.radians(-150)
    ts = np.linspace(1.72, CUFF[1] - 0.004, 40)
    c, e1, e2 = axis_at(side, ts)
    d = math.cos(a) * e1 + math.sin(a) * e2
    s_ = rays(T, c, d, first=False)
    ok = np.isfinite(s_)
    p = c[ok] + d[ok] * s_[ok, None]
    n = d[ok]
    p, n = bl.ta.smooth_line(p, n, 4)
    parts = zipper(p, n, 0.004, 0.0015)
    down = unit(p[-1] - p[-5])
    sl = slider(p[-3], n[-3], down, (0.006, 0.010, 0.004), (0.007, 0.020, 0.0015), (0.003, 0.006))
    return parts, sl, p[-3]


def pocket(O, F, s):
    (x0, y0), (x1, y1) = POCKET
    xs, ys = np.linspace(s * x0, s * x1, 30), np.linspace(y0, y1, 30)
    o = np.c_[xs, ys, np.full(30, 0.5)]
    p, n, _ = surface_rays(O[F], o, np.tile([0, 0, -1.0], (30, 1)))
    tg = unit(np.gradient(p, axis=0))
    side = unit(np.cross(n, tg))
    lips = [tr.sweep(p + side * k * 0.0035 + n * 0.0002, n, tr.rect(0, 0.0015, 0.002)) for k in (-1, 1)]
    return lips, zipper(p, n, 0.003, 0.0012, 0.003)


# ---------------- 4.12 cintas ----------------
def straps(O, F):
    out = []
    Tin = O[F]
    for s in (1, -1):
        x = s * STRAP_X
        o = np.array([[x, 1.12, 0.5]])
        p, n, ok = surface_rays(Tin, o, np.array([[0, 0, -1.0]]))
        ys = np.arange(1.13, 1.0, -0.002)
        zz = []
        for y in ys:
            pp, _, okk = surface_rays(Tin, np.array([[x, y, 0.5]]), np.array([[0, 0, -1.0]]))
            zz.append(pp[0, 2] if okk[0] and pp[0, 2] > bl.ZC else np.nan)
        zz = np.array(zz)
        hem_y = ys[np.isfinite(zz)].min()
        z_in = np.nanmin(zz[np.isfinite(zz)][-6:]) - THICK - 0.0015 - STRAP_T
        yb = np.linspace(hem_y - STRAP_HANG, hem_y + STRAP_IN, 30)
        skin_z = []
        for y in yb:
            m = (np.abs(P0[:, 0] - x) < STRAP_W / 2 + 0.004) & (np.abs(P0[:, 1] - y) < 0.006) & (P0[:, 2] > 0) & NOHEAD
            skin_z.append(P0[m, 2].max() if m.any() else 0)
        z = max(z_in, max(skin_z) + 0.003 + STRAP_T)
        pts = np.c_[np.full(30, x), yb[::-1], np.full(30, z)]
        nn = np.tile([0, 0, 1.0], (30, 1))
        out.append((tr.sweep(pts, nn, tr.rect(-STRAP_T, 0, STRAP_W / 2)), pts[0]))
        print("MEDIDA cinta: bajo de la tela y = %.3f; cinta en z = %.3f (piel máx %.3f, forro %.3f)" % (
            hem_y, z, max(skin_z), z_in))
    return out


# ---------------- pesos y montaje ----------------
def cloth_weights(O, F, si, sw, t, u):
    D = bl.dense(si, sw)
    adj, deg = sud.laplacian(F, len(O))
    shoulder = (O[:, 1] > 1.22) & (np.abs(O[:, 0]) > 0.09) & ((u < 0.98) | (t < 0.25))
    elbow = (u > 0.5) & (t > 0.80) & (t < 1.20)
    for region, it in ((shoulder, 15), (elbow, 8)):
        for _ in range(it):
            D[region] = ((adj @ D) / deg[:, None])[region]
    return D


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    O, F, loops, q, si, sw = body_sheet()
    O, t, side, u = shape_sleeves(O, F, loops, q)
    Dc = cloth_weights(O, F, si, sw, t, u)
    v, f, src = tr.thick_sheet(O, F, THICK)
    n = len(O)
    zc = np.array(["negro"] * len(v), object)
    zc[n:2 * n] = "rojo"
    parts = []
    for z in ("negro", "rojo"):
        keep = np.where(zc == z)[0]
        fm = (zc[f] == z).all(1)
        remap = -np.ones(len(v), int); remap[keep] = np.arange(len(keep))
        if z == "negro":                                                # los cantos (mezcla), negros
            fm = ~(zc[f] == "rojo").all(1)
            keep = np.unique(f[fm]); remap = -np.ones(len(v), int); remap[keep] = np.arange(len(keep))
        parts.append(((v[keep], remap[f[fm]]), z, si[src[keep]], sw[src[keep]], Dc[src[keep]]))
    hq = bk.on_skin(v[n:2 * n])
    print("MEDIDA forro a la piel: mín %.1f mm (tronco), brazos aparte" % (
        (((v[n:2 * n] - hq[0]) * hq[3]).sum(1))[u < 0.5].min() * 1000))
    main_loop = max(loops, key=len)
    lip = lining_lip(O, F, main_loop)
    parts.append((lip, "rojo", *bl.follow(lip[0], TORSO_MASK)))
    cuffs = {}
    for name, s in sud.SIDES.items():
        band, roll, R, ts = cuff(name, O, F, u, side)
        cuffs[name] = band
        for g, z in ((band, "negro"), (roll, "rojo")):
            a_si, a_sw = sud.nearest_skin(g[0], 8, arm_mask(s))
            parts.append((g, z, a_si, a_sw, bl.dense(a_si, a_sw)))
        zp, sl, anchor = cuff_zipper(name, O, F, u, side, *band)
        for g in zp:
            parts.append((g, "metal", *bl.follow(g[0], arm_mask(s))))
        for g in sl:
            parts.append((g, "metal", *bl.rigid(g[0], arm_mask(s), anchor)))
    col = OpenCollar(O, loops)
    cm, czones, rib = col.mesh()
    csi, csw, cD = bl.follow(cm[0], NECK_MASK)
    for z in ("negro", "rojo"):
        zz = np.array(czones + ["negro"] * (len(cm[0]) - len(czones)))
        fm = (zz[cm[1]] == z).all(1) if z == "rojo" else ~(zz[cm[1]] == "rojo").all(1)
        keep = np.unique(cm[1][fm]); remap = -np.ones(len(cm[0]), int); remap[keep] = np.arange(len(keep))
        parts.append(((cm[0][keep], remap[cm[1][fm]]), z, csi[keep], csw[keep], cD[keep]))
    parts.append((rib, "negro", *bl.follow(rib[0], NECK_MASK)))
    for g, z, p in eyelets(col):
        parts.append((g, z, *bl.rigid(g[0], NECK_MASK, p)))
    (hv, hf), hz = hood(col, O, F)
    hsi, hsw, hD = bl.follow(hv, UPPER)
    adjh, degh = sud.laplacian(hf, len(hv))
    for _ in range(10):
        hD = (adjh @ hD) / degh[:, None]
    hz = np.array(hz)
    for z in ("negro", "rojo"):
        fm = (hz[hf] == z).all(1) if z == "rojo" else ~(hz[hf] == "rojo").all(1)
        keep = np.unique(hf[fm]); remap = -np.ones(len(hv), int); remap[keep] = np.arange(len(keep))
        parts.append(((hv[keep], remap[hf[fm]]), z, hsi[keep], hsw[keep], hD[keep]))
    zp, (cp, cn) = front_zippers(O, F, main_loop)
    for g in zp:
        parts.append((g, "metal", *bl.follow(g[0], TORSO_MASK)))
    for g in slider(cp, cn, np.array([0, -1.0, 0])):
        parts.append((g, "metal", *bl.rigid(g[0], TORSO_MASK, cp)))
    hood_low = hv[:, 1].min()
    for g in back_zipper(O, F, hood_low + 0.01):
        parts.append((g, "metal", *bl.follow(g[0], TORSO_MASK)))
    for s in (1, -1):
        lips, zp = pocket(O, F, s)
        for g in lips:
            parts.append((g, "negro", *bl.follow(g[0], TORSO_MASK)))
        for g in zp:
            parts.append((g, "metal", *bl.follow(g[0], TORSO_MASK)))
    hang = []
    for g, top in straps(O, F):
        parts.append((g, "cintas", *bl.rigid(g[0], TORSO_MASK, top)))
        hang.append(np.asarray(g[0], float))
    kd = cKDTree(P0[bl.NOHEAD])
    for k, ((pv, _), z, *_r) in enumerate(parts):
        if not np.isfinite(pv).all():
            print("AVISO pieza %d (%s) con NaN" % (k, z))
        dd = kd.query(pv)[0].min()
        if dd < 0.006:
            print("AVISO pieza %d (%s): a %.1f mm de la piel, en %s" % (k, z, dd * 1000, np.round(pv[kd.query(pv)[0].argmin()], 3)))
    sha, mapa_info, V = bl.write(parts)
    d = cKDTree(P0[bl.NOHEAD]).query(V)[0]
    print("MEDIDA todo a la piel (vértices): mín %.1f mm" % (d.min() * 1000))
    cards = [tr.card(PID, "Chaqueta negra con forro rojo", sha, [0.08, 0.08, 0.08], "ropa", "ropa_exterior",
                     mapa=mapa_info)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_chaqueta_negra",
            "nombre": "Chaqueta negra (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    import fisica_pack                                                       # D6d: una cadena por cinta
    for s in (1, -1):
        p = np.vstack([h for h in hang if np.sign(h[:, 0].mean()) == s])
        cards[0].setdefault("fisica", []).append(
            fisica_pack.colgante(p, p[p[:, 1].argmax()], p[p[:, 1].argmin()], "Hips", 0.02))
    fisica_pack.holgada(cards[0], OUT, "bajo")                                # D30: el bajo se mueve (sin las cintas)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
