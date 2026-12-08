# SPDX-License-Identifier: GPL-3.0-or-later
"""M7: ojos mas extremos (ficha ruta/pasos/M7_ojos_extremos.md), medido sobre el cuerpo.glb exportado.

Comprueba: el recorrido de los 4 extremos pedidos (Tamano, Alto bajado, Inclinacion y Separacion; MEDIDA); con Alto
bajado, el centro de la bolsa no se mueve en vertical (los parpados tapan el ojo, no lo aplastan); en cada extremo la
bolsa queda dentro del lazo; 0 cruces y 0 invertidos nuevos en la cabeza en cada extremo y 0 cruces en cada pareja
(sus invertidos, MEDIDA), con la cara anime (tambien con nariz_anime); con 5 cuerpos del editor (F62: con la correccion
de la cuenca, EyeFit.socket_fixes, como en el programa), 0 cruces en reposo y los extremos solo MEDIDA; el parpadeo propio
(cara_anime.EyeFit.blink_delta, el de M5) cierra en cada extremo; el iris de eye_style.gd llega a IRIS_MAX.
Uso: (ulimit -v 4000000; timeout 900 blender -b -P pruebas/fase_3/probar_ojos_extremos.py 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Sobre otra carpeta de datos: ... -P pruebas/fase_3/probar_ojos_extremos.py -- <carpeta de la especie>
Rotura: con los datos de antes de M7 (-- <copia>) fallan los 5 recorridos y «el centro no se aplasta» (0,66 mm);
blink_delta con x en horizontal (como antes) -> falla el parpadeo (2,7 mm con Inclinacion); eye_style.gd con iris_size
hasta 1,3 -> falla el iris. F62 (comprobada): socket_fixes que devuelve {} -> falla «cuerpos del editor + anime: 0 cruces en reposo» (30).
"""
import os
import re
import sys

import bpy
import numpy as np
from mathutils import kdtree
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import cara_anime as ca  # noqa: E402
import exportar_datos as ed  # noqa: E402
import formas_propias as fp  # noqa: E402
import generar_cuerpo as gc  # noqa: E402
import poner_rig  # noqa: E402
from exportar_glb import rename_to_humanoid  # noqa: E402
from limpiar_malla import clean_mesh  # noqa: E402

SIZE_MIN = 1.30  # PROVISIONAL (M7): ancho del ojo con Tamano al maximo / en reposo; medido x1,35 (antes x1,16)
TALL_MAX = 0.55  # PROVISIONAL (M7): alto del ojo con Alto al minimo / en reposo; medido x0,50 (antes x0,80)
TILT_MIN = 20.0  # PROVISIONAL (M7): grados que gira la linea entre esquinas con Inclinacion; medido 22 (antes 15)
SPREAD_MIN_MM = 4.0  # PROVISIONAL (M7): la esquina interior sale hacia fuera con Separacion; medido 4,3 (antes 3,0)
CORE = 0.3  # parte central de la abertura nueva que se mira con Alto bajado (cara_anime.LID_CORE es 0,4)
CORE_MOVE_MM = 0.01  # PROVISIONAL (M7): lo que se mueve en vertical ese centro; aplastando (antes de M7, a -0,20) 0,66 mm
BLINK_GAP_MM = 0.3  # PROVISIONAL (M7): hueco maximo entre parpados al parpadear en cada extremo; medido 0,20 (BLINK_GAP)
IRIS_MAX = 1.6  # M7: Cara y ojos > Iris > Tamano (eye_style.gd)
EYES = ("eye_size", "eye_spacing", "eye_position", "eye_tall", "eye_corner")
# Cuerpos que da el editor (Complexion, Musculo y Grasa; la edad y la altura son la escala de Root: no cambian la cara).
# Sus cruces con los extremos son solo MEDIDA: las formas de ojo se miden sobre el neutro anime (F62: 7860 sin la
# correccion de la cuenca).
BODIES = {"delgada": {"gender": 0.0, "weight": 0.0}, "gruesa": {"gender": 0.0, "weight": 1.0},
          "masculino": {"gender": 1.0}, "fuerte": {"gender": 1.0, "weight": 1.0, "muscle": 1.0},
          "flaco": {"gender": 1.0, "weight": 0.0, "muscle": 0.0}}
