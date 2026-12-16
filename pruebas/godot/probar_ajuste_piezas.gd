extends SceneTree
# M17 (ruta/pasos/M17_assets_deslizadores.md): tamaño y posición de las piezas por su «categoria» (PieceAdjust,
# «Ajustar ▸» de Accesorios). Sin ventana. Una pieza de cada categoría (alas, cola, tentaculos) y la cola de tiburón:
# tienen sus deslizadores, mueven los vértices lo pedido desde su raíz (las formas, con el mismo desplazamiento), se
# deshacen y rehacen (M16), se guardan y se abren; el .glb lleva el tamaño. Sin categoría, ningún deslizador.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_ajuste_piezas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/ajuste_piezas/alas_{normal,grande}.glb.
# Que detecta el fallo: en PieceAdjust.apply, sin sumar `shift` -> «mueve lo pedido»; en ProjectIO._worn_params, sin
# poner "ajuste" -> «guardar → abrir».

const PieceAdjust := preload("res://../../godot/addons/creador/piece_adjust.gd")
const PackLibrary := preload("res://../../godot/addons/creador/pack_library.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const ProjectIO := preload("res://../../godot/app/project_io.gd")
const PIECES := {"claude_alas/alas_demonio": "alas", "claude_colas/colas_kitsune": "cola",
	"claude_cola_tiburon/cola_tiburon": "cola", "claude_tentaculos/tentaculos_espalda": "tentaculos"}
const PLAIN := "claude_gorras/gorra_plana"  # accesorio con pesos y sin categoría
const WANTED := {"tamano": 1.4, "alto": 0.05, "adelante": -0.03}
const NEUTRAL_M17 := {"tamano": 1.0, "alto": 0.0, "adelante": 0.0}  # M33: PieceAdjust.NEUTRAL ya lleva «largo»
const TOL := 0.00001  # metros

var failures := 0
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/ajuste_piezas").simplify_path()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var panel := _panel(main)
	check("la pestaña Accesorios tiene «Ajustar»", panel != null)
	_check_data(view)
	if panel != null:
		for key: String in PIECES:
			_check_piece(view, main.editor, panel, key)
		check("sin categoría, sin «Ajustar»", panel.buttons.has(PLAIN) and not panel.adjust_buttons.has(PLAIN))
	_check_project(view)
	_check_glb(view)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _panel(main: Control) -> Node:
	for node: Node in main.find_children("*", "ScrollContainer", true, false):
		if node.get("adjust_buttons") != null and node.get("piece_type") == "accesorio":
			return node
	return null


func _check_data(view) -> void:
	for key: String in PIECES:
		var card: Dictionary = view.library.piece(key.get_base_dir(), key.get_file())
		check("%s es de «%s» con tamaño, altura y delante" % [key, PIECES[key]], card.get("categoria") == PIECES[key]
			and PieceAdjust.sliders_of(card).keys() == ["tamano", "alto", "adelante"])
	check("sin categoría o con una desconocida, ninguno", PieceAdjust.sliders_of(view.library.piece(PLAIN.get_base_dir(),
		PLAIN.get_file())).is_empty() and PieceAdjust.sliders_of({"categoria": "nada"}).is_empty())
	var library := PackLibrary.new()
	var card := {"id": "x", "tipo": "accesorio", "ranura": "accesorio", "sigue_al_cuerpo": true,
		"derivada": {"mascara": "casquete", "separacion": 0.0}}
	check("«categoria» texto vale", library._check_piece(card.merged({"categoria": "alas"}), "res://", {}) == "")
	check("«categoria» que no es texto rechaza la pieza", library._check_piece(card.merged({"categoria": 3}),
		"res://", {}) != "")


## Desde el panel: deslizadores, vértices movidos lo pedido, Deshacer y Rehacer.
func _check_piece(view, editor, panel: Node, key: String) -> void:
	check(key + ": «Ajustar» apagado sin ponerla", panel.adjust_buttons[key].disabled)
	panel.buttons[key].button_pressed = true
	var mesh: MeshInstance3D = view.pieces.get(key)
	if mesh == null:
		check("poner " + key, false)
		return
	var whole: ArrayMesh = mesh.mesh
	panel.show_adjust(key, true)
	var sliders: Array = panel.adjust_boxes[key].find_children("*", "HSlider", true, false)
	check(key + ": tres deslizadores", sliders.size() == 3)
	if sliders.size() != 3:
		return
	var before: Array = ProjectIO.undo_state(view)
	sliders[0].value = WANTED["tamano"]
	check(key + ": tamaño cambia la malla", is_equal_approx(view.adjust_of(key)["tamano"], WANTED["tamano"]) and mesh.mesh != whole)
	editor.undo()
	check(key + ": deshacer tamaño, la misma malla", _same_mesh(mesh.mesh, whole) and ProjectIO.undo_state(view) == before)
	editor.redo()
	check(key + ": rehacer tamaño", is_equal_approx(view.adjust_of(key)["tamano"], WANTED["tamano"]))
	sliders = panel.adjust_boxes[key].find_children("*", "HSlider", true, false)
	sliders[1].value = WANTED["alto"]
	sliders[2].value = WANTED["adelante"]
	var root: Vector3 = view.piece_adjusts[key]["raiz"]
	var worst := _worst(whole, mesh.mesh, root)
	print("  MEDIDA %s: raíz %s, error %.7f m" % [key, root, worst])
	check(key + ": mueve lo pedido (posiciones y formas)", worst < TOL, "%.7f" % worst)
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## Lo más lejos que queda un vértice (o una forma) de lo pedido: root + (p - root) · tamaño + (0, alto, adelante).
func _worst(whole: ArrayMesh, now: ArrayMesh, root: Vector3) -> float:
	var shift := Vector3(0.0, WANTED["alto"], WANTED["adelante"])
	var a: PackedVector3Array = whole.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = now.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if a.size() != b.size() or now.get_blend_shape_count() != whole.get_blend_shape_count():
		return INF
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, b[i].distance_to(root + (a[i] - root) * WANTED["tamano"] + shift))
	var shapes_a := whole.surface_get_blend_shape_arrays(0)
	var shapes_b := now.surface_get_blend_shape_arrays(0)
	for s in shapes_a.size():
		var sa: PackedVector3Array = shapes_a[s][Mesh.ARRAY_VERTEX]
		var sb: PackedVector3Array = shapes_b[s][Mesh.ARRAY_VERTEX]
		for i in sa.size():
			worst = maxf(worst, ((sb[i] - b[i]) - (sa[i] - a[i])).length())
	return worst


