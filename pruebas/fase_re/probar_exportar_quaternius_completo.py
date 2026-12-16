# SPDX-License-Identifier: GPL-3.0-or-later
"""F116 (ruta/pasos/F116_exportar_quaternius.md): blender/exportar_quaternius.py sin --texturas, a una carpeta temporal.

Uso: (ulimit -v 4000000; timeout 1500 blender -b --disable-autoexec \
     -P pruebas/fase_re/probar_exportar_quaternius_completo.py \
     2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Necesita recursos_externos/QU01_quaternius_ubc/extraido (si no está, FALLO). Tarda unos 8 minutos.
Comprueba: el exportador termina y escribe pack.json y los 5 .glb, con los mismos vértices que los de
godot/packs/quaternius/; todas las formas, en la piel (las medidas de MakeHuman y las de eh.skin_shapes: cara,
propias, cuenca_plana*, expr_*), son las de cuerpo.glb (hasta DELTA_TOL); cada .glb lleva, en el orden de cuerpo.glb,
las formas que lo mueven según cuerpo.glb
(ligado de hair_shapes con las formas leídas del .glb; margen ×2 alrededor de MIN_DELTA).
Rotura (comprobada): skin_shapes como antes de F116 (sin socket_fixes ni expression_shapes) -> KeyError
'cuenca_plana*gender_decr' -> falla «el exportador termina»; sin corregir las de ojo en measured -> fallan «formas en
la piel = las de cuerpo.glb» y «hair_buns/hair_long: lleva las formas que lo mueven» (faltan eye_tall_incr…).
"""
import os
import sys
import tempfile

import numpy as np
from mathutils.kdtree import KDTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import bpy  # noqa: E402
import cara_anime as ca  # noqa: E402
import exportar_datos as ed  # noqa: E402
import exportar_helpers as eh  # noqa: E402
import exportar_quaternius as eq  # noqa: E402

DATA = os.path.join(ROOT, "godot/datos/humana")
SOURCE = os.path.join(ROOT, "recursos_externos/QU01_quaternius_ubc/extraido/Universal Base Characters[Standard]")
CURRENT = os.path.join(ROOT, "godot/packs/quaternius")
DELTA_TOL = 1e-5  # PROVISIONAL: metros; diferencia con las formas de cuerpo.glb (float32)
failures = 0
seen = {}


def check(label, ok, detail=""):
    global failures
    print(("  bien  " if ok else "  FALLO ") + label, detail)
    failures += 0 if ok else 1


def glb(path):
    """(nombres de las formas, posiciones, [desplazamientos]) del .glb, en ejes de Godot."""
    gltf, rest = ed._glb_parts(path)
    data = rest[8:]
    mesh = gltf["meshes"][0]
    primitive = mesh["primitives"][0]
    base = ca._accessor(gltf, data, primitive["attributes"]["POSITION"]).astype(float)
    targets = [ca._accessor(gltf, data, t["POSITION"]).astype(float) for t in primitive["targets"]]
    return mesh["extras"]["targetNames"], base, targets


def spy():
    """Guarda lo que calculan skin_shapes (y el cuerpo en el que lo hace) y hair_shapes."""
    skin_shapes, hair_shapes = eh.skin_shapes, eq.hair_shapes

    def skin_spy(*args):
        out = skin_shapes(*args)
        body = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
        on_skin = {name: delta[:out[1]] for name, delta in args[2].items()}  # las medidas (measured), en la piel
        on_skin.update(out[0])
        seen["skin"] = (on_skin, np.array(body.matrix_world)[:3, :3], eq.world_coords(body))
        return out

    def hair_spy(names, deltas, corners, bary):
        seen.setdefault("bind", []).append((corners, bary))
        return hair_shapes(names, deltas, corners, bary)
    eh.skin_shapes, eq.hair_shapes = skin_spy, hair_spy


def body_map(coords, base):
    """Para cada vértice de piel, un vértice de cuerpo.glb en la misma posición."""
    tree = KDTree(len(base))
    for i, q in enumerate(base):
        tree.insert(q, i)
    tree.balance()
    found = [tree.find(q) for q in ca.to_godot(coords)]
    return np.array([i for _, i, _ in found]), max(d for _, _, d in found)


def main():
    if not os.path.isdir(SOURCE):
        check("está el paquete de Quaternius", False, SOURCE)
        print(f"RESULTADO: {failures} FALLOS")
        return
    spy()
    with tempfile.TemporaryDirectory() as folder:
        try:
            eq.export_hairs(DATA, folder, SOURCE)
            ok, detail = os.path.isfile(os.path.join(folder, "pack.json")), "(sin pack.json: alguna medida falló)"
        except Exception as error:  # noqa: BLE001 - la prueba informa del fallo en vez de cortarse
            ok, detail = False, repr(error)
        check("el exportador termina y escribe pack.json", ok, detail)
        if ok:
            compare(folder)
    print("RESULTADO: TODO BIEN" if failures == 0 else f"RESULTADO: {failures} FALLOS")


def compare(folder):
    names, base, targets = glb(os.path.join(DATA, "cuerpo.glb"))
    on_skin, world, coords = seen["skin"]
    index, far = body_map(coords, base)
    check("cada vértice de piel está en cuerpo.glb", far < 1e-5, f"(el más lejano a {far * 1000:.4f} mm)")
    worst, worst_name = 0.0, ""
    for name, delta in ((n, d) for n, d in on_skin.items() if n in names):  # measured trae alguna que no se exporta
        error = np.abs(ca.to_godot(delta @ world.T) - targets[names.index(name)][index]).max()
        if error > worst:
            worst, worst_name = error, name
    print(f"MEDIDA formas en la piel: {len(on_skin)}; mayor diferencia con cuerpo.glb {worst * 1000:.4f} mm",
          f"({worst_name})")
    check("formas en la piel = las de cuerpo.glb", worst <= DELTA_TOL)
    check("están todas las de cuerpo.glb", set(names) <= set(on_skin))
    for family in ("cuenca_plana*", "expr_"):
        check(f"skin_shapes da las {family}", any(n.startswith(family) for n in on_skin))
    for piece_id, (corners, bary) in zip(eq.HAIRS, seen["bind"]):
        piece, _, _ = glb(os.path.join(folder, f"{piece_id}.glb"))
        _, current_base, _ = glb(os.path.join(CURRENT, f"{piece_id}.glb"))
        _, new_base, _ = glb(os.path.join(folder, f"{piece_id}.glb"))
        check(f"{piece_id}: mismos vértices que el del pack", len(new_base) == len(current_base),
              f"({len(new_base)} y {len(current_base)})")
        order = [names.index(n) if n in names else -1 for n in piece]
        check(f"{piece_id}: formas de cuerpo.glb, en su orden", -1 not in order and order == sorted(order))
        moves = {n: np.linalg.norm((targets[i][index][corners] * bary[..., None]).sum(1), axis=1).max()
                 for i, n in enumerate(names)}
        missing = [n for n, m in moves.items() if m >= 2 * eq.MIN_DELTA and n not in piece]
        extra = [n for n in piece if moves[n] < eq.MIN_DELTA / 2]
        print(f"MEDIDA {piece_id}: {len(piece)} formas")
        check(f"{piece_id}: lleva las formas que lo mueven", not missing and not extra,
              f"(faltan {missing[:5]}, sobran {extra[:5]})")


main()
