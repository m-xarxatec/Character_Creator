extends SceneTree
# Paso F12 (ficha `ruta/pasos/F12_fisica_por_peinado.md`): física por peinado y pelo largo que no entra en el cuerpo.
# (1) `HairPhysics.settings_of` lee «fisica» de pack.json (un «arrastre» de 0,6 da `freno` 0,6); sin valores da {}. (2) Sin valores,
# el pelo se mueve igual que con `attach` sin ajustes (los de hoy). (3) Con otro arrastre, la punta se mueve distinto.
# (4) Pelo largo (long01) al inclinar la cabeza y girar el tronco: lo que más entra una articulación de las
# cadenas en la piel del cuerpo (de más que quieta) y en las colisiones del simulador. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_fisica_por_peinado.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en HairPhysics.refit, sin `_inflate` -> falla «entra en la piel» (long01 32,5 mm);
# en HairScene.measure, no pasar los «ajustes» -> falla «la .tscn exportada lleva el arrastre del peinado»;
# `settings_of` que devuelve {} -> fallan «lee el arrastre» y «la .tscn exportada lleva el arrastre del peinado».
# F118: se quitó el peinado de muestra con «fisica» (arrastre 0,6); el arrastre de la .tscn se prueba con un simulador de 0,6.

## PROVISIONAL: lo que más entra en la piel una articulación al moverse. Medido el 2026-12-06: long01 7,0 mm (sin F12 32,5).
const SKIN_MM := {"long01": 10.0}
const EXPORT_DRAG := 0.6  # arrastre con el que se prueba la .tscn exportada (long01 no trae «fisica» en su pack)
const SINK_MM := 5.0  # el de probar_fisica_pelo con la cabeza a ×1
const SAME_MM := 0.01  # sin valores: la punta, igual que antes
const DIFFERENT_MM := 5.0  # PROVISIONAL: con otro arrastre, la punta cambia al menos esto
const DT := 1.0 / 60.0
const MOVE_FRAMES := 60  # 1 s: inclina la cabeza y gira el tronco, y vuelve
const EVERY := 3
const CELL := 0.05
const OUTPUT := "res://salida/fisica_por_peinado/"
var failures := 0
var root_dir: String
var addon: String
var library
var physics: GDScript


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	physics = load(addon.path_join("hair_physics.gd"))
	library = load(addon.path_join("pack_library.gd")).new()
	for warning: String in library.scan(PackedStringArray([root_dir.path_join("godot/packs")])):
		print("ERROR: ", warning)
	await process_frame
	_check_settings()
	await _check_hair("makehuman", "long01")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_settings() -> void:
	check("sin «fisica», sin valores", physics.settings_of({"fisica": []}).is_empty())
	var read: Dictionary = physics.settings_of({"fisica": [{"arrastre": EXPORT_DRAG}]})
	check("lee el arrastre de «fisica»", read == {"freno": EXPORT_DRAG}, str(read))
	var odd: Dictionary = physics.settings_of({"fisica": [{"raiz": "x", "rigidez": 3.0}, {"arrastre": 7, "gravedad": "a"}]})
	check("salta la de una cadena, recorta y descarta lo que no es número", odd == {"freno": 1.0}, str(odd))


func _check_hair(pack: String, id: String) -> void:
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		return
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	updater.update({}, false)
	var pieces: GDScript = load(addon.path_join("body_piece.gd"))
	var mesh: MeshInstance3D = pieces.attach(library.load_piece(pack, id), skeleton)
	pieces.follow(mesh, species.mesh)
	var chains: Array[PackedStringArray] = load(addon.path_join("hair_chains.gd")).build(mesh, skeleton)
	var card: Dictionary = library.piece(pack, id)
	var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh, physics.settings_of(card))
	check("%s: hay simulador" % id, simulator != null)
	if simulator == null:
		species.scene.free()
		return
	var expected: float = physics.settings_of(card).get("freno", physics.DEFAULTS["freno"])
	check("%s: arrastre de su ficha" % id, is_equal_approx(simulator.get_joint_drag(0, 0), expected),
		"%.2f" % simulator.get_joint_drag(0, 0))
	var custom: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh, {"freno": EXPORT_DRAG})
	_check_export(id, custom, species, mesh, EXPORT_DRAG)
	custom.free()
	var run: Dictionary = await _move(skeleton, simulator, chains, species.mesh)
	print("  MEDIDA %s: al moverse entra en la piel %.1f mm, en las colisiones %.1f mm" % [id, run["skin"], run["sink"]])
	check("%s: entra en la piel" % id, run["skin"] <= SKIN_MM[id], "%.1f mm (límite %.0f)" % [run["skin"], SKIN_MM[id]])
	check("%s: entra en las colisiones" % id, run["sink"] <= SINK_MM, "%.1f mm" % run["sink"])
	var today: Dictionary = await _move(skeleton, physics.attach(skeleton, chains, species.mesh), chains, species.mesh)
	var other: Dictionary = await _move(skeleton, physics.attach(skeleton, chains, species.mesh,
		physics.settings_of({"fisica": [{"arrastre": 0.9}]})), chains, species.mesh)
	var same := _gap(run["tips"], today["tips"])
	var different := _gap(other["tips"], today["tips"])
	print("  MEDIDA %s: punta sin valores frente a hoy %.3f mm; con arrastre 0,9, %.1f mm" % [id, same, different])
	check("%s: sin valores se mueve como hoy" % id, same <= SAME_MM, "%.3f mm" % same)
	check("%s: con otro arrastre se mueve distinto" % id, different >= DIFFERENT_MM, "%.1f mm" % different)
	species.scene.free()


