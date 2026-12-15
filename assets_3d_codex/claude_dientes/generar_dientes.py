"""Dientes (M68, ruta/pasos/M68_dientes_colmillos.md), sin plano: formas propias sobre el cuerpo.

Uso:  /snap/blender/current/5.2/python/bin/python3.13 generar_dientes.py   (numpy)
Lee godot/datos/humana/cuerpo.glb (bolsa de la boca, labios y formas; los extremos de cada deslizador ya van horneados
en sus formas, `@factor`: peso 1 = extremo). Escribe godot/packs/claude_dientes/:
  dientes            arcadas de arriba (Head) y de abajo (Jaw), dientes separados (estilos clásico y semirrealista)
  dientes_anime      lo mismo en arcada lisa (una banda por arcada): «por_estilo» → anime de la pieza «dientes»
- Todo dentro de la bolsa con margen ≥ MARGEN a su pared.
- Formas: cada forma del cuerpo que mueve la boca más de 0,3 mm. Cada diente (y cada punto de la arcada lisa) se mueve
  rígido con la bolsa que tiene cerca (giro + traslación por mínimos cuadrados, pesos por distancia): lo de arriba con
  la bolsa de arriba; lo de abajo, con la de `Jaw` (así las visemas abren la boca). Además no pasan la línea de los
  labios ni la pared de delante de la bolsa (keep_hidden), y su borde queda a ARRIBA_Y[0] / ABAJO_Y[0] de la costura.
- Los colmillos se quitaron (usuario, 2026-12-14): se harán de otra manera.
"""
import hashlib, json, math, struct, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "claude_gorra"))
import glb
import uv_atlas  # M27c

ROOT = HERE.parents[1]
OUT = ROOT / "godot" / "packs" / "claude_dientes"
D = math.radians

# --- medidas (metros) ---
MARGEN = 0.0012            # dientes: hueco mínimo a la pared de la bolsa (ficha: ≥ 1 mm)
CENTRO_Z = 0.085           # centro de la arcada (vista de arriba), dentro de la bolsa
ARRIBA_Y = (0.0018, 0.0120)  # dientes de arriba: de 1,8 mm sobre la línea de los labios a 12 mm (encía)
ABAJO_Y = (0.0018, 0.0110)   # dientes de abajo: de 1,8 mm bajo la línea a 11 mm
# Dientes de media arcada, del centro hacia atrás: (nombre, ancho por la arcada, fondo, alto relativo, punta)
DIENTES = [("incisivo", 0.0080, 0.0030, 1.00, 0.0), ("lateral", 0.0064, 0.0028, 0.90, 0.0),
           ("canino", 0.0068, 0.0042, 1.00, 0.8), ("premolar", 0.0064, 0.0055, 0.82, 0.0),
           ("premolar", 0.0064, 0.0055, 0.80, 0.0), ("molar", 0.0085, 0.0070, 0.72, 0.0),
           ("molar", 0.0085, 0.0070, 0.70, 0.0)]
HUECO = 0.0005             # entre dientes, por la arcada
ALTO = 0.0060              # alto de un diente separado (del borde a la encía, que va dentro de la bolsa)
BANDA = (0.0042, 0.0022)   # arcada lisa (anime): alto y fondo


# ---------------- cuerpo ----------------
body, body_buf = glb.read(ROOT / "godot/datos/humana/cuerpo.glb")
B = glb.mesh_data(body, body_buf)
P0 = B["POSITION"].astype(float)
TRI = B["indices"].reshape(-1, 3)
JN = glb.joint_names(body)
JW = (B["WEIGHTS_0"] * (B["JOINTS_0"] == JN.index("Jaw"))).sum(1)
BAG = B["COLOR_0"][:, 1] < 0.5                                           # bolsa de la boca (9.8b)
TARGETS = {k: v.astype(float) for k, v in B["targets"].items()}
MOUTH = np.where((np.abs(P0[:, 0]) < 0.045) & (P0[:, 1] > 1.44) & (P0[:, 1] < 1.54) & (P0[:, 2] > 0.04)
                 & (BAG | (P0[:, 2] > 0.11)))[0]                         # bolsa y labios
