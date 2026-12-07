# SPDX-License-Identifier: GPL-3.0-or-later
"""Pone el rig "Game engine" de MPFB y deja los pesos listos para juegos.

Paso 9.3: el rig Game engine no trae los ojos ni la mandibula del perfil humanoide de Godot. add_face_bones los anade
(LeftEye, RightEye y Jaw, hijos de la cabeza y de deformacion; los ojos, sin pesos) en el centro de los cubos de articulacion de
MakeHuman (FACE_JOINTS): como esos cubos siguen a los targets, los huesos se mueven con las formas igual que los demas.
M6: Jaw gira en joint-mouth (donde MakeHuman pone su mandibula; joint-jaw es la punta de la barbilla) y lleva los pesos
de mandibula del rig default de MakeHuman (CC0), sacados de head (add_jaw_weights): la boca se abre girando Jaw.
Por debajo de la barbilla el reparto se alisa (JAW_SMOOTH_STEPS): sin eso, la papada se cruza al abrir mas de 25 grados.
"""
import json
import os

import bpy
import numpy as np
from bl_ext.blender_org.mpfb.services import HumanService, LocationService
from mathutils import Vector

RIG_NAME = "game_engine"
MAX_INFLUENCES = 4
CROSS_MIN_X = 0.05  # metros: mas lejos del centro, un vertice no lleva pesos de huesos del otro lado
# Paso 9.3: hueso -> (grupo del cubo de articulacion de MakeHuman, direccion de la cola en ejes de Blender). NO VERIFICADO
# que los grupos se llamen asi en esta version: si falta alguno, add_face_bones para y lista los «joint-*» que hay.
FACE_JOINTS = {"LeftEye": ("joint-l-eye", (0.0, -1.0, 0.0)), "RightEye": ("joint-r-eye", (0.0, -1.0, 0.0)),
               "Jaw": ("joint-mouth", (0.0, -0.8, -0.6))}  # M6: antes joint-jaw (la barbilla)
FACE_PARENT = "head"  # nombre del rig Game engine (rename_to_humanoid lo cambia a Head despues)
FACE_BONE_LENGTH = 0.02  # metros
JAW_SOURCE = ("default", "jaw")  # M6: rig de MPFB y hueso cuyos pesos (con los de sus hijos) pasan a Jaw
_jaw_source = None  # {vertice: peso}, leido una vez
CHIN_JOINT = "joint-jaw"  # M6: cubo de la punta de la barbilla; por debajo se alisa el reparto
JAW_SMOOTH_STEPS = 30  # M6: pasadas de media con los vecinos (medido: 0 cruces hasta 35 grados con age 1; 10 no basta)


def add_rig(basemesh):
    """Crea el esqueleto ajustado al cuerpo y devuelve el objeto armature."""
    HumanService.add_builtin_rig(basemesh, RIG_NAME, import_weights=True)
    add_face_bones(basemesh)  # paso 9.3
    remove_cross_weights(basemesh)
    limit_weights(basemesh)
    if add_jaw_weights(basemesh):  # M6: sobre los pesos ya limpios; luego, otra vez a 4 los que pasen
        limit_weights(basemesh)
    return basemesh.parent


def add_face_bones(basemesh):
    """Paso 9.3: LeftEye, RightEye y Jaw (FACE_JOINTS), hijos de la cabeza y de deformacion (los ojos, sin pesos: son
    capas con shader; Jaw los recibe en add_jaw_weights, M6).
    Van al final de los huesos del rig: los indices de los de antes no cambian."""
    rig = basemesh.parent
    coords = _mixed_coords(basemesh)
    centers = {bone: joint_center(basemesh, coords, group) for bone, (group, _) in FACE_JOINTS.items()}
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    to_rig = rig.matrix_world.inverted()
    for bone, (_, tail) in FACE_JOINTS.items():
        edit = rig.data.edit_bones.new(bone)
        edit.head = to_rig @ centers[bone]
        edit.tail = edit.head + Vector(tail).normalized() * FACE_BONE_LENGTH
        edit.parent, edit.use_deform = rig.data.edit_bones[FACE_PARENT], True
    bpy.ops.object.mode_set(mode="OBJECT")


def joint_center(basemesh, coords, group):
    """Centro (en el mundo) del cubo de articulacion group con las formas mezcladas (coords = _mixed_coords)."""
    if group not in basemesh.vertex_groups:
        joints = sorted(g.name for g in basemesh.vertex_groups if g.name.startswith("joint-"))
        raise ValueError("Paso 9.3: no esta el grupo %s; grupos de articulacion: %s" % (group, ", ".join(joints)))
    index = basemesh.vertex_groups[group].index
    world = basemesh.matrix_world
    points = [world @ coords[v.index] for v in basemesh.data.vertices if any(g.group == index and g.weight > 0 for g in v.groups)]
    if not points:
        raise ValueError("Paso 9.3: el grupo %s no tiene vertices" % group)
    return sum(points, Vector()) / len(points)


