extends SceneTree
# M14 (ruta/pasos/M14_borrar_piel_tapada.md): borrar la piel tapada al exportar (SkinCull, casilla del diálogo). Sin ventana.
# Con base/tights (tapa el torso, los brazos y las piernas): menos triángulos y menos bytes; lo que queda, idéntico
# (posiciones, normales, UV, color, huesos, pesos y expresiones); cabeza y manos enteras. Sin prenda o con la opción
# apagada, el .glb sale idéntico. En el rango de movimiento (rom.json, «desde» y «hasta») y en las poses dobladas no se
# ve a través de la piel borrada («hueco», la sonda de 12.1b) y asoma menos piel por la tela que sin M14.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_piel_tapada.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/piel_tapada/ (sin.glb, con.glb y cuerpo_con.glb, solo el cuerpo, para
# blender -b -P pruebas/fase_3/probar_glb_en_blender.py -- pruebas/fase_3/salida/piel_tapada/cuerpo_con.glb).
# Que detecta el fallo: en SkinCull.removable, sin el filtro de _follows -> «hueco»; KEEP_BONES sin "Hand" -> «con todo
# tapado…»; en SkinCull.apply, per = 1 para todos los arrays -> «lo que queda no cambia»; SkinCull.see_through que
# devuelve siempre false -> «prenda semitransparente».

