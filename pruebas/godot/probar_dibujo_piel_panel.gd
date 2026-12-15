extends SceneTree
# Paso D19c (ruta/pasos/D19_manchas_rayas_escamas.md): la sección «Manchas y rayas» de Acabado
# (godot/app/pattern_panel.gd), a través del panel real de la ventana (main.gd). Sin ventana.
# - Está en Cuerpo › Piel, tras «Tatuajes», y empieza en «Ninguno» (sin dibujo).
# - Elegir un dibujo lo pinta (un paso de Deshacer); arrastrar una barra NO pinta hasta soltarla y es UN paso.
# - Color (al cerrar el selector), «Desde la piel», zonas, «Solo por encima», Semilla «Otro» y Relieve cambian el
#   dibujo; deshacer y rehacer lo devuelven (y los controles también). «Ninguno» lo quita.
# - Guardar y abrir (.json y .gmolde) devuelve el dibujo y el panel lo muestra.
# - MEDIDA: lo que tarda pintar al soltar.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_dibujo_piel_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en pattern_panel.gd sin el editor.watch de setup → «deshacer»; sin el
# «if not slider.has_meta("arrastrando")» de _add_slider → «el arrastre no pinta».

const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const Tools := preload("res://../../godot/app/herramientas.gd")
const DIR := "user://dibujo_piel_panel"

var failures := 0
var main: Control
var panel: VBoxContainer
var editor
var mesh: MeshInstance3D


func _initialize() -> void:
	main = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	panel = main.finish_panel.patterns
	editor = main.editor
	mesh = main.body_view.species.mesh
	var piel: Array = Tools.by_id("cuerpo")["partes"].filter(func(p: Array) -> bool: return p[0] == "Piel")[0][1]
	check("sección «Manchas y rayas» en Cuerpo › Piel, tras «Tatuajes»", piel.find("dibujo") == piel.find("tatuajes") + 1
		and Tools.title("dibujo") == "Manchas y rayas")
	check("hay panel y empieza en Ninguno", panel != null and _pattern().is_empty() and not panel.edit_box.visible
		and panel.type_button.selected == 0)
	if panel != null:
		_check_type_and_drag()
		_check_controls()
		_check_save()
		_check_none()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _pattern() -> Dictionary:
	return BodyMaterial.get_pattern(mesh)


func _choose(button: OptionButton, value: String) -> void:
	for i: int in button.item_count:
		if button.get_item_metadata(i) == value:
			button.select(i)
			button.item_selected.emit(i)


## Un arrastre de barra: empezar, varios valores, soltar. Devuelve las veces que pintó DURANTE el arrastre.
func _drag(slider: HSlider, values: Array) -> int:
	var before: int = panel.paints
	slider.drag_started.emit()
	for value: float in values:
		slider.value = value
	var during: int = panel.paints - before
	slider.drag_ended.emit(true)
	return during


func _check_type_and_drag() -> void:
	var steps: int = editor._undo.size()
	_choose(panel.type_button, "leopardo")
	check("elegir Leopardo lo pinta", _pattern().get("tipo") == "leopardo" and BodyMaterial.tattoo_image(mesh) != null
		and panel.edit_box.visible)
	print("MEDIDA pintar al elegir (leopardo): %.3f s" % panel.last_seconds)
	check("elegir es un paso de Deshacer", editor._undo.size() == steps + 1)
	_choose(panel.type_button, "tigre")
	check("cambiar a Tigre conserva lo demás", _pattern()["tipo"] == "tigre" and editor._undo.size() == steps + 2)
	var paints: int = panel.paints
	var during := _drag(panel.sliders["tamano"], [1.2, 1.5, 1.8, 2.0])
	check("el arrastre no pinta hasta soltar", during == 0, "pintó %d veces" % during)
	check("al soltar pinta una vez", panel.paints == paints + 1 and is_equal_approx(_pattern()["tamano"], 2.0))
	print("MEDIDA pintar al soltar (tamaño): %.3f s" % panel.last_seconds)
	check("un arrastre = un paso", editor._undo.size() == steps + 3)
	editor.undo()
	check("deshacer el arrastre: tamaño 1 (y la barra)", _pattern()["tamano"] == 1.0
		and panel.sliders["tamano"].value == 1.0)
	editor.redo()
	check("rehacer el arrastre", is_equal_approx(_pattern()["tamano"], 2.0))
	paints = panel.paints
	panel.sliders["irregular"].value = 0.2  # con teclado (sin arrastre): pinta al momento
	check("sin arrastre pinta al momento", panel.paints == paints + 1 and is_equal_approx(_pattern()["irregular"], 0.2))


func _check_controls() -> void:
	check("de serie, «Desde la piel»: se ve Tono y no Color", panel.tone_box.button_pressed
		and panel.sliders["tono"].get_parent().visible and not panel.color_button.get_parent().visible)
	panel.tone_box.button_pressed = false
	check("quitar «Desde la piel»: se ve Color", not _pattern()["usar_tono"] and panel.color_button.get_parent().visible
		and not panel.sliders["tono"].get_parent().visible)
	var steps: int = editor._undo.size()
	panel.color_button.color = Color(0.8, 0.1, 0.1)
	panel.color_button.popup_closed.emit()
	check("el color cambia al cerrar el selector (un paso)", _pattern()["color"] == [0.8, 0.1, 0.1]
		and editor._undo.size() == steps + 1)
	editor.undo()
	check("deshacer el color", _pattern()["color"] != [0.8, 0.1, 0.1])
	var seed: int = _pattern()["semilla"]
	panel.seed_button.pressed.emit()
	check("«Otro» cambia la semilla (y la muestra)", _pattern()["semilla"] != seed
		and panel.seed_label.text == str(_pattern()["semilla"]))
	panel.zone_boxes[5].button_pressed = false  # espalda
	check("quitar la zona Espalda", _pattern()["zonas"][5] == 0 and _pattern()["zonas"][4] == 1)
	editor.undo()
	check("deshacer la zona (la casilla también)", _pattern()["zonas"][5] == 1 and panel.zone_boxes[5].button_pressed)
	panel.top_box.button_pressed = false
	check("«Solo por encima»", not _pattern()["solo_encima"])
	panel.sliders["relieve"].value = 0.9
	check("Relieve, con su ayuda del semirrealista", is_equal_approx(_pattern()["relieve"], 0.9)
		and "semirrealista" in panel.sliders["relieve"].tooltip_text)


func _check_save() -> void:
	var pattern := _pattern()
	DirAccess.make_dir_recursive_absolute(DIR)
	for path: String in [DIR.path_join("con_dibujo.json"), DIR.path_join("con_dibujo.gmolde")]:
		check("guardar " + path.get_extension(), main.body_actions.save_preset(path) == OK)
		_choose(panel.type_button, "")
		check("quitado", _pattern().is_empty() and not panel.edit_box.visible)
		check("abrir " + path.get_extension(), main.body_actions.open_preset(path) == "")
		check("abrir: vuelve el dibujo y el panel lo muestra (" + path.get_extension() + ")", _pattern() == pattern
			and panel.type_button.get_item_metadata(panel.type_button.selected) == "tigre" and panel.edit_box.visible
			and not panel.top_box.button_pressed and is_equal_approx(panel.sliders["relieve"].value, 0.9), str(_pattern()))


func _check_none() -> void:
	_choose(panel.type_button, "")
	check("Ninguno quita el dibujo", _pattern().is_empty() and panel.type_button.selected == 0)
	editor.undo()
	check("deshacer Ninguno: vuelve el tigre", _pattern().get("tipo") == "tigre" and panel.edit_box.visible)
