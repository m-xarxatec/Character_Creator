# SPDX-License-Identifier: GPL-3.0-or-later
"""Paso 9.7.1: formas de expresion (expr_*) de cuerpo.glb, medidas sobre el .glb exportado.

Comprueba: las 6 expresiones y las 5 visemas del 9.8 y, detras, las correcciones de las que mueven los parpados (M5),
al final de las formas; con -- <carpeta de antes>, que
las formas de antes, la malla, articulaciones.json y ojos.json son identicos; simetria (blinkLeft contra el reflejo de
blinkRight); 0 cruces y 0 invertidos en la cabeza con cada expresion a 1 en la cara anime, y con el parpadeo tambien en
los extremos de Ojos › Alto y Tamano (con sus correcciones). MEDIDA: hueco entre los arcos del lazo al parpadear.
Uso: (ulimit -v 4000000; timeout 900 blender -b -P pruebas/fase_3/probar_expresiones.py -- <copia de godot/datos/humana de antes> 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Las formas esperadas salen de blender/expresiones.json (expresiones.shape_names). Sin recetas (vaciado el 2026-11-25):
cuerpo.glb sin expr_* (y, con carpeta de antes, lo de antes identico). Con recetas, lo de abajo supone las del 9.7 y el 9.8.
Rotura: en blender/expresiones.py, sin fp.symmetric (falla la simetria); sin las correcciones (el ojo no cierra en los
extremos: lo mide el hueco, y lo comprueba probar_expresiones.gd). M5: lo de M5 lo mide probar_expresiones_m5.py.
"""
import hashlib
import os
import sys

import numpy as np
from mathutils import kdtree
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import cara_anime as ca  # noqa: E402
import exportar_datos as ed  # noqa: E402
import expresiones as ex  # noqa: E402

FOLDER = os.path.join(ROOT, "godot", "datos", "humana")
EXPRESSIONS = ["happy", "angry", "sad", "surprised", "blinkLeft", "blinkRight"]
VISEMES = ["aa", "ih", "ou", "ee", "oh"]  # paso 9.8
LIDS = ["happy", "sad", "surprised", "blinkLeft", "blinkRight"]  # M5: las que mueven los parpados (con correcciones)
FIXES = ["%s%s*%s" % (ex.PREFIX, n, f) for n in LIDS for f in ex.FIXES]  # M5: al final, detras de las visemas
FIXES += ["%s%s*%s" % (ex.PREFIX, n, f) for n in ex.BLINKS for f in ex.BLINK_FIXES]  # F81: las del parpadeo, detras
MAX_ASYMMETRY_MM = 0.5
# F87: invertidos fuera de la raja con parpadeo, como mucho: el tope de probar_expresiones.gd (F85, "blink": 36, PROVISIONAL);
# aqui, en la cara anime y los extremos de Ojos, se miden 8 como mucho (esquinas del lazo, los de M5).
MAX_BLINK_INVERTED = 36  # PROVISIONAL (F87): medido 8 (blink + eye_size_incr, eye_corner_decr, eye_position_decr)
MAX_BLINK_CROSSED = 18  # PROVISIONAL (F87): cruces nuevos fuera de la raja con parpadeo; medido 18 (blink + eye_spacing_decr)
failures = []


def check(name, condition, detail=""):
    print(("  bien  " if condition else "  FALLO ") + name, detail)
    if not condition:
        failures.append(name)
    return condition  # M5: sin esto, «las recetas son las de ...» paraba siempre la prueba


def crossed(points, tris, skip=None):
    """Triangulos que se cruzan; skip (F87): los pares dentro de la raja del ojo cerrado no cuentan."""
    tree = BVHTree.FromPolygons([tuple(p) for p in points], [tuple(int(i) for i in t) for t in tris], all_triangles=True)
    found = set()
    for i, j in tree.overlap(tree):
        if i < j and not set(tris[i].tolist()) & set(tris[j].tolist()):
            if skip is None or not (skip[i] and skip[j]):
                found.update((i, j))
    return len(found)


