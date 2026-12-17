extends "res://probar_fisica_piezas.gd"
# Paso D30 (ficha `ruta/pasos/D30_movimiento_ropa_holgada.md` §6): el bajo y las perneras de la ropa holgada, anillos
# de D6b en su «fisica». Usa las herramientas de probar_fisica_piezas.gd. Por prenda: (1) trae sus anillos (bajo: uno,
# raíz Hips, o UpperChest en las chaquetas cortas; perneras: uno por pierna, raíz <Lado>LowerLeg); en reposo la malla es la misma; pesos ≤ 4 que suman 1;
# lo de encima del anillo no va con las cadenas y el de una pierna no se lleva la otra. (2) Quieta no se mueve; al
# andar, lo que va con las cadenas se aparta al menos MOVE_MM de donde iría sin física y lo demás, como mucho REST_MM.
# Medida, sin límite (ficha §7): lo que más entran las articulaciones de las cadenas en la piel al andar.
# Uso: (ulimit -v 8000000; timeout 900 godot --headless --path pruebas/godot -s probar_fisica_holgadas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: sin la «fisica» de la sudadera en su pack.json -> fallan «trae sus anillos», «las cadenas se
# llevan algo», «hay simulador» y «al andar, el bajo o la pernera se mueve» (comprobado el 2026-12-17).

const LOOSE := {"claude_sudaderas/sudadera_capucha": "bajo", "claude_trajes/chaqueta_capucha": "bajo_pecho",
	"claude_bomber/bomber_verde": "bajo", "claude_chaqueta_cyber/chaqueta_cyber": "bajo",
	"claude_conjunto_tecno/chaqueta_tecno": "bajo_pecho", "claude_chaqueta_negra/chaqueta_negra": "bajo", "claude_kigurumis/kigurumi_conejo": "perneras",
	"claude_cargo/cargo_futurista": "perneras", "claude_cargo_tactico/cargo_tactico": "perneras"}
const MOVE_MM := 10.0  # PROVISIONAL: al andar, lo que va con las cadenas se aparta de donde iría sin física al menos esto
const SAMPLE_EVERY := 10


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	chains_script = load(addon.path_join("piece_chains.gd"))
	physics = load(addon.path_join("hair_physics.gd"))
	pieces = load(addon.path_join("body_piece.gd"))
	baker = load(addon.path_join("mesh_baker.gd"))
	library = load(addon.path_join("pack_library.gd")).new()
	for warning: String in library.scan(PackedStringArray([root_dir.path_join("godot/packs")])):
		print("ERROR: ", warning)
	await process_frame
	for key: String in LOOSE:
		await _check_loose(key, LOOSE[key])
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_loose(key: String, kind: String) -> void:
	var entries: Array[Dictionary] = chains_script.entries_of(_card(key))
	var roots := entries.filter(func(e: Dictionary) -> bool: return e.has("anillo")).map(
		func(e: Dictionary) -> String: return e["raiz"])  # las cintas de la chaqueta negra (D6d) no cuentan
	var wanted: Array = {"bajo": ["Hips"], "bajo_pecho": ["UpperChest"]}.get(kind, ["LeftLowerLeg", "RightLowerLeg"])
	check("%s: trae sus anillos (%s)" % [key, kind], roots == wanted, str(roots))
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		return
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	load(addon.path_join("character_updater.gd")).new(species).update({}, false)
	var mesh: MeshInstance3D = pieces.attach(library.load_piece(key.get_base_dir(), key.get_file()), skeleton)
	if _card(key).has("mapa"):
		var error: String = load(addon.path_join("body_fit.gd")).fit_file(mesh, species.mesh,
			library.map_file(key.get_base_dir(), key.get_file()), species.folder)
		if error != "":
			print("ERROR: ", error)
	pieces.follow(mesh, species.mesh)
	var original: ArrayMesh = mesh.mesh
	var before: PackedVector3Array = baker.bake(mesh, skeleton)["vertices"]
	var chains: Array[PackedStringArray] = chains_script.build(mesh, skeleton, entries, chains_script.prefix_of(key), original)
	var rest := _gap(before, baker.bake(mesh, skeleton)["vertices"])
	check("%s: en reposo, la malla es la misma" % key, rest <= REST_MM, "%.5f mm" % rest)
	var owner := _ring_owner(mesh, skeleton, entries, chains)
	_check_ring_weights(key, mesh, entries, original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], owner)
	var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh,
		chains_script.settings_of(entries, skeleton, "Fisica_prueba"))
	check("%s: hay simulador" % key, simulator != null)
	if simulator != null:
		var still := await _still(skeleton, chains)
		check("%s: quieta no se mueve" % key, still <= STILL_MM, "%.3f mm" % still)
	await _walk(key, species, mesh, original, owner, simulator, chains)  # sin simulador, no se mueve: falla
	species.scene.free()


