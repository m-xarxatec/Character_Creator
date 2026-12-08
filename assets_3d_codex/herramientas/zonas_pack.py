"""Paso MZ.3: el campo «zonas» de las fichas de un pack.json, desde el ZONES del generador y el COLOR_0 del .glb.

Uso, en el generador, justo antes de escribir pack.json (el .glb ya escrito):
    sys.path.insert(0, str(HERE.parent / "herramientas")); import zonas_pack
    zonas_pack.poner(pack, OUT, ZONES)                # todas las fichas del pack
    zonas_pack.ficha(card, OUT, ZONES)                # o una sola ficha (packs que juntan piezas de varios generadores)
- ZONES: {nombre: (r, g, b[, a])}, o {id de pieza: {nombre: código}} si cada pieza tiene las suyas; None si no hay.
- materiales: {nombre de zona o id de pieza: id de material} para cambiar lo que sale de las palabras (MATERIAL).
Solo salen los códigos que el .glb tiene de verdad; un .glb sin COLOR_0 es una sola zona (0,0,0) con el material que
dice el id de la pieza (por ejemplo, el visor en cristal). Valores de partida, provisionales (por revisar):
- material: por palabras del nombre (tabla §1 de ruta/pasos/mz_material_por_zona.md); si no, tela;
- color: la zona 0, el «color» de la pieza; las demás, el de su nombre si es un color (COLOR), si no el de su material
  (materiales.json), y si no, el de la pieza.
Solo cambia pack.json: el .glb no se toca.
"""
import json, struct
from pathlib import Path
import largos_prendas                                      # F68: «largos» de las fichas
import categorias_piezas                                   # M17: «categoria» de las fichas

GODOT = Path(__file__).resolve().parents[2] / "godot"
MATERIAL = [  # en orden: gana la primera palabra que aparece en el nombre
    ("cristal", ("cristal", "visor")),
    ("neon", ("neon", "luz")),
    ("gasa", ("gasa", "membrana")),
    ("latex", ("vinilo", "latex", "charol")),
    ("peluche", ("pompon", "peluche", "interior")),
    ("metal", ("acero", "metal", "hebilla", "remache", "herraje", "tornillo", "anilla", "ojal", "alamar", "rejilla",
               "adorno", "galon", "dorado", "bronce")),
    ("cuero", ("cuero", "correa", "cinturon")),
    ("plastico", ("carcasa", "goma", "clip", "filtro", "panel", "suela", "plastico")),
    ("satinado", ("cuerno", "hueso", "garra", "satin")),
]
COLOR = {"rojo": [0.75, 0.12, 0.12], "verde": [0.25, 0.40, 0.20], "naranja": [0.95, 0.45, 0.10],
         "rosa": [0.95, 0.50, 0.70], "blanco": [0.92, 0.92, 0.92], "negro": [0.08, 0.08, 0.09],
         "gris": [0.50, 0.50, 0.52], "crema": [0.93, 0.88, 0.76], "oscuro": [0.15, 0.15, 0.17],
         "claro": [0.85, 0.85, 0.85], "dorado": [0.85, 0.65, 0.20], "bronce": [0.65, 0.42, 0.20],
         "amarillo": [0.95, 0.80, 0.15], "marron": [0.40, 0.25, 0.15], "azul": [0.20, 0.35, 0.80], "morado": [0.50, 0.25, 0.65]}
ACCENTS = {"puno": "puño", "punos": "puños", "corpino": "corpiño", "galon": "galón", "neon": "neón",
           "plastico": "plástico", "cordon": "cordón", "cinturon": "cinturón", "pompon": "pompón",
           "lamina": "lámina", "laminas": "láminas",
           "marron": "marrón", "lineas": "líneas", "pestanas": "pestañas", "canale": "canalé"}
_material_colors = None


def material_of(name, materiales=None):
    if materiales and name in materiales:
        return materiales[name]
    low = name.lower()
    for material, words in MATERIAL:
        if any(w in low for w in words):
            return material
    return "tela"


def visible_name(name):
    words = [ACCENTS.get(w, w) for w in name.replace("-", "_").split("_") if w]
    text = " ".join(words)
    return text[:1].upper() + text[1:]


def _material_color(material):
    global _material_colors
    if _material_colors is None:
        data = json.loads((GODOT / "addons" / "creador" / "materiales.json").read_text(encoding="utf-8"))
        _material_colors = {m["id"]: m["valores"].get("color") for m in data["materiales"]}
    return _material_colors.get(material)


def zone_color(name, material, piece_color):
    low = name.lower()
    for word, rgb in COLOR.items():
        if word in low:
            return list(rgb)
    return list(_material_color(material) or piece_color)


def glb_codes(path):
    """Los códigos (r, g, b) a 0/1 que hay en el COLOR_0 del .glb (vacío si no tiene)."""
    data = Path(path).read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + length])
    rest = 20 + length
    binary = data[rest + 8:rest + 8 + struct.unpack_from("<I", data, rest)[0]] if rest < len(data) else b""
    kinds = {5126: ("f", 4, 1.0), 5121: ("B", 1, 255.0), 5123: ("H", 2, 65535.0)}
    codes = set()
    for mesh in gltf.get("meshes", []):
        for prim in mesh["primitives"]:
            if "COLOR_0" not in prim["attributes"]:
                continue
            acc = gltf["accessors"][prim["attributes"]["COLOR_0"]]
            view = gltf["bufferViews"][acc["bufferView"]]
            fmt, size, scale = kinds[acc["componentType"]]
            n = 4 if acc["type"] == "VEC4" else 3
            stride = view.get("byteStride", size * n)
            start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
            for i in range(acc["count"]):
                c = struct.unpack_from("<%d%s" % (3, fmt), binary, start + i * stride)
                codes.add(tuple(int(round(x / scale)) for x in c))
    return codes


def ficha(card, out, zones=None, materiales=None):
    """Pone card["zonas"] (de 1 a 8 zonas, la 0 primero), card["largos"] (F68) y card["categoria"] (M17); la devuelve."""
    largos_prendas.poner(card)
    categorias_piezas.poner(card)
    if zones and card["id"] in zones and isinstance(zones[card["id"]], dict):
        zones = zones[card["id"]]
    names = {tuple(int(x) for x in code[:3]): name for name, code in (zones or {}).items()}
    codes = glb_codes(Path(out) / card["archivo"])
    piece_color = card["color"]
    if not codes:
        material = material_of(card["id"], materiales)
        card["zonas"] = [{"codigo": [0, 0, 0], "nombre": card["nombre"], "material": material, "color": list(piece_color)}]
        return card
    result = []
    for code in sorted(codes, key=lambda c: c[0] + 2 * c[1] + 4 * c[2]):
        name = names.get(code, "principal" if code == (0, 0, 0) else "zona_%d%d%d" % code)
        material = material_of(name, materiales)
        color = list(piece_color) if code == (0, 0, 0) else zone_color(name, material, piece_color)
        result.append({"codigo": list(code), "nombre": visible_name(name), "material": material, "color": color})
    card["zonas"] = result
    return card


def poner(pack, out, zones=None, materiales=None):
    for card in pack["piezas"]:
        ficha(card, out, zones, materiales)
    return pack
