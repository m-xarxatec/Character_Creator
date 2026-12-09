extends SceneTree
# M33 (ruta/pasos/M33_piezas_que_crecen.md): «Largo» de cuernos, púas, placas y cristales (PieceAdjust, categorias.json,
# «Ajustar ▸» de Accesorios). Sin ventana. Las 4 piezas de claude_piezas_crecen: tienen «Largo» y «Tamaño»; el largo
# estira a lo largo del eje (raíz → media de los vértices) sin mover la raíz; todo a 1 deja la misma malla; Deshacer y
# Rehacer (M16); guardar → abrir; el .glb sale con el largo. Una pieza de M17 (alas) sigue sin «Largo».
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_piezas_crecen.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/piezas_crecen/*.glb.
# Que detecta el fallo: en PieceAdjust.apply, quitar `axis * (...)` (sin estirar) -> «estira lo pedido»; en
# ProjectIO._worn_params, sin poner "ajuste" -> «guardar → abrir».

const PieceAdjust := preload("res://../../godot/addons/creador/piece_adjust.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const ProjectIO := preload("res://../../godot/app/project_io.gd")
const PIECES := {"claude_piezas_crecen/cuernos_muestra": "cuernos", "claude_piezas_crecen/puas_muestra": "puas",
	"claude_piezas_crecen/placas_muestra": "placas", "claude_piezas_crecen/cristales_muestra": "cristales"}
const OLD := "claude_alas/alas_demonio"
const LONG := 1.6
const TOL := 0.00001  # metros

var failures := 0
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/piezas_crecen").simplify_path()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var panel := _panel(main)
	check("la pestaña Accesorios tiene «Ajustar»", panel != null)
	if panel != null:
		for key: String in PIECES:
			_check_piece(view, main.editor, panel, key)
		panel.buttons[OLD].button_pressed = true
		check("las alas (M17) siguen sin «Largo»", not view.adjust_of(OLD).has("largo") and view.adjust_of(OLD).size() == 3)
		view.set_piece(OLD.get_base_dir(), OLD.get_file(), false)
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


func _check_piece(view, editor, panel: Node, key: String) -> void:
	var card: Dictionary = view.library.piece(key.get_base_dir(), key.get_file())
	check(key + ": categoría «%s» con Largo y Tamaño" % PIECES[key], card.get("categoria") == PIECES[key]
		and PieceAdjust.sliders_of(card).keys() == ["largo", "tamano"])
	panel.buttons[key].button_pressed = true
	var mesh: MeshInstance3D = view.pieces.get(key)
	if mesh == null:
		check("poner " + key, false)
		return
	var whole: ArrayMesh = mesh.mesh
	panel.show_adjust(key, true)
	var sliders: Array = panel.adjust_boxes[key].find_children("*", "HSlider", true, false)
	check(key + ": dos deslizadores, el primero «Largo» de 0,5 a 2", sliders.size() == 2 and is_equal_approx(sliders[0].min_value, 0.5)
		and is_equal_approx(sliders[0].max_value, 2.0))
	if sliders.size() != 2:
		return
	var before: Array = ProjectIO.undo_state(view)
	sliders[0].value = 1.0
	check(key + ": todo a 1 deja la misma malla", mesh.mesh == whole)
	sliders[0].value = LONG
	check(key + ": el largo cambia la malla", is_equal_approx(view.adjust_of(key)["largo"], LONG) and mesh.mesh != whole)
	var root: Vector3 = view.piece_adjusts[key]["raiz"]
	var worst := _worst(whole, mesh.mesh, root)
	var tip := _extent(mesh.mesh, whole, root)
	print("  MEDIDA %s: raíz %s, error %.7f m, punta %.3f → %.3f m de la raíz" % [key, root, worst, tip.x, tip.y])
	check(key + ": estira lo pedido (la raíz no se mueve)", worst < TOL, "%.7f" % worst)
	check(key + ": la punta sale ×%.2f" % LONG, absf(tip.y / tip.x - LONG) < 0.1 * LONG, "%.3f" % (tip.y / tip.x))
	editor.undo()
	check(key + ": deshacer largo, la misma malla", mesh.mesh == whole and ProjectIO.undo_state(view) == before)
	editor.redo()
	check(key + ": rehacer largo", is_equal_approx(view.adjust_of(key)["largo"], LONG))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## Lo más lejos que queda un vértice (o una forma) de lo pedido: p' = root + (p − root) + eje · ((p − root)·eje) · (largo − 1).
func _worst(whole: ArrayMesh, now: ArrayMesh, root: Vector3) -> float:
	var a: PackedVector3Array = whole.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = now.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if a.size() != b.size() or now.get_blend_shape_count() != whole.get_blend_shape_count():
		return INF
	var axis := PieceAdjust.axis_of(a, root)
	var worst := 0.0
	for i in a.size():
		var offset := a[i] - root
		worst = maxf(worst, b[i].distance_to(root + offset + axis * (offset.dot(axis) * (LONG - 1.0))))
	var shapes_a := whole.surface_get_blend_shape_arrays(0)
	var shapes_b := now.surface_get_blend_shape_arrays(0)
	for s in shapes_a.size():
		var sa: PackedVector3Array = shapes_a[s][Mesh.ARRAY_VERTEX]
		var sb: PackedVector3Array = shapes_b[s][Mesh.ARRAY_VERTEX]
		for i in sa.size():
			worst = maxf(worst, ((sb[i] - b[i]) - (sa[i] - a[i])).length())
	return worst


## Distancia de la raíz al vértice más lejano a lo largo del eje: (antes, ahora).
func _extent(now: ArrayMesh, whole: ArrayMesh, root: Vector3) -> Vector2:
	var a: PackedVector3Array = whole.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = now.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var axis := PieceAdjust.axis_of(a, root)
	var far := Vector2.ZERO
	for i in a.size():
		far = Vector2(maxf(far.x, (a[i] - root).dot(axis)), maxf(far.y, (b[i] - root).dot(axis)))
	return far


func _check_project(view) -> void:
	var key := "claude_piezas_crecen/cuernos_muestra"
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	view.set_piece_adjust(key, "largo", LONG)
	var points: PackedVector3Array = view.pieces[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var project := ProjectFile.new_project("largo", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = ProjectIO.worn_pieces(view)
	var loaded := ProjectFile.from_text(ProjectFile.to_text(project))
	var pieces: Array = loaded["proyecto"]["personajes"][0]["piezas"]
	check("el .gmolde guarda solo el largo, en parametros → ajuste", pieces[0]["parametros"].get("ajuste", {}).keys() == ["largo"]
		and is_equal_approx(pieces[0]["parametros"]["ajuste"]["largo"], LONG),
		str(pieces[0].get("parametros")))
	var warnings := ProjectIO.wear_pieces(view, pieces)
	var again: PackedVector3Array = view.pieces[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if view.pieces.has(key) \
		else PackedVector3Array()
	var moved := INF if again.size() != points.size() else 0.0
	for i in again.size():
		moved = maxf(moved, again[i].distance_to(points[i]))
	check("guardar → abrir conserva el largo", is_equal_approx(view.adjust_of(key).get("largo", INF), LONG) and moved < TOL and warnings.is_empty(),
		"%s %.7f m %s" % [view.adjust_of(key), moved, warnings])
	pieces[0]["parametros"] = {}
	ProjectIO.wear_pieces(view, pieces)
	check("un proyecto sin ajuste abre con el largo de serie", view.adjust_of(key)["largo"] == 1.0 and not view.piece_adjusts.has(key))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


func _check_glb(view) -> void:
	var key := "claude_piezas_crecen/cuernos_muestra"
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	var normal := _exported_height(view, key, "cuernos_normal.glb")
	view.set_piece_adjust(key, "largo", LONG)
	var big := _exported_height(view, key, "cuernos_largos.glb")
	print("  MEDIDA .glb: alto de los cuernos %.4f → %.4f m" % [normal, big])
	check(".glb: los cuernos salen más largos (entre ×1,3 y ×1,8 de alto con largo 1,6)", normal > 0.0 and big > normal * 1.3
		and big < normal * 1.8, "%.4f" % (big / normal if normal > 0.0 else 0.0))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


func _exported_height(view, key: String, file: String) -> float:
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
	var height := -1.0
	var scene := GLTFDocument.new().generate_scene(state)
	for mesh: ImporterMeshInstance3D in scene.find_children("*", "ImporterMeshInstance3D", true, false):
		if mesh.name == view.pieces[key].name:
			var lo := INF
			var hi := -INF
			for p: Vector3 in mesh.mesh.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]:
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
			height = hi - lo
	scene.free()
	return height
