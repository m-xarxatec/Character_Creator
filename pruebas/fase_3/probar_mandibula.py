# SPDX-License-Identifier: GPL-3.0-or-later
"""M6: la boca se abre girando Jaw (poner_rig.add_jaw_weights; ficha ruta/pasos/M6_boca_que_se_abre.md).

Comprueba: Jaw tiene pesos, max. 4 por vertice y suman 1; Head de antes = Head + Jaw de ahora (salvo los vertices
recortados a 4: MEDIDA); en el borde de los labios (linea media), Jaw ~0 arriba y ~1 abajo; girando Jaw (skinning
lineal en numpy, eje +X: la barbilla baja) con la cara anime (hasta JAW_MAX), cada forma de cara (hasta SHAPES_MAX)
y otros cuerpos (mayor de 60 anos, fuerte, baja, alto, delgada; hasta JAW_MAX): 0 cruces nuevos en la cabeza (los que
ya cruzaban en reposo no cuentan), labio superior quieto, craneo quieto y el labio inferior sigue a la mandibula.
Esos cuerpos con la cara anime: giros solo como MEDIDA (ver main). Ademas, godot/datos/humana: cuerpo.glb lleva los pesos de Jaw y articulaciones.json lo pone en joint-mouth.
F61 (ruta/pasos/F61_bolsa_boca_labio.md): en reposo, 0 triangulos cruzados en la boca (algun vertice en la zona mouth)
con la cara anime en el neutro (sola y con cada forma de cara) y en los 5 cuerpos.
F62 (ruta/pasos/F62_piel_ojo_cuerpos.md): esos cuerpos llevan la correccion de la cuenca (EyeFit.socket_fixes, como en el
programa) y en reposo, con la cara anime, la cabeza cruza como mucho EYE_REST_MAX triangulos (sin ella: baja 38, alto 24).
Uso: (ulimit -v 4000000; timeout 900 blender -b -P pruebas/fase_3/probar_mandibula.py 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Rotura: en poner_rig.add_jaw_weights, sin restar de head -> falla «Head de antes = Head + Jaw»; con FACE_JOINTS["Jaw"]
en joint-jaw (la barbilla) -> falla «los labios se separan»; con JAW_SMOOTH_STEPS = 0 -> falla «0 cruces nuevos» (papada).
F61: en cara_anime.mouth_bag, _harmonic(bag, adj) sin points -> falla «baja anime: boca: 0 cruces en reposo».
F62 (comprobada): socket_fixes que devuelve {} -> falla «ojo: cruces en reposo» en baja (38) y alto (24).
"""
import json
import math
import os
import sys

import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import cara_anime as ca  # noqa: E402
import exportar_datos as ed  # noqa: E402
import formas_propias as fp  # noqa: E402
import generar_cuerpo as gc  # noqa: E402
import poner_rig  # noqa: E402
from exportar_glb import rename_to_humanoid  # noqa: E402
from limpiar_malla import clean_mesh  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

FOLDER = os.path.join(ROOT, "godot", "datos", "humana")
JAW_MAX = 30.0  # PROVISIONAL (M6): «Mandibula: abrir» de rom.json; medido: 0 cruces nuevos a 30 (anime y 4 cuerpos), 8 a 35
SHAPES_MAX = 20.0  # PROVISIONAL (M6): hasta aqui, 0 cruces con cada forma de cara; medido: nariz_anime, 2 a 25 y 12 a 30
ANGLES = (10.0, 20.0, 25.0, JAW_MAX)
UPPER_MAX = 0.03  # PROVISIONAL (M6): peso de Jaw en el borde del labio de arriba (linea media)
LOWER_MIN = 0.8  # PROVISIONAL (M6): peso de Jaw en el borde del labio de abajo (linea media); medido 0,85
UPPER_MOVE_MM = 1.0  # PROVISIONAL (M6): lo que puede moverse el labio de arriba a JAW_MAX
FOLLOW = 0.8  # PROVISIONAL (M6), medido x0,85: el labio de abajo se mueve al menos esto de lo que se mueve la mandibula rigida
OPEN_MIN_MM = 30.0  # PROVISIONAL (M6): lo que se separan los labios a JAW_MAX; medido 33,8 (baja) a 52,4 mm (alto)
MIDLINE = 0.003  # metros: «linea media» de los labios
CROWN = 0.02  # metros: el «craneo» empieza 2 cm por encima del centro de los ojos (las cejas)
EYE_REST_MAX = 6  # PROVISIONAL (F62): medido 0 en mayor, fuerte, alto y delgada; 6 en baja (4 pares en la esquina de dentro;
# la Altura de MakeHuman, que el editor no usa: alli la altura es la escala de Root). Sin la correccion: baja 38, alto 24
OTHERS = {"mayor": {"macros": {"age": 0.77}},  # 60 anos (D42)
          "fuerte": {"macros": {"weight": 1.0, "muscle": 1.0}}, "baja": {"macros": {"height": 0.0}},
          "alto": {"macros": {"height": 1.0, "gender": 1.0}}, "delgada": {"macros": {"weight": 0.0, "gender": 0.0}}}