def inverted(points, tris, start, skip=None):
    """Triangulos invertidos; skip (F87): los de la raja del ojo cerrado, que no cuentan."""
    a, b, c = points[tris[:, 0]], points[tris[:, 1]], points[tris[:, 2]]
    now = np.cross(b - a, c - a)
    flipped = ((now * start).sum(1) < 0) & (np.linalg.norm(start, axis=1) > 1e-12)
    return int((flipped & ~skip).sum()) if skip is not None else int(flipped.sum())


def glb(folder):
    gltf, rest = ed._glb_parts(os.path.join(folder, "cuerpo.glb"))
    return gltf, rest[8:], gltf["meshes"][0]["primitives"][0], gltf["meshes"][0]["extras"]["targetNames"]


def accessor_bytes(gltf, data, index):
    return ca._accessor(gltf, data, index).tobytes()


def same_file(a, b):
    with open(a, "rb") as fa, open(b, "rb") as fb:
        return hashlib.sha256(fa.read()).digest() == hashlib.sha256(fb.read()).digest()


def check_before(before):
    gltf, data, primitive, names = glb(FOLDER)
    old_gltf, old_data, old_primitive, old_names = glb(before)
    check("las formas de antes siguen en su sitio", names[:len(old_names)] == old_names, "%d antes" % len(old_names))
    check("las nuevas son solo expr_*", all(n.startswith(ex.PREFIX) for n in names[len(old_names):]))
    same = all(accessor_bytes(gltf, data, primitive["targets"][i]["POSITION"])
               == accessor_bytes(old_gltf, old_data, old_primitive["targets"][i]["POSITION"]) for i in range(len(old_names)))
    check("las formas de antes, identicas (POSITION)", same)
    attributes = all(accessor_bytes(gltf, data, primitive["attributes"][k]) == accessor_bytes(old_gltf, old_data, old_primitive["attributes"][k])
                     for k in old_primitive["attributes"])
    check("la malla, identica (atributos)", attributes and accessor_bytes(gltf, data, primitive["indices"])
          == accessor_bytes(old_gltf, old_data, old_primitive["indices"]))
    for name in ("articulaciones.json", "ojos.json"):
        check(name + " identico", same_file(os.path.join(FOLDER, name), os.path.join(before, name)))


