"""Brazos robóticos naranjas: antebrazo y mano articulada (ficha: planos/fichas/brazos_roboticos.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_brazos_roboticos.py
Escribe godot/packs/claude_brazos_roboticos/: brazos_roboticos, el par en una sola pieza (ranura «accesorio»), con
mapa del cuerpo. Decidido por defecto en la ficha (el responsable lo revisa en el programa): del codo a la punta de los
dedos, ceñido, codo abierto por el pliegue, líneas de panel en relieve, dedos en la postura del cuerpo.
- Caparazón: tubo elíptico alrededor del antebrazo (la piel medida por rodajas + la holgura de la ficha), boca del codo
  en bisel (punta sobre el olécranon), campana en la muñeca; banda del puño en escalón, líneas de panel, rótulas del
  codo y tornillos. Rígido con LowerArm.
- Muñeca: manguito (la piel hinchada, sigue a la piel) con dos anillos; rótulas rígidas con Hand.
- Mano: placas del dorso (base, dorso, 4 nudillos, canto) rígidas con Hand y placa del pulgar con ThumbMetacarpal: la
  piel de la mano recortada por su contorno, separada y alisada, con grosor; palma gris (sigue a la piel) con líneas.
- Dedos: un segmento cerrado por falange (rígido con su hueso) y una articulación de cilindro con tapas en cada una.
- Zonas en COLOR_0: (0,0,0) naranja, r gris, g tornillos, b líneas.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_guanteletes", "claude_bikini"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_guanteletes as dg
import generar_bikini as bk

sud, tr, cs = dg.sud, dg.tr, dg.casco
P0, F0, SIDES, ARM, FINGERS = sud.P0, sud.F0, sud.SIDES, sud.ARM, dg.FINGERS
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_brazos_roboticos"
PID = "brazos_roboticos"
ZONES = {"naranja": (0, 0, 0), "gris": (1, 0, 0), "tornillos": (0, 1, 0), "lineas": (0, 0, 1)}

# ---------------- medidas (metros) ----------------
SHELL_T, BAND_T, PLATE_T = 0.003, 0.0015, 0.0025
T_MOUTH = 0.96
S_OLE, S_CREASE = -0.030, 0.035                  # boca del codo: sobre el olécranon y en el pliegue
GAP_TABLE = [(-0.030, 0.012), (0.0, 0.012), (0.25, 0.010), (0.55, 0.006), (0.80, 0.008), (0.96, 0.018)]  # (t o s, h)
N_A, N_T = 48, 44
SLEEVE_OFF = 0.004
LAYER = 0.0025                                   # cada placa de la mano, sobre la de debajo
DORSAL_OFF, PALM_OFF, PALM_T = 0.006, 0.0035, 0.002
F_BACK, F_SIDE, F_PALM = 0.003, 0.0025, 0.002    # segmentos de los dedos sobre la piel


def unit(x):
    return x / np.linalg.norm(x, axis=-1, keepdims=True)


def perp(v, d):
    return unit(v - d * (v @ d))


def smoothstep(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def lathe(prof, origin, axis):
    prof = [(max(r, 1e-4), h) for r, h in prof]
    return cs.lathe(prof, origin, axis, 20)


def tube(rings):
    """Tubo cerrado por tapas: rings (n, m, 3)."""
    n, m = rings.shape[:2]
    v, f = rings.reshape(-1, 3), cs.faces(n, m, False, True)
    i = np.arange(m)
    c0, c1 = len(v), len(v) + 1
    v = np.concatenate([v, [rings[0].mean(0), rings[-1].mean(0)]])
    f = np.concatenate([f, np.stack([np.full(m, c0), i, (i + 1) % m], -1),
                        np.stack([np.full(m, c1), (n - 1) * m + (i + 1) % m, (n - 1) * m + i], -1)])
    return cs.orient_closed(v, f)


def sweep(pts, up, prof, closed=False):
    t = unit(np.roll(pts, -1, 0) - np.roll(pts, 1, 0)) if closed else unit(np.gradient(pts, axis=0))
    u = unit(up - t * (up * t).sum(1, keepdims=True))
    b = np.cross(t, u)
    prof = np.asarray(prof, float)
    rings = pts[:, None] + u[:, None] * prof[None, :, :1] + b[:, None] * prof[None, :, 1:2]
    if closed:
        return cs.orient_closed(rings.reshape(-1, 3), cs.faces(len(pts), len(prof), True, True))
    return tube(rings)


FLAT = [(-0.0002, -0.0006), (0.0004, -0.0006), (0.0004, 0.0006), (-0.0002, 0.0006)]    # tira de 1,2 × 0,4 mm


def screw(p, n):
    """Tornillo: aro, cabeza redonda y hueco en el centro; la base entra 0,5 mm."""
    prof = [(0, -0.0005), (0.0055, -0.0005), (0.0055, 0.0005), (0.0042, 0.0006), (0.0040, 0.0010),
            (0.0030, 0.0016), (0.0016, 0.0017), (0.0015, 0.0011), (0, 0.0011)]
    return lathe(prof, p, n)


# ---------------- antebrazo ----------------
class Forearm:
    def __init__(self, s):
        a = ARM[s]
        self.s = s
        self.E, self.W, self.d = a["lower"], a["hand"], a["dir"]
        self.L = np.linalg.norm(self.W - self.E)
        back, self.fwd, self.right = dg.hand_frame(s)
        self.e1 = perp(back, self.d)
        self.e2 = np.cross(self.d, self.e1)
        th = sud.joint_pos(s + "ThumbProximal") - self.W
        self.thumb = 1.0 if th @ self.e2 > 0 else -1.0         # a = +90° · thumb: lado del pulgar
        self.c = perp(a["upper"] - self.E, self.d)             # pliegue del codo
        side = np.sign(P0[:, 0]) == SIDES[s]
        arm = side & (sud.main_bone != "Head") & ((sud.arm_w > 0.5) | sud.hand_like)
        self.skin_mask = side & np.isin(sud.main_bone, [s + "LowerArm", s + "UpperArm"])
        self.measure(P0[arm])

    def t_of(self, p):
        return (p - self.E) @ self.d / self.L

    def dirs(self, a):
        return np.cos(a)[..., None] * self.e1 + np.sin(a)[..., None] * self.e2

    def measure(self, pts):
        q = pts - self.E
        t = q @ self.d / self.L
        x, y = q @ self.e1, q @ self.e2
        r, th = np.hypot(x, y), np.arctan2(y, x)
        cside = (x * (self.c @ self.e1) + y * (self.c @ self.e2)) / np.maximum(r, 1e-9)
        self.ts = np.linspace(S_OLE / self.L - 0.02, 1.0, 60)
        ang = np.linspace(-math.pi, math.pi, 72, endpoint=False)
        A, B = [], []
        for tk in self.ts:
            m = (np.abs(t - tk) * self.L < 0.010) & ((tk > 0.12) | (cside < 0.3))
            R = np.array([r[m & (np.abs((th - g + math.pi) % (2 * math.pi) - math.pi) < 0.2)].max(initial=0)
                          for g in ang])
            a0, b0 = (R * np.abs(np.cos(ang))).max(), (R * np.abs(np.sin(ang))).max()
            ell = a0 * b0 / np.hypot(b0 * np.cos(ang), a0 * np.sin(ang))
            k = (R / ell).max()
            A.append(a0 * k)
            B.append(b0 * k)
        self.A, self.B = smooth_max(np.array(A)), smooth_max(np.array(B))
        i = [np.argmin(np.abs(self.ts - tk)) for tk in (0, 0.25, 0.55, 0.80, 1.0)]
        print("MEDIDA %s antebrazo (semiejes de la piel): %s" % (
            self.s, " ".join("%.3f/%.3f" % (self.A[k], self.B[k]) for k in i)))

    def gap(self, t):
        st = np.array([g[0] / self.L if k < 2 else g[0] for k, g in enumerate(GAP_TABLE)])
        hv = np.array([g[1] for g in GAP_TABLE])
        t = np.clip(t, st[0], st[-1])
        k = np.clip(np.searchsorted(st, t) - 1, 0, len(st) - 2)
        u = smoothstep((t - st[k]) / (st[k + 1] - st[k]))
        return hv[k] + (hv[k + 1] - hv[k]) * u

    def point(self, t, a, extra=0.0):
        t, a = np.broadcast_arrays(np.asarray(t, float), np.asarray(a, float))
        A = np.interp(t, self.ts, self.A) + self.gap(t) + extra
        B = np.interp(t, self.ts, self.B) + self.gap(t) + extra
        r = A * B / np.hypot(B * np.cos(a), A * np.sin(a))
        n = unit(np.cos(a)[..., None] / A[..., None] * self.e1 + np.sin(a)[..., None] / B[..., None] * self.e2)
        return self.E + (t * self.L)[..., None] * self.d + r[..., None] * self.dirs(a), n

    def t_cut(self, a):
        k = self.dirs(a) @ self.c                               # 1 en el pliegue, −1 en el olécranon
        s = (S_OLE + S_CREASE) / 2 + (S_CREASE - S_OLE) / 2 * np.sign(k) * np.abs(k) ** 0.8
        return s / self.L

    def t_band(self, a):
        return 0.795 - 0.025 * np.cos(2 * a)


def smooth_max(x):
    y = np.maximum.reduce([np.roll(x, i) for i in (-2, -1, 0, 1, 2)])
    y[:2], y[-2:] = x[:2].max(), x[-2:].max()
    for _ in range(6):
        y[1:-1] = np.maximum(0.25 * y[:-2] + 0.5 * y[1:-1] + 0.25 * y[2:], x[1:-1])
    return y


def grid_tube(fa, t0, t1, extra, thick, rows):
    """Placa cerrada alrededor del antebrazo: columnas en a (costura repetida), filas de t0(a) a t1(a)."""
    a = np.linspace(-math.pi, math.pi, N_A + 1)
    v = (1 - np.cos(np.linspace(0, math.pi, rows))) / 2
    T = t0(a)[None] + v[:, None] * (t1(a) - t0(a))[None]
    A = np.tile(a, (rows, 1))
    inner, n = fa.point(T, A, extra)
    return bt_grid_slab(inner + n * thick, inner)


def bt_grid_slab(outer, inner):
    import generar_botas as bt
    return bt.grid_slab(outer, inner)


def forearm_parts(fa):
    parts = []
    mouth = lambda a: np.full_like(a, T_MOUTH)
    parts.append((grid_tube(fa, fa.t_cut, mouth, 0.0, SHELL_T, N_T), "naranja"))
    parts.append((grid_tube(fa, fa.t_band, mouth, SHELL_T + 0.0002, BAND_T, 8), "naranja"))
    out = SHELL_T + 0.0001
    # líneas de panel: recta por el dorso y curva por el lado del pulgar
    t = np.linspace(S_OLE / fa.L + 0.09, fa.t_band(0.0) - 0.004, 60)
    p, n = fa.point(t, np.zeros_like(t), out)
    parts.append((sweep(p, n, FLAT), "lineas"))
    a80 = math.radians(80) * fa.thumb
    u = np.linspace(0, 1, 50)
    tt = np.where(u < 0.5, 0.10 + (0.45 - 0.10) * (u / 0.5), 0.45 + (fa.t_band(a80) - 0.004 - 0.45) * (u - 0.5) / 0.5)
    aa = a80 * smoothstep(np.clip(u / 0.5, 0, 1))
    p, n = fa.point(tt, aa, out)
    parts.append((sweep(p, n, FLAT), "lineas"))
    # rótulas del codo
    k = unit(np.cross(fa.c, fa.d))
    for sg in (1, -1):
        ak = math.atan2(sg * k @ fa.e2, sg * k @ fa.e1)
        p, n = fa.point(0.0, ak, SHELL_T - 0.001)
        prof = [(0, 0.002), (0.006, 0.002), (0.0065, 0.003), (0.013, 0.003), (0.0135, 0.0015), (0.016, 0.0015),
                (0.0165, 0.0), (0.016, -0.001), (0, -0.001)]
        parts.append((lathe(prof, p, n), "gris"))
    # tornillos del antebrazo
    for t, deg in ((0.62, 100), (0.62, -100), (0.88, 60), (0.88, -60)):
        a = math.radians(deg) * fa.thumb
        extra = SHELL_T + (0.0002 + BAND_T if t > fa.t_band(a) else 0)
        p, n = fa.point(t, a, extra)
        parts.append((screw(p, n), "tornillos"))
    return parts


# ---------------- muñeca ----------------
def sleeve(fa):
    """Manguito: la piel de t = 0,88 a 2 cm dentro de la mano, hinchada; sigue a la piel."""
    side = np.sign(P0[:, 0]) == SIDES[fa.s]
    t = fa.t_of(P0)
    h = (P0 - fa.W) @ fa.fwd
    keep = side & (sud.main_bone != "Head") & ((sud.arm_w > 0.5) | sud.hand_like) & (t > 0.88) & (h < 0.020)
    thumb = np.array(["Thumb" in b for b in sud.main_bone])
    keep &= ~thumb | (h < 0.0)
    F = F0[keep[F0].all(1)]
    F = F[np.isin(F, np.where(keep)[0]).all(1)]
    used = np.unique(F)
    remap = -np.ones(len(P0), int)
    remap[used] = np.arange(len(used))
    F = remap[F]
    V, F = bk.subdivide(P0[used], F)
    v = V + sud.vertex_normals(V, F) * SLEEVE_OFF
    v = sud.taubin(v, F, np.isin(np.arange(len(v)), np.concatenate(sud.boundary_loops(F))), 3)
    parts = [((v, F), "gris", None)]
    prof = [(0, -0.0015), (0.0015, -0.0015), (0.0015, 0.0015), (0, 0.0015)]
    c = fa.E + fa.d * fa.L * 0.975
    parts.append((sweep(ring_on(v, c, fa.d, fa.e1, fa.e2), ring_dirs(fa.e1, fa.e2), prof, True), "gris", None))
    back = perp(fa.fwd * 0 + dg.hand_frame(fa.s)[0], fa.fwd)
    parts.append((sweep(ring_on(v, fa.W, fa.fwd, back, fa.right), ring_dirs(back, fa.right), prof, True), "gris", None))
    return parts


A_RING = np.linspace(-math.pi, math.pi, 48, endpoint=False)


def ring_dirs(u, w):
    return np.cos(A_RING)[:, None] * u + np.sin(A_RING)[:, None] * w


def ring_on(v, c, ax, u, w):
    """Anillo sobre el manguito v en el plano (c, normal ax): el radio de la malla en cada ángulo (+0,3 mm)."""
    q = v - c
    near = np.abs(q @ ax) < 0.010
    ang, r = np.arctan2(q[near] @ w, q[near] @ u), np.linalg.norm(q[near] - np.outer(q[near] @ ax, ax), axis=1)
    R = np.array([r[np.abs((ang - g + math.pi) % (2 * math.pi) - math.pi) < 0.15].max(initial=-1.0) for g in A_RING])
    ok = R > 0
    R = np.interp(np.arange(len(R)), np.where(ok)[0], R[ok], period=len(R))
    for _ in range(3):
        R = 0.5 * R + 0.25 * (np.roll(R, 1) + np.roll(R, -1))
    return c + ring_dirs(u, w) * (R + 0.0003)[:, None]


def wrist_knobs(fa):
    side = np.sign(P0[:, 0]) == SIDES[fa.s]
    near = side & (np.linalg.norm(P0 - fa.W, axis=1) < 0.04) & (np.abs((P0 - fa.W) @ fa.fwd) < 0.006)
    out = []
    for sg in (1, -1):
        w = ((P0[near] - fa.W) @ (sg * fa.right)).max()
        p = fa.W + sg * fa.right * (w + SLEEVE_OFF - 0.001)
        prof = [(0, -0.001), (0.009, -0.001), (0.009, 0.0035), (0.0075, 0.004), (0.006, 0.0042), (0.004, 0.0058),
                (0, 0.0062)]
        out.append(lathe(prof, p, sg * fa.right))
    return out


# ---------------- mano: placas sobre la piel ----------------
def hand_skin(s):
    """La piel de la mano (sin dedos ni pulgar desde su Proximal), dividida una vez: vértices, caras, normales."""
    side = np.sign(P0[:, 0]) == SIDES[s]
    bad = ("Proximal", "Intermediate", "Distal")
    hand = side & sud.hand_like & ~np.array([any(b in n for b in bad) for n in sud.main_bone])
    hand |= side & (sud.arm_w > 0.5) & (dg.forearm_t(P0, s) > 0.9)
    F = F0[hand[F0].all(1)]
    used = np.unique(F)
    remap = -np.ones(len(P0), int)
    remap[used] = np.arange(len(used))
    V, F = P0[used], remap[F]
    V, F = bk.subdivide(V, F)
    return V, F, sud.vertex_normals(V, F)


def hand_plate(H, field, lift, thick, smooth_it=6):
    """Parche de la piel de la mano recortado por field(p) ≤ 0, separado lift y alisado, con grosor."""
    V, F, N = H
    fv = field(V)
    vv, ff = tr.clip(np.c_[V, N], F[(fv[F] <= 0).any(1)], fv)
    vv, ff = tr.largest_part(vv, ff)
    p, n = vv[:, :3], unit(vv[:, 3:])
    O = p + n * (lift + thick)
    edge = np.zeros(len(O), bool)
    for lp in sud.boundary_loops(ff):
        edge[lp] = True
    O = sud.taubin(O, ff, edge, smooth_it)
    fn = np.cross(O[ff[:, 1]] - O[ff[:, 0]], O[ff[:, 2]] - O[ff[:, 0]])
    if (fn * n[ff[:, 0]]).sum() < 0:
        ff = ff[:, ::-1]
    v, f, _ = tr.thick_sheet(O, ff, thick, 2)
    return v, f


def hand_parts(fa):
    s = fa.s
    H = hand_skin(s)
    back, fwd, right = dg.hand_frame(s)
    j = lambda n: sud.joint_pos(s + n)
    W = fa.W
    loc = lambda p: ((p - W) @ right, (p - W) @ fwd, (p - W) @ back)
    xi, xl = (j("IndexProximal") - W) @ right, (j("LittleProximal") - W) @ right
    sgl = np.sign(xl)                                              # lado del meñique en x
    xc = (xi + xl) / 2
    parts = []

    # base: h 0,006–0,040, ancho ±0,040 (esquinas de abajo en chaflán)
    def base(p):
        x, y, z = loc(p)
        dx = np.abs(x - xc)
        cham = 0.008 - (y - 0.006) - (0.040 - dx)                      # esquinas de abajo en chaflán de 8 mm
        return np.maximum.reduce([dx - 0.040, 0.006 - y, y - 0.040, cham, -z - 0.004])
    parts.append((hand_plate(H, base, DORSAL_OFF, PLATE_T), "naranja", s + "Hand"))

    def dorso(p):
        x, y, z = loc(p)
        dx = np.abs(x - xc)
        hw = 0.030 + 0.004 * np.clip((y - 0.034) / 0.051, 0, 1)
        tip = 0.090 - 0.010 * np.clip(dx / 0.030, 0, 1)
        return np.maximum.reduce([dx - hw, 0.034 - y, y - tip, -z - 0.002])
    parts.append((hand_plate(H, dorso, DORSAL_OFF + LAYER, PLATE_T), "naranja", s + "Hand"))
    for n in ("Index", "Middle", "Ring", "Little"):
        c = j(n + "Proximal")
        cx, cy, _ = loc(c[None])
        cy = cy - 0.004

        def hexa(p, cx=cx, cy=cy):
            x, y, z = loc(p)
            u, v = np.abs(x - cx) / 0.009, np.abs(y - cy) / 0.008
            return np.maximum.reduce([u - 1, v + 0.5 * u - 1, -z]) * 0.008
        try:
            parts.append((hand_plate(H, hexa, DORSAL_OFF + 2 * LAYER, PLATE_T, 3), "naranja", s + "Hand"))
        except Exception as e:                                       # nudillo fuera de la piel de la mano
            print("AVISO nudillo", n, e)

    def canto(p):
        x, y, z = loc(p)
        out = (x - xl) * sgl                                            # hacia fuera del eje del meñique
        lim = np.where(z >= 0, 0.0065 - out, -0.018 - out)              # del borde de la base a 2,2 cm en la palma
        return np.maximum.reduce([0.010 - y, y - 0.075, lim])
    parts.append((hand_plate(H, canto, DORSAL_OFF, PLATE_T), "naranja", s + "Hand"))

    tm, tp = j("ThumbMetacarpal"), j("ThumbProximal")
    ax = unit(tp - tm)

    def pulgar(p):
        q = p - (tm + 0.55 * (tp - tm))
        a_ = q @ ax
        b_ = np.linalg.norm(q - np.outer(a_, ax), axis=1)
        return np.sqrt((a_ / 0.017) ** 2 + (np.clip(b_ - 0.008, 0, None) / 0.012) ** 2) * 0.012 - 0.012
    parts.append((hand_plate(H, pulgar, DORSAL_OFF + LAYER, PLATE_T), "naranja", s + "ThumbMetacarpal"))

    def palma(p):
        x, y, z = loc(p)
        return np.maximum.reduce([z + 0.002, -0.002 - y, y - 0.088])
    parts.append((hand_plate(H, palma, PALM_OFF, PALM_T, 4), "gris", None))
    # tornillos: esquinas de la base, centro del pulgar y del canto
    V, F, N = H
    for x, y in ((xc + 0.028, 0.012), (xc - 0.028, 0.012)):
        target = W + right * x + fwd * y + back * 0.03
        cand = np.where(np.array(loc(V)[2]) > 0)[0]
        k = cand[np.argmin(np.linalg.norm(V[cand] - target, axis=1))]
        parts.append((screw(V[k] + N[k] * (DORSAL_OFF + PLATE_T), N[k]), "tornillos", s + "Hand"))
    k = np.argmin(pulgar(V))
    parts.append((screw(V[k] + N[k] * (DORSAL_OFF + LAYER + PLATE_T), N[k]), "tornillos", s + "ThumbMetacarpal"))
    k = np.argmin(canto(V))
    parts.append((screw(V[k] + N[k] * (DORSAL_OFF + PLATE_T), N[k]), "tornillos", s + "Hand"))
    return parts


# ---------------- dedos ----------------
def finger_parts(s):
    back, fwd, right = dg.hand_frame(s)
    side = np.sign(P0[:, 0]) == SIDES[s]
    out = []
    for n in FINGERS:
        names = ("Proximal", "Distal") if n == "Thumb" else ("Proximal", "Intermediate", "Distal")
        js = [sud.joint_pos(s + n + x) for x in names]
        for i, x in enumerate(names):
            bone = s + n + x
            ja = js[i]
            pts = P0[side & (sud.main_bone == bone)]
            tip = i + 1 == len(js)
            d = unit(js[i + 1] - ja) if not tip else unit(ja - js[i - 1])
            L = np.linalg.norm(js[i + 1] - ja) if not tip else ((pts - ja) @ d).max()
            e1 = perp(back, d)
            if n == "Thumb":
                e1 = perp(e1 + 0.8 * perp(ja - sud.joint_pos(s + "IndexProximal"), d), d)
            e2 = np.cross(d, e1)
            q = pts - ja
            al = q @ d
            pp = q - np.outer(al, d)
            r, th = np.linalg.norm(pp, axis=1), np.arctan2(pp @ e2, pp @ e1)
            a = np.linspace(-math.pi, math.pi, 20, endpoint=False)
            keep = (al > -0.05 * L) & (al < 1.02 * L)
            R = np.array([r[keep & (np.abs((th - g + math.pi) % (2 * math.pi) - math.pi) < 0.4)].max(
                initial=r[keep].max()) for g in a])
            for _ in range(2):
                R = np.maximum(0.25 * np.roll(R, 1) + 0.5 * R + 0.25 * np.roll(R, -1), R)
            off = np.where(np.cos(a) > 0.5, F_BACK, np.where(np.cos(a) < -0.5, F_PALM, F_SIDE))
            g = np.clip(0.25 * L, 0.004, 0.007) / 2
            s0 = g
            s1 = (L + 0.003) if tip else L - g
            sv = np.linspace(s0, s1, 10)
            hh = (R + off).max()
            rr_end = 0.4 * hh
            e0 = np.clip((sv - s0) / rr_end, 0, 1)
            e1_ = np.clip((s1 - sv) / (rr_end if not tip else 0.6 * (s1 - s0)), 0, 1)
            scale = np.sqrt(1 - (1 - np.minimum(e0, e1_)) ** 2)
            scale = np.maximum(scale, 0.25)
            S, A = np.meshgrid(sv, a, indexing="ij")
            dirs = np.cos(A)[..., None] * e1 + np.sin(A)[..., None] * e2
            rr = ((R + off)[None] * scale[:, None])
            rings = ja + S[..., None] * d + rr[..., None] * dirs
            out.append((tube(rings), "naranja", bone))
            # articulación al principio de la falange
            near = side & (np.abs((P0 - ja) @ d) < 0.003) & (np.linalg.norm(P0 - ja, axis=1) < 0.02)
            kx = unit(np.cross(d, e1))
            hgt = np.abs((P0[near] - ja) @ e1).max() if near.any() else 0.007
            wid = np.abs((P0[near] - ja) @ kx).max() if near.any() else 0.008
            rc, half = hgt + 0.0015, wid + 0.0005
            prof = [(0, -half - 0.0015), (0.65 * rc - 0.0005, -half - 0.0015), (0.65 * rc, -half - 0.001),
                    (0.65 * rc, -half), (rc, -half), (rc, half), (0.65 * rc, half), (0.65 * rc, half + 0.001),
                    (0.65 * rc - 0.0005, half + 0.0015), (0, half + 0.0015)]
            out.append((lathe(prof, ja, kx), "gris", bone))
    return out


# ---------------- montaje ----------------
def anchors(v, mask, rigid):
    if rigid:
        si, sw = sud.nearest_skin(v.mean(0)[None], 8, mask)
        return np.repeat(si, len(v), 0), np.repeat(sw, len(v), 0)
    return sud.nearest_skin(v, 8, mask)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    jn = sud.JN.index
    V, Fs, C, bones, SI, SW, base = [], [], [], [], [], [], 0

    def add(vf, zone, bone, mask, rigid, skin_idx=None):
        nonlocal base
        v, f = vf
        v = np.asarray(v, float)
        if not np.isfinite(v).all():
            print("AVISO pieza con NaN:", zone, bone, len(v))
        if skin_idx is not None:
            si, sw = np.c_[skin_idx, np.zeros((len(v), 7), int)], np.c_[np.ones(len(v)), np.zeros((len(v), 7))]
        else:
            si, sw = anchors(v, mask, rigid)
        V.append(v)
        Fs.append(np.asarray(f, int) + base)
        C.append(np.tile(ZONES[zone] + (1,), (len(v), 1)))
        bones.append(np.full(len(v), jn(bone) if bone else -1))
        SI.append(si)
        SW.append(sw)
        base += len(v)

    segs = {}
    for s in SIDES:
        fa = Forearm(s)
        side = np.sign(P0[:, 0]) == SIDES[s]
        m_arm = side & np.isin(sud.main_bone, [s + "LowerArm", s + "UpperArm"])
        m_hand = side & (sud.main_bone == s + "Hand")
        for k, (vf, z) in enumerate(forearm_parts(fa)):
            add(vf, z, s + "LowerArm", m_arm, k > 3)
        for vf, z, used in sleeve(fa):
            if used is not None:
                add(vf, z, None, None, False, skin_idx=used)
            else:
                add(vf, z, None, side & ((sud.arm_w > 0.5) | sud.hand_like), False)
        for vf in wrist_knobs(fa):
            add(vf, "gris", s + "Hand", m_hand, True)
        for vf, z, bone in hand_parts(fa):
            m = side & (sud.main_bone == bone) if bone else m_hand
            add(vf, z, bone, m if m.any() else m_hand, bone is not None)
        for vf, z, bone in finger_parts(s):
            add(vf, z, bone, side & (sud.main_bone == bone), True)
            if z == "naranja":
                segs.setdefault(s, []).append((bone, vf[0]))
    V, Fs, C = np.concatenate(V), np.concatenate(Fs), np.concatenate(C).astype(float)
    bones, SI, SW = np.concatenate(bones), np.concatenate(SI), np.concatenate(SW)
    check(segs)
    print("MEDIDA tamaño: x %.3f…%.3f, y %.3f…%.3f" % (V[:, 0].min(), V[:, 0].max(), V[:, 1].min(), V[:, 1].max()))
    dg.OUT, dg.PID = OUT, PID
    sha, _, mapa = dg.write(V, Fs, C, SI, SW, bones, own=())
    cards = [tr.card(PID, "Brazos robóticos", sha, [0.82, 0.39, 0.25], "accesorio", "accesorio", mapa=mapa)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_brazos_roboticos",
            "nombre": "Brazos robóticos (pruebas)", "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


def check(segs):
    """Hueco entre segmentos de dedos vecinos y piel dentro de cada segmento."""
    for s, items in segs.items():
        worst = []
        for (b1, v1) in items:
            f1 = next(n for n in FINGERS if n in b1)
            for (b2, v2) in items:
                f2 = next(n for n in FINGERS if n in b2)
                if FINGERS.index(f2) == FINGERS.index(f1) + 1:
                    worst.append((cKDTree(v2).query(v1)[0].min() * 1000, b1, b2))
        for w in sorted(worst)[:3]:
            print("MEDIDA dedos %s: %s–%s a %.1f mm" % (s, w[1], w[2], w[0]))


if __name__ == "__main__":
    main()
