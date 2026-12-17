"""M66 (ruta/pasos/M66_armas_cc0.md): convierte las armas CC0 bajadas en F32 en dos packs de GameMolde.

Uso (desde la raiz del repositorio; solo python3, sin numpy ni Blender):
    python3 -I scripts/exportar_armas_cc0.py recursos_externos/armas_cc0 godot/packs
Lee los OBJ+MTL (solo texto: nada del paquete se ejecuta) de
    <origen>/quaternius/medieval_weapons/extraido/OBJ/        -> <destino>/quaternius_armas/
    <origen>/kaykit/mini_game_variety_pack/extraido/Models/obj/ -> <destino>/kaykit_armas/
y escribe por arma un .glb (una malla, POSITION + NORMAL + COLOR_0, como los de claude_objetos), su .glb.import
(importer="keep") y el pack.json. Mismo origen, mismos bytes.
- Ejes: agarre en el origen, largo por +Y, filo o cara hacia +Z (nudillos); escudos: cara hacia +Z, asa en el origen.
- Zonas: un material del OBJ = una zona (codigo [r, g, b] de 0/1, en orden de caras: la 0 es la que mas tiene) con
  el color del MTL (Kd, lineal) pasado a sRGB.
- Agarre: el centro de la seccion del arma en un punto de su eje (o un punto dado), en unidades del OBJ.
- Poligonos: triangulados por orejas (sirve con caras concavas). Normales: las del OBJ (vn); sin ellas, de cara,
  suavizadas entre caras a menos de 40 grados.
- M66b: «postura» de la mano (agarres.json «manos») por el grosor del mango (handle_radius), o por su categoria
  (POSTURE_BY_CATEGORY). Sin «postura», la de su categoria (puno, o asa en los escudos).
"""
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

QU_DIR = "quaternius/medieval_weapons/extraido/OBJ"
KK_DIR = "kaykit/mini_game_variety_pack/extraido/Models/obj"
R, L = "socket_hand_r", "socket_hand_l"
# Giros: matriz 3x3 por filas (destino = M * origen).
ROT = {
    "ninguno": ((1, 0, 0), (0, 1, 0), (0, 0, 1)),
    "x_a_z": ((0, 0, -1), (0, 1, 0), (1, 0, 0)),     # Y -90: +X -> +Z (hoja o filo hacia los nudillos)
    "menos_x_a_z": ((0, 0, 1), (0, 1, 0), (-1, 0, 0)),  # Y +90: -X -> +Z (arco: vientre delante, cuerda detras)
    "z_a_y": ((1, 0, 0), (0, 0, 1), (0, -1, 0)),     # X -90: +Z -> +Y (flecha tumbada)
    "menos_y_a_y": ((1, 0, 0), (0, -1, 0), (0, 0, -1)),  # X 180: la punta de abajo, arriba
    "arco_tumbado": ((0, 0, -1), (1, 0, 0), (0, -1, 0)),  # KayKit: palas +X -> +Y, cuerda +Y -> -Z (vientre delante)
}

