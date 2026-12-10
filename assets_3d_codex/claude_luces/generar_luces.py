"""M39: tres piezas que dan luz, una de muestra de cada (sin plano: formas sencillas y genéricas).

Uso:  python generar_luces.py
Escribe godot/packs/claude_luces/: antorcha, linterna y orbe, accesorios rígidos en socket_hand_r (agarre en el origen, largo
por +Y, como claude_objetos). La luz NO va en el .glb: la da su «categoria» (godot/addons/creador/agarres.json «luces»,
PieceLight): antorcha = omni que parpadea; linterna = foco hacia +Y; orbe = omni azul.
Zonas en COLOR_0: (0,0,0) madera, r = 1 metal, g = 1 cuero, b = 1 luz (llama, cristal, esfera). Cada parte es una pieza cerrada.
"""
import json, math, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_objetos"))
sys.path.insert(0, str(HERE.parent / "herramientas"))
from generar_objetos import write_glb, card, lathe, knob            # noqa: E402

OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_luces"
ZONES = {"madera": (0, 0, 0), "metal": (1, 0, 0), "cuero": (0, 1, 0), "luz": (0, 0, 1)}
COLOR = [0.45, 0.30, 0.17]
GRIS = [0.75, 0.76, 0.78]                                                    # F88: color de linterna y orbe (su zona 0 es el metal)
MATERIALS = {"madera": "satinado"}

# (zona, perfil (radio, y) de abajo arriba)
TORCH = [
    ("madera", [(0, -0.25), (0.017, -0.25), (0.017, 0.30), (0, 0.30)]),
    ("cuero", [(0, -0.11), (0.0185, -0.11), (0.0185, 0.11), (0, 0.11)]),
    ("metal", [(0, 0.26), (0.03, 0.26), (0.05, 0.34), (0.05, 0.36), (0, 0.36)]),                  # cuenco
    ("luz", [(0, 0.34), (0.04, 0.34), (0.045, 0.40), (0.02, 0.46), (0, 0.48)]),                   # llama
]
LAMP = [
    ("metal", [(0, -0.10), (0.022, -0.10), (0.022, 0.14), (0, 0.14)]),                             # cuerpo
    ("cuero", [(0, -0.08), (0.0235, -0.08), (0.0235, 0.08), (0, 0.08)]),                           # agarre
    ("metal", [(0, 0.14), (0.035, 0.14), (0.045, 0.20), (0, 0.20)]),                               # cabeza
    ("luz", [(0, 0.20), (0.043, 0.20), (0.043, 0.205), (0, 0.205)]),                               # cristal
]
ORB = [
    ("metal", [(0, -0.09), (0.02, -0.09), (0.03, -0.06), (0, -0.04)]),                             # peana
    ("luz", knob(-0.04, 0.05, 10)),                                                                # esfera
]
# F88: sin madera, la zona 0 (0,0,0) es el metal y el color de la pieza el del metal
METAL0 = {"metal": (0, 0, 0), "cuero": (0, 1, 0), "luz": (0, 0, 1)}
OBJECTS = [("antorcha", "Antorcha", TORCH, ZONES, COLOR), ("linterna", "Linterna", LAMP, METAL0, GRIS),
           ("orbe", "Orbe de luz", ORB, METAL0, GRIS)]


def build(parts, zones=ZONES):
    shapes = [lathe(profile, zones[zone]) for zone, profile in parts]
    out, offset = [[], [], [], []], 0
    for p, n, c, t in shapes:
        for k, v in enumerate((p, n, c, t + offset)):
            out[k].append(v)
        offset += len(p)
    return [np.concatenate(x) for x in out]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    cards = []
    for pid, name, parts, zones, color in OBJECTS:
        pos, nrm, col, tris = build(parts, zones)
        sha = write_glb(OUT / (pid + ".glb"), pos, nrm, col, tris, pid, color)
        print("MEDIDA %s: %d vértices, %d triángulos, de y=%.2f a %.2f, %.3f MB" % (
            pid, len(pos), len(tris), pos[:, 1].min(), pos[:, 1].max(), (OUT / (pid + ".glb")).stat().st_size / 1e6))
        cards.append(card(pid, name, sha, color, "socket_hand_r"))
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_luces", "nombre": "Luces (muestra)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    import zonas_pack                                                        # MZ.3: «zonas» de la pieza
    zonas_pack.poner(pack, OUT, {p: z for p, _, _, z, _ in OBJECTS}, MATERIALS)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
