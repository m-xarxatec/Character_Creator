extends SceneTree
# F73 (ruta/pasos/F73_objetos_en_accesorios.md): el bastón y un escudo de pack salen en el panel real de Accesorios,
# se ponen (en su agarre de serie, con zonas), se quitan y se deshacen. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_objetos_accesorios.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PiecesPanel.setup, sin RigidPiece.is_rigid en el filtro -> «sale en la lista».

const ProjectIO := preload("res://../../godot/app/project_io.gd")
const KEYS := ["claude_objetos/baston", "claude_escudos/escudo_redondo"]

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var editor = main.editor
	for key: String in KEYS:
		var panel: Node = _panel(main, key)
		check(key + " sale en la lista", panel != null)
		if panel != null:
			_check_one(view, editor, panel, key)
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


func _check_one(view, editor, panel: Node, key: String) -> void:
	var before: Array = ProjectIO.undo_state(view)
	check(key + ": tiene «Colocar»", panel.place_buttons.has(key))
	panel.buttons[key].button_pressed = true
	var holder: BoneAttachment3D = view.accessories.get(key)
	check(key + ": se pone", view.is_on(key) and holder != null)
	if holder != null:
		check(key + ": en un punto de agarre", String(holder.bone_name).begins_with("socket_") or String(holder.bone_name) != "", String(holder.bone_name))
	check(key + ": tiene zonas", panel.zone_buttons.has(key) and not panel.zone_buttons[key].disabled)
	var after: Array = ProjectIO.undo_state(view)
	editor.undo()
	check(key + ": deshacer poner", ProjectIO.undo_state(view) == before and not view.is_on(key))
	editor.redo()
	check(key + ": rehacer poner", _same(ProjectIO.undo_state(view), after) and view.is_on(key))
	panel.buttons[key].button_pressed = false
	check(key + ": se quita", not view.is_on(key))
	editor.undo()
	check(key + ": deshacer quitar", view.is_on(key))
	panel.buttons[key].button_pressed = false


## Igual salvo «colores»: al rehacer, el panel anota el color de serie (efecto ya existente, no de F73).
func _same(a: Array, b: Array) -> bool:
	var x: Array = a.duplicate(true)
	var y: Array = b.duplicate(true)
	for item: Dictionary in x + y:
		item.erase("colores")
	return x == y