UPPER = JW < 0.3
LOWER = JW > 0.5


def seam():
    """Línea de los labios: vértices de un labio con un vértice del otro (al otro lado del peso de Jaw) a ≤ 2 mm."""
    lip = np.where((np.abs(P0[:, 0]) < 0.04) & (P0[:, 1] > 1.475) & (P0[:, 1] < 1.497) & (P0[:, 2] > 0.125))[0]
    up, lo = lip[UPPER[lip]], lip[LOWER[lip]]
    d = np.sqrt(((P0[up][:, None] - P0[lo][None]) ** 2).sum(-1))
    return up[d.min(1) <= 0.002], lo[d.min(0) <= 0.002]


SEAM_UP, SEAM_LO = seam()
LINE_Y = 0.5 * (P0[SEAM_UP, 1].mean() + P0[SEAM_LO, 1].mean())          # línea donde se tocan los labios


GY = np.arange(1.44, 1.5401, 0.0005)


def raster(points, tris, gu, gv, axes=(0, 1, 2), sign=1.0):
    """El valor más grande (sign = 1) o más pequeño (-1) de la coordenada axes[2] de los triángulos tris de points en
    la rejilla gu × gv (coordenadas axes[0] y axes[1]; la primera, |x|); -inf / +inf donde no hay."""
    a0, a1, a2 = axes
    grid = np.full((len(gu), len(gv)), -np.inf)
    for t in points[tris]:
        t = t[:, [a0, a1, a2]] * [1.0, 1.0, sign]
        i = np.where((gu >= t[:, 0].min()) & (gu <= t[:, 0].max()))[0]
        j = np.where((gv >= t[:, 1].min()) & (gv <= t[:, 1].max()))[0]
        if len(i) == 0 or len(j) == 0:
            continue
        X, Y = np.meshgrid(gu[i], gv[j], indexing="ij")
        e0, e1 = t[1, :2] - t[0, :2], t[2, :2] - t[0, :2]
        det = e0[0] * e1[1] - e0[1] * e1[0]
        if abs(det) < 1e-14:
            continue
        px, py = X - t[0, 0], Y - t[0, 1]
        u = (px * e1[1] - py * e1[0]) / det
        v = (e0[0] * py - e0[1] * px) / det
        z = np.where((u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9), t[0, 2] + u * (t[1, 2] - t[0, 2]) + v * (t[2, 2] - t[0, 2]), -np.inf)
        grid[np.ix_(i, j)] = np.maximum(grid[np.ix_(i, j)], z)
    return grid * sign


def gj(y):
    return np.clip(np.round((y - GY[0]) / 0.0005).astype(int), 0, len(GY) - 1)


def bag_slice(y0):
    """Segmentos (x, z) del corte de la bolsa a la altura y0."""
    t = P0[TRI[BAG[TRI].all(1)]]
    s = t[..., 1] - y0
    out = []
    for k in range(len(t)):
        if (s[k] > 0).all() or (s[k] < 0).all():
            continue
        pts = [t[k, i] + (t[k, (i + 1) % 3] - t[k, i]) * s[k, i] / (s[k, i] - s[k, (i + 1) % 3])
               for i in range(3) if (s[k, i] > 0) != (s[k, (i + 1) % 3] > 0)]
        if len(pts) == 2:
            out.append([[pts[0][0], pts[0][2]], [pts[1][0], pts[1][2]]])
    return np.array(out)


