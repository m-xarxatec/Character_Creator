"""Paso SH.8: genera piel.png, el mapa de zonas de la piel sobre las UV de cuerpo.glb (FORMATO.md).
Paso PO.2: y regiones.png (region del cuerpo de cada triangulo, para las pecas por zona) y maquillaje.png (mascaras del
maquillaje de ojos), las dos de 1024 x 1024 RGBA.
Paso SL.3: maquillaje.png lleva en A los brillos de cara, y grosor.png (1024 x 1024 RGBA) la finura de la piel, para la
translucidez.

Uso (desde la raiz del repositorio; solo necesita numpy, que viene con Blender):
    blender -b -P blender/generar_zonas_piel.py -- godot/datos/humana
    python3 blender/generar_zonas_piel.py godot/datos/humana
Lee cuerpo.glb (malla base en pose A, sin formas), articulaciones.json y ojos.json; escribe piel.png (1024 x 1024, RGBA) y
pone su sha256 en manifiesto.json. Hay que volver a lanzarlo si cambian las UV o la forma base de cuerpo.glb.
Canales (0-255, lineales): R = rubor (mejillas, nariz, puntas de las orejas, hombros, codos, rodillas y nudillos);
G = cercania para las pecas, 1 - raiz cuadrada de la distancia normalizada desde el centro de la cara (1 = nariz y
mejillas, 0 = nunca: ojos, labios, palmas, plantas y fuera de la piel; asi, sin textura no hay pecas); B = labios;
A (SH.4) = fuera de la cara: 0 en la cara (delante de la cabeza, sin orejas ni nuca), 1 en el resto; al reves para que
sin textura (negro opaco) todo cuente como fuera de la cara.
regiones.png: R = numero de region x REGION_STEP (0 = ninguna); G, B (M69a) = zona de musculo y tipo de surco
(generar_relieve.py); A = 255. Regiones (REGIONS): 1 cara, 2 nariz
y mejillas, 3 cuello, 4 hombros, 5 pecho y vientre, 6 espalda, 7 brazos, 8 manos, 9 piernas y pies. Sin mezclar: cada
triangulo, la de su hueso dominante; se lee sin filtro.
maquillaje.png: R = parpado movil, G = bajo el ojo, B = rabillo (rampa de 1 junto al ojo a 0 lejos: el shader la recorta
con el difuminado), desde el lazo y los arcos del ojo (ojos.json), 0 dentro del ojo (bolsa); A (SL.3) = brillos de cara
(manchas en la punta de la nariz, los pomulos y el labio de abajo).
grosor.png (SL.3): R = finura, 1 - grosor / THIN_REACH (1 = piel muy fina, deja pasar luz; 0 = THIN_REACH o mas): media de
la distancia a la otra cara por THIN_RAYS rayos hacia dentro (la normal al reves y un cono alrededor); G, B = 0; A = 255.
Las zonas salen de la geometria (puntos de referencia y distancias), sin pintar nada a mano: el mapa es nuestro (CC0).
Imprime los puntos de referencia encontrados para revisarlos.
"""
import json
import os
import struct
import sys
import zlib

import numpy as np

SIZE = 1024
PAD = 6  # pixeles que cada isla de UV se extiende hacia fuera (para que el filtro no mezcle con el fondo)
FILE = "piel.png"
REGIONS_FILE = "regiones.png"
MAKEUP_FILE = "maquillaje.png"
REGION_STEP = 25  # regiones.png: R = region x REGION_STEP
REGIONS = ["cara", "nariz_mejillas", "cuello", "hombros", "pecho", "espalda", "brazos", "manos", "piernas"]
LID_REACH = 0.010  # m: el parpado movil se apaga a esta distancia sobre la linea de pestanas
UNDER_REACH = 0.007  # m: bajo el ojo
WING_REACH = 0.008  # m: el rabillo, alrededor de un punto fuera y arriba de la esquina exterior
CHEEK_REACH = 0.03  # m: region «nariz y mejillas» alrededor de la nariz y de cada mejilla
FRECKLE_REACH = 1.7  # metros: distancia desde el centro de la cara que vale 1 en el orden de las pecas
THICKNESS_FILE = "grosor.png"
THIN_REACH = 0.025  # m (SL.3): grosor desde el que la piel ya no deja pasar luz (finura 0)
THIN_RAYS = 7  # rayos por vertice: la normal al reves y 6 en un cono de THIN_CONE grados
THIN_CONE = 40.0
THIN_CELL = 0.03  # m: celdas para no probar cada rayo contra todos los triangulos


