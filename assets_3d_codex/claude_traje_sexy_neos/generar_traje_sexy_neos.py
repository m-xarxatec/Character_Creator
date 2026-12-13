"""Conjunto neos: top naranja de cuello alto, falda de vinilo lima y braguita gris (ficha: planos/fichas/traje_sexy_neos.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_traje_sexy_neos.py
Escribe godot/packs/claude_traje_sexy_neos/: tres piezas, cada una con su mapa del cuerpo.
- Top (ranura «ropa_torso»): piel recortada del cuello a las muñecas y separada 2,5 mm, con abertura en arco bajo el
  pecho; el delantero baja recto desde el pecho y hace puente entre los dos. Cuello alto inclinado con forro (el del
  leotardo con mangas). Vivos en relieve, triángulo, ribete del bajo, costuras del cuello y de las sisas, cordón en
  las muñecas.
- Falda (ranura «accesorio»): cinturilla medida sobre la piel y vuelo de capa (dos caras, 12 ondas) con cordón en el
  bajo; cada columna del vuelo sigue a la piel de la cadera de su ángulo y pesa entre la cadera y los muslos. D6b:
  «fisica», un anillo de cadenas bajo la cinturilla (herramientas/fisica_pack.py).
- Braguita (ranura «ropa_piernas»): tanga de la piel recortada y separada sin alisar (hilo por el surco), cordón en los cantos.
Zonas (COLOR_0): top (0,0,0) tela, r vivos, g adorno; falda (0,0,0) vinilo, r cinturilla, g cordón; braguita (0,0,0).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_traje_top"))
import generar_traje_top as tt

lm = tt.lm
v3, v2, cs, sud, tr, bk, ct, tf = lm.v3, lm.v2, lm.cs, lm.sud, lm.tr, lm.bk, lm.ct, lm.tf
P0, unit, smooth, table, phi = lm.P0, lm.unit, lm.smooth, lm.table, tt.phi
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_traje_sexy_neos"
PACK_ID, PACK_NAME = "claude_traje_sexy_neos", "Conjunto neos: top, falda y braguita (pruebas)"
Z0, GAP, MIN_MOVE = tt.Z0, 0.0025, 0.0005
ZONES_TOP = {"tela": (0, 0, 0, 1), "vivos": (1, 0, 0, 1), "adorno": (0, 1, 0, 1)}
ZONES_SKIRT = {"vinilo": (0, 0, 0, 1), "cinturilla": (1, 0, 0, 1), "cordon": (0, 1, 0, 1)}
ZONES_BRIEF = {"tela": (0, 0, 0, 1)}
# cuello por φ: y abajo, y arriba, radio abajo y arriba
NK = [(0, 1.383, 1.420, 0.050, 0.058), (30, 1.387, 1.425, 0.053, 0.056), (60, 1.396, 1.437, 0.058, 0.056),
      (90, 1.407, 1.452, 0.073, 0.060), (120, 1.416, 1.462, 0.075, 0.059), (150, 1.422, 1.468, 0.063, 0.055),
      (180, 1.424, 1.470, 0.057, 0.052)]
BOT = [(80, 1.135), (100, 1.132), (120, 1.126), (150, 1.120), (180, 1.118)]             # bajo detrás (φ, y)
ARC = [(0, 1.200), (0.040, 1.198), (0.074, 1.192), (0.110, 1.180), (0.128, 1.165), (0.135, 1.135), (0.20, 1.10)]
VIVO_F = [(0.055, 1.383), (0.076, 1.343), (0.112, 1.294), (0.141, 1.248)]
VIVO_B = [(0.045, 1.422), (0.077, 1.331), (0.107, 1.277), (0.131, 1.222)]
U_BOTTOM = (100, 1.215)
HORIZ = [(0.076, 1.341), (0.040, 1.336), (0, 1.331)]
# falda (φ: 0, 45, 90, 135, 180)
PH5 = [0, 45, 90, 135, 180]
WB_TOP, WB_LOW = [0.975, 0.979, 0.985, 0.991, 0.995], [0.940, 0.944, 0.950, 0.956, 0.960]
HEM_Y, HEM_R = [0.785, 0.780, 0.775, 0.795, 0.820], [0.205, 0.225, 0.255, 0.235, 0.215]   # 3,5 cm más corta que la ficha
WAVES, NCOL, NROW = 12, 192, 14
RING_SEGMENTS = 4                                                                    # D6b: huesos por cadena
# braguita (y, |x|), de abajo arriba
# tanga (como el body del jersey rosa): delante V estrecha; detrás hilo por el surco que se abre bajo la cintura
BR_F = [(0.770, 0.007), (0.800, 0.010), (0.825, 0.020), (0.858, 0.046), (0.880, 0.072), (0.915, 0.118), (0.935, 0.150),
        (0.955, 0.22)]
BR_B = [(0.770, 0.006), (0.850, 0.006), (0.890, 0.030), (0.920, 0.070), (0.940, 0.120), (0.955, 0.22)]
BR_TOP = [(0, 0.970), (90, 0.978), (180, 0.985)]


# ---------------- escritura ----------------
def write_piece(parts, pid, name, color, zones, ranura, cubre):
    """parts: (v, f, zona, (si, sw), alturas sí/no, (joints, weights) o None). Escribe <pid>.glb, .glb.import y .mapa;
    devuelve la ficha."""
    OUT.mkdir(parents=True, exist_ok=True)
    V, Fs, C, SI, SW, H, J, W, base = [], [], [], [], [], [], [], [], 0
    for v, f, zone, (si, sw), tight, jw in parts:
        v, f = np.asarray(v, float), np.asarray(f)
        assert np.isfinite(v).all(), "NaN"
        si, sw = ct.pad8(si), ct.pad8(sw)
        V.append(v); Fs.append(f + base); base += len(v)
        C.append(np.tile(zones[zone], (len(v), 1)) if isinstance(zone, str) else zone)
        SI.append(si); SW.append(sw)
        H.append(((v - (P0[si] * sw[..., None]).sum(1)) * bk.normal_at(bk.SKIN_N, si, sw)).sum(1) if tight
                 else np.zeros(len(v)))
        j, w = sud.blend_weights(si, sw) if jw is None else jw
        J.append(j); W.append(w)
    V, Fa, C, SI, SW, H = (np.concatenate(x) for x in (V, Fs, C, SI, SW, H))
    path = OUT / (pid + ".glb")
    sha = lm.vq.write_glb(path, V, sud.vertex_normals(V, Fa), Fa, np.concatenate(J), np.concatenate(W), {}, pid, C)
    info = (pid + ".mapa", lm.mapa.write_map(OUT / (pid + ".mapa"), V, SI, SW, H, np.full(len(V), MIN_MOVE), 0.0005, 0.0002))
    (OUT / (pid + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")
    print("MEDIDA %s: %d vértices, %d triángulos, %.2f MB + mapa %.2f MB" % (
        pid, len(V), len(Fa), path.stat().st_size / 1e6, (OUT / (pid + ".mapa")).stat().st_size / 1e6))
    tipo = "accesorio" if ranura == "accesorio" else "ropa"
    return tr.card(pid, name, sha, color, tipo, ranura, cubre, mapa=info)


def anchored(mesh, zone, anchors, tight=True, jw=None):
    v = np.asarray(mesh[0], float)
    return (v, mesh[1], zone, anchors(v) if callable(anchors) else anchors, tight, jw)


# ---------------- top ----------------
def top_keep(V):
    p = V[:, :3]
    x, y, f = np.abs(p[:, 0]), p[:, 1], phi(p)
    arm = np.maximum(V[:, 4], V[:, 5]) > 0.5
    low = np.where(f < 80, table(x, ARC), table(f, BOT)) - y
    low = np.where(arm, -1.0, low)
    neck = y - (lm.neck_y(p, 1) + 0.006)
    wrist = np.max([ct.sleeve(s, 2.0)(V) for s in sud.SIDES], 0)
    return -np.max([low, neck, wrist], 0)


def drop_front(O):
    """El delantero no entra bajo el pecho: cada columna baja recta (z) desde su punto más saliente; entre los pechos,
    puente a la altura de la columna del pecho (|x| = 0,074)."""
    _, si, sw, _ = bk.on_skin(O)
    arm = (sud.arm_w[si] * sw).sum(1)
    x, y, f = np.abs(O[:, 0]), O[:, 1], phi(O)
    front = (f < 75) & (y > 1.10) & (y < 1.26) & (arm < 0.3)
    z = O[:, 2].copy()
    for s in (1, -1):
        cols = np.round(O[:, 0] / 0.004).astype(int)
        for b in np.unique(cols[front & (np.sign(O[:, 0]) == s)]):
            i = np.where(front & (cols == b))[0]
            i = i[np.argsort(-y[i])]
            zc = np.maximum.accumulate(z[i])
            low = y[i] < 1.205
            z[i[low]] += (zc[low] - z[i[low]]) * smooth((75 - f[i[low]]) / 15)      # sin escalón hacia el costado
    peak = front & (np.abs(x - 0.074) < 0.006)
    zl = np.interp(y, *zip(*sorted(zip(y[peak], z[peak]))))
    br = front & (x < 0.074) & (y > 1.15) & (y < 1.25)
    z[br] = np.maximum(z[br], zl[br] - 0.006 * (1 - smooth((y[br] - 1.15) / 0.03)))
    moved = front & (z > O[:, 2] + 1e-6)
    O = O.copy()
    O[moved, 2] = z[moved]
    q, _, _, n = bk.on_skin(O)
    print("MEDIDA top: delantero separado de la piel hasta %.1f mm" % (1000 * ((O - q) * n).sum(1)[moved].max()))
    return O, moved


def smooth_moved(O, F, moved, loops, it=6):
    adj, deg = sud.laplacian(F, len(O))
    for _ in range(it):
        q = (adj @ O) / deg[:, None]
        O[moved, 2] = np.maximum(O[moved, 2], 0.5 * O[moved, 2] + 0.5 * q[moved, 2])
    return O


def top_body():
    V, F, loops = v3.skin_cut(top_keep, 0.95, 1.47, (0.010,), 6)
    O = v3.lay(V, F, loops, lambda p: np.full(len(p), GAP), 40)
    O, moved = drop_front(O)
    O = smooth_moved(O, F, moved, loops)
    return O, F, loops


def armhole_seam(O, F, s):
    """Costura de la sisa: donde la tela corta el plano |x| = 0,150 + 0,081·(y − 1,232), de la axila por arriba."""
    g = np.abs(O[:, 0]) - (0.150 + 0.081 * (O[:, 1] - 1.232))
    E = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0)
    a, b = E.T
    cut = (g[a] * g[b] < 0) & (np.sign(O[a, 0]) == s) & (O[a, 1] > 1.225) & (O[b, 1] > 1.225)
    a, b = a[cut], b[cut]
    t = (g[a] / (g[a] - g[b]))[:, None]
    p = O[a] + (O[b] - O[a]) * t
    c = p.mean(0)
    ang = np.arctan2(p[:, 1] - c[1], p[:, 2] - c[2])
    p, ang = p[np.argsort(ang)], np.sort(ang)
    gaps = np.diff(np.r_[ang, ang[0] + 2 * math.pi])
    k = gaps.argmax()
    p = np.roll(p, -(k + 1), 0)                     # abierta por el hueco mayor (bajo la axila)
    return v2.relax(v2.resample(p, 0.004), 4, False)


def vivo_path(cloth, sheet, s):
    """Vivo de delante y de detrás de un lado, unidos bajo la axila en U."""
    fp, _ = tt.flat(cloth, np.asarray(VIVO_F) * [s, 1], 1)
    bp, _ = tt.flat(cloth, np.asarray(VIVO_B) * [s, 1], -1)
    up, _ = tt.on_phi(cloth, [U_BOTTOM[0]], [U_BOTTOM[1]], s)
    ctrl = np.vstack([fp, up, bp[::-1]])
    p = tt.curve(ctrl, 140)
    for _ in range(2):
        p = sheet.on(p)[0]
    q, n = sheet.on(p)
    return q, unit(v2.relax(n, 3, False))


def triangle(cloth):
    """Adorno: triángulo en punta hacia abajo, con grosor."""
    k = 0.003
    poly = [(-0.0175 + k, 1.314), (0.0175 - k, 1.314), (0.0175 - k * 0.3, 1.314 - k * 0.9), (0.0012, 1.2835),
            (-0.0012, 1.2835), (-0.0175 + k * 0.3, 1.314 - k * 0.9)]
    place = lambda xy: tt.flat(cloth, xy + [0, 1.298], 1)
    return [m for m, _ in tf.patch(place, np.asarray(poly) - [0, 1.298], 0.0015)]


def top():
    lm.NK = NK
    O, F, loops = top_body()
    print("MEDIDA top tela: %d bordes, %d vértices" % (len(loops), len(O)))
    si, sw = lm.cloth_anchors(O, GAP)
    lm.measure(O, F, si, sw)
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    parts = []
    f, y = phi(O), O[:, 1]
    bottom = min((lp for lp in loops if np.abs(O[lp, 0]).mean() < 0.12), key=lambda lp: O[lp, 1].mean())
    db = cKDTree(O[bottom]).query(O)[0]
    inner = (db < 0.008) | ((db < 0.030) & (f < 80))
    v, fc, src = v2.edge_sheet(O, F, inner, 0.0010)
    parts.append((v, fc, "tela", (si[src], sw[src]), True, None))
    add = lambda mesh, zone, tight=True: parts.append(anchored(mesh, zone, cloth.anchors, tight))
    # cuello (el del leotardo con mangas, sin costura de detrás)
    neck = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 1.33) & (sud.main_bone != "Head")
    for mesh, _ in lm.collar()[:4]:
        parts.append(anchored(mesh, "tela", lambda p: sud.nearest_skin(p, 8, neck), True))
    # ribete del bajo y cordón de las muñecas
    for lp in loops:
        p = v3.smooth_path(O[lp], 0.004, 6, 0.5)
        n, sd = tt.edge_frame(sheet, p)
        if lp is bottom:
            add(tt.band(p + sd * 0.003, n, sd, 0.010, 0.0025, 0.0010, True, 8), "vivos")
        elif O[lp, 1].mean() < 1.3:                  # muñeca
            arm = (np.sign(P0[:, 0]) == np.sign(O[lp, 0].mean())) & (sud.arm_w > 0.5) & ~sud.hand_like
            parts.append(anchored(tt.band(p, n, sd, 0.0020, 0.0010, 0.0006, True, 6), "tela",
                                  lambda q, arm=arm: sud.nearest_skin(q, 8, arm)))
    tri = lambda w, hh: [(-0.0004, -w / 2), (hh, -w / 4), (hh, w / 4), (-0.0004, w / 2)]
    # costura de la base del cuello
    fa = np.linspace(0, 180, 46)
    ring = [tt.on_phi(cloth, fa, lm.neck_y(np.c_[np.sin(np.radians(fa)), np.zeros(46), Z0 + np.cos(np.radians(fa))], 1)
                      - 0.002, s) for s in (1, -1)]
    p = np.vstack([ring[0][0], ring[1][0][::-1][1:-1]])
    n = np.vstack([ring[0][1], ring[1][1][::-1][1:-1]])
    add(bl_tube(p, n, tri(0.0012, 0.0006)), "tela")
    for s in (1, -1):
        p = armhole_seam(O, F, s)
        q, n = sheet.on(p)
        add(tr.sweep(q, n, tri(0.0012, 0.0006)), "tela")
        q, n = vivo_path(cloth, sheet, s)
        add(lm.bump(q, n, 0.006, 0.0012), "vivos")
    h = tt.curve(np.vstack([np.asarray(HORIZ) * [1, 1], (np.asarray(HORIZ) * [-1, 1])[::-1][1:]]), 40)
    q, n = tt.flat(cloth, h, 1)
    add(lm.bump(q, n, 0.008, 0.0012), "vivos")
    for mesh in triangle(cloth):
        add(mesh, "adorno")
    return write_piece(parts, "top_neos", "Top naranja de cuello alto", [0.99, 0.46, 0.17], ZONES_TOP, "ropa_torso", [])


def bl_tube(p, n, prof):
    return lm.bl.closed_tube(p, n, prof)


# ---------------- falda ----------------
HIP_T = P0[lm.v2.F0[((sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 0.55) & (P0[:, 1] < 1.10))[lm.v2.F0].all(1)]]


def skin_r(fa, y, last=True):
    """Radio de la piel desde el eje (0, y, Z0) hacia φ (grados, con signo: + izquierda)."""
    a = np.radians(fa)
    d = np.c_[np.sin(a), np.zeros_like(a), np.cos(a)]
    o = np.c_[np.zeros_like(a), y, np.full_like(a, Z0)]
    r = tf.cast(o, d, HIP_T, last)
    return np.where(np.isnan(r), 0.0, r)


def periodic(fa, tab):
    """Tabla por |φ| (0–180) en una vuelta con signo."""
    return np.interp(np.abs(fa), PH5, tab)


def waistband():
    NC, NR = 72, 5
    fa = np.linspace(-180, 180, NC, endpoint=False)
    y0, y1 = periodic(fa, WB_LOW), periodic(fa, WB_TOP)
    ys = y0[None] + (y1 - y0)[None] * np.linspace(0, 1, NR)[:, None]
    R = np.stack([skin_r(fa, ys[j]) for j in range(NR)]) + 0.0045
    for _ in range(3):
        R = np.maximum(R, 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1)))
    th = 0.003
    d = np.c_[np.sin(np.radians(fa)), np.zeros(NC), np.cos(np.radians(fa))]
    # sección (dr, dy, fila): canto de abajo redondo, cara de fuera, canto de arriba redondo, cara de dentro
    rows = [(0.0, 0.0015, 0), (0.0011, 0.0004, 0), (0.0026, 0.0004, 0)]
    rows += [(th, 0.0, j) for j in range(1, NR - 1)]
    rows += [(0.0026, -0.0004, NR - 1), (0.0011, -0.0004, NR - 1), (0.0, -0.0015, NR - 1)]
    rows += [(0.0, 0.0, j) for j in range(NR - 2, 0, -1)]
    G = np.stack([np.c_[0 * fa, ys[j] + dy, 0 * fa + Z0] + d * (R[j] + dr)[:, None] for dr, dy, j in rows])
    v = G.reshape(-1, 3)
    f = cs.faces(len(rows), NC, True, True)
    return orient_out(v, f)


def orient_out(v, f):
    """Caras de una banda cerrada alrededor del eje: hacia fuera del eje en la cara de fuera."""
    c = v[f].mean(1)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    rad = c - np.c_[0 * c[:, 0], c[:, 1], np.full(len(c), Z0)]
    return v, (f if (fn * rad).sum() > 0 else f[:, ::-1])


def flare():
    """Vuelo: rejilla (filas s, columnas φ) de fuera y de dentro, cosidas en el bajo. Devuelve también el bajo y, por
    vértice, la columna y s."""
    fa = np.linspace(-180, 180, NCOL, endpoint=False)
    d = np.c_[np.sin(np.radians(fa)), np.zeros(NCOL), np.cos(np.radians(fa))]
    yt = periodic(fa, WB_LOW) + 0.004
    r0 = skin_r(fa, yt) + 0.0045 + 0.0012
    yh, rh = periodic(fa, HEM_Y), periodic(fa, HEM_R)
    s = np.linspace(0, 1, NROW)[:, None] ** 1.3                 # más filas junto a la cinturilla
    wave = np.cos(np.radians(fa) * WAVES)[None] * s ** 1.5
    Y = yt[None] + (yh - yt)[None] * s + 0.012 * wave
    R = r0[None] + (rh - r0)[None] * s + 0.022 * wave
    for j in range(1, NROW):                          # cadera, glúteo y muslo: nunca a menos de 2 cm
        need = skin_r(fa, Y[j]) + 0.020
        R[j] = np.maximum(R[j], need)
    for _ in range(4):
        R[1:] = np.maximum(R[1:], 0.5 * R[1:] + 0.25 * (np.roll(R[1:], 1, 1) + np.roll(R[1:], -1, 1)))
    pos = lambda Rr: np.stack([np.c_[0 * fa, Y[j], np.full(NCOL, Z0)] + d * Rr[j][:, None] for j in range(NROW)])
    out, inn = pos(R), pos(R - 0.0010)
    G = np.concatenate([out, inn[::-1]])
    v = G.reshape(-1, 3)
    f = cs.faces(2 * NROW, NCOL, False, True)
    f = orient_flare(v, f)
    col = np.tile(np.arange(NCOL), 2 * NROW)
    sv = np.concatenate([np.repeat(s[:, 0], NCOL), np.repeat(s[::-1, 0], NCOL)])
    hem = (out[-1] + inn[-1]) / 2
    print("MEDIDA falda: radio del bajo %.3f a %.3f; holgura mín a la piel bajo la cinturilla %.1f mm" % (
        np.linalg.norm((hem - [0, 0, Z0])[:, [0, 2]], axis=1).min(), np.linalg.norm((hem - [0, 0, Z0])[:, [0, 2]], axis=1).max(),
        1000 * min((R[j] - skin_r(fa, Y[j])).min() for j in range(2, NROW))))
    return (v, f), hem, d, col, sv, fa


def orient_flare(v, f):
    c = v[f].mean(1)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    rad = c - np.c_[0 * c[:, 0], c[:, 1], np.full(len(c), Z0)]
    outer = (f < NROW * NCOL).all(1)
    return f if (fn[outer] * rad[outer]).sum() > 0 else f[:, ::-1]


def skirt_weights(x, s):
    """Cadera × (1 − 0,5·s); el resto, entre los muslos según x."""
    JN = sud.JN
    hips, lu, ru = JN.index("Hips"), JN.index("LeftUpperLeg"), JN.index("RightUpperLeg")
    left = np.clip(0.5 + x / 0.2, 0, 1)
    w = np.c_[1 - 0.5 * s, 0.5 * s * left, 0.5 * s * (1 - left), np.zeros(len(s))]
    j = np.tile([hips, lu, ru, hips], (len(s), 1))
    return j, w / w.sum(1, keepdims=True)


def skirt():
    hip = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 0.85) & (P0[:, 1] < 1.05)
    parts = []
    wb = waistband()
    parts.append(anchored(wb, "cinturilla", lambda p: sud.nearest_skin(p, 8, hip), True))
    (v, f), hem, d, col, sv, fa = flare()
    y_a = periodic(fa, WB_LOW) - 0.010
    base = np.c_[0 * fa, y_a, np.full(len(fa), Z0)] + d * skin_r(fa, y_a)[:, None]
    csi, csw = sud.nearest_skin(base, 8, hip)
    parts.append((v, f, "vinilo", (csi[col], csw[col]), False, skirt_weights(v[:, 0], sv)))
    tube = lm.bl.closed_tube(hem, np.tile([0, 1.0, 0], (len(hem), 1)),
                             [(0.0025 * math.cos(a), 0.0025 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)])
    tv = np.asarray(tube[0])
    k = cKDTree(hem).query(tv)[1]
    parts.append((tv, tube[1], "cordon", (csi[k], csw[k]), False, skirt_weights(tv[:, 0], np.ones(len(tv)))))
    card = write_piece(parts, "falda_neos", "Falda de vinilo lima", [0.69, 0.86, 0.46], ZONES_SKIRT, "accesorio", [])
    sys.path.insert(0, str(HERE.parent / "herramientas"))
    import fisica_pack                                                       # D6b: bajo la cinturilla
    card["fisica"] = [fisica_pack.anillo(np.vstack([p[0] for p in parts]), min(WB_LOW) - 0.01, RING_SEGMENTS)]
    return card


# ---------------- braguita ----------------
def brief_keep(V):
    p = V[:, :3]
    top = p[:, 1] - table(phi(p), BR_TOP)
    leg = ct.bottom(BR_F, BR_B, top=0.955, leg_max=0.40, y_low=0.765)(V)
    arm = np.where(np.maximum(V[:, 4], V[:, 5]) > 0.5, 0.02, -1.0)
    return -np.max([top, leg, arm], 0)


def brief():
    V, F, loops = v3.skin_cut(brief_keep, 0.74, 1.02, (0.010,), 6)
    O = tt.hug(V, V, 9, 1)                             # la piel separada, sin alisar (entra en el surco)
    print("MEDIDA braguita: %d bordes, %d vértices" % (len(loops), len(O)))
    si, sw = lm.cloth_anchors(O, GAP)
    lm.measure(O, F, si, sw)
    cloth, sheet = tf.Cloth(O, F, si, sw), v2.Sheet(O, F)
    parts = [(O, F, "tela", (si, sw), True, None)]
    for lp in loops:
        p = v3.smooth_path(O[lp], 0.006, 6, 0.5)
        n, sd = tt.edge_frame(sheet, p)
        parts.append(anchored(tt.band(p, n, sd, 0.0020, 0.0010, 0.0004, True, 4), "tela", cloth.anchors))
    return write_piece(parts, "braguita_neos", "Braguita gris oscuro", [0.31, 0.27, 0.28], ZONES_BRIEF, "ropa_piernas", [])


def main():
    cards = [top(), skirt(), brief()]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": PACK_ID, "nombre": PACK_NAME, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, {"top_neos": ZONES_TOP, "falda_neos": ZONES_SKIRT, "braguita_neos": ZONES_BRIEF})
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