def wall_radius(theta, y_lo, y_hi):
    """Distancia del centro de la arcada a la pared de la bolsa en la dirección theta (0 = delante), la menor entre
    y_lo e y_hi."""
    d = np.stack([np.sin(theta), np.cos(theta)], -1)
    best = np.full(len(theta), np.inf)
    for y0 in np.linspace(y_lo, y_hi, 8):
        seg = bag_slice(y0)
        a, b = seg[:, 0] - [0.0, CENTRO_Z], seg[:, 1] - [0.0, CENTRO_Z]
        e = b - a
        for k, dk in enumerate(d):
            den = dk[0] * e[:, 1] - dk[1] * e[:, 0]
            ok = np.abs(den) > 1e-12
            t = np.where(ok, (a[:, 0] * e[:, 1] - a[:, 1] * e[:, 0]) / np.where(ok, den, 1), -1)
            u = np.where(ok, (a[:, 0] * dk[1] - a[:, 1] * dk[0]) / np.where(ok, den, 1), -1)
            hit = t[ok & (t > 0) & (u >= 0) & (u <= 1)]
            if len(hit):
                best[k] = min(best[k], hit.min())
    return best


# ---------------- mallas ----------------
def faces(rings, sides, closed_start=True, closed_end=True):
    f = []
    for i in range(rings - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            f += [[a, b, a + sides], [b, b + sides, a + sides]]
    n = rings * sides
    if closed_start:
        f += [[n, (j + 1) % sides, j] for j in range(sides)]
    if closed_end:
        f += [[n + 1, (rings - 1) * sides + j, (rings - 1) * sides + (j + 1) % sides] for j in range(sides)]
    return np.array(f)


def outward(v, f):
    vol = np.einsum("ij,ij->i", v[f[:, 0]], np.cross(v[f[:, 1]], v[f[:, 2]])).sum()
    return f if vol > 0 else f[:, ::-1]


def rounded_rect(n, half_w, half_d, e=0.35):
    """Contorno de un rectángulo redondeado (superelipse) de n puntos: (ancho, fondo)."""
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    c, s = np.cos(a), np.sin(a)
    return np.stack([half_w * np.sign(c) * np.abs(c) ** e, half_d * np.sign(s) * np.abs(s) ** e], -1)


def arch_frame(theta, radius):
    """Punto de la arcada (x, z) y sus ejes: radial (hacia fuera) y tangente."""
    er = np.array([math.sin(theta), 0.0, math.cos(theta)])
    et = np.array([math.cos(theta), 0.0, -math.sin(theta)])
    return np.array([0.0, 0.0, CENTRO_Z]) + er * radius, er, et


class Arch:
    """Contorno de fuera de una arcada (polar, desde CENTRO_Z): la pared de la bolsa menos MARGEN."""

    def __init__(self, y_lo, y_hi):
        self.theta = np.linspace(-D(115), D(115), 231)
        self.radius = wall_radius(self.theta, y_lo, y_hi) - MARGEN
        step = np.hypot(np.diff(self.radius), self.radius[:-1] * np.diff(self.theta))
        self.length = np.concatenate([[0], np.cumsum(step)])
        self.length -= np.interp(0.0, self.theta, self.length)          # longitud de arco desde el centro

    def at(self, s):
        """theta y radio a la longitud de arco s (con signo) desde el centro."""
        th = np.interp(s, self.length, self.theta)
        return th, np.interp(th, self.theta, self.radius)


def tooth(arch, s0, width, depth, y_edge, y_gum, point, upper):
    """Un diente: superelipse por la arcada (ancho × fondo), de la encía al borde; la punta (canino) más larga."""
    th, r = arch.at(s0)
    c, er, et = arch_frame(th, r - depth / 2)
    sgn = 1 if upper else -1                                             # del borde hacia la encía
    h = abs(y_gum - y_edge)
    levels = [(0.0, 0.55), (0.06, 0.85), (0.18, 1.0), (0.6, 1.0), (0.85, 0.92), (1.0, 0.78)]  # (alto, escala)
    sides = 10
    ring = rounded_rect(sides, width / 2, depth / 2)
    rings = []
    for k, (t, sc) in enumerate(levels):
        y = y_edge + sgn * (t * h) - (sgn * point * 0.001 if k == 0 else 0.0)
        tip = 1.0 - (0.45 if (point and k == 0) else 0.0)
        p = c[None] + et[None] * ring[:, :1] * sc * tip + er[None] * ring[:, 1:] * sc
        p[:, 1] = y
        rings.append(p)
    rings = np.array(rings)
    v = np.vstack([rings.reshape(-1, 3), rings[0].mean(0) - [0, sgn * 0.0003, 0], rings[-1].mean(0) + [0, sgn * 0.0003, 0]])
    return v, outward(v, faces(len(levels), sides))


def separated(arch, upper):
    """Los 14 dientes de una arcada; cada uno con su índice (para moverlo rígido)."""
    y0, y1 = (LINE_Y + ARRIBA_Y[0], LINE_Y + ARRIBA_Y[1]) if upper else (LINE_Y - ABAJO_Y[0], LINE_Y - ABAJO_Y[1])
    parts = []
    for side in (1, -1):
        s = HUECO / 2
        for name, width, depth, tall, point in DIENTES:
            mid = s + width / 2
            y_edge = edge_below_seam(arch, side * mid, width, y0, upper)
            y_gum = y0 + (ALTO if upper else -ALTO) * tall                     # la encía, donde siempre (más corto)
            parts.append(tooth(arch, side * mid, width - HUECO, depth, y_edge, y_gum, point, upper))
            s += width
    return parts


def edge_below_seam(arch, s0, width, y0, upper):
    """El borde del diente, a ARRIBA_Y[0] (ABAJO_Y[0]) de la costura de su labio en todo su ancho: en las comisuras la
    costura se curva y la altura de serie (desde LINE_Y) dejaría el diente a la altura de la rendija."""
    x = arch_frame(*arch.at(s0))[0][0]
    seam = SEAM_UP if upper else SEAM_LO
    near = seam[np.abs(P0[seam, 0] - x) < width / 2 + 0.001]
    if not len(near):
        return y0
    return max(y0, P0[near, 1].max() + ARRIBA_Y[0]) if upper else min(y0, P0[near, 1].min() - ABAJO_Y[0])


def band(arch, upper, s_end):
    """Arcada lisa: una banda de rectángulo redondeado (alto × fondo) por la arcada, de -s_end a s_end."""
    y_edge = LINE_Y + ARRIBA_Y[0] if upper else LINE_Y - ABAJO_Y[0]
    y_mid = y_edge + (BANDA[0] / 2 if upper else -BANDA[0] / 2)
    sides = 10
    sec = rounded_rect(sides, BANDA[1] / 2, BANDA[0] / 2, 0.5)           # (fondo, alto)
    rings = []
    ss = np.linspace(-s_end, s_end, 49)
    for s in ss:
        th, r = arch.at(s)
        c, er, et = arch_frame(th, r - BANDA[1] / 2)
        sc = min(1.0, 0.35 + 0.65 * min(1.0, (s_end - abs(s)) / 0.002))  # extremos redondos
        p = c[None] + er[None] * sec[:, :1] * sc
        p[:, 1] = y_mid + sec[:, 1] * sc
        rings.append(p)
    rings = np.array(rings)
    v = np.vstack([rings.reshape(-1, 3), rings[0].mean(0), rings[-1].mean(0)])
    return v, outward(v, faces(len(ss), sides))


# ---------------- formas ----------------
def rigid_moves(centers, pool, sigma, k=40, points=None, group=None):
    """Para cada forma, el desplazamiento de points (por defecto, los centros) movidos rígidos (giro + traslación por
    mínimos cuadrados, pesos gaussianos de la distancia) con los k vértices de pool más cercanos a su centro
    (centers[group]). Solo las formas que mueven la boca más de 0,3 mm."""
    points = centers if points is None else points
    group = np.arange(len(centers)) if group is None else group
    d2 = ((centers[:, None] - P0[pool][None]) ** 2).sum(-1)
    order = np.argsort(d2, 1)[:, :k]
    near = pool[order]
    w = np.exp(-np.take_along_axis(d2, order, 1) / sigma ** 2) + 1e-12
    w /= w.sum(1, keepdims=True)
    src = P0[near]
    pc = (w[..., None] * src).sum(1)
    out = {}
    for name, delta in TARGETS.items():
        if np.abs(delta[MOUTH]).max() <= 0.0003:
            continue
        dst = src + delta[near]
        qc = (w[..., None] * dst).sum(1)
        H = np.einsum("nk,nki,nkj->nij", w, src - pc[:, None], dst - qc[:, None])
        U, _, Vt = np.linalg.svd(H)
        V = np.transpose(Vt, (0, 2, 1))
        det = np.sign(np.linalg.det(V @ np.transpose(U, (0, 2, 1))))
        V[:, :, 2] *= det[:, None]
        R = V @ np.transpose(U, (0, 2, 1))                               # V · D · Uᵀ
        out[name] = np.einsum("nij,nj->ni", R[group], points - pc[group]) + qc[group] - points
    return out


def own_pool(upper, outside):
    """Vértices de la boca del lado propio: la bolsa, o bolsa y labios (outside)."""
    side = UPPER if upper else LOWER
    m = np.zeros(len(P0), bool); m[MOUTH] = True
    return np.where(m & side & (BAG | outside))[0]


def teeth_targets(parts, upper):
    """Cada diente, rígido con la bolsa de su lado que tiene cerca (la de su centro)."""
    centers = np.array([v.mean(0) for v, _ in parts])
    pts = np.concatenate([v for v, _ in parts])
    group = np.concatenate([np.full(len(v), k) for k, (v, _) in enumerate(parts)])
    return rigid_moves(centers, own_pool(upper, False), 0.008, 40, pts, group)


def seam_follow(v, upper):
    """Para cada forma, el desplazamiento de la línea de los labios de su lado a la x de cada punto (media gaussiana
    en x de sus vértices): el paso y lo que sale siguen el borde de su labio."""
    line = SEAM_UP if upper else SEAM_LO
    w = np.exp(-((np.abs(v[:, 0])[:, None] - np.abs(P0[line, 0])[None]) / 0.002) ** 2) \
        * (np.sign(v[:, 0])[:, None] == np.sign(P0[line, 0])[None]) + 1e-12
    w /= w.sum(1, keepdims=True)
    return {name: w @ d[line] for name, d in TARGETS.items() if np.abs(d[MOUTH]).max() > 0.0003}


# ---------------- .glb ----------------
def vertex_normals(v, f):
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def atlas(pos, tris):
    """M27c: islas sin solapes (repite los vértices de sus bordes); src: vértice nuevo → original."""
    return uv_atlas.atlas(pos, tris)


def write_glb(path, pos, tris, bones, tg_all, name):
    rig, rig_buf = body, body_buf                                        # el esqueleto del cuerpo (tiene Jaw)
    names_rig = glb.joint_names(rig)
    joint = np.array([names_rig.index(b) for b in bones])
    ibm = glb.accessor(rig, rig_buf, rig["skins"][0]["inverseBindMatrices"]).astype(np.float32)
    blob = bytearray(); views = []; accs = []

    def add(arr, ctype, kind, target=None, minmax=False):
        arr = np.ascontiguousarray(arr)
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes,
                      **({"target": target} if target else {})})
        blob.extend(arr.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr), "type": kind}
        if minmax:
            a["min"] = arr.min(0).tolist(); a["max"] = arr.max(0).tolist()
        accs.append(a)
        return len(accs) - 1

    def add_sparse(delta):
        moving = np.where(np.abs(delta).max(1) > 1e-7)[0].astype(np.uint32)
        if len(moving) > 0.6 * len(delta) or len(moving) == 0:
            return add(delta, 5126, "VEC3", None, True)
        iv = add(moving, 5125, "SCALAR")
        vv = add(delta[moving], 5126, "VEC3")
        accs.append({"componentType": 5126, "count": len(delta), "type": "VEC3",
                     "min": delta.min(0).tolist(), "max": delta.max(0).tolist(),
                     "sparse": {"count": int(len(moving)), "indices": {"bufferView": accs[iv]["bufferView"], "componentType": 5125},
                                "values": {"bufferView": accs[vv]["bufferView"]}}})
        return len(accs) - 1

    nrm = vertex_normals(pos, tris)
    src, tris, uv = atlas(pos, tris)
    pos, nrm, joint = pos[src], nrm[src], joint[src]
    tg_all = {k: d[src].astype(np.float32) for k, d in tg_all.items()}
    n = len(pos)
    joints = np.zeros((n, 4), np.uint16); joints[:, 0] = joint
    weights = np.zeros((n, 4), np.float32); weights[:, 0] = 1
    attrs = {
        "POSITION": add(pos.astype(np.float32), 5126, "VEC3", 34962, True),
        "NORMAL": add(nrm.astype(np.float32), 5126, "VEC3", 34962),
        "TEXCOORD_0": add(uv.astype(np.float32), 5126, "VEC2", 34962),
        "JOINTS_0": add(joints, 5123, "VEC4", 34962),
        "WEIGHTS_0": add(weights, 5126, "VEC4", 34962),
    }
    names = list(tg_all)
    tg = [{"POSITION": add_sparse(tg_all[k])} for k in names]
    ind = add(tris.astype(np.uint32).ravel(), 5125, "SCALAR", 34963)
    ibm_acc = add(ibm.reshape(-1, 16), 5126, "MAT4")
    doc = {
        "asset": {"version": "2.0", "generator": "GameMolde generar_dientes.py"},
        "scene": 0, "scenes": rig["scenes"], "nodes": rig["nodes"],
        "skins": [{**rig["skins"][0], "inverseBindMatrices": ibm_acc}],
        "meshes": [{"name": name, "extras": {"targetNames": names},
                    "primitives": [{"attributes": attrs, "indices": ind, "targets": tg, "mode": 4}]}],
        "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
    }
    doc["nodes"][next(i for i, nd in enumerate(doc["nodes"]) if "mesh" in nd)]["name"] = name
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    while len(blob) % 4:
        blob.append(0)
    total = 12 + 8 + len(js) + 8 + len(blob)
    data = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js \
        + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    path.write_bytes(data)
    print("MEDIDA %s: %d vértices, %d triángulos, %d formas, %.2f MB" % (name, len(pos), len(tris), len(names), len(data) / 1e6))
    return hashlib.sha256(data).hexdigest()