# --- Lectura de cuerpo.glb (sin bpy) ---

def read_glb(path):
    data = open(path, "rb").read()
    length = struct.unpack("<I", data[12:16])[0]
    info = json.loads(data[20:20 + length])
    blob = data[20 + length + 8:]
    kinds = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
    sizes = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def accessor(index):
        acc = info["accessors"][index]
        view = info["bufferViews"][acc["bufferView"]]
        kind = kinds[acc["componentType"]]
        count, size = acc["count"], sizes[acc["type"]]
        offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        item = np.dtype(kind).itemsize * size
        stride = view.get("byteStride", item)
        raw = np.frombuffer(blob, np.uint8, stride * (count - 1) + item, offset)
        rows = np.lib.stride_tricks.as_strided(raw, (count, item), (stride, 1)).copy()
        values = rows.view(kind).reshape(count, size).astype(np.float64)
        return values / np.iinfo(kind).max if acc.get("normalized") else values

    primitive = info["meshes"][0]["primitives"][0]
    mesh = {name: accessor(index) for name, index in primitive["attributes"].items()}
    mesh["INDEX"] = accessor(primitive["indices"]).astype(np.int64).reshape(-1, 3)
    joints = [info["nodes"][j]["name"] for j in info["skins"][0]["joints"]]
    return mesh, joints


def bone_weight(mesh, joints, name):
    return (mesh["WEIGHTS_0"] * (mesh["JOINTS_0"] == joints.index(name))).sum(1)


# --- Puntos de referencia de la cara ---

def landmarks(points, normals, head, eyes):
    eye_y = eyes["l"]["centro"][1]
    eye_x = abs(eyes["l"]["centro"][0])
    front = (head > 0.3) & (normals[:, 2] > 0.2)
    middle = front & (np.abs(points[:, 0]) < 0.002)
    band = middle & (points[:, 1] < eye_y - 0.01) & (points[:, 1] > eye_y - 0.06)
    nose = points[band][np.argmax(points[band][:, 2])]
    below = middle & (points[:, 1] < nose[1] - 0.015) & (points[:, 1] > nose[1] - 0.040) & (points[:, 2] > nose[2] - 0.03)
    mouth = points[below][np.argmin(points[below][:, 2])]
    cheeks = []
    for sign in (1.0, -1.0):
        goal = np.array([sign * eye_x * 1.2, eye_y - 0.03])
        near = front & (np.abs(points[:, 0] - goal[0]) < 0.004) & (np.abs(points[:, 1] - goal[1]) < 0.004)
        cheeks.append(points[near][np.argmax(points[near][:, 2])])
    ears = []
    for sign in (1.0, -1.0):
        side = (head > 0.5) & (sign * points[:, 0] > 0) & (np.abs(points[:, 1] - eye_y) < 0.05)
        widest = np.max(sign * points[side, 0])
        ear = side & (sign * points[:, 0] > widest - 0.012) & (points[:, 2] < eyes["l"]["centro"][2] - 0.04)
        ears.append(points[ear][np.argmax(points[ear][:, 1])])
    return {"nariz": nose, "boca": mouth, "mejillas": cheeks, "orejas": ears, "ojos": [np.array(eyes[s]["centro"]) for s in ("l", "r")]}


def gauss(points, center, sigma, scale=(1.0, 1.0, 1.0)):
    d = (points - center) / np.array(scale)
    return np.exp(-0.5 * (d * d).sum(1) / (sigma * sigma))


# --- Zonas por vertice ---

