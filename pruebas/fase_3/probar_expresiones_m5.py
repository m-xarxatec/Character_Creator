# SPDX-License-Identifier: GPL-3.0-or-later
"""M5: expresiones y visemas rehechas (ficha ruta/pasos/M5_expresiones.md).

Mide las formas que calcula blender/expresiones.py ahora (y comprueba que cuerpo.glb lleva esas mismas: datos al dia),
sobre la cara anime y las formas de ojo de cuerpo.glb:
- cada una mueve algo (MEDIDA en mm); las visemas abren la boca y «aa» es la que mas; las cejas siguen a angry, sad y
  surprised (MEDIDA de la banda de ojos.json);
- 0 cruces y 0 invertidos nuevos en la piel de la cabeza (la bolsa y el lazo de los ojos, que al parpadear se cierran en
  una raja, aparte: MEDIDA) con cada una a 1, con nariz_anime y en las combinaciones (cada emocion + cada visema;
  parpadeo + cada visema y cada emocion salvo happy, que en VRM tapa el parpadeo: MEDIDA). El parpadeo solo deja unos
  pocos triangulos de esquina invertidos (BLINK_INVERTED, MEDIDA): lo combinado no puede sumar mas;
- en los 10 extremos de Ojos de M7, con sus correcciones: las emociones y visemas, como mucho EXTREME_DEFECTS; el
  parpadeo cierra (hueco <= MAX_GAP_MM) y deja como mucho BLINK_EXTREME_DEFECTS;
- 5 cuerpos del editor + cara anime (F62: con la correccion de la cuenca, EyeFit.socket_fixes, como en el programa): MEDIDA.
Uso: (ulimit -v 4000000; timeout 900 blender -b -P pruebas/fase_3/probar_expresiones_m5.py 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Rotura (comprobada): en expresiones.py, sin «raw[loops] = 0.0» (falla parpadeo + angry: 290 cruces); en cara_anime,
LID_BETA = 0 y LID_WIDTH = 0.004 (los parpados se juntan abajo: 38 cruces y 18 invertidos); correcciones a 0 (hueco de
7,7 mm en los extremos). Las tres fallan tambien «datos al dia».
"""
import json
import os
import sys

import bpy
import numpy as np
from mathutils import kdtree
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import cara_anime as ca  # noqa: E402
import exportar_datos as ed  # noqa: E402
import expresiones as ex  # noqa: E402
import formas_propias as fp  # noqa: E402
import generar_cuerpo as gc  # noqa: E402
import poner_rig  # noqa: E402
from exportar_glb import rename_to_humanoid  # noqa: E402
from limpiar_malla import clean_mesh  # noqa: E402

FOLDER = os.path.join(ROOT, "godot", "datos", "humana")
EMOTIONS = ["happy", "angry", "sad", "surprised"]
VISEMES = ["aa", "ih", "ou", "ee", "oh"]
EYES = ("eye_size", "eye_spacing", "eye_position", "eye_tall", "eye_corner")
MIN_MOVE_MM = 2.0  # PROVISIONAL (M5): lo minimo que mueve cada expresion; medido 5,4 (sad, surprised, ou) a 19,9 mm (aa)
MIN_OPEN_MM = 8.0  # PROVISIONAL (M5): labios separados con cada visema; medido 8,6 (ou) a 20,0 mm (aa); 3,7 en reposo
MIN_BROW_MM = 2.0  # PROVISIONAL (M5): lo que se mueve la banda de la ceja con angry, sad y surprised; medido 4,1 (sad) a 8,0 (angry)
MAX_GAP_MM = 0.3  # el de probar_expresiones.gd (ficha 9.7 §1)
BLINK_INVERTED = 6  # PROVISIONAL (M5): triangulos de piel invertidos con el parpadeo (los dos ojos); medido 6 (antes 63)
EXTREME_DEFECTS = 2  # PROVISIONAL (M5): cruces + invertidos de una emocion o visema en un extremo; medido 2 (happy)
BLINK_EXTREME_DEFECTS = 30  # PROVISIONAL (M5): cruces + invertidos del parpadeo en un extremo; medido 24
MAX_SYNC_MM = 0.01  # cuerpo.glb lleva lo que calcula el codigo (redondeo de float32)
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
    """Cruces e invertidos nuevos respecto a un reposo, en la piel (piel) y en la raja del ojo (bolsa + lazo)."""

    def __init__(self, rest, tris, slit):
        self.tris, self.hidden = tris, slit[tris].all(1)
        self.cross, self.start = crossing(rest, tris), normals(rest, tris)

    def new(self, points):
        """(cruces en piel, invertidos en piel, cruces en la raja, invertidos en la raja)."""
        cross = crossing(points, self.tris) - self.cross
        inv = ((normals(points, self.tris) * self.start).sum(1) < 0) & (np.linalg.norm(self.start, axis=1) > 1e-12)
        slit_cross = sum(1 for i, j in cross if self.hidden[i] and self.hidden[j])
        return (len(cross) - slit_cross, int((inv & ~self.hidden).sum()), slit_cross, int((inv & self.hidden).sum()))