def join(parts):
    v = np.concatenate([p[0] for p in parts])
    f, base = [], 0
    for p in parts:
        f.append(p[1] + base)
        base += len(p[0])
    return v, np.concatenate(f)


def merge_targets(*groups):
    names = sorted(set().union(*[set(g[0]) for g in groups]))  # ordenadas: el .glb sale siempre igual
    out = {}
    for name in names:
        out[name] = np.concatenate([g[0][name] if name in g[0] else np.zeros((g[1], 3)) for g in groups])
    return out


# ---------------- piezas ----------------
GXW = np.arange(0.0, 0.0451, 0.0005)                                    # rejilla de la bolsa (|x| × y) para los dientes


def keep_hidden(v, group, moved, upper):
    """Que no asomen ni entren en los labios: cada diente (o punto de la banda, en anime) sube (los de abajo, baja) al
    menos lo que la línea de los labios a su x, en todos sus vértices: los de delante, enteros (de 0 en z = 0,110 a 1
    en z = 0,125, y de 1 en |x| = 18 mm a 0 en |x| = 24 mm); a un diente separado, lo que falta se lo da encogiéndolo
    (la encía no se mueve; queda al menos 1 mm). Y todo queda a MARGEN / 2 por detrás de la pared de dentro de los
    labios que tiene delante (la cara de delante de la bolsa, en la rejilla |x| × y)."""
    up_, lo_ = seam_follow(v, True), seam_follow(v, False)
    t = P0[TRI]
    wall_tris = TRI[BAG[TRI].all(1) & (t[..., 2] > 0.10).all(1) & (np.abs(t[..., 0]) < 0.045).all(1) & (t[..., 0] > -0.001).all(1)]
    ii = lambda x: np.clip(np.round(x / 0.0005).astype(int), 0, len(GXW) - 1)
    out = {}
    for name, m in moved.items():
        m = m.copy()
        line = (up_[name][:, 1] + lo_[name][:, 1]) / 2 if name in up_ else np.zeros(len(v))
        wall = raster(P0 + TARGETS[name], wall_tris, GXW, GY)
        for g in np.unique(group):
            k = group == g
            need = (line[k] - m[k, 1]).max() if upper else (line[k] - m[k, 1]).min()  # cada vértice, al menos la línea
            need = max(need, 0.0) if upper else min(need, 0.0)
            front = np.clip((v[k, 2].mean() - 0.110) / 0.015, 0.0, 1.0) \
                * np.clip((0.024 - np.abs(v[k, 0]).mean()) / 0.006, 0.0, 1.0)  # lo de delante: entero
            dy = need * front
            if k.sum() > 1:  # diente separado: lo que falta, encogiéndolo (la encía no se mueve, el borde sí)
                bottom, top = v[k, 1].min(), v[k, 1].max()
                frac = (top - v[k, 1]) / (top - bottom) if upper else (v[k, 1] - bottom) / (top - bottom)
                dy = dy + np.clip(need - dy, -(top - bottom - 0.001), top - bottom - 0.001) * frac
            i, j = ii(np.abs(v[k, 0] + m[k, 0])), gj(v[k, 1] + m[k, 1] + dy)
            room = wall[i, j] - MARGEN / 2 - (v[k, 2] + m[k, 2])
            room = room[np.isfinite(room)]
            dz = min(room.min(), 0.0) if len(room) else 0.0
            m[k, 1] += dy
            m[k, 2] += dz
        out[name] = m
    return out