def blush(points, normals, head, marks, bones, joints_json):
    face = (head > 0.3) & (normals[:, 2] > 0.0)
    value = np.zeros(len(points))
    for cheek in marks["mejillas"]:
        value = np.maximum(value, face * gauss(points, cheek, 0.014, (1.35, 1.0, 1.0)))
    value = np.maximum(value, 0.6 * face * gauss(points, marks["nariz"], 0.007))
    for ear in marks["orejas"]:
        value = np.maximum(value, 0.8 * (head > 0.3) * gauss(points, ear, 0.009))
    for side, sign in (("Left", 1.0), ("Right", -1.0)):
        shoulder = np.array(joints_json[side + "UpperArm"]["head"])
        value = np.maximum(value, 0.45 * np.clip(normals[:, 1], 0, 1) * gauss(points, shoulder, 0.04))
        elbow = np.array(joints_json[side + "LowerArm"]["head"])
        value = np.maximum(value, 0.55 * bones[side + "Arm"] * np.clip(-normals[:, 2], 0, 1) * gauss(points, elbow, 0.03))
        knee = np.array(joints_json[side + "LowerLeg"]["head"])
        value = np.maximum(value, 0.6 * np.clip(normals[:, 2], 0, 1) * gauss(points, knee, 0.04))
        for finger in ("Index", "Middle", "Ring", "Little"):
            knuckle = np.array(joints_json[side + finger + "Proximal"]["head"])
            back = np.clip(sign * normals[:, 0], 0, 1) ** 0.5
            value = np.maximum(value, 0.5 * back * gauss(points, knuckle, 0.011))
    return np.clip(value, 0, 1)


def lips(points, normals, head, marks):
    eye_x = abs(marks["ojos"][0][0])
    mouth = marks["boca"]
    d = (points - mouth) / np.array([eye_x * 0.62, 0.0105, 0.03])
    value = 1.0 - np.clip(((d * d).sum(1) - 0.55) / 0.45, 0, 1)
    return np.clip(value * (head > 0.3) * (normals[:, 2] > -0.2), 0, 1)


def face(points, normals, head, marks):
    """1 en la cara: cabeza por delante de las orejas, con borde suave."""
    front = np.clip((points[:, 2] - (marks["orejas"][0][2] + 0.015)) / 0.03, 0, 1)
    return np.clip((head - 0.5) / 0.4, 0, 1) * front


def freckle_near(points, normals, head, marks, lip, bones):
    center = (marks["mejillas"][0] + marks["mejillas"][1]) / 2.0
    center[2] = marks["nariz"][2] - 0.01
    order = np.clip(np.linalg.norm(points - center, axis=1) / FRECKLE_REACH, 0, 1)
    never = lip > 0.2
    for eye in marks["ojos"]:
        never |= np.linalg.norm(points - eye, axis=1) < 0.016
    for side, sign in (("Left", 1.0), ("Right", -1.0)):
        never |= (bones[side + "Hand"] > 0.5) & (sign * normals[:, 0] < -0.3)  # palmas (en pose A miran al muslo)
    never |= (bones["Feet"] > 0.5) & (normals[:, 1] < -0.5)  # plantas
    order[never] = 1.0
    return 1.0 - np.sqrt(order)


# --- Regiones (PO.2) ---

def regions(mesh, joints, marks):
    """Region (1..9) de cada triangulo: la del grupo de huesos con mas peso en sus tres vertices."""
    def group(names):
        return sum(bone_weight(mesh, joints, n) for n in joints if any(n.endswith(x) or n == x for x in names))
    hand_parts = ("Hand", "Thumb", "Index", "Middle", "Ring", "Little")
    hands = sum(bone_weight(mesh, joints, n) for n in joints
        if (n.startswith("Left") or n.startswith("Right")) and any(part in n for part in hand_parts))
    trunk = group(["Hips", "Spine", "Chest", "UpperChest"])
    front = mesh["NORMAL"][:, 2] > 0.0
    weights = np.stack([group(["Head", "Jaw"]), np.zeros(len(trunk)), group(["Neck"]), group(["Shoulder"]),
        trunk * front, trunk * ~front, group(["UpperArm", "LowerArm"]), hands,
        group(["UpperLeg", "LowerLeg", "Foot", "Toes"])], 1)
    face = mesh["INDEX"]
    total = weights[face].sum(1)
    region = np.argmax(total, 1) + 1
    centers = mesh["POSITION"][face].mean(1)
    near = np.linalg.norm(centers - marks["nariz"], axis=1) < CHEEK_REACH
    for cheek in marks["mejillas"]:
        near |= np.linalg.norm(centers - cheek, axis=1) < CHEEK_REACH
    region[(region == 1) & near] = 2
    return region


