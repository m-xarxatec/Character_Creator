class_name CharacterBaker
extends RefCounted
## Hornea el personaje del editor en uno nuevo y limpio, listo para exportar (paso 3.6.3).
##
## Uso:
##   var character := CharacterBaker.bake(species.mesh, species.skeleton, true)   # true = pose T; false = pose A
## Devuelve: nodo raíz → Skeleton3D → MeshInstance3D. El personaje del editor no cambia.
## - Las formas, la escala de Proporción y la pose pasan a la malla (mesh_baker.gd).
## - La pose de cada variante la fija el exportador, no el editor: reposo (A) o pose T, sea cual sea la pose del editor
##   (que no cambia). La escala de Proporción de la pose sí se hornea.
## - El reposo nuevo es la pose global actual sin escala: todos los huesos con escala 1 y pose = reposo.
## - Apoyado en el suelo: el punto más bajo de la malla queda en y = 0.
## - La malla no lleva formas; UV, color `garment`, índices, huesos y pesos se copian tal cual.
##   Tangentes: no se pasan, pero Godot guarda unas igualmente al crear la superficie (sin uso: no hay mapas de normales).
## Los anclajes siguen siendo huesos (pasan a nodos vacíos en el paso 3.6.4).
## - OPT.3b: bake = prepare_bake (hilo principal) → compute_bake (cualquier hilo) → finish_bake (hilo principal).
## - profile_axes (paso 5.7b; solo con pose T; lo usa GlbExporter desde el 5.16): cada hueso del perfil humanoide de Godot
##   sale con el giro de reposo global del perfil, que es lo que escribe «Overwrite Axis» al importar. La malla no
##   cambia (las bind poses son la inversa del reposo nuevo) y los anclajes, que no son del perfil, tampoco.
## - pieces (paso AB.7): mallas que siguen al cuerpo (BodyPiece), horneadas igual y detrás del cuerpo en el esqueleto
##   (el cuerpo sigue siendo su primer hijo). El suelo lo marca el cuerpo.
## - rigid (paso AB.11): accesorios rígidos (BoneAttachment3D de RigidPiece), como mallas al 100 % de su hueso.
##   M39b: sus luces (PieceLight) quedan en job["lights"] con su sitio respecto al hueso horneado; las cuelga GlbExporter.
## - cache (paso OPT.3a): formas ya leídas del cuerpo (MeshBaker._add_shapes); solo del cuerpo, no de las piezas.
## - Paso 9.7.3 (D31): las formas de expresión (expr_*) no se hornean (tampoco la que se prueba en la vista): cada malla
##   que las tiene sale con ellas como formas, con el nombre VRM (sin expr_), ya en la pose de la variante. A cada una se
##   le suman sus correcciones (expr_blinkLeft*eye_tall_incr…) con el peso que tiene ahora su otra parte.
## - D11a (D82): cada malla con peso en los brazos sale además con las 6 formas correctivas del hombro (corr_*, a 0;
##   ShoulderCorrectives), calculadas en el reposo nuevo; el controlador (ExportScene.SETUP, StudioView) las mueve.
## - Paso PE.5: los huesos de cadena de pelo (HairChains, los últimos del esqueleto) salen tal cual, con su malla.
## - Paso M44: en pose T, el pelo con cadenas que toca la piel en la pose A va con ella (hair_contact.gd): con la cabeza
##   a ×2,5 los hombros ya no suben dentro del pelo.

const Baker := preload("mesh_baker.gd")
const TPose := preload("t_pose.gd")
const RigidPiece := preload("rigid_piece.gd")
const ShapeWeights := preload("shape_weights.gd")  # paso 9.7.3
const HairContact := preload("hair_contact.gd")  # M44
const PieceLight := preload("piece_light.gd")  # M39b
const ShoulderCorrectives := preload("shoulder_correctives.gd")  # D11a


static func bake(mesh: MeshInstance3D, skeleton: Skeleton3D, t_pose: bool, profile_axes := false, pieces: Array = [],
		rigid: Array = [], cache: Variant = null) -> Node3D:
	var job := prepare_bake(mesh, skeleton, t_pose, profile_axes, pieces, rigid, cache)
	compute_bake(job)
	return finish_bake(job)