failures = []


def check(name, condition, detail=""):
    print(("  bien  " if condition else "  FALLO ") + name, detail)
    if not condition:
        failures.append(name)


def crossing(points, tris):
    tree = BVHTree.FromPolygons([tuple(p) for p in points], [tuple(int(i) for i in t) for t in tris], all_triangles=True)
    return {(i, j) for i, j in tree.overlap(tree) if i < j and not set(tris[i].tolist()) & set(tris[j].tolist())}


def normals(points, tris):
    a, b, c = points[tris[:, 0]], points[tris[:, 1]], points[tris[:, 2]]
    return np.cross(b - a, c - a)


class Counter:
    """Cruces e invertidos nuevos respecto a un reposo (los que ya habia no cuentan)."""

    def __init__(self, rest, sets):
        self.sets = sets
        self.rest = [(crossing(rest, t), normals(rest, t)) for t in sets]

    def new(self, points):
        total = [0, 0]
        for tris, (cross, start) in zip(self.sets, self.rest):
            total[0] += len(crossing(points, tris) - cross)
            valid = np.linalg.norm(start, axis=1) > 1e-12
            total[1] += int((((normals(points, tris) * start).sum(1) < 0) & valid).sum())
        return total


def read_glb(fit, folder):
    """{forma: desplazamiento} de cuerpo.glb en el orden de los vertices de Blender."""
    gltf, rest = ed._glb_parts(os.path.join(folder, "cuerpo.glb"))
    data, primitive = rest[8:], gltf["meshes"][0]["primitives"][0]
    names = gltf["meshes"][0]["extras"]["targetNames"]
    base = ca._accessor(gltf, data, primitive["attributes"]["POSITION"]).astype(float)
    tree = kdtree.KDTree(len(base))
    for i, q in enumerate(base):
        tree.insert(q, i)
    tree.balance()
    first = np.array([tree.find(q)[1] for q in ca.to_godot(fit.points)])
    wanted = list(ca.PRESET_FACE) + ["nariz_anime"] + [f"{e}_{d}" for e in EYES for d in ("decr", "incr")]
    return {n: ca.from_godot(ca._accessor(gltf, data, primitive["targets"][names.index(n)]["POSITION"]).astype(float)[first])
            for n in wanted}


def eye_plane(fit, points):
    """(lazo, bolsa) del ojo izquierdo en el plano del ojo (u, v), metros."""
    g = ca.to_godot(points)
    c, u, v, _ = fit.left.frame(g)
    flat = lambda ids: np.column_stack(((g[ids] - c) @ u, (g[ids] - c) @ v))
    return flat(np.array(fit.left.loop)), flat(np.array(fit.left.inner))


