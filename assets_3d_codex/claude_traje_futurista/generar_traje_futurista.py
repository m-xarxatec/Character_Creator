"""Traje futurista azul de cuerpo entero (ficha: planos/fichas/traje_futurista.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_traje_futurista.py
Escribe godot/packs/claude_traje_futurista/ (traje_futurista.glb + .mapa, ranura «ropa_torso», cubre «ropa_piernas»).
Una sola pieza. Generador de maillots (claude_bodysuits/cortes.py): la piel recortada de las muñecas, el cuello y los
tobillos, ceñida, de una cara. Los paneles oscuros son la misma tela cortada por su línea (zonas.py). Encima: cuello
alto, puños acampanados, costuras en relieve, placa del pecho (izquierda), emblema de la espalda y rombo del puño izquierdo.
Las normales de la tela son las de la piel (lisas): los triángulos de la pierna son grandes y, divididos, se notarían.
Zonas (COLOR_0): (0,0,0) azul claro; r paneles; g costuras; b rosa; (1,0,1) luz.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_bodysuits", "claude_armadura_modular", "claude_cargo"):
    sys.path.insert(0, str(HERE.parent / d))
import cortes as ct
import generar_cargo as cg
import generar_top_arnes as ta
import zonas

sud, tr, bk, P0, F0, eva = ct.sud, ct.tr, ct.bk, ct.P0, ct.F0, cg.eva
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_traje_futurista"
PID, NAME = "traje_futurista", "Traje futurista azul"
ZONES = {"clara": (0, 0, 0, 1), "paneles": (1, 0, 0, 1), "costuras": (0, 1, 0, 1), "rosa": (0, 0, 1, 1),
         "luz": (1, 0, 1, 1)}
SLEEVE_T, LEG_T = 1.57, 1.93
# canesú, costados y triángulos: media anchura del panel claro de delante (y, m)
WF = [(0.770, 0.000), (0.800, 0.015), (0.880, 0.045), (0.950, 0.075), (1.000, 0.088), (1.050, 0.082), (1.120, 0.095),
      (1.220, 0.115), (1.300, 0.100), (1.360, 0.080), (1.410, 0.045)]
# franja clara de la cadera: borde de dentro y de fuera (y, |x|)
HIP_IN = [(0.80, 0.052), (0.82, 0.062), (0.86, 0.078), (0.90, 0.090), (0.96, 0.095), (1.02, 0.105)]
HIP_OUT = [(0.82, 0.230), (0.86, 0.175), (0.90, 0.150), (0.96, 0.131), (1.02, 0.105)]
SIDE_PHI = [(0.88, 96.0), (0.95, 105.0), (1.05, 115.0)]                       # hasta dónde llega el costado por detrás
BACK_LOW = [(0.0, 1.080), (0.050, 1.040), (0.090, 0.990), (0.115, 0.950), (0.135, 0.880)]   # |x|, y: borde de abajo
ARMHOLE_T, ARMHOLE_GAP = 0.06, 0.012            # costura de la sisa y tira clara por dentro de ella
# bandas de las piernas: (t, centro, media anchura en grados)
BAND_F = [(-0.10, 160, 35), (0.05, 160, 35), (0.40, 135, 38), (0.75, 100, 45), (1.00, 75, 45), (1.20, 70, 25),
          (1.27, 70, 10), (1.30, 70, 0)]
BAND_B = [(-0.15, -2, 18), (0.00, -10, 20), (0.30, -70, 30), (0.70, -110, 40), (1.00, -120, 50), (1.30, -125, 35),
          (1.42, -125, 10), (1.45, -125, 0)]
JOIN_F, JOIN_B, JOIN_H = 0.820, 0.885, 0.060     # el campo del tronco pasa al de la pierna (delante, detrás)
# cuello
NECK_Z, NECK_COLS, NECK_ROWS = 0.025, 56, 8
NECK_BOT = [(0, 1.393), (60, 1.403), (100, 1.416), (125, 1.418), (180, 1.405)]
NECK_TOP_B, NECK_TOP_F = 1.500, 1.440
NECK_OFF, NECK_TH, HEAD_GAP = 0.004, 0.002, 0.008
# puños
CUFF_T0, CUFF_STEP, CUFF_T1 = 1.55, 1.74, 1.97
CUFF_PEAK, CUFF_PEAK_DEG = 0.07, 30.0
CUFF_COLS = 44
SEAM_HW, SEAM_H = 0.0008, 0.0007
LINE_TOL = 0.0005                              # la línea de un panel se aparta como mucho esto de la curva
MIN_MOVE = 0.0005
FORMAS_PROPIAS = ()
unit = cg.unit
smooth = cg.smooth


def table(x, tab):
    return np.interp(x, [p[0] for p in tab], [p[1] for p in tab])


# ---------------- rayos ----------------
def cast(o, d, T, last=False):
    """Primer (o último) corte de cada rayo con los triángulos T; nan si no corta."""
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    out = np.full(len(o), np.nan)
    for k in range(len(o)):
        pv = np.cross(d[k], e2)
        det = (e1 * pv).sum(1)
        inv = 1 / np.where(np.abs(det) > 1e-14, det, np.inf)
        r = o[k] - T[:, 0]
        u = (r * pv).sum(1) * inv
        q = np.cross(r, e1)
        v = (q @ d[k]) * inv
        t = (q * e2).sum(1) * inv
        ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0) & (inv != 0)
        if ok.any():
            out[k] = t[ok].max() if last else t[ok].min()
    return out


def fill(r):
    """Rellena los rayos sin corte alrededor de un anillo (última dimensión)."""
    k = np.arange(len(r))
    ok = ~np.isnan(r)
    return np.interp(k, np.r_[k[ok] - len(r), k[ok], k[ok] + len(r)], np.tile(r[ok], 3))


# ---------------- ejes del brazo ----------------
def arm_seg(side, low):
    a = sud.ARM[side]
    p0, p1 = (a["lower"], a["hand"]) if low else (a["upper"], a["lower"])
    L = np.linalg.norm(p1 - p0)
    d = (p1 - p0) / L
    e1 = np.array([sud.SIDES[side], 1.0, 0])
    e1 = unit(e1 - d * (e1 @ d))
    e2 = np.cross(d, e1)
    return p0, d, L, e1, e2 * np.sign(e2[2])


def arm_dirs(side, low, ang):
    _, _, _, e1, e2 = arm_seg(side, low)
    return np.cos(ang)[:, None] * e1 + np.sin(ang)[:, None] * e2


# ---------------- paneles ----------------
def armhole_field(p, arm_w):
    """> 0 en la manga (clara): pasada la línea de la sisa."""
    out = np.full(len(p), -1.0)
    for side, s in sud.SIDES.items():
        m = p[:, 0] * s > 0
        p0, d, L, e1, _ = arm_seg(side, False)
        rel = p[m] - p0
        out[m] = np.minimum(rel @ d - (ARMHOLE_T * L - ARMHOLE_GAP),
                            np.maximum(rel @ e1 + 0.058, (arm_w[m] - 0.6) * 0.1))
    return out


def band_field(t, b, tab):
    tt, c, h = np.array(tab, float).T
    da = np.abs((b - np.interp(t, tt, c) + 180) % 360 - 180)
    return np.minimum(np.interp(t, tt, h, left=h[0], right=-20) - da, (tt[-1] - t) * 600) * 0.0012


def panel_field(p, arm_w):
    """> 0 en los paneles oscuros (metros, más o menos)."""
    x, y, phi = np.abs(p[:, 0]), p[:, 1], ta.phi_of(p)
    centre = x - table(y, WF)
    hip = np.maximum(table(y, HIP_IN) - x, x - table(y, HIP_OUT))            # > 0 fuera de la franja clara
    hip = np.where(y > 1.02, np.maximum(hip, np.hypot(x - 0.105, y - 1.02)), hip)
    front = np.minimum(centre, hip)
    back = np.maximum(y - table(x, BACK_LOW), (table(y, SIDE_PHI) - phi) * 0.0025)
    w = smooth((90 - phi) / 16 + 0.5)
    torso = front * w + back * (1 - w)
    t, _, _, _, th = cg.leg_frame(p)
    b = np.degrees(th)
    ff = band_field(t, b, BAND_F)
    ff = np.where((y > 0.76) & (p[:, 2] > 0.0), np.minimum(ff, centre), ff)  # el panel claro acaba en punta
    legs = np.maximum(ff, band_field(t, b, BAND_B))
    s = smooth((JOIN_F * w + JOIN_B * (1 - w) - y) / JOIN_H + 0.5)
    f = legs * s + torso * (1 - s)
    return np.minimum(f, -armhole_field(p, arm_w))


def neck_bot(p):
    return table(np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - NECK_Z)), NECK_BOT)


def leg_cut(V):
    t = cg.leg_frame(V[:, :3])[0]
    return np.where(((V[:, 3] > 0.5) | (V[:, 1] < 0.4)) & (np.maximum(V[:, 4], V[:, 5]) < 0.5), t - LEG_T, -1.0)


def cut_skin(cuts, y_range, refine=1):      # refine: solo por la firma de ct.cut_skin
    """Como ct.cut_skin, pero afina donde pasan las líneas de panel (la piel de la pierna es muy gruesa)."""
    field = lambda V: np.max([c(V) for c in cuts], 0)
    panel = lambda V: panel_field(V[:, :3], np.maximum(V[:, 4], V[:, 5]))
    V = ct.skin_attrs()
    keep = (P0[:, 1] > y_range[0]) & (P0[:, 1] < y_range[1]) & ~sud.hand_like & (sud.main_bone != "Head")
    F = F0[keep[F0].all(1)]
    F = F[field(V)[F].min(1) < 0.03]
    V, F = bk._compact(V, F)
    V, F = ct.refine_near(V, F, cuts[-1], 0.015)   # solo el tobillo: los otros bordes quedan tapados
    for k in range(4):
        e = np.max([np.linalg.norm(V[F[:, i], :3] - V[F[:, j], :3], axis=1) for i, j in ((0, 1), (1, 2), (2, 0))], 0)
        ff = panel(V)[F]
        mid = np.stack([panel((V[F[:, i]] + V[F[:, j]]) / 2) for i, j in ((0, 1), (1, 2), (2, 0))], 1)
        dev = np.abs(mid - (ff + np.roll(ff, -1, 1)) / 2).max(1)               # la línea se curva dentro del triángulo
        al = np.c_[ff, mid]
        cross = (al.min(1) < 0) & (al.max(1) > 0)
        big = cross & ((e > 0.016) | ((dev > LINE_TOL) & (e > 0.004)))
        V, F = split_marked(V, F, big | ((e > 0.030) & (k == 0)))
    V, F = tr.clip(V, F, field(V))
    V, F = tr.largest_part(V, F)
    V, F = bk._compact(V[:, :3], F)
    loops = sud.boundary_loops(F)
    for _ in range(bk.EDGE_IT):
        for lp in loops:
            V[lp] = bk.on_skin(0.5 * V[lp] + 0.25 * (np.roll(V[lp], 1, 0) + np.roll(V[lp], -1, 0)))[0]
    return V, F, loops


def split_marked(V, F, red):
    """Divide en 4 las caras de red y en 2 sus vecinas (como ct.refine_near, pero con las caras ya elegidas)."""
    E = np.sort(np.stack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]], 1), 2)
    ue, inv = np.unique(E.reshape(-1, 2), axis=0, return_inverse=True)
    inv = inv.reshape(-1, 3)
    red = red.copy()
    while True:
        split = np.zeros(len(ue), bool)
        split[inv[red].ravel()] = True
        cnt = split[inv].sum(1)
        grow = ~red & (cnt >= 2)
        if not grow.any():
            break
        red |= grow
    mid = -np.ones(len(ue), int)
    mid[split] = len(V) + np.arange(split.sum())
    V = np.concatenate([V, (V[ue[split, 0]] + V[ue[split, 1]]) / 2])
    m = mid[inv]
    a, b, c = F.T
    r, g = red, ~red & (cnt == 1)
    out = [F[~red & (cnt == 0)],
           np.stack([a[r], m[r, 0], m[r, 2]], 1), np.stack([m[r, 0], b[r], m[r, 1]], 1),
           np.stack([m[r, 2], m[r, 1], c[r]], 1), np.stack([m[r, 0], m[r, 1], m[r, 2]], 1)]
    for k, (t1, t2) in enumerate([((0, 3, 2), (3, 1, 2)), ((0, 1, 3), (0, 3, 2)), ((0, 1, 3), (3, 1, 2))]):
        gk = g & (m[:, k] >= 0)
        cols = np.stack([a[gk], b[gk], c[gk], m[gk, k]], 1)
        out += [cols[:, list(t1)], cols[:, list(t2)]]
    return V, np.concatenate(out)


# ---------------- tela ----------------
def suit():
    neck = lambda V: np.where(V[:, 1] > 1.36, V[:, 1] - neck_bot(V) - 0.010, -1.0)
    ct.cut_skin = cut_skin
    cuts = [neck, ct.sleeve("Left", SLEEVE_T), ct.sleeve("Right", SLEEVE_T), leg_cut]
    O, F, loops, si, sw = ct.sheet(cuts, y_range=(0.04, 1.52))
    O = clear_faces(O, F, loops)
    f = panel_field(O, (sud.arm_w[si] * sw).sum(1))
    F2, new, dark = zonas.split(F, f)
    v = zonas.lerp(O, new)
    i, w = zonas.lerp_skin(si, sw, new)
    Z = np.where(dark[:, None], np.array(ZONES["paneles"], float), np.array(ZONES["clara"], float))
    N = bk.normal_at(bk.SKIN_N, i, w)
    return (O, F, loops, si, sw), (v, F2, Z, i, w, N)


def clear_faces(O, F, loops, gap=0.0014, it=8):
    """Saca de la piel las caras grandes: sus vértices están separados, pero el centro o un lado podía meterse."""
    free = cKDTree(O[np.concatenate(loops)]).query(O)[0] > bk.EDGE_BAND
    F = F[free[F].all(1)]
    B = np.array([[1, 1, 1], [1, 1, 0], [0, 1, 1], [1, 0, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]], float)
    B /= B.sum(1, keepdims=True)
    for _ in range(it):
        p = np.einsum("bk,nkd->nbd", B, O[F])
        q, _, _, n = bk.on_skin(p.reshape(-1, 3))
        h = ((p.reshape(-1, 3) - q) * n).sum(1).reshape(p.shape[:2])
        n = n.reshape(p.shape)
        j = h.argmin(1)
        r = np.arange(len(F))
        need = np.maximum(gap - h[r, j], 0)
        move = np.zeros_like(O)
        for c in range(3):
            m = n[r, j] * need[:, None]
            big = np.linalg.norm(m, axis=1) > np.linalg.norm(move[F[:, c]], axis=1)
            move[F[big, c]] = m[big]
        O = O + move
    return O


class Cloth:
    """La tela para apoyar el relieve: rayos (delante, detrás, desde un eje) y anclas del triángulo de debajo."""
    def __init__(self, O, F, si, sw):
        self.O, self.F, self.si, self.sw = O, F, si, sw
        self.N = bk.normal_at(bk.SKIN_N, si, sw)
        arm = (sud.arm_w[si] * sw).sum(1)
        fa = arm[F].mean(1)
        self.arm_t = O[F[fa > 0.05]]
        self.torso_t = O[F[(fa < 0.5) & (O[F][:, :, 1].min(1) > 0.7)]]
        self.kd = cKDTree(O[F].mean(1))

    def near(self, p, k=24):
        """Triángulo de la tela más cercano a cada punto y sus coordenadas."""
        c = self.kd.query(p, k=k)[1]
        T = self.O[self.F[c]]
        e1, e2, r = T[:, :, 1] - T[:, :, 0], T[:, :, 2] - T[:, :, 0], p[:, None] - T[:, :, 0]
        d11, d12, d22 = (e1 * e1).sum(-1), (e1 * e2).sum(-1), (e2 * e2).sum(-1)
        r1, r2 = (r * e1).sum(-1), (r * e2).sum(-1)
        den = np.maximum(d11 * d22 - d12 ** 2, 1e-20)
        v, w = (d22 * r1 - d12 * r2) / den, (d11 * r2 - d12 * r1) / den
        b = np.clip(np.stack([1 - v - w, v, w], -1), 0, None)
        b /= b.sum(-1, keepdims=True)
        q = (T * b[..., None]).sum(2)
        j = np.linalg.norm(p[:, None] - q, axis=-1).argmin(1)
        r = np.arange(len(p))
        return self.F[c[r, j]], b[r, j], q[r, j]

    def normal(self, p):
        f, b, _ = self.near(p)
        return unit((self.N[f] * b[..., None]).sum(1))

    def anchors(self, p):
        """Las de la tela de debajo (media de los 3 vértices del triángulo, las 8 de más peso)."""
        f, b, _ = self.near(p)
        ids, w = self.si[f].reshape(len(p), -1), (self.sw[f] * b[..., None]).reshape(len(p), -1)
        I, W = np.zeros((len(p), 8), int), np.zeros((len(p), 8))
        for k in range(len(p)):
            u, inv = np.unique(ids[k], return_inverse=True)
            s = np.bincount(inv.ravel(), w[k])
            top = np.argsort(-s)[:8]
            I[k, :len(top)], W[k, :len(top)] = u[top], s[top]
        return I, W / W.sum(1, keepdims=True)

    def flat(self, xy, s):
        """Puntos de la tela en (x, y), delante (s = 1) o detrás (−1), y su normal."""
        xy = np.asarray(xy, float)
        o = np.c_[xy, np.full(len(xy), 0.02)]
        t = cast(o, np.tile([0, 0, float(s)], (len(xy), 1)), self.torso_t, True)
        assert not np.isnan(t).any(), "rayo sin tela"
        p = o + np.outer(t, [0, 0, float(s)])
        return p, self.normal(p)

    def around(self, side, low, t, ang):
        """Puntos de la tela del brazo en (t del tramo, ángulo) y su normal."""
        p0, d, L, _, _ = arm_seg(side, low)
        u = arm_dirs(side, low, ang)
        c = p0 + np.outer(np.asarray(t) * L, d)
        near = self.arm_t[np.abs((self.arm_t.mean(1) - p0) @ d - np.mean(t) * L) < 0.05]
        r = cast(c, u, near)
        ok = ~np.isnan(r)
        r = np.interp(ang, ang[ok], r[ok])
        p = c + u * r[:, None]
        return p, self.normal(p)


# ---------------- cuello alto ----------------
NECK_T = P0[F0[((sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 1.34) & (P0[:, 1] < 1.56))[F0].all(1)]]
HEAD_KD = cKDTree(P0[sud.main_bone == "Head"])


def neck_r(a, y):
    d = np.c_[np.sin(a), np.zeros_like(a), np.cos(a)]
    return fill(cast(np.c_[np.zeros_like(a), y, np.full_like(a, NECK_Z)], d, NECK_T))


def collar():
    a = np.linspace(-math.pi, math.pi, NECK_COLS, endpoint=False)
    d = np.c_[np.sin(a), np.zeros_like(a), np.cos(a)]
    bot = table(np.degrees(np.abs(a)), NECK_BOT)
    want = NECK_TOP_F + (NECK_TOP_B - NECK_TOP_F) * (0.5 - 0.5 * np.cos(a))
    top = bot + 0.010                              # sube hasta donde la piel se abre (mandíbula) o la cabeza está cerca
    r_prev, alive = neck_r(a, top), np.ones(len(a), bool)
    for _ in range(90):
        y = top + 0.001
        r = neck_r(a, y)
        p = np.c_[d[:, 0] * (r + NECK_OFF + NECK_TH), y, NECK_Z + d[:, 2] * (r + NECK_OFF + NECK_TH)]
        alive &= (y <= want) & (np.abs(r - r_prev) < 0.004) & (HEAD_KD.query(p)[0] > HEAD_GAP + 0.001)
        top = np.where(alive, y, top)
        r_prev = np.where(alive, r, r_prev)
    for _ in range(30):                            # borde liso, sin subir de lo que cabe
        top = np.minimum(top, 0.5 * top + 0.25 * (np.roll(top, 1) + np.roll(top, -1)))
    top = np.minimum(top, (top + top[(-np.arange(len(a))) % len(a)]) / 2)     # simétrico
    u = np.linspace(0, 1, NECK_ROWS)
    Y = bot + np.outer(u, top - bot)
    R = np.array([neck_r(a, y) for y in Y])
    raw = R.copy()
    for _ in range(6):
        R = 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1))
        R[1:-1] = 0.5 * R[1:-1] + 0.25 * (R[:-2] + R[2:])
        R = np.maximum(R, raw)
    ramp = smooth(u / 0.3)[:, None]
    out = R + 0.0030 + (NECK_OFF + NECK_TH - 0.0030) * ramp
    rows = [(out[j], Y[j]) for j in range(NECK_ROWS)]
    rt, yt = R[-1], Y[-1]
    h = NECK_TH / 2
    for g in (45, 90, 135, 180):                   # canto redondeado
        g = math.radians(g)
        rows.append((rt + NECK_OFF + h + h * math.cos(g), yt + h * math.sin(g)))
    yi = np.maximum(yt - 0.020, bot + 0.002)
    rows.append((np.maximum(fill(neck_r(a, yi)), 0) + NECK_OFF, yi))
    v = np.vstack([np.c_[d[:, 0] * r, y, NECK_Z + d[:, 2] * r] for r, y in rows])
    f = tr.ring_faces(len(rows), NECK_COLS, False)
    first = (f < 2 * NECK_COLS).all(1)              # hacia fuera (todas las filas giran igual)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (fn[first] * (v[f[first]].mean(1) - [0, 0, NECK_Z]) * [1, 0, 1]).sum() < 0:
        f = f[:, ::-1]
    print("MEDIDA cuello: borde de %.3f (delante) a %.3f (detrás), a la cabeza mín %.1f mm" % (
        top[NECK_COLS // 2], top[0], 1000 * HEAD_KD.query(v)[0].min()))
    return v, f


# ---------------- puños ----------------
def arm_skin_t(side):
    m = (np.sign(P0[:, 0]) == sud.SIDES[side]) & ((sud.arm_w > 0.5) | sud.hand_like)
    p0, d, L, _, _ = arm_seg(side, True)
    T = P0[F0[m[F0].all(1)]]
    t = ((T - p0) @ d) / L
    return T[(t.min(1) > 0.3) & (t.max(1) < 1.25)]


def cuff_top(ang):
    return CUFF_T0 - CUFF_PEAK * np.clip(1 - np.abs(np.degrees(ang)) / CUFF_PEAK_DEG, 0, 1)


def cuff(side):
    """(v, f), radio de fuera en función de (t, ángulo)."""
    p0, d, L, _, _ = arm_seg(side, True)
    T = arm_skin_t(side)
    ang = np.linspace(-math.pi, math.pi, CUFF_COLS, endpoint=False)
    u = arm_dirs(side, True, ang)
    ts = np.linspace(1.44, 1.98, 28)
    R = np.array([fill(cast(p0 + np.outer(np.full(CUFF_COLS, (t - 1) * L), d), u, T)) for t in ts])
    raw = R.copy()
    for _ in range(6):                             # lisa y nunca por debajo de la piel
        R = 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1))
        R[1:-1] = 0.5 * R[1:-1] + 0.25 * (R[:-2] + R[2:])
        R = np.maximum(R, raw)
    skin = lambda t: np.array([np.interp(tk, ts, R[:, j]) for j, tk in enumerate(np.broadcast_to(t, (CUFF_COLS,)))])
    top = cuff_top(ang)
    rows = [(skin(top) + 0.0005, top), (skin(top) + 0.0062, top), (skin(top + 0.004) + 0.0070, top + 0.004)]
    for k in np.linspace(0.12, 1, 7):
        t = top + 0.004 + (CUFF_STEP - top - 0.004) * k
        rows.append((skin(t) + 0.0070, t))
    low = lambda t: np.interp(t, [CUFF_STEP, CUFF_T1], [0.0070 + 0.0015, 0.0140])
    rows.append((skin(CUFF_STEP + 0.001) + low(CUFF_STEP) - 0.0005, np.full(CUFF_COLS, CUFF_STEP + 0.001)))
    for t in np.linspace(CUFF_STEP + 0.005, CUFF_T1 - 0.006, 7):
        rows.append((skin(t) + low(t), np.full(CUFF_COLS, t)))
    h, rm = 0.0012, skin(CUFF_T1) + low(CUFF_T1)
    for g in (30, 60, 90, 120, 150, 180):          # boca con el canto redondeado
        g = math.radians(g)
        rows.append((rm - h + h * math.cos(g), np.full(CUFF_COLS, CUFF_T1 - 0.006 + h * math.sin(g) / L)))
    for t, off in ((1.92, 0.0095), (1.82, 0.0062), (1.73, 0.0042), (1.60, 0.0038)):      # por dentro, se ve por la boca
        rows.append((skin(t) + off, np.full(CUFF_COLS, t)))
    v = np.vstack([p0 + np.outer((t - 1) * L, d) + u * r[:, None] for r, t in rows])
    f = tr.ring_faces(len(rows), CUFF_COLS, False)
    first = ((f >= 3 * CUFF_COLS) & (f < 5 * CUFF_COLS)).all(1)
    cen = v[f[first]].mean(1) - p0
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (fn[first] * (cen - np.outer(cen @ d, d))).sum() < 0:
        f = f[:, ::-1]
    outer = lambda t, an: np.interp(an, ang, skin(t) + low(t), period=2 * math.pi)
    return (v, f), outer


# ---------------- costuras ----------------
def resample(p, step, closed=False):
    if closed:
        p = np.vstack([p, p[:1]])
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    q = np.linspace(0, s[-1], max(int(round(s[-1] / step)), 2) + 1)
    return np.stack([np.interp(q, s, p[:, k]) for k in range(p.shape[1])], 1)


def seam(p, n, closed=False):
    """Media caña sobre la tela; la base queda un poco hundida (sin hueco)."""
    q = n.copy()
    for _ in range(4):
        if closed:
            q = 0.5 * q + 0.25 * (np.roll(q, 1, 0) + np.roll(q, -1, 0))
        else:
            q[1:-1] = 0.5 * q[1:-1] + 0.25 * (q[:-2] + q[2:])
    q = unit(q)
    prof = [(-0.0004, -SEAM_HW), (SEAM_H * 0.75, -SEAM_HW * 0.75), (SEAM_H, 0), (SEAM_H * 0.75, SEAM_HW * 0.75),
            (-0.0004, SEAM_HW)]
    if closed:
        p, q = np.vstack([p, p[:2]]), np.vstack([q, q[:2]])
    return tr.sweep(p, q, prof)


def flat_seam(cloth, ctrl, s):
    xy = resample(eva.catmull(np.array(ctrl, float), 16), 0.006)
    return seam(*cloth.flat(xy, s))


def seams(cloth):
    P = []
    for s in (1, -1):
        P.append(flat_seam(cloth, [(s * x, y) for x, y in (
            (0.030, 1.400), (0.055, 1.330), (0.070, 1.260), (0.062, 1.170), (0.048, 1.090), (0.045, 1.030),
            (0.058, 0.960), (0.0625, 0.930))], 1))
    P.append(flat_seam(cloth, [(0.115, 0.950), (0.060, 0.900), (0.0, 0.865), (-0.060, 0.900), (-0.115, 0.950)], -1))
    for side in sud.SIDES:
        a = np.radians(np.linspace(-118, 118, 48))
        P.append(seam(*cloth.around(side, False, np.full(48, ARMHOLE_T), a)))
        L = arm_seg(side, True)[2]
        a = np.linspace(-math.pi, math.pi, 84, endpoint=False)
        p, n = cloth.around(side, True, cuff_top(a) - 1 - 0.006 / L, a)
        P.append(seam(p, n, True))
    # base del cuello, con muesca en V delante
    a = np.linspace(-math.pi, math.pi, 100, endpoint=False)
    x = np.sin(a) * 0.055
    y = table(np.degrees(np.abs(a)), NECK_BOT) - np.where(np.cos(a) > 0, 0.017 * np.clip(1 - np.abs(x) / 0.018, 0, 1), 0)
    d = np.c_[np.sin(a), np.zeros_like(a), np.cos(a)]
    o = np.c_[np.zeros_like(a), y, np.full_like(a, NECK_Z)]
    T = cloth.torso_t[cloth.torso_t[:, :, 1].min(1) > 1.30]
    p = o + d * fill(cast(o, d, T))[:, None]
    P.append(seam(p, cloth.normal(p), True))
    return P


# ---------------- emblemas ----------------
def inset(poly, w):
    """Polígono convexo (antihorario) metido w hacia dentro."""
    n = len(poly)
    e = unit(np.roll(poly, -1, 0) - poly)
    nrm = np.c_[-e[:, 1], e[:, 0]]
    out = []
    for k in range(n):
        j = (k - 1) % n
        out.append(np.linalg.solve(np.array([nrm[j], nrm[k]]),
                                   [nrm[j] @ poly[j] + w, nrm[k] @ poly[k] + w]))
    return np.array(out)


def ccw(poly):
    x, y = poly.T
    return poly if (x * np.roll(y, -1) - np.roll(x, -1) * y).sum() > 0 else poly[::-1]


def edges(poly, counts):
    return np.vstack([poly[k] + np.outer(np.linspace(0, 1, c, endpoint=False), poly[(k + 1) % len(poly)] - poly[k])
                      for k, c in enumerate(counts)])


def patch(place, poly, h, frame=0.0, h_in=0.0):
    """Parche con grosor pegado a la superficie place(xy) → (puntos, normales): relleno (frame = 0) o con marco e
    interior. Devuelve [(malla, es_interior)]."""
    poly = ccw(np.asarray(poly, float))
    counts = [max(int(np.ceil(np.linalg.norm(poly[(k + 1) % len(poly)] - poly[k]) / 0.005)), 2) for k in range(len(poly))]
    ring = lambda w: edges(inset(poly, w) if w else poly, counts)
    M = sum(counts)
    i = np.arange(M)

    def mesh(rings, centre):
        v = []
        for xy, z in rings:
            p, n = place(xy)
            v.append(p + n * z)
        f = tr.ring_faces(len(rings), M, False)
        if centre is not None:
            p, n = place(np.array([centre[0]]))
            v.append(p + n * centre[1])
            c = len(rings) * M
            f = np.concatenate([f, np.stack([c - M + i, c - M + (i + 1) % M, np.full(M, c)], -1)])
        v = np.vstack(v)
        f = np.asarray(f)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        n = place(poly.mean(0)[None])[1][0]
        k = len(rings) - 1                           # los anillos: por su segunda fila (la cara de arriba)
        top = ((f >= M) & (f < 3 * M)).all(1) if k > 1 else np.zeros(len(f), bool)
        rings_f = f[:2 * M * k] if (fn[top] @ n).sum() > 0 else f[:2 * M * k][:, ::-1]
        rest = f[2 * M * k:]
        if len(rest) and (np.cross(v[rest[:, 1]] - v[rest[:, 0]], v[rest[:, 2]] - v[rest[:, 0]]) @ n).sum() < 0:
            rest = rest[:, ::-1]
        return v, np.concatenate([rings_f, rest])

    c = poly.mean(0)
    bev = min(0.0005, h * 0.4)
    if not frame:
        r = ring(bev)
        return [(mesh([(poly_ring, z) for poly_ring, z in ((ring(0), -0.0005), (ring(0), h - bev), (r, h),
                                                           (c + (r - c) * 0.5, h))], (c, h)), False)]
    inn = ring(frame)
    fr = mesh([(ring(0), -0.0005), (ring(0), h - bev), (ring(bev), h), (ring(frame - bev * 0.6), h), (inn, h_in)], None)
    fill_ = mesh([(inn, h_in - 0.0003), (inn, h_in), (c + (inn - c) * 0.6, h_in), (c + (inn - c) * 0.25, h_in)], (c, h_in))
    return [(fr, False), (fill_, True)]


def rot(p, deg, c=(0, 0)):
    g = math.radians(deg)
    return np.asarray(p, float) @ np.array([[math.cos(g), math.sin(g)], [-math.sin(g), math.cos(g)]]) + c


def rect(w, h):
    return np.array([[-w, -h], [w, -h], [w, h], [-w, h]]) / 2


def long_hex(L, W, tip):
    return np.array([[-L / 2, 0], [-L / 2 + tip, -W / 2], [L / 2 - tip, -W / 2], [L / 2, 0], [L / 2 - tip, W / 2],
                     [-L / 2 + tip, W / 2]])


def chest_plate(cloth):
    place = lambda xy: cloth.flat(xy, 1)
    c, g, k = (0.088, 1.335), 20, 0.003
    w, h = 0.0225, 0.008
    out = [[-w + k, -h], [w - k, -h], [w, -h + k], [w, h - k], [w - k, h], [-w + k, h], [-w, h - k], [-w, -h + k]]
    P = [(m, "rosa" if inner else "paneles") for m, inner in patch(place, rot(out, g, c), 0.0015, 0.003, 0.0011)]
    return P + [(m, "luz") for m, _ in patch(place, rot(rect(0.030, 0.004), g, c), 0.0016)]


def back_emblem(cloth):
    place = lambda xy: cloth.flat(xy, -1)
    P = []

    def add(poly, frame=0.0):
        P.extend((m, "luz" if inner else "rosa") for m, inner in patch(place, poly, 0.0015, frame, 0.0010))

    R = 0.034 / math.sqrt(3)
    add(np.array([[math.cos(a), math.sin(a)] for a in np.radians(np.arange(90, 450, 60))]) * R + [0, 1.245], 0.005)
    hx = long_hex(0.072, 0.030, 0.012)
    for s in (1, -1):
        add(rot(hx, -s * 40, (s * 0.052, 1.292)), 0.005)
        add(rot(hx, s * 40, (s * 0.052, 1.198)), 0.005)
        add(rot(rect(0.014, 0.022), -s * 35, (s * 0.098, 1.340)))
        add(rot(rect(0.014, 0.022), s * 35, (s * 0.098, 1.150)))
        for ctrl in ([(0.040, 1.392), (0.022, 1.362), (0.012, 1.368)], [(0.045, 1.155), (0.012, 1.138), (0.055, 1.105)]):
            xy = np.vstack([resample(np.array(ctrl[k:k + 2], float), 0.004)[(1 if k else 0):] for k in (0, 1)]) * [s, 1]
            p, n = cloth.flat(xy, -1)
            P.append((tr.sweep(p, n, [(-0.0005, -0.002), (0.0011, -0.002), (0.0015, -0.0016), (0.0015, 0.0016),
                                      (0.0011, 0.002), (-0.0005, 0.002)]), "rosa"))
    return P


def cuff_diamond(outer):
    p0, d, L, _, _ = arm_seg("Left", True)
    a0, t0 = math.radians(-30), 1.85
    r0 = outer(t0, a0)

    def at(xy):
        t, an = t0 + xy[0] / L, a0 + xy[1] / r0
        return p0 + d * ((t - 1) * L) + arm_dirs("Left", True, np.array([an]))[0] * outer(t, an)

    def place(xy):
        p = np.array([at(q) for q in xy])
        n = unit(np.cross([at(q + [0.002, 0]) - at(q - [0.002, 0]) for q in xy],
                          [at(q + [0, 0.002]) - at(q - [0, 0.002]) for q in xy]))
        out = arm_dirs("Left", True, np.array([a0]))[0]
        return p, n * np.sign(n @ out)[:, None]
    return [(m, "luz" if inner else "rosa") for m, inner in
            patch(place, long_hex(0.036, 0.016, 0.008), 0.0012, 0.003, 0.0008)]


# ---------------- pieza ----------------
def main():
    (O, F, loops, si, sw), (v, f, Z0, i, w, N0) = suit()
    cloth = Cloth(O, F, si, sw)
    parts = [(v, f, Z0, i, w, N0)]

    def add(mesh, zone, anchors):
        pv, pf = np.asarray(mesh[0], float), np.asarray(mesh[1])
        parts.append((pv, pf, np.tile(np.array(ZONES[zone], float), (len(pv), 1)), *anchors(pv),
                      sud.vertex_normals(pv, pf)))

    neck = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 1.33) & (sud.main_bone != "Head")
    add(collar(), "clara", lambda p: sud.nearest_skin(p, 8, neck))
    for side, s in sud.SIDES.items():
        arm = (np.sign(P0[:, 0]) == s) & (sud.bone_weight([side + "LowerArm", side + "Hand"]) > 0.5)
        mesh, outer = cuff(side)
        follow = lambda p, arm=arm: sud.nearest_skin(p, 8, arm)
        add(mesh, "paneles", follow)
        if side == "Left":
            for m, zone in cuff_diamond(outer):
                add(m, zone, follow)
    for m in seams(cloth):
        add(m, "costuras", cloth.anchors)
    for m, zone in chest_plate(cloth) + back_emblem(cloth):
        add(m, zone, cloth.anchors)
    V, Fs, Z, I, W, N, base = [], [], [], [], [], [], 0
    for pv, pf, z, pi, pw, pn in parts:
        V.append(pv); Fs.append(pf + base); base += len(pv)
        Z.append(z); I.append(ct.pad8(pi)); W.append(ct.pad8(pw)); N.append(pn)
        bad = ~np.isfinite(pv).all(1)
        assert not bad.any(), "NaN"
    V, Fa, I, W, N = np.concatenate(V), np.concatenate(Fs), np.concatenate(I), np.concatenate(W), np.concatenate(N)
    H = ((V - (P0[I] * W[..., None]).sum(1)) * bk.normal_at(bk.SKIN_N, I, W)).sum(1)
    OUT.mkdir(parents=True, exist_ok=True)
    bk.OUT = OUT
    geometric = sud.vertex_normals                 # la tela lleva las normales lisas de la piel
    sud.vertex_normals = lambda a, b: N if b is Fa else geometric(a, b)
    sha, targets, mapa = bk.write(V, Fa, np.concatenate(Z), I, W, H, PID, np.full(len(V), MIN_MOVE), own=FORMAS_PROPIAS)
    sud.vertex_normals = geometric
    ct.measure(O, F, loops, si, sw, targets)
    for lp in loops:
        print("  borde", len(lp), O[lp].mean(0).round(3), np.ptp(O[lp],axis=0).round(3))
    card = tr.card(PID, NAME, sha, [0.18, 0.62, 0.85], "ropa", "ropa_torso", ["ropa_piernas"], mapa)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_traje_futurista", "nombre": "Traje futurista (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": [card]}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES, {"clara": "satinado"})
    pack["piezas"][0]["holgura"] = False                                     # D22b: ceñido, sin suavizar (sus paneles)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
