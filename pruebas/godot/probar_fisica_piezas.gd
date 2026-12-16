extends SceneTree
# Paso D6a (ficha `ruta/pasos/D6_fisica_cuelga.md` §6): cadenas y física de las piezas que cuelgan (PieceChains y
# HairPhysics). Con cola_tiburon, colas_kitsune, tentaculos_espalda y (D6c) las orejas de conejo y su interior (con las
# mismas cadenas): (1) sus entradas «fisica» crean «segmentos» huesos
# x_* por cadena; en reposo la malla es la misma; pesos ≤ 4 que suman 1. (2) Quieta no se mueve; al andar («caminar»), la
# punta de la malla se mueve respecto a su raíz y las articulaciones no entran en la piel ni en los choques más que el
# pelo. (3) Con Altura 0,65 y caderas al máximo, en reposo como sin cadenas y quieta. (4) Con el editor (BodyView): se
# pone con su simulador; con un peinado, quitar el peinado no rompe la cola; «Ajustar › Alto» rehace las cadenas; el
# .glb lleva los x_* y la .tscn su simulador; el informe no da error; al quitarla no queda nada. Una pieza sin «fisica»
# no lleva cadenas. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 600 godot --headless --path pruebas/godot -s probar_fisica_piezas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en PieceChains._reweight, todo a los pesos de antes (into = 0.0) -> fallan «la punta se mueve al
# andar» y «la mayoría … con la cadena»; en BodyView._hang_chains, sin HairPhysics.attach -> fallan «tiene simulador»,
# «Ajustar › Alto» y la .tscn; en PieceChains.remove, sin volver a apuntar los binds (o las cadenas del simulador) ->
# falla «quitar el peinado no rompe la cola».

const REST_MM := 0.1  # PROVISIONAL: en reposo, la malla con cadenas frente a sin ellas
const STILL_MM := 2.0  # el de probar_fisica_pelo: quieta, cada articulación a esto como mucho
const SWING_MM := 20.0  # PROVISIONAL (ficha §6): al andar, la punta de la malla se aparta de su raíz al menos esto
const SKIN_MM := 30.0  # PROVISIONAL: antes igualaba al pelo más profundo (30 mm); long01 hoy entra 10 (probar_fisica_por_peinado): lo que entra en la piel
const SINK_MM := 5.0  # el del pelo (probar_fisica_pelo): lo que entra en los choques del simulador
const WEIGHT_TOL := 0.001
const DT := 1.0 / 60.0
const STILL_FRAMES := 60
const WALK_FRAMES := 120  # 2 s de «caminar»
const EVERY := 3
const CELL := 0.05
const PIECES := ["claude_cola_tiburon/cola_tiburon", "claude_tentaculos/tentaculos_espalda", "claude_colas/colas_kitsune",
	"claude_conejo/orejas_conejo", "claude_conejo/orejas_conejo_interior"]  # D6c: las orejas de conejo
const EARS := ["claude_conejo/orejas_conejo", "claude_conejo/orejas_conejo_interior"]  # D6c: las mismas cadenas
const BIG := {"height": 0.0, "hip_width": 1.0, "hip_depth": 1.0}
const TAIL := "claude_cola_tiburon/cola_tiburon"
const HAIR := "makehuman/bob02"
const PLAIN := "claude_alas/alas_demonio"
const OUTPUT := "res://salida/fisica_piezas/"
var failures := 0
var root_dir: String
var addon: String
var library
var chains_script: GDScript
var physics: GDScript
var pieces: GDScript
var baker: GDScript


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
	_check_entries()
	for key: String in PIECES:
		await _check_piece(key)
	await _check_view()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _card(key: String) -> Dictionary:
	return library.piece(key.get_base_dir(), key.get_file())


## Las entradas de los packs valen y una mal escrita no.
func _check_entries() -> void:
	for key: String in PIECES:
		var entries: Array[Dictionary] = chains_script.entries_of(_card(key))
		check("%s: trae cadenas en «fisica»" % key, not entries.is_empty(), "%d" % entries.size())
	var good: Dictionary = chains_script.entries_of(_card(TAIL))[0]
	check("una entrada buena vale", chains_script.check_entry(good) == "")
	for wrong: Dictionary in [{"raiz": 3}, {"desde": [0, 1]}, {"por": [[0, 1, "a"]]}, {"segmentos": 1}, {"segmentos": 99}]:
		var bad := good.duplicate(true)
		bad.merge(wrong, true)
		check("una entrada mal escrita no vale: %s" % str(wrong), chains_script.check_entry(bad) != "")
	check("D6c: el interior de las orejas lleva las mismas cadenas que las orejas (se mueven juntos)",
		chains_script.entries_of(_card(EARS[0])) == chains_script.entries_of(_card(EARS[1])))
	check("las de F12 (sin «desde») no son cadenas", chains_script.entries_of({"fisica": [{"arrastre": 0.6}]}).is_empty())