def glb_shapes(fit, names):
    """{forma: desplazamiento} de cuerpo.glb en el orden de los vertices de Blender, y el arbol glb -> Blender."""
    gltf, rest = ed._glb_parts(os.path.join(FOLDER, "cuerpo.glb"))
    data, primitive = rest[8:], gltf["meshes"][0]["primitives"][0]
    all_names = gltf["meshes"][0]["extras"]["targetNames"]
    base = ca._accessor(gltf, data, primitive["attributes"]["POSITION"]).astype(float)
    tree = kdtree.KDTree(len(base))
    for i, q in enumerate(base):
        tree.insert(q, i)
    tree.balance()
    first = np.array([tree.find(q)[1] for q in ca.to_godot(fit.points)])
    out = {n: ca.from_godot(ca._accessor(gltf, data, primitive["targets"][all_names.index(n)]["POSITION"]).astype(float)[first])
           for n in names if n in all_names}
    return out, base, all_names


def build(spec):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = gc.create_body(gc.validate_spec(dict({"version": gc.FORMAT_VERSION}, **spec)))
    poner_rig.add_rig(mesh)
    clean_mesh(mesh)
    rename_to_humanoid(mesh)
    return mesh


def brow_move(fit, base, delta):
    """Mayor movimiento (mm) de la fila media de la banda de la ceja izquierda (ojos.json)."""
    with open(os.path.join(FOLDER, "ojos.json"), encoding="utf-8") as file:
        band = json.load(file)["l"]["ceja"]
    g = ca.to_godot(fit.points)
    tree = kdtree.KDTree(len(g))
    for i, q in enumerate(g):
        tree.insert(q, i)
    tree.balance()
    ids = np.array([[tree.find(base[i])[1] for i in row] for row in band["ids"]])
    uv = np.array(band["uv"])
    middle = np.abs(uv[:, 1] - uv[:, 1].max() / 2.0) < 1e-3
    moved = (delta[ids] * np.array(band["bary"])[..., None]).sum(1)
    return float(np.linalg.norm(moved[middle], axis=1).max()) * 1000


def lips_open(fit, points):
    border = fit.mouth[1]
    mid = [v for v in border if abs(fit.anime[v, 0]) < 0.003]
    up, low = max(mid, key=lambda v: fit.anime[v, 2]), min(mid, key=lambda v: fit.anime[v, 2])
    return float(points[up, 2] - points[low, 2]) * 1000


def gap(fit, points):
    worst = 0.0
    for side in (None, fit.mirror):
        loop = np.array(fit.left.loop) if side is None else side[np.array(fit.left.loop)]
        p = points[loop]
        a, b = p[ca.LOWER_ARC][:-1], p[ca.LOWER_ARC][1:]
        for k in ca.UPPER_ARC[1:-1]:
            t = np.clip(((p[k] - a) * (b - a)).sum(1) / ((b - a) ** 2).sum(1), 0.0, 1.0)
            worst = max(worst, float(np.linalg.norm(a + t[:, None] * (b - a) - p[k], axis=1).min()))
    return worst * 1000