failures = []


def check(name, condition, detail=""):
    print(("  bien  " if condition else "  FALLO ") + name, detail)
    if not condition:
        failures.append(name)


def crossed(points, tris):
    """Triangulos que cortan a otro sin compartir vertice (como probar_boca.py, pero el conjunto)."""
    tree = BVHTree.FromPolygons([tuple(p) for p in points], [tuple(int(i) for i in t) for t in tris], all_triangles=True)
    found = set()
    for i, j in tree.overlap(tree):
        if i < j and not set(tris[i].tolist()) & set(tris[j].tolist()):
            found.update((i, j))
    return found


def check_mouth(label, state, tris, in_mouth):
    """F61: en reposo, 0 triangulos cruzados en la boca."""
    count = sum(1 for t in crossed(state, tris) if in_mouth[t])
    check("%s: boca: 0 cruces en reposo" % label, count == 0, str(count))


def check_eye_rest(label, state, tris):
    """F62: en reposo, como mucho EYE_REST_MAX triangulos cruzados en la cabeza (la boca ya es 0, F61)."""
    count = len(crossed(state, tris))
    print("MEDIDA %s: %d triangulos cruzados en reposo" % (label, count))
    check("%s: ojo: cruces en reposo (%d o menos)" % (label, EYE_REST_MAX), count <= EYE_REST_MAX, str(count))


def with_socket_fix(fit, points):
    """F62: el cuerpo con la correccion de la cuenca, como en el programa (socket_fixes es lineal: vale el cuerpo entero)."""
    return points + sum((d for d, _ in fit.socket_fixes({"cuerpo": (points - fit.points, {})}).values()), np.zeros_like(points))


def normals(points, tris):
    a, b, c = points[tris[:, 0]], points[tris[:, 1]], points[tris[:, 2]]
    return np.cross(b - a, c - a)


def group_weights(mesh, name):
    index = mesh.vertex_groups[name].index if name in mesh.vertex_groups else -1
    return np.array([sum(g.weight for g in v.groups if g.group == index) for v in mesh.data.vertices])


def all_weights(mesh):
    """{vertice: {hueso: peso}} solo de huesos del rig con peso > 0."""
    return [poner_rig.bone_weights(mesh, v) for v in mesh.data.vertices]


def pivot(mesh):
    rig = mesh.parent
    return np.array(rig.matrix_world @ rig.data.bones["Jaw"].head_local)


def turn(points, jaw, center, degrees):
    """Skinning lineal con solo Jaw girado degrees sobre +X (ejes de Blender: la barbilla, en -Y, baja)."""
    a = math.radians(degrees)
    rot = np.array(((1.0, 0.0, 0.0), (0.0, math.cos(a), -math.sin(a)), (0.0, math.sin(a), math.cos(a))))
    moved = (points - center) @ rot.T + center
    return points + jaw[:, None] * (moved - points)


def lips(points, bag_border):
    """(labio de arriba, labio de abajo): el punto mas alto y el mas bajo del borde de la bolsa en la linea media."""
    mid = [int(v) for v in bag_border if abs(points[v, 0]) < MIDLINE]
    return max(mid, key=lambda v: points[v, 2]), min(mid, key=lambda v: points[v, 2])