## (1), (2) y (3) con el núcleo, sin el editor.
func _check_piece(key: String) -> void:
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
	pieces.follow(mesh, species.mesh)
	updater.pieces.append(mesh)
	var original: ArrayMesh = mesh.mesh
	var before: PackedVector3Array = baker.bake(mesh, skeleton)["vertices"]
	var entries: Array[Dictionary] = chains_script.entries_of(_card(key))
	var count := skeleton.get_bone_count()
	var chains: Array[PackedStringArray] = chains_script.build(mesh, skeleton, entries, chains_script.prefix_of(key), original)
	var sizes_ok := chains.size() == entries.size()
	for c in chains.size():
		sizes_ok = sizes_ok and chains[c].size() == int(entries[c]["segmentos"]) and chains[c][0].begins_with(chains_script.prefix_of(key))
	check("%s: una cadena por entrada con «segmentos» huesos x_*, al final del esqueleto" % key, sizes_ok
		and skeleton.get_bone_name(count).begins_with("x_"), "%d cadenas, %d huesos" % [chains.size(), skeleton.get_bone_count() - count])
	var rest := _gap(before, baker.bake(mesh, skeleton)["vertices"])
	print("  MEDIDA %s: en reposo, con cadenas a %.5f mm de sin ellas" % [key, rest])
	check("%s: en reposo, la malla es la misma" % key, rest <= REST_MM, "%.5f mm" % rest)
	_check_weights(key, mesh, skeleton)
	var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh,
		chains_script.settings_of(entries, skeleton, "Fisica_prueba"))
	check("%s: hay simulador, con choques en las piernas" % key, simulator != null
		and simulator.get_children().any(func(shape: Node) -> bool: return shape.bone_name == "LeftLowerLeg"))
	if simulator != null:
		await _run(key, species, mesh, simulator, chains, entries)
		updater.update(BIG, false)
		physics.refit(simulator, species.mesh)
		var plain: MeshInstance3D = pieces.attach(library.load_piece(key.get_base_dir(), key.get_file()), skeleton)
		pieces.follow(plain, species.mesh)
		var big_rest := _gap(baker.bake(plain, skeleton)["vertices"], baker.bake(mesh, skeleton)["vertices"])
		pieces.detach(plain)
		print("  MEDIDA %s: con Altura 0,65 y caderas al máximo, en reposo a %.5f mm de sin cadenas" % [key, big_rest])
		check("%s: con otro cuerpo, en reposo como sin cadenas (siguen a la raíz)" % key, big_rest <= REST_MM, "%.5f mm" % big_rest)
		var still := await _still(skeleton, chains)
		check("%s: con otro cuerpo, quieta no se mueve" % key, still <= STILL_MM, "%.2f mm" % still)
	species.scene.free()


## Pesos: ≤ 4 por vértice que suman 1, y la mayoría de los vértices en la cadena.
func _check_weights(key: String, mesh: MeshInstance3D, skeleton: Skeleton3D) -> void:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / count
	var bad := 0
	var on_chain := 0
	for i in count:
		var total := 0.0
		var used := 0
		var chain := 0.0
		for k in per:
			var w := weights[i * per + k]
			total += w
			used += int(w > 0.0)
			if w > 0.0 and String(mesh.skin.get_bind_name(bones[i * per + k])).begins_with("x_"):
				chain += w
		bad += int(used > 4 or absf(total - 1.0) > WEIGHT_TOL)
		on_chain += int(chain > 0.5)
	check("%s: pesos ≤ 4 que suman 1" % key, bad == 0, "%d vértices mal" % bad)
	check("%s: la mayoría de los vértices van con la cadena" % key, on_chain > count / 2, "%d de %d" % [on_chain, count])


