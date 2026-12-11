class_name SkinCull
extends RefCounted
## M14 (ruta/pasos/M14_borrar_piel_tapada.md): borra del cuerpo exportado la piel tapada por la ropa. Sin interfaz.
## Se borra un triángulo si sus 3 vértices se pueden borrar: bajo la máscara de piel oculta (SkinHide, la del editor),
## sin peso de la cabeza ni de las manos (KEEP_BONES), a más de MARGIN de la piel que se queda (en reposo) y con una
## prenda encima que se mueve igual: hay prenda a menos de CLOTH_NEAR y todos esos vértices tienen casi sus mismos
## pesos (diferencia ≤ WEIGHT_TOL); si no, al animar la tela se separa de la piel y se vería el hueco.
## Lo que queda no cambia: posiciones, normales, UV, color, huesos, pesos y expresiones (solo se quitan vértices).
## Uso (glb_exporter.gd):
##   var data := SkinCull.read(character, skip)                     # hilo principal: huesos y prendas del personaje
##   var gone := SkinCull.removable(arrays, image, data)            # cualquier hilo; 1 = se puede borrar
##   var out := SkinCull.apply(arrays, morphs, gone)                # {"arrays", "morphs", "kept"} (kept: índice viejo)

const SkinHide := preload("skin_hide.gd")
const PieceShader := preload("piece_shader.gd")
const KEEP_BONES := ["Head", "Jaw", "LeftEye", "RightEye", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]
const MARGIN := 0.015  # PROVISIONAL (M14): metros de piel tapada que se deja junto a la que se ve; medido en la ficha
const CLOTH_NEAR := 0.03  # PROVISIONAL (M14): metros alrededor de la piel donde se mira la prenda
const WEIGHT_TOL := 0.3  # PROVISIONAL (M14): suma de |peso de piel − peso de prenda| por hueso (0 = iguales, 2 = nada en común)


## Del personaje horneado (cuerpo = primera malla): el hueso de cada bind del cuerpo, los huesos que no se borran y,
## de cada otra malla con piel cuyo nombre no esté en skip (los ojos), sus vértices, huesos (del esqueleto) y pesos.
static func read(character: Node3D, skip: Array) -> Dictionary:
	var meshes := character.find_children("*", "MeshInstance3D", true, false)
	var body := meshes[0] as MeshInstance3D
	var skeleton := body.get_parent() as Skeleton3D
	var keep := {}
	for bone in skeleton.get_bone_count():
		if KEEP_BONES.any(func(part: String) -> bool: return part in skeleton.get_bone_name(bone)):
			keep[bone] = true
	var cloth := []
	for mesh: MeshInstance3D in meshes.slice(1):
		if mesh.skin == null or mesh.name in skip or see_through(mesh):
			continue
		var map := bind_bones(mesh.skin, skeleton)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			for k in bones.size():
				bones[k] = map[bones[k]]
			cloth.append({"vertices": arrays[Mesh.ARRAY_VERTEX], "bones": bones, "weights": arrays[Mesh.ARRAY_WEIGHTS]})
	return {"body": bind_bones(body.skin, skeleton), "keep": keep, "cloth": cloth}


## Una malla que deja ver a través nunca tapa piel: con pasada transparente de pieza (PieceShader, MZ.2) o con algún
## material en modo alfa (también recorte), color con alfa < 1 o textura con alfa (M60b: también la de PieceShader).
## Un material desconocido, tampoco.
static func see_through(mesh: MeshInstance3D) -> bool:
	if PieceShader.glass_of(mesh) != null:
		return true
	for surface in mesh.mesh.get_surface_count():
		var material := mesh.get_active_material(surface)
		if material is ShaderMaterial and PieceShader.is_piece_shader((material as ShaderMaterial).shader):
			var texture: Texture2D = (material as ShaderMaterial).get_shader_parameter("base_tex")
			if texture != null and texture.get_image().detect_alpha() != Image.ALPHA_NONE:
				return true  # M60b: textura con alfa, recortada
			continue  # sin pasada transparente ni recorte: opaca
		var base := material as BaseMaterial3D
		if base == null or base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or base.albedo_color.a < 1.0:
			return true
		if base.albedo_texture != null and base.albedo_texture.get_image().detect_alpha() != Image.ALPHA_NONE:
			return true
	return false


## El hueso del esqueleto de cada bind de la Skin (por índice o, si no lo tiene, por nombre).
static func bind_bones(skin: Skin, skeleton: Skeleton3D) -> PackedInt32Array:
	var found := PackedInt32Array()
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		found.append(bone if bone >= 0 else skeleton.find_bone(skin.get_bind_name(i)))
	return found


