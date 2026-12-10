# SPDX-License-Identifier: GPL-3.0-or-later
"""Formas de expresion (expr_*) para cuerpo.glb, con los nombres de VRM 1.0 (pasos 9.7.1 y 9.8; rehechas en M5, ficha
ruta/pasos/M5_expresiones.md).

Cada receta de blender/expresiones.json (version 2) suma:
- Unidades ARKit de faceunits01 y visemas de visemes02 (CC0, Mika Suominen; copiadas sin cambios en blender/faceunits01/
  y blender/visemes02/) con su peso. Pesos propios: no se copian expresiones de MPFB. M5: no mueven el lazo ni la bolsa
  del ojo (los parpados son solo de "parpados"); la piel de alrededor se suaviza con EyeFit.face_delta.
- "parpados": {"arriba", "abajo", "dentro"}: parpados propios (cara_anime.EyeFit.lid_delta), fraccion de la abertura que
  baja el de arriba (dentro: de mas hacia la esquina interior) y que sube el de abajo; negativos, abren.
- "mandibula": grados que gira el hueso Jaw (pesos de M6), horneados en la forma (D69: VRM no mueve huesos desde una
  expresion; en el juego la forma basta).
- "boca": {"ancho", "adelante", "comisuras"}: deformacion suave alrededor de la boca (labios y bolsa juntos, no cruzan):
  ancho, fraccion (+ ensancha); adelante, metros hacia delante (morro); comisuras, metros hacia arriba (sonrisa).
- "propio": parpadeo propio (EyeFit.blink_delta), por lados (D56): blinkLeft y blinkRight. VRM «blink» son los dos.
Simetricas (promedio con el reflejo, como formas_propias), salvo los parpadeos, que salen de un solo ojo.
Correcciones (regla del producto): cada expresion con parpados lleva expr_<nombre>*<forma de ojo> para cada forma de FIXES,
asi se cierra o se entorna igual con los ojos de M7 (achinados, grandes, inclinados, movidos). Van al final.
F81: el parpadeo lleva ademas expr_<blink>*<forma> para cada forma de BLINK_FIXES (las de la cabeza que lo abren), detras
de todas; con las que ya estan en fit.anime (cuenca_plana), la base del parpadeo es la de la cara sin ellas.
Uso (lo hace exportar_datos.export_species, con las formas de ojo ya corregidas por fit.fix_eye_shapes):
    shapes.update(expresiones.expression_shapes(basemesh, fit, shapes))
Unidades y "Left"/"Right": el lado del personaje (Left = +X, el ojo "l" de ojos.json).
"""
import json
import math
import os

import numpy as np
from bl_ext.blender_org.mpfb.services import TargetService

import formas_propias as fp
from cara_anime import PRESET_FACE

HERE = os.path.dirname(os.path.abspath(__file__))
RECIPES = os.path.join(HERE, "expresiones.json")
UNITS = (os.path.join(HERE, "faceunits01"), os.path.join(HERE, "visemes02"))  # paso 9.8: tambien las visemas
VERSION = 2  # M5: recetas con "parpados", "mandibula" y "boca"
PREFIX = "expr_"
OWN = "propio"
OWN_KEYS = ("parpados", "mandibula", "boca")
BLINKS = {"blinkLeft": "l", "blinkRight": "r"}
FIXES = tuple(f"eye_{s}_{d}" for s in ("tall", "size", "corner", "position", "spacing") for d in ("decr", "incr"))
# F81: formas (no de ojo) que cambian el parpadeo mas de 0,05 mm (medido el 2026-12-10: de 6,5 mm cuenca_plana a 0,09 mm)
BLINK_FIXES = ("cuenca_plana", "head_height_decr", "head_height_incr", "head_width_decr", "head_width_incr", "gender_decr",
               "gender_incr", "cuenca_plana*head_height_decr", "cuenca_plana*head_height_incr",
               "cuenca_plana*head_width_decr", "cuenca_plana*head_width_incr", "cuenca_plana*gender_decr",
               "cuenca_plana*gender_incr", "nariz_anime", "nose_width_incr", "muscle_decr*weight_decr",
               "gender_decr*muscle_decr*weight_decr", "gender_incr*muscle_decr*weight_decr",
               "cuenca_plana*muscle_decr*weight_decr", "cuenca_plana*gender_decr*muscle_decr*weight_decr",
               "cuenca_plana*gender_incr*muscle_decr*weight_decr", "muscle_incr*weight_incr",
               "gender_decr*muscle_incr*weight_incr", "gender_incr*muscle_incr*weight_incr")
