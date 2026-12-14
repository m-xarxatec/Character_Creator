"""Pasos M69a y M69e: genera relieve.png (surcos de los musculos y surcos naturales) y las zonas de regiones.png (G y B).

Uso (desde la raiz del repositorio; necesita Blender para leer el mapa de normales de Superhero):
    blender -b -P blender/generar_relieve.py -- godot/datos/humana
Lee cuerpo.glb, articulaciones.json y el personaje Superhero de Quaternius (CC0, recursos_externos/, ignorado por git: solo
viaja nuestro mapa). Escribe relieve.png y regiones.png (1024 x 1024 RGBA) y pone su sha256 en manifiesto.json.
generar_zonas_piel.py tambien reescribe regiones.png con las mismas zonas (zones de aqui, sin Superhero).
relieve.png (lineal, con filtro): R = surco muscular (0 liso ... 1 hondo); G = surco natural; B = oscuridad natural (M69e:
  solo la raja de las nalgas, fija, sin luz); A = 255.
  R: concavidad del mapa de normales de Superhero (-divergencia de la normal x, y en sus UV, sin integrar), llevada a
  nuestro cuerpo punto a punto (mapa por huesos, mezclado con los pesos de la piel, y punto mas cercano de su malla);
  solo en musculo (sin cabeza, cuello, manos ni pies). Elegida en la rebanada de M69a (ficha M69, Estado).
  G: bandas gaussianas sobre lineas desde puntos de referencia; el bajo pecho y el pliegue de las nalgas, en la linea mas
  hundida de las formas breast_volume y buttocks_volume al maximo.
  B: banda gaussiana de DARK_SIGMA (12 mm) sobre la linea de la raja, 1 a media raja y 0 en el coccix y en el pliegue de
  abajo; su zona de regiones.png (B) es la de las nalgas (fold_zones la cuenta como ese surco).
regiones.png: G = zona de musculo x REGION_STEP (MUSCLES, 0 = ninguna), B = tipo de surco x REGION_STEP (FOLDS, 0 =
ninguno); sin mezclar, por triangulo. R no cambia (generar_zonas_piel.regions).
Imprime la alineacion (ombligos, distancia al punto mas cercano, costuras) para revisarla.
"""
import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generar_zonas_piel as gz  # noqa: E402

RELIEF_FILE = "relieve.png"
MUSCLES = ["pecho", "abdomen", "espalda", "hombros", "brazos", "gluteos", "muslos", "gemelos"]  # def_chest ... def_calves
FOLDS = ["pecho", "nalgas", "axilas", "ingles", "ombligo", "clavicula"]  # fold_breast ... fold_collar
SOURCE = os.path.join("recursos_externos", "QU01_quaternius_ubc", "extraido", "Universal Base Characters[Standard]",
    "Base Characters", "Godot - UE")
SOURCE_MESH = "Superhero_Male_FullBody.gltf"
SOURCE_NORMAL = "T_Superhero_Male_Normal.png"
SOURCE_BLUR = 3.0  # pixeles del mapa de 2048 (2,5 mm): quita el grano del horneado
GROOVE_FULL = 90.0  # 1/m: concavidad que vale R = 1 (p99 del abdomen, medido en la rebanada)
SEAM_UV = 0.03  # un triangulo nuestro cuyas UV de Superhero se separan mas que esto cruza una costura suya
DARK_SIGMA = 0.012  # m: ancho de la oscuridad natural de la raja (B), el doble que su surco en G (M69e)
CANDIDATES = 12  # triangulos de Superhero (los de centro mas cercano) entre los que se busca el punto mas cercano
BONES = {"Hips": "pelvis", "Spine": "pelvis", "Chest": "pelvis", "UpperChest": "pelvis", "Root": "pelvis",
    "Neck": "neck_01", "Head": "Head", "Jaw": "Head", "LeftEye": "Head", "RightEye": "Head"}
for _side, _s in (("Left", "l"), ("Right", "r")):
    BONES.update({_side + "Shoulder": "clavicle_" + _s, _side + "UpperArm": "upperarm_" + _s,
        _side + "LowerArm": "lowerarm_" + _s, _side + "Hand": "hand_" + _s, _side + "UpperLeg": "thigh_" + _s,
        _side + "LowerLeg": "calf_" + _s, _side + "Foot": "foot_" + _s, _side + "Toes": "ball_" + _s})
SOURCE_TAIL = {"neck_01": "Head", "clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l",
    "hand_l": "middle_01_l", "thigh_l": "calf_l", "calf_l": "foot_l", "foot_l": "ball_l", "ball_l": "ball_leaf_l"}