# pack -> (carpeta, escala por defecto, piezas). Pieza: (archivo, id, nombre, categoria, hueso, giro, agarre, escala).
# agarre: ("y"|"z"|"x", valor) = centro de la seccion del arma en ese punto del eje (unidades del OBJ), o [x, y, z].
QU_SCALE = 0.2  # una sola escala para todo el pack: respeta las proporciones del autor (espada de 1,09 m)
PACKS = {
    "quaternius_armas": {
        "dir": QU_DIR, "nombre": "Armas medievales (Quaternius)", "autor": "Quaternius",
        "origen": "https://quaternius.itch.io/lowpoly-medieval-weapons",
        "piezas": [
            ("Sword", "espada", "Espada", "espada", R, "x_a_z", ("y", 0.0), QU_SCALE),
            ("Sword_2", "espada_2", "Espada 2", "espada", R, "x_a_z", ("y", -0.05), QU_SCALE),
            ("Sword_Big", "espada_grande", "Espada grande", "espada", R, "x_a_z", ("y", 0.85), QU_SCALE),
            ("Sword_Golden", "espada_dorada", "Espada dorada", "espada", R, "x_a_z", ("y", -0.03), QU_SCALE),
            ("Claymore", "mandoble", "Mandoble", "espada", R, "x_a_z", ("y", 1.1), QU_SCALE),
            ("Dagger", "daga", "Daga", "daga", R, "x_a_z", ("y", -0.08), QU_SCALE),
            ("Dagger_2", "daga_2", "Daga 2", "daga", R, "x_a_z", ("y", 0.06), QU_SCALE),
            ("Axe", "hacha_guerra", "Hacha de guerra", "hacha", R, "x_a_z", ("y", -1.1), QU_SCALE),
            ("Axe_Small", "hacha_pequena", "Hacha pequeña", "hacha", R, "x_a_z", ("y", -0.7), QU_SCALE),
            ("Axe_Double", "hacha_doble", "Hacha doble", "hacha", R, "x_a_z", ("y", -2.5), QU_SCALE),
            ("Hammer_Small", "martillo_pequeno", "Martillo pequeño", "martillo", R, "x_a_z", ("y", -0.4), QU_SCALE),
            ("Hammer_Double", "martillo_doble", "Martillo doble", "martillo", R, "x_a_z", ("y", -0.9), QU_SCALE),
            ("Spear", "lanza", "Lanza", "lanza", R, "x_a_z", ("y", 1.0), QU_SCALE),
            ("Scythe", "guadana", "Guadaña", "guadana", R, "x_a_z", ("y", -1.0), QU_SCALE),
            ("Bow_Wooden", "arco_madera", "Arco de madera", "arco", L, "menos_x_a_z", [-0.03, 0.0, 0.0], QU_SCALE),
            ("Bow_Wooden2", "arco_madera_2", "Arco de madera 2", "arco", L, "menos_x_a_z", [0.0, 0.0, 0.0], QU_SCALE),
            ("Bow_Golden", "arco_dorado", "Arco dorado", "arco", L, "menos_x_a_z", [-0.01, 0.0, 0.0], QU_SCALE),
            ("Bow_Evil", "arco_maligno", "Arco maligno", "arco", L, "menos_x_a_z", [0.0, 0.0, 0.0], QU_SCALE),
            ("Arrow", "flecha", "Flecha", "flecha", R, "z_a_y", ("z", 0.6), QU_SCALE),
            ("Shield_Round", "rodela", "Rodela", "escudo", L, "ninguno", ("z", -0.33), QU_SCALE),
            ("Shield_Round_2", "rodela_2", "Rodela 2", "escudo", L, "ninguno", ("z", -0.33), QU_SCALE),
            ("Shield_Heater", "escudo_triangular", "Escudo triangular", "escudo", L, "ninguno", ("z", -0.26), QU_SCALE),
            ("Shield_Heater_2", "escudo_triangular_2", "Escudo triangular 2", "escudo", L, "ninguno", ("z", -0.12), QU_SCALE),
            ("Shield_Celtic_Golden", "escudo_celta", "Escudo celta dorado", "escudo", L, "ninguno", [0.0, 0.0, -0.29], QU_SCALE),
        ],
    },
    # KayKit: cada arma viene en 3 colores de equipo con la misma malla; se usa la azul (las zonas se recolorean).
    # Escala por arma (son juguetes de minijuego, sin una escala comun): largo buscado en la ficha.
    "kaykit_armas": {
        "dir": KK_DIR, "nombre": "Armas de minijuego (KayKit)", "autor": "Kay Lousberg (KayKit)",
        "origen": "https://kaylousberg.itch.io/kay-kit-mini-game-variety-pack",
        "piezas": [
            ("sword_teamBlue", "espada_kaykit", "Espada (KayKit)", "espada", R, "x_a_z", ("y", -0.02), 0.55),
            ("bow_teamBlue", "arco_kaykit", "Arco (KayKit)", "arco", L, "arco_tumbado", [0.0, 0.0, 0.0], 0.6),
            ("arrow_teamBlue", "flecha_kaykit", "Flecha (KayKit)", "flecha", R, "menos_y_a_y", ("y", 0.15), 0.55),
            ("blaster_teamBlue", "blaster_kaykit", "Blaster (KayKit)", "blaster", R, "ninguno", ("y", -0.05), 0.34),
            ("bomb_teamBlue", "bomba_kaykit", "Bomba (KayKit)", "bomba", R, "ninguno", [0.0, -0.5, 0.0], 0.16),
            ("slingshot_teamBlue", "tirachinas_kaykit", "Tirachinas (KayKit)", "tirachinas", R, "ninguno", ("y", 0.0), 0.3),
        ],
    },
}
# Material del OBJ -> (nombre de la zona, material de materiales.json).
ZONES = {
    "Steel": ("Acero", "metal"), "LightSteel": ("Acero claro", "metal"), "DarkSteel": ("Acero oscuro", "metal"),
    "Gold": ("Oro", "metal"), "LightGold": ("Oro claro", "metal"), "Metal": ("Metal", "metal"),
    "LightWood": ("Madera clara", "satinado"), "DarkWood": ("Madera oscura", "satinado"),
    "Brown": ("Madera", "satinado"), "BrownDark": ("Madera oscura", "satinado"), "DarkBrown": ("Cuero", "cuero"),
    "Black": ("Negro", "cuero"), "Red": ("Rojo", "satinado"), "LightRed": ("Rojo claro", "satinado"),
    "White": ("Cuerda", "tela"), "Green": ("Verde", "satinado"), "LightBlue": ("Azul claro", "satinado"),
    "Blue": ("Color de equipo", "plastico"), "Beige": ("Mecha", "tela"),
}
ZONES_KAYKIT = {"Black": ("Negro", "metal")}  # en KayKit el negro es el cuerpo de la bomba
SMOOTH_COS = math.cos(math.radians(40.0))
# M66b: postura por categoria (None = sin «postura»: la de agarres.json) o, si no esta aqui, por el radio del mango (mm).
POSTURE_BY_CATEGORY = {"escudo": None, "bomba": "bola"}
POSTURE_BY_RADIUS = ((8.0, "puno_fino"), (20.0, None), (40.0, "puno_medio"))  # hasta ese radio (None = «puno»); despues, «puno_ancho» (F117: puno_fino)
HANDLE_NEAR = 0.07  # m: lo que queda mas lejos del eje no es el mango (cuerda del arco, filo del hacha)


