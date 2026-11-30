"""Body corsé negro palabra de honor con copas, rombo y lazos en la cadera (ficha: planos/fichas/traje_top.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_traje_top.py
Escribe godot/packs/claude_traje_top/: una sola pieza (ranura «ropa_torso», cubre «ropa_piernas») con mapa del cuerpo.
- Tela: la piel recortada (aro y copas delante, espalda baja, rombo abierto, pierna alta, entrepierna de hilo) y
  separada 2,5 mm; en las copas, de 4 a 6 mm, alisada; de la cintura abajo, sin alisar (entra en la ingle y el surco). Cara de dentro en los cantos.
- Ribetes que abrazan los cantos, aros, costuras y pespuntes en relieve; arrugas del costado.
- Hebilla con presillas, cremallera (cinta, dientes, cursor, tirador) y lazo de cordón en cada cadera: rígidos, con la piel
  de debajo.
Zonas (COLOR_0): (0,0,0) tela, r copas, g ribetes, b metal, r+g costuras, r+b cordones.
"""
import math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_leotardo_mangas"))
import generar_leotardo_mangas as lm

v3, v2, bl, cs, sud, tr, bk, ct, tf = lm.v3, lm.v2, lm.bl, lm.cs, lm.sud, lm.tr, lm.bk, lm.ct, lm.tf
P0, unit, smooth, table = lm.P0, lm.unit, lm.smooth, lm.table
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_traje_top"
PID, NAME = "traje_top", "Body corsé negro con lazos"
ZONES = {"tela": (0, 0, 0, 1), "copas": (1, 0, 0, 1), "ribetes": (0, 1, 0, 1), "metal": (0, 0, 1, 1),
         "costuras": (1, 1, 0, 1), "cordones": (1, 0, 1, 1)}
Z0, GAP = 0.025, 0.0025
# pierna (y, |x|), de abajo arriba
# entrepierna estrecha, de hilo (como los maillots aprobados): no pasa a los muslos
LEG_F = [(0.771, 0.007), (0.800, 0.010), (0.833, 0.020), (0.858, 0.034), (0.882, 0.0560), (0.8945, 0.069), (0.907, 0.075), (0.919, 0.081),
         (0.9315, 0.0865), (0.944, 0.0935), (0.956, 0.100), (0.9685, 0.107), (0.981, 0.116), (0.993, 0.125), (1.0055, 0.133)]
LEG_B = [(0.775, 0.006), (0.806, 0.008), (0.847, 0.024), (0.868, 0.042), (0.888, 0.060), (0.909, 0.077), (0.9295, 0.088), (0.950, 0.100), (0.9705, 0.1125), (0.991, 0.1235), (1.0055, 0.134)]
# canto de arriba de la copa y aleta (|x|, y)
CUP_TOP = [(0, 1.207), (0.0075, 1.207), (0.011, 1.214), (0.0265, 1.2245), (0.0385, 1.235), (0.0515, 1.246), (0.065, 1.257),
           (0.079, 1.268), (0.0935, 1.279), (0.1045, 1.290), (0.111, 1.294), (0.114, 1.302), (0.117, 1.306)]
SIDE = [(60, 1.262), (63, 1.257), (78, 1.246), (90, 1.238), (105, 1.232)]       # canto bajo el brazo (φ, y)
BACK = [(105, 1.232), (112, 1.226), (120, 1.222), (130, 1.216), (140, 1.213), (160, 1.208), (180, 1.206)]
ROMBO = [(1.060, -0.004), (1.071, 0.003), (1.090, 0.0075), (1.110, 0.014), (1.130, 0.0205), (1.150, 0.0265), (1.164, 0.029),
         (1.175, 0.0225), (1.187, 0.013), (1.198, 0.0045), (1.207, 0.0075), (1.40, 0.0075)]   # media anchura (y, |x|)
ARO = [(3, 1.199), (12, 1.189), (23, 1.174), (29, 1.167), (41, 1.163), (50, 1.165), (59, 1.170), (67, 1.175), (80, 1.187),
       (95, 1.212), (105, 1.232)]