# --- Maquillaje de ojos (PO.2) ---

def polyline_distance(points, line):
    """Distancia (en el plano XY, de frente) de cada punto a la polilinea, y la altura del punto sobre ella."""
    best = np.full(len(points), np.inf)
    above = np.zeros(len(points))
    for a, b in zip(line[:-1], line[1:]):
        ab = b[:2] - a[:2]
        t = np.clip(((points[:, :2] - a[:2]) @ ab) / max(ab @ ab, 1e-12), 0, 1)
        closest = a[:2] + t[:, None] * ab
        d = np.linalg.norm(points[:, :2] - closest, axis=1)
        closer = d < best
        best[closer] = d[closer]
        above[closer] = points[closer, 1] - closest[closer, 1]
    return best, above


def surface_point(points, mask, x, y):
    """SL.3: el punto mas adelantado de la malla (mask) cerca de (x, y), de frente."""
    near = mask & (np.abs(points[:, 0] - x) < 0.004) & (np.abs(points[:, 1] - y) < 0.004)
    return points[near][np.argmax(points[near][:, 2])]


def face_shine(points, normals, head, marks):
    """SL.3: manchas de brillo de cara (0-1): punta de la nariz, pomulos y labio de abajo."""
    front = (head > 0.3) & (normals[:, 2] > 0.2)
    middle = front & (np.abs(points[:, 0]) < 0.002)
    mouth = marks["boca"]
    under = middle & (points[:, 1] < mouth[1] - 0.002) & (points[:, 1] > mouth[1] - 0.012)
    lower_lip = points[under][np.argmax(points[under][:, 2])]
    value = gauss(points, marks["nariz"], 0.0035)
    value = np.maximum(value, gauss(points, lower_lip, 0.003, (2.2, 1.0, 1.0)))
    for cheek in marks["mejillas"]:
        bone = surface_point(points, front, cheek[0] * 1.05, cheek[1] + 0.012)
        value = np.maximum(value, gauss(points, bone, 0.005, (1.6, 1.0, 1.0)))
    return np.clip(value * front, 0, 1)


def makeup(points, normals, head, eyes):
    value = np.zeros((len(points), 3))
    front = (head > 0.3) & (normals[:, 2] > 0.0)
    for side in ("l", "r"):
        eye = eyes[side]
        loop = points[np.array(eye["lazo"])]
        upper = loop[np.array(eye["arco_superior"])]
        lower = loop[np.array(eye["arco_inferior"])]
        corners = loop[np.array(eye["esquinas"])]
        outer = corners[np.argmax(np.abs(corners[:, 0]))]
        sign = 1.0 if outer[0] > 0 else -1.0
        near = front & (np.abs(points[:, 2] - eye["centro"][2]) < 0.03)
        d, up = polyline_distance(points, upper)
        lid = np.clip(1.0 - d / LID_REACH, 0, 1) * (up > 0)
        d, up = polyline_distance(points, lower)
        under = np.clip(1.0 - d / UNDER_REACH, 0, 1) * (up < 0)
        wing_at = outer + np.array([sign * 0.004, 0.002, 0.0])
        wing = np.clip(1.0 - np.linalg.norm((points - wing_at)[:, :2] / np.array([1.0, 0.6]), axis=1) / WING_REACH, 0, 1)
        wing *= sign * (points[:, 0] - outer[0]) > -0.002  # solo hacia fuera de la esquina
        part = np.stack([lid, under, wing], 1) * near[:, None]
        part[np.array(eye["bolsa"])] = 0.0
        value = np.maximum(value, part)
    return value


# --- Rasterizado en UV ---