MOUTH_REACH = 0.015  # la deformacion de la boca se apaga en 15 mm fuera de las comisuras
MOUTH_TALL = 2.0  # y en vertical, el doble de rapido (no llega a la nariz ni a la barbilla)
MOUTH_DEPTH = 0.030  # ni a lo que queda 30 mm por detras del fondo de la bolsa de la boca
MOUTH_CORNER = 0.012  # las comisuras mueven la piel hasta 12 mm alrededor


def load_recipes(path=RECIPES):
    with open(path, encoding="utf-8") as file:
        data = json.load(file)
    if data.get("version") != VERSION:
        raise ValueError("expresiones.json: version %s; este codigo lee la %d" % (data.get("version"), VERSION))
    for name, recipe in data["expresiones"].items():
        if recipe == OWN and name not in BLINKS:
            raise ValueError("expresiones.json: '%s' no puede ser \"propio\" (solo %s)" % (name, ", ".join(BLINKS)))
    return data["expresiones"]


def has_lids(recipe):
    return recipe == OWN or "parpados" in recipe


def shape_names(recipes=None):
    """Nombres expr_* de cuerpo.glb, en el orden de expression_shapes (lo usan las pruebas): las recetas y, al final,
    las correcciones de las que mueven los parpados."""
    recipes = load_recipes() if recipes is None else recipes
    return ([PREFIX + n for n in recipes] + [f"{PREFIX}{n}*{f}" for n, r in recipes.items() if has_lids(r) for f in FIXES]
            + [f"{PREFIX}{n}*{f}" for n, r in recipes.items() if r == OWN for f in BLINK_FIXES])


def unit_deltas(basemesh, names):
    """{unidad: desplazamiento de cada vertice} (espacio de la malla), cargando cada .target con MPFB en una shape key
    temporal y restandole su base. La malla queda como estaba."""
    had_keys = basemesh.data.shape_keys is not None
    out = {}
    for name in names:
        found = [os.path.join(folder, name + ".target") for folder in UNITS]
        found = [p for p in found if os.path.exists(p)]
        if not found:
            raise ValueError("Falta la unidad %s en %s" % (name, ", ".join(UNITS)))
        key_name = "_unidad_" + name
        TargetService.load_target(basemesh, found[0], weight=0.0, name=key_name)
        key = basemesh.data.shape_keys.key_blocks[key_name]
        co = np.empty(len(key.data) * 3)
        base = np.empty(len(key.data) * 3)
        key.data.foreach_get("co", co)
        key.relative_key.data.foreach_get("co", base)
        out[name] = (co - base).reshape(-1, 3)
        basemesh.shape_key_remove(key)
    if not had_keys and basemesh.data.shape_keys is not None:
        basemesh.shape_key_clear()
    return out


def expression_shapes(basemesh, fit, shapes):
    """{"expr_<nombre>": (desplazamiento, huesos quietos)}; las correcciones, al final."""
    recipes = load_recipes()
    units = unit_deltas(basemesh, sorted({u for r in recipes.values() if r != OWN for u in r if u not in OWN_KEYS}))
    world = np.array(basemesh.matrix_world)[:3, :3]
    to_local = np.linalg.inv(world)
    still = {b.name: (np.zeros(3), np.zeros(3)) for b in basemesh.parent.data.bones}
    loops = np.concatenate((fit.left.loop, fit.mirror[fit.left.loop]))
    jaw = jaw_turn(basemesh)
    out, fixes, heads = {}, {}, {}
    for name, recipe in recipes.items():
        delta = lids(fit, fit.anime, name, recipe)
        for shape in BLINK_FIXES if recipe == OWN else ():  # F81
            fix = blink_fix(fit, shapes[shape][0] @ world.T, BLINKS[name], shape in PRESET_FACE)
            heads[f"{PREFIX}{name}*{shape}"] = (fix @ to_local.T, still)
            if shape in PRESET_FACE:
                delta = delta - fix
        if recipe != OWN:
            for unit, weight in recipe.items():
                if unit not in OWN_KEYS:
                    raw = units[unit] @ world.T
                    raw[loops] = 0.0  # M5: el lazo (y con el la bolsa) solo lo mueven los parpados propios
                    delta = delta + weight * fit.face_delta(raw)
            delta = delta + jaw(fit.anime, recipe.get("mandibula", 0.0)) + mouth(fit, **recipe.get("boca", {}))
            delta = fp.symmetric(delta, fit.mirror)
        out[PREFIX + name] = (delta @ to_local.T, still)
        if has_lids(recipe):
            base = lids(fit, fit.anime, name, recipe)
            for fix in FIXES:
                state = fit.anime + shapes[fix][0] @ world.T
                fixes[f"{PREFIX}{name}*{fix}"] = ((lids(fit, state, name, recipe) - base) @ to_local.T, still)
    out.update(fixes)
    out.update(heads)
    return out


