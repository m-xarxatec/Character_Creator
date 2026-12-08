extends SceneTree
# M16 (ruta/pasos/M16_deshacer_piezas.md): Deshacer y Rehacer ponen y quitan piezas y cambian sus largos. Sin ventana.
# Desde los paneles de Ropa y Accesorios: poner, largo, quitar con color propio y quitar un accesorio movido; en cada
# paso, deshacer deja ProjectIO.undo_state exactamente como antes y rehacer como después; los deslizadores no cambian.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_deshacer_piezas.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en BodyEditor._snapshot, sin "vivo" (o sin leerlo) -> «deshacer poner» y siguientes.

const ProjectIO := preload("res://../../godot/app/project_io.gd")
const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const TIGHTS := "base/tights"
const HALO := "base/halo"

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var editor = main.editor
	var values: Dictionary = editor.values.duplicate()
	var clothes: Node = _panel(main, TIGHTS)
	var extras: Node = _panel(main, HALO)
	check("hay paneles de Ropa y Accesorios", clothes != null and extras != null)
	if clothes != null and extras != null:
		_check_put(view, editor, clothes)
		_check_length(view, editor, clothes)
		_check_remove(view, editor, clothes)
		_check_accessory(view, editor, extras)
	check("los deslizadores no cambian", editor.values == values)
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


## Deshacer deja el estado de antes y rehacer el de después (exactos).
func _check_round(view, editor, label: String, before: Array) -> void:
	var after: Array = ProjectIO.undo_state(view)
	check(label + ": hay cambio", after != before and editor.can_undo())
	editor.undo()
	check("deshacer " + label, ProjectIO.undo_state(view) == before)
	editor.redo()
	check("rehacer " + label, ProjectIO.undo_state(view) == after)


func _check_put(view, editor, panel: Node) -> void:
	var before: Array = ProjectIO.undo_state(view)
	panel.buttons[TIGHTS].button_pressed = true
	check("poner desde el panel", view.is_on(TIGHTS))
	_check_round(view, editor, "poner", before)
	check("el botón sigue a Deshacer", panel.buttons[TIGHTS].button_pressed == view.is_on(TIGHTS))


func _check_length(view, editor, panel: Node) -> void:
	var before: Array = ProjectIO.undo_state(view)
	var whole: Mesh = view.pieces[TIGHTS].mesh
	panel.show_lengths(TIGHTS, true)
	var sliders: Array = panel.length_boxes[TIGHTS].find_children("*", "HSlider", true, false)
	sliders[0].value = 0.4
	check("largo de manga a 0,4", is_equal_approx(view.lengths_of(TIGHTS)["manga"], 0.4))
	editor.undo()
	check("deshacer largo: manga entera, la misma malla", view.lengths_of(TIGHTS)["manga"] == 1.0
		and view.pieces[TIGHTS].mesh == whole and ProjectIO.undo_state(view) == before)
	sliders = panel.length_boxes[TIGHTS].find_children("*", "HSlider", true, false)
	check("el deslizador sigue a Deshacer", sliders[0].value == 1.0)
	editor.redo()
	check("rehacer largo", is_equal_approx(view.lengths_of(TIGHTS)["manga"], 0.4))


func _check_remove(view, editor, panel: Node) -> void:
	view.set_piece_color(TIGHTS, Color(0.8, 0.1, 0.2))
	var before: Array = ProjectIO.undo_state(view)
	panel.buttons[TIGHTS].button_pressed = false
	check("quitar desde el panel", not view.is_on(TIGHTS))
	_check_round(view, editor, "quitar (con color y largo)", before)


func _check_accessory(view, editor, panel: Node) -> void:
	panel.buttons[HALO].button_pressed = true
	var holder: BoneAttachment3D = view.accessories.get(HALO)
	check("poner el accesorio", holder != null)
	if holder == null:
		return
	RigidPiece.set_place(holder, String(holder.bone_name), RigidPiece.get_place(holder).translated(Vector3(0, 0.05, 0)))
	var before: Array = ProjectIO.undo_state(view)
	panel.buttons[HALO].button_pressed = false
	_check_round(view, editor, "quitar un accesorio movido", before)