CUP_SEAM = [(0.116, 1.290), (0.126, 1.266), (0.134, 1.239), (0.130, 1.216), (0.120, 1.200), (0.104, 1.183),
            (0.084, 1.172), (0.080, 1.163)]
PRIN_F = [(0.086, 1.163), (0.085, 1.149), (0.083, 1.108), (0.082, 1.075), (0.083, 1.062), (0.083, 1.050), (0.078, 1.026),
          (0.080, 1.011), (0.085, 0.980), (0.0935, 0.945)]
PRIN_B = [(0.123, 1.221), (0.106, 1.191), (0.093, 1.161), (0.085, 1.115), (0.084, 1.069), (0.087, 1.045), (0.095, 1.019),
          (0.104, 1.000), (0.117, 0.980)]
COSTADO = [(97, 1.187), (95.5, 1.147), (94, 1.100), (95, 1.063), (98, 1.044), (101, 1.019), (103, 1.008)]
LOOP_F = [(-4, 2, 2), (12, 5, 8), (24, 1, 22), (30, -8, 34), (27, -18, 40), (18, -21, 32), (9, -13, 16), (3, -4, 4)]
LOOP_B = [(-4, 2, 2), (-13, 6, 8), (-23, 3, 22), (-31, -4, 34), (-30, -13, 40), (-20, -16, 32), (-10, -9, 16), (-3, -4, 4)]
TAIL_F = [(2, -5, 3), (1, -25, 9), (0, -50, 16), (-2, -75, 20), (-4, -102, 23)]
TAIL_B = [(-3, -5, 3), (-13, -22, 12), (-25, -42, 24), (-38, -64, 34), (-48, -86, 43)]


def phi(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - Z0))


# ---------------- tela ----------------
def top_cut(p):
    """> 0 por encima del canto de arriba: copa y aleta delante, canto bajo el brazo, espalda."""
    x, y, f = np.abs(p[:, 0]), p[:, 1], phi(p)
    front = np.maximum(y - table(x, CUP_TOP), np.minimum((f - 60) * 0.0027, y - table(f, SIDE)))
    return np.where(f < 105, front, y - table(f, BACK))


def keep(V):
    p = V[:, :3]
    x, y, f = np.abs(p[:, 0]), p[:, 1], phi(p)
    rombo = np.where(f < 45, table(y, ROMBO) - x, -1.0)
    arm = np.where(np.maximum(V[:, 4], V[:, 5]) > 0.55, 0.02, -1.0)
    leg = ct.bottom(LEG_F, LEG_B, top=1.012, leg_max=0.40, y_low=0.767)(V)
    return -np.max([top_cut(p), rombo, arm, leg], 0)


def cup_height(p):
    """Altura sobre el aro (> 0 en la copa) y fracción hasta el canto de arriba."""
    x, y, f = np.abs(p[:, 0]), p[:, 1], phi(p)
    h = np.where(f < 105, y - table(f, ARO), -1.0)
    top = np.where(f < 60, table(x, CUP_TOP), table(f, SIDE))
    return h, np.clip(h / np.maximum(top - table(f, ARO), 0.02), 0, 1)


def gap(p):
    h, u = cup_height(p)
    cup = np.interp(u, [0, 0.15, 0.5, 0.85, 1], [0.004, 0.0055, 0.006, 0.004, 0.003])
    return GAP + (cup - GAP) * smooth(h / 0.006)


def body():
    V, F, loops = v3.skin_cut(keep, 0.74, 1.40, (0.010,), 6)
    O = v3.lay(V, F, loops, gap, 40)
    return hug(O, V), F, loops


def hug(O, V, y_hi=1.02, band=0.05, gap0=GAP):
    """Abajo, la tela es la piel separada sin alisar: entra en la ingle y en el surco del glúteo (alisada hacía puente y
    se iba hacia las piernas)."""
    q, _, _, n = bk.on_skin(V)
    S = bk.push_out(q + n * gap0, gap0)
    w = smooth((y_hi - V[:, 1]) / band)[:, None]
    return O * (1 - w) + S * w