SOURCE_TAIL.update({k[:-1] + "r": v[:-1] + "r" for k, v in list(SOURCE_TAIL.items()) if k.endswith("_l")})
TRUNK = ("Hips", "Spine", "Chest", "UpperChest", "Root")
LONG = ("LeftUpperArm", "LeftLowerArm", "LeftUpperLeg", "LeftLowerLeg", "RightUpperArm", "RightLowerArm", "RightUpperLeg",
    "RightLowerLeg")  # huesos que escalan con su largo; los demas, con el tronco


# --- Lectura ---

def read_targets(path, names):
    """Desplazamientos (n x 3) de las formas de cuerpo.glb pedidas (accesores dispersos)."""
    data = open(path, "rb").read()
    length = struct.unpack("<I", data[12:16])[0]
    info = json.loads(data[20:20 + length])
    blob = data[20 + length + 8:]
    primitive = info["meshes"][0]["primitives"][0]
    all_names = info["meshes"][0]["extras"]["targetNames"]
    count = info["accessors"][primitive["attributes"]["POSITION"]]["count"]
    kinds = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}
    out = {}
    for name in names:
        acc = info["accessors"][primitive["targets"][all_names.index(name)]["POSITION"]]
        delta = np.zeros((count, 3))
        sparse = acc["sparse"]
        view = info["bufferViews"][sparse["indices"]["bufferView"]]
        ids = np.frombuffer(blob, kinds[sparse["indices"]["componentType"]], sparse["count"],
            view.get("byteOffset", 0) + sparse["indices"].get("byteOffset", 0)).astype(np.int64)
        view = info["bufferViews"][sparse["values"]["bufferView"]]
        delta[ids] = np.frombuffer(blob, np.float32, sparse["count"] * 3,
            view.get("byteOffset", 0) + sparse["values"].get("byteOffset", 0)).reshape(-1, 3)
        out[name] = delta
    return out


def read_source(folder):
    """Malla del cuerpo de Superhero (la primitiva con mas vertices) y la posicion de la cabeza de cada hueso."""
    path = os.path.join(folder, SOURCE_MESH)
    info = json.load(open(path, encoding="utf-8"))
    blob = open(os.path.join(folder, info["buffers"][0]["uri"]), "rb").read()
    kinds = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
    sizes = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

    def accessor(index):
        acc = info["accessors"][index]
        view = info["bufferViews"][acc["bufferView"]]
        kind, size = kinds[acc["componentType"]], sizes[acc["type"]]
        item = np.dtype(kind).itemsize * size
        stride = view.get("byteStride", item)
        raw = np.frombuffer(blob, np.uint8, stride * (acc["count"] - 1) + item, view.get("byteOffset", 0) + acc.get("byteOffset", 0))
        rows = np.lib.stride_tricks.as_strided(raw, (acc["count"], item), (stride, 1)).copy()
        return rows.view(kind).reshape(acc["count"], size).astype(np.float64)

    def vertices(mesh):
        return info["accessors"][mesh["primitives"][0]["attributes"]["POSITION"]]["count"]

    primitive = max(info["meshes"], key=vertices)["primitives"][0]
    mesh = {name: accessor(index) for name, index in primitive["attributes"].items()}
    mesh["INDEX"] = accessor(primitive["indices"]).astype(np.int64).reshape(-1, 3)
    skin = info["skins"][0]
    names = [info["nodes"][j]["name"] for j in skin["joints"]]
    inverse = accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    heads = {name: np.linalg.inv(m)[:3, 3] for name, m in zip(names, inverse)}
    return mesh, names, heads


def read_normal(folder):
    """Mapa de normales (OpenGL) en [-1, 1], fila 0 arriba como las UV de glTF. Con bpy: el PNG usa el filtro Paeth."""
    import bpy
    image = bpy.data.images.load(os.path.join(folder, SOURCE_NORMAL))
    image.colorspace_settings.name = "Non-Color"
    width, height = image.size
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1, :, :3].astype(np.float64) * 2.0 - 1.0


# --- Malla soldada y concavidad (por vertice) ---

