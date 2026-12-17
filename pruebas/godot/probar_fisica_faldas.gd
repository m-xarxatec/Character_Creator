extends "res://probar_fisica_piezas.gd"
# Paso D6b (ficha `ruta/pasos/D6_fisica_cuelga.md` §5.6 y §5c): faldas con física (un anillo de cadenas, PieceChains).
# Usa las herramientas de probar_fisica_piezas.gd. Con las faldas y vestidos que traen «anillo» en «fisica»:
# (1) «cadenas» cadenas de «segmentos» huesos x_*; en reposo la malla es la misma; pesos ≤ 4 que suman 1; bajo la
# cintura (pasado el fundido) la tela va toda con las cadenas: sin pesos de las piernas.
# (2) Quieta no se mueve. Con las animaciones de serie (andar, correr, atacar, sentarse; mirado pasado SETTLE: empiezan
# de golpe, sentada ya en el primer fotograma): el bajo se mueve respecto a la cadera (salvo sentada); como mucho
# SKIRT_SHARE % de la tela entra en la piel de las piernas más de DEEP_MM (más que en reposo); las aristas que cruzan
# el anillo no se estiran más de STEP_MM (sin escalón con la cintura). Al andar, con los choques en los muslos entra
# menos tela que sin ellos. Lo que entran las articulaciones en la piel y en los choques sale como MEDIDA.
# (3) Con Altura 0,65 y caderas al máximo: en reposo como sin cadenas y quieta.
# (4) Con el editor: el vestido largo se pone con su simulador; acortar y alargar la falda (M15, M71b) la deja con las
# cadenas (también la parte nueva); el .glb lleva los x_* y la .tscn su simulador. Sin ventana.
# Uso: (ulimit -v 8000000; timeout 600 godot --headless --path pruebas/godot -s probar_fisica_faldas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Con 4 GB de memoria virtual se queda sin memoria al alargar las faldas (pico de 3 GB reales; medido el 2026-12-16).
# Después, el .glb exportado: godot --headless --path pruebas/godot -s probar_glb.gd -- salida/fisica_faldas --piezas=1 --rigidas=0
# Que detecta el fallo: en PieceChains._reweight, en el anillo into = 0.0 (los pesos de las piernas no pasan a la
# cadena) -> fallan «la falda va toda con las cadenas» y «sin pesos de las piernas»; en PieceChains.settings_of,
# "piernas": false (sin choques en los muslos) -> fallan «los choques en los muslos dejan menos tela dentro».

const SKIRTS := ["claude_faldas/falda_plisada", "claude_traje_sexy_neos/falda_neos", "claude_vestido_mangas/vestido_mangas",
	"claude_vestido_mangas_2/vestido_mangas_2", "claude_vestido_mangas_4/vestido_mangas_4"]
const MOTIONS := ["caminar", "correr", "atacar", "sentarse"]
const DEEP_MM := 20.0  # la tela que entra en la piel de las piernas más que esto (y más que al empezar) cuenta
const SKIRT_SHARE := {"caminar": 4.0, "correr": 6.0, "atacar": 6.5, "sentarse": 6.5}  # PROVISIONAL: % de la tela, como mucho (atacar: 6,5 aprobado el 2026-12-16 tras D9, medido 5,92 en vestido_mangas_2)
# (medido el 2026-12-13, lo peor de las cinco: 3,61 / 5,44 / 4,47 / 5,81 %; sin choques en los muslos, al andar, 2,9–12,9 %)
const STEP_MM := 30.0  # PROVISIONAL: lo que más se estira una arista que cruza el anillo (medido: 22,6 mm)
const SKIRT_EVERY := 6
const SETTLE := 15  # fotogramas que no se miran al empezar la animación
const SKIRT_POINTS := 1500  # puntos de la tela que se miran (repartidos)
const LONG := "claude_vestido_mangas/vestido_mangas"
const SHORT_AND_LONG := "claude_vestido_mangas_2/vestido_mangas_2"  # el largo puede alargarla (M71b)
const LEG_PARTS := ["UpperLeg", "LowerLeg", "Foot", "Toes"]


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
	_check_ring_entries()
	for key: String in SKIRTS:
		await _check_skirt(key)
	await _check_skirt_view()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _ring(key: String) -> Dictionary:
	return _rings(_card(key))[0]