## Exporta como PE.5 (GlbExporter + HairScene) y mira que la .tscn lleva el arrastre del peinado en cada cadena.
func _check_export(id: String, simulator: SpringBoneSimulator3D, species, mesh: MeshInstance3D, drag: float) -> void:
	var scene_script: GDScript = load(addon.path_join("hair_scene.gd"))
	var exporter: GDScript = load(addon.path_join("glb_exporter.gd"))
	var hair: Dictionary = scene_script.read(simulator)
	var job: Dictionary = exporter.prepare(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], true, [mesh])
	exporter.compute(job)
	var character: Node3D = exporter.finish(job)
	var copied: SpringBoneSimulator3D = scene_script.measure(hair, character)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var glb := ProjectSettings.globalize_path(OUTPUT + id + ".glb")
	var written: bool = exporter.write(character, job["toon"], glb) == OK and load(addon.path_join("export_scene.gd")).save(glb, {}, scene_script.prepare(copied)) == OK  # F40
	copied.free()
	var text := FileAccess.get_file_as_string(glb.get_basename() + ".tscn")
	var found := RegEx.create_from_string("settings/\\d+/drag/value = ([0-9.e-]+)").search_all(text)
	var all := found.size() == simulator.setting_count and found.all(
		func(m: RegExMatch) -> bool: return is_equal_approx(float(m.get_string(1)), drag))
	check("%s: la .tscn exportada lleva el arrastre del peinado" % id, written and all,
		str(found.map(func(m: RegExMatch) -> String: return m.get_string(1))))


## Inclina la cabeza (adelante y a un lado) y gira el tronco, y vuelve. Mide la piel, las colisiones y las puntas.
func _move(skeleton: Skeleton3D, simulator: SpringBoneSimulator3D, chains: Array[PackedStringArray],
		body: MeshInstance3D) -> Dictionary:
	var joints := PackedInt32Array()
	var tips := PackedInt32Array()
	for chain in chains:
		for bone_name in chain:
			joints.append(skeleton.find_bone(bone_name))
		tips.append(skeleton.find_bone(chain[chain.size() - 1]))
	var turns := {"Neck": Vector3(0.5, 0.0, 0.35), "Spine": Vector3(0.0, 0.6, 0.0), "Chest": Vector3(0.25, 0.4, 0.0)}
	var rest := {}
	for bone_name: String in turns:
		rest[bone_name] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone_name))
	var skin := _prepare(body, skeleton)
	var samples: Array = []
	var seen := {"sink": -INF, "tips": []}
	var on_update := func() -> void:
		var globals: Array[Transform3D] = []
		for b in skeleton.get_bone_count():
			globals.append(skeleton.get_bone_global_pose(b))
		samples.append(globals)
		for bone in joints:
			seen["sink"] = maxf(seen["sink"], _sink(simulator, globals[bone].origin))
		for tip in tips:
			seen["tips"].append(globals[tip].origin)
	simulator.reset()
	skeleton.skeleton_updated.connect(on_update)
	await _step(skeleton)  # quieto
	for f in MOVE_FRAMES:
		var amount := sin(PI * (f + 1) / MOVE_FRAMES)
		for bone_name: String in turns:
			var angles: Vector3 = turns[bone_name] * amount
			skeleton.set_bone_pose_rotation(skeleton.find_bone(bone_name), Quaternion.from_euler(angles) * rest[bone_name])
		await _step(skeleton)
	skeleton.skeleton_updated.disconnect(on_update)
	for bone_name: String in turns:
		skeleton.set_bone_pose_rotation(skeleton.find_bone(bone_name), rest[bone_name])
	simulator.free()
	var quiet := _depths(joints, samples[0], _skin(skin, samples[0]))
	var worst := 0.0
	for s in range(1, samples.size(), EVERY):
		var depth := _depths(joints, samples[s], _skin(skin, samples[s]))
		for k in depth.size():
			worst = maxf(worst, depth[k] - maxf(quiet[k], 0.0))
	return {"skin": worst * 1000.0, "sink": seen["sink"] * 1000.0, "tips": seen["tips"]}