## Por vértice: el anillo (número de la entrada) que más peso le da, o -1 si no lleva peso de ninguna cadena.
func _ring_owner(mesh: MeshInstance3D, skeleton: Skeleton3D, entries: Array[Dictionary],
		chains: Array[PackedStringArray]) -> PackedInt32Array:
	var of_bone := {}  # nombre del hueso → entrada
	var c := 0
	for e in entries.size():
		for k in int(entries[e]["anillo"]["cadenas"]) if entries[e].has("anillo") else 1:
			for bone_name in chains[c]:
				of_bone[bone_name] = e
			c += 1
	var arrays := mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / count
	var owner := PackedInt32Array()
	owner.resize(count)
	for i in count:
		var best := Vector2(-1, 0.0)  # [entrada, peso]
		for k in per:
			var bind := bones[i * per + k]
			var bone := mesh.skin.get_bind_bone(bind)
			var bone_name := skeleton.get_bone_name(bone) if bone >= 0 else String(mesh.skin.get_bind_name(bind))
			if weights[i * per + k] > best.y and of_bone.has(bone_name):
				best = Vector2(of_bone[bone_name], weights[i * per + k])
		owner[i] = int(best.x)
	return owner


## Pesos ≤ 4 que suman 1; lo de encima de su anillo no va con él; el de una pierna no se lleva la otra (x de su lado).
func _check_ring_weights(key: String, mesh: MeshInstance3D, entries: Array[Dictionary], base: PackedVector3Array,
		owner: PackedInt32Array) -> void:
	var weights: PackedFloat32Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
	var per := weights.size() / owner.size()
	var bad := 0
	var above := 0
	var crossed := 0
	var taken := 0
	for i in owner.size():
		var total := 0.0
		var used := 0
		for k in per:
			total += weights[i * per + k]
			used += int(weights[i * per + k] > 0.0)
		bad += int(used > 4 or absf(total - 1.0) > WEIGHT_TOL)
		if owner[i] < 0:
			continue
		taken += 1
		var entry: Dictionary = entries[owner[i]]
		above += int(base[i].y > entry["anillo"]["centro"][1] + 1e-4)
		if String(entry["raiz"]).ends_with("Leg"):  # perneras (el bajo tiene raíz Hips o UpperChest)
			crossed += int((base[i].x > 0.0) != entry["raiz"].begins_with("Left"))
	print("  MEDIDA %s: las cadenas se llevan %d vértices (%.1f %% de %d)" % [key, taken, 100.0 * taken / owner.size(),
		owner.size()])
	check("%s: pesos ≤ 4 que suman 1" % key, bad == 0, "%d vértices mal" % bad)
	check("%s: las cadenas se llevan algo" % key, taken > 0, "%d" % taken)
	check("%s: lo de encima del anillo no va con las cadenas" % key, above == 0, "%d vértices" % above)
	check("%s: el anillo de una pierna no se lleva la otra" % key, crossed == 0, "%d vértices" % crossed)


## Al andar: cuánto se aparta lo que va con las cadenas de donde iría sin física, y lo demás.
func _walk(key: String, species, mesh: MeshInstance3D, original: ArrayMesh, owner: PackedInt32Array,
		simulator: SpringBoneSimulator3D, chains: Array[PackedStringArray]) -> void:
	var skeleton: Skeleton3D = species.skeleton
	var animations = load(addon.path_join("animation_set.gd")).new()
	animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json"))
	root.add_child(animations.scene)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, skeleton, animations.bones, animations.hips)
	retarget.capture()
	var with_chains := _prepare(mesh, skeleton)
	var without := with_chains.duplicate()  # los pesos de antes, con los mismos binds (los nuevos van al final)
	var old := original.surface_get_arrays(0)
	without["bones"] = old[Mesh.ARRAY_BONES]
	without["weights"] = old[Mesh.ARRAY_WEIGHTS]
	var worst := [0.0, 0.0, 0.0]  # [con cadenas, sin ellas, lo que entran en la piel]
	var joints := PackedInt32Array()
	for chain in chains:
		for bone_name in chain:
			joints.append(skeleton.find_bone(bone_name))
	var body := _prepare(species.mesh, skeleton)
	var quiet := _depths(joints, _globals(skeleton), _skin(body, _globals(skeleton)))
	var updates := [0]
	var on_update := func() -> void:
		updates[0] += 1
		if updates[0] % SAMPLE_EVERY != 0:
			return
		var globals := _globals(skeleton)
		var depth := _depths(joints, globals, _skin(body, globals))
		for k in depth.size():
			worst[2] = maxf(worst[2], (depth[k] - maxf(quiet[k], 0.0)) * 1000.0)
		var a: PackedVector3Array = _skin(with_chains, globals)[0]
		var b: PackedVector3Array = _skin(without, globals)[0]
		for i in a.size():
			var k := 0 if owner[i] >= 0 else 1
			worst[k] = maxf(worst[k], a[i].distance_to(b[i]) * 1000.0)
	animations.play("caminar")
	if simulator != null:
		simulator.reset()
	skeleton.skeleton_updated.connect(on_update)
	for f in WALK_FRAMES:
		animations.advance(DT)
		retarget.apply(0.0)
		await _step(skeleton)
	skeleton.skeleton_updated.disconnect(on_update)
	animations.scene.free()
	print("  MEDIDA %s al andar: lo que va con las cadenas se aparta %.1f mm de sin física; lo demás, %.4f mm; las cadenas entran en la piel %.1f mm"
		% [key, worst[0], worst[1], worst[2]])
	check("%s: al andar, el bajo o la pernera se mueve" % key, worst[0] >= MOVE_MM, "%.1f mm" % worst[0])
	check("%s: al andar, lo demás va como sin física" % key, worst[1] <= REST_MM, "%.4f mm" % worst[1])


func _globals(skeleton: Skeleton3D) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	for b in skeleton.get_bone_count():
		globals.append(skeleton.get_bone_global_pose(b))
	return globals