def jaw_source():
    """M6: {vertice de la malla de MakeHuman: peso} de JAW_SOURCE y sus descendientes (labio inferior, lengua), de 0 a 1."""
    global _jaw_source
    if _jaw_source is None:
        folder = os.path.join(LocationService.get_mpfb_data("rigs"), "standard")
        with open(os.path.join(folder, "rig.%s.json" % JAW_SOURCE[0]), encoding="utf-8") as file:
            parents = {name: bone.get("parent") for name, bone in json.load(file).items()}
        with open(os.path.join(folder, "weights.%s.json" % JAW_SOURCE[0]), encoding="utf-8") as file:
            weights = json.load(file)["weights"]
        bones = {JAW_SOURCE[1]}
        while True:
            more = {name for name, parent in parents.items() if parent in bones} - bones
            if not more:
                break
            bones |= more
        _jaw_source = {}
        for bone in bones:
            for vertex, weight in weights.get(bone, []):
                _jaw_source[vertex] = min(1.0, _jaw_source.get(vertex, 0.0) + weight)
    return _jaw_source


def jaw_shares(basemesh):
    """M6: parte de head que pasa a Jaw en cada vertice: la de jaw_source() (0 sin head), y en la piel por debajo de
    la barbilla (CHIN_JOINT), la media de sus vecinos de piel JAW_SMOOTH_STEPS veces (el resto queda fijo)."""
    vertices = basemesh.data.vertices
    head = basemesh.vertex_groups[FACE_PARENT].index
    body = basemesh.vertex_groups["body"].index
    source = jaw_source()
    count = len(vertices)
    share = np.array([source.get(i, 0.0) for i in range(count)])
    has_head = np.array([any(g.group == head and g.weight > 0 for g in v.groups) for v in vertices])
    skin = np.array([any(g.group == body for g in v.groups) for v in vertices])
    share[~has_head] = 0.0
    coords = _mixed_coords(basemesh)
    world = basemesh.matrix_world
    z = np.array([(world @ c).z for c in coords])
    free = skin & has_head & (z < joint_center(basemesh, coords, CHIN_JOINT).z)
    edges = np.array([e.vertices[:] for e in basemesh.data.edges])
    edges = edges[skin[edges].all(1)]
    ends = np.concatenate((edges, edges[:, ::-1]))
    degree = np.bincount(ends[:, 0], minlength=count)
    for _ in range(JAW_SMOOTH_STEPS):
        total = np.bincount(ends[:, 0], weights=share[ends[:, 1]], minlength=count)
        share = np.where(free & (degree > 0), total / np.maximum(degree, 1), share)
    return share


def add_jaw_weights(basemesh):
    """M6: Jaw = w * head y head = head - Jaw (w = jaw_shares()): solo se reparte lo que era de la cabeza, asi la suma
    no cambia y el cuello y lo demas tampoco. Va tras limit_weights: si el vertice ya tiene 4 huesos y Jaw seria el
    menor, no se toca; si no, el limite de despues quita el menor de los otros.
    Devuelve cuantos vertices pesan a Jaw."""
    head = basemesh.vertex_groups[FACE_PARENT]
    jaw = basemesh.vertex_groups.get("Jaw") or basemesh.vertex_groups.new(name="Jaw")
    count = 0
    for vertex, w in enumerate(jaw_shares(basemesh)):
        if w <= 0.0:
            continue
        bones = bone_weights(basemesh, basemesh.data.vertices[vertex])
        rest = bones.get(FACE_PARENT, 0.0)
        share = rest * w
        if len(bones) >= MAX_INFLUENCES and share <= min(bones.values()):
            continue  # limit_weights quitaria Jaw y repartiria su parte entre los demas: no se toca
        if share > 0.0:
            jaw.add([vertex], share, "REPLACE")
            if share >= rest - 1e-6:
                head.remove([vertex])  # un peso 0 contaria como hueso al limitar a 4
            else:
                head.add([vertex], share, "SUBTRACT")
            count += 1
    return count


def _mixed_coords(basemesh):
    """Posicion de cada vertice con las shape keys mezcladas (MPFB pone los targets como shape keys), como sample()
    de exportar_datos.py; sin shape keys, la de la malla."""
    if basemesh.data.shape_keys is None:
        return [v.co.copy() for v in basemesh.data.vertices]
    key = basemesh.shape_key_add(name="_mezcla_huesos_cara", from_mix=True)
    coords = [d.co.copy() for d in key.data]
    basemesh.shape_key_remove(key)
    return coords


def cross_weights(basemesh, vertex):
    """{grupo: peso} de huesos del lado contrario (sufijo _l en +X, _r en -X) si el vertice esta a mas de CROSS_MIN_X."""
    if abs(vertex.co.x) <= CROSS_MIN_X:
        return {}
    other = "_r" if vertex.co.x > 0 else "_l"
    return {name: w for name, w in bone_weights(basemesh, vertex).items() if name.endswith(other)}


def remove_cross_weights(basemesh):
    """Quita los pesos del lado contrario lejos del centro (vienen asi de MakeHuman). Devuelve cuantos quito."""
    removed = 0
    for vertex in basemesh.data.vertices:
        for name in cross_weights(basemesh, vertex):
            basemesh.vertex_groups[name].remove([vertex.index])
            removed += 1
    return removed


def limit_weights(basemesh):
    """Maximo 4 huesos por vertice y que sumen 1 (regla de CLAUDE.md, seccion 6)."""
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = basemesh
    basemesh.select_set(True)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="BONE_DEFORM", limit=MAX_INFLUENCES)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="BONE_DEFORM", lock_active=False)


def bone_weights(basemesh, vertex):
    """{hueso: peso} de un vertice, solo huesos del rig y pesos mayores que 0."""
    bones = basemesh.parent.data.bones
    groups = basemesh.vertex_groups
    return {groups[g.group].name: g.weight for g in vertex.groups if g.weight > 0 and groups[g.group].name in bones}
