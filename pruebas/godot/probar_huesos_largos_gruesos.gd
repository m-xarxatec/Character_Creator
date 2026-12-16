extends SceneTree
# D14 (ficha ruta/pasos/D14_huesos_largos_gruesos.md): «Hueso largo» y «Hueso grueso» de brazos y piernas (limb_bones.gd).
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_huesos_largos_gruesos.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/huesos_largos/ (los .glb del neutro y de los extremos).
# Que detecta el fallo: en LimbBones.apply, no mover el reposo del hueso siguiente -> fallan los largos y la envergadura;
# con la escala en la pose en vez de en el bind -> falla la palma con el codo doblado.

const MAX_MM := 0.1  # largos y distancias entre articulaciones
const GIRTH_TOLERANCE := 0.03  # PROVISIONAL: grosor medio alrededor del eje frente al factor pedido (medido: hasta 0,6 %)
const PALM_DEG := 0.1  # ángulos de un triángulo de la palma con el codo a 90°
const FLIP_EXTRA := 10  # PROVISIONAL: triángulos que se dan la vuelta en los extremos respecto al neutro (medido 3 y 4)
const T_DEG := 1.0  # el brazo del .glb en pose T, horizontal
## sha256 medidos con el código de antes de D14 (2026-12-16): malla horneada en el editor (vértices + normales) y .glb.
const NEUTRAL_SHA := {
	"A": ["b66d70cd748b19c399656ea38f9f3d42c7ea4960a5c2119749004c435795246d", "66ab546d108ea7ff27638038d1245e26039d6dc84d58aaa880cc3a220b5b5227"],
	"T": ["ffef7d07baa6702334810af36fc12164f971b16f65b8d0f639fc2ea0d145713c", "0437c9cce0ba4e6b98f00b2d8ad44e8d2746d54486b39090160a5fbf07ed23bc"]}
## Otro cuerpo (sin barras nuevas) y su .glb de antes: D14b (pies al suelo en el editor) no cambia el .glb.
const OTHER := {"leg_length": 1.0, "height": 0.0, "arm_length": 0.8, "hand_size_l": 0.9, "thigh": 0.2}
const OTHER_GLB := {"A": "7d1685849032c012bb75b94ed317085d1f911ca2c555e7104def184499d6198f",
	"T": "a2225a3bae8b243af32b7058438f25738ab24dd6a18fc1dd5f653ca9d8a99564"}
const NEW_KEYS := ["arm_bone_length", "arm_bone_girth", "leg_bone_length", "leg_bone_girth"]
## Barra → [huesos que estira, factor a 0, factor a 1] (deslizadores.csv).
const BARS := {"arm_bone_length": ["Arm", 0.7, 1.3], "arm_bone_girth": ["Arm", 0.7, 1.6],
	"leg_bone_length": ["Leg", 0.7, 1.3], "leg_bone_girth": ["Leg", 0.75, 1.4]}
const CHAIN := {"Arm": ["UpperArm", "LowerArm", "Hand"], "Leg": ["UpperLeg", "LowerLeg", "Foot"]}

var failures := 0
var addon: String
var out: String
var species
var updater
var baker: GDScript
var shapes: GDScript


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	out = root_dir.path_join("pruebas/fase_3/salida/huesos_largos")
	DirAccess.make_dir_recursive_absolute(out)
	baker = load(addon.path_join("mesh_baker.gd"))
	shapes = load(addon.path_join("shape_weights.gd"))
	species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	await process_frame
	await process_frame
	updater = load(addon.path_join("character_updater.gd")).new(species)
	_check_neutral()
	_check_preset(root_dir)
	_check_bars()
	_check_sides()
	_check_span()
	_check_palm()
	await _check_glb()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _sha(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()


func _glb_sha(t_pose: bool, name: String) -> String:
	var path := out.path_join(name + ".glb")
	load(addon.path_join("glb_exporter.gd")).save(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], path, t_pose)
	return FileAccess.get_sha256(path)


