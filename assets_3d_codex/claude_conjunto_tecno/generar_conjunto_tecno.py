"""Conjunto blanco y azul tecno: chaqueta corta de cuello embudo, arnés de tirantes, body y mallas con líneas cian
(ficha: planos/fichas/conjunto_blanco_azul_tecno.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_conjunto_tecno.py [--ref CARPETA]
Escribe godot/packs/claude_conjunto_tecno/: cuatro piezas, cada una con su mapa del cuerpo.
Con --ref escribe además en CARPETA cada pieza sin mapa (formas horneadas) para comparar_mapa.
- Chaqueta («ropa_exterior»): piel separada 8 mm hasta t = 0,25 del brazo, delantero recto bajo el pecho; cuello
  embudo con solapa y forro, ribete del bajo; mangas abullonadas (rejilla t, ψ) con frunces, puño de canalé, banda y
  triángulos azul claro y clip rígido.
- Arnés («accesorio»): banda inclinada y tirantes tensos a 9,5 mm de la piel (por encima de la chaqueta), franjas,
  hebillas corredizas, presillas y pestañas.
- Body («ropa_torso»): ct.sheet a 2 mm (cuello alto, sin mangas, pierna alta), puente del surco, líneas y emblema.
- Mallas («ropa_piernas»): piel separada 4 mm (2,5 mm bajo la rodilla) sin alisar, puente del surco, cinturilla en
  escalón, líneas y emblema.
Zonas: chaqueta (0,0,0) tela, r forro, g azul claro, b puño, r+g plástico; arnés (0,0,0) correa, r franjas, g metal,
b pestañas; body (0,0,0) tela, r líneas, g emblema; mallas (0,0,0) tela, r cinturilla, g líneas, b emblema.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree, ConvexHull

HERE = Path(__file__).parent
for d in ("claude_conjunto_amarillo", "claude_arnes_sexy"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_conjunto_amarillo as ca
import generar_arnes_sexy as ar

sc, ns = ca.sc, ca.ns
tt, lm, v3, v2, bl, sud, tr, bk, ct, tf, cs, vm = ca.tt, ca.lm, ca.v3, ca.v2, ca.bl, ca.sud, ca.tr, ca.bk, ca.ct, ca.tf, ca.cs, ca.vm
P0, F0, unit, smooth = ca.P0, ca.F0, ca.unit, ca.smooth
phi, grid_faces, merge, outward, ray_r, skin_anchor = ca.phi, ca.grid_faces, ca.merge, ca.outward, ca.ray_r, ca.skin_anchor
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_conjunto_tecno"
ns.OUT = OUT
PACK_ID, PACK_NAME = "claude_conjunto_tecno", "Conjunto tecno: chaqueta, arnés, body y mallas (pruebas)"
Z_J = {"tela": (0, 0, 0, 1), "forro": (1, 0, 0, 1), "azul": (0, 1, 0, 1), "puno": (0, 0, 1, 1), "plastico": (1, 1, 0, 1)}
Z_H = {"correa": (0, 0, 0, 1), "franjas": (1, 0, 0, 1), "metal": (0, 1, 0, 1), "pestanas": (0, 0, 1, 1)}
Z_B = {"tela": (0, 0, 0, 1), "lineas": (1, 0, 0, 1), "emblema": (0, 1, 0, 1)}
Z_M = {"tela": (0, 0, 0, 1), "cinturilla": (1, 0, 0, 1), "lineas": (0, 1, 0, 1), "emblema": (0, 0, 1, 1)}
Z0 = ca.Z0
# ---- chaqueta
GAP_J, ARM_T = 0.008, 0.25
HEM_PHI, HEM_Y = [0, 90, 180], [1.112, 1.115, 1.118]
NPHI = ca.NPHI
NECK_LO = [1.380, 1.384, 1.393, 1.404, 1.413, 1.419, 1.421]
NECK_HI = [1.418, 1.424, 1.440, 1.462, 1.482, 1.495, 1.500]
NECK_RLO = [0.060, 0.062, 0.063, 0.079, 0.092, 0.071, 0.066]
NECK_RHI = [0.087, 0.087, 0.087, 0.087, 0.087, 0.084, 0.082]
NECK_T, NECK_GAP = 0.0030, GAP_J + 0.0015          # la tela del tronco (a 8 mm) queda dentro del grosor del cuello
LAP0, LAP1, LAP_DR = 9.5, -7.6, 0.0036              # solapa: el lado −X acaba en φ = +9,5°, el +X en −7,6°, encima
T0, T_TOP, T_CUFF, T_END = 0.22, 0.27, 1.88, 2.07
SL_T = [0.40, 0.70, 1.00, 1.30, 1.55, 1.72, 1.82]
SL_R = [0.066, 0.080, 0.095, 0.108, 0.112, 0.100, 0.072]
NPSI, NT = 64, 52
PLEATS, PLEAT_D, CUFF_RIBS = 14, 0.006, 44
CLIP_T = 0.525
# ---- arnés
HB_PHI, HB_BOT, HB_W = [0, 45, 90, 135, 180], [1.110, 1.116, 1.129, 1.145, 1.152], 0.022
HS_W, H_T, H_GAP = 0.024, 0.0025, 0.0095
TIR_F = [(0.112, 1.136), (0.118, 1.250), (0.122, 1.340)]
TIR_S = (0.125, 1.395)
TIR_B = [(0.118, 1.340), (0.108, 1.250), (0.105, 1.165)]
BUCK_Y = (1.300, 1.320)
# ---- body
GAP_BODY = 0.0020
BF = [(0.778, 0.008), (0.786, 0.020), (0.800, 0.032), (0.830, 0.050), (0.870, 0.072), (0.910, 0.097), (0.950, 0.122),
      (0.985, 0.142), (1.000, 0.200)]
BB = [(0.778, 0.008), (0.785, 0.030), (0.800, 0.060), (0.830, 0.095), (0.870, 0.125), (0.920, 0.140), (0.985, 0.150),
      (1.000, 0.200)]
LINE_F = [(78, 1.205), (66, 1.120), (60, 1.050), (68, 0.995), (80, 0.975)]
LINE_B = [(102, 1.205), (115, 1.120), (120, 1.050), (112, 0.995), (100, 0.975)]
# ---- mallas
ca.WB_TOP = [1.120, 1.121, 1.122, 1.124, 1.125]
ca.WB_BOT = [1.090, 1.091, 1.092, 1.094, 1.095]
ca.HEM_Y = 0.100
WB_OUT, WB_THICK = 0.0055, 0.0015
LG_HI, LG_LO, LG_HEM = 0.0040, 0.0025, 0.0015
ALL_T = sc.tris(~sud.hand_like & (sud.main_bone != "Head") & (sud.arm_w < 0.3) & (P0[:, 1] > 0.05) & (P0[:, 1] < 1.50))
SIDE_T = {s: sc.tris(~sud.hand_like & (sud.main_bone != "Head") & (sud.arm_w < 0.3) & (s * P0[:, 0] > -0.005)
                     & (P0[:, 1] < 0.95)) for s in (1, -1)}


def prof(w, t, m=8):
    return sc.strap_prof(w, t, m)


def sheet_patch(O, F, n_ref, thick=0.0010):
    """Parche con grosor: cara de fuera O (hacia n_ref), de dentro a thick, canto redondo."""
    if (tr.vertex_normals(O, F) * n_ref).sum(1).mean() < 0:
        F = F[:, ::-1]
    v, f, _ = v2.edge_sheet(O, F, np.zeros(len(O), bool), thick)
    return v, f


def runs(p, cut):
    """Tramos seguidos de p donde cut es falso (≥ 3 puntos)."""
    out, cur = [], []
    for i, c in enumerate(cut):
        if c:
            if len(cur) >= 3:
                out.append(np.array(cur))
            cur = []
        else:
            cur.append(i)
    if len(cur) >= 3:
        out.append(np.array(cur))
    return out


def arclen(p):
    return np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]


# =============================== CHAQUETA ===============================
def jacket_cut(V):
    p = V[:, :3]
    f = phi(p)
    neck = p[:, 1] - (np.interp(f, NPHI, NECK_LO) + 0.006)
    low = np.interp(f, HEM_PHI, HEM_Y) - p[:, 1]
    arms = np.max([ct.sleeve(s, ARM_T)(V) for s in sud.SIDES], 0)
    return np.maximum.reduce([neck, low, arms])


def jacket_body():
    V, F, loops = ct.cut_skin([jacket_cut], (1.09, 1.46), refine=1)
    q, _, _, n = bk.on_skin(V)
    O = bk.push_out(q + n * GAP_J, GAP_J)
    adj, deg = sud.laplacian(F, len(O))              # sin pliegues de la separación en la axila
    edge = np.zeros(len(O), bool)
    edge[np.concatenate(loops)] = True
    for _ in range(12):
        O[~edge] = 0.5 * O[~edge] + 0.5 * ((adj @ O) / deg[:, None])[~edge]
        O = bk.push_out(O, GAP_J)
    skin = O.copy()
    O, moved = ns.drop_front(O)                      # recto desde lo más saliente del pecho, puente entre los pechos
    k = smooth((O[:, 1] - 1.140) / 0.010)            # de 1,150 a 1,140 vuelve a la piel + 8 mm (la sujeta la banda)
    O[:, 2] = skin[:, 2] + (O[:, 2] - skin[:, 2]) * k
    O = ns.smooth_moved(O, F, moved, loops)
    si, sw = lm.cloth_anchors(O, GAP_J)
    _, s1, w1, _ = bk.on_skin(O)
    s2, w2 = sud.nearest_skin(O, 5)
    w = smooth((O[:, 1] - 1.14) / 0.03)[:, None]     # bajo el pecho, también de la piel más cercana (el pecho)
    drop = (O[:, 2] > 0.05) & (O[:, 1] < 1.205) & (phi(O) < 75)
    si = np.where(drop[:, None], np.c_[s1, s2], si)
    sw = np.where(drop[:, None], np.c_[w1 * (1 - w), w2 * w], sw)
    return O, F, loops, si, sw


def jacket_neck():
    """Embudo abierto delante: de φ = +9,5° (lado −X, debajo) da la vuelta por detrás hasta φ = −7,6° (lado +X, que
    monta encima: su radio crece LAP_DR a lo largo de la vuelta)."""
    s = np.linspace(0, 360 + LAP0 - LAP1, 72)
    f = (LAP0 - s + 180) % 360 - 180
    af, a = np.abs(f), np.radians(f)
    d = np.c_[np.sin(a), np.zeros(len(f)), np.cos(a)]
    dr = LAP_DR * s / s[-1]
    rows = ca.neck_rows()
    G = np.zeros((len(rows), len(f), 3))
    zone = []
    for k, (u, face) in enumerate(rows):
        uu = np.clip(u, 0, 1)
        lo, hi = np.interp(af, NPHI, NECK_LO), np.interp(af, NPHI, NECK_HI)
        y = lo + uu * (hi - lo)
        o = np.c_[np.zeros(len(f)), y, np.full(len(f), Z0)]
        rs = np.nan_to_num(ray_r(o, d, ca.NECK_TRIS), nan=0.0)
        R = np.interp(af, NPHI, NECK_RLO) + uu * (np.interp(af, NPHI, NECK_RHI) - np.interp(af, NPHI, NECK_RLO))
        R = np.maximum(R, rs + NECK_GAP + NECK_T) + dr
        r = {"out": R, "in": R - NECK_T, "top": R - NECK_T / 2, "bot": R - NECK_T / 2}[face]
        dy = {"top": NECK_T / 2, "bot": -NECK_T / 2}.get(face, 0.0)
        G[k] = o + d * r[:, None] + [0, dy, 0]
        zone.append("forro" if face == "in" else "tela")
    nr, nc = G.shape[:2]
    V = G.reshape(-1, 3)
    F = [grid_faces(nr, nc, True, False)]
    Z = [np.repeat([Z_J[z] for z in zone], nc, 0)]
    for j in (0, nc - 1):                            # tapas de los dos extremos
        ring = np.arange(nr) * nc + j
        c = len(V)
        V = np.r_[V, G[:, j].mean(0)[None]]
        F.append(np.array([[c, ring[i], ring[(i + 1) % nr]] for i in range(nr)]))
        Z.append(np.array([Z_J["tela"]]))
    v, f_ = cs.orient_closed(V, np.concatenate(F))
    return (v, f_), np.concatenate(Z)


def arm_tris(side):
    return ca.arm_tris(side)


def sleeve_grid(side):
    at = ca.arm_frame(side)
    T = arm_tris(side)
    trunk = cKDTree(P0[(sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 0.85) & (P0[:, 1] < 1.40)])
    ts = np.linspace(T0, T_CUFF, NT)
    a = np.radians(np.linspace(0, 360, NPSI + 1)[:-1])
    G = np.zeros((NT, NPSI, 3))
    for i, t in enumerate(ts):
        o, d, fr, out = at(np.full(NPSI, t))
        dirs = unit(fr * np.cos(a)[:, None] + out * np.sin(a)[:, None])
        rs = ray_r(o, dirs, T)
        ok = np.isfinite(rs)
        rs = np.interp(np.arange(NPSI), np.where(ok)[0], rs[ok], period=NPSI)
        tab = np.interp(t, SL_T, SL_R)
        w0 = smooth((t - T_TOP) / 0.13) * smooth((T_CUFF - t) / 0.06)
        shift = 0.012 * smooth((t - 0.60) / 0.80) * smooth((1.82 - t) / 0.42)
        c = o + out * shift
        base = rs + np.where(t < 1.0, 0.005, 0.008)
        r = base * (1 - w0) + np.maximum(tab, rs + 0.010) * w0
        pleat = PLEAT_D * smooth((t - 1.72) / 0.16) * (0.5 - 0.5 * np.cos(a * PLEATS))
        P = c + dirs * (r - pleat)[:, None]
        if t > 0.5:                                  # nunca a menos de 1 cm del costado
            for _ in range(3):
                dd = trunk.query(P)[0]
                P -= dirs * np.maximum(0.010 - dd, 0)[:, None]
        G[i] = P
    V, F = G.reshape(-1, 3), grid_faces(NT, NPSI)
    F = outward(V, F, V - np.repeat(G.mean(1), NPSI, 0))
    G = lm.clear_arm(G, F, side, gap=0.010)
    return G.reshape(-1, 3), F, np.repeat(ts, NPSI), G


def surf_at(G, ts, t, psi):
    ca.NPSI = NPSI
    return ca.surf_at(G, ts, np.atleast_1d(np.asarray(t, float)), np.atleast_1d(np.asarray(psi, float)))


def sleeve_jw(t, si, sw, side):
    """Pesos por t; de t = 0,22 a 0,30, mezcla con la piel (sin escalón en la costura del hombro)."""
    t = np.asarray(t, float)
    D = vm.bell_weights(t, side)
    j, w = sud.blend_weights(ct.pad8(si), ct.pad8(sw))
    S = np.zeros_like(D)
    np.add.at(S, (np.repeat(np.arange(len(t)), j.shape[1]), j.ravel()), w.ravel())
    k = smooth((t - T0) / 0.08)[:, None]
    return bl.top4(D * k + S * (1 - k))


def sleeve_patches(G, ts):
    """Banda en arco (t 0,30–0,40, ψ 30°–165°, extremos redondos) y dos triángulos bajo ella."""
    out = []
    psi0, psi1, tc, ht = 30.0, 165.0, 0.35, 0.05
    rr = 8.7                                         # grados ≈ 1 cm
    U = np.linspace(psi0, psi1, 28)
    e = np.clip((np.abs(U - (psi0 + psi1) / 2) - ((psi1 - psi0) / 2 - rr)) / rr, 0, 1)
    sh = np.sqrt(np.clip(1 - e ** 2, 0.02, 1))
    Vv = np.linspace(-1, 1, 5)
    T = tc + Vv[:, None] * ht * sh[None]
    PSI = np.repeat(U[None], len(Vv), 0)
    out.append((T, PSI, grid_faces(len(Vv), len(U), False, False)))
    for (pa, pb), (tt_, pt_) in (((35, 80), (0.90, 10)), ((120, 160), (0.85, 178))):
        u = np.linspace(0, 1, 9)
        v = np.linspace(0, 1, 9)[:, None]
        bpsi = pa + (pb - pa) * u
        T = 0.40 * (1 - v) + tt_ * v + 0 * u
        PSI = bpsi[None] * (1 - v) + pt_ * v
        T, PSI = T * np.ones_like(PSI), PSI * np.ones_like(T)
        out.append((T, PSI, grid_faces(9, 9, False, False)))
    meshes = []
    for T, PSI, F in out:
        p, n = surf_at(G, ts, T.ravel(), PSI.ravel())
        meshes.append((sheet_patch(p + n * 0.0010, F, n), T.ravel()))
    return meshes


def clip(G, ts, side):
    """Clip rígido en ψ = 90°: lazo, marco con ventana y lengüeta, en el plano tangente en t = 0,525."""
    p, n = surf_at(G, ts, [CLIP_T], [90.0])
    pa, _ = surf_at(G, ts, [CLIP_T - 0.02], [90.0])
    pb, _ = surf_at(G, ts, [CLIP_T + 0.02], [90.0])
    N = n[0]
    Vt = unit(pb[0] - pa[0])
    Vt = unit(Vt - N * (Vt @ N))
    U = np.cross(N, Vt)
    sq = lambda s: [(s / 2 * math.cos(x), s / 2 * math.sin(x)) for x in np.radians([45, 135, 225, 315])]
    meshes = []

    def ring(c, hx, hy, r, sec):
        rr = bl.round_rect(hx - sec / 2, hy - sec / 2, r, 4)
        path = c + rr[:, :1] * U + rr[:, 1:] * Vt
        meshes.append(bl.closed_tube(path, np.tile(N, (len(path), 1)), sq(sec)))
    c = p[0] + N * (0.0015 + 0.0015 + 0.0010)
    ring(c, 0.013, 0.021, 0.004, 0.0030)
    ring(c - Vt * 0.0255 + N * 0.0003, 0.011, 0.007, 0.002, 0.0025)
    meshes.append(tt.rbox(c - Vt * 0.0085, U, Vt, N, (0.014, 0.022, 0.0020)))
    return meshes, p[0]


def sleeve_parts(side):
    at = ca.arm_frame(side)
    V, F, tv, G = sleeve_grid(side)
    ts = np.linspace(T0, T_CUFF, NT)
    anc = ca.ARM_ANCHOR[side]
    parts = []

    def add(mesh, zone, t, rigid=None):
        mv = np.asarray(mesh[0], float)
        t = np.broadcast_to(np.asarray(t, float), (len(mv),)).copy()
        si, sw = anc(mv) if rigid is None else rigid
        parts.append((mv, mesh[1], zone, (si, sw), rigid is None, sleeve_jw(t, si, sw, side)))
    inner = np.zeros(len(V), bool)
    inner[:NPSI * 3] = True
    v, f, src = v2.edge_sheet(V, F, inner, 0.0010)
    add((v, f), "tela", tv[src])
    # puño de canalé
    T = arm_tris(side)
    cols = 2 * CUFF_RIBS
    psi = np.radians(np.linspace(0, 360, cols + 1)[:-1])
    rib = np.where(np.arange(cols) % 2 == 0, 0.0008, 0.0)
    prof_ = [(t, 0.005 + 0.003, True) for t in np.linspace(T_CUFF - 0.02, T_END - 0.008, 6)]
    prof_ += [(T_END, 0.005 + 0.0015, False)]
    prof_ += [(t, 0.005, False) for t in np.linspace(T_END - 0.008, T_END - 0.03, 2)]
    Gc = np.zeros((len(prof_), cols, 3))
    for k, (t, off, outer) in enumerate(prof_):
        o, d, fr, out = at(np.full(cols, t))
        dirs = unit(fr * np.cos(psi)[:, None] + out * np.sin(psi)[:, None])
        rs = ray_r(o, dirs, T)
        ok = np.isfinite(rs)
        rs = np.interp(np.arange(cols), np.where(ok)[0], rs[ok], period=cols)
        Gc[k] = o + dirs * (rs + off + (rib if outer else 0))[:, None]
    cv, cf = cs.orient_closed(Gc.reshape(-1, 3), grid_faces(len(prof_), cols, True, True))
    add((cv, cf), "puno", np.repeat([p_[0] for p_ in prof_], cols))
    # banda, triángulos y clip
    kd = cKDTree(V)
    for m, _ in sleeve_patches(G, ts):
        add(m, "azul", tv[kd.query(np.asarray(m[0]))[1]])
    meshes, c = clip(G, ts, side)
    a = anc(c[None])
    for m in meshes:
        n_ = len(m[0])
        add(m, "plastico", CLIP_T, (np.tile(a[0][0], (n_, 1)), np.tile(a[1][0], (n_, 1))))
    return parts


def jacket():
    O, F, loops, si, sw = jacket_body()
    parts = []
    hem = [lp for lp in loops if O[lp, 1].mean() < 1.14]
    inner = cKDTree(O[np.concatenate(hem)]).query(O)[0] < 0.012
    v, f, src = v2.edge_sheet(O, F, inner, 0.0010)
    parts.append((v, f, "tela", (si[src], sw[src]), True, None))
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    (nv, nf), NZ = jacket_neck()
    parts.append((nv, nf, NZ, ca.NECK_ANCHOR(nv), True, None))
    for lp in hem:                                   # ribete azul claro que abraza el bajo
        p = sheet.on(v3.smooth_path(O[lp], 0.005, 6, 0.5))[0]
        n, sd = tt.edge_frame(sheet, p)
        n = n * np.sign((n * bk.on_skin(p)[3]).sum(1, keepdims=True))
        parts.append(ns.anchored(tt.band(p, n, sd, 0.010, 0.0016, 0.0016, True, 8), "azul", cloth.anchors))
    for side in sud.SIDES:
        parts += sleeve_parts(side)
    return parts, (O, F)


# =============================== ARNÉS ===============================
def push_need(p, n, w_dir, w, fn):
    """Lo que hay que sacar p por n para que el centro y los dos cantos (±w/2 por w_dir) cumplan fn."""
    need = np.zeros(len(p))
    for k in (-0.5, 0, 0.5):
        q = p + w_dir * (k * w)
        need = np.maximum(need, ((fn(q) - q) * n).sum(1))
    return p + n * np.maximum(need, 0)[:, None]


def make_lift(jO, jN, extra=()):
    def lift(p, n, w_dir, w):
        p = push_need(p, n, w_dir, w, lambda q: ar.push_skin(q, n, H_GAP + H_T / 2))
        p = push_need(p, n, w_dir, w, lambda q: ar.push_mesh(q, n, jO, jN, 0.0015 + H_T / 2, 0.006))
        for O, N, gap, lat in extra:
            p = push_need(p, n, w_dir, w, lambda q: ar.push_mesh(q, n, O, N, gap, lat))
        return p
    return lift


def band_ring(lift, n=96):
    f = np.linspace(-180, 180, n + 1)[:-1]
    yc = np.interp(np.abs(f), HB_PHI, HB_BOT) + HB_W / 2
    q, _ = sc.trunk_at(f, yc)
    xz = q[:, [0, 2]]
    c = xz.mean(0)
    ang = np.arctan2(xz[:, 0] - c[0], xz[:, 1] - c[1])
    H = xz[ConvexHull(xz).vertices]
    dense = np.concatenate([H[i] + (H[(i + 1) % len(H)] - H[i]) * np.linspace(0, 1, 12, endpoint=False)[:, None]
                            for i in range(len(H))])
    ha = np.arctan2(dense[:, 0] - c[0], dense[:, 1] - c[1])
    o = np.argsort(ha)
    r = np.maximum(np.interp(ang, ha[o], np.linalg.norm(dense - c, axis=1)[o], period=2 * np.pi),
                   np.linalg.norm(xz - c, axis=1))
    p = np.c_[c[0] + r * np.sin(ang), yc, c[1] + r * np.cos(ang)]
    t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    nrm = unit(np.cross(t, [0, 1.0, 0]))
    nrm *= np.sign((nrm * np.c_[np.sin(ang), np.zeros(n), np.cos(ang)]).sum(1, keepdims=True))
    up = unit(np.cross(nrm, t))
    up *= np.sign(up[:, 1:2])
    p = lift(p + nrm * (H_GAP + H_T / 2), nrm, up, HB_W)
    for _ in range(3):
        p = 0.5 * p + 0.25 * (np.roll(p, 1, 0) + np.roll(p, -1, 0))
        p = lift(p, nrm, up, HB_W)
    return p, nrm, up


def tirante_path(sg, lift):
    """Del canto de la banda delante, por el hombro, a la banda detrás: rayos en el plano (y, z) desde y = 1,25, tensos
    (envolvente convexa vista de lado)."""
    yc, zc = 1.25, 0.02
    qf, _ = ar.front_surface(np.array(TIR_F) * [sg, 1], 1)
    qb, _ = ar.front_surface(np.array(TIR_B) * [sg, 1], -1)
    al = lambda q: np.degrees(np.arctan2(q[:, 1] - yc, q[:, 2] - zc))
    af, ab = al(qf), np.mod(al(qb), 360)
    ctrl_a = np.r_[af, 90.0, ab]
    ctrl_x = np.r_[[x for x, _ in TIR_F], TIR_S[0], [x for x, _ in TIR_B]]
    A = np.linspace(ctrl_a[0], ctrl_a[-1], 110)
    x = np.interp(A, ctrl_a, ctrl_x)
    o = np.c_[sg * x, np.full(len(A), yc), np.full(len(A), zc)]
    d = np.c_[np.zeros(len(A)), np.sin(np.radians(A)), np.cos(np.radians(A))]
    r = tf.cast(o, d, ALL_T, True)
    ok = np.isfinite(r)
    r = np.interp(np.arange(len(r)), np.where(ok)[0], r[ok])
    P2 = np.c_[r * np.cos(np.radians(A)), r * np.sin(np.radians(A))]
    pts = np.r_[P2, [[0, 0]]]
    H = pts[ConvexHull(pts).vertices]
    dense = np.concatenate([H[i] + (H[(i + 1) % len(H)] - H[i]) * np.linspace(0, 1, 30, endpoint=False)[:, None]
                            for i in range(len(H))])
    da = np.mod(np.degrees(np.arctan2(dense[:, 1], dense[:, 0])) - A[0], 360) + A[0]
    keep = np.linalg.norm(dense, axis=1) > 1e-6
    o_ = np.argsort(da[keep])
    rh = np.interp(A, da[keep][o_], np.linalg.norm(dense[keep], axis=1)[o_])
    p = o + d * np.maximum(r, rh)[:, None]
    t = unit(np.gradient(p, axis=0))
    side = unit(np.array([1.0, 0, 0]) - t * t[:, :1])
    n = unit(np.cross(side, t))
    n *= np.sign((n * d).sum(1, keepdims=True))
    n = unit(v2.relax(n, 6, False))
    p = lift(p + n * (H_GAP + H_T / 2), n, side, HS_W)
    for _ in range(3):
        p[1:-1] = 0.5 * p[1:-1] + 0.25 * (p[:-2] + p[2:])
        p = lift(p, n, side, HS_W)
    return p, n, side


def stripes(p, n, wd, w, closed, holes):
    """Dos franjas a 2 mm de cada canto, cortadas 2 mm antes de cada hebilla y presilla (holes: (centro, radio))."""
    out = []
    cut = np.zeros(len(p), bool)
    for c, rad in holes:
        cut |= np.linalg.norm(p - c, axis=1) < rad
    for s in (1, -1):
        q = p + wd * (s * (w / 2 - 0.002 - 0.0025)) + n * (H_T / 2 + 0.0002)
        if closed and not cut.any():
            out.append(bl.closed_tube(q, n, prof(0.005, 0.0005, 6)))
            continue
        if closed:                                   # que el corte quede en un extremo
            k = np.where(cut)[0][0]
            q, nn, cc = np.roll(q, -k, 0), np.roll(n, -k, 0), np.roll(cut, -k)
        else:
            nn, cc = n, cut
        for r_ in runs(q, cc):
            out.append(tr.sweep(q[r_], nn[r_], prof(0.005, 0.0005, 6)))
    return out


def buckle(c, U, V, N):
    sq = [(0.0015 * math.cos(x), 0.0015 * math.sin(x)) for x in np.radians([45, 135, 225, 315])]
    rr = bl.round_rect(0.016 - 0.0015, 0.010 - 0.0015, 0.003, 5)
    frame = c + rr[:, :1] * U + rr[:, 1:] * V
    m = [bl.closed_tube(frame, np.tile(N, (len(frame), 1)), sq)]
    bar = c + np.outer(np.linspace(-0.0145, 0.0145, 6), U)
    m.append(tr.sweep(bar, np.tile(N, (6, 1)), sq))
    return m


def pyramid(c, U, V, N):
    """Pestaña: pirámide de base 16 × 8 mm redondeada, 14 mm de alto (V), punta redonda."""
    H, rings, Vs = 0.014, [], []
    for h in np.linspace(0, H, 9):
        s = max(1 - h / H, 0.12) if h < H else 0.0
        if s == 0:
            break
        hx, hy = 0.008 * s, 0.004 * s
        rr = bl.round_rect(hx, hy, min(0.002, 0.9 * hy), 3)
        rings.append(c + V * h + rr[:, :1] * U + rr[:, 1:] * N)
    G = np.array(rings)
    nr, nc = G.shape[:2]
    Vv = G.reshape(-1, 3)
    F = [grid_faces(nr, nc, False, True)]
    tip, base = len(Vv), len(Vv) + 1
    Vv = np.r_[Vv, [c + V * (H + 0.0008)], [c]]
    top = (nr - 1) * nc
    F.append(np.array([[tip, top + j, top + (j + 1) % nc] for j in range(nc)]))
    F.append(np.array([[base, (j + 1) % nc, j] for j in range(nc)]))
    return cs.orient_closed(Vv, np.concatenate(F))


def harness_anchor(v):
    """La piel de debajo y la más cercana: bajo el pecho, la más cercana es el pecho (si crece, la aparta)."""
    v = np.asarray(v, float)
    _, s1, w1, _ = bk.on_skin(v)
    s2, w2 = sud.nearest_skin(v, 5)
    return np.c_[s1, s2], np.c_[w1 * 0.5, w2 * 0.5]


def harness(jacket_O, jacket_F):
    parts = []
    jN = sud.vertex_normals(jacket_O, jacket_F)
    lift = make_lift(jacket_O, jN)
    bp, bn, bu = band_ring(lift)
    parts.append((bl.closed_tube(bp, bn, prof(HB_W, H_T, 10)), "correa"))
    lift2 = make_lift(jacket_O, jN, [(bp, bn, H_T + 0.0005, HB_W / 2 + 0.003)])
    holes_band = []
    for sg in (1, -1):
        p, n, sd = tirante_path(sg, lift2)
        parts.append((tr.sweep(p, n, prof(HS_W, H_T, 10)), "correa"))
        holes = []
        L = arclen(p)
        for end in (0, len(p) - 1):                  # presillas: en cada unión con la banda
            i = np.argmin(np.linalg.norm(bp - p[end], axis=1))
            U = unit(np.roll(bp, -1, 0)[i] - np.roll(bp, 1, 0)[i])
            c = p[end] + n[end] * (H_T / 2 + 0.0010 + 0.0005)
            parts.append((tt.rbox(c, U, bu[i], n[end], (0.028, 0.012, 0.0020)), "pestanas"))
            holes.append((p[end], 0.016))
            holes_band.append((p[end], 0.016))
        half = len(p) // 2
        for y, rng in ((BUCK_Y[0], np.arange(half)), (BUCK_Y[1], np.arange(half, len(p)))):
            i = rng[np.argmin(np.abs(p[rng, 1] - y))]
            t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
            Nn = n[i]
            Uu = unit(np.cross(t, Nn))
            c = p[i] + Nn * (H_T / 2 + 0.0030)
            parts += [(m, ("metal", c)) for m in buckle(c, Uu, t, Nn)]
            holes.append((p[i], 0.012))
        parts += [(m, "franjas") for m in stripes(p, n, sd, HS_W, False, holes)]
        # pestaña sobre la banda, delante en x = ±0,065
        i = np.argmin(np.abs(bp[:, 0] - sg * 0.065) + 10 * (bp[:, 2] < 0))
        U = unit(np.roll(bp, -1, 0)[i] - np.roll(bp, 1, 0)[i])
        base = bp[i] + bu[i] * (HB_W / 2) + bn[i] * (0.004 - H_T / 2)
        parts.append((pyramid(base, U, bu[i], bn[i]), "pestanas"))   # flexible: un pecho grande la aparta
    parts += [(m, "franjas") for m in stripes(bp, bn, bu, HB_W, True, holes_band)]
    out = []
    for m, z in parts:
        v = np.asarray(m[0], float)
        if isinstance(z, tuple):                     # rígida: un bloque con la piel de su centro
            a = harness_anchor(z[1][None])
            out.append((v, m[1], z[0], (np.tile(a[0][0], (len(v), 1)), np.tile(a[1][0], (len(v), 1))), False, None))
        else:
            out.append(ns.anchored(m, z, harness_anchor))
    return out


# =============================== BODY ===============================
def body_cuts():
    neck = lambda V: V[:, 1] - (1.445 - 0.3 * V[:, 2])
    arm = lambda V: np.where(ca.arm_v(V), 1.0, -1.0)
    return [neck, ct.armhole(0.150, 1.215), ct.bottom(BF, BB, top=1.08, leg_max=0.4), arm]


def on_cloth_line(sheet, q, loops_O, trim0, trim1, lift, w, h):
    """Trazo suave sobre la tela por los puntos q; fuera lo que queda a menos de trim del canto."""
    path = tt.curve(q, 90)
    p, n = sheet.on(path)
    d = cKDTree(loops_O).query(p)[0]
    L = arclen(p)
    keep = ((d > trim0) | (L > 0.5 * L[-1])) & ((d > trim1) | (L < 0.5 * L[-1]))
    p, n = p[keep], n[keep]
    for _ in range(4):
        n = unit(v2.relax(n, 1, False))
    return tr.sweep(p + n * lift, n, prof(w, h, 6))


def emblem(top_y, A, Hh, to3d):
    """Emblema (parche) y su dibujo, en (u, v) desde la punta; to3d(u, v, lift) → puntos y normales."""
    R, C = 12, 15
    s = np.linspace(0, 1, R)
    vmin = 0.0015
    vk = vmin + s * (Hh - vmin)
    uu = np.linspace(-1, 1, C)
    hw = A / 2 * vk / Hh + 0.006 * np.sin(np.pi * vk / Hh) * (vk < Hh * 0.98)
    U = hw[:, None] * uu[None]
    Vv = vk[:, None] + (s ** 4)[:, None] * 0.004 * (1 - uu[None] ** 2)
    p, n = to3d(U.ravel(), Vv.ravel(), 0.0)
    emb = sheet_patch(p, grid_faces(R, C, False, False), n, 0.0008)
    draw = []
    for sg in (1, -1):
        pl = np.array([(0.32 * A, Hh - 0.005), (0.24 * A, Hh - 0.018), (0.30 * A, Hh - 0.022), (0, Hh - 0.048)]) * [sg, 1]
        pts = np.concatenate([pl[i] + (pl[i + 1] - pl[i]) * np.linspace(0, 1, 8, endpoint=False)[:, None]
                              for i in range(len(pl) - 1)] + [pl[-1:]])
        q, m = to3d(pts[:, 0], pts[:, 1], 0.0005 + 0.00025)
        draw.append(tr.sweep(q, m, prof(0.0025, 0.0005, 6)))
    v = np.linspace(Hh - 0.048, 0.008, 16)
    q, m = to3d(np.zeros(16), v, 0.0005 + 0.00025)
    draw.append(tr.sweep(q, m, prof(0.0025, 0.0005, 6)))
    return emb, draw


def body():
    O, F, loops, si, sw = ct.sheet(body_cuts(), (0.74, 1.47), gap=GAP_BODY)
    O = sc.bridge(O)
    si, sw = lm.cloth_anchors(O, GAP_BODY)
    parts = [(O, F, "tela", (si, sw), True, None)]
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    LO = O[np.concatenate(loops)]
    for sg in (1, -1):
        for tab in (LINE_F, LINE_B):
            f = np.array([sg * a for a, _ in tab], float)
            q, _ = sc.trunk_at(f, np.array([y for _, y in tab]))
            m = on_cloth_line(sheet, q, LO, 0.002, 0.010, 0.0007 + 0.0004, 0.0035, 0.0008)
            parts.append(ns.anchored(m, "lineas", cloth.anchors))
    Hh, A, tip = 0.072, 0.084, 0.988

    def to3d(u, v, lift):
        q, _ = ar.front_surface(np.c_[u, tip + v], -1)
        p, n = sheet.on(q)
        return p + n * (0.0008 + lift), n
    emb, draw = emblem(tip + Hh, A, Hh, to3d)
    parts.append(ns.anchored(emb, "emblema", cloth.anchors))
    parts += [ns.anchored(m, "tela", cloth.anchors) for m in draw]
    return parts


# =============================== MALLAS ===============================
def legs_body():
    V, F, loops = ct.cut_skin([ca.legs_cut], (0.09, 1.13), refine=1)
    q, _, _, n = bk.on_skin(V)
    y = q[:, 1]
    g = LG_LO + (LG_HI - LG_LO) * np.clip((y - 0.70) / 0.05, 0, 1)
    g = g - (g - LG_HEM) * smooth((ca.HEM_Y + 0.006 - y) / 0.006)
    O = sc.bridge(bk.push_out(q + n * g[:, None], np.full(len(q), LG_HEM)))
    si, sw = lm.cloth_anchors(O, LG_LO)
    return O, F, loops, si, sw


def waistband():
    def cut(V):
        p = V[:, :3]
        f = phi(p)
        return np.maximum.reduce([p[:, 1] - ca.wb(f, ca.WB_TOP), ca.wb(f, ca.WB_BOT) - p[:, 1],
                                  np.where(ca.arm_v(V), 1.0, -1.0)])
    V, F, loops = ct.cut_skin([cut], (1.05, 1.15), refine=1)
    O = ca.offset(V, WB_OUT)
    top = max(loops, key=lambda lp: O[lp, 1].mean())
    v, f, _ = v2.edge_sheet(O, F, cKDTree(O[top]).query(O)[0] < 0.008, WB_THICK)
    return v, f


def wb_extra(p):
    f = phi(p)
    lo, hi = ca.wb(f, ca.WB_BOT), ca.wb(f, ca.WB_TOP)
    return (WB_OUT - LG_HI) * smooth((p[:, 1] - lo + 0.002) / 0.002) * smooth((hi + 0.002 - p[:, 1]) / 0.002)


def leg_pt(th, y, sg):
    th, y = np.radians(np.atleast_1d(np.asarray(th, float))), np.atleast_1d(np.asarray(y, float))
    cx, cz = ca.leg_axis(y)
    o = np.c_[sg * cx, y, cz]
    return sc.hit(o, np.c_[sg * np.sin(th), np.zeros(len(y)), np.cos(th)], SIDE_T[sg], True)[0]


def legs():
    O, F, loops, si, sw = legs_body()
    parts = []
    hems = [lp for lp in loops if O[lp, 1].mean() < 0.3]
    inner = cKDTree(O[np.concatenate(hems)]).query(O)[0] < 0.006
    v, f, src = v2.edge_sheet(O, F, inner, 0.0010)
    parts.append((v, f, "tela", (si[src], sw[src]), True, None))
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    parts.append(ns.anchored(waistband(), "cinturilla", skin_anchor))
    Hh, A, tip = 0.082, 0.090, 1.030

    def to3d(u, v, lift):
        q, _ = ar.front_surface(np.c_[u, tip + v], -1)
        p, n = sheet.on(q)
        return p + n * (0.0010 + wb_extra(p) + lift)[:, None], n
    emb, draw = emblem(tip + Hh, A, Hh, to3d)
    parts.append(ns.anchored(emb, "emblema", skin_anchor))
    parts += [ns.anchored(m, "tela", skin_anchor) for m in draw]
    for sg in (1, -1):
        front = [ar.front_surface(np.array([[sg * 0.045, 1.118], [sg * 0.055, 1.060]]), 1)[0],
                 sc.trunk_at(np.array([sg * 40.0, sg * 55.0]), np.array([0.960, 0.880]))[0],
                 leg_pt([50, 40, 40, 45], [0.780, 0.500, 0.300, 0.104], sg)]
        back = [ar.front_surface(np.array([[sg * 0.032, tip + 0.045], [sg * 0.075, 1.000]]), -1)[0],
                sc.trunk_at(np.array([sg * 125.0, sg * 112.0]), np.array([0.940, 0.870]))[0],
                leg_pt([130, 135, 130], [0.780, 0.500, 0.104], sg)]
        for ctrl in (front, back):
            path = tt.curve(np.concatenate(ctrl), 160)
            p, n = sheet.on(path)
            for _ in range(4):
                n = unit(v2.relax(n, 1, False))
            p = p + n * (0.0008 + 0.0004 + wb_extra(p))[:, None]
            parts.append(ns.anchored(tr.sweep(p, n, prof(0.0035, 0.0008, 6)), "lineas", cloth.anchors))
    return parts


# =============================== montaje ===============================
def main():
    ref = Path(sys.argv[sys.argv.index("--ref") + 1]) if "--ref" in sys.argv else None
    jparts, (jO, jF) = jacket()
    cards = []
    for pid, name, color, zones, ranura, parts in (
            ("chaqueta_tecno", "Chaqueta corta blanca de cuello embudo", [0.95, 0.95, 0.98], Z_J, "ropa_exterior", jparts),
            ("arnes_tecno", "Arnés azul de tirantes", [0.15, 0.16, 0.20], Z_H, "accesorio", harness(jO, jF)),
            ("body_tecno", "Body azul marino con líneas cian", [0.15, 0.16, 0.20], Z_B, "ropa_torso", body()),
            ("mallas_tecno", "Mallas azul marino de talle alto con líneas cian", [0.15, 0.16, 0.20], Z_M, "ropa_piernas",
             legs())):
        for zone in zones:
            nv = sum(len(p[0]) for p in parts if isinstance(p[2], str) and p[2] == zone)
            print("   %-15s %-10s %6d vértices" % (pid, zone, nv))
        cards.append(ns.write_piece(parts, pid, name, color, zones, ranura, []))
        ca.check(pid, parts)
        if ref:
            ca.reference(ref, pid, parts, zones)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": PACK_ID, "nombre": PACK_NAME, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, {"chaqueta_tecno": Z_J, "arnes_tecno": Z_H, "body_tecno": Z_B, "mallas_tecno": Z_M})
    import fisica_pack                                                       # D30: el bajo se mueve
    fisica_pack.holgada(cards[0], OUT, "bajo", "UpperChest")                  # la chaqueta (corta)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