def rasterize(uv, index, values):
    """Interpola los valores de cada vertice (n x canales) dentro de cada triangulo, en el espacio de UV."""
    channels = values.shape[1]
    image = np.zeros((SIZE, SIZE, channels))
    filled = np.zeros((SIZE, SIZE), bool)
    pixels = uv * SIZE - 0.5
    for a, b, c in index:
        p = pixels[[a, b, c]]
        low = np.floor(p.min(0)).astype(int)
        high = np.ceil(p.max(0)).astype(int)
        low = np.clip(low, 0, SIZE - 1)
        high = np.clip(high, 0, SIZE - 1)
        xs, ys = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        q = np.stack([xs.ravel(), ys.ravel()], 1).astype(np.float64)
        v0, v1 = p[1] - p[0], p[2] - p[0]
        det = v0[0] * v1[1] - v0[1] * v1[0]
        if abs(det) < 1e-12:
            continue
        w = q - p[0]
        l1 = (w[:, 0] * v1[1] - w[:, 1] * v1[0]) / det
        l2 = (v0[0] * w[:, 1] - v0[1] * w[:, 0]) / det
        l0 = 1.0 - l1 - l2
        inside = (l0 >= -1e-6) & (l1 >= -1e-6) & (l2 >= -1e-6)
        if not inside.any():
            continue
        q = q[inside].astype(int)
        mixed = l0[inside, None] * values[a] + l1[inside, None] * values[b] + l2[inside, None] * values[c]
        image[q[:, 1], q[:, 0]] = mixed
        filled[q[:, 1], q[:, 0]] = True
    return image, filled


def pad(image, filled):
    """Extiende cada isla PAD pixeles con la media de sus vecinos ya rellenos."""
    for _ in range(PAD):
        total = np.zeros_like(image)
        count = np.zeros(filled.shape)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            shifted = np.roll(np.roll(filled, dy, 0), dx, 1)
            total += np.roll(np.roll(image * filled[..., None], dy, 0), dx, 1)
            count += shifted
        grow = (~filled) & (count > 0)
        image[grow] = total[grow] / count[grow, None]
        filled = filled | grow
    return image


def write_png(path, rgba):
    """PNG RGBA de 8 bits sin dependencias. glTF: v = 0 arriba, igual que las filas del PNG."""
    rows = b"".join(b"\x00" + row.tobytes() for row in rgba)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", rgba.shape[1], rgba.shape[0], 8, 6, 0, 0, 0)
    with open(path, "wb") as file:
        file.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def update_manifest(folder, name=FILE):
    import hashlib
    path = os.path.join(folder, "manifiesto.json")
    with open(path, encoding="utf-8") as file:
        manifest = json.load(file)
    with open(os.path.join(folder, name), "rb") as file:
        manifest["files"][name] = {"sha256": hashlib.sha256(file.read()).hexdigest()}
    with open(path, "w", encoding="utf-8") as file:
        json.dump(manifest, file, ensure_ascii=False, indent=1, sort_keys=True)
        file.write("\n")


def head_weight(mesh, joints):
    return bone_weight(mesh, joints, "Head") + (bone_weight(mesh, joints, "Jaw") if "Jaw" in joints else 0.0)  # M6


def face_marks(folder, mesh, joints):
    """M69a: los puntos de referencia de la cara, para quien reescribe regiones.png desde fuera (generar_relieve.py)."""
    with open(os.path.join(folder, "ojos.json"), encoding="utf-8") as file:
        eyes = json.load(file)
    return landmarks(mesh["POSITION"], mesh["NORMAL"], head_weight(mesh, joints), eyes)