func _check_neutral() -> void:
	for pose: String in NEUTRAL_SHA:
		updater.update({}, pose == "T")
		var baked: Dictionary = baker.bake(species.mesh, species.skeleton)
		var bytes: PackedByteArray = (baked["vertices"] as PackedVector3Array).to_byte_array() \
			+ (baked["normals"] as PackedVector3Array).to_byte_array()
		check("neutro, pose %s: la malla del editor, idéntica a la de antes (sha256)" % pose, _sha(bytes) == NEUTRAL_SHA[pose][0])
		check("neutro, pose %s: el .glb sin pelo, idéntico al de antes (sha256)" % pose,
			_glb_sha(pose == "T", "neutro_" + pose.to_lower()) == NEUTRAL_SHA[pose][1])
		updater.update(OTHER, pose == "T")
		check("otro cuerpo sin barras nuevas, pose %s: el .glb idéntico al de antes (sha256)" % pose,
			_glb_sha(pose == "T", "otro_" + pose.to_lower()) == OTHER_GLB[pose])


func _check_preset(root_dir: String) -> void:
	var preset: GDScript = load(addon.path_join("preset.gd"))
	var text := FileAccess.get_file_as_string(root_dir.path_join("godot/datos/humana/presets/anime.json"))
	var data: Dictionary = JSON.parse_string(text)
	var keys := []
	for id: String in NEW_KEYS:
		keys.append_array([id + "_l", id + "_r"])
	check("anime.json lleva las 8 claves nuevas a 0,5", keys.all(func(k: String) -> bool: return data["valores"].get(k) == 0.5))
	for key: String in keys:
		data["valores"].erase(key)
	var old: Dictionary = preset.from_dict(data, "humana", species.sliders)
	check("un preset viejo (sin ellas) carga sin desconocidas y con las nuevas en neutro", old.get("error", "") == ""
		and old["desconocidas"].is_empty() and keys.all(func(k: String) -> bool: return old["valores"][k] == 0.5))


func _joints() -> Array[Transform3D]:
	return baker.global_poses(species.skeleton)


func _joint(globals: Array, bone: String) -> Vector3:
	return globals[species.skeleton.find_bone(bone)].origin


## Largo de la cadena de un lado (cabeza del primero → cabeza del último), en metros.
func _length(globals: Array, limb: String, side: String) -> float:
	var chain: Array = CHAIN[limb]
	return _joint(globals, side + chain[0]).distance_to(_joint(globals, side + chain[1])) \
		+ _joint(globals, side + chain[1]).distance_to(_joint(globals, side + chain[2]))


## Distancia media al eje del hueso de los vértices con más de 0,9 de peso en él (malla horneada).
func _girth(vertices: PackedVector3Array, globals: Array, bone: String, next: String) -> float:
	var arrays: Array = species.mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bind := _bind_of(bone)
	var head := _joint(globals, bone)
	var axis := (_joint(globals, next) - head).normalized()
	var total := 0.0
	var count := 0
	for i in vertices.size():
		for k in range(4 * i, 4 * i + 4):
			if bones[k] == bind and weights[k] > 0.9:
				var p := vertices[i] - head
				total += (p - axis * p.dot(axis)).length()
				count += 1
	return total / maxi(count, 1)


func _bind_of(bone: String) -> int:
	var skin: Skin = species.mesh.skin
	for i in skin.get_bind_count():
		if skin.get_bind_bone(i) == species.skeleton.find_bone(bone):
			return i
	return -1


