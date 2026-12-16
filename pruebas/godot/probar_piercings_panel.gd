extends SceneTree
# Paso PO.4b (ruta/pasos/PO4_piercings.md §5.10): la sección «Piercings» de Acabado (godot/app/piercing_panel.gd), a
# través del panel real de la ventana (main.gd). Sin ventana.
# - Va tras «Tatuajes» y «Dibujo» (D19; F124), empieza vacía y cada control tiene su ayuda.
# - Añadir pone un piercing (su malla); arrastrar una barra NO lo rehace hasta soltarla y es UN paso de Deshacer.
# - Tipo, Punto (nombres en español), color (al cerrar el selector), «Espejo» y Quitar cambian la lista; deshacer y
#   rehacer la devuelven. Hasta 12. Guardar y abrir (.json y .gmolde) devuelve la lista y el panel la muestra.
# - Especie sin puntos: lo dice y no deja añadir.
# - MEDIDA: lo que tarda rehacer los piercings al soltar.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_piercings_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en piercing_panel.gd _add_slider, sin el «if not slider.has_meta("arrastrando")» → «el arrastre
# no rehace»; sin el editor.watch de setup → «deshacer».

const PiercingPiece := preload("res://../../godot/addons/creador/piercing_piece.gd")
const DIR := "user://piercings_panel"

var failures := 0
var main: Control
var panel: VBoxContainer
var editor
var view


func _initialize() -> void:
	main = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	panel = main.finish_panel.piercings
	editor = main.editor
	view = main.body_view
	check("hay sección Piercings y empieza vacía", panel != null and _list().is_empty() and not panel.edit_box.visible
		and not panel.none_label.visible)
	if panel != null:
		var tattoos: Control = main.finish_panel.tattoos
		var parts: Array = main.Tools.sections("cuerpo", "Piel")  # IB.4: cada uno en su sección de Cuerpo › Piel
		check("va tras «Tatuajes» y «Dibujo» (D19)", main.contents["cuerpo/Piel/piercings"].is_ancestor_of(panel)
			and main.contents["cuerpo/Piel/tatuajes"].is_ancestor_of(tattoos)
			and parts.find("dibujo") == parts.find("tatuajes") + 1 and parts.find("piercings") == parts.find("dibujo") + 1,
			str(parts))
		_check_help()
		_check_add_and_drag()
		_check_controls()
		_check_remove_and_max()
		_check_save()
		_check_no_points()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _list() -> Array:
	return view.piercings


## Un arrastre de barra: empezar, varios valores, soltar. Devuelve las veces que rehízo DURANTE el arrastre.
func _drag(slider: HSlider, values: Array) -> int:
	var before: int = panel.applies
	slider.drag_started.emit()
	for value: float in values:
		slider.value = value
	var during: int = panel.applies - before
	slider.drag_ended.emit(true)
	return during


func _check_help() -> void:
	var controls: Array = [panel.list_button, panel.add_button, panel.remove_button, panel.type_button,
		panel.point_button, panel.color_button, panel.mirror_box] + panel.sliders.values()
	var missing := controls.filter(func(control: Control) -> bool: return control.tooltip_text == "")
	check("cada control tiene su ayuda", missing.is_empty(), str(missing.size()))


func _check_add_and_drag() -> void:
	var steps: int = editor._undo.size()
	panel.add_button.pressed.emit()
	check("Añadir pone un piercing y su malla", _list().size() == 1 and view.piercing_meshes.size() == 1
		and panel.edit_box.visible and panel.list_button.get_item_text(0) == "Piercing 1")
	check("Añadir es un paso de Deshacer", editor._undo.size() == steps + 1)
	check("el punto sale con su nombre en español", panel.point_button.get_item_text(panel.point_button.selected)
		== "Lóbulo izquierdo", panel.point_button.get_item_text(panel.point_button.selected))
	var applies: int = panel.applies
	var during := _drag(panel.sliders["tamano"], [0.014, 0.018, 0.02])
	check("el arrastre no rehace hasta soltar", during == 0, "rehízo %d veces" % during)
	check("al soltar rehace una vez", panel.applies == applies + 1 and is_equal_approx(_list()[0]["tamano"], 0.02))
	var start := Time.get_ticks_usec()
	_drag(panel.sliders["grosor"], [0.002])
	print("MEDIDA rehacer al soltar (1 piercing): %.3f s" % ((Time.get_ticks_usec() - start) / 1e6))
	check("un arrastre = un paso", editor._undo.size() == steps + 3)
	editor.undo()
	editor.undo()
	check("deshacer el arrastre: vuelve el tamaño de serie (y la barra)", _list().size() == 1
		and is_equal_approx(_list()[0]["tamano"], PiercingPiece.DEFAULT["tamano"])
		and is_equal_approx(panel.sliders["tamano"].value, PiercingPiece.DEFAULT["tamano"]))
	editor.redo()
	check("rehacer el arrastre", is_equal_approx(_list()[0]["tamano"], 0.02))
	applies = panel.applies
	panel.sliders["giro"].value = 30.0  # con teclado (sin arrastre): al momento
	check("sin arrastre rehace al momento", panel.applies == applies + 1 and _list()[0]["giro"] == 30.0)


