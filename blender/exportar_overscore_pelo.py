# SPDX-License-Identifier: GPL-3.0-or-later
"""Paso M65: exporta peinados CC0 de OverScore Proxy 1.5 como piezas que siguen al cuerpo, con más polígonos, grosor,
UV para la textura de mechones de Quaternius y física propia.

Uso: blender -b --disable-autoexec -P blender/exportar_overscore_pelo.py -- godot/datos/humana \
     godot/packs/overscore_pelo recursos_externos/OGA_overscore_proxy/proxy_1.5.blend [id ...]
Sin ids exporta los 16 de HAIRS. Escribe en <pack> un .glb por peinado (con su .import), la textura t_hair_1.png
(copiada de godot/packs/quaternius/) y pack.json. Si una medida se pasa de su límite, no escribe nada.
Ficha: ruta/pasos/M65_peinados_overscore.md.

Por peinado: Mirror y Catmull-Clark (LEVELS niveles; uno menos si pasa de MAX_TRIS, uno más si no llega a MIN_TRIS)
→ se lleva a nuestra cabeza con el registro del cuerpo de OverScore (exportar_overscore) → la lámina se separa CLEAR de
la piel (en su cuerpo y en el nuestro, para medir igual) → Solidify hacia fuera (su grosor, a escala; lo que aún entre
en la piel, se separa igual) → UV: U alrededor de la cabeza, V de la coronilla a la punta (los mechones de la textura
van en V) → pesos y formas del triángulo de piel más cercano (exportar_quaternius.bind), sin párpados ni brazos.
Medidas como exportar_quaternius (hueco al cuero cabelludo frente al original y % bajo la piel). Sin materiales: el
color lo pone el programa. Todo en pose A, como cuerpo.glb.
"""
import hashlib
import os
import shutil
import sys
from types import SimpleNamespace

import bmesh
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import exportar_datos as ed  # noqa: E402
import exportar_helpers as eh  # noqa: E402
import exportar_overscore as eo  # noqa: E402
import exportar_quaternius as eq  # noqa: E402

PHYSICS = {  # F12, PROVISIONAL (lo juzga el usuario): cortos casi rígidos; coletas y trenza más sueltas
    "corto": {"rigidez": 2.0, "rigidez_punta": 1.5, "arrastre": 0.6, "gravedad": 0.0},
    "medio": {"rigidez": 1.4, "rigidez_punta": 0.8, "arrastre": 0.5, "gravedad": 0.0},
    "largo": {"rigidez": 1.0, "rigidez_punta": 0.4, "arrastre": 0.4, "gravedad": 0.01},
    "coleta": {"rigidez": 0.6, "rigidez_punta": 0.2, "arrastre": 0.6, "gravedad": 0.02},
}
HAIRS = {  # id: (objeto del .blend, nombre, física)
    "os_bangs_over_eyes": ("Bangs over Eyes", "Flequillo sobre los ojos", "medio"),
    "os_curtain_bangs": ("Curtain Bangs", "Flequillo cortina", "medio"),
    "os_peekaboo_bangs": ("Peek-a-Boo Bangs", "Flequillo tapando un ojo", "medio"),
    "os_double_buns": ("Double Buns", "Dos moños", "corto"),
    "os_half_top_knot": ("Half Top Knot", "Medio recogido con moño", "largo"),
    "os_sleek_bun": ("Sleek Bun", "Moño pulido", "corto"),
    "os_high_ponytail": ("High Ponytail", "Coleta alta", "coleta"),
    "os_long_mid_ponytail": ("Long Mid Ponytail", "Coleta larga", "coleta"),
    "os_low_ponytail": ("Low Ponytail", "Coleta baja", "coleta"),
    "os_pigtails": ("Pigtails", "Coletas", "coleta"),
    "os_pixie_cut": ("Pixie Cut", "Corte pixie", "corto"),
    "os_feathered_short_cut": ("Feathered Short Cut", "Corto a capas", "medio"),
    "os_blunt_bob": ("Blunt Bob", "Melena bob recta", "medio"),
    "os_layered_straight_hair": ("Layered Straight Hair", "Largo liso a capas", "largo"),
    "os_long_wavy_hair": ("Long Wavy Hair", "Largo ondulado", "largo"),
    "os_braid": ("Braid", "Trenza", "coleta"),
}
PACK = {"formato": "gamemolde-pack", "version": 1, "id": "overscore_pelo", "nombre": "Peinados OverScore",
        "autor": "overscore_media", "licencia": "CC0-1.0",
        "origen": "https://opengameart.org/content/overscore-proxy-modular-low-poly-female-character-creation-set"}