func _check_bars() -> void:
	updater.update({}, false)
	var base := _joints()
	var base_vertices: PackedVector3Array = baker.bake(species.mesh, species.skeleton)["vertices"]
	var base_torso := _joint(base, "Hips").distance_to(_joint(base, "Head"))
	for id: String in BARS:
		var limb: String = BARS[id][0]
		var chain: Array = CHAIN[limb]
		for end in [0, 1]:
			var factor: float = BARS[id][1 + end]
			updater.update({id + "_l": float(end)}, false)
			var now := _joints()
			var label := "%s_l = %d (×%.2f): " % [id, end, factor]
			var length_factor := factor if id.ends_with("length") else 1.0
			var length := _length(now, limb, "Left")
			check(label + "largo de la extremidad izquierda × %.2f (± %.1f mm)" % [length_factor, MAX_MM],
				absf(length - _length(base, limb, "Left") * length_factor) * 1000.0 < MAX_MM, "%.1f cm" % (length * 100.0))
			check(label + "la derecha no cambia", absf(_length(now, limb, "Right") - _length(base, limb, "Right")) * 1000.0 < MAX_MM)
			var end_bone: String = "Left" + chain[2]
			var child: String = "LeftMiddleProximal" if limb == "Arm" else "LeftToes"
			check(label + "la mano o el pie no cambian de tamaño", absf(_joint(now, end_bone).distance_to(_joint(now, child))
				- _joint(base, end_bone).distance_to(_joint(base, child))) * 1000.0 < MAX_MM)
			check(label + "el tronco no cambia", absf(_joint(now, "Hips").distance_to(_joint(now, "Head")) - base_torso) * 1000.0 < MAX_MM)
			if id.ends_with("girth"):
				var vertices: PackedVector3Array = baker.bake(species.mesh, species.skeleton)["vertices"]
				for k in 2:
					var bone: String = "Left" + chain[k]
					var next: String = "Left" + chain[k + 1]
					var ratio := _girth(vertices, now, bone, next) / _girth(base_vertices, base, bone, next)
					print("  MEDIDA %s grosor de %s ×%.4f (pedido ×%.2f)" % [label, bone, ratio, factor])
					check(label + "grosor medio de %s × %.2f (± %d %%)" % [bone, factor, roundi(GIRTH_TOLERANCE * 100)],
						absf(ratio / factor - 1.0) < GIRTH_TOLERANCE, "×%.3f" % ratio)


func _check_sides() -> void:
	updater.update({"arm_bone_length_l": 1.0, "arm_bone_length_r": 0.0}, false)
	var now := _joints()
	var ratio := _length(now, "Arm", "Left") / _length(now, "Arm", "Right")
	check("brazo izq. a 1 y der. a 0: el izquierdo mide 1,3/0,7 del derecho", absf(ratio - 1.3 / 0.7) < 0.001, "%.4f" % ratio)
	var values: Dictionary = load(addon.path_join("proportions.gd")).neutral_values(species.sliders)
	check("los 8 valores nuevos son de Proporción (18 con los de antes)", values.size() == 18 and NEW_KEYS.all(
		func(id: String) -> bool: return values.has(id + "_l") and values.has(id + "_r")), str(values.size()))
	values["leg_bone_length_r"] = 0.6
	shapes.set_value(values, "leg_bone_length_l", 0.7, true, true)
	check("simetría relativa (F10): mover el izquierdo +0,2 sube el derecho a 0,8", is_equal_approx(values["leg_bone_length_r"], 0.8))
	var roll: Dictionary = load(addon.path_join("random_roll.gd")).values(values, species.sliders, _rng(5))
	check("Aleatorio (F6) las mueve, igual en los dos lados", roll["arm_bone_girth_l"] != 0.5
		and roll["arm_bone_girth_l"] == roll["arm_bone_girth_r"])
	var locked: Dictionary = load(addon.path_join("random_roll.gd")).values(values, species.sliders, _rng(5), ["Brazos"])
	check("con candado en Brazos no se mueven", locked["arm_bone_girth_l"] == 0.5)
	values["arm_bone_length_l"] = 0.7
	var big: Dictionary = load(addon.path_join("exaggerate.gd")).values(values, species.sliders, 2.0)
	check("Exageración (M41) ×2: 0,7 → 0,9", is_equal_approx(big["arm_bone_length_l"], 0.9))


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _check_span() -> void:
	var lengths: GDScript = load(addon.path_join("body_lengths.gd"))
	updater.update({}, true)
	var base := _joints()
	var before: float = lengths.measure(baker.bake(species.mesh, species.skeleton)["vertices"], species.skeleton)["span"]
	updater.update({"arm_bone_length_l": 1.0, "arm_bone_length_r": 1.0}, true)
	var after: float = lengths.measure(baker.bake(species.mesh, species.skeleton)["vertices"], species.skeleton)["span"]
	var expected := 0.3 * (_length(base, "Arm", "Left") + _length(base, "Arm", "Right"))
	check("medidas (F5): la envergadura crece lo que crecen los brazos (± %.1f mm)" % MAX_MM,
		absf(after - before - expected) * 1000.0 < MAX_MM, "%.1f → %.1f cm" % [before * 100.0, after * 100.0])