def on_phi(cloth, f, y, s):
    """Puntos de la tela a φ grados alrededor del eje, en la altura y, hacia el lado s; y su normal."""
    a = np.radians(np.asarray(f, float))
    d = np.c_[s * np.sin(a), np.zeros_like(a), np.cos(a)]
    o = np.c_[np.zeros_like(a), np.asarray(y, float), np.full_like(a, Z0)]
    t = tf.cast(o, d, cloth.torso_t, True)
    ok = ~np.isnan(t)
    assert ok.sum() > 0.8 * len(t), "rayo sin tela"
    t = np.interp(np.arange(len(t)), np.where(ok)[0], t[ok])          # los del canto, como los de al lado
    p = o + d * t[:, None]
    return p, cloth.normal(p)


def flat(cloth, xy, s):
    """Como Cloth.flat (rayo delante o detrás), pero los puntos del canto sin tela toman los de al lado."""
    xy = np.asarray(xy, float)
    o = np.c_[xy, np.full(len(xy), 0.02)]
    t = tf.cast(o, np.tile([0, 0, float(s)], (len(xy), 1)), cloth.torso_t, True)
    ok = ~np.isnan(t)
    assert ok.sum() > 0.8 * len(t), "rayo sin tela"
    t = np.interp(np.arange(len(t)), np.where(ok)[0], t[ok])
    p = o + np.outer(t, [0, 0, float(s)])
    return p, cloth.normal(p)


def curve(tab, n):
    """Tabla de puntos 2D o 3D → n puntos por una curva suave."""
    tab = np.asarray(tab, float)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(tab, axis=0), axis=1))]
    u = np.linspace(0, s[-1], n)
    return np.stack([PchipInterpolator(s, tab[:, k])(u) for k in range(tab.shape[1])], 1)


# ---------------- piezas ----------------
def band(path, nrm, side, w, h, below=0.0012, closed=True, m=10):
    """Cordón que abraza el canto path: sección redondeada de ancho w y alto h sobre la tela (por punto o fijos)."""
    a = np.linspace(0, 2 * math.pi, m, endpoint=False)
    c, sn = np.cos(a), np.sin(a)
    su = np.sign(sn) * np.abs(sn) ** 0.6
    sc = np.sign(c) * np.abs(c) ** 0.6
    w = np.broadcast_to(np.asarray(w, float), (len(path),))
    h = np.broadcast_to(np.asarray(h, float), (len(path),))
    up = np.where(sn[None] > 0, h[:, None], below)
    G = path[:, None] + nrm[:, None] * (su[None] * up)[..., None] + side[:, None] * (sc[None] * w[:, None] / 2)[..., None]
    f = cs.faces(len(path), m, closed, True)
    v = G.reshape(-1, 3)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    cen = np.repeat(path, m, 0)
    if (fn * (v[f].mean(1) - cen[f[:, 0]])).sum() < 0:
        f = f[:, ::-1]
    return v, f


def edge_frame(sheet, p, closed=True):
    """Normal de la tela y dirección hacia la tela en cada punto del canto p."""
    n = unit(v2.relax(sheet.near(p)[1], 3, closed))
    tg = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0)) if closed else unit(np.gradient(p, axis=0))
    sd = unit(np.cross(n, tg))
    probe = lambda k: np.linalg.norm(sheet.on(p + sd * k * 0.008)[0] - (p + sd * k * 0.008), axis=1)
    flip = probe(-1) < probe(1)
    sd[flip] *= -1
    for _ in range(3):
        sd = unit(v2.relax(sd, 1, closed))
    return n, sd


def rbox(c, U, V, N, size, e=0.35, m=4):
    """Caja redondeada (superelipsoide) de tamaño size en los ejes U, V, N."""
    th = np.linspace(0, math.pi, m + 1)
    ph = np.linspace(-math.pi, math.pi, 2 * m, endpoint=False)
    T, Pp = np.meshgrid(th, ph, indexing="ij")
    pw = lambda w: np.sign(w) * np.abs(w) ** e
    x, y, z = pw(np.sin(T)) * pw(np.cos(Pp)), pw(np.sin(T)) * pw(np.sin(Pp)), pw(np.cos(T))
    v = (c + (x * size[0] / 2)[..., None] * U + (y * size[1] / 2)[..., None] * V + (z * size[2] / 2)[..., None] * N)
    return cs.orient_closed(v.reshape(-1, 3), cs.faces(m + 1, 2 * m, False, True))