def outside(loop, pts):
    """Cuantos puntos quedan fuera del poligono loop (2D)."""
    x, y = pts[:, 0][:, None], pts[:, 1][:, None]
    a, b = loop, np.roll(loop, -1, axis=0)
    hit = ((a[:, 1] > y) != (b[:, 1] > y)) & (x < (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / (b[:, 1] - a[:, 1] + 1e-30) + a[:, 0])
    return int((hit.sum(1) % 2 == 0).sum())


def check_reach(fit, anime, deltas):
    g0 = ca.to_godot(anime[fit.left.loop])
    width0, height0 = np.ptp(g0[:, 0]), np.ptp(g0[:, 1])
    corners = lambda g: np.degrees(np.arctan2(g[20, 1] - g[0, 1], abs(g[20, 0] - g[0, 0])))  # esquinas de eye_data
    g = ca.to_godot((anime + deltas["eye_size_incr"])[fit.left.loop])
    ratio = np.ptp(g[:, 0]) / width0
    print("MEDIDA Tamano al maximo: ancho x%.2f (%.1f mm)" % (ratio, np.ptp(g[:, 0]) * 1000))
    check("Tamano: el ojo crece x%.2f o mas" % SIZE_MIN, ratio >= SIZE_MIN, "x%.2f" % ratio)
    g = ca.to_godot((anime + deltas["eye_tall_decr"])[fit.left.loop])
    ratio = np.ptp(g[:, 1]) / height0
    print("MEDIDA Alto al minimo: alto x%.2f (%.1f mm)" % (ratio, np.ptp(g[:, 1]) * 1000))
    check("Alto: el ojo se cierra hasta x%.2f o menos" % TALL_MAX, ratio <= TALL_MAX, "x%.2f" % ratio)
    for name in ("eye_corner_incr", "eye_corner_decr"):
        turn = abs(corners(ca.to_godot((anime + deltas[name])[fit.left.loop])) - corners(g0))
        print("MEDIDA %s: la linea entre esquinas gira %.1f grados" % (name, turn))
        check("%s: gira %.0f grados o mas" % (name, TILT_MIN), turn >= TILT_MIN, "%.1f" % turn)
    g = ca.to_godot((anime + deltas["eye_spacing_incr"])[fit.left.loop])
    spread = (g[:, 0].min() - g0[:, 0].min()) * 1000
    print("MEDIDA Separacion al maximo: la esquina interior sale %.1f mm" % spread)
    check("Separacion: sale %.1f mm o mas" % SPREAD_MIN_MM, spread >= SPREAD_MIN_MM, "%.1f mm" % spread)


def check_lids(fit, anime, deltas):
    """Alto bajado tapa el ojo: el centro no se mueve en vertical. Y en cada extremo, la bolsa dentro del lazo."""
    g0, g1 = ca.to_godot(anime), ca.to_godot(anime + deltas["eye_tall_decr"])
    lp = np.array(fit.left.loop)
    up0, low0 = g0[lp][ca.UPPER_ARC][:, :2], g0[lp][ca.LOWER_ARC][:, :2]
    up1, low1 = g1[lp][ca.UPPER_ARC][:, :2], g1[lp][ca.LOWER_ARC][:, :2]
    worst, seen = 0.0, 0
    for w in fit.left.inner:
        x, y = g0[w, 0], g0[w, 1]
        top, bottom = ca._line_y(up1, x), ca._line_y(low1, x)
        if np.isnan(top) or np.isnan(bottom) or np.isnan(ca._line_y(up0, x)):
            continue
        middle, half = (top + bottom) / 2.0, CORE * (top - bottom) / 2.0
        if abs(y - middle) <= half:
            seen += 1
            worst = max(worst, abs(g1[w, 1] - y) * 1000)
    print("MEDIDA Alto bajado: %d vertices en el centro; se mueven %.4f mm en vertical" % (seen, worst))
    check("Alto bajado: el centro del ojo no se aplasta", seen > 0 and worst <= CORE_MOVE_MM, "%.4f mm" % worst)
    bad = {}
    for name, delta in [("reposo", 0.0)] + list(deltas.items()):
        if name.startswith("eye_") or name == "reposo":
            loop, bag = eye_plane(fit, anime + delta)
            count = outside(loop, bag)
            if count:
                bad[name] = count
    check("en reposo y en cada extremo, la bolsa queda dentro del lazo", not bad, str(bad))


def check_crossings(label, rest, deltas, sets, measure_only=False):
    counter = Counter(rest, sets)
    eyes = {n: d for n, d in deltas.items() if n.startswith("eye_")}
    rows = {n: counter.new(rest + d) for n, d in eyes.items()}
    names = list(eyes)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            if a.rsplit("_", 1)[0] != b.rsplit("_", 1)[0]:
                rows[a + "+" + b] = counter.new(rest + eyes[a] + eyes[b])
    dirty = {n: r for n, r in rows.items() if r != [0, 0]}
    print("MEDIDA %s: %d estados (10 extremos y 40 parejas), con cruces o invertidos nuevos: %s" % (label, len(rows), dirty or "ninguno"))
    if not measure_only:
        single = {n: r for n, r in dirty.items() if "+" not in n}
        check("%s: 0 cruces y 0 invertidos nuevos en cada extremo" % label, not single, str(single))
        crossed = {n: r for n, r in dirty.items() if r[0]}
        check("%s: 0 cruces nuevos en las parejas (los invertidos, solo MEDIDA)" % label, not crossed, str(crossed))
    return sum(r[0] + r[1] for r in rows.values())


def check_blink(fit, anime, deltas, tris):
    """El parpadeo propio de M5 sobre cada extremo: el arco de arriba llega al de abajo."""
    worst, where = 0.0, ""
    lp = np.array(fit.left.loop)
    rest_blink = anime + fit.blink_delta(anime, "l")
    base = len(crossing(rest_blink, tris))
    extra = {}
    for name, delta in [("reposo", 0.0)] + [(n, d) for n, d in deltas.items() if n.startswith("eye_")]:
        state = anime + delta
        shut = state + fit.blink_delta(state, "l")
        p = ca.to_godot(shut)[lp]
        a, b = p[ca.LOWER_ARC][:-1], p[ca.LOWER_ARC][1:]
        for k in ca.UPPER_ARC[1:-1]:  # distancia de cada punto del arco de arriba al arco de abajo
            t = np.clip(((p[k] - a) * (b - a)).sum(1) / ((b - a) ** 2).sum(1), 0.0, 1.0)
            gap = float(np.linalg.norm(a + t[:, None] * (b - a) - p[k], axis=1).min())
            if gap * 1000 > worst:
                worst, where = gap * 1000, name
        extra[name] = len(crossing(shut, tris)) - base
    print("MEDIDA parpadeo: hueco maximo %.3f mm (%s); cruces frente al parpadeo en reposo (%d): %s"
          % (worst, where, base, {n: e for n, e in extra.items() if e}))
    check("el parpadeo cierra en cada extremo (hueco <= %.1f mm)" % BLINK_GAP_MM, worst <= BLINK_GAP_MM, "%.3f mm en %s" % (worst, where))


def check_iris():
    with open(os.path.join(ROOT, "godot", "addons", "creador", "eye_style.gd"), encoding="utf-8") as file:
        found = re.search(r'"iris_size": \[([\d.]+), ([\d.]+),', file.read())
    top = float(found.group(2)) if found else 0.0
    check("Cara y ojos > Iris > Tamano llega a x%.1f" % IRIS_MAX, top >= IRIS_MAX, "x%.2f" % top)


def build(spec):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = gc.create_body(gc.validate_spec(dict({"version": gc.FORMAT_VERSION}, **spec)))
    poner_rig.add_rig(mesh)
    clean_mesh(mesh)
    rename_to_humanoid(mesh)
    return mesh


def main():
    folder = os.path.abspath(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else os.path.join(ROOT, "godot", "datos", "humana")
    check_iris()
    basemesh = build({})
    fit = ca.EyeFit(basemesh)
    shapes = read_glb(fit, folder)
    anime = fit.points + sum(shapes[n] for n in ca.PRESET_FACE)
    deltas = {n: d for n, d in shapes.items() if n.startswith("eye_")}
    check_reach(fit, anime, deltas)
    check_lids(fit, anime, deltas)
    basemesh.data.calc_loop_triangles()
    tess = np.array([t.vertices[:] for t in basemesh.data.loop_triangles])
    sets = (fit.head, tess[fit.in_head[tess].any(1)])
    check_blink(fit, anime, deltas, fit.head)
    check_crossings("anime", anime, deltas, sets)
    check_crossings("anime + nariz_anime", anime + shapes["nariz_anime"], deltas, sets)
    face = anime - fit.points  # como en Godot: la cara anime del neutro sumada a cada cuerpo
    total, rest = 0, {}
    for label, macros in BODIES.items():
        body = fp.mesh_arrays(build({"macros": macros}))[0]
        body = body + sum((d for d, _ in fit.socket_fixes({label: (body - fit.points, {})}).values()), np.zeros_like(body))  # F62
        rest[label] = len(crossing(body + face, fit.head))
        total += check_crossings(label + " + anime", body + face, deltas, sets, True)
    check("cuerpos del editor + anime: 0 cruces en reposo (F62)", not any(rest.values()), str(rest))
    print("MEDIDA cuerpos: %d cruces e invertidos nuevos en total (5 cuerpos x 50 estados)" % total)
    print("RESULTADO:", "TODO BIEN" if not failures else f"{len(failures)} FALLOS")


try:
    main()
except Exception as error:  # noqa: BLE001
    import traceback
    traceback.print_exc()
    failures.append(str(error))
    print("  FALLO", error)
    print("RESULTADO: 1 FALLOS")
sys.exit(1 if failures else 0)