## Paso OPT.3b: bake en tres partes. prepare_bake, en el hilo principal: pone la pose de la variante, lee todo lo que
## hace falta del editor (arrays, formas activas, matrices de piel, poses globales, huesos y binds) y devuelve el
## esqueleto a su pose, en el mismo fotograma. Lo que cambie después no entra.
static func prepare_bake(mesh: MeshInstance3D, skeleton: Skeleton3D, t_pose: bool, profile_axes := false,
		pieces: Array = [], rigid: Array = [], cache: Variant = null) -> Dictionary:
	var editor_positions: Array[Vector3] = []
	var editor_rotations: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		editor_positions.append(skeleton.get_bone_pose_position(bone))
		editor_rotations.append(skeleton.get_bone_pose_rotation(bone))
	_set_rest_pose(skeleton)
	var rest := {}  # M44: matrices de la pose A (la del editor) del cuerpo y del pelo con cadenas, solo para la pose T
	if t_pose and pieces.any(func(piece: MeshInstance3D) -> bool: return HairContact.has_chains(piece, skeleton)):
		for item: MeshInstance3D in [mesh] + pieces:
			if item == mesh or HairContact.has_chains(item, skeleton):
				rest[item] = Baker.skin_matrices(skeleton, item.skin)
	if t_pose:
		TPose.apply(skeleton)
	var meshes: Array[Dictionary] = [_read_mesh(mesh, skeleton, cache)]  # el cuerpo, el primero
	for piece: MeshInstance3D in pieces:
		meshes.append(_read_mesh(piece, skeleton, null))
	for i in meshes.size():
		var item: MeshInstance3D = mesh if i == 0 else pieces[i - 1]
		if rest.has(item):
			meshes[i]["rest_matrices"] = rest[item]
	var posed: Array[Transform3D] = Baker.global_poses(skeleton)  # con escala, para los accesorios rígidos (AB.11)
	for bone in skeleton.get_bone_count():  # el editor queda como estaba
		skeleton.set_bone_pose_position(bone, editor_positions[bone])
		skeleton.set_bone_pose_rotation(bone, editor_rotations[bone])

	var names := PackedStringArray()
	var parents := PackedInt32Array()
	for bone in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(bone))
		parents.append(skeleton.get_bone_parent(bone))
	var accessories := []
	var lights := []  # M39b: las luces de las piezas (datos, sin nodos: si el trabajo se descarta no queda nada suelto)
	for holder: BoneAttachment3D in rigid:
		var bone := skeleton.find_bone(holder.bone_name)
		for instance in RigidPiece.meshes(holder):
			accessories.append({"bone": bone, "name": instance.name, "mesh": instance.mesh, "transform": instance.transform})
			for light: Node in instance.get_children().filter(func(n: Node) -> bool: return n is Light3D):
				lights.append({"bone": bone, "name": instance.name + "_luz", "transform": instance.transform * light.transform,
					"data": PieceLight.read(light)})
	return {"skeleton_name": skeleton.name, "names": names, "parents": parents, "posed": posed, "meshes": meshes,
		"accessories": accessories, "lights": lights, "bases": profile_global_bases() if profile_axes and t_pose else {}}


## Lo que compute_bake necesita de una malla (la pose ya puesta). cache: la de MeshBaker._add_shapes (solo el cuerpo).
static func _read_mesh(mesh: MeshInstance3D, skeleton: Skeleton3D, cache: Variant) -> Dictionary:
	var active := Baker.active_shapes(mesh)
	for shape: int in active.keys():  # paso 9.7.3: la expresión que se prueba no se hornea
		if ShapeWeights.is_expression(mesh.mesh.get_blend_shape_name(shape)):
			active.erase(shape)
	var shapes := {} if cache == null else cache as Dictionary
	Baker.cache_shapes(mesh, active, shapes)
	var used := {}
	for shape: int in active:
		used[shape] = shapes[shape]
	var binds := PackedInt32Array()  # hueso de cada bind (la Skin del editor cambia con los deslizadores: se copia)
	for i in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(i)
		binds.append(bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(i)))
	return {"name": mesh.name, "arrays": mesh.mesh.surface_get_arrays(0), "active": active, "shapes": used,
		"matrices": Baker.skin_matrices(skeleton, mesh.skin), "binds": binds, "expressions": _read_expressions(mesh, shapes)}


