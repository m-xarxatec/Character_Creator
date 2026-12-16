class_name MeshBaker
extends RefCounted
## Horneado en CPU: vértices y normales finales del personaje (formas + esqueleto), sin tarjeta gráfica.
##
## Uso:
##   var baked := MeshBaker.bake(species.mesh, species.skeleton)   # {"vertices": …, "normals": …}
## Mismo orden de vértices que la superficie 0 de la malla. Es para exportar y probar, no para cada fotograma.
## - Formas: Godot guarda cada forma completa; el desplazamiento es forma − base.
## - Esqueleto: 4 huesos por vértice; matriz de cada hueso = pose global × bind pose. Los pesos se dividen por su suma.
## - Las poses globales se encadenan aquí desde las locales: get_bone_global_pose() puede dar un valor viejo
##   si se lee en el fotograma en que la escena entra en el árbol.
## - Normales: con la matriz del hueso; si no es conforme (D14: largo y grosor de hueso en la bind pose), con su inversa
##   traspuesta. Con giro o escala uniforme (Proporción) la dirección es la misma y no se calcula.
## - No se calculan tangentes: en el MVP no hay mapas de normales.


static var _shapes := {}  # paso OPT.1: Mesh → sus formas. AC.6b: una entrada por malla (los ojos no echan al cuerpo)


## Paso OPT.1: las formas de la malla (surface_get_blend_shape_arrays, ~200 ms con 286). En el mismo fotograma se
## reutilizan (al abrir las piden la vista del estilo, el encuadre y las medidas); en el siguiente se sueltan (~100 MB).
## M21: con la copia de keep_shapes salen de ella (cada forma, [vértices, normales]: índices 0 = ARRAY_VERTEX y
## 1 = ARRAY_NORMAL, sin tangentes) y no se leen de la tarjeta.
static func shape_arrays(mesh: Mesh) -> Array:
	if not _shapes.has(mesh):
		var kept := kept_shapes(mesh)
		if kept.is_empty():
			_shapes[mesh] = (mesh as ArrayMesh).surface_get_blend_shape_arrays(0)
		else:
			_shapes[mesh] = range(kept["shapes"].size()).map(func(shape: int) -> Array: return dense_shape(kept, shape))
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and not tree.process_frame.is_connected(_forget_shapes):
			tree.process_frame.connect(_forget_shapes, CONNECT_ONE_SHOT)
	return _shapes[mesh]


static func _forget_shapes() -> void:
	_shapes = {}


const SHAPES_META := &"cpu_shapes"  # M21