COLOR = [0.24, 0.16, 0.12]  # el de los demás peinados
TEXTURE = "t_hair_1.png"  # de godot/packs/quaternius/ (M63): sus mechones van en vertical
LEVELS = 2  # niveles de Catmull-Clark de partida
MIN_TRIS = 800  # PROVISIONAL: por debajo, un nivel más (Quaternius: 830–3300)
MAX_TRIS = 6000  # PROVISIONAL: por encima, un nivel menos; si aun así se pasa, falla
CLEAR = 0.002  # metros: la cara interior queda al menos esto sobre la piel
LIFT_PASSES = 20
LIFT_LEFT = 0.0005  # metros: tras las pasadas, un punto más hundido que CLEAR - esto cuenta como que queda
NEAR_VOTE = 0.03  # metros: caras a menos de esto de la piel votan hacia dónde va la normal
BLINK_MOVE = 0.0005  # metros: piel que se mueve más que esto al parpadear (párpado): el pelo no se liga a ella
ARM_SHARE = 0.5  # piel con más que esto de peso de brazo o mano: el pelo no se liga a ella
UV_TILES = 2  # veces que la textura da la vuelta a la cabeza (entero: sin costura en U); V, con la misma escala


def source_tris(path):
    """Triángulos del cuerpo de OverScore (los mismos vértices que exportar_overscore.source_body)."""
    body = eo.load_object(path, "Base Model")
    bpy.context.view_layer.update()
    evaluated = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    _, tris = eo.mesh_arrays(evaluated.to_mesh())
    evaluated.to_mesh_clear()
    bpy.data.objects.remove(body)
    return tris


def evaluated_mesh(obj):
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.materials.clear()
    return mesh


def sheet_of(path, name, levels, scale, shift):
    """(malla de la lámina con Mirror y Catmull-Clark, sus vértices en el sitio del cuerpo de OverScore, grosor)."""
    obj = eo.load_object(path, name)
    solidify = next(m for m in obj.modifiers if m.type == "SOLIDIFY")
    thickness = abs(solidify.thickness) * scale
    obj.modifiers.remove(solidify)
    subsurf = obj.modifiers.new("Subdivision", "SUBSURF")
    subsurf.levels = subsurf.render_levels = levels
    mesh = evaluated_mesh(obj)
    world = np.array(obj.matrix_world)
    bpy.data.objects.remove(obj)
    verts, _ = eo.mesh_arrays(mesh)
    return mesh, (verts @ world[:3, :3].T + world[:3, 3]) * scale + shift, thickness


def solidify(sheet, verts, thickness, name):
    """Malla final: la lámina en verts con Solidify hacia su normal (la cara interior no se mueve)."""
    mesh = sheet.copy()
    mesh.vertices.foreach_set("co", verts.ravel())
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    modifier = obj.modifiers.new("Solidify", "SOLIDIFY")
    modifier.thickness, modifier.offset, modifier.use_rim, modifier.use_even_offset = thickness, 1.0, True, False
    final = evaluated_mesh(obj)
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(mesh)
    return final


def triangle_count(mesh):
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def carry_mirrored(points, source, moved):
    """exportar_overscore.carry usa la mitad x >= 0 del registro: la otra mitad, reflejada."""
    flip = points[:, 0] < 0
    sign = np.where(flip[:, None], np.array([-1.0, 1.0, 1.0]), 1.0)
    return eo.carry(points * sign, source, moved) * sign


def depth_and_normal(tree, points):
    location, normal = eo.nearest_points(tree, points)
    return ((points - location) * normal).sum(1), normal


def lift(points, tris, tree):
    """La lámina, a CLEAR como poco sobre la superficie del árbol (repartido a los vecinos). → (puntos, cuántos quedan)."""
    neighbors = eo.neighbors_of(len(points), tris)
    out = points.copy()
    for _ in range(LIFT_PASSES):
        depth, normal = depth_and_normal(tree, out)
        need = np.clip(CLEAR - depth, 0, None)
        if need.max() <= 1e-6:
            break
        out += eo.spread(need, neighbors)[:, None] * normal
    depth, _ = depth_and_normal(tree, out)
    return out, int((depth < CLEAR - LIFT_LEFT).sum())


def faces_inward(points, tris, tree):
    """¿Las normales de la lámina miran a la piel? (votan las caras cercanas)."""
    normals = eo.vertex_normals(points, tris)
    depth, skin_normal = depth_and_normal(tree, points)
    near = np.abs(depth) < NEAR_VOTE
    if not near.any():
        near[:] = True
    return ((normals[near] * skin_normal[near]).sum(1) > 0).mean() < 0.5


