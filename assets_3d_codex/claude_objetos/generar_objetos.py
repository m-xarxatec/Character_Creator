"""M20a: objeto de prueba para los puntos de agarre (sin plano: forma sencilla y genérica).

Uso:  python generar_objetos.py
Escribe godot/packs/claude_objetos/: baston, hacha y maza (M20c, ficha ruta/pasos/M20c_hacha_maza.md), accesorios RÍGIDO (sigue_al_cuerpo: false) colgado de socket_hand_r;
«Colocar» lo lleva a la otra mano, a la espalda o a la cadera.
- Sin piel ni pesos: un .glb con una malla, en metros, con el agarre en el origen y el largo a lo largo de +Y (como
  app/test_sword.gd). Lo lee PieceImport (con «zonas», conserva COLOR_0).
- Bastón de 1,6 m: vara de madera, empuñadura de cuero (centrada en el agarre), puntera, anillo y pomo de metal.
- Zonas en COLOR_0: (0,0,0) madera, r = 1 metal, g = 1 cuero. Cada parte es una pieza cerrada (bordes nítidos).
"""
import hashlib, json, math, struct, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_objetos"
SEGS = 16
R_WOOD = 0.016
ZONES = {"madera": (0, 0, 0), "metal": (1, 0, 0), "cuero": (0, 1, 0)}
COLOR = [0.45, 0.30, 0.17]                                          # madera
MATERIALS = {"madera": "satinado"}


def knob(y0, r, steps=8):
    """Perfil de una esfera de radio r apoyada en y0 (de abajo arriba)."""
    return [(r * math.sin(a), y0 + r - r * math.cos(a)) for a in np.linspace(0, math.pi, steps + 1)]


# (zona, perfil (radio, y) de abajo arriba, del eje al eje)
PARTS = [
    ("madera", [(0, -0.55), (R_WOOD, -0.55), (R_WOOD, 1.00), (0, 1.00)]),
    ("metal", [(0, -0.60), (0.011, -0.60), (0.0175, -0.55), (0.0175, -0.52), (0, -0.52)]),        # puntera
    ("metal", [(0, 0.98), (0.019, 0.98), (0.019, 1.02), (0, 1.02)]),                              # anillo
    ("metal", knob(1.01, 0.030)),                                                                  # pomo
    ("cuero", [(0, -0.11), (0.0185, -0.11), (0.0185, 0.11), (0, 0.11)]),
]


def lathe(profile, code):
    """Cada tramo del perfil, una banda con sus vértices y su normal (bordes nítidos entre tramos)."""
    pos, nrm, col, tris = [], [], [], []
    ang = np.linspace(0, 2 * math.pi, SEGS, endpoint=False)
    ring = np.stack([np.sin(ang), np.zeros(SEGS), np.cos(ang)], 1)
    for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
        dr, dy = r1 - r0, y1 - y0
        n2 = np.array([dy, -dr]) / math.hypot(dr, dy)               # normal hacia fuera en (radio, y)
        base = len(pos)
        for r, y in ((r0, y0), (r1, y1)):
            for k in range(SEGS):
                pos.append(ring[k] * r + [0, y, 0])
                nrm.append(ring[k] * n2[0] + [0, n2[1], 0])
                col.append(list(code) + [1])
        for k in range(SEGS):
            a, b = base + k, base + (k + 1) % SEGS
            for t in ((a, b, a + SEGS), (b, b + SEGS, a + SEGS)):
                p = [pos[i] for i in t]
                if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), sum(nrm[i] for i in t)) < 0:
                    t = (t[0], t[2], t[1])                          # glTF: cara delantera en antihorario
                if np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) > 1e-12:
                    tris.append(t)
    return np.array(pos), np.array(nrm), np.array(col), np.array(tris)


def prism(outline, half, code):
    """M20c: polígono convexo (z, y) extruido ±half en X; caras planas y cerradas (hoja del hacha)."""
    pts = [np.array([x, y, z]) for x in (-half, half) for z, y in outline]
    n = len(outline)
    quads = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    centre = sum(pts) / len(pts)
    pos, nrm, tris = [], [], []
    for q in quads:
        p = [pts[i] for i in q]
        nv = np.cross(p[1] - p[0], p[2] - p[0]); nv = nv / np.linalg.norm(nv)
        if np.dot(nv, p[0] - centre) < 0:
            q = q[::-1]; p = p[::-1]; nv = -nv
        base = len(pos)
        pos += p; nrm += [nv] * len(p)
        tris += [(base, base + k, base + k + 1) for k in range(1, len(p) - 1)]
    return np.array(pos), np.array(nrm), np.array([list(code) + [1]] * len(pos)), np.array(tris)