## D6d: las entradas de las mangas (con «alcance»).
func _sleeves(key: String) -> Array[Dictionary]:
	return chains_script.entries_of(_card(key)).filter(func(e: Dictionary) -> bool: return e.has("alcance"))


## Las entradas con «anillo» (D6d: los vestidos traen también las de sus mangas, que mira probar_fisica_prendas).
func _rings(card: Dictionary) -> Array[Dictionary]:
	return chains_script.entries_of(card).filter(func(e: Dictionary) -> bool: return e.has("anillo"))


## Las faldas traen su anillo y uno mal escrito no vale.
func _check_ring_entries() -> void:
	for key: String in SKIRTS:
		var entries: Array[Dictionary] = _rings(_card(key))
		check("%s: trae un anillo en «fisica»" % key, entries.size() == 1)
	var good: Dictionary = _ring(SKIRTS[0])
	check("un anillo bueno vale", chains_script.check_entry(good) == "")
	for wrong: Dictionary in [{"centro": [0, 1]}, {"radio": 0}, {"alto": "a"}, {"cadenas": 2}, {"cadenas": 99}]:
		var bad := good.duplicate(true)
		bad["anillo"].merge(wrong, true)
		check("un anillo mal escrito no vale: %s" % str(wrong), chains_script.check_entry(bad) != "")


## (1), (2) y (3) con el núcleo.
func _check_skirt(key: String) -> void:
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		return
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	updater.update({}, false)
	var mesh: MeshInstance3D = pieces.attach(library.load_piece(key.get_base_dir(), key.get_file()), skeleton)
	var card := _card(key)
	if card.has("mapa"):
		var fit = load(addon.path_join("body_fit.gd"))
		var error: String = fit.fit_file(mesh, species.mesh, library.map_file(key.get_base_dir(), key.get_file()), species.folder)
		if error != "":
			print("ERROR: ", error)
	pieces.follow(mesh, species.mesh)
	updater.pieces.append(mesh)
	var original: ArrayMesh = mesh.mesh
	var before: PackedVector3Array = baker.bake(mesh, skeleton)["vertices"]
	var entries: Array[Dictionary] = _rings(card)
	var ring: Dictionary = entries[0]["anillo"]
	var members := _members(mesh, skeleton, entries)
	var legs_before := _leg_share(mesh, skeleton, members, ring)
	var chains: Array[PackedStringArray] = chains_script.build(mesh, skeleton, entries, chains_script.prefix_of(key), original)
	check("%s: «cadenas» cadenas de «segmentos» huesos x_*" % key, chains.size() == int(ring["cadenas"])
		and chains.all(func(chain: PackedStringArray) -> bool: return chain.size() == int(entries[0]["segmentos"])),
		"%d cadenas" % chains.size())
	var rest := _gap(before, baker.bake(mesh, skeleton)["vertices"])
	print("  MEDIDA %s: en reposo, con cadenas a %.5f mm de sin ellas" % [key, rest])
	check("%s: en reposo, la malla es la misma" % key, rest <= REST_MM, "%.5f mm" % rest)
	_check_skirt_weights(key, mesh, skeleton, members, ring, legs_before)
	var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh,
		chains_script.settings_of(entries, skeleton, "Fisica_prueba"))
	check("%s: hay simulador con choques en los muslos" % key, simulator != null
		and simulator.get_children().any(func(shape: Node) -> bool: return shape.bone_name == "LeftUpperLeg"))
	if simulator != null:
		var still := await _still(skeleton, chains)
		print("  MEDIDA %s: quieta, %.3f mm" % [key, still])
		check("%s: quieta no se mueve" % key, still <= STILL_MM, "%.3f mm" % still)
		var walk := 0.0
		for motion: String in MOTIONS:
			var share: float = await _run_skirt(key, motion, species, mesh, simulator, chains, members, ring)
			walk = share if motion == "caminar" else walk
		var settings: Dictionary = chains_script.settings_of(entries, skeleton, "Fisica_prueba")
		simulator.free()
		settings["piernas"] = false
		simulator = physics.attach(skeleton, chains, species.mesh, settings)
		var free: float = await _run_skirt(key, "caminar", species, mesh, simulator, chains, members, ring, true)
		check("%s: al andar, los choques en los muslos dejan menos tela dentro de las piernas" % key, walk < free,
			"%.2f %% con ellos, %.2f %% sin ellos" % [walk, free])
		simulator.free()
		simulator = physics.attach(skeleton, chains, species.mesh, chains_script.settings_of(entries, skeleton, "Fisica_prueba"))
		updater.update(BIG, false)
		physics.refit(simulator, species.mesh)
		var plain: MeshInstance3D = pieces.attach(library.load_piece(key.get_base_dir(), key.get_file()), skeleton)
		plain.mesh = original
		pieces.follow(plain, species.mesh)
		var big_rest := _gap(baker.bake(plain, skeleton)["vertices"], baker.bake(mesh, skeleton)["vertices"])
		pieces.detach(plain)
		print("  MEDIDA %s: con Altura 0,65 y caderas al máximo, en reposo a %.5f mm de sin cadenas" % [key, big_rest])
		check("%s: con otro cuerpo, en reposo como sin cadenas" % key, big_rest <= REST_MM, "%.5f mm" % big_rest)
		var big_still := await _still(skeleton, chains)
		check("%s: con otro cuerpo, quieta no se mueve" % key, big_still <= STILL_MM, "%.2f mm" % big_still)
	species.scene.free()


