# SPDX-License-Identifier: GPL-3.0-or-later
"""Pruebas del paso 1.2 (y 9.3: huesos de ojos y mandibula). Uso: blender -b -P pruebas/fase_1/probar_rig_y_prenda.py"""
import os
import sys

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import generar_cuerpo as gc  # noqa: E402
from poner_rig import add_rig, bone_weights  # noqa: E402
from prenda_base import paint_base_garment  # noqa: E402

BODIES = ("neutro", "mujer_baja", "hombre_alto_fuerte", "robusto_mayor", "delgada_estilizada")
failures = []


def check(name, condition, detail=""):
    print(("  bien  " if condition else "  FALLO ") + name, detail)
    if not condition:
        failures.append(name)


def skin_vertices(mesh):
    body = mesh.vertex_groups["body"].index
    return [v for v in mesh.data.vertices if any(g.group == body for g in v.groups)]


def garment_values(mesh):
    return [round(c.color[0], 4) for c in mesh.data.color_attributes["garment"].data]


reference = None
for body in BODIES:
    print(body)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = gc.create_body(gc.load_spec(os.path.join(ROOT, "pruebas", "fase_1", "cuerpos", body + ".json")))
    add_rig(mesh)
    paint_base_garment(mesh)
    rig = mesh.parent
    height = gc.measure(mesh)["height"]
    skin = skin_vertices(mesh)

    check("56 huesos (53 del rig + LeftEye, RightEye y Jaw, paso 9.3)", len(rig.data.bones) == 56, str(len(rig.data.bones)))
    head_top = (rig.matrix_world @ rig.data.bones["head"].tail_local).z
    check("la cabeza del rig queda dentro del cuerpo", 0.85 * height < head_top <= height * 1.01, f"{head_top:.3f} de {height:.3f}")
    foot = (rig.matrix_world @ rig.data.bones["ball_l"].head_local).z
    check("el pie del rig queda junto al suelo", 0 <= foot < 0.06, f"{foot:.3f}")
    face = {name: rig.matrix_world @ rig.data.bones[name].head_local for name in ("LeftEye", "RightEye", "Jaw")}
    head = rig.matrix_world @ rig.data.bones["head"].head_local
    # M6 / D67: Jaw ahora tiene pesos (lo detalla probar_mandibula.py); los ojos siguen sin pesos.
    check("9.3 + M6/D67: ojos y mandibula, hijos de la cabeza y de deformacion; ojos sin pesos, Jaw con pesos",
          all(rig.data.bones[n].parent.name == "head" and rig.data.bones[n].use_deform for n in face)
          and not any(n in mesh.vertex_groups for n in ("LeftEye", "RightEye"))
          and "Jaw" in mesh.vertex_groups and any(bone_weights(mesh, v).get("Jaw", 0) > 0 for v in skin))
    check("9.3: ojos simetricos (x opuesta, misma altura y fondo; < 1 mm)", abs(face["LeftEye"].x + face["RightEye"].x) < 0.001
          and abs(face["LeftEye"].z - face["RightEye"].z) < 0.001 and abs(face["LeftEye"].y - face["RightEye"].y) < 0.001,
          f"{face['LeftEye'][:]} / {face['RightEye'][:]}")
    check("9.3: ojo izquierdo en +X, ojos por encima de la mandibula y la mandibula en el centro",
          face["LeftEye"].x > 0.01 and face["LeftEye"].z > face["Jaw"].z and abs(face["Jaw"].x) < 0.001)
    print("  MEDIDA ojos y mandibula sobre la base de la cabeza: %.1f / %.1f mm"
          % ((face["LeftEye"].z - head.z) * 1000, (face["Jaw"].z - head.z) * 1000))

    counts = [len(bone_weights(mesh, v)) for v in skin]
    check("cada vertice de piel tiene de 1 a 4 huesos", min(counts) >= 1 and max(counts) <= 4, f"min {min(counts)}, max {max(counts)}")
    worst = max(abs(sum(bone_weights(mesh, v).values()) - 1.0) for v in skin)
    check("los pesos suman 1", worst < 1e-4, f"peor desvio {worst:.6f}")

    values = garment_values(mesh)
    painted = [v for v in skin if values[v.index] >= 0.5]
    check("hay prenda pintada, y no cubre todo", 0.04 < len(painted) / len(skin) < 0.3, f"{len(painted)} de {len(skin)}")
    limbs = ("head", "neck_01", "hand_l", "hand_r", "lowerarm_l", "lowerarm_r", "calf_l", "calf_r", "foot_l", "foot_r")
    stray = [v.index for v in painted if max(bone_weights(mesh, v).items(), key=lambda kv: kv[1])[0] in limbs]
    check("nada pintado en cabeza, antebrazos, manos, pantorrillas ni pies", not stray, str(len(stray)))
    left = sum(1 for v in painted if v.co.x > 0.001)
    right = sum(1 for v in painted if v.co.x < -0.001)
    check("la prenda es simetrica", abs(left - right) <= 2, f"{left} / {right}")
    if reference is None:
        reference = values
    drift = max(abs(a - b) for a, b in zip(values, reference))
    check("la prenda es igual a la del cuerpo neutro", drift < 0.01, f"mayor diferencia {drift:.5f}")

print("RESULTADO:", "TODO BIEN" if not failures else f"{len(failures)} FALLOS: {failures}")
sys.exit(1 if failures else 0)
