"""Conjunto amarillo cyberdeportivo: top de cuello embudo, mangas abullonadas y mallas con franja
(ficha: planos/fichas/conjunto_amarillo_cyberdeportivo.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_conjunto_amarillo.py [--ref CARPETA]
Escribe godot/packs/claude_conjunto_amarillo/: tres piezas, cada una con su mapa del cuerpo.
Con --ref escribe además en CARPETA cada pieza sin mapa (formas horneadas) para comparar_mapa.
- Top («ropa_torso»): piel recortada (sisa americana, sin hombros) a 2,5 mm, caída recta bajo el pecho y puente entre
  los pechos (los del top neos); cuello embudo con forro, canalé del bajo, cremallera con cursor y tirador, correa
  con presilla y hebilla, almendras del pecho, cordones y costuras.
- Mangas («accesorio»): rejilla (t, ψ) alrededor del eje del brazo, abullonada, con frunces junto al puño; apartada de
  la piel (clear_arm); pesos por t. Puño de canalé, cremallera, costura y adorno (disco con ojo, varillas y puntos).
- Mallas («ropa_piernas»): como el short de cuero: piel separada 2 mm sin alisar, puente en el surco del glúteo;
  cinturilla en escalón, cordones del bajo, costuras y franja blanca en el costado.
Zonas: top (0,0,0) tela, r canalé, g forro, b correa, r+g metal, r+b adorno; mangas (0,0,0) tela, r puño, g adorno,
b metal; mallas (0,0,0) tela, r cinturilla, g franja.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_short_cuero", "claude_traje_sexy_neos", "claude_medias_danza"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_short_cuero as sc
import generar_traje_sexy_neos as ns

tt, lm, v3, v2, bl, sud, tr, bk, ct, tf = sc.tt, sc.lm, sc.v3, sc.v2, sc.bl, sc.sud, sc.tr, sc.bk, sc.ct, sc.tf
cs, vm = tt.cs, lm.vm
P0, F0, unit, smooth = sc.P0, sc.F0, sc.unit, sc.smooth
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_conjunto_amarillo"
ns.OUT = OUT
PACK_ID, PACK_NAME = "claude_conjunto_amarillo", "Conjunto amarillo: top, mangas y mallas (pruebas)"
Z_TOP = {"tela": (0, 0, 0, 1), "canale": (1, 0, 0, 1), "forro": (0, 1, 0, 1), "correa": (0, 0, 1, 1),
         "metal": (1, 1, 0, 1), "adorno": (1, 0, 1, 1)}
Z_SLV = {"tela": (0, 0, 0, 1), "puno": (1, 0, 0, 1), "adorno": (0, 1, 0, 1), "metal": (0, 0, 1, 1)}
Z_LEG = {"tela": (0, 0, 0, 1), "cinturilla": (1, 0, 0, 1), "franja": (0, 1, 0, 1)}
Z0 = 0.025
sc.TRUNK_TRIS = sc.tris(sc.TRUNK_T & (P0[:, 1] > 0.05) & (P0[:, 1] < 1.55))
NECK_TRIS = sc.tris(sc.TRUNK_T & (P0[:, 1] > 1.30) & (P0[:, 1] < 1.55))
# ---- top
GAP = 0.0025
SISA_F = [(1.205, 0.160), (1.225, 0.140), (1.260, 0.132), (1.295, 0.120), (1.330, 0.105), (1.360, 0.090), (1.391, 0.075),
          (1.50, 0.060)]                                      # (y, |x|)
SISA_B = [(1.205, 0.160), (1.225, 0.138), (1.265, 0.127), (1.300, 0.115), (1.335, 0.100), (1.375, 0.085), (1.413, 0.070),
          (1.50, 0.055)]
NPHI = [0, 30, 60, 90, 120, 150, 180]
NECK_LO = [1.380, 1.384, 1.393, 1.404, 1.413, 1.419, 1.421]
NECK_HI = [1.418, 1.424, 1.440, 1.462, 1.482, 1.495, 1.500]
NECK_RLO = [0.058, 0.060, 0.061, 0.077, 0.090, 0.069, 0.064]
NECK_RHI = [0.085, 0.085, 0.085, 0.085, 0.085, 0.082, 0.080]
NECK_T, NECK_GAP = 0.0030, 0.004
RIB_Y0, RIB_Y1, RIB_N, RIB_T, RIB_H = 1.060, 1.100, 140, 0.0030, 0.0008
STRAP_W, STRAP_T, STRAP_U = 0.018, 0.0025, 0.42
BUCKLE = dict(y=1.396, w=0.028, h=0.026, sec=0.0035, r=0.004)
ALMOND = dict(inner=(0.022, 1.212), outer=(0.110, 1.232), top=1.240, bot=1.206, xm=0.064)
PRIN_F = [(0.130, 1.280), (0.105, 1.235), (0.082, 1.190), (0.068, 1.140), (0.066, 1.100)]
PRIN_B = [(0.127, 1.290), (0.095, 1.220), (0.076, 1.160), (0.072, 1.100)]
SEAM = lambda: sc.tri(0.0012, 0.0006)
DROP_MIX = 0.0                                                # caída bajo el pecho: cuánto sigue al pecho abajo
# ---- mangas
T0, T_CUFF, T_END = 0.35, 1.88, 2.06
SL_T = [0.35, 0.55, 0.80, 1.00, 1.25, 1.50, 1.70, 1.82, 1.88]
SL_R = [None, 0.058, 0.072, 0.085, 0.096, 0.100, 0.092, 0.068, None]
NPSI, NT = 64, 48
PUFF_SHIFT = 0.010
PLEATS, PLEAT_D = 12, 0.006
CUFF_RIBS = 48
ZIP_PSI, ZIP_T1 = 120, 1.30
DISC_T, DISC_PSI = 1.62, 45
# ---- mallas
LEG_GAP, LEG_GAP_HEM, HEM_Y = 0.0020, 0.0025, 0.105
WB_PHI, WB_TOP, WB_BOT = [0, 45, 90, 135, 180], [1.015, 1.017, 1.020, 1.023, 1.025], [0.970, 0.972, 0.975, 0.978, 0.980]
WB_OUT = 0.0035
LEG_AXIS = [(0.74, 0.102, 0.040), (0.70, 0.108, 0.044), (0.65, 0.114, 0.045), (0.60, 0.119, 0.044), (0.55, 0.126, 0.043),
            (0.49, 0.136, 0.039), (0.43, 0.153, 0.016), (0.35, 0.164, 0.007), (0.30, 0.167, 0.007), (0.25, 0.172, 0.009),
            (0.20, 0.178, 0.011), (0.14, 0.184, 0.014), (0.10, 0.185, 0.020)]


def phi(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - Z0))


def arm_v(V):
    return np.maximum(V[:, 4], V[:, 5]) > 0.5


def offset(V, gap):
    q, _, _, n = bk.on_skin(V)
    return bk.push_out(q + n * gap, gap)


def skin_anchor(v):
    _, si, sw, _ = bk.on_skin(np.asarray(v, float))
    return si, sw


def tri_anchor(mask):
    """Anclas del triángulo de piel más cercano entre los de la máscara (como bk.on_skin, solo en esa zona)."""
    Fm = F0[mask[F0].all(1)]
    tree = cKDTree(P0[Fm].mean(1))

    def f(p, k=16):
        p = np.asarray(p, float)
        ti = tree.query(p, k=k)[1]
        T = P0[Fm[ti]]
        e1, e2, r = T[:, :, 1] - T[:, :, 0], T[:, :, 2] - T[:, :, 0], p[:, None] - T[:, :, 0]
        d11, d12, d22 = (e1 * e1).sum(-1), (e1 * e2).sum(-1), (e2 * e2).sum(-1)
        r1, r2 = (r * e1).sum(-1), (r * e2).sum(-1)
        den = d11 * d22 - d12 ** 2
        v, w = (d22 * r1 - d12 * r2) / den, (d11 * r2 - d12 * r1) / den
        b = np.clip(np.stack([1 - v - w, v, w], -1), 0, None)
        b /= b.sum(-1, keepdims=True)
        q = (T * b[..., None]).sum(2)
        j = np.linalg.norm(p[:, None] - q, axis=-1).argmin(1)
        i = np.arange(len(p))
        return Fm[ti[i, j]], b[i, j]
    return f


NECK_ANCHOR = tri_anchor((sud.arm_w < 0.3) & ~sud.hand_like & (sud.main_bone != "Head") & (P0[:, 1] > 1.30))
ARM_ANCHOR = {s: tri_anchor(((sud.arm_w > 0.5) | sud.hand_like) & (np.sign(P0[:, 0]) == g)) for s, g in sud.SIDES.items()}


def box(c, U, V, N, size):
    """Caja de 8 vértices (dientes de cremallera)."""
    s = np.array([[i, j, k] for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)], float) * np.asarray(size) / 2
    v = c + s[:, :1] * U + s[:, 1:2] * V + s[:, 2:] * N
    f = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6],
                  [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
    return cs.orient_closed(v, f)


def merge(meshes):
    V, F, base = [], [], 0
    for v, f in meshes:
        V.append(np.asarray(v, float)); F.append(np.asarray(f) + base); base += len(v)
    return np.concatenate(V), np.concatenate(F)


def grid_faces(nr, nc, close_r=False, close_c=True):
    i, j = np.meshgrid(np.arange(nr if close_r else nr - 1), np.arange(nc if close_c else nc - 1), indexing="ij")
    a, b = i * nc + j, i * nc + (j + 1) % nc
    c, d = ((i + 1) % nr) * nc + j, ((i + 1) % nr) * nc + (j + 1) % nc
    return np.r_[np.stack([a, c, b], -1).reshape(-1, 3), np.stack([b, c, d], -1).reshape(-1, 3)]


def outward(V, F, dirs):
    """Caras hacia fuera (dirs: hacia fuera en cada vértice)."""
    return F if (sud.vertex_normals(V, F) * dirs).sum(1).mean() > 0 else F[:, ::-1]


def ray_r(o, d, T, last=False):
    """Distancia de cada rayo a la piel (nan si no corta)."""
    return tf.cast(o, d, T, last)


# =============================== TOP ===============================
def neck_lo(f):
    return np.interp(f, NPHI, NECK_LO)


def top_keep_cut(V):
    p = V[:, :3]
    x, y, f = np.abs(p[:, 0]), p[:, 1], phi(p)
    fr = smooth((95 - f) / 30 + 0.5)
    xl = np.interp(y, *zip(*SISA_F)) * fr + np.interp(y, *zip(*SISA_B)) * (1 - fr)
    sisa = np.where(y > 1.205, x - xl, -1.0)
    neck = y - (neck_lo(f) + 0.006)
    low = (RIB_Y1 - 0.006) - y
    return np.maximum.reduce([sisa, neck, low, np.where(arm_v(V), 1.0, -1.0)])


def top_body():
    V, F, loops = ct.cut_skin([top_keep_cut], (1.08, 1.45), refine=1)
    O = offset(V, GAP)
    skin = O.copy()
    O, moved = ns.drop_front(O)                      # puente entre los pechos y caída…
    O = diagonal(O, skin, moved)                     # …en recta del pecho al canto del canalé (ficha), no vertical
    O = ns.smooth_moved(O, F, moved, loops)
    si, sw = lm.cloth_anchors(O, GAP)
    # la caída bajo el pecho: mezcla de la piel de debajo y la más cercana (el pecho); solo una de las dos, o la
    # atraviesa un pecho grande o la arrastra hasta la tripa
    _, s1, w1, _ = bk.on_skin(O)
    s2, w2 = sud.nearest_skin(O, 5)
    w = DROP_MIX + (1 - DROP_MIX) * smooth((O[:, 1] - 1.17) / (1.205 - 1.17))[:, None]
    drop = (O[:, 2] > 0.05) & (O[:, 1] < 1.205) & (phi(O) < 75)
    si = np.where(drop[:, None], np.c_[s1, s2], si)
    sw = np.where(drop[:, None], np.c_[w1 * (1 - w), w2 * w], sw)
    return O, F, loops, si, sw


def diagonal(O, skin, moved):
    """Cada columna del delantero, bajo su punto más saliente, va en recta hasta el canto de arriba del canalé (al nivel
    de su cara de fuera); nunca dentro de la piel + holgura."""
    O = O.copy()
    cols = np.round(O[:, 0] / 0.004).astype(int)
    front = moved | ((O[:, 2] > 0.05) & (O[:, 1] < 1.205) & (phi(O) < 75))
    for b in np.unique(cols[front]):
        i = np.where(front & (cols == b))[0]
        if len(i) < 3:
            continue
        pk = i[np.argmax(O[i, 2])]
        lo = i[np.argmin(O[i, 1])]
        y0, z0 = O[lo, 1], skin[lo, 2] + (2 * RIB_T - GAP)
        if O[pk, 1] <= y0 + 0.01:
            continue
        seg = i[O[i, 1] < O[pk, 1]]
        u = (O[seg, 1] - y0) / (O[pk, 1] - y0)
        zl = z0 + (O[pk, 2] - z0) * u + 0.0040 * np.sin(np.pi * u)   # holgura en medio (un pecho grande baja hasta aquí)
        O[seg, 2] = np.maximum(skin[seg, 2], zl)
    return O


def neck_rows():
    """(u, cara) del perfil del cuello: fuera de abajo a arriba, canto redondo, dentro de arriba abajo, canto de abajo."""
    rows = [(u, "out") for u in np.linspace(0, 1, 7)]
    rows += [(1.0 + 0.04, "top")]
    rows += [(u, "in") for u in np.linspace(1, 0, 7)]
    rows += [(-0.04, "bot")]
    return rows


def neck():
    """Embudo en rejilla (φ × perfil): radio de la tabla, nunca a menos de 4 mm + grosor de la piel."""
    f = np.linspace(-180, 180, 65)[:-1]
    af = np.abs(f)
    a = np.radians(f)
    d = np.c_[np.sin(a), np.zeros(len(f)), np.cos(a)]
    rows = neck_rows()
    G = np.zeros((len(rows), len(f), 3))
    zone = []
    for k, (u, face) in enumerate(rows):
        uu = np.clip(u, 0, 1)
        y = np.interp(af, NPHI, NECK_LO) + uu * (np.interp(af, NPHI, NECK_HI) - np.interp(af, NPHI, NECK_LO))
        o = np.c_[np.zeros(len(f)), y, np.full(len(f), Z0)]
        rs = np.nan_to_num(ray_r(o, d, NECK_TRIS), nan=0.0)
        R = np.interp(af, NPHI, NECK_RLO) + uu * (np.interp(af, NPHI, NECK_RHI) - np.interp(af, NPHI, NECK_RLO))
        R = np.maximum(R, rs + NECK_GAP + NECK_T)
        r = {"out": R, "in": R - NECK_T, "top": R - NECK_T / 2, "bot": R - NECK_T / 2}[face]
        dy = {"top": NECK_T / 2, "bot": -NECK_T / 2}.get(face, 0.0)
        G[k] = o + d * r[:, None] + [0, dy, 0]
        zone.append("forro" if face in ("in",) else "tela")
    V, F = G.reshape(-1, 3), grid_faces(len(rows), len(f), True, True)
    v, f_ = cs.orient_closed(V, F)
    Z = np.repeat([Z_TOP[z] for z in zone], len(f), 0)
    return (v, f_), Z, G


def neck_surface(G, u_frac):
    """Punto de la cara de fuera del cuello a la fracción u de su alto (por columna) y su normal."""
    rows = [k for k, (u, face) in enumerate(neck_rows()) if face == "out"]
    us = np.linspace(0, 1, len(rows))
    k = np.clip(np.searchsorted(us, u_frac) - 1, 0, len(rows) - 2)
    t = (u_frac - us[k]) / (us[k + 1] - us[k])
    p = G[rows[k]] * (1 - t) + G[rows[k + 1]] * t
    up = G[rows[k + 1]] - G[rows[k]]
    radial = unit(np.c_[p[:, 0], np.zeros(len(p)), p[:, 2] - Z0])
    side = unit(np.cross(up, radial))
    n = unit(np.cross(side, up))
    n *= np.sign((n * radial).sum(1, keepdims=True))
    return p, n


def rib_band(phis, y0, y1, inner, thick, ribs_per, rib_h, close=True):
    """Canalé alrededor del tronco: rejilla (φ × perfil) de y0 a y1, cara de dentro a inner de la piel, canto de abajo
    redondo y vuelta por dentro de 6 mm; costillas en las columnas pares."""
    a = np.radians(phis)
    d = np.c_[np.sin(a), np.zeros(len(a)), np.cos(a)]
    rib = np.where(np.arange(len(phis)) % 2 == 0, rib_h, 0.0)
    prof = [(y, inner + thick, True) for y in np.linspace(y1, y0 + thick / 2, 5)]
    prof += [(y0, inner + thick / 2, False)]
    prof += [(y, inner, False) for y in np.linspace(y0 + thick / 2, y0 + 0.006, 2)]
    G = np.zeros((len(prof), len(phis), 3))
    for k, (y, off, outer) in enumerate(prof):
        o = np.c_[np.zeros(len(a)), np.full(len(a), y), np.full(len(a), Z0)]
        r = ray_r(o, d, sc.TRUNK_TRIS, True)
        ok = np.isfinite(r)
        r = np.interp(np.arange(len(r)), np.where(ok)[0], r[ok])
        G[k] = o + d * (r + off + (rib if outer else 0))[:, None]
    F = grid_faces(len(prof), len(phis), True, close)
    return G.reshape(-1, 3), F


def zipper_top(sheet_all):
    """Cinta y dientes por el centro de delante, del canto del cuello al bajo del canalé."""
    out = []
    y = np.linspace(1.416, RIB_Y0 + 0.001, 70)
    for sg in (1, -1):
        p, n = sheet_all.flat(np.c_[np.full(70, sg * 0.0025), y], 1)
        out.append(tr.sweep(p + n * 0.0010, n, tr.rect(-0.0003, 0.0003, 0.0025)))
    teeth = []
    for k, yy in enumerate(np.arange(RIB_Y0 + 0.003, 1.404, 0.004)):
        p, n = sheet_all.flat(np.array([[0.0012 * (1 if k % 2 else -1), yy]]), 1)
        if len(p) == 0:
            continue
        U, V, N = tt.frame(n[0])
        teeth.append(box(p[0] + N * 0.0012, U, V, N, (0.0025, 0.0030, 0.0012)))
    out.append(merge(teeth))
    return out


def buckle_parts(G):
    """Correa (vuelta entera, punta y presilla) sobre el cuello y hebilla rígida delante."""
    p, n = neck_surface(G, STRAP_U)
    c = p + n * (0.0015 + STRAP_T / 2)
    strap = bl.closed_tube(c, n, sc.strap_prof(STRAP_W, STRAP_T, 8))
    k0 = np.argmin(np.abs(np.degrees(np.arctan2(c[:, 0], c[:, 2] - Z0))))
    seg = np.r_[np.arange(k0, k0 + 9)] % len(c)
    tip = tr.sweep(c[seg] + n[seg] * STRAP_T, n[seg], sc.strap_prof(STRAP_W, STRAP_T, 8))
    kp = seg[6]
    t_ = unit(c[(kp + 1) % len(c)] - c[kp - 1])
    w = unit(np.cross(n[kp], t_))
    ring = [(n[kp] * a + w * b) for a, b in [(-0.0004, -0.0105), (0.0058, -0.0105), (0.0058, 0.0105), (-0.0004, 0.0105)]]
    path = c[kp] + np.array(tt.curve(np.r_[ring, ring[:1]], 24))[:-1]
    loop = bl.closed_tube(path, np.tile(t_, (len(path), 1)), tr.rect(-0.00075, 0.00075, 0.0035))
    # hebilla
    U, V, N = tt.frame(n[k0])
    bc = c[k0] + N * (STRAP_T / 2 + 0.0030)
    rr = bl.round_rect(BUCKLE["w"] / 2 - BUCKLE["sec"] / 2, BUCKLE["h"] / 2 - BUCKLE["sec"] / 2, BUCKLE["r"], 5)
    frame = bc + rr[:, :1] * U + rr[:, 1:] * V
    sq = [(BUCKLE["sec"] / 2 * math.cos(x), BUCKLE["sec"] / 2 * math.sin(x)) for x in np.radians([45, 135, 225, 315])]
    metal = [bl.closed_tube(frame, np.tile(N, (len(frame), 1)), sq)]
    hy = BUCKLE["h"] / 2 - BUCKLE["sec"] / 2
    bar = bc + np.outer(np.linspace(-hy, hy, 6), V)
    metal.append(tr.sweep(bar, np.tile(N, (6, 1)), sq))
    prong = bc + np.outer(np.linspace(0, -(BUCKLE["w"] / 2 - BUCKLE["sec"]), 6), U) + N * 0.0005
    metal.append(tr.sweep(prong, np.tile(N, (6, 1)), [(0.00125 * math.cos(x), 0.00125 * math.sin(x))
                                                     for x in np.radians([0, 90, 180, 270])]))
    return [strap, tip, loop], metal, (bc, N, U, V)


def zipper_head(bc, N, U, V, sheet_all):
    """Cursor sobre la cinta y tirador colgando por delante de la hebilla (rígidos)."""
    p, n = sheet_all.flat(np.array([[0.0, 1.411]]), 1)
    U2, V2, N2 = tt.frame(n[0])
    cur = tt.rbox(p[0] + N2 * 0.0025, U2, V2, N2, (0.009, 0.010, 0.003))
    top = bc + N * (BUCKLE["sec"] / 2 + 0.0020 + 0.00075) - V * 0.004
    plate = tt.rbox(top - V * 0.005, U, V, N, (0.008, 0.010, 0.0015))
    rr = bl.round_rect(0.003, 0.005, 0.0015, 3)
    lo = top - V * 0.015 + rr[:, :1] * U + rr[:, 1:] * V
    ring = bl.closed_tube(lo, np.tile(N, (len(lo), 1)), tr.rect(-0.00075, 0.00075, 0.001))
    return [cur, plate, ring]


def almond(sheet, sg):
    """Parche en almendra sobre el pecho (rejilla u × v, puntas afiladas), con grosor y canto redondo."""
    xi, yi = ALMOND["inner"]
    xo, yo = ALMOND["outer"]
    u = np.linspace(0, 1, 18)
    x = xi + (xo - xi) * u
    yc = yi + (yo - yi) * u
    hw = np.sin(np.pi * u) ** 0.8
    top = yc + (ALMOND["top"] - (yi + (yo - yi) * 0.48)) * hw
    bot = yc - ((yi + (yo - yi) * 0.48) - ALMOND["bot"]) * np.sin(np.pi * u) ** 1.2
    v = np.linspace(0, 1, 5)
    X = np.repeat(x[None], len(v), 0)
    Y = bot[None] + (top - bot)[None] * v[:, None]
    p, n = sheet.flat(np.c_[sg * X.ravel(), Y.ravel()], 1)
    O = p + n * 0.0012
    F = grid_faces(len(v), len(u), False, False)
    if sg < 0:
        F = F[:, ::-1]
    vv, ff, _ = v2.edge_sheet(O, F, np.zeros(len(O), bool), 0.0012)
    return vv, ff


def top():
    O, F, loops, si, sw = top_body()
    parts = []
    sisa = [lp for lp in loops if O[lp, 1].mean() > 1.15 and np.abs(O[lp, 0]).mean() > 0.05]
    inner = cKDTree(O[np.concatenate(sisa)]).query(O)[0] < 0.012
    v, f, src = v2.edge_sheet(O, F, inner, 0.0010)
    parts.append((v, f, "tela", (si[src], sw[src]), True, None))
    cloth = tf.Cloth(O, F, si, sw)
    neck_anchor = NECK_ANCHOR                        # su triángulo de cuello u hombro (sigue al trapecio si crece)
    (nv, nf), NZ, G = neck()
    parts.append((nv, nf, NZ, neck_anchor(nv), True, None))
    rv, rf = rib_band(np.linspace(1.5, 358.5, 2 * RIB_N), RIB_Y0, RIB_Y1, RIB_T, RIB_T, 2, RIB_H, False)
    rf = outward(rv, rf, np.c_[rv[:, 0], np.zeros(len(rv)), rv[:, 2] - Z0])       # abierto delante
    parts.append(ns.anchored((rv, rf), "canale", skin_anchor))
    # superficie de delante para apoyar cremallera, cursor y almendras: tela + cuello + canalé
    allv, allf = merge([(O, F), (nv, nf), (rv, rf)])
    sheet_all = v2.Sheet(allv, allf)
    for m in zipper_top(sheet_all):
        parts.append(ns.anchored(m, "metal", skin_anchor))
    straps, metal, (bc, N, U, V) = buckle_parts(G)
    for m in straps:
        parts.append(ns.anchored(m, "correa", neck_anchor))
    anc = skin_anchor(bc[None])
    rigid = lambda m: (np.asarray(m[0], float), m[1], "metal",
                       (np.tile(anc[0], (len(m[0]), 1)), np.tile(anc[1], (len(m[0]), 1))), False, None)
    for m in metal + zipper_head(bc, N, U, V, sheet_all):
        parts.append(rigid(m))
    sheet = v2.Sheet(O, F)
    for sg in (1, -1):
        parts.append(ns.anchored(almond(sheet, sg), "adorno", cloth.anchors))
    # cordones de las sisas y del canto libre del cuello
    for lp in sisa:
        p = sheet.on(v3.smooth_path(O[lp], 0.005, 6, 0.5))[0]
        n, sd = tt.edge_frame(sheet, p)
        n = n * np.sign((n * bk.on_skin(p)[3]).sum(1, keepdims=True))
        parts.append(ns.anchored(tt.band(p, n, sd, 0.0030, 0.0015, 0.0003, True, 6), "tela", cloth.anchors))
    rows = [k for k, (u, face) in enumerate(neck_rows()) if face == "bot"]
    fcol = np.linspace(-180, 180, 65)[:-1]
    for sg in (1, -1):
        k = np.where((sg * fcol >= 55) & (sg * fcol <= 125))[0]
        p = G[rows[0], k]
        radial = unit(np.c_[p[:, 0], np.zeros(len(p)), p[:, 2] - Z0])
        parts.append(ns.anchored(tr.sweep(p, radial, [(0.00075 * math.cos(x), 0.0015 * math.sin(x))
                                                     for x in np.linspace(0, 2 * np.pi, 6, endpoint=False)]),
                                 "tela", neck_anchor))
    # costuras
    for sg in (1, -1):
        for tab, s in ((PRIN_F, 1), (PRIN_B, -1)):
            p, n = sheet.flat(tt.curve(np.asarray(tab) * [sg, 1], 30), s)
            parts.append(ns.anchored(tr.sweep(p, n, SEAM()), "tela", cloth.anchors))
        y = np.linspace(1.203, RIB_Y1 - 0.002, 20)
        q, n = sc.trunk_at(np.full(20, sg * 95.0), y)
        parts.append(ns.anchored(tr.sweep(q + n * (GAP + 0.0001), n, SEAM()), "tela", cloth.anchors))
    p, n = sheet_all.flat(np.c_[np.zeros(60), np.linspace(1.498, RIB_Y1 + 0.001, 60)], -1)
    parts.append(ns.anchored(tr.sweep(p + n * 0.0001, n, SEAM()), "tela", skin_anchor))
    f = np.linspace(-178, 178, 120)
    q, n = sc.trunk_at(f, np.full(len(f), RIB_Y1 + 0.001))
    parts.append(ns.anchored(tr.sweep(q + n * (RIB_T * 2 + 0.0002), n, SEAM()), "tela", skin_anchor))
    return parts


# =============================== MANGAS ===============================
def arm_frame(side):
    a = sud.ARM[side]
    sg = sud.SIDES[side]
    pts = np.array([a["upper"], a["lower"], a["hand"]])

    def at(t):
        t = np.asarray(t, float)
        k = np.clip(np.floor(t).astype(int), 0, 1)
        o = pts[k] + (pts[k + 1] - pts[k]) * (t - k)[..., None]
        d0, d1 = unit(pts[1] - pts[0]), unit(pts[2] - pts[1])
        w = smooth((t - 0.85) / 0.30)[..., None]                 # sin quiebro en el codo
        d = unit(d0 * (1 - w) + d1 * w)
        out = unit(np.array([sg, 0, 0.0]) - d * (d[..., :1] * sg))
        front = unit(np.cross(out, d) * sg)
        front *= np.sign(front[..., 2:3] + 1e-9)
        return o, d, front, out
    return at


def arm_tris(side):
    sg = sud.SIDES[side]
    return sc.tris(((sud.arm_w > 0.5) | sud.hand_like) & (np.sign(P0[:, 0]) == sg))


def sleeve_grid(side):
    at = arm_frame(side)
    T = arm_tris(side)
    ts = np.linspace(T0, T_CUFF, NT)
    psi = np.linspace(0, 360, NPSI + 1)[:-1]
    a = np.radians(psi)
    G = np.zeros((NT, NPSI, 3))
    for i, t in enumerate(ts):
        o, d, fr, out = at(np.full(NPSI, t))
        dirs = unit(fr * np.cos(a)[:, None] + out * np.sin(a)[:, None])
        rs = ray_r(o, dirs, T)
        ok = np.isfinite(rs)
        rs = np.interp(np.arange(NPSI), np.where(ok)[0], rs[ok], period=NPSI)
        tab = np.interp(t, [x for x, r in zip(SL_T, SL_R) if r], [r for r in SL_R if r])
        w0 = smooth((t - T0) / 0.15) * smooth((T_CUFF - t) / 0.12)
        shift = PUFF_SHIFT * np.clip(1 - abs(t - 1.5) / 0.5, 0, 1) * (t > 1.0) * (t < 1.82)
        c = o + out * shift
        base = rs + np.where(t < 1.0, 0.004, 0.008) * (1 - w0)
        r = base * (1 - w0) + np.maximum(tab, rs + 0.006) * w0
        pleat = PLEAT_D * smooth((t - 1.70) / 0.18) * (0.5 - 0.5 * np.cos(a * PLEATS))
        G[i] = c + dirs * (r - pleat)[:, None]
    V, F = G.reshape(-1, 3), grid_faces(NT, NPSI)
    F = outward(V, F, V - np.repeat(G.mean(1), NPSI, 0))
    G = lm.clear_arm(G, F, side, gap=0.005)            # la piel del brazo y la mano, por dentro de la manga
    return G.reshape(-1, 3), F, np.repeat(ts, NPSI), G


def surf_at(G, ts, t, psi):
    """Punto y normal de la manga en (t, ψ) por interpolación de la rejilla."""
    fi = np.interp(t, ts, np.arange(len(ts)))
    fj = (np.asarray(psi) % 360) / 360 * NPSI
    i0 = np.clip(np.floor(fi).astype(int), 0, len(ts) - 2)
    j0 = np.floor(fj).astype(int) % NPSI
    j1 = (j0 + 1) % NPSI
    u, v = fi - i0, fj - np.floor(fj)
    P = lambda i, j: G[i, j]
    p = (P(i0, j0) * ((1 - u) * (1 - v))[:, None] + P(i0 + 1, j0) * (u * (1 - v))[:, None]
         + P(i0, j1) * ((1 - u) * v)[:, None] + P(i0 + 1, j1) * (u * v)[:, None])
    dt = P(i0 + 1, j0) - P(i0, j0)
    dp = P(i0, j1) - P(i0, j0)
    n = unit(np.cross(dt, dp))
    o = G[i0].mean(1)
    n *= np.sign(((p - o) * n).sum(1, keepdims=True))
    return p, n


def disc_patches(G, ts, side, L_fore):
    """Adorno de la manga en (w, s) locales: disco con ojo, tres varillas con bola y cinco puntos."""
    c_p, _ = surf_at(G, ts, np.array([DISC_T]), np.array([DISC_PSI]))
    r_loc = np.linalg.norm(c_p[0] - arm_frame(side)(np.array([DISC_T]))[0][0])

    def to3d(w, s, lift=0.0012):
        p, n = surf_at(G, ts, DISC_T - s / L_fore, DISC_PSI + np.degrees(w / r_loc))
        return p + n * lift

    meshes = []

    def patch(W, S, F):
        O = to3d(W.ravel(), S.ravel())
        v, f, _ = v2.edge_sheet(O, F, np.zeros(len(O), bool), 0.0012)
        meshes.append((v, f))

    ang = np.linspace(0, 2 * np.pi, 33)[:-1]
    eye = np.c_[0.016 * np.cos(ang), 0.010 * np.sign(np.sin(ang)) * np.abs(np.sin(ang)) ** 0.8]
    rad = np.linspace(0, 1, 4)[:, None]
    ring = eye[None] * (1 - rad[..., None]) + 0.045 * np.stack([np.cos(ang), np.sin(ang)], -1)[None] * rad[..., None]
    patch(ring[..., 0], ring[..., 1], grid_faces(4, len(ang)))

    def dot(cw, cs_, dia):
        a = np.linspace(0, 2 * np.pi, 13)[:-1]
        W = np.r_[cw, cw + dia / 2 * np.cos(a)]
        S = np.r_[cs_, cs_ + dia / 2 * np.sin(a)]
        F = np.array([[0, 1 + k, 1 + (k + 1) % 12] for k in range(12)])
        patch(W, S, F)
    for d_ in (45, 135, 225):
        e = np.array([math.cos(math.radians(d_)), math.sin(math.radians(d_))])
        nrm = np.array([-e[1], e[0]])
        L = np.linspace(0.043, 0.075, 6)[None]
        side_off = np.linspace(-0.0035, 0.0035, 2)[:, None]
        W = e[0] * L + nrm[0] * side_off
        S = e[1] * L + nrm[1] * side_off
        patch(W, S, grid_faces(2, 6, False, False))
        dot(*(e * 0.083), 0.016)
    for cw, cs_, dia in ((-0.040, 0.075, 0.016), (-0.012, 0.085, 0.010), (0.012, 0.092, 0.008), (0.035, 0.080, 0.012),
                         (0.060, 0.050, 0.018)):
        dot(cw, cs_, dia)
    return meshes


def sleeve_parts(side):
    at = arm_frame(side)
    a = sud.ARM[side]
    L_fore = np.linalg.norm(a["hand"] - a["lower"])
    V, F, tv, G = sleeve_grid(side)
    ts = np.linspace(T0, T_CUFF, NT)
    anc = ARM_ANCHOR[side]                           # su triángulo del brazo (con músculo, la de los 8 se quedaba dentro)
    jw_t = lambda t: bl.top4(vm.bell_weights(np.asarray(t, float), side))
    parts = []
    inner = np.zeros(len(V), bool)
    inner[:NPSI * 4] = True
    v, f, src = v2.edge_sheet(V, F, inner, 0.0010)
    parts.append((v, f, "tela", anc(v), True, jw_t(tv[src])))

    def t_of(mv):
        return tv[cKDTree(V).query(mv)[1]]

    def add(mesh, zone, t):
        mv = np.asarray(mesh[0], float)
        t = np.asarray(t, float)
        tt_ = np.full(len(mv), float(t)) if t.ndim == 0 else (t if len(t) == len(mv) else t_of(mv))
        parts.append((mv, mesh[1], zone, anc(mv), True, jw_t(tt_)))
    # cordón de la boca
    p = G[0]
    m = bl.closed_tube(p, np.tile(at(np.array([T0]))[1][0], (NPSI, 1)),
                       [(0.0015 * math.cos(x), 0.0015 * math.sin(x)) for x in np.linspace(0, 2 * np.pi, 6, endpoint=False)])
    add(m, "tela", T0)
    # costura en ψ = 200
    tt_s = np.linspace(T0 + 0.01, T_CUFF - 0.005, 40)
    p, n = surf_at(G, ts, tt_s, np.full(40, 200.0))
    add(tr.sweep(p + n * 0.0001, n, SEAM()), "tela", tt_s)
    # puño de canalé: anillos desde el eje
    T = arm_tris(side)
    cols = 2 * CUFF_RIBS
    psi = np.radians(np.linspace(0, 360, cols + 1)[:-1])
    rib = np.where(np.arange(cols) % 2 == 0, 0.0008, 0.0)
    prof = [(t, 0.005 + 0.003, True) for t in np.linspace(T_CUFF - 0.02, T_END - 0.008, 5)]
    prof += [(T_END, 0.005 + 0.0015, False)]
    prof += [(t, 0.005, False) for t in np.linspace(T_END - 0.008, T_END - 0.03, 2)]
    Gc = np.zeros((len(prof), cols, 3))
    for k, (t, off, outer) in enumerate(prof):
        o, d, fr, out = at(np.full(cols, t))
        dirs = unit(fr * np.cos(psi)[:, None] + out * np.sin(psi)[:, None])
        rs = ray_r(o, dirs, T)
        ok = np.isfinite(rs)
        rs = np.interp(np.arange(cols), np.where(ok)[0], rs[ok], period=cols)
        Gc[k] = o + dirs * (rs + off + (rib if outer else 0))[:, None]
    cv, cf = cs.orient_closed(Gc.reshape(-1, 3), grid_faces(len(prof), cols, True, True))
    add((cv, cf), "puno", np.repeat([p_[0] for p_ in prof], cols))
    # cremallera (de la boca a t = 1,30), cursor y tirador
    tz = np.linspace(T0 + 0.005, ZIP_T1, 50)
    for dpsi in (-2.5, 2.5):
        p, n = surf_at(G, ts, tz, np.full(50, ZIP_PSI + dpsi * 0.9))
        add(tr.sweep(p + n * 0.0010, n, tr.rect(-0.0003, 0.0003, 0.00225)), "metal", tz)
    teeth, tteeth = [], []
    for k, t in enumerate(np.arange(T0 + 0.01, ZIP_T1 - 0.02, 0.0045 / 0.242)):
        p, n = surf_at(G, ts, np.array([t]), np.array([ZIP_PSI + (0.6 if k % 2 else -0.6)]))
        U, Vv, N = tt.frame(n[0])
        teeth.append(box(p[0] + N * 0.0012, U, Vv, N, (0.0022, 0.0030, 0.0012)))
        tteeth.append(np.full(8, t))
    add(merge(teeth), "metal", np.concatenate(tteeth))
    p, n = surf_at(G, ts, np.array([ZIP_T1 - 0.01, ZIP_T1 + 0.06]), np.full(2, float(ZIP_PSI)))
    U, Vv, N = tt.frame(n[0], up=unit(p[0] - p[1]))
    rigid_anc = anc(p[:1])
    rig = [tt.rbox(p[0] + N * 0.0025, U, Vv, N, (0.008, 0.009, 0.003))]
    rr = bl.round_rect(0.0035, 0.009, 0.002, 3)
    tab_c = p[0] - Vv * 0.012 + N * 0.0015
    rig.append(bl.closed_tube(tab_c + rr[:, :1] * U + rr[:, 1:] * Vv, np.tile(N, (len(rr), 1)), tr.rect(-0.00075, 0.00075, 0.0009)))
    for m in rig:
        mv = np.asarray(m[0], float)
        parts.append((mv, m[1], "metal", (np.tile(rigid_anc[0][0], (len(mv), 1)), np.tile(rigid_anc[1][0], (len(mv), 1))),
                      False, jw_t(np.full(len(mv), ZIP_T1))))
    # adorno
    for m in disc_patches(G, ts, side, L_fore):
        add(m, "adorno", t_of(np.asarray(m[0])))
    return parts


# =============================== MALLAS ===============================
def wb(f, tab):
    return np.interp(f, WB_PHI, tab)


def legs_cut(V):
    p = V[:, :3]
    return np.maximum.reduce([p[:, 1] - (wb(phi(p), WB_BOT) + 0.006), HEM_Y - p[:, 1], np.where(arm_v(V), 1.0, -1.0)])


def legs_body():
    V, F, loops = ct.cut_skin([legs_cut], (0.09, 1.06), refine=1)
    q, _, _, n = bk.on_skin(V)
    g = LEG_GAP + (LEG_GAP_HEM - LEG_GAP) * smooth((HEM_Y + 0.010 - q[:, 1]) / 0.003)
    O = sc.bridge(bk.push_out(q + n * g[:, None], np.full(len(q), LEG_GAP)))
    si, sw = lm.cloth_anchors(O, LEG_GAP)
    return O, F, loops, si, sw


def waistband():
    def cut(V):
        p = V[:, :3]
        f = phi(p)
        return np.maximum.reduce([p[:, 1] - wb(f, WB_TOP), wb(f, WB_BOT) - p[:, 1], np.where(arm_v(V), 1.0, -1.0)])
    V, F, loops = ct.cut_skin([cut], (0.90, 1.06), refine=1)
    O = offset(V, WB_OUT)
    top = max(loops, key=lambda lp: O[lp, 1].mean())
    v, f, src = v2.edge_sheet(O, F, cKDTree(O[top]).query(O)[0] < 0.008, 0.0015)
    return v, f


def leg_axis(y):
    y = np.asarray(y, float)
    tab = LEG_AXIS[::-1]
    return np.interp(y, [r[0] for r in tab], [r[1] for r in tab]), np.interp(y, [r[0] for r in tab], [r[2] for r in tab])


def stripe_path(sg):
    """Del canto de la cinturilla en φ = 95° por el costado de la cadera y θ = 90° de la pierna hasta el bajo."""
    y_hi = np.linspace(wb(95, WB_BOT) - 0.001, 0.745, 30)
    q1, _ = sc.trunk_at(np.full(30, sg * 95.0), y_hi)
    y_lo = np.linspace(0.74, HEM_Y + 0.0045, 60)
    cx, cz = leg_axis(y_lo)
    T = np.r_[sc.LEG_TRIS[sg], sc.tris((bk.leg_weight() > 0.5) & (np.sign(P0[:, 0]) == sg) & (P0[:, 1] < 0.65))]
    q2, _ = sc.hit(np.c_[sg * cx, y_lo, cz], np.tile([sg, 0, 0.0], (60, 1)), T, True)
    q = np.r_[q1, q2]
    for _ in range(8):
        q[1:-1] = 0.5 * q[1:-1] + 0.25 * (q[:-2] + q[2:])
    return q


def legs():
    O, F, loops, si, sw = legs_body()
    parts = []
    hems = [lp for lp in loops if O[lp, 1].mean() < 0.3]
    inner = cKDTree(O[np.concatenate(hems)]).query(O)[0] < 0.006
    v, f, src = v2.edge_sheet(O, F, inner, 0.0010)
    parts.append((v, f, "tela", (si[src], sw[src]), True, None))
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    parts.append(ns.anchored(waistband(), "cinturilla", skin_anchor))
    for lp in hems:
        p = sheet.on(v3.smooth_path(O[lp], 0.005, 6, 0.5))[0]
        n, sd = tt.edge_frame(sheet, p)
        n = n * np.sign((n * bk.on_skin(p)[3]).sum(1, keepdims=True))
        parts.append(ns.anchored(tt.band(p, n, sd, 0.0025, 0.0012, 0.0003, True, 6), "tela", skin_anchor))
    # costuras: unión de la cinturilla, centro detrás y rombo de la entrepierna
    f = np.linspace(-180, 180, 151)[:-1]
    q, n = sc.trunk_at(f, wb(np.abs(f), WB_BOT) - 0.001)
    parts.append(ns.anchored(bl.closed_tube(q + n * (LEG_GAP + 0.0001), n, SEAM()), "tela", cloth.anchors))
    a = np.radians(np.linspace(-90, -235, 90))
    o = np.tile([0.0, 0.90, 0.02], (len(a), 1))
    q, n = sc.hit(o, np.c_[np.zeros(len(a)), np.sin(a), np.cos(a)], sc.TRUNK_TRIS)
    k = (q[:, 2] < 0.015) & (q[:, 1] < wb(180, WB_BOT) - 0.001)
    p, n = sheet.on(q[k] + n[k] * LEG_GAP)
    parts.append(ns.anchored(tr.sweep(p + n * 0.0001, n, SEAM()), "tela", cloth.anchors))
    front, _ = sheet.flat(np.array([[0.0, 0.815]]), 1)
    back, _ = sheet.flat(np.array([[0.0, 0.800]]), -1)
    for sg in (1, -1):
        side_pt = sheet.on(np.array([[sg * 0.020, 0.784, 0.012]]))[0]
        ctrl = np.r_[front, side_pt, back]
        path = tt.curve(ctrl, 30)
        p, n = sheet.on(path)
        parts.append(ns.anchored(tr.sweep(p + n * 0.0001, n, SEAM()), "tela", cloth.anchors))
        # franja
        q = stripe_path(sg)
        p, n = sheet.on(q)
        for _ in range(4):
            n = unit(v2.relax(n, 1, False))
        parts.append(ns.anchored(tr.sweep(p + n * 0.0007, n, sc.strap_prof(0.007, 0.0012, 6)), "franja", cloth.anchors))
    return parts


# =============================== montaje ===============================
def check(label, parts):
    I = np.concatenate([ct.pad8(p[3][0]) for p in parts])
    W = np.concatenate([ct.pad8(p[3][1]) for p in parts])
    V = np.concatenate([p[0] for p in parts])
    H = np.concatenate([((p[0] - (P0[ct.pad8(p[3][0])] * ct.pad8(p[3][1])[..., None]).sum(1))
                         * bk.normal_at(bk.SKIN_N, ct.pad8(p[3][0]), ct.pad8(p[3][1]))).sum(1) if p[4]
                        else np.zeros(len(p[0])) for p in parts])
    sc.heights(label, V, I, W, H, np.ones(len(V), bool))
    return V, I, W, H


def zone_colors(parts, zones):
    return np.concatenate([np.tile(zones[p[2]], (len(p[0]), 1)) if isinstance(p[2], str) else p[2] for p in parts])


def reference(ref, pid, parts, zones):
    """La pieza sin mapa: todas las formas horneadas como bk.write, pero con los pesos de write_piece (las mangas,
    por t): si no, con otro esqueleto (femenino, masculino) la referencia se dobla distinto."""
    V, I, W, H = check(pid, parts)
    Fs, J, Wt, base = [], [], [], 0
    for p in parts:
        Fs.append(np.asarray(p[1]) + base)
        base += len(p[0])
        j, w = sud.blend_weights(ct.pad8(p[3][0]), ct.pad8(p[3][1])) if p[5] is None else p[5]
        J.append(j); Wt.append(w)
    F = np.concatenate(Fs)
    n0 = bk.normal_at(bk.SKIN_N, I, W)
    targets = {}
    for name, d in sud.B["targets"].items():
        moved = (d[I] * W[..., None]).sum(1)
        if np.abs(moved).max() < 0.0005:
            continue
        moved += (bk.normal_at(sud.vertex_normals(P0 + d, F0), I, W) - n0) * H[:, None]
        moved[np.linalg.norm(moved, axis=1) < ns.MIN_MOVE] = 0
        if np.abs(moved).max() < 2e-4:
            continue
        targets[name] = moved.astype(np.float32)
    ref.mkdir(parents=True, exist_ok=True)
    lm.vq.write_glb(ref / (pid + ".glb"), V, sud.vertex_normals(V, F), F, np.concatenate(J), np.concatenate(Wt), targets, pid,
                    zone_colors(parts, zones))
    print("REFERENCIA %s: %d formas" % (pid, len(targets)))


def main():
    ref = Path(sys.argv[sys.argv.index("--ref") + 1]) if "--ref" in sys.argv else None
    sleeves = []
    for side in sud.SIDES:
        sleeves += sleeve_parts(side)
    cards = []
    for pid, name, color, zones, ranura, parts in (
            ("top_amarillo", "Top amarillo de cuello embudo", [0.96, 0.71, 0.17], Z_TOP, "ropa_torso", top()),
            ("mangas_amarillas", "Mangas amarillas abullonadas", [0.96, 0.71, 0.17], Z_SLV, "accesorio", sleeves),
            ("mallas_franja", "Mallas grises con franja blanca", [0.23, 0.23, 0.24], Z_LEG, "ropa_piernas", legs())):
        for zone in zones:
            nv = sum(len(p[0]) for p in parts if isinstance(p[2], str) and p[2] == zone)
            print("   %-17s %-10s %6d vértices" % (pid, zone, nv))
        cards.append(ns.write_piece(parts, pid, name, color, zones, ranura, []))
        check(pid, parts)
        if ref:
            reference(ref, pid, parts, zones)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": PACK_ID, "nombre": PACK_NAME, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, {"top_amarillo": Z_TOP, "mangas_amarillas": Z_SLV, "mallas_franja": Z_LEG})
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