## Por vértice, 1 si es de la falda (PieceChains: bajo el anillo, sin ir con los brazos).
func _members(mesh: MeshInstance3D, skeleton: Skeleton3D, entries: Array[Dictionary]) -> PackedInt32Array:
	var arrays := mesh.mesh.surface_get_arrays(0)
	return chains_script._ring_members(arrays[Mesh.ARRAY_VERTEX], entries,
		chains_script._on_arms(arrays, mesh.skin, skeleton))


## Peso de las piernas que suman los vértices de la falda pasado el fundido (en vértices enteros).
func _leg_share(mesh: MeshInstance3D, skeleton: Skeleton3D, members: PackedInt32Array, ring: Dictionary) -> float:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / points.size()
	var total := 0.0
	for i in points.size():
		if members[i] >= 0 and ring["centro"][1] - points[i].y >= chains_script.FADE:
			for k in per:
				var bone_name := _bind_name(mesh, skeleton, bones[i * per + k])
				if weights[i * per + k] > 0.0 and LEG_PARTS.any(func(part: String) -> bool: return bone_name.ends_with(part)):
					total += weights[i * per + k]
	return total


func _bind_name(mesh: MeshInstance3D, skeleton: Skeleton3D, bind: int) -> String:
	var bone := mesh.skin.get_bind_bone(bind)
	return skeleton.get_bone_name(bone) if bone >= 0 else String(mesh.skin.get_bind_name(bind))


## Pesos ≤ 4 que suman 1; bajo la cintura, pasado el fundido, todo con las cadenas y nada de las piernas.
func _check_skirt_weights(key: String, mesh: MeshInstance3D, skeleton: Skeleton3D, members: PackedInt32Array,
		ring: Dictionary, legs_before: float) -> void:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / points.size()
	var bad := 0
	var below := 0
	var off_chain := 0
	for i in points.size():
		var total := 0.0
		var used := 0
		var chain := 0.0
		for k in per:
			var w := weights[i * per + k]
			total += w
			used += int(w > 0.0)
			if w > 0.0 and _bind_name(mesh, skeleton, bones[i * per + k]).begins_with("x_"):
				chain += w
		bad += int(used > 4 or absf(total - 1.0) > WEIGHT_TOL)
		if members[i] >= 0 and ring["centro"][1] - points[i].y >= chains_script.FADE:
			below += 1
			off_chain += int(chain < 1.0 - WEIGHT_TOL)
	var legs_after := _leg_share(mesh, skeleton, members, ring)
	print("  MEDIDA %s: %d vértices de falda bajo la cintura; peso de las piernas en ellos %.1f antes y %.1f después"
		% [key, below, legs_before, legs_after])
	check("%s: pesos ≤ 4 que suman 1" % key, bad == 0, "%d vértices mal" % bad)
	check("%s: bajo la cintura, la falda va toda con las cadenas" % key, below > 0 and off_chain == 0,
		"%d de %d no" % [off_chain, below])
	check("%s: sin pesos de las piernas en la falda" % key, legs_after == 0.0, "%.1f" % legs_after)


