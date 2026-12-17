extends "res://probar_fisica_piezas.gd"
# Paso D6d (ficha `ruta/pasos/D6d_fisica_dentro_prenda.md` §6): partes que cuelgan dentro de una prenda (mangas sueltas,
# cordones y pompones, cintas), con entradas «fisica» con «alcance». Usa las herramientas de probar_fisica_piezas.gd.
# Por prenda: (1) trae 2 entradas con «alcance»; en reposo la malla es la misma; pesos ≤ 4 que suman 1; esas cadenas se
# llevan menos de MAX_SHARE % de la prenda (el resto conserva sus pesos). (2) Quieta no se mueve; al andar, cada parte que
# cuelga se aparta al menos MOVE_MM de donde iría sin física y lo que no lleva cadenas, como mucho REST_MM. El cuerpo de
# la prenda (su isla más grande, soldada por posición) no lleva peso de esas cadenas.
# Uso: (ulimit -v 8000000; timeout 900 godot --headless --path pruebas/godot -s probar_fisica_prendas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en PieceChains._owners, sin mirar «alcance» (cada isla a la cadena más cercana) -> falla
# «el cuerpo de la prenda no va con las cadenas» en el leotardo, los vestidos 1 y 2 y la chaqueta (medido el 2026-12-17).

const GARMENTS := ["claude_leotardo_mangas/leotardo_mangas", "claude_vestido_mangas/vestido_mangas",
	"claude_vestido_mangas_2/vestido_mangas_2", "claude_vestido_mangas_4/vestido_mangas_4",
	"claude_chaqueta_negra/chaqueta_negra"]  # el kigurumi no: su cordón va unido a la capucha (listado)
const MAX_SHARE := 40.0  # PROVISIONAL: % de los vértices de la prenda que se llevan las cadenas con «alcance»
const MOVE_MM := 10.0  # PROVISIONAL: al andar, cada parte que cuelga se aparta de donde iría sin física al menos esto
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
	var good: Dictionary = chains_script.entries_of(_card(GARMENTS[0]))[0]
	check("una entrada con «alcance» vale", chains_script.check_entry(good) == "")
	for wrong: Variant in [0, -0.1, "a"]:
		var bad := good.duplicate(true)
		bad["alcance"] = wrong
		check("«alcance» mal escrito no vale: %s" % str(wrong), chains_script.check_entry(bad) != "")
	for key: String in GARMENTS:
		await _check_garment(key)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_garment(key: String) -> void:
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		return
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	load(addon.path_join("character_updater.gd")).new(species).update({}, false)
	var mesh: MeshInstance3D = pieces.attach(library.load_piece(key.get_base_dir(), key.get_file()), skeleton)
	var card := _card(key)
	if card.has("mapa"):
		var error: String = load(addon.path_join("body_fit.gd")).fit_file(mesh, species.mesh,
			library.map_file(key.get_base_dir(), key.get_file()), species.folder)
		if error != "":
			print("ERROR: ", error)
	pieces.follow(mesh, species.mesh)
	var original: ArrayMesh = mesh.mesh
	var before: PackedVector3Array = baker.bake(mesh, skeleton)["vertices"]
	var entries: Array[Dictionary] = chains_script.entries_of(card)
	var hanging := entries.filter(func(e: Dictionary) -> bool: return e.has("alcance")).size()
	check("%s: 2 entradas con «alcance»" % key, hanging == 2, "%d" % hanging)
	var chains: Array[PackedStringArray] = chains_script.build(mesh, skeleton, entries, chains_script.prefix_of(key), original)
	var rest := _gap(before, baker.bake(mesh, skeleton)["vertices"])
	check("%s: en reposo, la malla es la misma" % key, rest <= REST_MM, "%.5f mm" % rest)
	var owner := _hanging_owner(mesh, skeleton, entries, chains)
	_check_hanging_weights(key, mesh, owner)
	var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh,
		chains_script.settings_of(entries, skeleton, "Fisica_prueba"))
	check("%s: hay simulador" % key, simulator != null)
	if simulator != null:
		var still := await _still(skeleton, chains)
		check("%s: quieta no se mueve" % key, still <= STILL_MM, "%.3f mm" % still)
		await _walk(key, species, mesh, original, owner, simulator)
	species.scene.free()