def reverse(mesh):
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.reverse_faces(work, faces=work.faces)
    work.to_mesh(mesh)
    work.free()


def build(piece_id, path, ctx, levels):
    """(malla en nuestra cabeza, vértices de la misma malla en la de OverScore, puntos que quedan bajo la piel)."""
    source, registered, scale, shift = ctx.body
    sheet, original, thickness = sheet_of(path, HAIRS[piece_id][0], levels, scale, shift)
    _, tris = eo.mesh_arrays(sheet)
    placed = carry_mirrored(original, source, registered - source)
    if faces_inward(placed, tris, ctx.tree):
        reverse(sheet)
        _, tris = eo.mesh_arrays(sheet)
    original, _ = lift(original, tris, ctx.source_tree)
    placed, _ = lift(placed, tris, ctx.tree)
    before = solidify(sheet, original, thickness, piece_id + "_original")
    final = solidify(sheet, placed, thickness, piece_id)
    bpy.data.meshes.remove(sheet)
    original_final, final_tris = eo.mesh_arrays(before)
    bpy.data.meshes.remove(before)
    original_final, _ = lift(original_final, final_tris, ctx.source_tree)  # lo que el grosor mete (bordes, curvas)
    placed_final, left = lift(eo.mesh_arrays(final)[0], final_tris, ctx.tree)
    final.vertices.foreach_set("co", placed_final.ravel())
    final.update()
    return final, original_final, left, thickness


def hair_uv(mesh, center, radius):
    """U = vuelta a la cabeza (costura detrás), V = de la coronilla a la punta (arco + lo que se aleja)."""
    verts, _ = eo.mesh_arrays(mesh)
    d = verts - center
    r = np.maximum(np.linalg.norm(d, axis=1), 1e-9)
    phi = np.arccos(np.clip(d[:, 2] / r, -1, 1))
    theta = np.arctan2(d[:, 0], -d[:, 1])  # 0 delante (-Y en Blender), ±π detrás
    u = theta / (2 * np.pi) * UV_TILES
    v = (radius * phi + np.maximum(r - radius, 0)) / (2 * np.pi * radius) * UV_TILES
    index = np.empty(len(mesh.loops), dtype=int)
    mesh.loops.foreach_get("vertex_index", index)
    uv = np.stack([u[index], v[index]], axis=1)
    for polygon in mesh.polygons:  # la cara que cruza la costura: sus esquinas, del mismo lado
        span = slice(polygon.loop_start, polygon.loop_start + polygon.loop_total)
        if np.ptp(uv[span, 0]) > UV_TILES / 2:
            uv[span, 0] = np.where(uv[span, 0] < 0, uv[span, 0] + UV_TILES, uv[span, 0])
    layer = mesh.uv_layers[0] if mesh.uv_layers else mesh.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", uv.ravel())


def body_context(basemesh, skin_count, names, deltas, path):
    rig = basemesh.parent
    skin = eq.world_coords(basemesh)[:skin_count]
    tris = eq.triangles(basemesh)
    tris = tris[(tris < skin_count).all(axis=1)]
    weights, bones = eq.body_weights(basemesh, skin_count)
    arm = weights[:, [j for j, b in enumerate(bones) if any(p in b for p in eo.ARM_BONES)]].sum(1) >= ARM_SHARE
    blink = np.zeros(skin_count, dtype=bool)
    for name in (n for n in names if n in ("expr_blinkLeft", "expr_blinkRight")):
        blink |= np.linalg.norm(deltas[name][:skin_count], axis=1) > BLINK_MOVE
    head = weights[:, bones.index("Head")] >= 0.5
    low, high = skin[head].min(0), skin[head].max(0)
    center = 0.5 * (low + high)
    bind_tris = tris[~(blink | arm)[tris].any(1)]
    tree = eq.tree_of(skin, tris)
    ctx = SimpleNamespace(rig=rig, skin=skin, tris=tris, tree=tree, weights=weights, bones=bones, blink=blink,
                             bind_tris=bind_tris, bind_tree=eq.tree_of(skin, bind_tris), center=center,
                             radius=float(np.median(np.linalg.norm(skin[head] - center, axis=1))))
    ctx.body = eo.source_body(path, skin, tree)
    ctx.source_tree = eq.tree_of(ctx.body[0], source_tris(path))
    print(f"MEDIDA cabeza: centro {np.round(center, 3).tolist()}, radio {ctx.radius * 1000:.0f} mm; "
          f"piel de párpado {int(blink.sum())} vértices")
    return ctx