## Paso 9.7.3: lo que _morphs necesita de las expr_* de la malla ({} si no tiene): "list" = [[nombre VRM, forma,
## [[peso, forma de una corrección], …]], …] (las correcciones, con el peso que tiene ahora su otra parte), "known" =
## {forma: posiciones} de las que ya están en shapes, "missing" = las demás, "mesh" = la ArrayMesh y "kept" = su copia
## de las formas en la CPU (M21, MeshBaker.kept_shapes: {} si no la tiene).
## Revisión: las que faltan no se piden aquí. La caché de la vista no suele tenerlas (no están activas) y pedirlas lee
## todas las formas del cuerpo en el hilo principal (335–386 ms, justo lo que quitó OPT.3a). M21: las saca _morphs de la
## copia en la CPU (antes, F99, de una caché de las expr_*); sin ella, las lee de la malla (en el hilo, pero también
## para la ventana ~550 ms).
static func _read_expressions(mesh: MeshInstance3D, shapes: Dictionary) -> Dictionary:
	var names := ShapeWeights.shape_names(mesh.mesh)
	var wanted: Array[int] = []
	for i in names.size():
		if ShapeWeights.is_expression(names[i]):
			wanted.append(i)
	if wanted.is_empty():
		return {}
	var known := {}
	var missing: Array[int] = []
	var loaded: Array = Baker._shapes.get(mesh.mesh, [])  # sin caché (o en las piezas) ya se leyeron en este fotograma
	for i in wanted:
		if shapes.has(i):
			known[i] = shapes[i][0]
		elif not loaded.is_empty():
			known[i] = loaded[i][Mesh.ARRAY_VERTEX]
		else:
			missing.append(i)
	var list := []
	for i in wanted:
		if "*" in names[i]:
			continue
		var fixes := []
		for j in wanted:
			var parts := names[j].split("*")
			var other := names.find(parts[1]) if parts.size() == 2 and parts[0] == names[i] else -1
			if other >= 0 and mesh.get_blend_shape_value(other) != 0.0:
				fixes.append([mesh.get_blend_shape_value(other), j])
		list.append([names[i].trim_prefix(ShapeWeights.EXPRESSION_PREFIX), i, fixes])
	return {"list": list, "known": known, "missing": missing, "mesh": mesh.mesh, "kept": Baker.kept_shapes(mesh.mesh)}