def main():
    basemesh = build({})
    fit = ca.EyeFit(basemesh)
    eye_names = [f"{e}_{d}" for e in EYES for d in ("decr", "incr")]
    shapes, base, glb_names = glb_shapes(fit, list(ca.PRESET_FACE) + ["nariz_anime"] + eye_names + ex.shape_names()
                                         + list(ex.BLINK_FIXES))
    anime = fit.points + sum(shapes[n] for n in ca.PRESET_FACE)
    made = {n[len(ex.PREFIX):]: d for n, (d, _) in ex.expression_shapes(basemesh, fit, {n: (shapes[n], None) for n in eye_names
                                                                                         + list(ex.BLINK_FIXES)}).items()}
    wanted = ex.shape_names()
    check("cuerpo.glb lleva las %d formas expr_* de expresiones.json" % len(wanted), [n for n in glb_names if n.startswith(ex.PREFIX)] == wanted)
    sync = max((float(np.abs(shapes[ex.PREFIX + n] - d).max()) * 1000 for n, d in made.items() if ex.PREFIX + n in shapes), default=np.inf)
    check("cuerpo.glb lleva lo que calcula el codigo (datos al dia)", sync <= MAX_SYNC_MM, "%.4f mm" % sync)
    for b in ex.BLINKS:  # F81: en la cara anime, el parpadeo lleva su correccion de cuenca_plana (pesa 1)
        made[b] = made[b] + sum(made[f"{b}*{f}"] for f in ca.PRESET_FACE if f in ex.BLINK_FIXES)

    slit = np.zeros(len(anime), bool)
    for ids in (fit.left.loop, fit.left.inner):
        slit[ids] = slit[fit.mirror[ids]] = True
    head = fit.head
    counter = Counter(anime, head, slit)
    faces = {n: made[n] for n in EMOTIONS + VISEMES}
    faces["blink"] = made["blinkLeft"] + made["blinkRight"]

    for name, delta in list(faces.items()) + [("blinkLeft", made["blinkLeft"])]:
        move = float(np.linalg.norm(delta, axis=1).max()) * 1000
        print("MEDIDA %s: mueve hasta %.1f mm" % (name, move))
        check("%s: mueve algo (>= %.0f mm)" % (name, MIN_MOVE_MM), move >= MIN_MOVE_MM, "%.1f mm" % move)
    opens = {v: lips_open(fit, anime + faces[v]) for v in VISEMES}
    print("MEDIDA labios separados (mm): reposo %.1f, %s" % (lips_open(fit, anime), {v: round(o, 1) for v, o in opens.items()}))
    check("las visemas abren la boca (>= %.0f mm) y «aa» es la que mas" % MIN_OPEN_MM,
          min(opens.values()) >= MIN_OPEN_MM and max(opens, key=opens.get) == "aa", str({v: round(o, 1) for v, o in opens.items()}))
    brows = {e: brow_move(fit, base, faces[e]) for e in ("angry", "sad", "surprised")}
    print("MEDIDA la ceja se mueve (mm): %s" % {e: round(b, 1) for e, b in brows.items()})
    check("la ceja sigue a angry, sad y surprised (>= %.0f mm)" % MIN_BROW_MM, min(brows.values()) >= MIN_BROW_MM)
    check("blinkLeft es el reflejo de blinkRight", np.abs(made["blinkLeft"] - made["blinkRight"][fit.mirror] * ca.FLIP).max() < 1e-6)

    blink = counter.new(anime + faces["blink"])
    print("MEDIDA parpadeo: piel %d cruces y %d invertidos; raja del ojo %d cruces y %d invertidos; hueco %.3f mm"
          % (blink + (gap(fit, anime + faces["blink"]),)))
    check("el parpadeo cierra (hueco <= %.1f mm)" % MAX_GAP_MM, gap(fit, anime + faces["blink"]) <= MAX_GAP_MM)
    check("parpadeo: 0 cruces y como mucho %d invertidos en la piel" % BLINK_INVERTED, blink[0] == 0 and blink[1] <= BLINK_INVERTED, str(blink[:2]))
    for label, rest in (("anime", anime), ("anime + nariz_anime", anime + shapes["nariz_anime"])):
        c = counter if rest is anime else Counter(rest, head, slit)
        bad = {n: c.new(rest + d)[:2] for n, d in faces.items() if n != "blink"}
        bad = {n: r for n, r in bad.items() if r != (0, 0)}
        check("%s: cada emocion y visema, 0 cruces y 0 invertidos en la piel" % label, not bad, str(bad))
    pairs = {f"{e}+{v}": faces[e] + faces[v] for e in EMOTIONS for v in VISEMES}
    bad = {n: r for n, r in ((n, counter.new(anime + d)[:2]) for n, d in pairs.items()) if r != (0, 0)}
    check("cada emocion + cada visema: 0 cruces y 0 invertidos en la piel", not bad, str(bad))
    with_blink = {n: counter.new(anime + faces["blink"] + faces[n])[:2] for n in EMOTIONS + VISEMES}
    print("MEDIDA parpadeo + happy (en VRM, happy tapa el parpadeo: overrideBlink): %s" % (with_blink.pop("happy"),))
    bad = {n: r for n, r in with_blink.items() if r[0] > blink[0] or r[1] > blink[1]}
    check("parpadeo + las demas: nada mas que el parpadeo solo", not bad, str(bad))
    others = {f"{a}+{b}": counter.new(anime + faces[a] + faces[b])[:2] for i, a in enumerate(EMOTIONS) for b in EMOTIONS[i + 1:]}
    print("MEDIDA dos emociones juntas (no se piden): %s" % {n: r for n, r in others.items() if r != (0, 0)})

    worst_gap, extreme_bad, blink_bad = 0.0, {}, {}
    for eye in eye_names:
        rest = anime + shapes[eye]
        c = Counter(rest, head, slit)
        fixed = {n: made[n] + made.get(f"{n}*{eye}", 0.0) for n in EMOTIONS + VISEMES + ["blinkLeft", "blinkRight"]}
        for n in EMOTIONS + VISEMES:
            r = sum(c.new(rest + fixed[n])[:2])
            if r:
                extreme_bad[f"{eye}:{n}"] = r
        shut = rest + fixed["blinkLeft"] + fixed["blinkRight"]
        worst_gap = max(worst_gap, gap(fit, shut))
        blink_bad[eye] = sum(c.new(shut)[:2])
    print("MEDIDA extremos de Ojos: emociones y visemas con defectos %s; parpadeo %s; hueco max %.3f mm"
          % (extreme_bad or "ninguno", blink_bad, worst_gap))
    check("extremos: cada emocion y visema, como mucho %d defectos" % EXTREME_DEFECTS,
          max(extreme_bad.values(), default=0) <= EXTREME_DEFECTS, str(extreme_bad))
    check("extremos: el parpadeo cierra (hueco <= %.1f mm, con sus correcciones)" % MAX_GAP_MM, worst_gap <= MAX_GAP_MM, "%.3f mm" % worst_gap)
    check("extremos: el parpadeo deja como mucho %d defectos" % BLINK_EXTREME_DEFECTS,
          max(blink_bad.values()) <= BLINK_EXTREME_DEFECTS, str(max(blink_bad.values())))

    face = anime - fit.points
    for label, macros in BODIES.items():
        body = fp.mesh_arrays(build({"macros": macros}))[0]
        body = body + sum((d for d, _ in fit.socket_fixes({label: (body - fit.points, {})}).values()), np.zeros_like(body))  # F62
        rest = body + face
        c = Counter(rest, head, slit)
        found = {n: c.new(rest + d)[:2] for n, d in faces.items()}
        print("MEDIDA cuerpo %s + anime: %s" % (label, {n: r for n, r in found.items() if r != (0, 0)} or "ninguno"))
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
