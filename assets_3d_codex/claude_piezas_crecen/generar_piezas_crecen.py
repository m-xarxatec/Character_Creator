"""Piezas que crecen (M33): una muestra de cuernos, púas, placas y cristales, sin plano (formas genéricas).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_piezas_crecen.py   (numpy y scipy)
Escribe godot/packs/claude_piezas_crecen/: cuatro piezas rígidas (100 % un hueso, como las colas), cada una con su
«categoria» (cuernos, puas, placas, cristales; herramientas/categorias_piezas.py), que en el editor da el deslizador
«Largo» (categorias.json). Todas salen de un punto del cuerpo y se abren en abanico: el eje del Largo es de la raíz a la
media de sus vértices. Los cuernos y las placas, en pareja (izquierda y derecha: el eje es el vertical).
Medidas en metros. Base hundida 1,5 cm en el cuerpo. Zona única (0,0,0).
M47b: los .glb salen sin formas; su traslación por forma va en «rigida» de cada ficha (herramientas/rigida_pack.py).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_sudadera", "claude_traje", "claude_colas"):
    sys.path.insert(0, str(HERE.parent / d))
import generar_sudadera as sud
import generar_traje as tr
import generar_colas as colas
import rigida_pack  # M47b (generar_colas ya puso herramientas/ en sys.path)

OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_piezas_crecen"
P0 = sud.P0
SINK = 0.015
ZONES = {"principal": (0, 0, 0, 1)}
SIDES = 8
# Perfiles: radio (fracción del máximo) a lo largo de s ∈ [0, 1]
CONE = lambda s: (1 - s) ** 0.9 * 0.97 + 0.03
CRYSTAL = lambda s: 1.0 if s < 0.7 else max(0.03, 1 - (s - 0.7) / 0.3)


def unit(x):
    x = np.asarray(x, float)
    return x / np.linalg.norm(x)


def prong(root, d, length, r0, profile, bend=0.0, aspect=1.0, rings=12, sides=SIDES):
    """Un tubo que sale de root hacia d (arranca SINK dentro), con curva hacia -Z y sección elíptica (aspect = ancho/fondo)."""
    d = unit(d)
    e1 = unit(np.cross(d, [1, 0, 0] if abs(d[0]) < 0.9 else [0, 1, 0]))      # fondo
    e2 = np.cross(d, e1)                                                       # ancho
    s = np.linspace(0, 1, rings)
    centers = root[None] - d[None] * SINK + np.outer(s * (length + SINK), d) + np.outer(bend * s ** 2 * length, [0, 0, -1.0])
    ang = np.linspace(0, 2 * math.pi, sides, endpoint=False)
    r = np.array([r0 * profile(x) for x in s])
    ring = centers[:, None] + r[:, None, None] * (np.cos(ang)[None, :, None] * e1 * 1.0 + np.sin(ang)[None, :, None] * e2 * aspect)
    v = np.vstack([ring.reshape(-1, 3), centers[0], centers[-1]])
    return v, colas.tube_faces(v, centers, rings, sides)


def surface(x, y, z_sign):
    """Punto de la piel más cercano a (x, y) por detrás (z_sign = -1) o por delante (+1)."""
    near = np.where((np.abs(P0[:, 0] - x) < 0.03) & (np.abs(P0[:, 1] - y) < 0.03) & (P0[:, 2] * z_sign > 0))[0]
    return P0[near[np.argmax(P0[near, 2] * z_sign)]]


def pieces():
    out = {}
    # Cuernos: pareja en la frente, hacia arriba y afuera, curvados hacia atrás.
    parts = []
    for sx in (1, -1):
        top = P0[(np.abs(P0[:, 0] - sx * 0.06) < 0.02) & (P0[:, 2] > 0.0) & (P0[:, 1] > 1.55)]
        root = top[np.argmax(top[:, 1])]
        parts.append(prong(root, [sx * 0.45, 1, -0.1], 0.18, 0.022, CONE, bend=0.5))
    out["cuernos_muestra"] = ("Cuernos de muestra", "Head", [0.85, 0.82, 0.72], parts)
    # Púas: abanico de cinco en la nuca, hacia atrás y arriba.
    root = surface(0.0, 1.45, -1)
    parts = [prong(root + [0.02 * k, 0.012 * abs(k), 0], [0.35 * k, 1.0, -0.6 - 0.1 * abs(k)], 0.14 - 0.02 * abs(k), 0.012, CONE)
             for k in (-2, -1, 0, 1, 2)]
    out["puas_muestra"] = ("Púas de muestra", "UpperChest", [0.30, 0.28, 0.27], parts)
    # Placas: pareja de láminas sobre los hombros, planas (cuatro veces más anchas que gruesas), hacia arriba y afuera.
    parts = []
    for sx in (1, -1):
        sh = P0[(np.abs(P0[:, 0] - sx * 0.17) < 0.02) & (np.abs(P0[:, 2]) < 0.04) & (P0[:, 1] > 1.35)]
        root = sh[np.argmax(sh[:, 1])]
        parts.append(prong(root, [sx * 0.5, 1, 0], 0.16, 0.03, lambda s: (1 - s) ** 0.6 * 0.97 + 0.03, aspect=4.0, sides=6))
    out["placas_muestra"] = ("Placas de muestra", "UpperChest", [0.55, 0.57, 0.62], parts)
    # Cristales: racimo de cinco prismas hexagonales con punta, en la espalda baja.
    root = surface(0.0, 1.15, -1)
    parts = [prong(root + [0.025 * k, 0, 0], [0.5 * k, 0.8, -1.0], 0.11 + 0.025 * (2 - abs(k)), 0.016, CRYSTAL, sides=6, rings=14)
             for k in (-2, -1, 0, 1, 2)]
    out["cristales_muestra"] = ("Cristales de muestra", "Spine", [0.45, 0.75, 0.85], parts)
    return out


def write(pid, bone, parts):
    v = np.vstack([p[0] for p in parts])
    f, base = [], 0
    for pv, pf in parts:
        f.append(pf + base)
        base += len(pv)
    f = np.concatenate(f)
    to_rig = np.array([tr.RIG_JN.index(n) if n in tr.RIG_JN else -1 for n in sud.JN])
    jr = np.zeros((len(v), 4), int); jr[:, 0] = to_rig[sud.JN.index(bone)]
    weights = np.zeros((len(v), 4)); weights[:, 0] = 1
    near = cKDTree(P0).query(v.mean(0))[1]
    targets = {}
    for name, d in sud.B["targets"].items():          # rígida: se mueve entera con el punto de la piel más cercano
        moved = d[near]
        if np.linalg.norm(moved) >= 0.008:
            targets[name] = np.tile(moved, (len(v), 1)).astype(np.float32)
    zc = np.tile(ZONES["principal"], (len(v), 1))
    rigid = rigida_pack.separar(v, targets)           # M47b: en la ficha, no en el .glb
    path = OUT / (pid + ".glb")
    sha = tr.write_glb(path, v, sud.vertex_normals(v, f), f, jr, weights, {}, pid, zc)
    print("MEDIDA %s: %d vértices, %d triángulos, %d formas rígidas, %.1f KB, y %.2f a %.2f" % (
        pid, len(v), len(f), len(rigid), path.stat().st_size / 1e3, v[:, 1].min(), v[:, 1].max()))
    return sha, rigid


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    cards = []
    for pid, (name, bone, color, parts) in pieces().items():
        sha, rigid = write(pid, bone, parts)
        cards.append(tr.card(pid, name, sha, color, "accesorio", "accesorio"))
        cards[-1]["rigida"] = rigid
    pack = {"formato": "gamemolde-pack", "version": 2, "id": "claude_piezas_crecen", "nombre": "Piezas que crecen (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack
    zonas_pack.poner(pack, OUT, ZONES, {"principal": "piedra"})
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