## (2): quieta y al andar.
func _run(key: String, species, mesh: MeshInstance3D, simulator: SpringBoneSimulator3D,
		chains: Array[PackedStringArray], entries: Array[Dictionary]) -> void:
	var skeleton: Skeleton3D = species.skeleton
	var still := await _still(skeleton, chains)
	print("  MEDIDA %s: quieta, %.3f mm" % [key, still])
	check("%s: quieta no se mueve" % key, still <= STILL_MM, "%.3f mm" % still)
	var animations = load(addon.path_join("animation_set.gd")).new()
	animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json"))
	root.add_child(animations.scene)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, skeleton, animations.bones, animations.hips)
	retarget.capture()
	var tips := _tips(mesh, skeleton, entries)
	var joints := PackedInt32Array()
	for chain in chains:
		for bone_name in chain:
			joints.append(skeleton.find_bone(bone_name))
	var skin := _prepare(species.mesh, skeleton)
	var samples: Array = []
	var sink := [-INF]
	var on_update := func() -> void:
		var globals: Array[Transform3D] = []
		for b in skeleton.get_bone_count():
			globals.append(skeleton.get_bone_global_pose(b))
		samples.append(globals)
		for bone in joints:
			sink[0] = maxf(sink[0], _sink(simulator, globals[bone].origin))
	animations.play("caminar")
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
	var swing := 0.0
	for tip: Dictionary in tips:
		var first: Vector3 = _tip_from_root(tip, samples[0])
		for s in samples:
			swing = maxf(swing, _tip_from_root(tip, s).distance_to(first))
	var quiet := _depths(joints, samples[0], _skin(skin, samples[0]))
	var worst := 0.0
	for s in range(1, samples.size(), EVERY):
		var depth := _depths(joints, samples[s], _skin(skin, samples[s]))
		for k in depth.size():
			worst = maxf(worst, depth[k] - maxf(quiet[k], 0.0))
	print("  MEDIDA %s al andar: la punta se aparta de su raíz %.1f mm; entra en la piel %.1f mm, en los choques %.1f mm"
		% [key, swing * 1000.0, worst * 1000.0, sink[0] * 1000.0])
	check("%s: la punta se mueve al andar" % key, swing * 1000.0 >= SWING_MM, "%.1f mm" % (swing * 1000.0))
	check("%s: al andar no entra en la piel más que el pelo" % key, worst * 1000.0 <= SKIN_MM, "%.1f mm" % (worst * 1000.0))
	check("%s: al andar no entra en los choques" % key, sink[0] * 1000.0 <= SINK_MM, "%.1f mm" % (sink[0] * 1000.0))


## Lo que más se aparta una articulación de donde estaba en STILL_FRAMES quieta, en mm.
func _still(skeleton: Skeleton3D, chains: Array[PackedStringArray]) -> float:
	var start := {}
	for chain in chains:
		for bone_name in chain:
			start[skeleton.find_bone(bone_name)] = skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
	var worst := [0.0]
	var on_update := func() -> void:
		for bone: int in start:
			worst[0] = maxf(worst[0], skeleton.get_bone_global_pose(bone).origin.distance_to(start[bone]))
	skeleton.skeleton_updated.connect(on_update)
	for f in STILL_FRAMES:
		await _step(skeleton)
	skeleton.skeleton_updated.disconnect(on_update)
	return worst[0] * 1000.0


## Por cadena, el vértice más cercano a «hasta» (en la malla de serie): su posición en reposo, sus huesos y pesos, y la
## raíz de la cadena.
func _tips(mesh: MeshInstance3D, skeleton: Skeleton3D, entries: Array[Dictionary]) -> Array:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = load(addon.path_join("hair_chains.gd"))._shaped_points(mesh, arrays)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / points.size()
	var out := []
	for entry in entries:
		var end := Vector3(entry["hasta"][0], entry["hasta"][1], entry["hasta"][2])
		var best := 0
		for i in points.size():
			if points[i].distance_squared_to(end) < points[best].distance_squared_to(end):
				best = i
		var parts := []
		for k in per:
			var w := weights[best * per + k]
			if w > 0.0:
				var bind := bones[best * per + k]
				var bone := mesh.skin.get_bind_bone(bind)
				parts.append([bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(bind)), mesh.skin.get_bind_pose(bind), w])
		out.append({"point": points[best], "parts": parts, "root": skeleton.find_bone(entry["raiz"])})
	return out


## La punta en el marco de la raíz de su cadena (piel por CPU).
func _tip_from_root(tip: Dictionary, globals: Array) -> Vector3:
	var p := Vector3.ZERO
	for part: Array in tip["parts"]:
		p += part[2] * (globals[part[0]] * (part[1] as Transform3D) * (tip["point"] as Vector3))
	return (globals[tip["root"]] as Transform3D).affine_inverse() * p