def choose(piece_id, path, ctx):
    """Construye con LEVELS niveles; uno menos si pasa de MAX_TRIS, uno más si no llega a MIN_TRIS."""
    levels = LEVELS
    built = build(piece_id, path, ctx, levels)
    count = triangle_count(built[0])
    step = -1 if count > MAX_TRIS else (1 if count < MIN_TRIS else 0)
    if step:
        other = build(piece_id, path, ctx, levels + step)
        if MIN_TRIS <= triangle_count(other[0]) <= MAX_TRIS or step < 0:
            bpy.data.meshes.remove(built[0])
            built, levels = other, levels + step
        else:
            bpy.data.meshes.remove(other[0])
    return built, levels


def fit_hair(piece_id, path, ctx):
    """(objeto, formas pendientes de calcular con bind, fallos)."""
    (mesh, original, left, thickness), levels = choose(piece_id, path, ctx)
    placed, _ = eo.mesh_arrays(mesh)
    count = triangle_count(mesh)
    print(f"MEDIDA {piece_id}: {levels} niveles, {count} triángulos, {len(placed)} vértices, "
          f"grosor {thickness * 1000:.1f} mm, {left} puntos sin separar de la piel")
    failures = eq.fit_failures(piece_id, original, placed, ctx.source_tree, ctx.tree)
    if not MIN_TRIS <= count <= MAX_TRIS:
        print(f"  FALLO {piece_id}: {count} triángulos fuera de {MIN_TRIS}–{MAX_TRIS}")
        failures += 1
    if left:
        print(f"  FALLO {piece_id}: {left} puntos bajo la piel tras {LIFT_PASSES} pasadas")
        failures += 1
    plain, _ = eq.bind(placed, ctx.skin, ctx.tris, ctx.tree)
    print(f"MEDIDA {piece_id}: {int(ctx.blink[plain].any(1).sum())} vértices se ligarían al párpado sin quitarlo")
    hair_uv(mesh, ctx.center, ctx.radius)
    mesh.shade_smooth()
    obj = bpy.data.objects.new(piece_id, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj, failures


def attach(piece_id, obj, names, deltas, ctx):
    verts, _ = eo.mesh_arrays(obj.data)
    corners, bary = eq.bind(verts, ctx.skin, ctx.bind_tris, ctx.bind_tree)
    eq.set_weights(obj, ctx.rig, ctx.weights, ctx.bones, corners, bary)
    return eq.hair_shapes(names, deltas, corners, bary), eq.weight_failures(piece_id, obj)


def export_hairs(data_folder, pack_folder, path, chosen):
    with open(path, "rb") as file:
        digest = hashlib.sha256(file.read()).hexdigest()
    if digest != eo.SOURCE_SHA256:
        print(f"RESULTADO: 1 FALLOS (sha256 del .blend distinto: {digest})")
        return
    texture = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "packs", "quaternius", TEXTURE)
    basemesh, names, deltas, skin_count = eq.prepare_body(data_folder)
    ctx = body_context(basemesh, skin_count, names, deltas, path)
    done, failures = [], 0
    for piece_id in chosen:
        obj, bad = fit_hair(piece_id, path, ctx)
        shapes, weight_bad = attach(piece_id, obj, names, deltas, ctx)
        failures += bad + weight_bad
        done.append((piece_id, obj, shapes))
    if failures:
        print(f"RESULTADO: {failures} FALLOS (no se escribe nada)")
        return
    os.makedirs(pack_folder, exist_ok=True)
    shutil.copyfile(texture, os.path.join(pack_folder, TEXTURE))
    with open(os.path.join(pack_folder, TEXTURE) + ".import", "w", encoding="utf-8") as file:
        file.write(eh.KEEP_IMPORT)  # viaja tal cual en el .pck (la lee PackLibrary.texture)
    cards = []
    for piece_id, obj, shapes in done:
        _, label, kind = HAIRS[piece_id]
        card = eq.write_piece(obj, shapes, pack_folder, piece_id, label)
        card.update({"color": COLOR, "fisica": [dict(PHYSICS[kind])],
                     "textura": {"archivo": TEXTURE, "sha256": eh.sha256(os.path.join(pack_folder, TEXTURE))}})
        cards.append(card)
    ed.write_json(os.path.join(pack_folder, "pack.json"), dict(PACK, piezas=cards))
    print("RESULTADO: TODO BIEN")


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    export_hairs(args[0], args[1], args[2], args[3:] or list(HAIRS))


if __name__ == "__main__":
    main()