func _check_palm() -> void:
	var extreme := {"arm_bone_length_l": 1.0, "arm_bone_girth_l": 1.0}
	updater.update(extreme, false)
	var palm: PackedInt32Array = _palm_triangle()
	var straight := _angles(baker.bake(species.mesh, species.skeleton)["vertices"], palm)
	var elbow: int = species.skeleton.find_bone("LeftLowerArm")
	var turn := Quaternion(Vector3.RIGHT, deg_to_rad(90.0))
	species.skeleton.set_bone_pose_rotation(elbow, species.skeleton.get_bone_pose_rotation(elbow) * turn)
	var bent := _angles(baker.bake(species.mesh, species.skeleton)["vertices"], palm)
	var worst := 0.0
	for k in 3:
		worst = maxf(worst, absf(bent[k] - straight[k]))
	check("codo a 90° con brazo largo y grueso: la palma no se cizalla (< %.1f°)" % PALM_DEG, worst < PALM_DEG, "%.4f°" % worst)
	updater.update({}, false)


## Un triángulo cuyos tres vértices van al 100 % a LeftHand.
func _palm_triangle() -> PackedInt32Array:
	var arrays: Array = species.mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var hand := _bind_of("LeftHand")
	var only_hand := func(v: int) -> bool: return bones[4 * v] == hand and weights[4 * v] > 0.999
	for i in range(0, indices.size(), 3):
		if only_hand.call(indices[i]) and only_hand.call(indices[i + 1]) and only_hand.call(indices[i + 2]):
			return indices.slice(i, i + 3)
	return PackedInt32Array([0, 1, 2])


func _angles(vertices: PackedVector3Array, tri: PackedInt32Array) -> Array[float]:
	var result: Array[float] = []
	for k in 3:
		var a := vertices[tri[k]]
		result.append(rad_to_deg((vertices[tri[(k + 1) % 3]] - a).angle_to(vertices[tri[(k + 2) % 3]] - a)))
	return result


func _check_glb() -> void:
	var exporter: GDScript = load(addon.path_join("glb_exporter.gd"))
	var checks: GDScript = load(addon.path_join("character_checks.gd"))
	var sockets: Array = species.manifest["bones"]["sockets"]
	updater.update({}, true)
	var neutral: Node3D = exporter.build(species.mesh, species.skeleton, sockets, true)
	var neutral_worst: String = checks.worst(checks.run(neutral, species.manifest))
	var neutral_tris := _faces(neutral)
	neutral.free()
	for end in [0.0, 1.0]:
		var values := {}
		for id: String in NEW_KEYS:
			values[id + "_l"] = end
			values[id + "_r"] = 1.0 - end  # un lado distinto del otro
		updater.update(values, true)
		var label := "extremos (izq. %d, der. %d): " % [end, 1.0 - end]
		var built: Node3D = exporter.build(species.mesh, species.skeleton, sockets, true)
		check(label + "las reglas del personaje exportado, como el neutro (%s)" % neutral_worst,
			checks.worst(checks.run(built, species.manifest)) == neutral_worst)
		var flips := _flips(neutral_tris, _faces(built))
		print("  MEDIDA %striángulos dados la vuelta respecto al neutro: %d" % [label, flips])
		check(label + "como mucho %d triángulos dados la vuelta" % FLIP_EXTRA, flips <= FLIP_EXTRA, str(flips))
		built.free()
		var path := out.path_join("extremo_%d.glb" % end)
		exporter.save(species.mesh, species.skeleton, sockets, path, true)
		await _check_file(path, label)
	updater.update({}, false)