## Guardar → abrir (por texto) conserva el ajuste y la malla; un proyecto viejo abre sin ajuste; lo mal escrito avisa.
func _check_project(view) -> void:
	var key := "claude_cola_tiburon/cola_tiburon"
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	for name: String in WANTED:
		view.set_piece_adjust(key, name, WANTED[name])
	var points: PackedVector3Array = view.pieces[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var project := ProjectFile.new_project("ajuste", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = ProjectIO.worn_pieces(view)
	var loaded := ProjectFile.from_text(ProjectFile.to_text(project))
	var pieces: Array = loaded["proyecto"]["personajes"][0]["piezas"]
	var warnings := ProjectIO.wear_pieces(view, pieces)
	var again: PackedVector3Array = view.pieces[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if view.pieces.has(key) \
		else PackedVector3Array()
	var moved := INF if again.size() != points.size() else 0.0
	for i in again.size():
		moved = maxf(moved, again[i].distance_to(points[i]))
	var same := WANTED.keys().all(func(name: String) -> bool: return is_equal_approx(view.adjust_of(key).get(name, INF), WANTED[name]))
	check("guardar → abrir conserva el ajuste", same and moved < TOL and warnings.is_empty(),
		"%s %.7f m %s" % [view.adjust_of(key), moved, warnings])
	pieces[0]["parametros"] = {}
	ProjectIO.wear_pieces(view, pieces)
	check("un proyecto viejo abre sin ajuste", view.adjust_of(key) == NEUTRAL_M17 and not view.piece_adjusts.has(key))
	pieces[0]["parametros"] = {"ajuste": {"ancho": 1.2, "tamano": "grande"}}
	warnings = ProjectIO.wear_pieces(view, pieces)
	check("un ajuste desconocido o mal escrito: aviso y se ignora", warnings.size() == 2
		and view.adjust_of(key) == NEUTRAL_M17, str(warnings))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## El .glb lleva las alas con el tamaño del editor: su ancho exportado crece lo mismo que en el editor.
func _check_glb(view) -> void:
	var key := "claude_alas/alas_demonio"
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	var normal := _exported_width(view, key, "alas_normal.glb")
	view.set_piece_adjust(key, "tamano", WANTED["tamano"])
	var big := _exported_width(view, key, "alas_grande.glb")
	print("  MEDIDA .glb: ancho de las alas %.4f → %.4f m" % [normal, big])
	check(".glb: las alas con el tamaño del editor", normal > 0.0 and absf(big / normal - WANTED["tamano"]) < 0.01,
		"%.4f" % (big / normal if normal > 0.0 else 0.0))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


func _exported_width(view, key: String, file: String) -> float:
	var job: Dictionary = view.start_export(false)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var path := out_dir.path_join(file)
	if GlbExporter.write(GlbExporter.finish(job), null, path) != OK:
		return -1.0
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(path, state) != OK:
		return -1.0
	var width := -1.0
	var scene := GLTFDocument.new().generate_scene(state)
	for mesh: ImporterMeshInstance3D in scene.find_children("*", "ImporterMeshInstance3D", true, false):
		if mesh.name == view.pieces[key].name:
			var aabb := AABB()
			var first := true
			for p: Vector3 in mesh.mesh.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]:
				aabb = AABB(p, Vector3.ZERO) if first else aabb.expand(p)
				first = false
			width = aabb.size.x
	scene.free()
	return width


## F124: la misma malla o una igual (las piezas con cadenas de física la rehacen al deshacer: otro objeto, mismo contenido).
func _same_mesh(a: ArrayMesh, b: ArrayMesh) -> bool:
	return a == b or (a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			and a.surface_get_blend_shape_arrays(0) == b.surface_get_blend_shape_arrays(0))
