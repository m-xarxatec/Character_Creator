extends SceneTree
# Paso F49 (ficha `ruta/pasos/F49_pelo_al_atacar.md`): al cambiar de clip la pose pasa suave (PoseRetarget.BLEND).
# long01 y la trenza con «Reposo» -> «Atacar» -> «Reposo», sin y con mezcla (como BodyView): (1) el mayor cambio de un
# hueso del cuerpo entre dos fotogramas al cambiar de clip baja mucho (sin mezcla, la pose salta de golpe); (2) lo que
# más entra una articulación del pelo en la piel (de más que quieta; la medida de probar_fisica_por_peinado), anotado;
# (3) con «Caminar» sin cambiar de clip, el pelo se mueve igual con el código de la mezcla que sin él. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pelo_al_atacar.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en PoseRetarget.start_blend, no poner `blend_left` -> fallan «sin saltos al cambiar de clip».

const JUMP_MM := 40.0  # PROVISIONAL: salto máximo de un hueso del cuerpo al cambiar de clip; medido 30,2 (sin mezcla 423,5)
const SAME_MM := 0.01  # «Caminar»: puntas iguales con y sin el código de la mezcla
const DT := 1.0 / 60.0
const WARM := 30  # fotogramas de «Reposo» antes del ataque
const AFTER := 60  # fotogramas de «Reposo» después
const BODY_FRAMES := 3  # fotogramas desde el cambio de clip en que se mira el salto del cuerpo (después, es el golpe)
const HAIR_FRAMES := 15  # y el del pelo, que reacciona más tarde
const EVERY := 2
const CELL := 0.05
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
	await _check_hair("makehuman", "long01")
	await _check_hair("claude_pelo", "cabello_trenza")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_hair(pack: String, id: String) -> void:
	var off: Dictionary = await _run(pack, id, ["reposo", "atacar", "reposo"], false)
	var on: Dictionary = await _run(pack, id, ["reposo", "atacar", "reposo"], true)
	print("  MEDIDA %s salto del cuerpo al cambiar (empezar/acabar): sin mezcla %.1f/%.1f mm, con mezcla %.1f/%.1f mm" % [
		id, off["jumps"][0], off["jumps"][1], on["jumps"][0], on["jumps"][1]])
	check("%s: sin saltos al cambiar de clip" % id, maxf(on["jumps"][0], on["jumps"][1]) <= JUMP_MM,
		"%.1f mm (límite %.0f)" % [maxf(on["jumps"][0], on["jumps"][1]), JUMP_MM])
	print("  MEDIDA %s salto del pelo al cambiar: sin mezcla %.1f/%.1f mm, con mezcla %.1f/%.1f mm" % [
		id, off["hair_jumps"][0], off["hair_jumps"][1], on["hair_jumps"][0], on["hair_jumps"][1]])
	print("  MEDIDA %s al atacar: entra en la piel %.1f mm sin mezcla, %.1f mm con mezcla" % [id, off["skin"], on["skin"]])
	var walk_off: Dictionary = await _run(pack, id, ["caminar", "caminar", "caminar"], false)
	var walk_on: Dictionary = await _run(pack, id, ["caminar", "caminar", "caminar"], true)
	var same := _gap(walk_on["tips"], walk_off["tips"])
	print("  MEDIDA %s al caminar: entra %.1f/%.1f mm sin/con; puntas a %.3f mm" % [id, walk_off["skin"], walk_on["skin"], same])
	check("%s: sin cambio de clip, igual que antes" % id, same <= SAME_MM, "%.3f mm" % same)