def main(folder):
    mesh, joints = read_glb(os.path.join(folder, "cuerpo.glb"))
    with open(os.path.join(folder, "articulaciones.json"), encoding="utf-8") as file:
        joints_json = json.load(file)["bones"]
    with open(os.path.join(folder, "ojos.json"), encoding="utf-8") as file:
        eyes = json.load(file)
    points, normals = mesh["POSITION"], mesh["NORMAL"]
    head = head_weight(mesh, joints)
    hand_parts = ("Hand", "Thumb", "Index", "Middle", "Ring", "Little")
    bones = {
        "LeftArm": bone_weight(mesh, joints, "LeftUpperArm") + bone_weight(mesh, joints, "LeftLowerArm"),
        "RightArm": bone_weight(mesh, joints, "RightUpperArm") + bone_weight(mesh, joints, "RightLowerArm"),
        "Feet": sum(bone_weight(mesh, joints, n) for n in joints if n.endswith("Foot") or n.endswith("Toes")),
    }
    for side in ("Left", "Right"):
        bones[side + "Hand"] = sum(bone_weight(mesh, joints, n) for n in joints
            if n.startswith(side) and any(part in n for part in hand_parts))
    marks = landmarks(points, normals, head, eyes)
    for name, value in marks.items():
        print("REFERENCIA", name, np.round(np.array(value), 4).tolist())
    lip = lips(points, normals, head, marks)
    values = np.stack([blush(points, normals, head, marks, bones, joints_json),
        freckle_near(points, normals, head, marks, lip, bones), lip, 1.0 - face(points, normals, head, marks)], 1)
    image, filled = rasterize(mesh["TEXCOORD_0"], mesh["INDEX"], values)
    image = pad(image, filled)
    image[..., 3][~filled & (image[..., 3] == 0)] = 1.0  # fondo: fuera de la cara
    write_png(os.path.join(folder, FILE), np.round(np.clip(image, 0, 1) * 255).astype(np.uint8))
    update_manifest(folder)
    print("GUARDADO", os.path.join(folder, FILE), "pixeles con piel: %.1f %%" % (100.0 * filled.mean()))
    write_regions(folder, mesh, joints, marks)
    write_makeup(folder, mesh, head, eyes, face_shine(points, normals, head, marks))
    write_thickness(folder, mesh)


def write_regions(folder, mesh, joints, marks, muscle=None, fold=None):
    """PO.2: cada triangulo con su region, sin mezclar (vertices propios por triangulo; relleno con el vecino).
    M69a: G = zona de musculo y B = tipo de surco (generar_relieve.zones)."""
    face = mesh["INDEX"]
    region = regions(mesh, joints, marks)
    if muscle is None:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import generar_relieve
        muscle, fold = generar_relieve.zones(folder, mesh, joints)[:2]
    uv = mesh["TEXCOORD_0"][face].reshape(-1, 2)
    flat = np.repeat(np.stack([region, muscle, fold], 1) * REGION_STEP / 255.0, 3, 0)
    image, filled = rasterize(uv, np.arange(len(uv)).reshape(-1, 3), flat)
    for _ in range(PAD):  # relleno sin promediar: el valor de un vecino ya relleno
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            grow = (~filled) & np.roll(np.roll(filled, dy, 0), dx, 1)
            image[grow] = np.roll(np.roll(image, dy, 0), dx, 1)[grow]
            filled = filled | grow
    rgba = np.zeros((SIZE, SIZE, 4), np.uint8)
    rgba[..., :3] = np.round(image * 255).astype(np.uint8)
    rgba[..., 3] = 255
    write_png(os.path.join(folder, REGIONS_FILE), rgba)
    update_manifest(folder, REGIONS_FILE)
    counts = {REGIONS[i]: int((region == i + 1).sum()) for i in range(len(REGIONS))}
    print("GUARDADO", os.path.join(folder, REGIONS_FILE), "triangulos por region:", counts)


def write_makeup(folder, mesh, head, eyes, shine):
    """PO.2: mascaras del maquillaje de ojos; SL.3: A = brillos de cara."""
    values = np.concatenate([makeup(mesh["POSITION"], mesh["NORMAL"], head, eyes), shine[:, None]], 1)
    image, filled = rasterize(mesh["TEXCOORD_0"], mesh["INDEX"], values)
    image = pad(image, filled)
    rgba = np.round(np.clip(image, 0, 1) * 255).astype(np.uint8)
    write_png(os.path.join(folder, MAKEUP_FILE), rgba)
    update_manifest(folder, MAKEUP_FILE)
    print("GUARDADO", os.path.join(folder, MAKEUP_FILE), "pixeles con maquillaje: R %d, G %d, B %d, A %d" % tuple((rgba > 0).sum((0, 1))))


