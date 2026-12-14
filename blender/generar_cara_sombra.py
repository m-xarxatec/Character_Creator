"""Paso D23a: genera cara_sombra.png, el mapa de umbrales de la sombra de cara limpia (ficha D23, decisiones 1b, 2a, 3a).

Uso (desde la raiz del repositorio; solo necesita numpy, que viene con Blender):
    blender -b -P blender/generar_cara_sombra.py -- godot/datos/humana
Lee cuerpo.glb (cara neutra), articulaciones.json y ojos.json; escribe cara_sombra.png (1024 x 1024 RGBA, lineal, sobre
TEXCOORD_0) y pone su sha256 en manifiesto.json. Hay que volver a lanzarlo si cambian las UV o la forma base.
Canales (0-255): R = umbral con la luz desde la DERECHA del personaje; G = desde la IZQUIERDA; B = 0; A = 255.
Umbral = el angulo horizontal de la luz desde el que ese punto queda en sombra, / 90 grados (0 = de frente, 1 = de lado);
1 = nunca. Fuera de la cara (A de piel.png = 1 del todo), 1.
Sistema de la cabeza: los ejes del hueso Head en la pose de cuerpo.glb (articulaciones.json: Y de head a tail, X el del
modelo, Z = X x Y; coincide con la matriz de enlace del .glb), el mismo que da hair_head (body_view.head_of). Ahi:
+X = IZQUIERDA del personaje (LeftEye tiene x > 0), +Y arriba, +Z delante (mira a +Z). Luz (hacia la luz, como LIGHT):
desde la derecha Lh = (-sin t, 0, cos t); desde la izquierda Lh = (sin t, 0, cos t). El shader (D23b) saca
t / 90 = atan(abs(Lh.x), Lh.z) / (PI / 2) y el canal R si Lh.x < 0, G si Lh.x > 0.
Sombra en cada angulo (de 1 a 90 grados, de 1 en 1, luz solo en el plano horizontal de la cabeza, decision 3a):
- Elipsoide de la cara: la normal de StyleNormals.face (style_normals.gd) con amount = 1 y peso 1: caja de los vertices
  con peso de Head + Jaw > 0,5, fondo FACE_DEPTH por delante y transicion TEMPLE_BLEND (temple_blend). En sombra si
  N . L < 0: umbral exacto atan2(Nz, +-Nx) en el sistema de la cabeza.
- Nariz (decision 2a): rayos hacia la luz contra los triangulos de la nariz (NOSE_*, alrededor de la punta de
  generar_zonas_piel.landmarks), con un mapa de sombra ortografico de celdas de SHADOW_CELL. Cada angulo se simplifica
  en las UV: cierre de CLOSE pixeles y suavizado de BLUR pixeles. Sin saltos (ficha §1): un punto en sombra sigue en
  sombra con los angulos siguientes (union acumulada); el umbral es la parte de los angulos que queda con luz. Lo que no
  se ve de frente (interior de las fosas, bolsa de los ojos) no recibe la sombra de la nariz.
Ojo (D23b): LIGHT de Godot esta en el espacio de la vista; pasarlo al mundo (INV_VIEW_MATRIX) antes de hair_head.
Umbral = el menor de los dos, suavizado SMOOTH pixeles en la superficie (solo entre pixeles de cara) y pad en las islas.
El mapa es nuestro (CC0): sale de la geometria, sin pintar a mano. Imprime lo medido para revisarlo.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generar_zonas_piel as gz  # noqa: E402

FILE = "cara_sombra.png"
FACE_DEPTH = 0.6  # = StyleNormals.FACE_DEPTH (la prueba lo compara con style_normals.gd)
TEMPLE_BLEND = 0.35  # = StyleNormals.temple_blend
HEAD_BONES = ("Head", "Jaw")  # = StyleNormals.HEAD_BONES (generar_zonas_piel.head_weight)
STEPS = 90  # angulos de 1 a 90 grados
SHADOW_CELL = 0.00025  # m: celda del mapa de sombra de la nariz
SHADOW_BIAS = 0.001  # m: un punto no se tapa a si mismo
NOSE_HALF = 0.022  # m: medio ancho de la nariz (x) en las aletas
NOSE_BELOW = 0.013  # m: la nariz acaba esta distancia bajo la punta
NOSE_ABOVE = 0.005  # m: y empieza esta distancia bajo la altura de los ojos
RECEIVE_REACH = 0.06  # m: solo se calcula la sombra de la nariz a esta distancia de la punta
CLOSE = 2  # pixeles: cierre de la sombra de la nariz en cada angulo
BLUR = 2.0  # pixeles (sigma): suavizado de la sombra de la nariz en cada angulo
SMOOTH = 1.0  # pixeles (sigma): suavizado final del umbral
SIDES = {"R": -1.0, "G": 1.0}  # signo de Lh.x: R = luz desde la derecha (x < 0), G = desde la izquierda


# --- Sistema de la cabeza y elipsoide (StyleNormals) ---

def head_axes(joints_json):
    """Columnas X, Y, Z del hueso Head en el sistema del modelo (pose de cuerpo.glb)."""
    bone = joints_json["Head"]
    y = np.array(bone["tail"]) - np.array(bone["head"])
    y /= np.linalg.norm(y)
    x = np.array([1.0, 0.0, 0.0]) - y * y[0]
    x /= np.linalg.norm(x)
    return np.stack([x, y, np.cross(x, y)], 1)


def light(axes, degrees, side):
    """Direccion hacia la luz en el modelo: angulo horizontal de la cabeza; side = SIDES[canal]."""
    t = np.radians(degrees)
    return axes @ np.array([side * np.sin(t), 0.0, np.cos(t)])


def face_box(points, head):
    inside = points[head > 0.5]
    low, high = inside.min(0), inside.max(0)
    return (low + high) / 2.0, (high - low) / 2.0


def ellipsoid_normal(points, center, radii):
    """StyleNormals.face con amount = 1 y peso 1 (la normal del elipsoide, sin mezclar con la de la malla)."""
    offset = points - center
    r = np.tile(radii, (len(points), 1))
    t = np.clip((offset[:, 2] / radii[2] + TEMPLE_BLEND) / (2.0 * TEMPLE_BLEND), 0, 1)
    r[:, 2] *= 1.0 + (FACE_DEPTH - 1.0) * t * t * (3.0 - 2.0 * t)
    n = offset / (r * r)
    return n / np.linalg.norm(n, axis=1, keepdims=True)


def ellipsoid_threshold(normals, axes, side):
    """Primer angulo (/ 90) con N . L < 0; 1 = nunca; 0 = ya de frente."""
    local = normals @ axes
    return np.clip(np.arctan2(local[:, 2], side * -local[:, 0]) / (np.pi / 2.0), 0, 1)


# --- Sombra de la nariz ---

def nose_triangles(points, index, head, marks):
    """Triangulos de la nariz: alrededor de la punta, entre la base y la altura de los ojos, delante."""
    nose, eye_y = marks["nariz"], marks["ojos"][0][1]
    c = points[index].mean(1)
    return index[(head[index] > 0.5).all(1) & (np.abs(c[:, 0]) < NOSE_HALF) & (c[:, 1] > nose[1] - NOSE_BELOW)
        & (c[:, 1] < eye_y - NOSE_ABOVE) & (c[:, 2] > marks["mejillas"][0][2] - 0.01)]


def surface_samples(points, triangles):
    """Puntos repartidos por cada triangulo, a menos de media celda: el mapa de sombra se llena sin huecos."""
    corners = points[triangles]
    longest = np.linalg.norm(corners - np.roll(corners, 1, 1), axis=2).max(1)
    divisions = np.ceil(longest / (SHADOW_CELL / 2.0)).astype(int)
    parts = []
    for k in np.unique(divisions):
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1))
        keep = i + j <= k
        a, b = i[keep] / k, j[keep] / k
        weights = np.stack([1.0 - a - b, a, b], 1)
        parts.append(np.einsum("sk,tkd->tsd", weights, corners[divisions == k]).reshape(-1, 3))
    return np.concatenate(parts)


def shadowed(samples, receivers, direction, up):
    """Mapa de sombra ortografico: en sombra si una muestra de la nariz esta mas cerca de la luz en su celda."""
    side = np.cross(up, direction)
    project = np.stack([side, up], 1)
    cells = np.floor(samples @ project / SHADOW_CELL).astype(np.int64)
    low = cells.min(0)
    shape = cells.max(0) - low + 1
    depth = np.full(shape[0] * shape[1], -np.inf)
    np.maximum.at(depth, (cells[:, 0] - low[0]) * shape[1] + cells[:, 1] - low[1], samples @ direction)
    at = np.floor(receivers @ project / SHADOW_CELL).astype(np.int64) - low
    inside = (at >= 0).all(1) & (at < shape).all(1)
    result = np.zeros(len(receivers), bool)
    result[inside] = depth[at[inside, 0] * shape[1] + at[inside, 1]] > receivers[inside] @ direction + SHADOW_BIAS
    return result


def shift(image, dy, dx, fill):
    out = np.full_like(image, fill)
    h, w = image.shape[-2:]
    out[..., max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = \
        image[..., max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def morph(mask, radius, grow):
    """Dilatacion (grow) o erosion en cruz, radius veces; fuera de la imagen no cuenta."""
    for _ in range(radius):
        parts = [shift(mask, dy, dx, not grow) for dy, dx in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))]
        mask = np.logical_or.reduce(parts) if grow else np.logical_and.reduce(parts)
    return mask


def blur(image, valid, sigma):
    """Gaussiana separable solo entre pixeles validos (los demas no cuentan); vale para pilas (..., h, w)."""
    reach = int(np.ceil(3 * sigma))
    kernel = np.exp(-0.5 * (np.arange(-reach, reach + 1) / sigma) ** 2)
    total, weight = image * valid, valid.astype(np.float64)
    for axis in (-1, -2):
        t2, w2 = np.zeros_like(total), np.zeros_like(weight)
        for d, k in zip(range(-reach, reach + 1), kernel):
            dy, dx = (0, d) if axis == -1 else (d, 0)
            t2 += k * shift(total, dy, dx, 0.0)
            w2 += k * shift(weight, dy, dx, 0.0)
        total, weight = t2, w2
    return np.where(valid, total / np.maximum(weight, 1e-12), image)


def simplify(steps, valid):
    """Cada angulo: cierre (tapa huecos y mellas) y suavizado (borde limpio, sin picos), solo en la cara."""
    result = np.zeros_like(steps)
    for k, step in enumerate(steps):
        closed = morph(morph(step, CLOSE, True), CLOSE, False) & valid
        result[k] = (blur(closed.astype(np.float32), valid, BLUR) > 0.5) & valid
    return result


def no_jumps(steps):
    """Sin saltos (ficha §1): en sombra desde el primer angulo en sombra (union acumulada de los angulos)."""
    return np.logical_or.accumulate(steps, axis=0)


# --- Mapa ---

def texels(mesh, face, pocket):
    """Posicion, peso de cara y bolsa de los ojos de cada pixel de los triangulos con cara (UV de cuerpo.glb)."""
    index = mesh["INDEX"][(face[mesh["INDEX"]] > 0).any(1)]
    image, filled = gz.rasterize(mesh["TEXCOORD_0"], index, np.column_stack([mesh["POSITION"], face, pocket]))
    return image[..., :3], image[..., 3] * filled, image[..., 4] > 0


def prepare(folder):
    mesh, joints = gz.read_glb(os.path.join(folder, "cuerpo.glb"))
    with open(os.path.join(folder, "articulaciones.json"), encoding="utf-8") as file:
        axes = head_axes(json.load(file)["bones"])
    points, normals = mesh["POSITION"], mesh["NORMAL"]
    head = gz.head_weight(mesh, joints)
    marks = gz.face_marks(folder, mesh, joints)
    face = gz.face(points, normals, head, marks)
    with open(os.path.join(folder, "ojos.json"), encoding="utf-8") as file:
        eyes = json.load(file)
    pocket = np.zeros(len(points))
    pocket[np.concatenate([eyes[s]["bolsa"] for s in ("l", "r")])] = 1.0
    position, weight, in_pocket = texels(mesh, face, pocket)
    center, radii = face_box(points, head)
    index = mesh["INDEX"]
    near = (head[index] > 0.5).all(1) & (np.linalg.norm(points[index].mean(1) - marks["nariz"], axis=1) < RECEIVE_REACH + 0.02)
    return {"mesh": mesh, "axes": axes, "head": head, "marks": marks, "face": face, "center": center, "radii": radii,
        "position": position, "weight": weight, "in_face": weight > 0, "in_pocket": in_pocket, "front": index[near],
        "occluders": nose_triangles(points, index, head, marks)}


def nose_region(data):
    """Pixeles donde se calcula la sombra de la nariz y su recuadro en la imagen."""
    near = data["in_face"] & (np.linalg.norm(data["position"] - data["marks"]["nariz"], axis=2) < RECEIVE_REACH)
    rows, cols = np.nonzero(near)
    box = (slice(rows.min(), rows.max() + 1), slice(cols.min(), cols.max() + 1))
    return near[box], box


def raw_steps(data, side):
    """Sombra real de la nariz en cada angulo (STEPS x recuadro), sin simplificar. Lo que no se ve de frente (el interior
    de las fosas, tapado por la cara, y la bolsa de los ojos, tapada por el ojo) no recibe: de frente, toda la cara con
    luz (ficha §1)."""
    valid, box = nose_region(data)
    receivers = data["position"][box][valid]
    up = data["axes"][:, 1]
    front = surface_samples(data["mesh"]["POSITION"], data["front"])
    hidden = shadowed(front, receivers, light(data["axes"], 0, side), up) | data["in_pocket"][box][valid]
    samples = surface_samples(data["mesh"]["POSITION"], data["occluders"])
    steps = np.zeros((STEPS,) + valid.shape, bool)
    for k in range(STEPS):
        steps[k][valid] = shadowed(samples, receivers, light(data["axes"], k + 1, side), up) & ~hidden
    return steps, valid, box


def shadow_steps(data, side):
    """Sombra de la nariz que usa el mapa en cada angulo: simplificada y sin saltos."""
    steps, valid, box = raw_steps(data, side)
    return no_jumps(simplify(steps, valid)), valid, box


def thresholds(data, side):
    """Umbral de un canal en cada pixel de cara (fuera, 1)."""
    normal = ellipsoid_normal(data["position"].reshape(-1, 3), data["center"], data["radii"])
    value = ellipsoid_threshold(normal, data["axes"], side).reshape(gz.SIZE, gz.SIZE)
    steps, valid, box = shadow_steps(data, side)
    nose = 1.0 - steps.mean(0) + 0.5 / STEPS * steps[-1]  # sin saltos: entre el ultimo angulo con luz y el primero en sombra
    value[box] = np.where(valid, np.minimum(value[box], nose), value[box])
    value = blur(value, data["in_face"], SMOOTH)
    value = gz.pad(value[..., None], data["in_face"])[..., 0]
    grown = gz.pad(data["in_face"][..., None].astype(np.float64), data["in_face"])[..., 0] > 0
    return np.where(grown, value, 1.0)


def build(folder):
    data = prepare(folder)
    rgba = np.zeros((gz.SIZE, gz.SIZE, 4), np.uint8)
    for channel, side in enumerate(SIDES.values()):
        rgba[..., channel] = np.round(np.clip(thresholds(data, side), 0, 1) * 255).astype(np.uint8)
    rgba[..., 3] = 255
    return rgba, data


def main(folder):
    rgba, data = build(folder)
    print("CAJA de la cara: centro", np.round(data["center"], 4).tolist(), "radios", np.round(data["radii"], 4).tolist())
    print("EJES de la cabeza (columnas X, Y, Z):", np.round(data["axes"], 4).tolist())
    print("NARIZ: %d triangulos que hacen sombra" % len(data["occluders"]))
    gz.write_png(os.path.join(folder, FILE), rgba)
    gz.update_manifest(folder, FILE)
    print("GUARDADO", os.path.join(folder, FILE))


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(arguments[0] if arguments else os.path.join("godot", "datos", "humana"))