def srgb(c):
    c = max(0.0, min(1.0, c))
    return round(12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055, 3)


def read_mtl(path):
    colors, name = {}, None
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        p = line.split()
        if p and p[0] == "newmtl":
            name = p[1]
        elif p and p[0] == "Kd" and name:
            colors[name] = [srgb(float(x)) for x in p[1:4]]
    return colors


def read_obj(path):
    """-> (posiciones, normales, caras [(material, [(iv, in o None)])])."""
    pos, nrm, faces, mat = [], [], [], None
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            pos.append(tuple(float(x) for x in p[1:4]))
        elif p[0] == "vn":
            nrm.append(tuple(float(x) for x in p[1:4]))
        elif p[0] == "usemtl":
            mat = p[1]
        elif p[0] == "f":
            corners = []
            for token in p[1:]:
                parts = token.split("/")
                iv = int(parts[0])
                iv = iv - 1 if iv > 0 else len(pos) + iv
                n = int(parts[2]) if len(parts) > 2 and parts[2] else 0
                corners.append((iv, (n - 1 if n > 0 else len(nrm) + n) if n else None))
            faces.append((mat, corners))
    return pos, nrm, faces


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def unit(a):
    n = math.sqrt(dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n) if n > 1e-12 else (0.0, 1.0, 0.0)


def newell(points):
    n = [0.0, 0.0, 0.0]
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        n[0] += (a[1] - b[1]) * (a[2] + b[2])
        n[1] += (a[2] - b[2]) * (a[0] + b[0])
        n[2] += (a[0] - b[0]) * (a[1] + b[1])
    return tuple(n)


def ear_clip(points):
    """Triangulos (indices locales) de un poligono plano, tambien concavo."""
    if len(points) == 3:
        return [(0, 1, 2)]
    normal = newell(points)
    idx = list(range(len(points)))
    tris = []
    guard = 0
    while len(idx) > 3 and guard < 10000:
        guard += 1
        for k in range(len(idx)):
            a, b, c = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            pa, pb, pc = points[a], points[b], points[c]
            if dot(cross(sub(pb, pa), sub(pc, pb)), normal) <= 1e-12:
                continue  # vertice reflejo
            if any(_inside(points[o], pa, pb, pc, normal) for o in idx if o not in (a, b, c)):
                continue
            tris.append((a, b, c))
            idx.pop(k)
            break
        else:  # poligono raro: abanico con lo que queda
            break
    tris += [(idx[0], idx[i], idx[i + 1]) for i in range(1, len(idx) - 1)]
    return tris


def _inside(p, a, b, c, n):
    return all(dot(cross(sub(q2, q1), sub(p, q1)), n) >= 0 for q1, q2 in ((a, b), (b, c), (c, a)))