const SkinCull := preload("res://../../godot/addons/creador/skin_cull.gd")
const MeshBaker := preload("res://../../godot/addons/creador/mesh_baker.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const SkinHide := preload("res://../../godot/addons/creador/skin_hide.gd")
const StaticPose := preload("res://../../godot/addons/creador/static_pose.gd")
const Cloth := preload("medidas_tela.gd")
const PIECE := "base/tights"
const HEAD_HANDS := ["Head", "Jaw", "Eye", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]
const FOLD_POSES := ["sentadilla", "sentarse"]
const BELOW := 0.04  # metros: los de probar_ropa_extremos.gd (12.1b)
const ABOVE := 0.09
const CELL := 0.05
const PROBE_TILTS := [30.0, 60.0]
const PROBE_TURNS := 8
const PROBE_LENGTH := 0.30
const HUECO_MAX := 0  # PROVISIONAL (M14): vértices borrados que se ven a través de la prenda en alguna pose

var failures := 0
var mask_image: Image = null  # la máscara del editor con la prenda puesta
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/piel_tapada").simplify_path()


func _initialize() -> void:
	var begin := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var bare_off := _export(view, false, "vacio_sin.glb")
	var bare_on := _export(view, true, "vacio_con.glb")
	check("sin prenda, con la opción el .glb sale idéntico", _bytes("vacio_sin.glb") == _bytes("vacio_con.glb")
		and not bare_on.has("kept"))
	check("poner %s (con máscara)" % PIECE, view.set_piece(PIECE.get_base_dir(), PIECE.get_file(), true)
		and BodyMaterial.get_hide_mask(view.species.mesh) != null)
	mask_image = BodyMaterial.get_hide_mask(view.species.mesh).get_image()
	var off := _export(view, false, "sin.glb")
	var on := _export(view, true, "con.glb")
	_export(view, true, "cuerpo_con.glb", true)
	check("con la prenda y la opción apagada, igual que sin prenda (la prenda aparte)", not off.has("kept")
		and off["arrays"][Mesh.ARRAY_VERTEX] == bare_off["arrays"][Mesh.ARRAY_VERTEX])
	_check_sizes(off, on)
	_check_same(off, on)
	_check_kept_parts(view, off, on)
	_check_read_back(off)
	_check_glass(view, off)
	var gone := _gone(off, on)
	_check_rom(view, gone)
	_check_folds(view, gone)
	main.free()
	print("  MEDIDA tiempo: %d s" % ((Time.get_ticks_msec() - begin) / 1000))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Exporta como el diálogo (sin hilo) y escribe el .glb; devuelve el trabajo con los arrays y formas del cuerpo.
## body_only: solo el cuerpo (sin prendas ni ojos), para probar_glb_en_blender.py (pide una malla).
func _export(view, cull: bool, file: String, body_only := false) -> Dictionary:
	var job: Dictionary = view.start_export(false, false, cull)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var kept := {"arrays": job["arrays"], "morphs": job["morphs"]}
	if job.has("kept"):
		kept["kept"] = job["kept"]
	var character := GlbExporter.finish(job)
	if body_only:
		for mesh: Node in character.find_children("*", "MeshInstance3D", true, false).slice(1):
			mesh.free()
	check("exportar %s" % file, GlbExporter.write(character, null, out_dir.path_join(file)) == OK)
	return kept


func _bytes(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(out_dir.path_join(file))


func _check_sizes(off: Dictionary, on: Dictionary) -> void:
	var tris_off: int = off["arrays"][Mesh.ARRAY_INDEX].size() / 3
	var tris_on: int = on["arrays"][Mesh.ARRAY_INDEX].size() / 3
	var bytes_off := _bytes("sin.glb").size()
	var bytes_on := _bytes("con.glb").size()
	print("  MEDIDA cuerpo: triángulos %d → %d (−%d), vértices %d → %d; .glb %d → %d bytes (−%.1f %%)" % [tris_off, tris_on,
		tris_off - tris_on, off["arrays"][Mesh.ARRAY_VERTEX].size(), on["arrays"][Mesh.ARRAY_VERTEX].size(), bytes_off,
		bytes_on, 100.0 * (bytes_off - bytes_on) / bytes_off])
	check("con la opción, menos triángulos de piel", tris_on < tris_off, "%d < %d" % [tris_on, tris_off])
	check("con la opción, el .glb pesa menos", bytes_on < bytes_off, "%d < %d" % [bytes_on, bytes_off])


## Cada array por vértice y cada expresión de lo que queda es el de antes en kept; los triángulos, los de antes en orden.
func _check_same(off: Dictionary, on: Dictionary) -> void:
	var kept: PackedInt32Array = on["kept"]
	var count: int = off["arrays"][Mesh.ARRAY_VERTEX].size()
	var bad := []
	for slot in Mesh.ARRAY_MAX:
		var before: Variant = off["arrays"][slot]
		var after: Variant = on["arrays"][slot]
		if slot == Mesh.ARRAY_INDEX or before == null:
			if slot != Mesh.ARRAY_INDEX and after != null:
				bad.append("array %d" % slot)
			continue
		if not _same_picked(before, after, kept, before.size() / count):
			bad.append("array %d" % slot)
	check("las mismas expresiones", on["morphs"].keys() == off["morphs"].keys(), str(on["morphs"].keys()))
	for name: String in off["morphs"]:
		if not _same_picked(off["morphs"][name], on["morphs"].get(name, PackedVector3Array()), kept, 1):
			bad.append("forma " + name)
	var before_tris := {}
	var indices: PackedInt32Array = off["arrays"][Mesh.ARRAY_INDEX]
	for t in indices.size() / 3:
		before_tris[Vector3i(indices[3 * t], indices[3 * t + 1], indices[3 * t + 2])] = true
	var after_idx: PackedInt32Array = on["arrays"][Mesh.ARRAY_INDEX]
	for t in after_idx.size() / 3:
		if not before_tris.has(Vector3i(kept[after_idx[3 * t]], kept[after_idx[3 * t + 1]], kept[after_idx[3 * t + 2]])):
			bad.append("triángulo %d" % t)
			break
	check("lo que queda no cambia (posiciones, normales, UV, color, huesos, pesos, expresiones y triángulos)", bad.is_empty(),
		str(bad.slice(0, 5)))


func _same_picked(before: Variant, after: Variant, kept: PackedInt32Array, per: int) -> bool:
	if after == null or after.size() != kept.size() * per:
		return false
	for i in kept.size():
		for k in per:
			if after[i * per + k] != before[kept[i] * per + k]:
				return false
	return true


## Ningún triángulo con un vértice de cabeza o manos (cualquier peso) se borra; tampoco uno con piel no oculta.
func _check_kept_parts(view, off: Dictionary, on: Dictionary) -> void:
	var character: Node3D = GlbExporter.build(view.species.mesh, view.species.skeleton, view.species.manifest["bones"]["sockets"], true)
	var data := SkinCull.read(character, [])
	_check_protected(character, off["arrays"], data)
	character.free()
	var map: PackedInt32Array = data["body"]
	var arrays: Array = off["arrays"]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var hidden := SkinHide.hidden_uvs(arrays[Mesh.ARRAY_TEX_UV], mask_image)
	var must := PackedByteArray()
	must.resize(hidden.size())
	must.fill(0)
	for k in bones.size():
		if weights[k] > 0.0 and data["keep"].has(map[bones[k]]):
			must[k / 4] = 1
	var head_hands := 0
	for v in hidden.size():
		head_hands += must[v]
		if hidden[v] == 0:
			must[v] = 1
	var count := func(idx: PackedInt32Array, map: Variant) -> int:
		var n := 0
		for t in idx.size() / 3:
			for k in 3:
				var v: int = idx[3 * t + k] if map == null else map[idx[3 * t + k]]
				if must[v] == 1:
					n += 1
					break
		return n
	var before: int = count.call(arrays[Mesh.ARRAY_INDEX], null)
	var after: int = count.call(on["arrays"][Mesh.ARRAY_INDEX], on["kept"])
	check("cabeza, manos y piel a la vista enteras (%d vértices de cabeza y manos)" % head_hands, head_hands > 0
		and before == after, "triángulos %d → %d" % [before, after])


## Con todo tapado (máscara opaca) y una «prenda» que es el propio cuerpo (mismos pesos: todo la sigue), solo se salvan
## los vértices con peso de cabeza o manos; la lista de huesos es la de esta prueba (HEAD_HANDS), no la de SkinCull.
func _check_protected(character: Node3D, arrays: Array, data: Dictionary) -> void:
	var skeleton := character.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var map: PackedInt32Array = data["body"]
	var bones: PackedInt32Array = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).duplicate()
	for k in bones.size():
		bones[k] = map[bones[k]]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var full := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	full.fill(Color.WHITE)
	var gone := SkinCull.removable(arrays, full, {"body": map, "keep": data["keep"],
		"cloth": [{"vertices": arrays[Mesh.ARRAY_VERTEX], "bones": bones, "weights": weights}]}, 0.0)
	var wrong := 0
	var free := 0
	for v in gone.size():
		var protected := false
		for k in range(4 * v, 4 * v + 4):
			var name := skeleton.get_bone_name(bones[k])
			if weights[k] > 0.0 and HEAD_HANDS.any(func(part: String) -> bool: return part in name):
				protected = true
		if protected and gone[v] == 1:
			wrong += 1
		free += gone[v]
	check("con todo tapado, cabeza y manos no se borran (y el resto sí)", wrong == 0 and free > 0,
		"%d de cabeza o manos borrables, %d borrables" % [wrong, free])


## La misma prenda semitransparente (transparencia 0,5 en su zona, como el editor de materiales): no tapa, no se borra nada.
func _check_glass(view, off: Dictionary) -> void:
	# El PieceShader de la vista (misma ruta que main.gd): su caché de shaders es la que reconoce las piezas.
	var shaders: GDScript = load(ProjectSettings.globalize_path("res://").path_join(
		"../../godot/addons/creador/piece_shader.gd").simplify_path())
	var mesh: MeshInstance3D = view.pieces[PIECE]
	var color: Color = shaders.get_zone_color(mesh.material_override, 0)
	shaders.set_mesh_zone(mesh, 0, color, {"zone_alpha": 0.5})
	var made: bool = shaders.glass_of(mesh) != null
	var glass := _export(view, true, "semitransparente.glb")
	shaders.set_mesh_zone(mesh, 0, color, {})
	check("prenda semitransparente: con la opción no se borra nada", made and shaders.glass_of(mesh) == null
		and glass["arrays"][Mesh.ARRAY_INDEX] == off["arrays"][Mesh.ARRAY_INDEX],
		"triángulos %d (sin opción %d)" % [glass["arrays"][Mesh.ARRAY_INDEX].size() / 3, off["arrays"][Mesh.ARRAY_INDEX].size() / 3])


## El .glb con la opción se lee con GLTFDocument y trae las mismas expresiones que el de antes.
func _check_read_back(off: Dictionary) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(out_dir.path_join("con.glb"), state)
	var scene: Node = document.generate_scene(state) if error == OK else null
	var names := []
	if scene != null:
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if (node.mesh as ArrayMesh).get_blend_shape_count() > 0 and names.is_empty():
				for i in (node.mesh as ArrayMesh).get_blend_shape_count():
					names.append(String((node.mesh as ArrayMesh).get_blend_shape_name(i)))
	check("con.glb se lee y trae las expresiones", names.size() == off["morphs"].size() and names.size() > 0, str(names))
	if scene != null:
		scene.free()


## Los vértices del cuerpo de antes que ya no están.
func _gone(off: Dictionary, on: Dictionary) -> PackedInt32Array:
	var present := PackedByteArray()
	present.resize(off["arrays"][Mesh.ARRAY_VERTEX].size())
	present.fill(0)
	for v in on["kept"]:
		present[v] = 1
	var gone := PackedInt32Array()
	for v in present.size():
		if present[v] == 0:
			gone.append(v)
	return gone


## Rango de movimiento sobre el personaje exportado (cuerpo entero y la prenda, mismo esqueleto): cada movimiento en
## «desde» y en «hasta».
func _check_rom(view, gone: PackedInt32Array) -> void:
	var character: Node3D = GlbExporter.build(view.species.mesh, view.species.skeleton, view.species.manifest["bones"]["sockets"], true,
		view.pieces.values())
	var meshes := character.find_children("*", "MeshInstance3D", true, false)
	var body := meshes[0] as MeshInstance3D
	var cloth: MeshInstance3D = null
	for mesh: MeshInstance3D in meshes:
		if mesh.name == (view.pieces[PIECE] as Node).name:
			cloth = mesh
	var skeleton := body.get_parent() as Skeleton3D
	var rom: Object = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/rom.gd").simplify_path()).new()
	var error: String = rom.load_file(ProjectSettings.globalize_path("res://").path_join("../../godot/datos/animaciones/rom.json").simplify_path())
	check("rom.json carga y la prenda está en el .glb", error == "" and cloth != null, error)
	var band := _band(body, gone)
	var worst := {"hueco": 0, "asoma": 0, "hoy": 0}
	var where := []
	var poses := 0
	if cloth != null and error == "":
		for move: Dictionary in rom.moves:
			for t: float in [0.25, 0.75]:
				skeleton.reset_bone_poses()
				StaticPose.apply(skeleton, rom.turns(move["id"], t), "Hips", [])
				var found := _measure(body, cloth, skeleton, gone, band)
				poses += 1
				if found["hueco"] > 0 or found["asoma"] > 0:
					where.append("%s %s: hueco %d, asoma %d" % [move["id"], "desde" if t == 0.25 else "hasta", found["hueco"], found["asoma"]])
				for key: String in worst:
					worst[key] = maxi(worst[key], found[key])
	character.free()
	print("  MEDIDA rango de movimiento (%d poses, %d vértices borrados, banda %d): peor hueco %d, peor asoma %d (sin M14 %d) %s" % [
		poses, gone.size(), band.size(), worst["hueco"], worst["asoma"], worst["hoy"], ", ".join(PackedStringArray(where.slice(0, 6)))])
	check("rango de movimiento: no se ve a través de la piel borrada (≤ %d)" % HUECO_MAX, worst["hueco"] <= HUECO_MAX)
	check("rango de movimiento: asoma menos piel que sin M14 (la tela de la prenda deja asomar algo ya hoy)",
		worst["asoma"] < worst["hoy"], "%d < %d" % [worst["asoma"], worst["hoy"]])


## Las poses dobladas del editor (12.1b): la vista tiene el cuerpo entero y la prenda; los vértices son los del .glb.
func _check_folds(view, gone: PackedInt32Array) -> void:
	var body: MeshInstance3D = view.species.mesh
	var cloth: MeshInstance3D = view.pieces[PIECE]
	var band := _band(body, gone)
	var found := []
	var worst := {"hueco": 0, "asoma": 0, "hoy": 0}
	for pose: String in FOLD_POSES:
		view.set_animation(pose)
		var result := _measure(body, cloth, view.species.skeleton, gone, band)
		found.append("%s: hueco %d, asoma %d (sin M14 %d)" % [pose, result["hueco"], result["asoma"], result["hoy"]])
		for key: String in worst:
			worst[key] = maxi(worst[key], result[key])
	view.set_animation("")
	print("  MEDIDA poses dobladas: %s" % ", ".join(PackedStringArray(found)))
	check("poses dobladas: sin huecos (≤ %d) y asoma menos piel que sin M14" % HUECO_MAX,
		worst["hueco"] <= HUECO_MAX and worst["asoma"] < worst["hoy"], ", ".join(PackedStringArray(found)))


## La piel que queda bajo la máscara (oculta en el editor, no borrada): la que puede asomar en el .glb.
func _band(body: MeshInstance3D, gone: PackedInt32Array) -> PackedInt32Array:
	var hidden := SkinHide.hidden_uvs(body.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV], mask_image)
	for v in gone:
		hidden[v] = 0
	var band := PackedInt32Array()
	for v in hidden.size():
		if hidden[v] == 1:
			band.append(v)
	return band


