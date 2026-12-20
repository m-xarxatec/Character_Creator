extends SceneTree
# F75 (ruta/pasos/F75_deshacer_acabado.md): Ctrl+Z en el panel Acabado (estilo, colores, barras, piel, restablecer).
# Un arrastre de barra y un selector abierto son UN solo paso. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_deshacer_acabado.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en finish_panel.gd quitar la línea editor.watch("acabado", ...) -> fallan todas las de deshacer.

var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var panel = main.finish_panel
	var editor = main.editor
	var mesh = main.body_view.species.mesh
	check("la vista carga", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		var start: Dictionary = panel._finish_state()
		var key: String = panel.sliders.keys()[0]
		_round(editor, panel, "barra de acabado (suelta)", func() -> void:
			panel.sliders[key].value = panel.sliders[key].max_value)
		_round(editor, panel, "barra de piel (suelta)", func() -> void:
			panel.skin_sliders["blush_amount"].value = panel.skin_sliders["blush_amount"].max_value)
		_round(editor, panel, "color de piel", func() -> void:
			panel.skin_button.color_changed.emit(Color(0.2, 0.3, 0.4)))
		_round(editor, panel, "color de ceja", func() -> void:
			panel.brow_button.color_changed.emit(Color(0.9, 0.1, 0.1)))
		_round(editor, panel, "color elegido (rubor)", func() -> void:
			panel.pick_buttons.values()[0].color_changed.emit(Color(0.1, 0.9, 0.1)))
		_round(editor, panel, "estilo", func() -> void: panel.set_style("semirrealista"))
		_round(editor, panel, "restablecer acabado", func() -> void: panel.reset())
		_check_drag(editor, panel)
		_check_picker(editor, panel)
		while editor.can_undo():
			editor.undo()
		check("deshacer todo vuelve al inicio", panel._finish_state() == start)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Hace el cambio; deshacer deja el estado de antes y rehacer el de después.
func _round(editor, panel, label: String, change: Callable) -> void:
	var before: Dictionary = panel._finish_state()
	change.call()
	var after: Dictionary = panel._finish_state()
	check(label + ": cambia algo", after != before)
	editor.undo()
	check(label + ": deshacer", panel._finish_state() == before)
	editor.redo()
	check(label + ": rehacer", panel._finish_state() == after)


func _check_drag(editor, panel) -> void:
	panel.set_style("anime")  # la piel solo actúa en anime
	var slider: HSlider = panel.skin_sliders["edge_strength"]
	var before: Dictionary = panel._finish_state()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	slider.gui_input.emit(click)
	for step: int in 4:
		slider.value = slider.max_value - (slider.max_value - slider.min_value) * (step + 1) / 9.0
	slider.drag_ended.emit(true)
	check("arrastre: cambia algo", panel._finish_state() != before)
	editor.undo()
	check("arrastre: un solo paso", panel._finish_state() == before)
	editor.redo()


func _check_picker(editor, panel) -> void:
	var before: Dictionary = panel._finish_state()
	panel.skin_button.pressed.emit()
	panel.skin_button.color_changed.emit(Color(0.5, 0.1, 0.1))
	panel.skin_button.color_changed.emit(Color(0.6, 0.2, 0.2))
	panel.skin_button.popup_closed.emit()
	editor.undo()
	check("selector abierto: un solo paso", panel._finish_state() == before)
	editor.redo()