def teeth_piece(pid, anime, arches):
    parts, bones, targets = [], [], []
    for upper in (True, False):
        arch = arches[upper]
        if anime:
            s_end = sum(t[1] for t in DIENTES) - HUECO
            v, f = band(arch, upper, s_end)
            moved = rigid_moves(v, own_pool(upper, False), 0.008)          # cada punto de la banda
            group = [(v, f)]
            ids = np.arange(len(v))
        else:
            group = separated(arch, upper)
            moved = teeth_targets(group, upper)
            ids = np.concatenate([np.full(len(gv_), k) for k, (gv_, _) in enumerate(group)])
        gv, gf = join(group)
        moved = keep_hidden(gv, ids, moved, upper)
        parts.append((gv, gf)); bones += ["Head" if upper else "Jaw"] * len(gv)
        targets.append((moved, len(gv)))
    v, f = join(parts)
    return write_glb(OUT / (pid + ".glb"), v, f, bones, merge_targets(*targets), pid)


def card(pid, nombre, sha):
    return {"id": pid, "nombre": nombre, "archivo": pid + ".glb", "sha256": sha,
            "tipo": "accesorio", "ranura": "accesorio", "especies": ["humana"], "colores": ["principal"],
            "color": [0.95, 0.94, 0.90], "sigue_al_cuerpo": True, "fisica": [], "miniatura": "",
            "anclaje": {"hueso": "", "transform": [0, 0, 0, 0, 0, 0, 1, 1]}}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    arches = {True: Arch(LINE_Y + ARRIBA_Y[0], LINE_Y + ARRIBA_Y[1]), False: Arch(LINE_Y - ABAJO_Y[1], LINE_Y - ABAJO_Y[0])}
    sha_sep = teeth_piece("dientes", False, arches)
    sha_anime = teeth_piece("dientes_anime", True, arches)
    cards = [card("dientes", "Dientes", sha_sep)]
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_dientes", "nombre": "Dientes",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(HERE.parent / "herramientas"))
    import zonas_pack
    zonas_pack.poner(pack, OUT, None, {c["id"]: "porcelana" for c in cards})
    cards[0]["por_estilo"] = {"anime": {"archivo": "dientes_anime.glb", "sha256": sha_anime}}
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    print("MEDIDA línea de los labios y = %.4f; arcada de arriba: delante r %.4f (z %.4f)" % (
        LINE_Y, arches[True].at(0.0)[1], CENTRO_Z + arches[True].at(0.0)[1]))


if __name__ == "__main__":
    main()