def build(src_dir, item, default_colors, names=ZONES):
    """-> (posiciones, normales, colores de zona, triangulos, zonas de pack.json, medidas)."""
    stem, pid, _, _, _, rot, grip, scale = item
    pos, nrm, faces = read_obj(src_dir / (stem + ".obj"))
    kd = read_mtl(src_dir / (stem + ".mtl"))
    counts = {}
    for mat, _ in faces:
        counts[mat] = counts.get(mat, 0) + 1
    order = sorted(counts, key=lambda m: (-counts[m], m))
    if len(order) > 8:
        raise SystemExit("%s: %d materiales (el color por vertice llega a 8 zonas)" % (stem, len(order)))
    code = {m: [k & 1, (k >> 1) & 1, (k >> 2) & 1] for k, m in enumerate(order)}
    origin = _grip(pos, faces, grip)
    m = ROT[rot]
    move = lambda v: tuple(scale * sum(m[r][c] * (v[c] - origin[c]) for c in range(3)) for r in range(3))
    turn = lambda v: unit(tuple(sum(m[r][c] * v[c] for c in range(3)) for r in range(3)))
    tris_src = []  # (material, [(iv, in)] x3, normal de cara)
    for mat, corners in faces:
        pts = [pos[iv] for iv, _ in corners]
        fn = unit(newell(pts))
        for a, b, c in ear_clip(pts):
            tris_src.append((mat, (corners[a], corners[b], corners[c]), fn))
    smooth = _smooth_normals(tris_src) if not nrm else None
    out_p, out_n, out_c, out_t, seen = [], [], [], [], {}
    for t, (mat, corners, fn) in enumerate(tris_src):
        tri = []
        for j, (iv, inn) in enumerate(corners):
            n = nrm[inn] if inn is not None else smooth[(t, j)]
            key = (iv, tuple(round(x, 5) for x in n), mat)
            if key not in seen:
                seen[key] = len(out_p)
                out_p.append(move(pos[iv]))
                out_n.append(turn(n))
                out_c.append(code[mat] + [1.0])
            tri.append(seen[key])
        out_t.append(tri)
    zones = []
    for mat in order:
        name, material = names.get(mat, (mat, "satinado"))
        zones.append({"codigo": code[mat], "nombre": name, "material": material,
                      "color": kd.get(mat, default_colors)})
    return out_p, out_n, out_c, out_t, zones


def _grip(pos, faces, grip):
    """El agarre: [x, y, z], o el centro de la seccion del arma por el plano eje = valor (aristas que lo cruzan)."""
    if isinstance(grip, list):
        return grip
    axis, value = "xyz".index(grip[0]), grip[1]
    cut = []
    for _, corners in faces:
        ring = [pos[iv] for iv, _ in corners]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            if (a[axis] - value) * (b[axis] - value) <= 0 and a[axis] != b[axis]:
                f = (value - a[axis]) / (b[axis] - a[axis])
                cut.append([a[k] + f * (b[k] - a[k]) for k in range(3)])
    if not cut:
        raise SystemExit("agarre %s fuera del arma" % (grip,))
    centre = [(min(p[k] for p in cut) + max(p[k] for p in cut)) / 2 for k in range(3)]
    centre[axis] = value
    return centre


def _smooth_normals(tris_src):
    """Normal de cada esquina: media de las caras con el mismo vertice a menos de 40 grados (sin vn en el OBJ)."""
    around = {}
    for t, (_, corners, fn) in enumerate(tris_src):
        for iv, _ in corners:
            around.setdefault(iv, []).append(fn)
    result = {}
    for t, (_, corners, fn) in enumerate(tris_src):
        for j, (iv, _) in enumerate(corners):
            s = [0.0, 0.0, 0.0]
            for other in around[iv]:
                if dot(other, fn) >= SMOOTH_COS:
                    s = [s[0] + other[0], s[1] + other[1], s[2] + other[2]]
            result[(t, j)] = tuple(round(x, 5) for x in unit(tuple(s)))
    return result