## compute_bake, en cualquier hilo: solo arrays. Formas y huesos de cada malla (como MeshBaker.bake), suelo y reposo nuevo.
static func compute_bake(job: Dictionary) -> void:
	for entry: Dictionary in job["meshes"]:
		var arrays: Array = entry["arrays"]
		var vertices: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		Baker.add_shape_arrays(vertices, normals, entry["active"], entry["shapes"])
		if entry.has("rest_matrices"):  # M44: la misma malla en la pose A
			var rest_vertices := vertices.duplicate()
			var rest_normals := normals.duplicate()
			Baker._skin(entry["rest_matrices"], arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], rest_vertices, rest_normals)
			entry["rest_vertices"] = rest_vertices
			entry["rest_normals"] = rest_normals
		Baker._skin(entry["matrices"], arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], vertices, normals)
		entry["vertices"] = vertices
		entry["normals"] = normals
		entry["morphs"] = _morphs(entry)  # paso 9.7.3
	_ride_hair(job)  # M44

	var body_vertices: PackedVector3Array = job["meshes"][0]["vertices"]
	var lowest := INF
	for vertex in body_vertices:  # el suelo lo marca el cuerpo
		lowest = minf(lowest, vertex.y)
	var to_ground := Vector3(0.0, -lowest, 0.0)
	for entry: Dictionary in job["meshes"]:
		var vertices: PackedVector3Array = entry["vertices"]
		for i in vertices.size():
			vertices[i] += to_ground
		entry["vertices"] = vertices
	var posed: Array[Transform3D] = job["posed"]
	var globals: Array[Transform3D] = posed.duplicate()
	for bone in globals.size():  # sin escala y apoyado en el suelo
		globals[bone] = Transform3D(globals[bone].basis.orthonormalized(), globals[bone].origin + to_ground)
	var bases: Dictionary = job["bases"]
	var names: PackedStringArray = job["names"]
	for bone in globals.size():
		if bases.has(names[bone]):
			globals[bone] = Transform3D(bases[names[bone]], globals[bone].origin)
	job["globals"] = globals
	job["to_ground"] = to_ground
	for entry: Dictionary in job["meshes"]:  # D11a: en el reposo nuevo (vértices ya en el suelo)
		var arrays: Array = entry["arrays"]
		(entry["morphs"] as Dictionary).merge(ShoulderCorrectives.compute(entry["vertices"], arrays[Mesh.ARRAY_BONES],
			arrays[Mesh.ARRAY_WEIGHTS], entry["binds"], job["parents"], job["names"], globals))
	_place_lights(job)


## M39b: cada luz, en el sitio de su hueso horneado al que va su pieza (como RigidPiece.to_skinned: pose × sitio + suelo),
## sin escala. «local» = respecto al hueso (o anclaje) en el reposo nuevo; «bone» pasa a ser el nombre.
static func _place_lights(job: Dictionary) -> void:
	var globals: Array[Transform3D] = job["globals"]
	var posed: Array[Transform3D] = job["posed"]
	for entry: Dictionary in job["lights"]:
		var bone: int = entry["bone"]
		var place: Transform3D = posed[bone] * entry["transform"]
		var world := Transform3D(place.basis.orthonormalized(), place.origin + job["to_ground"])
		entry["local"] = globals[bone].affine_inverse() * world
		entry["bone"] = job["names"][bone]


## M44: en pose T, el pelo con cadenas que toca la piel en la pose A (la del editor) va con ella (HairContact).
static func _ride_hair(job: Dictionary) -> void:
	var meshes: Array = job["meshes"]
	var body: Dictionary = meshes[0]
	if not body.has("rest_vertices"):
		return
	for entry: Dictionary in meshes.slice(1):
		if entry.has("rest_vertices"):
			var arrays: Array = entry["arrays"]
			var riders := HairContact.riders(arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], entry["binds"], job["names"])
			var vertices: PackedVector3Array = entry["vertices"]
			HairContact.ride(vertices, entry["rest_vertices"], riders, body["rest_vertices"], body["rest_normals"],
				body["vertices"])
			entry["vertices"] = vertices


## Paso 9.7.3: {nombre VRM: desplazamiento en la pose de la variante} de las expresiones de una malla. Solo arrays y,
## si faltan formas en la caché, leerlas de la copia en la CPU (M21) o de la malla (revisión; desde un hilo vale, como
## en StyleView.refresh_async).
static func _morphs(entry: Dictionary) -> Dictionary:
	var source: Dictionary = entry["expressions"]
	if source.is_empty():
		return {}
	var shapes: Dictionary = source["known"].duplicate()
	var missing: Array[int] = source["missing"]
	var read := Baker.read_shapes(source["mesh"], source["kept"], missing)  # M21: de la copia en la CPU, si la hay
	for shape in missing:
		shapes[shape] = read[shape][0]
	var arrays: Array = entry["arrays"]
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := {}
	for expression: Array in source["list"]:
		var shape: PackedVector3Array = shapes[expression[1]]
		var delta := PackedVector3Array()
		delta.resize(base.size())
		for i in base.size():
			delta[i] = shape[i] - base[i]
		for fix: Array in expression[2]:
			var weight: float = fix[0]
			var correction: PackedVector3Array = shapes[fix[1]]
			for i in base.size():
				delta[i] += weight * (correction[i] - base[i])
		out[expression[0]] = Baker.skinned_deltas(entry["matrices"], arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS],
			delta)
	return out