## (4) con el editor.
func _check_view() -> void:
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var skeleton: Skeleton3D = view.species.skeleton
	var count := skeleton.get_bone_count()
	check("una pieza sin «fisica» no lleva cadenas", view.set_piece(PLAIN.get_base_dir(), PLAIN.get_file(), true)
		and skeleton.get_bone_count() == count and view.piece_physics.is_empty())
	view.set_piece(PLAIN.get_base_dir(), PLAIN.get_file(), false)
	check("se ponen un peinado y la cola", view.set_piece(HAIR.get_base_dir(), HAIR.get_file(), true)
		and view.set_piece(TAIL.get_base_dir(), TAIL.get_file(), true))
	var state: Dictionary = view.piece_physics.get(TAIL, {})
	check("la cola tiene simulador con sus cadenas", state.get("simulador") != null
		and state["simulador"].setting_count == chains_script.entries_of(_card(TAIL)).size())
	view.set_piece(HAIR.get_base_dir(), HAIR.get_file(), false)
	check("quitar el peinado no rompe la cola (binds y simulador, por nombre)", _bound_by_name(view, skeleton))
	var bone := skeleton.find_bone(chains_script.prefix_of(TAIL) + "0_0")
	var low := skeleton.get_bone_global_rest(bone).origin
	view.set_piece_adjust(TAIL, "alto", 0.1)
	bone = skeleton.find_bone(chains_script.prefix_of(TAIL) + "0_0")
	var high := skeleton.get_bone_global_rest(bone).origin if bone >= 0 else low
	var rebuilt: SpringBoneSimulator3D = view.piece_physics[TAIL]["simulador"]
	check("«Ajustar › Alto» rehace las cadenas con la cola (sube 10 cm)", absf(high.y - low.y - 0.1) < 0.005
		and rebuilt != null and _bound_by_name(view, skeleton), "%.1f mm" % ((high.y - low.y) * 1000.0))
	var report: Array = view.check_report()
	var errors := report.filter(func(result: Dictionary) -> bool: return result["nivel"] == "error")
	check("el informe no da error con la cola", errors.is_empty(), str(errors.map(func(r: Dictionary) -> String: return r["id"])))
	_check_export(view)
	view.set_piece(TAIL.get_base_dir(), TAIL.get_file(), false)
	check("al quitarla no quedan huesos ni simulador", skeleton.get_bone_count() == count and view.piece_physics.is_empty()
		and skeleton.find_children("*", "SpringBoneSimulator3D", false, false).is_empty())
	main.free()


## Los binds con nombre de la cola apuntan a ese hueso y las cadenas del simulador a huesos x_ que existen.
func _bound_by_name(view, skeleton: Skeleton3D) -> bool:
	var mesh: MeshInstance3D = view.pieces[TAIL]
	for i in mesh.skin.get_bind_count():
		var bind_name := String(mesh.skin.get_bind_name(i))
		if bind_name != "" and mesh.skin.get_bind_bone(i) >= 0 and skeleton.get_bone_name(mesh.skin.get_bind_bone(i)) != bind_name:
			return false
	var simulator: SpringBoneSimulator3D = view.piece_physics[TAIL]["simulador"]
	for i in simulator.setting_count:
		if simulator.get_joint_count(i) == 0 or not skeleton.get_bone_name(simulator.get_joint_bone(i, 0)).begins_with("x_"):
			return false
	return true


## El .glb lleva los x_* de la cola (hijos de Hips o de otro x_*) y la .tscn su simulador.
func _check_export(view) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var path := ProjectSettings.globalize_path(OUTPUT + "cola_tiburon.glb")
	check("exporta", view.export_glb(path) == OK)
	var document := GLTFDocument.new()
	var gltf := GLTFState.new()
	var scene: Node = null
	if document.append_from_file(path, gltf) == OK:
		scene = document.generate_scene(gltf)
	var found := 0
	var parents_ok := true
	if scene != null:
		var exported: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		for b in exported.get_bone_count():
			var name := exported.get_bone_name(b)
			if name.begins_with(chains_script.prefix_of(TAIL)):
				found += 1
				var parent := exported.get_bone_name(exported.get_bone_parent(b))
				parents_ok = parents_ok and (parent == "Hips" or parent.begins_with(chains_script.prefix_of(TAIL)))
		scene.free()
	var segments: int = chains_script.entries_of(_card(TAIL))[0]["segmentos"]
	check("el .glb lleva los huesos de la cola, hijos de Hips", found == segments and parents_ok, "%d" % found)
	var text := FileAccess.get_file_as_string(path.get_basename() + ".tscn")
	check("la .tscn lleva el simulador de la cola", text.contains("Fisica_cola_tiburon")
		and text.contains("\"%s0_0\"" % chains_script.prefix_of(TAIL)), "%d caracteres" % text.length())


func _step(skeleton: Skeleton3D) -> void:
	skeleton.advance(DT)
	await process_frame


## La mayor distancia entre dos listas de puntos, en mm.
func _gap(a: PackedVector3Array, b: PackedVector3Array) -> float:
	if a.size() != b.size():
		return INF
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst * 1000.0


## Lo que más entra el punto en alguna colisión del simulador (negativo = fuera de todas). Como probar_fisica_pelo.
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


## Lo que hace falta para poner la piel del cuerpo por CPU (con las formas puestas). Como probar_fisica_por_peinado.
func _prepare(mesh: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var arrays := mesh.mesh.surface_get_arrays(0)
	baker._add_shapes(mesh, arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], {})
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