def write_glb(path, pos, nrm, col, tris, name, color):
    blob, views, accs = bytearray(), [], []

    def add(values, fmt, width, ctype, kind, target, minmax=False):
        while len(blob) % 4:
            blob.append(0)
        start = len(blob)
        for v in values:
            blob.extend(struct.pack("<" + fmt * width, *(v if width > 1 else (v,))))
        views.append({"buffer": 0, "byteOffset": start, "byteLength": len(blob) - start, "target": target})
        a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(values), "type": kind}
        if minmax:
            a["min"] = [struct.unpack("<f", struct.pack("<f", min(v[k] for v in values)))[0] for k in range(3)]
            a["max"] = [struct.unpack("<f", struct.pack("<f", max(v[k] for v in values)))[0] for k in range(3)]
        accs.append(a)
        return len(accs) - 1

    attrs = {"POSITION": add(pos, "f", 3, 5126, "VEC3", 34962, True),
             "NORMAL": add(nrm, "f", 3, 5126, "VEC3", 34962),
             "COLOR_0": add(col, "f", 4, 5126, "VEC4", 34962)}
    ind = add([i for t in tris for i in t], "I", 1, 5125, "SCALAR", 34963)
    doc = {"asset": {"version": "2.0", "generator": "GameMolde exportar_armas_cc0.py"},
           "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": name, "mesh": 0}],
           "materials": [{"name": name, "pbrMetallicRoughness": {"baseColorFactor": list(color) + [1],
                                                                  "metallicFactor": 0, "roughnessFactor": 1}}],
           "meshes": [{"name": name, "primitives": [{"attributes": attrs, "indices": ind, "material": 0, "mode": 4}]}],
           "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    while len(blob) % 4:
        blob.append(0)
    total = 12 + 8 + len(js) + 8 + len(blob)
    data = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js \
        + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    path.write_bytes(data)
    (path.parent / (path.name + ".import")).write_text('[remap]\n\nimporter="keep"\n')
    return hashlib.sha256(data).hexdigest()


def handle_radius(pos, tris):
    """M66b: radio del mango en mm: mediana, en los cortes y = -2 a +2 cm (cada 5 mm, donde apoyan los dedos), de lo mas
    lejos del eje +Y que llega el arma (a menos de HANDLE_NEAR de el)."""
    radii = []
    for k in range(-4, 5):
        y = k * 0.005 + 1e-6
        far = 0.0
        for t in tris:
            ring = [pos[i] for i in t]
            for a, b in zip(ring, ring[1:] + ring[:1]):
                if (a[1] - y) * (b[1] - y) < 0:
                    f = (y - a[1]) / (b[1] - a[1])
                    r = math.hypot(a[0] + f * (b[0] - a[0]), a[2] + f * (b[2] - a[2]))
                    far = max(far, r) if r < HANDLE_NEAR else far
        radii.append(far)
    return sorted(radii)[len(radii) // 2] * 1000.0


def posture(categoria, radius):
    """M66b: la postura de la mano (None = la de su categoria en agarres.json)."""
    if categoria in POSTURE_BY_CATEGORY:
        return POSTURE_BY_CATEGORY[categoria]
    for top, name in POSTURE_BY_RADIUS:
        if radius <= top:
            return name
    return "puno_ancho"


def card(item, sha, zones, radius):
    _, pid, nombre, categoria, hueso, _, _, _ = item
    data = {"id": pid, "nombre": nombre, "archivo": pid + ".glb", "sha256": sha,
            "tipo": "accesorio", "ranura": "accesorio", "categoria": categoria, "especies": ["humana"],
            "colores": ["principal"], "color": zones[0]["color"], "sigue_al_cuerpo": False, "fisica": [],
            "miniatura": "", "anclaje": {"hueso": hueso, "transform": [0, 0, 0, 0, 0, 0, 1, 1]}, "zonas": zones}
    if posture(categoria, radius):
        data["postura"] = posture(categoria, radius)
    return data


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    for pack_id, info in PACKS.items():
        folder = target / pack_id
        folder.mkdir(parents=True, exist_ok=True)
        cards = []
        for item in info["piezas"]:
            names = ZONES | ZONES_KAYKIT if pack_id == "kaykit_armas" else ZONES
            pos, nrm, col, tris, zones = build(source / info["dir"], item, [0.5, 0.5, 0.5], names)
            sha = write_glb(folder / (item[1] + ".glb"), pos, nrm, col, tris, item[1], zones[0]["color"])
            radius = handle_radius(pos, tris)
            cards.append(card(item, sha, zones, radius))
            size = [max(p[k] for p in pos) - min(p[k] for p in pos) for k in range(3)]
            print("%s/%s: %d tri, %d zonas, %.2f x %.2f x %.2f m, mango %.1f mm (%s)" % (pack_id, item[1], len(tris),
                  len(zones), *size, radius, cards[-1].get("postura", "su categoria")))
        pack = {"formato": "gamemolde-pack", "version": 1, "id": pack_id, "nombre": info["nombre"],
                "autor": info["autor"], "licencia": "CC0-1.0", "origen": info["origen"], "piezas": cards}
        (folder / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
