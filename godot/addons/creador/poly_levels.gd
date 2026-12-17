extends RefCounted
## D16 (ficha `ruta/pasos/D16_niveles_poligonos.md`): niveles de polígonos al exportar. Quita triángulos con el
## simplificador de Godot (ImporterMesh.generate_lods) y luego los vértices que ya no usa nadie; los que quedan no
## cambian (posición, normal, pesos, color, UV y formas), así que pesos, `garment` y boca oscura siguen exactos.
## Uso (lo llama GlbExporter con job["poly_ratio"] < 1):
##   var out := PolyLevels.reduce_arrays(arrays, morphs, 0.25)   # {"arrays", "morphs"}: el cuerpo, en el hilo
##   PolyLevels.reduce_mesh(malla, 0.25)                         # una pieza ya hecha (todas sus superficies)
## Los niveles del simplificador van a mitades: se elige el más cercano a ratio (con 1, nada).

const LEVELS := {"Completo": 1.0, "Medio": 0.5, "Ligero": 0.25, "Low-poly": 0.1}  # nombre de la lista → fracción
const MIN_TRIANGLES := 500  # superficies más pequeñas no se tocan (aros, botones…)
const MERGE_ANGLE := 60.0  # grados: el del importador de Godot
const SPLIT_ANGLE := 25.0  # grados: ya no lo usa Godot (se pasa por la firma)


## Arrays y formas (nombre → desplazamientos por vértice) con menos triángulos. Devuelve {"arrays", "morphs"}.
static func reduce_arrays(arrays: Array, morphs: Dictionary, ratio: float) -> Dictionary:
	var indices := pick_indices(arrays, ratio)
	if indices.size() == (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
		return {"arrays": arrays, "morphs": morphs}
	var kept := _kept(indices, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	var out_morphs := {}
	for name: String in morphs:
		out_morphs[name] = _pick(morphs[name], kept["list"], 1)
	return {"arrays": _compact(arrays, indices, kept), "morphs": out_morphs}


## La malla de una pieza con menos triángulos en cada superficie (mismos materiales y formas). Cambia mesh.mesh.
static func reduce_mesh(mesh: MeshInstance3D, ratio: float) -> void:
	var source := mesh.mesh as ArrayMesh
	if source == null or ratio >= 1.0:
		return
	var out := ArrayMesh.new()
	out.blend_shape_mode = source.blend_shape_mode
	for b in source.get_blend_shape_count():
		out.add_blend_shape(source.get_blend_shape_name(b))
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var shapes := source.surface_get_blend_shape_arrays(s)
		var indices := pick_indices(arrays, ratio)
		if indices.size() != (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
			var kept := _kept(indices, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			arrays = _compact(arrays, indices, kept)
			for k in shapes.size():
				shapes[k] = _compact(shapes[k], null, kept)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		out.surface_set_material(s, source.surface_get_material(s))
		out.surface_set_name(s, source.surface_get_name(s))
	mesh.mesh = out


## Triángulos de la malla con unos ratio × los de antes (el nivel del simplificador más cercano).
static func pick_indices(arrays: Array, ratio: float) -> PackedInt32Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if ratio >= 1.0 or indices.size() / 3 < MIN_TRIANGLES:
		return indices
	var plain := []  # solo lo que mira el simplificador: posición, normal e índices
	plain.resize(Mesh.ARRAY_MAX)
	plain[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
	plain[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	plain[Mesh.ARRAY_INDEX] = indices
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain)
	importer.generate_lods(MERGE_ANGLE, SPLIT_ANGLE, [])
	var goal := ratio * indices.size()
	var best := indices
	for level in importer.get_surface_lod_count(0):
		var lod := importer.get_surface_lod_indices(0, level)
		if absf(lod.size() - goal) < absf(best.size() - goal):
			best = lod
	return best


## Cuenta de triángulos de todas las mallas del esqueleto (para el aviso).
static func triangles(character: Node3D) -> int:
	var total := 0
	for node: Node in character.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for s in (mesh.get_surface_count() if mesh != null else 0):
			total += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total


## Vértices que usan los triángulos: {"list": los viejos, en orden; "remap": viejo → nuevo (−1 si se va)}.
static func _kept(indices: PackedInt32Array, count: int) -> Dictionary:
	var remap := PackedInt32Array()
	remap.resize(count)
	remap.fill(-1)
	for i in indices:
		remap[i] = 0
	var list := PackedInt32Array()
	for v in count:
		if remap[v] == 0:
			remap[v] = list.size()
			list.append(v)
	return {"list": list, "remap": remap}


## Arrays con solo los vértices kept; indices (null en las formas) renumerados.
static func _compact(arrays: Array, indices: Variant, kept: Dictionary) -> Array:
	var count: int = (kept["remap"] as PackedInt32Array).size()
	var out := arrays.duplicate()
	for slot in Mesh.ARRAY_MAX:
		if slot != Mesh.ARRAY_INDEX and out[slot] != null and out[slot].size() > 0:
			out[slot] = _pick(out[slot], kept["list"], out[slot].size() / count)
	if indices != null:
		var renum: PackedInt32Array = (indices as PackedInt32Array).duplicate()
		for k in renum.size():
			renum[k] = kept["remap"][renum[k]]
		out[Mesh.ARRAY_INDEX] = renum
	return out


## Copia de values (un Packed*Array) con los elementos de los vértices list, per por vértice.
static func _pick(values: Variant, list: PackedInt32Array, per: int) -> Variant:
	var out: Variant = values.duplicate()
	out.resize(list.size() * per)
	for i in list.size():
		for k in per:
			out[i * per + k] = values[list[i] * per + k]
	return out