## finish_bake, en el hilo principal: crea Character → Skeleton3D → mallas (cuerpo, piezas y accesorios, en este orden).
static func finish_bake(job: Dictionary) -> Node3D:
	var globals: Array[Transform3D] = job["globals"]
	var root := Node3D.new()
	root.name = "Character"
	var new_skeleton := _skeleton(job["skeleton_name"], job["names"], job["parents"], globals)
	root.add_child(new_skeleton)
	for entry: Dictionary in job["meshes"]:
		var new_mesh := MeshInstance3D.new()
		new_mesh.name = entry["name"]
		new_mesh.mesh = _mesh(entry["arrays"], entry["vertices"], entry["normals"], entry["morphs"])
		new_mesh.skin = _skin(entry["binds"], globals)
		new_skeleton.add_child(new_mesh)
		new_mesh.skeleton = NodePath("..")
	var posed: Array[Transform3D] = job["posed"]
	for accessory: Dictionary in job["accessories"]:
		var instance := MeshInstance3D.new()  # RigidPiece.to_skinned solo lee nombre, malla y transform
		instance.name = accessory["name"]
		instance.mesh = accessory["mesh"]
		instance.transform = accessory["transform"]
		var bone: int = accessory["bone"]
		var skinned := RigidPiece.to_skinned(instance, bone, posed[bone], globals[bone], job["to_ground"])
		instance.free()
		new_skeleton.add_child(skinned)
		skinned.skeleton = NodePath("..")
	return root


## {nombre de hueso: Basis} con el giro de reposo global de cada hueso de SkeletonProfileHumanoid
## (el de su pose de referencia encadenado con los de sus padres).
static func profile_global_bases() -> Dictionary:
	var profile := SkeletonProfileHumanoid.new()
	var bases := {}
	for i in profile.bone_size:
		var basis := Basis.IDENTITY
		var bone := i
		while bone >= 0:
			basis = profile.get_reference_pose(bone).basis * basis
			bone = profile.find_bone(profile.get_bone_parent(bone))
		bases[String(profile.get_bone_name(i))] = basis.orthonormalized()  # encadenar acumula error: sin esto la escala no es 1
	return bases


static func _set_rest_pose(skeleton: Skeleton3D) -> void:
	for bone in skeleton.get_bone_count():
		var rest := skeleton.get_bone_rest(bone)
		skeleton.set_bone_pose_position(bone, rest.origin)
		skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion())


static func _skeleton(skeleton_name: StringName, names: PackedStringArray, parents: PackedInt32Array,
		globals: Array[Transform3D]) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = skeleton_name
	for bone in names.size():
		skeleton.add_bone(names[bone])
	for bone in names.size():
		var parent := parents[bone]
		var rest := globals[bone] if parent < 0 else globals[parent].affine_inverse() * globals[bone]
		skeleton.set_bone_parent(bone, parent)
		skeleton.set_bone_rest(bone, rest)
		skeleton.set_bone_pose_position(bone, rest.origin)
		skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion())
		skeleton.set_bone_pose_scale(bone, Vector3.ONE)
	return skeleton


## Mismos binds y en el mismo orden que la Skin original: los índices de hueso de la malla siguen valiendo.
static func _skin(binds: PackedInt32Array, globals: Array[Transform3D]) -> Skin:
	var skin := Skin.new()
	for bone in binds:
		skin.add_bind(bone, globals[bone].affine_inverse())
	return skin


## arrays: los de la malla del editor leídos en prepare_bake (UV, color `garment`, índices, huesos y pesos, tal cual).
## morphs (paso 9.7.3): las expresiones de la malla, ya en la pose (vacío: sin formas, como antes).
static func _mesh(source_arrays: Array, vertices: PackedVector3Array, normals: PackedVector3Array,
		morphs := {}) -> ArrayMesh:
	var arrays := source_arrays.duplicate()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	return Baker.with_morphs(arrays, morphs)