## M21: guarda en la malla (metadato) una copia en la CPU de sus formas, sacada del ImporterMesh del glTF del que sale
## (SpeciesData, antes de soltar el GLTFState): base y, por forma, solo los vértices que se mueven. Las normales, como
## vuelven de la tarjeta (gpu_normals); las posiciones vuelven tal cual. Leerlas de la tarjeta dejaba ~256 MB de driver.
static func keep_shapes(source: ImporterMesh, mesh: ArrayMesh) -> void:
	var base := source.get_surface_arrays(0)
	var vertices: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = base[Mesh.ARRAY_NORMAL]
	var all := []
	var jobs: Array[Dictionary] = []
	for shape in source.get_blend_shape_count():
		all.append(source.get_surface_blend_shape_arrays(0, shape))
		jobs.append({})
	var task := WorkerThreadPool.add_group_task(func(shape: int) -> void:
		jobs[shape]["moved"] = _moved(all[shape][Mesh.ARRAY_VERTEX], all[shape][Mesh.ARRAY_NORMAL], vertices, normals),
		jobs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	mesh.set_meta(SHAPES_META, {"vertices": vertices, "normals": gpu_normals(normals),
		"shapes": jobs.map(func(job: Dictionary) -> Array: return job["moved"])})


## M21: [índices, posiciones, normales de la tarjeta] de los vértices de la forma distintos de la base. Solo arrays.
static func _moved(shape_vertices: PackedVector3Array, shape_normals: PackedVector3Array, vertices: PackedVector3Array,
		normals: PackedVector3Array) -> Array:
	var ids := PackedInt32Array()
	var moved_vertices := PackedVector3Array()
	var moved_normals := PackedVector3Array()
	for i in vertices.size():
		if shape_vertices[i] != vertices[i] or shape_normals[i] != normals[i]:
			ids.append(i)
			moved_vertices.append(shape_vertices[i])
			moved_normals.append(shape_normals[i])
	return [ids, moved_vertices, gpu_normals(moved_normals)]


## M21: las normales como las devuelve la tarjeta: Godot las guarda en octaedro de 2 × 16 bits (×65535 en float de 32
## bits, que aquí da PackedFloat32Array, y truncado). Comprobado byte a byte con las 460 formas del cuerpo.
static func gpu_normals(normals: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(normals.size())
	var scaled := PackedFloat32Array([0.0, 0.0])
	for i in normals.size():
		var encoded := normals[i].octahedron_encode()
		scaled[0] = encoded.x * 65535.0
		scaled[1] = encoded.y * 65535.0
		out[i] = Vector3.octahedron_decode(Vector2(int(clampf(scaled[0], 0.0, 65535.0)) / 65535.0,
			int(clampf(scaled[1], 0.0, 65535.0)) / 65535.0))
	return out


## M21: la copia de keep_shapes ({} si la malla no la tiene). Léela en el hilo principal y pásala a los hilos.
static func kept_shapes(mesh: Mesh) -> Dictionary:
	return mesh.get_meta(SHAPES_META, {}) if mesh != null else {}


## M21: [vértices, normales] completos de una forma de la copia, iguales byte a byte a los de la tarjeta. Solo arrays.
static func dense_shape(kept: Dictionary, shape: int) -> Array:
	var vertices: PackedVector3Array = (kept["vertices"] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (kept["normals"] as PackedVector3Array).duplicate()
	var moved: Array = kept["shapes"][shape]
	var ids: PackedInt32Array = moved[0]
	var moved_vertices: PackedVector3Array = moved[1]
	var moved_normals: PackedVector3Array = moved[2]
	for k in ids.size():
		vertices[ids[k]] = moved_vertices[k]
		normals[ids[k]] = moved_normals[k]
	return [vertices, normals]


## M21: {forma: [vértices, normales]} de las pedidas: de la copia (kept, de kept_shapes) o, sin ella, de la malla (todas
## a la vez). No toca el árbol: vale en un hilo.
static func read_shapes(mesh: Mesh, kept: Dictionary, wanted: Array) -> Dictionary:
	var out := {}
	if not kept.is_empty():
		for shape: int in wanted:
			out[shape] = dense_shape(kept, shape)
	elif not wanted.is_empty():
		var all := (mesh as ArrayMesh).surface_get_blend_shape_arrays(0)
		for shape: int in wanted:
			out[shape] = [all[shape][Mesh.ARRAY_VERTEX], all[shape][Mesh.ARRAY_NORMAL]]
	return out


## cache (opcional, paso OPT.3a): la de _add_shapes, de esta misma malla. Con ella no se piden a la malla las formas que ya
## tiene (las que falten se añaden): el resultado es el mismo.
static func bake(mesh: MeshInstance3D, skeleton: Skeleton3D, cache: Variant = null) -> Dictionary:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	_add_shapes(mesh, vertices, normals, cache)
	_skin(skin_matrices(skeleton, mesh.skin), arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], vertices, normals)
	return {"vertices": vertices, "normals": normals}


## Pose global de cada hueso, encadenando las poses locales de padre a hijo.
static func global_poses(skeleton: Skeleton3D) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	globals.resize(skeleton.get_bone_count())
	var done := PackedByteArray()
	done.resize(globals.size())
	for i in globals.size():
		_global_pose(skeleton, i, globals, done)
	return globals


## Matriz de cada bind de la Skin: pose global × bind pose.
static func skin_matrices(skeleton: Skeleton3D, skin: Skin) -> Array[Transform3D]:
	var globals := global_poses(skeleton)
	var matrices: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		matrices.append(globals[bone] * skin.get_bind_pose(i))
	return matrices


static func _global_pose(skeleton: Skeleton3D, bone: int, globals: Array[Transform3D], done: PackedByteArray) -> Transform3D:
	if not done[bone]:
		var parent := skeleton.get_bone_parent(bone)
		var local := skeleton.get_bone_pose(bone)
		globals[bone] = local if parent < 0 else _global_pose(skeleton, parent, globals, done) * local
		done[bone] = 1
	return globals[bone]


## cache (opcional, paso OPT.1): {forma: [vértices, normales]}, que se rellena con las formas activas que falten. Pedir
## las formas a la malla las trae todas (~200 ms con 286): quien hornea a menudo (style_view.gd) guarda el suyo.
static func _add_shapes(mesh: MeshInstance3D, vertices: PackedVector3Array, normals: PackedVector3Array,
		cache: Variant = null) -> void:
	var active := active_shapes(mesh)
	var shapes := {} if cache == null else cache as Dictionary
	cache_shapes(mesh, active, shapes)
	add_shape_arrays(vertices, normals, active, shapes)


## {forma: peso} de las formas con peso distinto de 0 (hilo principal: lee la malla).
static func active_shapes(mesh: MeshInstance3D) -> Dictionary:
	var active := {}
	for shape in mesh.mesh.get_blend_shape_count():
		if mesh.get_blend_shape_value(shape) != 0.0:
			active[shape] = mesh.get_blend_shape_value(shape)
	return active


## Pone en cache {forma: [vértices, normales]} las de active que falten (hilo principal: pide las formas a la malla).
static func cache_shapes(mesh: MeshInstance3D, active: Dictionary, cache: Dictionary) -> void:
	var kept := kept_shapes(mesh.mesh)
	if not kept.is_empty():  # M21: solo las que faltan, de la copia
		cache.merge(read_shapes(mesh.mesh, kept, active.keys().filter(func(shape: int) -> bool: return not cache.has(shape))))
	elif active.keys().any(func(shape: int) -> bool: return not cache.has(shape)):
		var all := shape_arrays(mesh.mesh)
		for shape: int in active:
			if not cache.has(shape):
				cache[shape] = [all[shape][Mesh.ARRAY_VERTEX], all[shape][Mesh.ARRAY_NORMAL]]


## Suma las formas a vértices y normales con sus pesos. Solo arrays: vale en un hilo (paso OPT.2).
static func add_shape_arrays(vertices: PackedVector3Array, normals: PackedVector3Array, active: Dictionary,
		shapes: Dictionary) -> void:
	if active.is_empty():
		return
	var base_vertices := vertices.duplicate()
	var base_normals := normals.duplicate()
	for shape: int in active:
		var weight: float = active[shape]
		var shape_vertices: PackedVector3Array = shapes[shape][0]
		var shape_normals: PackedVector3Array = shapes[shape][1]
		for i in vertices.size():
			vertices[i] += weight * (shape_vertices[i] - base_vertices[i])
			normals[i] += weight * (shape_normals[i] - base_normals[i])


## Paso 9.7.3: desplazamientos de forma pasados por el esqueleto: Σ w · M.basis · d / Σ w (sin la traslación). Como el
## piel es lineal, es exactamente lo que se mueve el vértice horneado (_skin) al sumarle d antes. Solo arrays.
static func skinned_deltas(matrices: Array[Transform3D], bones: PackedInt32Array, weights: PackedFloat32Array,
		deltas: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(deltas.size())
	for i in deltas.size():
		var moved := Vector3.ZERO
		var total := 0.0
		for k in range(4 * i, 4 * i + 4):
			var weight := weights[k]
			if weight > 0.0:
				moved += weight * (matrices[bones[k]].basis * deltas[i])
				total += weight
		out[i] = moved / total
	return out


## Paso 9.7.3: {nombre de forma: desplazamiento} de las formas de una ArrayMesh (forma − base).
static func morph_deltas(mesh: ArrayMesh) -> Dictionary:
	var out := {}
	if mesh.get_blend_shape_count() == 0:
		return out
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shapes := mesh.surface_get_blend_shape_arrays(0)
	for s in shapes.size():
		var shape: PackedVector3Array = shapes[s][Mesh.ARRAY_VERTEX]
		var delta := PackedVector3Array()
		delta.resize(base.size())
		for i in base.size():
			delta[i] = shape[i] - base[i]
		out[String(mesh.get_blend_shape_name(s))] = delta
	return out


## Paso 9.7.3: ArrayMesh con la superficie arrays y, si hay, sus formas (solo posiciones: forma = vértice + d; las
## normales, las de la superficie). Sin formas es lo mismo que add_surface_from_arrays.
## Con formas, en modo NORMALIZED (revisión): son posiciones absolutas, como en el cuerpo.glb importado (eye_mesh.gd y
## body_derived.gd copian su modo). El de serie de ArrayMesh, RELATIVE, las tomaría como desplazamientos, y GLTFDocument
## solo resta la base al escribir el .glb en NORMALIZED.
static func with_morphs(arrays: Array, morphs: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not morphs.is_empty():
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes := []
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for name: String in morphs:
		mesh.add_blend_shape(name)
		var delta: PackedVector3Array = morphs[name]
		var moved := vertices.duplicate()
		for i in moved.size():
			moved[i] += delta[i]
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = moved
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return mesh


static func _skin(matrices: Array[Transform3D], bones: PackedInt32Array, weights: PackedFloat32Array,
		vertices: PackedVector3Array, normals: PackedVector3Array) -> void:
	var normal_bases: Array[Basis] = []  # D14
	for matrix in matrices:
		normal_bases.append(matrix.basis if matrix.basis.is_conformal() else matrix.basis.inverse().transposed())
	for i in vertices.size():
		var position := Vector3.ZERO
		var normal := Vector3.ZERO
		var total := 0.0
		for k in range(4 * i, 4 * i + 4):
			var weight := weights[k]
			if weight > 0.0:
				var matrix := matrices[bones[k]]
				position += weight * (matrix * vertices[i])
				normal += weight * (normal_bases[bones[k]] * normals[i])
				total += weight
		vertices[i] = position / total
		normals[i] = normal.normalized()