def build(parts=None, prisms=()):
    pos, nrm, col, tris = [], [], [], []
    shapes = [lathe(profile, ZONES[zone]) for zone, profile in (parts or PARTS)]
    shapes += [prism(outline, half, ZONES[zone]) for zone, outline, half in prisms]
    for p, n, c, t in shapes:
        tris.append(t + sum(len(x) for x in pos))
        pos.append(p); nrm.append(n); col.append(c)
    return [np.concatenate(x) for x in (pos, nrm, col, tris)]


# M20c: hacha de una mano (65 cm, de y = -0,25 a 0,40) y maza (61 cm, de y = -0,18 a 0,43); agarre en el origen
AXE_PARTS = [
    ("madera", [(0, -0.25), (0.018, -0.25), (0.018, 0.40), (0, 0.40)]),
    ("cuero", [(0, -0.11), (0.0195, -0.11), (0.0195, 0.11), (0, 0.11)]),
    ("metal", [(0, -0.26), (0.022, -0.26), (0.022, -0.23), (0, -0.23)]),                           # contera
    ("metal", [(0, 0.20), (0.024, 0.20), (0.024, 0.34), (0, 0.34)]),                               # collar de la hoja
]
AXE_PRISMS = [("metal", [(0.02, 0.19), (0.13, 0.12), (0.15, 0.27), (0.12, 0.39), (0.02, 0.34)], 0.007)]
MACE_PARTS = [
    ("madera", [(0, -0.18), (0.017, -0.18), (0.017, 0.30), (0, 0.30)]),
    ("cuero", [(0, -0.11), (0.0185, -0.11), (0.0185, 0.11), (0, 0.11)]),
    ("metal", knob(-0.215, 0.035)),                                                                # pomo
    ("metal", [(0, 0.26), (0.026, 0.26), (0.026, 0.30), (0, 0.30)]),                               # collar
    ("metal", [(0, 0.30), (0.03, 0.30), (0.05, 0.34), (0.05, 0.38), (0.03, 0.42), (0, 0.43)]),      # cabeza facetada
]
OBJECTS = [("baston", "Bastón", None, ()), ("hacha", "Hacha", AXE_PARTS, AXE_PRISMS), ("maza", "Maza", MACE_PARTS, ())]


def write_glb(path, pos, nrm, col, tris, name, color):
    blob = bytearray(); views = []; accs = []

    def add(arr, ctype, kind, target, minmax=False):
        arr = np.ascontiguousarray(arr)
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, "target": target})
        blob.extend(arr.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr), "type": kind}
        if minmax:
            a["min"] = arr.min(0).tolist(); a["max"] = arr.max(0).tolist()
        accs.append(a)
        return len(accs) - 1

    attrs = {"POSITION": add(pos.astype(np.float32), 5126, "VEC3", 34962, True),
             "NORMAL": add(nrm.astype(np.float32), 5126, "VEC3", 34962),
             "COLOR_0": add(col.astype(np.float32), 5126, "VEC4", 34962)}
    ind = add(tris.astype(np.uint32).ravel(), 5125, "SCALAR", 34963)
    doc = {"asset": {"version": "2.0", "generator": "GameMolde generar_objetos.py"},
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


def card(pid, nombre, sha, color, hueso):
    return {"id": pid, "nombre": nombre, "archivo": pid + ".glb", "sha256": sha,
            "tipo": "accesorio", "ranura": "accesorio", "especies": ["humana"], "colores": ["principal"],
            "color": color, "sigue_al_cuerpo": False, "fisica": [], "miniatura": "",
            "anclaje": {"hueso": hueso, "transform": [0, 0, 0, 0, 0, 0, 1, 1]}}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    cards = []
    for pid, name, parts, prisms in OBJECTS:
        pos, nrm, col, tris = build(parts, prisms)
        sha = write_glb(OUT / (pid + ".glb"), pos, nrm, col, tris, pid, COLOR)
        print("MEDIDA %s: %d vértices, %d triángulos, de y=%.2f a %.2f, %.3f MB" % (
            pid, len(pos), len(tris), pos[:, 1].min(), pos[:, 1].max(), (OUT / (pid + ".glb")).stat().st_size / 1e6))
        cards.append(card(pid, name, sha, COLOR, "socket_hand_r"))
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_objetos", "nombre": "Objetos (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(HERE.parent / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de la pieza
    zonas_pack.poner(pack, OUT, {k: v for k, v in ZONES.items()}, MATERIALS)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