## 1 en los vértices que se pueden borrar (ver arriba). data: de read().
static func removable(arrays: Array, image: Image, data: Dictionary, margin := MARGIN) -> PackedByteArray:
	var gone := SkinHide.hidden_uvs(arrays[Mesh.ARRAY_TEX_UV], image)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var map: PackedInt32Array = data["body"]
	for k in bones.size():
		if weights[k] > 0.0 and data["keep"].has(map[bones[k]]):
			gone[k / 4] = 0
	var grids := []
	for piece: Dictionary in data["cloth"]:
		grids.append(_grid(piece["vertices"], PackedByteArray(), CLOTH_NEAR))
	for v in vertices.size():
		if gone[v] == 1 and not _follows(vertices[v], _weights(bones, weights, v, map), data["cloth"], grids):
			gone[v] = 0
	if margin <= 0.0:
		return gone
	var kept := _grid(vertices, gone, margin)
	var near := PackedInt32Array()
	for v in vertices.size():
		if gone[v] == 1 and not _within(vertices, vertices[v], kept, margin).is_empty():
			near.append(v)
	for v in near:
		gone[v] = 0
	return gone


## Pesos de un vértice por hueso del esqueleto: {hueso: peso}.
static func _weights(bones: PackedInt32Array, weights: PackedFloat32Array, v: int, map: Variant = null) -> Dictionary:
	var found := {}
	for k in range(4 * v, 4 * v + 4):
		if weights[k] > 0.0:
			var bone: int = bones[k] if map == null else map[bones[k]]
			found[bone] = found.get(bone, 0.0) + weights[k]
	return found


## ¿Hay prenda a menos de CLOTH_NEAR y todos sus vértices ahí tienen casi los mismos pesos (diferencia ≤ WEIGHT_TOL)?
static func _follows(point: Vector3, own: Dictionary, cloth: Array, grids: Array) -> bool:
	var found := false
	for i in cloth.size():
		var piece: Dictionary = cloth[i]
		for other in _within(piece["vertices"], point, grids[i], CLOTH_NEAR):
			found = true
			var theirs := _weights(piece["bones"], piece["weights"], other)
			var diff := 0.0
			for bone: int in own:
				diff += absf(own[bone] - theirs.get(bone, 0.0))
			for bone: int in theirs:
				if not own.has(bone):
					diff += theirs[bone]
			if diff > WEIGHT_TOL:
				return false
	return found


## Rejilla de celdas de lado `cell` con los vértices (los de skip[v] == 1 no entran; skip vacío: todos).
static func _grid(vertices: PackedVector3Array, skip: PackedByteArray, cell: float) -> Dictionary:
	var grid := {}
	for v in vertices.size():
		if skip.is_empty() or skip[v] == 0:
			grid.get_or_add(Vector3i((vertices[v] / cell).floor()), PackedInt32Array()).append(v)
	return grid


## Los vértices de la rejilla a menos de `cell` (su lado) de point.
static func _within(vertices: PackedVector3Array, point: Vector3, grid: Dictionary, cell: float) -> PackedInt32Array:
	var center := Vector3i((point / cell).floor())
	var found := PackedInt32Array()
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for other: int in grid.get(center + Vector3i(x, y, z), PackedInt32Array()):
					if point.distance_to(vertices[other]) <= cell:
						found.append(other)
	return found


## Sin los triángulos de 3 vértices borrables ni los vértices que se quedan sueltos. Si no se borra nada, devuelve
## los mismos arrays (el archivo sale idéntico). Cada array por vértice se recorta igual (VERTEX, UV, BONES de 4…).
static func apply(arrays: Array, morphs: Dictionary, gone: PackedByteArray) -> Dictionary:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept_tris := PackedInt32Array()
	for t in indices.size() / 3:
		var a := indices[3 * t]
		var b := indices[3 * t + 1]
		var c := indices[3 * t + 2]
		if not (gone[a] == 1 and gone[b] == 1 and gone[c] == 1):
			kept_tris.append_array([a, b, c])
	var count := gone.size()
	if kept_tris.size() == indices.size():
		return {"arrays": arrays, "morphs": morphs, "kept": PackedInt32Array(range(count))}
	var remap := PackedInt32Array()
	remap.resize(count)
	remap.fill(-1)
	for i in kept_tris:
		remap[i] = 0
	var kept := PackedInt32Array()
	for v in count:
		if remap[v] == 0:
			remap[v] = kept.size()
			kept.append(v)
	for k in kept_tris.size():
		kept_tris[k] = remap[kept_tris[k]]
	var out := arrays.duplicate()
	for slot in Mesh.ARRAY_MAX:
		if slot != Mesh.ARRAY_INDEX and out[slot] != null:
			out[slot] = _pick(out[slot], kept, out[slot].size() / count)
	out[Mesh.ARRAY_INDEX] = kept_tris
	var out_morphs := {}
	for name: String in morphs:
		out_morphs[name] = _pick(morphs[name], kept, 1)
	return {"arrays": out, "morphs": out_morphs, "kept": kept}


## Copia de `values` (un Packed*Array) con los elementos de los vértices `kept`, `per` por vértice.
static func _pick(values: Variant, kept: PackedInt32Array, per: int) -> Variant:
	var out: Variant = values.duplicate()
	out.resize(kept.size() * per)
	for i in kept.size():
		for k in per:
			out[i * per + k] = values[kept[i] * per + k]
	return out