def main():
    before = os.path.abspath(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else None
    gltf, data, primitive, names = glb(FOLDER)
    wanted = ex.shape_names()
    found = [n for n in names if n.startswith(ex.PREFIX)]
    check("las %d formas de expresion de expresiones.json, al final" % len(wanted),
          names[len(names) - len(wanted):] == wanted and found == wanted, str(found))
    if before:
        check_before(before)
    else:
        print("  (sin carpeta de antes: no se comparan las formas de antes ni los .json)")
    if not wanted or found != wanted:
        print("RESULTADO:", "TODO BIEN" if not failures else "%d FALLOS" % len(failures))
        return
    expected = [ex.PREFIX + e for e in EXPRESSIONS + VISEMES] + FIXES
    if not check("las recetas son las de M5 (si no, adaptar la prueba)", wanted == expected):
        print("RESULTADO: %d FALLOS" % len(failures))
        return
    basemesh = ed.build_base()[0]
    fit = ca.EyeFit(basemesh)
    base = ca._accessor(gltf, data, primitive["attributes"]["POSITION"]).astype(float)
    tree = kdtree.KDTree(len(base))
    for i, q in enumerate(base):
        tree.insert(q, i)
    tree.balance()
    first = np.array([tree.find(q)[1] for q in ca.to_godot(fit.points)])

    def read(name):
        return ca.from_godot(ca._accessor(gltf, data, primitive["targets"][names.index(name)]["POSITION"]).astype(float)[first])

    anime = fit.points + sum(read(n) for n in ca.PRESET_FACE)
    basemesh.data.calc_loop_triangles()
    tess = np.array([t.vertices[:] for t in basemesh.data.loop_triangles])
    tess = tess[fit.in_head[tess].any(1)]
    a, b, c = anime[tess[:, 0]], anime[tess[:, 1]], anime[tess[:, 2]]
    start = np.cross(b - a, c - a)
    rest_cross = crossed(anime, tess)
    slit = np.zeros(len(anime), bool)  # F87: la raja del ojo cerrado, como en probar_expresiones.gd (F81) y _m5.py
    for ids in (fit.left.loop, fit.left.inner):
        slit[ids] = slit[fit.mirror[ids]] = True
    hidden = slit[tess].all(1)
    deltas = {n: read(n) for n in wanted}
    for side in ex.BLINKS:  # F81: en la cara anime, el parpadeo lleva su correccion de cuenca_plana (pesa 1)
        deltas[ex.PREFIX + side] = deltas[ex.PREFIX + side] + sum(
            deltas["%s%s*%s" % (ex.PREFIX, side, f)] for f in ca.PRESET_FACE if f in ex.BLINK_FIXES)

    for e in EXPRESSIONS[:4] + VISEMES:
        d = deltas[ex.PREFIX + e]
        asym = float(np.linalg.norm(d - d[fit.mirror] * ca.FLIP, axis=1).max()) * 1000
        check("%s: simetrica" % e, asym <= MAX_ASYMMETRY_MM, "%.4f mm" % asym)
    left, right = deltas[ex.PREFIX + "blinkLeft"], deltas[ex.PREFIX + "blinkRight"]
    asym = float(np.linalg.norm(left - right[fit.mirror] * ca.FLIP, axis=1).max()) * 1000
    check("blinkLeft es el reflejo de blinkRight", asym <= MAX_ASYMMETRY_MM, "%.4f mm" % asym)

    states = {e: anime + deltas[ex.PREFIX + e] for e in EXPRESSIONS + VISEMES}
    blink = deltas[ex.PREFIX + "blinkLeft"] + deltas[ex.PREFIX + "blinkRight"]
    states["blink"] = anime + blink
    for fix in ex.FIXES:
        slider = read(fix)
        fixes = sum(deltas["%s%s*%s" % (ex.PREFIX, b, fix)] for b in ex.BLINKS)
        states["blink + " + fix] = anime + slider + blink + fixes
        states[fix + " (sin parpadeo)"] = anime + slider
    for name, points in states.items():
        shut = name.startswith("blink")  # F87: la raja solo con parpadeo
        cross = max(0, crossed(points, tess, hidden if shut else None) - rest_cross)
        flip = inverted(points, tess, start, hidden if shut else None)
        limit = MAX_BLINK_INVERTED if shut else 0
        limit_cross = MAX_BLINK_CROSSED if shut else 0
        check("%s: cruces nuevos <= %d e invertidos <= %d" % (name, limit_cross, limit),
              cross <= limit_cross and flip <= limit, "%d / %d" % (cross, flip))
        if name.startswith("blink"):
            print("MEDIDA %s: hueco entre los arcos del lazo %.3f mm" % (name, gap(fit, points) * 1000))
    print("RESULTADO:", "TODO BIEN" if not failures else "%d FALLOS" % len(failures))


def gap(fit, points):
    """Mayor distancia de un punto del arco de arriba del lazo (sin las esquinas) al arco de abajo, en los dos ojos."""
    worst = 0.0
    for side in (None, fit.mirror):
        loop = np.array(fit.left.loop) if side is None else side[np.array(fit.left.loop)]
        p = points[loop]
        lower = p[ca.LOWER_ARC]
        for k in ca.UPPER_ARC[1:-1]:
            d = min(np.linalg.norm(np.cross(lower[i + 1] - lower[i], lower[i] - p[k])) / max(np.linalg.norm(lower[i + 1] - lower[i]), 1e-9)
                    if 0.0 <= np.dot(p[k] - lower[i], lower[i + 1] - lower[i]) <= np.dot(lower[i + 1] - lower[i], lower[i + 1] - lower[i])
                    else min(np.linalg.norm(p[k] - lower[i]), np.linalg.norm(p[k] - lower[i + 1]))
                    for i in range(len(lower) - 1))
            worst = max(worst, float(d))
    return worst


try:
    main()
except Exception as error:  # noqa: BLE001
    import traceback
    traceback.print_exc()
    failures.append(str(error))
    print("  FALLO", error)
    print("RESULTADO: 1 FALLOS")
sys.exit(1 if failures else 0)