## Normales de cara (sin normalizar) de la malla del cuerpo de un personaje horneado.
func _faces(character: Node3D) -> PackedVector3Array:
	var mesh: MeshInstance3D = character.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		faces.append((vertices[indices[i + 1]] - a).cross(vertices[indices[i + 2]] - a))
	return faces


func _flips(before: PackedVector3Array, after: PackedVector3Array) -> int:
	var count := 0
	for i in before.size():
		if before[i].dot(after[i]) <= 0.0:
			count += 1
	return count


func _check_file(path: String, label: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	check(label + "el .glb se vuelve a leer", document.append_from_file(path, state) == OK)
	var scene: Node3D = document.generate_scene(state)
	root.add_child(scene)
	await process_frame
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var humanoid := range(skeleton.get_bone_count()).filter(func(b: int) -> bool:
		return not String(skeleton.get_bone_name(b)).begins_with("socket_")).size()
	check(label + "56 huesos (sin los anclajes)", humanoid == 56, str(humanoid))
	var unit := range(skeleton.get_bone_count()).all(func(b: int) -> bool:
		return skeleton.get_bone_rest(b).basis.get_scale().is_equal_approx(Vector3.ONE))
	check(label + "huesos con escala 1", unit)
	var rest: Array[Transform3D] = []
	for b in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(b))
	var arm: Vector3 = rest[skeleton.find_bone("LeftHand")].origin - rest[skeleton.find_bone("LeftUpperArm")].origin
	check(label + "pose T: el brazo izquierdo horizontal (< %.0f°)" % T_DEG, rad_to_deg(arm.angle_to(Vector3.RIGHT)) < T_DEG)
	var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var weights: PackedFloat32Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
	var valid := weights.size() % 4 == 0
	for i in range(0, weights.size(), 4):
		valid = valid and absf(weights[i] + weights[i + 1] + weights[i + 2] + weights[i + 3] - 1.0) < 0.01
	check(label + "4 pesos por vértice que suman 1", valid)
	_check_clip(skeleton, label)
	scene.queue_free()


## Un clip de la biblioteca pasado al .glb: la distancia entre articulaciones no cambia (sin cizalla).
func _check_clip(skeleton: Skeleton3D, label: String) -> void:
	var root_dir := addon.path_join("../../..").simplify_path()
	var animations = load(addon.path_join("animation_set.gd")).new()
	if animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json")):
		check(label + "biblioteca de animaciones", false, animations.error)
		return
	root.add_child(animations.scene)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, skeleton, animations.bones, animations.hips)
	retarget.capture()
	animations.play("caminar")
	var pairs := []
	for side: String in ["Left", "Right"]:
		for limb: String in CHAIN:
			pairs.append([side + CHAIN[limb][0], side + CHAIN[limb][1]])
			pairs.append([side + CHAIN[limb][1], side + CHAIN[limb][2]])
	var start := _distances(skeleton, pairs)
	var worst := 0.0
	var moved := 0.0
	for step in 10:
		animations.seek(animations.length() * step / 10.0)
		retarget.apply()
		var now := _distances(skeleton, pairs)
		for k in now.size():
			worst = maxf(worst, absf(now[k] - start[k]))
		moved = maxf(moved, skeleton.get_bone_pose_rotation(skeleton.find_bone("LeftUpperLeg")).angle_to(
			skeleton.get_bone_rest(skeleton.find_bone("LeftUpperLeg")).basis.get_rotation_quaternion()))
	check(label + "«caminar»: la pierna se mueve y la distancia entre articulaciones no cambia (< %.1f mm)" % MAX_MM,
		moved > 0.1 and worst * 1000.0 < MAX_MM, "%.4f mm" % (worst * 1000.0))
	animations.scene.queue_free()


func _distances(skeleton: Skeleton3D, pairs: Array) -> PackedFloat32Array:
	var globals: Array[Transform3D] = baker.global_poses(skeleton)
	var result := PackedFloat32Array()
	for pair: Array in pairs:
		result.append(globals[skeleton.find_bone(pair[0])].origin.distance_to(globals[skeleton.find_bone(pair[1])].origin))
	return result