## Una pose: «hueco» = borrados sin tela por la normal que se ven a través (sonda); «asoma» = de la banda, por fuera.
func _measure(body: MeshInstance3D, cloth: MeshInstance3D, skeleton: Skeleton3D, gone: PackedInt32Array,
		band: PackedInt32Array) -> Dictionary:
	var skin: Dictionary = MeshBaker.bake(body, skeleton)
	var cloth_vertices: PackedVector3Array = MeshBaker.bake(cloth, skeleton)["vertices"]
	var tris: PackedInt32Array = cloth.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var heights := Cloth.cloth_heights(skin["vertices"], skin["normals"], gone, cloth_vertices, tris, BELOW, ABOVE, CELL)
	var grid := {}
	var holes := 0
	var today := 0  # sin M14 (la opción apagada) asoman también los borrados
	for k in gone.size():
		if heights[k] < 0.0:
			today += 1
		if is_finite(heights[k]):
			continue
		if grid.is_empty():
			grid = Cloth.cloth_grid(cloth_vertices, tris, CELL)
		var v := gone[k]
		if _seen_through(skin["vertices"][v], (skin["normals"][v] as Vector3).normalized(), cloth_vertices, tris, grid):
			holes += 1
	var over := 0
	for h in Cloth.cloth_heights(skin["vertices"], skin["normals"], band, cloth_vertices, tris, BELOW, ABOVE, CELL):
		if h < 0.0:
			over += 1
	return {"hueco": holes, "asoma": over, "hoy": today + over}


## La sonda de 12.1b (probar_ropa_extremos.gd): ¿algún rayo (la normal y PROBE_TURNS por cada PROBE_TILTS) sale sin
## cruzar la tela?
func _seen_through(point: Vector3, normal: Vector3, cloth: PackedVector3Array, tris: PackedInt32Array, grid: Dictionary) -> bool:
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var directions: Array[Vector3] = [normal]
	for tilt: float in PROBE_TILTS:
		for turn in PROBE_TURNS:
			directions.append(normal.rotated(side.rotated(normal, TAU * turn / PROBE_TURNS), deg_to_rad(tilt)))
	for direction: Vector3 in directions:
		var from := point - direction * BELOW
		var to := point + direction * PROBE_LENGTH
		var blocked := false
		var seen := {}
		for key: Vector3i in Cloth._box_cells(from, to, CELL):
			for t: int in grid.get(key, PackedInt32Array()):
				if blocked or seen.has(t):
					continue
				seen[t] = true
				blocked = Cloth.segment_hit(from, to, cloth[tris[3 * t]], cloth[tris[3 * t + 1]], cloth[tris[3 * t + 2]]) != null
			if blocked:
				break
		if not blocked:
			return true
	return false