def frame(n, up=(0, 1, 0), fwd=(0, 0, 1)):
    n = unit(np.asarray(n, float))
    V = unit(np.asarray(up, float) - n * (n @ up))
    U = np.cross(V, n)
    return (U if U @ fwd >= 0 else -U), V, n


def rigid_anchor(p, trunk):
    si, sw = sud.nearest_skin(np.atleast_2d(p), 8, trunk)
    return si[0], sw[0]


def buckle(trunk):
    """Hebilla de alambre en (0; 1,203) (rígida, con la piel del esternón) y sus dos presillas."""
    m = (np.abs(P0[:, 0]) < 0.012) & (np.abs(P0[:, 1] - 1.203) < 0.008) & (P0[:, 2] > 0)
    k = np.where(m)[0][P0[m, 2].argmax()]
    U, V, N = frame(bk.SKIN_N[k])
    c = P0[k] + N * (0.004 + 0.0012)
    rr = bl.round_rect(0.0065, 0.00925, 0.002, 5)
    path = c + rr[:, :1] * U + rr[:, 1:] * V
    hexa = [(0.0011 * math.cos(a), 0.0011 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]
    out = [(bl.closed_tube(path, np.tile(N, (len(path), 1)), hexa), "metal")]
    for s in (1, -1):
        out.append((rbox(c + U * s * 0.007, U, V, N, (0.0075, 0.013, 0.004)), "copas"))
    si, sw = rigid_anchor(c, trunk)
    return out, (si, sw)


def zipper(cloth, trunk):
    """Cinta y dientes sobre la tela; cursor y tirador rígidos."""
    out = []
    y = np.linspace(0.983, 1.071, 30)
    for s in (1, -1):
        p, n = flat(cloth, np.c_[np.full(30, s * 0.00325), y], 1)
        out.append((tr.sweep(p + n * 0.0002, n, tr.rect(-0.0003, 0.0003, 0.00175)), "costuras", True))
    U = np.array([1.0, 0, 0])
    for s, y0 in ((1, 0.985), (-1, 0.986)):
        ys = np.arange(y0, 1.048, 0.002)
        p, n = flat(cloth, np.c_[np.full(len(ys), s * 0.0007), ys], 1)
        for q, nn in zip(p, n):
            _, V, N = frame(nn)
            out.append((rbox(q + N * 0.0007, U, V, N, (0.0016, 0.0010, 0.0012), m=3), "metal", True))
    c, n = flat(cloth, np.array([[0, 1.0675], [0, 1.056]]), 1)
    _, V, N = frame(n[0])
    out.append((rbox(c[0] + N * 0.0021, U, V, N, (0.0062, 0.007, 0.003)), "metal", False))
    out.append((rbox(c[1] + N * 0.0027, U, V, N, (0.0075, 0.016, 0.0015)), "metal", False))
    return out, rigid_anchor(c[1], trunk)


def bow(cloth, s, trunk):
    """Trabilla sobre la costura del costado y lazo de cordón (rígido, con la piel del nudo)."""
    p, n = on_phi(cloth, np.linspace(99, 103, 12), np.linspace(1.030, 1.008, 12), s)
    U, V, N = frame(n.mean(0))
    w = np.linspace(0.012, 0.010, 12)
    tg = unit(np.gradient(p, axis=0))
    side = unit(np.cross(n, tg))
    strap = band(p + n * 0.0004, n, side, w, 0.0015, 0.0004, False, 8)
    kp, kn = on_phi(cloth, [103], [1.003], s)
    K = kp[0] + kn[0] * 0.0058
    U, V, N = frame(kn[0])
    rig = [(rbox(K, U, V, N, (0.010, 0.015, 0.009)), "cordones")]
    rig.append((bl.closed_tube(K + np.c_[np.cos(np.linspace(0, 2 * math.pi, 16, endpoint=False))[:, None] * U * 0.0056
                                                   + np.sin(np.linspace(0, 2 * math.pi, 16, endpoint=False))[:, None] * N * 0.0051],
                               np.tile(V, (16, 1)), tr.rect(-0.0012, 0.0012, 0.0012)), "cordones"))
    prof = [(0.0011 * math.cos(a) ** 0.5 if math.cos(a) >= 0 else -0.0011 * (-math.cos(a)) ** 0.5,
             0.00225 * np.sign(math.sin(a)) * abs(math.sin(a)) ** 0.5) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
    for pts in (LOOP_F, LOOP_B, TAIL_F, TAIL_B):
        q = np.asarray(pts, float) / 1000
        path = curve(K + q[:, :1] * U + q[:, 1:2] * V + q[:, 2:] * N, 40)
        rig.append((tr.sweep(path, np.tile(N, (40, 1)), prof), "cordones"))
    return (strap, "ribetes"), rig, rigid_anchor(kp[0], trunk)


# ---------------- montaje ----------------
def main():
    O, F, loops = body()
    print("MEDIDA tela: %d bordes, %d vértices" % (len(loops), len(O)))
    si, sw = lm.cloth_anchors(O, GAP)
    lm.measure(O, F, si, sw)
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    trunk = (sud.arm_w < 0.3) & ~sud.hand_like & (sud.main_bone != "Head")
    parts = []
    h, _ = cup_height(O)
    col = np.where((h > 0)[:, None] & (np.abs(O[:, :1]) > 0.004), ZONES["copas"], ZONES["tela"])
    v, f, src = v2.edge_sheet(O, F, v2.near_edge(O, F, 0.012), 0.0010)
    N = sud.vertex_normals(v, f)
    parts.append((v, f, np.array(col)[src], (si[src], sw[src]), True, N, None, None))

    def add(mesh, zone, tight=True):
        mv = np.asarray(mesh[0], float)
        parts.append((mv, mesh[1], zone, cloth.anchors(mv), tight, None, None, None))

    def rigid(mesh, zone, anchor):
        mv = np.asarray(mesh[0], float)
        parts.append((mv, mesh[1], zone, (np.tile(anchor[0], (len(mv), 1)), np.tile(anchor[1], (len(mv), 1))), False,
                      None, None, None))

    tri = lambda w, hh: [(-0.0004, -w / 2), (hh, -w / 4), (hh, w / 4), (-0.0004, w / 2)]
    # cantos: ribetes, dobladillos y pespuntes
    for lp in loops:
        p = v3.smooth_path(O[lp], 0.004, 6, 0.5)
        n, sd = edge_frame(sheet, p)
        f_, y_ = phi(p), p[:, 1]
        if y_.mean() > 1.1:                          # canto de arriba: rombo, copas y espalda
            rom = (f_ < 45) & (y_ < 1.2) & (np.abs(p[:, 0]) < 0.036)
            back = f_ >= 105
            w = np.where(rom, 0.004, np.where(back, 0.0065, 0.004))
            hh = np.where(rom, 0.001, 0.0015)
            d = np.where(rom, 0.0065, np.where(back, 0.0102, 0.0065))
        else:                                        # pierna
            w, hh, d = np.full(len(p), 0.0045), np.full(len(p), 0.0015), np.full(len(p), 0.0078)
        for _ in range(6):
            w, hh, d = (v2.relax(a[:, None], 1, True)[:, 0] for a in (w, hh, d))
        add(band(p, n, sd, w, hh, 0.0008, True, 8), "ribetes")
        q, m = sheet.on(p + sd * d[:, None])
        for _ in range(3):
            m = unit(v2.relax(m, 1, True))
        add(bl.closed_tube(q - m * 0.0002, m, tri(0.0008, 0.0005)), "costuras")
    for s in (1, -1):
        # aro
        fa = np.linspace(3, 105, 70)
        p, n = on_phi(cloth, fa, table(fa, ARO), s)
        p = v2.relax(p, 2, False)
        add(tr.sweep(p + n * 0.0008, n, [(0.0025 * math.sin(a) if math.sin(a) > 0 else 0.0004 * math.sin(a),
                                           0.0025 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 10, endpoint=False)]),
            "ribetes")
        # costuras
        seams = [flat(cloth, curve(np.asarray(CUP_SEAM) * [s, 1], 40), 1), flat(cloth, curve(np.asarray(PRIN_F) * [s, 1], 50), 1),
                 flat(cloth, curve(np.asarray(PRIN_B) * [s, 1], 50), -1)]
        c = curve(COSTADO, 40)
        seams.append(on_phi(cloth, c[:, 0], c[:, 1], s))
        for p, n in seams:
            add(tr.sweep(p, n, tri(0.0016, 0.0007)), "costuras")
        # presilla de la muesca y su pespunte
        p, n = flat(cloth, np.array([[s * 0.110, 1.291]]), 1)
        U, V, N = frame(n[0])
        a = math.radians(15)
        add(rbox(p[0] + N * 0.0006, U * math.cos(a) - V * math.sin(a) * s, V * math.cos(a) + U * math.sin(a) * s, N,
                 (0.005, 0.003, 0.0015)), "copas")
        p, n = flat(cloth, curve([(s * 0.110, 1.2905), (s * 0.113, 1.2895), (s * 0.116, 1.290)], 6), 1)
        add(tr.sweep(p, n, tri(0.0008, 0.0005)), "costuras")
        # arrugas del costado y tirantes junto al nudo
        for tab, w, hh in (([(80, 1.056), (92, 1.066), (108, 1.058)], 0.010, 0.0015),
                           ([(55, 1.026), (70, 1.035), (85, 1.040)], 0.010, 0.001),
                           ([(99, 1.016), (91, 1.024)], 0.004, 0.0005), ([(99, 1.021), (90, 1.031)], 0.004, 0.0005),
                           ([(99, 1.026), (91, 1.039)], 0.004, 0.0005)):
            c = curve(tab, 14)
            p, n = on_phi(cloth, c[:, 0], c[:, 1], s)
            add(lm.bump(p, n, w, hh), "tela")
        strap, rig, anc = bow(cloth, s, trunk)
        add(strap[0], strap[1])
        for mesh, zone in rig:
            rigid(mesh, zone, anc)
    # centros y entrepierna
    y = np.linspace(0.985, 0.812, 40)
    add(tr.sweep(*flat(cloth, np.c_[np.zeros(40), y], 1), tri(0.0016, 0.0007)), "costuras")
    y = np.linspace(1.198, 0.80, 80)
    add(tr.sweep(*flat(cloth, np.c_[np.zeros(80), y], -1), tri(0.0016, 0.0007)), "costuras")
    q, n = sheet.on(np.c_[np.linspace(-0.014, 0.014, 10), np.full(10, 0.774), np.full(10, 0.02)])
    add(tr.sweep(q, n, tri(0.0016, 0.0007)), "costuras")
    # hebilla y cremallera
    meshes, anc = buckle(trunk)
    for mesh, zone in meshes:                        # las presillas son de tela: siguen a la piel de debajo
        if zone == "metal":
            rigid(mesh, zone, anc)
        else:
            mv = np.asarray(mesh[0], float)
            parts.append((mv, mesh[1], zone, sud.nearest_skin(mv, 8, trunk), True, None, None, None))
    meshes, anc = zipper(cloth, trunk)
    for mesh, zone, on_cloth in meshes:
        add(mesh, zone) if on_cloth else rigid(mesh, zone, anc)
    for zone in ZONES:
        nv = sum(len(p[0]) for p in parts if (p[2] == zone if isinstance(p[2], str) else zone == "tela"))
        print("   %-9s %6d vértices" % (zone, nv))
    lm.write(parts, OUT, PID, "claude_traje_top", "Body corsé negro con lazos (pruebas)", NAME, [0.25, 0.25, 0.25], ZONES)


if __name__ == "__main__":
    main()