## (2) con una animación de serie.
## Devuelve la parte (%) de la tela que entra en las piernas. measure_only: solo lo mide (sin choques en los muslos).
func _run_skirt(key: String, motion: String, species, mesh: MeshInstance3D, simulator: SpringBoneSimulator3D,
		chains: Array[PackedStringArray], members: PackedInt32Array, ring: Dictionary, measure_only := false) -> float:
	var skeleton: Skeleton3D = species.skeleton
	var animations = load(addon.path_join("animation_set.gd")).new()
	animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json"))
	root.add_child(animations.scene)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, skeleton, animations.bones, animations.hips)
	retarget.capture()
	var joints := PackedInt32Array()
	for chain in chains:
		for bone_name in chain:
			joints.append(skeleton.find_bone(bone_name))
	var cloth := _cloth(mesh, skeleton, members, ring)
	var skin := _prepare(species.mesh, skeleton)
	var legs := _leg_vertices(species.mesh, skeleton)
	var hips := skeleton.find_bone("Hips")
	var still: Array = baker.global_poses(skeleton)  # en reposo, quieta
	var samples: Array = []
	var sink := [-INF]
	var on_update := func() -> void:
		var globals: Array[Transform3D] = []
		for b in skeleton.get_bone_count():
			globals.append(skeleton.get_bone_global_pose(b))
		samples.append(globals)
		for bone in joints:
			sink[0] = maxf(sink[0], _sink(simulator, globals[bone].origin))
	animations.play(motion)
	simulator.reset()
	skeleton.skeleton_updated.connect(on_update)
	for f in WALK_FRAMES:
		animations.advance(DT)
		retarget.apply(0.0)
		await _step(skeleton)
	skeleton.skeleton_updated.disconnect(on_update)
	animations.scene.free()
	for bone in skeleton.get_bone_count():
		skeleton.reset_bone_pose(bone)
	simulator.reset()
	var first: PackedVector3Array = _skin_cloth(cloth, still)
	var body0 := _skin(skin, still)
	var quiet := _depths(joints, still, body0)
	var cloth_quiet := _point_depths(cloth["points"], first, body0, legs)
	var skirt: PackedInt32Array = cloth["skirt"]
	var swing := 0.0
	var worst := 0.0
	var cloth_worst := 0.0
	var share := 0.0
	var step := 0.0
	for s in range(SETTLE, samples.size(), SKIRT_EVERY):
		var placed := _skin_cloth(cloth, samples[s])
		var to_hips: Transform3D = (samples[s][hips] as Transform3D).affine_inverse()
		var from_hips: Transform3D = (still[hips] as Transform3D).affine_inverse()
		for p in cloth["hem"]:
			swing = maxf(swing, (to_hips * placed[p]).distance_to(from_hips * first[p]))
		var body := _skin(skin, samples[s])
		var depth := _depths(joints, samples[s], body)
		for k in depth.size():
			worst = maxf(worst, depth[k] - maxf(quiet[k], 0.0))
		var cloth_depth := _point_depths(cloth["points"], placed, body, legs)
		var deep := 0
		for k in skirt:
			var inside := cloth_depth[k] - maxf(cloth_quiet[k], 0.0)
			cloth_worst = maxf(cloth_worst, inside)
			deep += int(inside * 1000.0 > DEEP_MM)
		share = maxf(share, 100.0 * deep / skirt.size())
		var edges: PackedInt32Array = cloth["edges"]
		for e in range(0, edges.size(), 2):
			step = maxf(step, placed[edges[e]].distance_to(placed[edges[e + 1]]) - cloth["rest"][e / 2])
	var label := "%s, %s%s" % [key, motion, " sin choques en los muslos" if measure_only else ""]
	print("  MEDIDA %s: el bajo se mueve %.1f mm respecto a la cadera; articulaciones en la piel %.1f mm, en los choques %.1f mm; tela en las piernas: %.2f %% más de %d mm (lo más, %.1f mm); aristas del anillo +%.1f mm"
		% [label, swing * 1000.0, worst * 1000.0, sink[0] * 1000.0, share, DEEP_MM, cloth_worst * 1000.0, step * 1000.0])
	if not measure_only:
		check("%s: el bajo se mueve respecto a la cadera" % label, motion == "sentarse" or swing * 1000.0 >= SWING_MM,
			"%.1f mm" % (swing * 1000.0))
		check("%s: la tela no entra en las piernas" % label, share <= SKIRT_SHARE[motion], "%.2f %%" % share)
		check("%s: sin escalón con la cintura" % label, step * 1000.0 <= STEP_MM, "%.1f mm" % (step * 1000.0))
	return share


