extends SceneTree
# M15 (ruta/pasos/M15_largo_prendas.md): largo de manga, pernera y falda (GarmentLength, «Largo ▸» de Ropa). Sin ventana.
# Por prenda: a 1, la misma malla; más corto, la medida baja hasta el corte con un borde recto y cerrado, pesos que suman
# 1, las mismas formas y sin vértices sueltos. Con base/tights corta: la piel que deja de tapar se ve (máscara) y M14
# no la borra; el .glb lleva la prenda recortada; guardar → abrir conserva el largo y un proyecto viejo abre igual.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_largo_prendas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/largo_prendas/corta.glb.
# Que detecta el fallo: en GarmentLength._mix_weights, sin dividir por la suma -> «pesos» (3 vértices del vestido); en GarmentLength.trim_mask, devolver la imagen sin tocar -> «piel»; en ProjectIO.worn_pieces,
# "parametros": {} -> «guardar → abrir».

const GarmentLength := preload("res://../../godot/addons/creador/garment_length.gd")
const PackLibrary := preload("res://../../godot/addons/creador/pack_library.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const SkinHide := preload("res://../../godot/addons/creador/skin_hide.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const ProjectIO := preload("res://../../godot/app/project_io.gd")
const PIECES := {"base/tights": ["manga", "pernera"], "claude_vestido_mangas/vestido_mangas": ["manga", "falda"],
	"claude_cargo/cargo_futurista": ["pernera"]}
const STEPS := [0.75, 0.5, 0.0]
const EDGE_TOL := 0.0001  # metros: el borde está en el corte
const SNAP := 100000.0  # posiciones a 0,01 mm para unir los vértices repetidos de las costuras de UV

var failures := 0
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/largo_prendas").simplify_path()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check_data(view)
	for key: String in PIECES:
		_check_piece(view, key)
	_check_skin(view)
	_check_project(view)
	_check_panel(main, view)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_data(view) -> void:
	for key: String in PIECES:
		check("%s declara %s" % [key, PIECES[key]], GarmentLength.kinds_of(view.library.piece(key.get_base_dir(),
			key.get_file())) == Array(PIECES[key], TYPE_STRING, "", null))
	check("una prenda sin «largos» no tiene ninguno", GarmentLength.kinds_of(view.library.piece("makehuman",
		"toigo_camisole_top")).is_empty())
	check("pernera y falda no van juntas; lo desconocido se ignora", GarmentLength.kinds_of({"largos": ["falda",
		"pernera", "cuello", "manga"]}) == Array(["falda", "manga"], TYPE_STRING, "", null))
	var library := PackLibrary.new()
	var card := {"id": "x", "tipo": "ropa", "ranura": "ropa_torso", "sigue_al_cuerpo": true,
		"derivada": {"mascara": "casquete", "separacion": 0.0}}
	check("«largos» bien escrito vale", library._check_piece(card.merged({"largos": ["manga"]}), "res://", {}) == "")
	check("«largos» que no es una lista rechaza la pieza", library._check_piece(card.merged({"largos": "manga"}),
		"res://", {}) != "")
	check("«largos» en una pieza que no sigue al cuerpo la rechaza", library._check_piece(card.merged({"largos": ["manga"],
		"sigue_al_cuerpo": false}, true), "res://", {}) != "")


func _check_piece(view, key: String) -> void:
	check("poner " + key, view.set_piece(key.get_base_dir(), key.get_file(), true))
	var mesh: MeshInstance3D = view.pieces[key]
	var full: ArrayMesh = mesh.mesh
	var full_fields := _fields(view, mesh, full)
	for kind: String in PIECES[key]:
		var field: String = GarmentLength.FIELD[kind]
		var previous: float = GarmentLength._longest(full_fields[field])
		for value: float in STEPS:
			var begin := Time.get_ticks_msec()
			view.set_piece_length(key, kind, value)
			var took := Time.get_ticks_msec() - begin
			var cut: float = view.piece_lengths[key]["cortes"][field]
			var fields := _fields(view, mesh, mesh.mesh)
			var longest: float = GarmentLength._longest(fields[field])
			print("  MEDIDA %s %s a %.2f: %.3f → %.3f m (corte %.3f), %d ms, triángulos %d → %d" % [key, kind, value,
				GarmentLength._longest(full_fields[field]), longest, cut, took, _tris(full), _tris(mesh.mesh)])
			check("%s %s a %.2f: más corta y hasta el corte" % [key, kind, value], longest < previous
				and absf(longest - cut) <= EDGE_TOL, "%.4f (corte %.4f)" % [longest, cut])
			previous = longest
			if value == 0.5:  # a 0, junto al hombro el borde sigue el de la región del brazo (ficha §7)
				_check_clean("%s %s a 0.5" % [key, kind], full, mesh.mesh, fields_cut(view, mesh, field))
		view.set_piece_length(key, kind, 1.0)
	check("%s: con todos los largos a 1, la misma malla de antes" % key, mesh.mesh == full)
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## Las medidas de una malla de la pieza puesta.
func _fields(view, mesh: MeshInstance3D, source: ArrayMesh) -> Dictionary:
	return GarmentLength.fields(source.surface_get_arrays(0), mesh.skin, view.species.skeleton, view.species.joints,
		["manga", "pernera"])


## [medidas de ese corte en la malla de ahora, corte].
func fields_cut(view, mesh: MeshInstance3D, field: String) -> Array:
	return [_fields(view, mesh, mesh.mesh)[field], view.piece_lengths[mesh_key(view, mesh)]["cortes"][field]]


func mesh_key(view, mesh: MeshInstance3D) -> String:
	return view.pieces.find_key(mesh)


## Borde recto y cerrado (las aristas de borde nuevas, en el corte), pesos que suman 1, mismas formas, nada suelto.
func _check_clean(label: String, full: ArrayMesh, trimmed: ArrayMesh, measure: Array) -> void:
	var arrays := trimmed.surface_get_arrays(0)
	var values: PackedFloat32Array = measure[0]
	var cut: float = measure[1]
	var old_edges := _border(full.surface_get_arrays(0))
	var new_edges := _border(arrays)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var at_cut := {}
	for i in vertices.size():
		if absf(values[i] - cut) <= EDGE_TOL:
			at_cut[_snap(vertices[i])] = true
	var stray := 0
	var hem := 0
	for key: String in new_edges:
		if old_edges.has(key):
			continue
		var edge: Array = new_edges[key]
		hem += 1
		if not (at_cut.has(edge[0]) and at_cut.has(edge[1])):
			stray += 1
	check("%s: borde nuevo recto y cerrado" % label, hem > 0 and stray == 0, "%d aristas de borde nuevas, %d fuera del corte"
		% [hem, stray])
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bad := 0
	for v in vertices.size():
		var total := 0.0
		for k in 4:
			total += weights[v * 4 + k]
		if absf(total - 1.0) > 0.001:
			bad += 1
	check("%s: pesos (4 que suman 1)" % label, weights.size() == vertices.size() * 4 and bad == 0, "%d mal" % bad)
	var same_shapes := trimmed.get_blend_shape_count() == full.get_blend_shape_count()
	for s in mini(trimmed.get_blend_shape_count(), full.get_blend_shape_count()):
		same_shapes = same_shapes and trimmed.get_blend_shape_name(s) == full.get_blend_shape_name(s)
	check("%s: las mismas formas" % label, same_shapes, "%d" % trimmed.get_blend_shape_count())
	var used := {}
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		used[i] = true
	check("%s: sin vértices sueltos" % label, used.size() == vertices.size(), "%d de %d" % [used.size(), vertices.size()])


## Aristas de borde (de un solo triángulo), con los vértices unidos por posición: {clave: [a, b]}.
func _border(arrays: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := {}
	for t in range(0, index.size(), 3):
		for k in 3:
			var a := _snap(vertices[index[t + k]])
			var b := _snap(vertices[index[t + (k + 1) % 3]])
			if a == b:
				continue
			var key := [a, b] if str(a) < str(b) else [b, a]
			count[str(key)] = count.get(str(key), [key, 0])
			count[str(key)][1] += 1
	var out := {}
	for key: String in count:
		if count[key][1] == 1:
			out[key] = count[key][0]
	return out


func _snap(p: Vector3) -> Vector3i:
	return Vector3i((p * SNAP).round())


func _tris(mesh: ArrayMesh) -> int:
	return mesh.surface_get_array_index_len(0) / 3


## base/tights corta: la piel más allá del corte se ve, la de debajo de la tela sigue oculta, M14 no borra piel a la
## vista y el .glb lleva la prenda recortada.
func _check_skin(view) -> void:
	var key := "base/tights"
	view.set_piece("base", "tights", true)
	var body: MeshInstance3D = view.species.mesh
	var before := SkinHide.hidden_vertices(body, BodyMaterial.get_hide_mask(body))
	view.set_piece_length(key, "manga", 0.3)
	view.set_piece_length(key, "pernera", 0.3)
	var cuts: Dictionary = view.piece_lengths[key]["cortes"]
	var body_fields := GarmentLength.fields(body.mesh.surface_get_arrays(0), body.skin, view.species.skeleton,
		view.species.joints, ["manga", "pernera"])
	var after := SkinHide.hidden_vertices(body, BodyMaterial.get_hide_mask(body))
	var shown := 0
	var changed := 0
	var freed := 0
	for v in after.size():
		var beyond := NAN
		for field: String in cuts:
			if body_fields[field][v] != GarmentLength.NO_CUT:
				beyond = body_fields[field][v] - cuts[field]
		if is_nan(beyond):
			changed += 1 if after[v] != before[v] else 0
		elif beyond > 0.0:
			shown += after[v]
		elif beyond < -GarmentLength.SKIN_MARGIN - 0.04:
			changed += 1 if after[v] != before[v] else 0
		freed += 1 if before[v] == 1 and after[v] == 0 else 0
	print("  MEDIDA piel: ocultos %d → %d (vuelven a verse %d)" % [_sum(before), _sum(after), freed])
	check("piel: nada más allá del corte queda oculto", shown == 0 and freed > 0, "%d ocultos" % shown)
	check("piel: lo de debajo de la tela (y lo que no corta) sigue igual", changed == 0, "%d cambian" % changed)
	var job: Dictionary = view.start_export(false, false, true)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var present := PackedByteArray()
	present.resize(after.size())
	for v: int in job["kept"]:
		present[v] = 1
	var wrong := 0
	var gone := 0
	for v in present.size():
		if present[v] == 1:
			continue
		gone += 1
		for field: String in cuts:
			if body_fields[field][v] != GarmentLength.NO_CUT and body_fields[field][v] > cuts[field] - GarmentLength.SKIN_MARGIN:
				wrong += 1
	print("  MEDIDA M14 con la prenda corta: %d vértices de piel borrados" % gone)
	check("M14: no borra piel que la prenda corta deja a la vista", wrong == 0 and gone > 0, "%d mal" % wrong)
	var character := GlbExporter.finish(job)
	var path := out_dir.path_join("corta.glb")
	check("exportar corta.glb", GlbExporter.write(character, null, path) == OK)
	var state := GLTFState.new()
	var read := GLTFDocument.new().append_from_file(path, state)
	var tris := -1
	if read == OK:
		var scene := GLTFDocument.new().generate_scene(state)
		for mesh: ImporterMeshInstance3D in scene.find_children("*", "ImporterMeshInstance3D", true, false):
			if mesh.name == view.pieces[key].name:
				tris = 0
				for s in mesh.mesh.get_surface_count():
					tris += mesh.mesh.get_surface_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
		scene.free()
	check(".glb: la prenda con los triángulos del editor", tris == _tris(view.pieces[key].mesh)
		and tris < _tris(view.piece_lengths[key]["entera"]), "%d (editor %d)" % [tris, _tris(view.pieces[key].mesh)])


func _sum(values: PackedByteArray) -> int:
	var total := 0
	for v in values:
		total += v
	return total


## Guardar → abrir (por texto) conserva los largos y la malla; un proyecto viejo ("parametros": {}) abre a largo 1.
func _check_project(view) -> void:
	var key := "base/tights"
	var tris := _tris(view.pieces[key].mesh)
	var worn: Array = ProjectIO.worn_pieces(view)
	var project := ProjectFile.new_project("largo", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = worn
	var loaded := ProjectFile.from_text(ProjectFile.to_text(project))
	var pieces: Array = loaded["proyecto"]["personajes"][0]["piezas"]
	var warnings := ProjectIO.wear_pieces(view, pieces)
	check("guardar → abrir conserva el largo", view.lengths_of(key) == {"manga": 0.3, "pernera": 0.3}
		and _tris(view.pieces[key].mesh) == tris and warnings.is_empty(), "%s %s" % [view.lengths_of(key), warnings])
	pieces[0]["parametros"] = {}
	ProjectIO.wear_pieces(view, pieces)
	check("un proyecto viejo abre con el largo de la prenda", view.lengths_of(key) == {"manga": 1.0, "pernera": 1.0}
		and not view.piece_lengths.has(key))
	pieces[0]["parametros"] = {"largos": {"cuello": 0.5, "manga": "corta"}}
	warnings = ProjectIO.wear_pieces(view, pieces)
	check("un largo desconocido o mal escrito: aviso y se ignora", warnings.size() == 2
		and view.lengths_of(key) == {"manga": 1.0, "pernera": 1.0}, str(warnings))
	view.set_piece("base", "tights", false)


## «Largo ▸» solo en prendas con largos y solo puestas; abierto, un deslizador por largo.
func _check_panel(main: Control, view) -> void:
	var panel: Node = null
	for node: Node in main.find_children("*", "ScrollContainer", true, false):
		if node.get("length_buttons") != null and node.get("piece_type") == "ropa":
			panel = node
	check("la pestaña Ropa tiene «Largo»", panel != null)
	if panel == null:
		return
	check("«Largo» solo en las prendas con largos", panel.length_buttons.has("base/tights")
		and not panel.length_buttons.has("makehuman/toigo_camisole_top"))
	check("«Largo» apagado sin la prenda puesta", panel.length_buttons["base/tights"].disabled)
	view.set_piece("base", "tights", true)
	panel.show_lengths("base/tights", true)
	var box: Node = panel.length_boxes.get("base/tights")
	check("abierto: un deslizador por largo", box != null and box.find_children("*", "HSlider", true, false).size() == 2)
	view.set_piece("base", "tights", false)