def blink_fix(fit, shape, side, in_anime):
    """F81: lo que cambia el parpadeo del ojo side al poner la forma (espacio de fit) sobre fit.anime; si ya esta en
    fit.anime (in_anime), lo que cambia al quitarla."""
    if in_anime:
        return fit.blink_delta(fit.anime, side) - fit.blink_delta(fit.anime - shape, side)
    return fit.blink_delta(fit.anime + shape, side) - fit.blink_delta(fit.anime, side)


def lids(fit, state, name, recipe):
    """Lo que mueven los parpados de la receta sobre state (espacio de fit)."""
    if recipe == OWN:
        return fit.blink_delta(state, BLINKS[name])
    lid = recipe.get("parpados")
    if not lid:
        return np.zeros_like(state)
    move = (lid.get("arriba", 0.0), lid.get("abajo", 0.0), lid.get("dentro", 0.0))
    return fit.lid_delta(state, "l", *move) + fit.lid_delta(state, "r", *move)


def jaw_turn(basemesh):
    """f(puntos, grados): desplazamiento de girar Jaw esos grados sobre +X (la barbilla baja), con sus pesos y su
    articulacion, como el skinning lineal de Godot (M6)."""
    group = basemesh.vertex_groups["Jaw"].index
    weight = np.array([sum(g.weight for g in v.groups if g.group == group) for v in basemesh.data.vertices])
    rig = basemesh.parent
    center = np.array(rig.matrix_world @ rig.data.bones["Jaw"].head_local)

    def turn(points, degrees):
        a = math.radians(degrees)
        rot = np.array(((1.0, 0.0, 0.0), (0.0, math.cos(a), -math.sin(a)), (0.0, math.sin(a), math.cos(a))))
        return weight[:, None] * ((points - center) @ rot.T + center - points)
    return turn


def mouth(fit, ancho=0.0, adelante=0.0, comisuras=0.0):
    """Ensancha (ancho > 0) o estrecha la boca, la adelanta (metros) y sube las comisuras (metros; negativo, baja), con
    labios y bolsa juntos (una deformacion suave del espacio: no cruzan). Ancho y adelante: dentro de las comisuras todo
    igual y fuera se apaga en MOUTH_REACH (en vertical, MOUTH_TALL veces antes); comisuras: alrededor de cada una, en
    MOUTH_CORNER, y se abren hacia fuera un tercio de lo que suben. Todo se apaga MOUTH_DEPTH por detras de la bolsa."""
    points = fit.anime
    if not (ancho or adelante or comisuras):
        return np.zeros_like(points)
    lips = points[fit.mouth[1]]
    center = lips.mean(0)
    half = np.abs(lips[:, 0] - center[0]).max()
    back = points[np.concatenate(fit.mouth[:2])][:, 1].max()  # el fondo de la bolsa (-Y de Blender es delante)
    keep = _fade(np.clip((points[:, 1] - back) / MOUTH_DEPTH, 0.0, 1.0)) * fit.in_head
    r = np.hypot(points[:, 0] - center[0], MOUTH_TALL * (points[:, 2] - center[2]))
    f = _fade(np.clip((r - half) / MOUTH_REACH, 0.0, 1.0)) * keep
    out = np.zeros_like(points)
    out[:, 0] = ancho * (points[:, 0] - center[0]) * f
    out[:, 1] = -adelante * f
    for side in (1.0, -1.0):
        corner = np.array((center[0] + side * half, center[2]))
        c = _fade(np.clip(np.hypot(points[:, 0] - corner[0], points[:, 2] - corner[1]) / MOUTH_CORNER, 0.0, 1.0)) * keep
        out[:, 2] += comisuras * c
        out[:, 0] += side * abs(comisuras) / 3.0 * c
    return out


def _fade(x):
    """1 en 0 y 0 en 1, suave."""
    return 1.0 - x * x * (3.0 - 2.0 * x)
