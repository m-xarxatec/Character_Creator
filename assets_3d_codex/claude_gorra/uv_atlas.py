"""Paso M27c: UV en islas sin solapes para los write_glb (ficha ruta/pasos/M27c_uv_sin_solapes.md).

Uso (en un write_glb):  src, tris, uv = uv_atlas.atlas(pos, tris)   y luego pos[src], nrm[src], formas[src]…
Islas por proyección de caja: cada triángulo va a una isla que mira a uno de los 6 ejes (normal · eje > TAU); forro y
cara de fuera, a islas distintas; una isla no se pisa a sí misma (rejilla CELL: se corta, p. ej., en la sisa). Se
repite cada vértice del borde de una isla (src: vértice nuevo -> original), así ningún triángulo cruza de una isla
a otra. Las islas van en un cuadrado, por estantes, con la misma escala.
mapa.write_map repite igual los vértices del mapa (split_of, por la huella de las posiciones).
"""
import hashlib
from collections import deque
import numpy as np

SIZE = 1024       # píxeles de la textura horneada (PatternBake.SIZE)
TAU = 0.4         # PROVISIONAL (M27c): normal · eje mínimo para entrar en una isla (proyección ≤ 2,5 veces más corta)
CELL = 2.0 / SIZE  # PROVISIONAL (M27c): rejilla con la que una isla mira si se pisa, × √(área de la pieza) (el atlas
                   # mide ~1,8 √área de lado: ~1 píxel horneado)
GUTTER_PX = 10    # píxeles entre islas: PatternBake.PADDING (4) a cada lado, más 2
AXES = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
_splits = {}      # huella de las posiciones -> src, para el mapa


def _key(pos):
    return hashlib.sha1(np.ascontiguousarray(pos, np.float32).tobytes()).hexdigest()


def split_of(pos):
    """El src del último atlas de estas posiciones (None si no lo hay)."""
    return _splits.get(_key(pos))


def _neighbours(pos, tris):
    """Triángulos vecinos por arista, con los vértices soldados por posición."""
    weld = np.unique(np.round(pos / 1e-6).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    edges = np.sort(weld[tris[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2)], 1)
    owner = np.repeat(np.arange(len(tris)), 3)
    order = np.lexsort((edges[:, 1], edges[:, 0]))
    edges, owner = edges[order], owner[order]
    nb = [[] for _ in tris]
    for i in np.where((edges[1:] == edges[:-1]).all(1))[0]:
        nb[owner[i]].append(owner[i + 1])
        nb[owner[i + 1]].append(owner[i])
    return nb


def _flat(p, a):
    """Proyección de los puntos p en el plano del eje a (sin espejo: los triángulos que miran al eje, en positivo)."""
    k = a // 2
    return np.stack([p[..., (k + 1) % 3] * (-1.0 if a % 2 else 1.0), p[..., (k + 2) % 3]], -1)


def _cells(tri):
    """Celdas (de lado 1) cuyo centro está dentro del triángulo plano tri (3, 2)."""
    lo = np.floor(tri.min(0)).astype(np.int64)
    hi = np.ceil(tri.max(0)).astype(np.int64)
    gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
    x, y = gx + 0.5, gy + 0.5
    a, b, c = tri
    area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    if area <= 0:
        return set()
    wa = ((b[0] - x) * (c[1] - y) - (b[1] - y) * (c[0] - x)) / area
    wb = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area
    inside = (wa > 0) & (wb > 0) & (wa + wb < 1)
    return set((gx[inside] * 1_000_003 + gy[inside]).tolist())


def _charts(pos, tris):
    """Isla y eje de cada triángulo: semillas de la más alineada a la menos; crecen con normal · eje > TAU y sin
    pisar lo que ya tiene la isla (una isla que da la vuelta a un hueco, como la sisa, se corta ahí)."""
    fn = np.cross(pos[tris[:, 1]] - pos[tris[:, 0]], pos[tris[:, 2]] - pos[tris[:, 0]])
    dots = fn / np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-20) @ AXES.T
    nb = _neighbours(pos, tris)
    corners = pos[tris] / (CELL * np.sqrt(0.5 * np.linalg.norm(fn, axis=1).sum()))
    chart, axis = np.full(len(tris), -1), np.zeros(len(tris), np.int64)
    count = 0
    for seed in np.argsort(-dots.max(1), kind="stable"):
        if chart[seed] >= 0:
            continue
        a = dots[seed].argmax()
        chart[seed], axis[seed] = count, a
        used = _cells(_flat(corners[seed], a))
        todo = deque([seed])
        while todo:
            for t in nb[todo.popleft()]:
                if chart[t] < 0 and dots[t, a] > TAU:
                    cells = _cells(_flat(corners[t], a))
                    if cells & used:
                        continue
                    used |= cells
                    chart[t], axis[t] = count, a
                    todo.append(t)
        count += 1
    return chart, axis


def _pack(sizes, gutter):
    """Estantes en un cuadrado: esquina de cada caja (con su margen) y lado."""
    order = np.argsort(-sizes[:, 1], kind="stable")
    width = max(np.sqrt((sizes + gutter).prod(1).sum()), (sizes[:, 0] + gutter).max())
    while True:
        at = np.zeros_like(sizes)
        x = y = row = 0.0
        for i in order:
            w, h = sizes[i] + gutter
            if x + w > width and x > 0:
                x, y, row = 0.0, y + row, 0.0
            at[i] = (x, y)
            x, row = x + w, max(row, h)
        if y + row <= width:
            return at + gutter / 2, width
        width *= 1.03


def atlas(pos, tris):
    """-> (src, tris nuevos, uv float32). src[i] = vértice original del vértice nuevo i."""
    pos, tris = np.asarray(pos, float), np.asarray(tris, np.int64).reshape(-1, 3)
    chart, axis = _charts(pos, tris)
    uniq, inv = np.unique((chart[:, None] * len(pos) + tris).ravel(), return_inverse=True)
    src, vchart = uniq % len(pos), uniq // len(pos)
    vaxis = np.zeros(chart.max() + 1, np.int64)
    vaxis[chart] = axis
    vaxis = vaxis[vchart]
    flat = np.zeros((len(src), 2))
    for a in range(6):
        flat[vaxis == a] = _flat(pos[src[vaxis == a]], a)
    lo = np.full((chart.max() + 1, 2), np.inf)
    hi = -lo
    np.minimum.at(lo, vchart, flat)
    np.maximum.at(hi, vchart, flat)
    side = np.sqrt((hi - lo).prod(1).sum())
    for _ in range(3):       # el margen depende del lado
        at, side = _pack(hi - lo, GUTTER_PX / SIZE * side)
    uv = (flat - lo[vchart] + at[vchart]) / side
    _splits[_key(pos)] = src
    return src, inv.reshape(-1, 3), uv.astype(np.float32)
