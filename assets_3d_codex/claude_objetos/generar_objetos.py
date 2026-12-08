"""M20a: objeto de prueba para los puntos de agarre (sin plano: forma sencilla y genérica).

Uso:  python generar_objetos.py
Escribe godot/packs/claude_objetos/: baston, un accesorio RÍGIDO (sigue_al_cuerpo: false) colgado de socket_hand_r;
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


def build():
    pos, nrm, col, tris = [], [], [], []
    for zone, profile in PARTS:
        p, n, c, t = lathe(profile, ZONES[zone])
        tris.append(t + sum(len(x) for x in pos))
        pos.append(p); nrm.append(n); col.append(c)
    return [np.concatenate(x) for x in (pos, nrm, col, tris)]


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
    pos, nrm, col, tris = build()
    sha = write_glb(OUT / "baston.glb", pos, nrm, col, tris, "baston", COLOR)
    print("MEDIDA baston: %d vértices, %d triángulos, de y=%.2f a %.2f, %.3f MB" % (
        len(pos), len(tris), pos[:, 1].min(), pos[:, 1].max(), (OUT / "baston.glb").stat().st_size / 1e6))
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_objetos", "nombre": "Objetos (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "",
            "piezas": [card("baston", "Bastón", sha, COLOR, "socket_hand_r")]}
    sys.path.insert(0, str(HERE.parent / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de la pieza
    zonas_pack.poner(pack, OUT, {k: v for k, v in ZONES.items()}, MATERIALS)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