# --- Grosor (SL.3) ---

def cone(normals):
    """THIN_RAYS direcciones hacia dentro por vertice: -normal y un cono de THIN_CONE grados alrededor (n x rayos x 3)."""
    inward = -normals / np.linalg.norm(normals, axis=1, keepdims=True)
    helper = np.where(np.abs(inward[:, 1:2]) < 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]])
    side = np.cross(inward, helper)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(inward, side)
    angle = np.radians(THIN_CONE)
    rays = [inward]
    for k in range(THIN_RAYS - 1):
        turn = 2.0 * np.pi * k / (THIN_RAYS - 1)
        rays.append(np.cos(angle) * inward + np.sin(angle) * (np.cos(turn) * side + np.sin(turn) * up))
    return np.stack(rays, 1)


def ray_hits(origins, rays, own, triangles, welded):
    """Distancia a la primera cara que corta cada rayo (THIN_REACH si ninguna); no cuentan las caras del propio vertice."""
    v0, v1, v2 = triangles[:, 0], triangles[:, 1], triangles[:, 2]
    e1, e2 = v1 - v0, v2 - v0
    d = rays[:, None, :]
    p = np.cross(d, e2[None])
    det = (e1[None] * p).sum(2)
    det = np.where(np.abs(det) < 1e-14, 1e-14, det)
    s = origins[:, None, :] - v0[None]
    u = (s * p).sum(2) / det
    q = np.cross(s, e1[None])
    v = (d * q).sum(2) / det
    t = (e2[None] * q).sum(2) / det
    mine = (welded[None, :, :] == own[:, None, None]).any(2)
    hit = (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-5) & (t < THIN_REACH) & ~mine
    return np.where(hit, t, THIN_REACH).min(1)


def thinness(points, normals, index):
    """1 - grosor / THIN_REACH en cada vertice (media de los rayos del cono)."""
    _, welded = np.unique(np.round(points * 1e5), axis=0, return_inverse=True)
    welded = welded.ravel()
    rays = cone(normals)
    corners = points[index]
    low, high = corners.min(1), corners.max(1)
    cells = np.floor(points / THIN_CELL).astype(np.int64)
    keys, cell_of = np.unique(cells, axis=0, return_inverse=True)
    depth = np.zeros(len(points))
    for c in range(len(keys)):
        ids = np.nonzero(cell_of.ravel() == c)[0]
        box_low = keys[c] * THIN_CELL - THIN_REACH
        box_high = (keys[c] + 1) * THIN_CELL + THIN_REACH
        near = np.nonzero((high >= box_low).all(1) & (low <= box_high).all(1))[0]
        for part in np.array_split(ids, max(1, len(ids) // 48)):  # de pocos en pocos: menos memoria
            origins = np.repeat(points[part], THIN_RAYS, 0)
            own = np.repeat(welded[part], THIN_RAYS)
            hits = ray_hits(origins, rays[part].reshape(-1, 3), own, corners[near], welded[index[near]])
            depth[part] = hits.reshape(-1, THIN_RAYS).mean(1)
    return 1.0 - np.clip(depth / THIN_REACH, 0, 1)


def write_thickness(folder, mesh):
    """SL.3: grosor.png, R = finura de la piel."""
    thin = thinness(mesh["POSITION"], mesh["NORMAL"], mesh["INDEX"])
    image, filled = rasterize(mesh["TEXCOORD_0"], mesh["INDEX"], thin[:, None])
    image = pad(image, filled)
    rgba = np.zeros((SIZE, SIZE, 4), np.uint8)
    rgba[..., 0] = np.round(np.clip(image[..., 0], 0, 1) * 255).astype(np.uint8)
    rgba[..., 3] = 255
    write_png(os.path.join(folder, THICKNESS_FILE), rgba)
    update_manifest(folder, THICKNESS_FILE)
    print("GUARDADO", os.path.join(folder, THICKNESS_FILE), "vertices con finura > 0,5: %d de %d" % ((thin > 0.5).sum(), len(thin)))


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(arguments[0] if arguments else os.path.join("godot", "datos", "humana"))