class Welded:
    """Vertices unidos por posicion (las costuras de UV los duplican) y sus aristas."""

    def __init__(self, points, index):
        _, self.of = np.unique(np.round(points * 1e5), axis=0, return_inverse=True)
        self.of = self.of.ravel()
        self.count = self.of.max() + 1
        edges = np.concatenate([index[:, [0, 1]], index[:, [1, 2]], index[:, [2, 0]]])
        edges = np.unique(np.sort(self.of[edges], 1), axis=0)
        self.edges = edges[edges[:, 0] != edges[:, 1]]
        self.degree = np.bincount(self.edges.ravel(), minlength=self.count).astype(np.float64)

    def mean(self, values):
        total = np.zeros((self.count,) + values.shape[1:])
        np.add.at(total, self.of, values)
        number = np.bincount(self.of, minlength=self.count).astype(np.float64)
        return total / number.reshape((-1,) + (1,) * (values.ndim - 1))

    def laplacian(self, values):
        """Media de los vecinos menos el propio valor."""
        total = np.zeros_like(values)
        np.add.at(total, self.edges[:, 0], values[self.edges[:, 1]])
        np.add.at(total, self.edges[:, 1], values[self.edges[:, 0]])
        return total / self.degree.reshape((-1,) + (1,) * (values.ndim - 1)) - values

    def concavity(self, points, normals, smooth=2):
        """1/m, > 0 = hundido respecto a los vecinos (curvatura media discreta), suavizado; por vertice soldado."""
        p = self.mean(points)
        n = self.mean(normals)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        length = np.zeros(self.count)
        squared = ((p[self.edges[:, 0]] - p[self.edges[:, 1]]) ** 2).sum(1)
        np.add.at(length, self.edges[:, 0], squared)
        np.add.at(length, self.edges[:, 1], squared)
        value = (self.laplacian(p) * n).sum(1) / (length / self.degree)
        for _ in range(smooth):
            value = value + 0.5 * self.laplacian(value)
        return value, p, n


# --- Fuente: concavidad de Superhero en sus UV ---

def blur(image, mask, sigma):
    """Desenfoque gaussiano que solo mezcla pixeles de la mascara."""
    reach = int(3 * sigma)
    kernel = np.exp(-0.5 * (np.arange(-reach, reach + 1) / sigma) ** 2)

    def along(values, axis):
        out = np.zeros_like(values)
        for shift, weight in zip(range(-reach, reach + 1), kernel):
            out += weight * np.roll(values, shift, axis)
        return out

    total = along(along(image * mask, 0), 1)
    weight = along(along(mask.astype(np.float64), 0), 1)
    return np.where(mask, total / np.maximum(weight, 1e-9), 0.0)


def source_concavity(mesh, normal):
    """Concavidad (1/m) del mapa de normales: -(d nx / du + d ny / dv), con v hacia arriba (OpenGL)."""
    size = normal.shape[0]
    saved, gz.SIZE = gz.SIZE, size
    position, filled = gz.rasterize(mesh["TEXCOORD_0"], mesh["INDEX"], mesh["POSITION"])
    gz.SIZE = saved
    step = np.linalg.norm(np.roll(position, -1, 1) - position, axis=2)
    both = filled & np.roll(filled, -1, 1) & (step < 0.01)
    metres = np.median(step[both])  # metros por pixel
    inner = filled.copy()
    for axis in (0, 1):
        inner &= np.roll(filled, 1, axis) & np.roll(filled, -1, axis)
    du = (np.roll(normal[..., 0], -1, 1) - np.roll(normal[..., 0], 1, 1)) / 2.0
    dv = -(np.roll(normal[..., 1], -1, 0) - np.roll(normal[..., 1], 1, 0)) / 2.0  # la fila crece hacia abajo
    value = np.where(inner, -(du + dv), 0.0) / metres
    print("SUPERHERO metros por pixel %.5f; correlacion de los terminos u, v %.3f (> 0: convencion bien leida)" % (
        metres, np.corrcoef(du[inner], dv[inner])[0, 1]))
    return blur(value, inner, SOURCE_BLUR), position, inner


def sample(image, uv):
    """Lectura bilineal de la imagen (fila 0 arriba) en las UV dadas (n x 2)."""
    size = image.shape[0]
    p = np.clip(uv * size - 0.5, 0, size - 1.001)
    low = np.floor(p).astype(int)
    f = p - low
    a = image[low[:, 1], low[:, 0]] * (1 - f[:, 0]) + image[low[:, 1], low[:, 0] + 1] * f[:, 0]
    b = image[low[:, 1] + 1, low[:, 0]] * (1 - f[:, 0]) + image[low[:, 1] + 1, low[:, 0] + 1] * f[:, 0]
    return a * (1 - f[:, 1]) + b * f[:, 1]


# --- Transferencia: cada vertice nuestro a un punto de Superhero ---