## La tela que se mira: hasta SKIRT_POINTS vértices de la falda («skirt»: su sitio en «points»; «hem»: los del bajo),
## sus huesos y pesos, y las aristas que cruzan el anillo (sin brazos) con su largo en reposo.
func _cloth(mesh: MeshInstance3D, skeleton: Skeleton3D, members: PackedInt32Array, ring: Dictionary) -> Dictionary:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var shaped: PackedVector3Array = load(addon.path_join("hair_chains.gd"))._shaped_points(mesh, arrays)
	var raw: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var top: float = ring["centro"][1]
	var picked := {}
	var all := PackedInt32Array()
	var low := INF
	for i in raw.size():
		if members[i] >= 0:
			all.append(i)
			low = minf(low, raw[i].y)
	for k in range(0, all.size(), maxi(all.size() / SKIRT_POINTS, 1)):
		picked[all[k]] = true
	var arms: PackedByteArray = chains_script._on_arms(arrays, mesh.skin, skeleton)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var edges := PackedInt32Array()
	var rest := PackedFloat32Array()
	var seen := {}
	for t in range(0, index.size(), 3):
		for k in 3:
			var a := index[t + k]
			var b := index[t + (k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if seen.has(key) or arms[a] or arms[b] or (raw[a].y > top) == (raw[b].y > top) \
					or shaped[a].distance_to(shaped[b]) < 0.0005:
				continue
			seen[key] = true
			picked[a] = true
			picked[b] = true
			edges.append_array([a, b])
			rest.append(shaped[a].distance_to(shaped[b]))
	var order := {}
	var points := PackedInt32Array()
	var skirt := PackedInt32Array()
	var hem := PackedInt32Array()
	for i: int in picked:
		order[i] = points.size()
		if members[i] >= 0:
			skirt.append(points.size())
			if raw[i].y < low + 0.02:
				hem.append(points.size())
		points.append(i)
	for e in edges.size():
		edges[e] = order[edges[e]]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / raw.size()
	var parts := []
	for i in points:
		var own := []
		for k in per:
			if weights[i * per + k] > 0.0:
				var bind := bones[i * per + k]
				var bone := mesh.skin.get_bind_bone(bind)
				own.append([bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(bind)),
					mesh.skin.get_bind_pose(bind), weights[i * per + k]])
		parts.append([shaped[i], own])
	return {"points": points, "parts": parts, "skirt": skirt, "hem": hem, "edges": edges, "rest": rest}


## Posiciones de la tela que se mira con la pose dada (piel por CPU).
func _skin_cloth(cloth: Dictionary, globals: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: Array in cloth["parts"]:
		var p := Vector3.ZERO
		for own: Array in part[1]:
			p += own[2] * (globals[own[0]] * (own[1] as Transform3D) * (part[0] as Vector3))
		out.append(p)
	return out


## Por vértice del cuerpo, 1 si su hueso que más pesa es de las piernas o la cadera (las manos no cuentan: al atacar
## pasan por la falda).
func _leg_vertices(body: MeshInstance3D, skeleton: Skeleton3D) -> PackedByteArray:
	var arrays := body.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / count
	var out := PackedByteArray()
	out.resize(count)
	for i in count:
		var best := i * per
		for k in range(i * per, i * per + per):
			if weights[k] > weights[best]:
				best = k
		var bone_name := _bind_name(body, skeleton, bones[best])
		out[i] = int(bone_name == "Hips" or LEG_PARTS.any(func(part: String) -> bool: return bone_name.ends_with(part)))
	return out


## Por punto de la tela, cuánto entra en la piel de las piernas (como _depths; -1 si está lejos).
func _point_depths(chosen: PackedInt32Array, placed: PackedVector3Array, body: Array, legs: PackedByteArray) -> PackedFloat32Array:
	var grid := {}
	for i in body[0].size():
		if legs[i]:
			var key := Vector3i((body[0][i] / CELL).floor())
			if not grid.has(key):
				grid[key] = PackedInt32Array()
			grid[key].append(i)
	var depth := PackedFloat32Array()
	for p in placed:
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


## (4) con el editor: el vestido largo con su simulador, acortado y alargado, y su .glb + .tscn.
func _check_skirt_view() -> void:
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var skeleton: Skeleton3D = view.species.skeleton
	var count := skeleton.get_bone_count()
	var ring: Dictionary = _ring(LONG)
	check("se pone el vestido largo con su simulador y sus cadenas", view.set_piece(LONG.get_base_dir(), LONG.get_file(), true)
		and view.piece_physics.get(LONG, {}).get("simulador") != null
		and view.piece_physics[LONG]["simulador"].setting_count == int(ring["anillo"]["cadenas"]) + _sleeves(LONG).size())
	for value: float in [0.5, 1.0]:
		view.set_piece_length(LONG, "falda", value)
		_check_view_weights(view, skeleton, LONG, "con la falda a %.1f" % value)
	view.set_piece(LONG.get_base_dir(), LONG.get_file(), false)
	check("al quitarlo no quedan huesos ni simulador", skeleton.get_bone_count() == count and view.piece_physics.is_empty())
	view.set_piece(SHORT_AND_LONG.get_base_dir(), SHORT_AND_LONG.get_file(), true)
	view.set_piece_length(SHORT_AND_LONG, "falda", 1.5)
	_check_view_weights(view, skeleton, SHORT_AND_LONG, "alargado a 1,5")
	_check_skirt_export(view, SHORT_AND_LONG)
	view.set_piece(SHORT_AND_LONG.get_base_dir(), SHORT_AND_LONG.get_file(), false)
	main.free()


## La pieza puesta: pesos ≤ 4 que suman 1, la tela por debajo de las rodillas con las cadenas y sin pesos de las
## piernas, y los binds de las cadenas en huesos x_* que existen.
func _check_view_weights(view, skeleton: Skeleton3D, key: String, label: String) -> void:
	var mesh: MeshInstance3D = view.pieces[key]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / points.size()
	var arms: PackedByteArray = chains_script._on_arms(arrays, mesh.skin, skeleton)
	var knee := skeleton.get_bone_global_rest(skeleton.find_bone("LeftLowerLeg")).origin.y
	var bad := 0
	var low := 0
	var off := 0
	var lowest := INF
	for i in points.size():
		var total := 0.0
		var chain := 0.0
		for k in per:
			var w := weights[i * per + k]
			total += w
			var bone_name := _bind_name(mesh, skeleton, bones[i * per + k])
			if w > 0.0 and bone_name.begins_with("x_") and skeleton.find_bone(bone_name) >= 0:
				chain += w
		bad += int(absf(total - 1.0) > WEIGHT_TOL)
		if not arms[i] and points[i].y < knee:
			low += 1
			off += int(chain < 1.0 - WEIGHT_TOL)
			lowest = minf(lowest, points[i].y)
	print("  MEDIDA %s %s: bajo en y = %.3f; %d vértices bajo la rodilla, %d sin las cadenas" % [key, label, lowest, low, off])
	check("%s %s: pesos que suman 1" % [key, label], bad == 0, "%d mal" % bad)
	check("%s %s: bajo la rodilla, todo con las cadenas" % [key, label], low > 0 and off == 0, "%d de %d no" % [off, low])


## El .glb lleva los x_* de la falda (hijos de Hips o de otro x_*) y la .tscn su simulador.
func _check_skirt_export(view, key: String) -> void:
	var output := "res://salida/fisica_faldas/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var path := ProjectSettings.globalize_path(output + key.get_file() + ".glb")
	check("exporta con la falda", view.export_glb(path) == OK)
	var document := GLTFDocument.new()
	var gltf := GLTFState.new()
	var found := 0
	var parents_ok := true
	if document.append_from_file(path, gltf) == OK:
		var scene := document.generate_scene(gltf)
		var exported: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		for b in exported.get_bone_count():
			if exported.get_bone_name(b).begins_with(chains_script.prefix_of(key)):
				found += 1
				var parent := exported.get_bone_name(exported.get_bone_parent(b))
				parents_ok = parents_ok and (parent in ["Hips", "LeftLowerArm", "RightLowerArm"]  # D6d: las mangas
					or parent.begins_with(chains_script.prefix_of(key)))
		scene.free()
	var entry := _ring(key)
	var sleeve_bones := 0
	for sleeve: Dictionary in _sleeves(key):
		sleeve_bones += int(sleeve["segmentos"])
	check("el .glb lleva los huesos de la falda, hijos de Hips", found == int(entry["anillo"]["cadenas"]) * int(entry["segmentos"]) + sleeve_bones
		and parents_ok, "%d" % found)
	var text := FileAccess.get_file_as_string(path.get_basename() + ".tscn")
	check("la .tscn lleva el simulador de la falda", text.contains("Fisica_" + key.get_file())
		and text.contains("\"%s0_0\"" % chains_script.prefix_of(key)), "%d caracteres" % text.length())