## Un personaje con el peinado; WARM fotogramas de clips[0], el clip «atacar» (su largo) de clips[1] y AFTER de clips[2].
## Con `blending`, al cambiar de clip PoseRetarget.start_blend y apply(DT) (como BodyView).
func _run(pack: String, id: String, clips: Array, blending: bool) -> Dictionary:
	var species = load(addon.path_join("species_data.gd")).new()
	species.load_folder(root_dir.path_join("godot/datos/humana"))
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var animations = load(addon.path_join("animation_set.gd")).new()
	animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json"))
	root.add_child(animations.scene)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, skeleton, animations.bones, animations.hips)
	load(addon.path_join("character_updater.gd")).new(species).update({}, false)
	var pieces: GDScript = load(addon.path_join("body_piece.gd"))
	var mesh: MeshInstance3D = pieces.attach(library.load_piece(pack, id), skeleton)
	pieces.follow(mesh, species.mesh)
	var chains: Array[PackedStringArray] = load(addon.path_join("hair_chains.gd")).build(mesh, skeleton)
	var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh,
		physics.settings_of(library.piece(pack, id)))
	retarget.capture()
	var body_bones := PackedInt32Array()
	for b in skeleton.get_bone_count():
		if not skeleton.get_bone_name(b).begins_with("x_"):  # los del cuerpo, sin las cadenas del pelo
			body_bones.append(b)
	var joints := PackedInt32Array()
	var tips := PackedInt32Array()
	for chain in chains:
		for bone_name in chain:
			joints.append(skeleton.find_bone(bone_name))
		tips.append(skeleton.find_bone(chain[chain.size() - 1]))
	var skin := _prepare(species.mesh, skeleton)
	var samples: Array = []
	skeleton.skeleton_updated.connect(func() -> void:
		var globals: Array[Transform3D] = []
		for b in skeleton.get_bone_count():
			globals.append(skeleton.get_bone_global_pose(b))
		samples.append(globals))
	await _step(skeleton)  # quieto, en reposo
	animations.play("atacar")
	var attack := roundi(animations.length() / DT)
	var plan := []
	for k in 3:
		plan.append_array(_repeat(clips[k], [WARM, attack, AFTER][k]))
	animations.play(clips[0])
	simulator.reset()
	var current: String = clips[0]
	for clip: String in plan:
		if clip != current:
			animations.play(clip)
			current = clip
			if blending:
				retarget.start_blend()
		animations.advance(DT)
		retarget.apply(DT if blending else 0.0)
		await _step(skeleton)
	species.scene.free()
	animations.scene.free()
	var quiet := _depths(joints, samples[0], _skin(skin, samples[0]))
	var worst := 0.0
	for s in range(1 + WARM, samples.size(), EVERY):
		var depth := _depths(joints, samples[s], _skin(skin, samples[s]))
		for k in depth.size():
			worst = maxf(worst, depth[k] - maxf(quiet[k], 0.0))
	var all_tips := []
	for s in range(1, samples.size()):
		for tip in tips:
			all_tips.append(samples[s][tip].origin)
	return {"skin": worst * 1000.0, "tips": all_tips,
		"jumps": [_jump(samples, body_bones, 1 + WARM, BODY_FRAMES), _jump(samples, body_bones, 1 + WARM + attack, BODY_FRAMES)],
		"hair_jumps": [_jump(samples, joints, 1 + WARM, HAIR_FRAMES), _jump(samples, joints, 1 + WARM + attack, HAIR_FRAMES)]}


func _repeat(clip: String, count: int) -> Array:
	var out := []
	for i in count:
		out.append(clip)
	return out


func _step(skeleton: Skeleton3D) -> void:
	skeleton.advance(DT)
	await process_frame


## El mayor cambio de un hueso entre dos fotogramas seguidos, en los `frames` desde la muestra `at`, en mm.
func _jump(samples: Array, joints: PackedInt32Array, at: int, frames: int) -> float:
	var worst := 0.0
	for s in range(at, mini(at + frames, samples.size())):
		for bone in joints:
			worst = maxf(worst, samples[s][bone].origin.distance_to(samples[s - 1][bone].origin))
	return worst * 1000.0


## La mayor distancia entre dos listas de puntos, en mm.
func _gap(a: Array, b: Array) -> float:
	var worst := 0.0
	for i in mini(a.size(), b.size()):
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst * 1000.0 if a.size() == b.size() else INF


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