def frame(head, tail):
    """Base del hueso: y a lo largo, z hacia delante (+Z del mundo, o -Y si el hueso va hacia delante)."""
    y = (tail - head) / np.linalg.norm(tail - head)
    ref = np.array([0.0, 0.0, 1.0]) if abs(y[2]) < 0.9 else np.array([0.0, -1.0, 0.0])
    z = ref - (ref @ y) * y
    z /= np.linalg.norm(z)
    return np.stack([np.cross(y, z), y, z], 1)  # columnas x, y, z


def front_mid(points, normals, height):
    """Centro (z) del tronco a esa altura: mitad entre el punto mas adelantado y el mas atrasado de la linea media."""
    near = (np.abs(points[:, 0]) < 0.01) & (np.abs(points[:, 1] - height) < 0.02)
    return (points[near, 2].max() + points[near, 2].min()) / 2.0


def navel(points, normals, concave, low, high):
    """El punto mas hundido de la linea media de delante entre esas alturas."""
    mask = (np.abs(points[:, 0]) < 0.012) & (normals[:, 2] > 0.5) & (points[:, 1] > low) & (points[:, 1] < high)
    return points[mask][np.argmax(concave[mask])]


def bone_maps(joints, joints_json, source_heads, ours_navel, source_navel, ours_mid, source_mid):
    """Para cada hueso nuestro, una funcion que lleva puntos (n x 3) a Superhero, y su giro para las normales."""
    maps = {}
    hip_o, neck_o = joints_json["Hips"]["head"][1], joints_json["Neck"]["head"][1]
    hip_s, neck_s = source_heads["pelvis"][1], source_heads["neck_01"][1]
    keys_o, keys_s = [hip_o, ours_navel[1], neck_o], [hip_s, source_navel[1], neck_s]
    scale = (neck_s - hip_s) / (neck_o - hip_o)

    def trunk(p):
        y = np.interp(p[:, 1], keys_o, keys_s)
        y += np.where(p[:, 1] < hip_o, (p[:, 1] - hip_o) * scale, 0) + np.where(p[:, 1] > neck_o, (p[:, 1] - neck_o) * scale, 0)
        return np.stack([p[:, 0] * scale, y, source_mid + (p[:, 2] - ours_mid) * scale], 1)

    for name in joints:
        target = BONES.get(name)
        if target is None:  # dedos: con la mano
            target = BONES[("Left" if name.startswith("Left") else "Right") + "Hand"]
            name_o = ("Left" if name.startswith("Left") else "Right") + "Hand"
        else:
            name_o = name
        if name_o in TRUNK:
            maps[name] = (trunk, np.eye(3))
            continue
        head_o, tail_o = np.array(joints_json[name_o]["head"]), np.array(joints_json[name_o]["tail"])
        head_s = source_heads[target]
        tail_s = source_heads[SOURCE_TAIL[target]] if target in SOURCE_TAIL else head_s + (tail_o - head_o) * scale
        r_o, r_s = frame(head_o, tail_o), frame(head_s, tail_s)
        s = np.linalg.norm(tail_s - head_s) / np.linalg.norm(tail_o - head_o) if name_o in LONG else scale
        turn = r_s @ r_o.T
        maps[name] = ((lambda p, h=head_o, t=turn, hs=head_s, k=s: hs + k * (p - h) @ t.T), turn)
    return maps


def carry(points, normals, mesh, joints, maps):
    """Lleva cada vertice a Superhero mezclando los mapas de sus huesos con los pesos de la piel (como el skinning)."""
    moved = np.zeros_like(points)
    turned = np.zeros_like(normals)
    for slot in range(4):
        bone = mesh["JOINTS_0"][:, slot].astype(int)
        weight = mesh["WEIGHTS_0"][:, slot]
        for b in np.unique(bone[weight > 0]):
            rows = (bone == b) & (weight > 0)
            move, turn = maps[joints[b]]
            moved[rows] += weight[rows, None] * move(points[rows])
            turned[rows] += weight[rows, None] * normals[rows] @ turn.T
    return moved, turned / np.linalg.norm(turned, axis=1, keepdims=True)


