extends SceneTree
# M72 (ruta/pasos/M72_deshacer_color_sitio.md): Deshacer y Rehacer devuelven el color, las zonas y el sitio de una pieza
# que sigue puesta (Colocar) y el «Ajustar» (M17). Un arrastre de selector o de gizmo es UN solo cambio. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_deshacer_color_sitio.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en ProjectIO.wear_state, sin la llamada a _restore_look -> fallan color, zona y sitio.

const ProjectIO := preload("res://../../godot/app/project_io.gd")
const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const COAT := "claude_bomber/bomber_verde"
const HALO := "base/halo"
const WINGS := "claude_alas/alas_demonio"
const PieceImport := preload("res://../../godot/addons/creador/piece_import.gd")
const DIR := "user://deshacer_propio"

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var editor = main.editor
	var coat: Node = _panel(main, COAT)
	var extras: Node = _panel(main, HALO)
	check("hay paneles", coat != null and extras != null)
	if coat != null and extras != null:
		coat.buttons[COAT].button_pressed = true
		extras.buttons[HALO].button_pressed = true
		_check_color(view, editor, coat)
		_check_zone(view, editor, coat)
		_check_material(view, editor, coat)
		_check_place(view, editor, extras)
		var wings: Node = _panel(main, WINGS)
		check("hay panel de alas", wings != null and wings.adjust_buttons.has(WINGS))
		if wings != null:
			wings.buttons[WINGS].button_pressed = true
			_check_adjust(view, editor, wings)
	_check_own_color(main)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _panel(main: Control, key: String) -> Node:
	for node: Node in main.find_children("*", "ScrollContainer", true, false):
		if node.get("buttons") != null and node.buttons.has(key):
			return node
	return null


## Deshacer deja el estado de antes (exacto) y rehacer el de después; y fue UN solo paso (el anterior sigue ahí).
func _round(view, editor, label: String, before: Array, steps: int) -> void:
	var after: Array = ProjectIO.undo_state(view)
	check(label + ": hay cambio", after != before)
	for i in steps:
		editor.undo()
	check("deshacer " + label, ProjectIO.undo_state(view) == before)
	for i in steps:
		editor.redo()
	check("rehacer " + label, ProjectIO.undo_state(view) == after)
	editor.undo()  # se deja deshecho, para que el siguiente paso parta de «antes»


## Un arrastre de selector de color: pulsar, varios cambios, cerrar.
func _drag_picker(picker: Button, colors: Array) -> void:
	picker.pressed.emit()
	for color: Color in colors:
		picker.color = color
		picker.color_changed.emit(color)
	picker.popup_closed.emit()


func _check_color(view, editor, panel: Node) -> void:
	var before: Array = ProjectIO.undo_state(view)
	_drag_picker(panel.pickers[COAT], [Color(0.9, 0.1, 0.1), Color(0.1, 0.9, 0.1), Color(0.2, 0.3, 0.8)])
	check("color puesto", view.piece_color(COAT).is_equal_approx(Color(0.2, 0.3, 0.8)))
	_round(view, editor, "color (arrastre = un paso)", before, 1)
	check("el selector sigue a Deshacer", panel.pickers[COAT].color.is_equal_approx(view.piece_color(COAT)))


func _check_zone(view, editor, panel: Node) -> void:
	var before: Array = ProjectIO.undo_state(view)
	panel.show_zones(COAT, true)
	var pickers: Array = panel.zone_boxes[COAT].find_children("*", "Button", true, false).filter(func(node: Node) -> bool: return node.has_method("swatch_size"))  # IB.1: casillas de color
	check("hay zonas con selector", pickers.size() >= 2)
	_drag_picker(pickers[1], [Color(0.5, 0.0, 0.5), Color(1, 0.5, 0)])
	_round(view, editor, "color de zona", before, 1)


func _check_material(view, editor, panel: Node) -> void:
	var before: Array = ProjectIO.undo_state(view)
	panel.show_zones(COAT, true)
	var options: Array = panel.zone_boxes[COAT].find_children("*", "OptionButton", true, false)
	var current: int = options[1].selected
	options[1].select((current + 1) % options[1].item_count)
	options[1].item_selected.emit(options[1].selected)
	_round(view, editor, "material de zona", before, 1)


func _check_place(view, editor, panel: Node) -> void:
	var before: Array = ProjectIO.undo_state(view)
	panel.place_buttons[HALO].button_pressed = true
	var gizmo = panel.place_row.gizmo
	gizmo.moved_by.emit(Vector3.UP, 0.02)
	gizmo.moved_by.emit(Vector3.RIGHT, 0.03)
	gizmo.turned_by.emit(Vector3.UP, 0.4)
	gizmo.released.emit()
	_round(view, editor, "colocar (arrastre = un paso)", before, 1)
	check("«Colocar» sigue abierto y bien", panel.place_row != null and view.accessories.has(HALO))
	panel.place_buttons[HALO].button_pressed = false


func _check_adjust(view, editor, panel: Node) -> void:
	# «Ajustar» ya lo cubría M17; aquí: un paso, y deshacer devuelve también color y sitio.
	var before: Array = ProjectIO.undo_state(view)
	panel.show_adjust(WINGS, true)
	var slider: HSlider = panel.adjust_boxes[WINGS].find_children("*", "HSlider", true, false)[0]
	slider.value = slider.max_value
	_round(view, editor, "ajustar", before, 1)


## F69: pieza importada con colores propios (sin «principal»): elegir un color y deshacer devuelve el de cada parte.
func _check_own_color(main: Control) -> void:
	var view = main.body_view
	var editor = main.editor
	DirAccess.make_dir_recursive_absolute(DIR)
	var dagger := Node3D.new()
	for k: int in 2:
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.1 + 0.1 * k, 0.05)
		var instance := MeshInstance3D.new()
		instance.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = [Color(0.35, 0.1, 0.05), Color(0.7, 0.72, 0.75)][k]
		instance.material_override = material
		dagger.add_child(instance)
		instance.owner = dagger
	var state := GLTFState.new()
	var glb := DIR.path_join("daga.glb")
	GLTFDocument.new().append_from_scene(dagger, state)
	GLTFDocument.new().write_to_filesystem(state, glb)
	dagger.free()
	var read := PieceImport.read(glb)
	var meta := {"nombre": "Daga F69", "autor": "", "origen": "", "especie": "humana", "hueso": "socket_hand_r"}
	var saved := PieceImport.save(read["partes"], meta, "user://packs")
	var id: String = saved.get("pack", "")
	check("F69: pieza propia guardada", read["error"] == "" and saved["error"] == "" and id != "")
	if id != "":
		view.rescan_packs()
		var key := id.path_join(id)
		check("F69: se pone con colores propios", view.set_piece(id, id, true) and view.accessories[key].has_meta("own_colors"))
		var before: Array = ProjectIO.undo_state(view)
		check("F69: sin color principal", before.any(func(p: Dictionary) -> bool: return p["pieza"] == id and p["colores"].is_empty()))
		editor.begin_change()
		view.set_piece_color(key, Color(0.2, 0.9, 0.3))
		editor.end_change()
		_round(view, editor, "F69: color de pieza con colores propios", before, 1)
		view.set_piece(id, id, false)
		_remove_tree("user://packs/" + id)
	_remove_tree(DIR)


func _remove_tree(folder: String) -> void:
	for name: String in DirAccess.get_directories_at(folder):
		_remove_tree(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