## Por vértice: -2 si no lleva peso de ninguna cadena, -1 si es de otra cadena (el anillo), o el número (0, 1) de la
## entrada con «alcance» que más peso le da.
func _hanging_owner(mesh: MeshInstance3D, skeleton: Skeleton3D, entries: Array[Dictionary],
		chains: Array[PackedStringArray]) -> PackedInt32Array:
	var of_bone := {}  # nombre del hueso → entrada con «alcance» (o -1)
	var c := 0
	var h := 0
	for entry in entries:
		for k in int(entry["anillo"]["cadenas"]) if entry.has("anillo") else 1:
			for bone_name in chains[c]:
				of_bone[bone_name] = h if entry.has("alcance") else -1
			c += 1
		h += int(entry.has("alcance"))
	var arrays := mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / count
	var owner := PackedInt32Array()
	owner.resize(count)
	for i in count:
		var best := Vector2(-2, 0.0)  # [dueño, peso]
		for k in per:
			var bind := bones[i * per + k]
			var bone := mesh.skin.get_bind_bone(bind)
			var bone_name := skeleton.get_bone_name(bone) if bone >= 0 else String(mesh.skin.get_bind_name(bind))
			if weights[i * per + k] > 0.0 and of_bone.has(bone_name):
				var o: int = of_bone[bone_name]
				best = Vector2(o, weights[i * per + k]) if best.x == -2 or (o >= 0 and weights[i * per + k] > best.y) else best
		owner[i] = int(best.x)
	return owner


func _check_hanging_weights(key: String, mesh: MeshInstance3D, owner: PackedInt32Array) -> void:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := weights.size() / owner.size()
	var bad := 0
	var taken: Array[int] = [0, 0]
	var islands: PackedInt32Array = chains_script.HairChains._islands(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
	var sizes := {}
	for i in owner.size():
		var r: int = chains_script.HairChains._find(islands, i)
		sizes[r] = sizes.get(r, 0) + 1
	var main_island: int = sizes.keys().reduce(func(a: int, b: int) -> int: return a if sizes[a] >= sizes[b] else b)
	var in_main := 0
	for i in owner.size():
		in_main += int(owner[i] >= 0 and chains_script.HairChains._find(islands, i) == main_island)
		var total := 0.0
		var used := 0
		for k in per:
			total += weights[i * per + k]
			used += int(weights[i * per + k] > 0.0)
		bad += int(used > 4 or absf(total - 1.0) > WEIGHT_TOL)
		if owner[i] >= 0:
			taken[owner[i]] += 1
	var share: float = 100.0 * (taken[0] + taken[1]) / owner.size()
	print("  MEDIDA %s: las cadenas con «alcance» se llevan %d y %d vértices (%.1f %% de %d)"
		% [key, taken[0], taken[1], share, owner.size()])
	check("%s: pesos ≤ 4 que suman 1" % key, bad == 0, "%d vértices mal" % bad)
	check("%s: las cadenas se llevan solo lo que cuelga" % key, taken[0] > 0 and taken[1] > 0 and share <= MAX_SHARE,
		"%.1f %%" % share)
	check("%s: el cuerpo de la prenda no va con las cadenas" % key, in_main == 0,
		"%d de sus %d vértices" % [in_main, sizes[main_island]])


## Al andar: cuánto se aparta cada parte que cuelga de donde iría sin física, y lo que no lleva cadenas.
func _walk(key: String, species, mesh: MeshInstance3D, original: ArrayMesh, owner: PackedInt32Array,
		simulator: SpringBoneSimulator3D) -> void:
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
	var moved := [0.0, 0.0]
	var plain := [0.0]
	var updates := [0]
	var on_update := func() -> void:
		updates[0] += 1
		if updates[0] % SAMPLE_EVERY != 0:
			return
		var globals: Array[Transform3D] = []
		for b in skeleton.get_bone_count():
			globals.append(skeleton.get_bone_global_pose(b))
		var a: PackedVector3Array = _skin(with_chains, globals)[0]
		var b: PackedVector3Array = _skin(without, globals)[0]
		for i in a.size():
			var d := a[i].distance_to(b[i]) * 1000.0
			if owner[i] >= 0:
				moved[owner[i]] = maxf(moved[owner[i]], d)
			elif owner[i] == -2:
				plain[0] = maxf(plain[0], d)
	animations.play("caminar")
	simulator.reset()
	skeleton.skeleton_updated.connect(on_update)
	for f in WALK_FRAMES:
		animations.advance(DT)
		retarget.apply(0.0)
		await _step(skeleton)
	skeleton.skeleton_updated.disconnect(on_update)
	animations.scene.free()
	print("  MEDIDA %s al andar: lo que cuelga se aparta %.1f y %.1f mm de sin física; lo que no lleva cadenas, %.4f mm"
		% [key, moved[0], moved[1], plain[0]])
	check("%s: al andar, lo que cuelga se mueve" % key, moved.min() >= MOVE_MM, "%.1f y %.1f mm" % moved)
	check("%s: al andar, lo que no lleva cadenas va como sin física" % key, plain[0] <= REST_MM, "%.4f mm" % plain[0])