def closest_uv(queries, query_normals, source):
    """UV de Superhero del punto mas cercano de su malla (entre los CANDIDATES triangulos de centro mas cercano que miran
    hacia el mismo lado); proyeccion al plano con las baricentricas recortadas."""
    corners = source["POSITION"][source["INDEX"]]
    centers = corners.mean(1)
    face_normal = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    face_normal /= np.maximum(np.linalg.norm(face_normal, axis=1, keepdims=True), 1e-12)
    uv_corners = source["TEXCOORD_0"][source["INDEX"]]
    result = np.zeros((len(queries), 2))
    distance = np.zeros(len(queries))
    for part in np.array_split(np.arange(len(queries)), max(1, len(queries) // 256)):
        q = queries[part]
        d2 = ((q[:, None, :] - centers[None]) ** 2).sum(2)
        d2 += 1e3 * (query_normals[part] @ face_normal.T < 0.2)  # los que miran a otro lado, casi nunca
        pick = np.argpartition(d2, CANDIDATES, 1)[:, :CANDIDATES]
        a, b, c = corners[pick, 0], corners[pick, 1], corners[pick, 2]
        v0, v1, v2 = b - a, c - a, q[:, None, :] - a
        d00, d01, d11 = (v0 * v0).sum(2), (v0 * v1).sum(2), (v1 * v1).sum(2)
        d20, d21 = (v2 * v0).sum(2), (v2 * v1).sum(2)
        det = np.maximum(d00 * d11 - d01 * d01, 1e-18)
        w1 = np.clip((d11 * d20 - d01 * d21) / det, 0, 1)
        w2 = np.clip((d00 * d21 - d01 * d20) / det, 0, 1)
        total = np.maximum(w1 + w2, 1.0)
        w1, w2 = w1 / total, w2 / total
        w0 = 1.0 - w1 - w2
        near = w0[..., None] * a + w1[..., None] * b + w2[..., None] * c
        gap = np.linalg.norm(near - q[:, None, :], axis=2) + 1e3 * (d2[np.arange(len(part))[:, None], pick] >= 1e3)
        best = np.argmin(gap, 1)
        rows = np.arange(len(part))
        tri = pick[rows, best]
        uv = uv_corners[tri]
        result[part] = w0[rows, best, None] * uv[:, 0] + w1[rows, best, None] * uv[:, 1] + w2[rows, best, None] * uv[:, 2]
        distance[part] = gap[rows, best]
    return result, distance


def muscle_relief(mesh, joints, joints_json, welded, concave):
    """R por pixel: concavidad de Superhero leida en el punto que corresponde a cada pixel de nuestras UV."""
    folder = SOURCE
    source, _, source_heads = read_source(folder)
    groove, position, inner = source_concavity(source, read_normal(folder))
    source_welded = Welded(source["POSITION"], source["INDEX"])
    _, sp, sn = source_welded.concavity(source["POSITION"], source["NORMAL"], 0)
    points, normals = mesh["POSITION"], mesh["NORMAL"]
    _, wp, wn = welded.concavity(points, normals, 0)
    ours_navel = navel(wp, wn, concave, joints_json["Hips"]["head"][1] + 0.05, joints_json["Chest"]["head"][1] + 0.05)
    texel = inner & (position[..., 2] > 0.05)  # su ombligo, en el mapa (es mas pequeno que sus triangulos)
    source_navel = navel(position[texel], np.tile([0.0, 0.0, 1.0], (texel.sum(), 1)), groove[texel],
        source_heads["pelvis"][1] + 0.08, source_heads["spine_02"][1] + 0.03)
    print("OMBLIGO nuestro", np.round(ours_navel, 3).tolist(), "Superhero", np.round(source_navel, 3).tolist())
    maps = bone_maps(joints, joints_json, source_heads, ours_navel, source_navel,
        front_mid(wp, wn, ours_navel[1]), front_mid(sp, sn, source_navel[1]))
    moved, turned = carry(points, normals, mesh, joints, maps)
    uv, gap = closest_uv(moved, turned, source)
    print("TRANSFERENCIA distancia al punto mas cercano: p50 %.1f mm, p90 %.1f mm, p99 %.1f mm" % tuple(
        1000 * np.percentile(gap, [50, 90, 99])))
    index = mesh["INDEX"]
    spread = np.max([np.abs(uv[index[:, i]] - uv[index[:, j]]).max(1) for i, j in ((0, 1), (1, 2), (2, 0))], 0)
    seam = spread > SEAM_UV
    print("TRANSFERENCIA triangulos que cruzan una costura de Superhero: %d de %d" % (seam.sum(), len(index)))
    image, filled = gz.rasterize(mesh["TEXCOORD_0"], index[~seam], uv)
    value = np.where(filled, sample(groove, image.reshape(-1, 2)).reshape(filled.shape), 0.0)
    per_vertex = sample(groove, uv)[:, None]
    fallback, filled_seam = gz.rasterize(mesh["TEXCOORD_0"], index[seam], per_vertex)
    value = np.where(filled, value, fallback[..., 0])
    return value, filled | filled_seam


# --- Surcos naturales (por vertice, 0-1) ---

def line_distance(points, line):
    """Distancia 3D de cada punto a la polilinea."""
    best = np.full(len(points), np.inf)
    for a, b in zip(line[:-1], line[1:]):
        ab = b - a
        t = np.clip(((points - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
        best = np.minimum(best, np.linalg.norm(points - (a + t[:, None] * ab), axis=1))
    return best


def band(points, line, sigma):
    return np.exp(-0.5 * (line_distance(points, np.array(line)) / sigma) ** 2)


def surface(points, mask, x, y, back=False):
    """El punto de la malla (mask) cerca de (x, y) mas adelantado (o mas atrasado si back), de frente."""
    reach = 0.004
    while True:
        near = mask & (np.abs(points[:, 0] - x) < reach) & (np.abs(points[:, 1] - y) < reach)
        if near.any():
            z = points[near, 2]
            return points[near][np.argmin(z) if back else np.argmax(z)]
        reach *= 2


def deepest_line(points, concave, mask, xs, low, high):
    """Para cada x, el punto mas hundido (mask) entre las alturas low y high: la linea de un pliegue."""
    line = []
    for x in xs:
        near = mask & (np.abs(np.abs(points[:, 0]) - x) < 0.006) & (points[:, 1] > low) & (points[:, 1] < high)
        if near.sum() > 2:
            line.append(points[near][np.argmax(concave[near])])
    line = np.array(line)
    smooth = line.copy()
    smooth[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4.0  # sin dientes
    return smooth


def mirror(line):
    return line * np.array([-1.0, 1.0, 1.0])


def cleft_dark(points, line, back):
    """M69e: oscuridad natural de la raja (0-1): banda gaussiana de DARK_SIGMA, maxima a media raja y que se desvanece
    hacia los dos extremos (coccix y pliegue de abajo) con sin(pi t), t = recorrido 0-1 del punto mas cercano."""
    line = np.array(line)
    lengths = np.linalg.norm(line[1:] - line[:-1], axis=1)
    start = np.concatenate([[0.0], np.cumsum(lengths)])
    best, along = np.full(len(points), np.inf), np.zeros(len(points))
    for k, (a, b) in enumerate(zip(line[:-1], line[1:])):
        ab = b - a
        t = np.clip(((points - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
        distance = np.linalg.norm(points - (a + t[:, None] * ab), axis=1)
        closer = distance < best
        best[closer], along[closer] = distance[closer], (start[k] + t * lengths[k])[closer]
    fade = np.sin(np.pi * along / start[-1])
    return np.exp(-0.5 * (best / DARK_SIGMA) ** 2) * fade * back


def folds(mesh, joints_json, welded, targets):
    """Los 6 surcos (n x 6), cada uno con su banda; los de pecho y nalgas medidos en su forma al maximo."""
    points, normals = mesh["POSITION"], mesh["NORMAL"]
    out = np.zeros((len(points), len(FOLDS)))
    j = {name: np.array(bone["head"]) for name, bone in joints_json.items()}
    front, back = normals[:, 2] > 0.2, normals[:, 2] < -0.2
    lines = {}
    for name, shape, side, low, high, xs in (
            ("pecho", "breast_volume_incr", front, j["Chest"][1], j["UpperChest"][1] + 0.12, np.arange(0.03, 0.16, 0.01)),
            ("nalgas", "buttocks_volume_incr", back, j["LeftUpperLeg"][1] - 0.18, j["LeftUpperLeg"][1] - 0.02, np.arange(0.03, 0.15, 0.01))):
        shaped = points + targets[shape]
        concave, _, _ = welded.concavity(shaped, normals)
        concave = concave[welded.of]
        line = deepest_line(shaped, concave, side & (points[:, 0] > 0), xs, low, high)
        lines[name] = line
        print("SURCO", name, "medido en", shape, "y de %.3f a %.3f, %d puntos" % (line[:, 1].min(), line[:, 1].max(), len(line)))
        reach = band(shaped, line, 0.010) * (points[:, 0] > 0)
        out[:, FOLDS.index(name)] = np.maximum(reach, band(shaped, mirror(line), 0.010) * (points[:, 0] < 0)) * side
    # entre los pechos y hendidura de las nalgas: lineas en x = 0
    top = lines["pecho"][np.argmin(lines["pecho"][:, 0])]
    middle = band(points, [surface(points, front, 0, top[1] - 0.01), surface(points, front, 0, top[1] + 0.09)], 0.008)
    out[:, 0] = np.maximum(out[:, 0], 0.7 * middle * front)
    cleft = [surface(points, back, 0, y, True) for y in np.linspace(j["Spine"][1] - 0.02, lines["nalgas"][:, 1].min() + 0.01, 6)]
    out[:, 1] = np.maximum(out[:, 1], band(points, cleft, 0.006) * back)
    dark = cleft_dark(points, cleft, back)
    for side, sign in (("Left", 1.0), ("Right", -1.0)):
        arm = j[side + "UpperArm"]
        pit = arm + np.array([-sign * 0.03, -0.075, -0.015])
        pit = points[np.argmin(np.linalg.norm(points - pit, axis=1))]  # en la piel
        out[:, 2] = np.maximum(out[:, 2], gz.gauss(points, pit, 0.022, (1.0, 1.0, 1.6)))
        leg = j[side + "UpperLeg"]
        groin = [surface(points, front, sign * (leg[0] + 0.035), leg[1] + 0.08), surface(points, front, sign * (leg[0] - 0.01), leg[1] - 0.01),
            surface(points, front, sign * (leg[0] - 0.055), leg[1] - 0.085)]
        out[:, 3] = np.maximum(out[:, 3], band(points, groin, 0.008) * front)
        neck = surface(points, front, 0, j["Neck"][1] - 0.025)
        shoulder = surface(points, front, sign * (arm[0] - 0.015), arm[1] + 0.015)
        mid = surface(points, front, sign * (arm[0] / 2.0), (neck[1] + shoulder[1]) / 2.0 - 0.012)
        out[:, 5] = np.maximum(out[:, 5], band(points, [neck, mid, shoulder], 0.008) * front)
    _, wp, wn = welded.concavity(points, normals, 0)
    concave, _, _ = welded.concavity(points, normals)
    hole = navel(wp, wn, concave, j["Hips"][1] + 0.05, j["Chest"][1] + 0.05)
    print("SURCO ombligo en", np.round(hole, 3).tolist())
    belly = band(points, [surface(points, front, 0, hole[1] - 0.10), hole, surface(points, front, 0, hole[1] + 0.12)], 0.005)
    out[:, 4] = np.maximum(gz.gauss(points, hole, 0.010), 0.5 * belly * front)
    notch = surface(points, front, 0, j["Neck"][1] - 0.03)
    spine = [surface(points, back, 0, y, True) for y in np.linspace(j["Neck"][1], j["Spine"][1], 8)]
    out[:, 5] = np.maximum(out[:, 5], np.maximum(gz.gauss(points, notch, 0.012), 0.6 * band(points, spine, 0.006) * back))
    return np.clip(out, 0, 1), dark


# --- Zonas por triangulo (regiones.png G y B) ---

def zones(folder, mesh, joints):
    """Zona de musculo (1..8) y tipo de surco (1..6) de cada triangulo; 0 = ninguno. Sin Superhero."""
    with open(os.path.join(folder, "articulaciones.json"), encoding="utf-8") as file:
        joints_json = json.load(file)["bones"]
    welded = Welded(mesh["POSITION"], mesh["INDEX"])
    targets = read_targets(os.path.join(folder, "cuerpo.glb"), ["breast_volume_incr", "buttocks_volume_incr"])
    fold, dark = folds(mesh, joints_json, welded, targets)
    claimed = fold.copy()  # M69e: la oscuridad de la raja (B), toda dentro de la zona de las nalgas
    claimed[:, FOLDS.index("nalgas")] = np.maximum(fold[:, FOLDS.index("nalgas")], dark)
    return muscle_zones(mesh, joints, joints_json, fold), fold_zones(mesh, claimed), fold, joints_json, welded, dark


def muscle_zones(mesh, joints, joints_json, fold):
    def weight(names):
        return sum(gz.bone_weight(mesh, joints, n) for n in joints if any(n.endswith(x) for x in names))
    index = mesh["INDEX"]
    groups = np.stack([weight(["Hips", "Spine", "Chest", "UpperChest"]), weight(["Shoulder"]), weight(["UpperArm"]),
        weight(["LowerArm"]), weight(["UpperLeg"]), weight(["LowerLeg"])], 1)[index].sum(1)
    other = (weight(["Head", "Jaw", "Neck", "Eye", "Foot", "Toes"]) + mesh["WEIGHTS_0"].sum(1)
        - weight(["Hips", "Spine", "Chest", "UpperChest", "Shoulder", "UpperArm", "LowerArm", "UpperLeg", "LowerLeg"]))
    best = np.argmax(groups, 1)
    best[other[index].sum(1) > groups.max(1)] = -1  # cabeza, cuello, manos y pies
    center = mesh["POSITION"][index].mean(1)
    facing = mesh["NORMAL"][index].mean(1)[:, 2]
    breast = fold[:, FOLDS.index("pecho")][index].max(1)
    xiphoid = joints_json["UpperChest"]["head"][1] + 0.10  # punta del esternon: arriba acaba el recto del abdomen
    under = (center[:, 1] < xiphoid) & (breast < 0.5)  # y fuera del pliegue del pecho
    glute_top = joints_json["Spine"]["head"][1]
    buttock = fold[:, FOLDS.index("nalgas")][index].max(1)
    zone = np.zeros(len(index), np.int64)
    trunk = best == 0
    zone[trunk & (facing > 0)] = 1
    zone[trunk & (facing > 0) & under] = 2
    zone[trunk & (facing <= 0)] = 3
    zone[best == 1] = 4
    for side in ("Left", "Right"):
        head = np.array(joints_json[side + "UpperArm"]["head"])
        tail = np.array(joints_json[side + "UpperArm"]["tail"])
        t = ((center - head) @ (tail - head)) / ((tail - head) @ (tail - head))
        mine = (center[:, 0] > 0) == (side == "Left")
        zone[(best == 2) & mine & (t < 0.35)] = 4
        zone[(best == 2) & mine & (t >= 0.35)] = 5
    zone[best == 3] = 5
    zone[best == 4] = 7
    seat = (best == 0) | (best == 4)
    hip_low = joints_json["LeftUpperLeg"]["head"][1] - 0.18
    zone[seat & (facing < 0) & (center[:, 1] < glute_top) & ((center[:, 1] > hip_low) | (buttock > 0.5)) & (np.abs(center[:, 0]) < 0.2)] = 6
    zone[best == 5] = 8
    return zone


def fold_zones(mesh, fold):
    value = fold[mesh["INDEX"]].mean(1)
    zone = np.argmax(value, 1) + 1
    zone[value.max(1) < 0.05] = 0
    return zone


# --- Escritura ---

def write_relief(folder, mesh, muscle, filled, fold, dark):
    groove, fold_filled = gz.rasterize(mesh["TEXCOORD_0"], mesh["INDEX"], np.stack([fold.max(1), dark], 1))
    image = np.zeros((gz.SIZE, gz.SIZE, 3))
    image[..., 0] = np.clip(muscle / GROOVE_FULL, 0, 1)
    image[..., 1:] = groove
    image = gz.pad(image, filled | fold_filled)
    rgba = np.zeros((gz.SIZE, gz.SIZE, 4), np.uint8)
    rgba[..., :3] = np.round(np.clip(image, 0, 1) * 255).astype(np.uint8)
    rgba[..., 3] = 255
    gz.write_png(os.path.join(folder, RELIEF_FILE), rgba)
    gz.update_manifest(folder, RELIEF_FILE)
    print("GUARDADO", os.path.join(folder, RELIEF_FILE), "pixeles con R > 0: %d, con G > 0: %d, con B > 0: %d" % tuple((rgba[..., c] > 0).sum() for c in range(3)))


def main(folder):
    mesh, joints = gz.read_glb(os.path.join(folder, "cuerpo.glb"))
    muscle_zone, fold_zone, fold, joints_json, welded, dark = zones(folder, mesh, joints)
    concave, _, _ = welded.concavity(mesh["POSITION"], mesh["NORMAL"])
    muscle, filled = muscle_relief(mesh, joints, joints_json, welded, concave)
    hands_head_feet = sum(gz.bone_weight(mesh, joints, n) for n in joints
        if any(x in n for x in ("Head", "Jaw", "Eye", "Neck", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Foot", "Toes")))
    keep, _ = gz.rasterize(mesh["TEXCOORD_0"], mesh["INDEX"], np.clip(1.0 - hands_head_feet, 0, 1)[:, None])
    write_relief(folder, mesh, muscle * keep[..., 0], filled, fold, dark)
    gz.write_regions(folder, mesh, joints, gz.face_marks(folder, mesh, joints), muscle_zone, fold_zone)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(arguments[0] if arguments else os.path.join("godot", "datos", "humana"))