func _step(skeleton: Skeleton3D) -> void:
	skeleton.advance(DT)
	await process_frame


## La mayor distancia entre dos recorridos de las puntas, en mm.
func _gap(a: Array, b: Array) -> float:
	var worst := 0.0
	for i in mini(a.size(), b.size()):
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst * 1000.0 if a.size() == b.size() else INF


## Lo que más entra el punto en alguna colisión del simulador (negativo = fuera de todas).
func _sink(simulator: SpringBoneSimulator3D, point: Vector3) -> float:
	var worst := -INF
	for shape in simulator.get_children():
		var place: Transform3D = shape.global_transform
		if shape is SpringBoneCollisionCapsule3D:
			var axis := place.basis.y.normalized()
			var half: float = shape.height * 0.5 - shape.radius
			var t := clampf((point - place.origin).dot(axis), -half, half)
			worst = maxf(worst, shape.radius - point.distance_to(place.origin + axis * t))
		elif shape is SpringBoneCollisionSphere3D:
			worst = maxf(worst, shape.radius - point.distance_to(place.origin))
	return worst


## Lo que hace falta para poner la piel del cuerpo por CPU (con las formas puestas).
func _prepare(mesh: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var arrays := mesh.mesh.surface_get_arrays(0)
	load(addon.path_join("mesh_baker.gd"))._add_shapes(mesh, arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], {})
	var binds := PackedInt32Array()
	for i in mesh.skin.get_bind_count():
		binds.append(skeleton.find_bone(mesh.skin.get_bind_name(i)) if mesh.skin.get_bind_bone(i) < 0 else mesh.skin.get_bind_bone(i))
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	return {"v": arrays[Mesh.ARRAY_VERTEX], "n": arrays[Mesh.ARRAY_NORMAL], "bones": bones, "binds": binds,
		"weights": arrays[Mesh.ARRAY_WEIGHTS], "skin": mesh.skin,
		"per": bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()}


## Posiciones y normales de la piel con la pose dada.
func _skin(data: Dictionary, globals: Array) -> Array:
	var mats: Array[Transform3D] = []
	for i in data["skin"].get_bind_count():
		mats.append(globals[data["binds"][i]] * data["skin"].get_bind_pose(i))
	var v: PackedVector3Array = data["v"]
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	for i in v.size():
		var p := Vector3.ZERO
		var q := Vector3.ZERO
		for k in range(data["per"] * i, data["per"] * i + data["per"]):
			p += data["weights"][k] * (mats[data["bones"][k]] * v[i])
			q += data["weights"][k] * (mats[data["bones"][k]].basis * data["n"][i])
		out_v.append(p)
		out_n.append(q.normalized())
	return [out_v, out_n]


## Por articulación, cuánto entra en la piel (por la normal del vértice más cercano; -1 si está lejos).
func _depths(joints: PackedInt32Array, globals: Array, body: Array) -> PackedFloat32Array:
	var grid := {}
	for i in body[0].size():
		var key := Vector3i((body[0][i] / CELL).floor())
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		grid[key].append(i)
	var depth := PackedFloat32Array()
	for bone in joints:
		var p: Vector3 = globals[bone].origin
		var c := Vector3i((p / CELL).floor())
		var best := CELL * CELL
		var near := -1
		for d in [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
				Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			for i in grid.get(c + d, PackedInt32Array()):
				if p.distance_squared_to(body[0][i]) < best:
					best = p.distance_squared_to(body[0][i])
					near = i
		var inside: float = (body[0][near] - p).dot(body[1][near]) if near >= 0 else -1.0
		depth.append(inside if near >= 0 and inside > 0.7 * sqrt(best) else -1.0)
	return depth