def build(spec, jaw=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = poner_rig.add_jaw_weights
    if not jaw:
        poner_rig.add_jaw_weights = lambda mesh: 0
    try:
        mesh = gc.create_body(gc.validate_spec(dict({"version": gc.FORMAT_VERSION}, **spec)))
        poner_rig.add_rig(mesh)
    finally:
        poner_rig.add_jaw_weights = original
    clean_mesh(mesh)
    rename_to_humanoid(mesh)
    return mesh


def check_weights(mesh, old):
    weights = all_weights(mesh)
    jaw = group_weights(mesh, "Jaw")
    check("Jaw tiene pesos", (jaw > 0).sum() > 100, "%d vertices" % (jaw > 0).sum())
    counts = [len(w) for w in weights]
    check("max. 4 huesos por vertice", max(counts) <= 4, str(max(counts)))
    worst = max(abs(sum(w.values()) - 1.0) for w in weights if w)
    check("los pesos suman 1", worst < 1e-4, "peor %.6f" % worst)
    cut = [i for i, (a, b) in enumerate(zip(old, weights)) if set(b) - {"Jaw"} != set(a) and set(a)]
    keep = np.ones(len(weights), bool)
    keep[cut] = False
    head_old = np.array([w.get("Head", 0.0) for w in old])
    head_new = np.array([w.get("Head", 0.0) + w.get("Jaw", 0.0) for w in weights])
    diff = float(np.abs(head_old - head_new)[keep].max())
    print("MEDIDA %d vertices con Jaw; %d recortados a 4 (pierden un hueso)" % ((jaw > 0).sum(), len(cut)))
    check("Head de antes = Head + Jaw de ahora (fuera de los recortados)", diff < 1e-4, "%.6f" % diff)
    others = max((abs(w.get(b, 0.0) - o.get(b, 0.0)) for i, (w, o) in enumerate(zip(weights, old)) if keep[i]
                  for b in set(w) | set(o) if b not in ("Head", "Jaw")), default=0.0)
    check("los demas huesos no cambian (fuera de los recortados)", others < 1e-4, "%.6f" % others)
    return jaw


def check_turns(label, points, tris, jaw, center, upper, lower, crown, start_cross, limit):
    """limit: hasta cuantos grados se exigen 0 cruces nuevos (0: solo MEDIDA)."""
    if start_cross:
        print("MEDIDA %s: %d triangulos ya se cruzan en reposo (no cuentan)" % (label, len(start_cross)))
    worst_cross, worst_upper, worst_follow, worst_crown, opened = 0, 0.0, 1.0, 0.0, 0.0
    for degrees in ANGLES:
        state = turn(points, jaw, center, degrees)
        cross = len(crossed(state, tris) - start_cross)  # los que ya cruzaban en reposo no cuentan
        rigid = np.linalg.norm(turn(points[[lower]], np.ones(1), center, degrees) - points[[lower]])
        follow = float(np.linalg.norm(state[lower] - points[lower]) / rigid)
        up = float(np.linalg.norm(state[upper] - points[upper])) * 1000
        gap = float(np.linalg.norm(state[lower] - state[upper]) - np.linalg.norm(points[lower] - points[upper])) * 1000
        top = float(np.linalg.norm(state[crown] - points[crown], axis=1).max()) * 1000
        print("MEDIDA %s a %.0f grados: abre %.1f mm, labio de arriba %.2f mm, cruces nuevos %d, invertidos %d"
              % (label, degrees, gap, up, cross, int(((normals(state, tris) * normals(points, tris)).sum(1) < 0).sum())))
        worst_cross, worst_upper = max(worst_cross, cross if degrees <= limit else 0), max(worst_upper, up)
        worst_follow, worst_crown = min(worst_follow, follow), max(worst_crown, top)
        opened = gap if degrees == JAW_MAX else opened
    if limit:
        check("%s: 0 cruces nuevos hasta %.0f grados" % (label, limit), worst_cross == 0, str(worst_cross))
    check("%s: el labio de arriba se mueve menos de %.1f mm" % (label, UPPER_MOVE_MM), worst_upper < UPPER_MOVE_MM, "%.2f mm" % worst_upper)
    check("%s: el labio inferior sigue a la mandibula (x%.2f o mas)" % (label, FOLLOW), worst_follow >= FOLLOW, "x%.2f" % worst_follow)
    check("%s: a %.0f grados los labios se separan %.0f mm o mas" % (label, JAW_MAX, OPEN_MIN_MM), opened >= OPEN_MIN_MM, "%.1f mm" % opened)
    check("%s: el craneo (por encima de los ojos) no se mueve" % label, worst_crown == 0.0, "%.4f mm" % worst_crown)


def check_data(count):
    gltf, rest = ed._glb_parts(os.path.join(FOLDER, "cuerpo.glb"))
    data = rest[8:]
    primitive = gltf["meshes"][0]["primitives"][0]
    bones = [gltf["nodes"][n]["name"] for n in gltf["skins"][0]["joints"]]
    joints = ca._accessor(gltf, data, primitive["attributes"]["JOINTS_0"]).astype(int)
    weights = ca._accessor(gltf, data, primitive["attributes"]["WEIGHTS_0"]).astype(float)
    if weights.max() > 1.5:
        weights /= np.iinfo(ca._accessor(gltf, data, primitive["attributes"]["WEIGHTS_0"]).dtype).max
    jaw = ((joints == bones.index("Jaw")) & (weights > 0)).any(1)
    print("MEDIDA cuerpo.glb: %d vertices con Jaw (Blender, sin costuras: %d)" % (jaw.sum(), count))
    check("datos: cuerpo.glb lleva los pesos de Jaw", jaw.sum() >= count)
    check("datos: los pesos de cuerpo.glb suman 1", float(np.abs(weights.sum(1) - 1.0).max()) < 1e-3)
    with open(os.path.join(FOLDER, "articulaciones.json"), encoding="utf-8") as file:
        joints_json = json.load(file)["bones"]
    return np.array(joints_json["Jaw"]["head"])


def main():
    before = all_weights(build({}, jaw=False))  # antes de crear el siguiente: borra la escena
    mesh = build({})
    jaw = check_weights(mesh, before)
    fit = ca.EyeFit(mesh)
    center = pivot(mesh)
    print("MEDIDA pivote de Jaw: %s m" % np.round(center, 4).tolist())
    upper, lower = lips(fit.points, fit.mouth[1])
    check("labio de arriba: Jaw %.2f o menos" % UPPER_MAX, jaw[upper] <= UPPER_MAX, "%.3f" % jaw[upper])
    check("labio de abajo: Jaw %.2f o mas" % LOWER_MIN, jaw[lower] >= LOWER_MIN, "%.3f" % jaw[lower])
    eye_z = np.array(mesh.parent.matrix_world @ mesh.parent.data.bones["LeftEye"].head_local)[2]
    crown = np.where(fit.points[:, 2] > eye_z + CROWN)[0]
    print("MEDIDA lo mas alto con Jaw: %.1f mm sobre los ojos" % ((fit.points[jaw > 0, 2].max() - eye_z) * 1000))
    tris = fit.head
    in_mouth = np.isin(tris, fit.zones["mouth"]).any(1)
    check_mouth("anime", fit.anime, tris, in_mouth)
    check_turns("anime", fit.anime, tris, jaw, center, upper, lower, crown, crossed(fit.anime, tris), JAW_MAX)
    for name, delta in fit.shapes.items():
        if name not in ca.PRESET_FACE:
            state = fit.anime + delta
            check_mouth("anime + " + name, state, tris, in_mouth)
            check_turns("anime + " + name, state, tris, jaw, center, upper, lower, crown, crossed(state, tris), SHAPES_MAX)
    anime = fit.anime - fit.points  # como en Godot: la cara anime del neutro sumada a cada cuerpo
    for label, spec in OTHERS.items():
        body = build(spec)  # Godot usa los pesos del neutro (cuerpo.glb) y el pivote de articulaciones.json
        points = fp.mesh_arrays(body)[0]
        top = np.where(points[:, 2] > np.array(body.parent.matrix_world @ body.parent.data.bones["LeftEye"].head_local)[2] + CROWN)[0]
        check_turns(label, points, tris, jaw, pivot(body), upper, lower, top, crossed(points, tris), JAW_MAX)
        # Con la cara anime, los giros solo son MEDIDA; la boca (F61) y el ojo (F62) en reposo, los labios y el craneo,
        # si se comprueban. F62: el cuerpo, con la correccion de la cuenca (como en el programa).
        state = with_socket_fix(fit, points) + anime
        check_mouth(label + " anime", state, tris, in_mouth)
        check_eye_rest(label + " anime", state, tris)
        check_turns(label + " anime", state, tris, jaw, pivot(body), upper, lower, top, crossed(state, tris), 0)
    head = check_data(int((jaw > 0).sum()))
    wanted = ca.to_godot(center)
    check("datos: Jaw en joint-mouth en articulaciones.json (< 0,1 mm)", float(np.linalg.norm(head - wanted)) < 1e-4,
          "%s / %s" % (np.round(head, 4).tolist(), np.round(wanted, 4).tolist()))
    print("RESULTADO:", "TODO BIEN" if not failures else "%d FALLOS" % len(failures))


try:
    main()
except Exception as error:  # noqa: BLE001
    import traceback
    traceback.print_exc()
    failures.append(str(error))
    print("  FALLO", error)
    print("RESULTADO: 1 FALLOS")
sys.exit(1 if failures else 0)