func _check_controls() -> void:
	panel.type_button.select(2)
	panel.type_button.item_selected.emit(2)
	check("Tipo cambia el tipo", _list()[0]["tipo"] == "barra" and panel.type_button.get_item_text(2) == "Barra")
	var index := -1
	for i: int in panel.point_button.item_count:
		if panel.point_button.get_item_metadata(i) == "ceja_r":
			index = i
	panel.point_button.select(index)
	panel.point_button.item_selected.emit(index)
	check("Punto cambia el punto", _list()[0]["punto"] == "ceja_r")
	var steps: int = editor._undo.size()
	panel.color_button.color = Color(0.8, 0.6, 0.2)
	panel.color_button.popup_closed.emit()
	check("el color cambia al cerrar el selector (un paso)", _list()[0]["color"] == PiercingPiece.clean([{"color":
		[0.8, 0.6, 0.2]}])[0]["color"] and editor._undo.size() == steps + 1, str(_list()[0]["color"]))
	panel.mirror_box.button_pressed = true
	check("Espejo: dos mallas", _list()[0]["espejo"] and view.piercing_meshes.size() == 2)
	editor.undo()
	check("deshacer Espejo (la casilla también)", not _list()[0]["espejo"] and not panel.mirror_box.button_pressed
		and view.piercing_meshes.size() == 1)


func _check_remove_and_max() -> void:
	panel.add_button.pressed.emit()
	check("segundo piercing, elegido", _list().size() == 2 and panel.chosen == 1)
	panel.list_button.item_selected.emit(0)
	panel.remove_button.pressed.emit()
	check("Quitar quita el elegido", _list().size() == 1 and _list()[0]["punto"] == PiercingPiece.DEFAULT["punto"])
	editor.undo()
	check("deshacer Quitar", _list().size() == 2 and _list()[0]["punto"] == "ceja_r")
	while not panel.add_button.disabled and _list().size() < 20:
		panel.add_button.pressed.emit()
	check("hasta %d" % PiercingPiece.MAX_PIERCINGS, _list().size() == PiercingPiece.MAX_PIERCINGS, str(_list().size()))
	for i: int in PiercingPiece.MAX_PIERCINGS - 2:
		editor.undo()
	check("deshacer vuelve a dos", _list().size() == 2, str(_list().size()))


func _check_save() -> void:
	var list: Array = _list().duplicate(true)
	DirAccess.make_dir_recursive_absolute(DIR)
	for path: String in [DIR.path_join("con_piercings.json"), DIR.path_join("con_piercings.gmolde")]:
		check("guardar " + path.get_extension(), main.body_actions.save_preset(path) == OK)
		panel.remove_button.pressed.emit()
		panel.remove_button.pressed.emit()
		check("quitados", _list().is_empty() and not panel.edit_box.visible and view.piercing_meshes.is_empty())
		check("abrir " + path.get_extension(), main.body_actions.open_preset(path) == "")
		check("abrir: vuelve la lista y el panel la muestra (" + path.get_extension() + ")", _list() == list
			and panel.list_button.item_count == list.size(), str(_list()))


func _check_no_points() -> void:
	var points: Array = view.piercing_points
	view.piercing_points = []
	panel.remove_button.pressed.emit()
	panel.remove_button.pressed.emit()
	var size: int = _list().size()
	panel.add_button.pressed.emit()
	check("especie sin puntos: lo dice y no deja añadir", panel.none_label.visible and panel.add_button.disabled
		and _list().size() == size)
	view.piercing_points = points
	panel.refresh()
	check("con puntos otra vez: deja añadir", not panel.none_label.visible and not panel.add_button.disabled)
