extends SceneTree
# Paso D20c2 (ruta/pasos/D20c_runas_venas.md): la sección «Runas y venas» (godot/app/glow_panel.gd), a través del
# panel real de la ventana (main.gd). Sin ventana.
# - Está en Cuerpo › Piel, tras «Manchas y rayas», y empieza en «Ninguno».
# - Elegir un tipo lo pinta (un paso de Deshacer); arrastrar una barra NO pinta hasta soltarla y es UN paso.
# - Color (al cerrar el selector), zonas, «Solo por encima» y Semilla «Otro» cambian el brillo; deshacer lo devuelve
#   (y los controles también). «Ninguno» lo quita.
# - Junto a un dibujo de «Manchas y rayas»: los dos a la vez.
# - Guardar y abrir (.json y .gmolde) devuelve el brillo y el panel lo muestra.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_brillo_piel_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en glow_panel.gd sin el editor.watch de setup → «deshacer»; sin el
# «if not slider.has_meta("arrastrando")» de _add_slider → «el arrastre no pinta».

const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const Tools := preload("res://../../godot/app/herramientas.gd")
const DIR := "user://brillo_piel_panel"

var failures := 0
var main: Control
var panel: VBoxContainer
var editor
var mesh: MeshInstance3D


func _initialize() -> void:
	main = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	panel = main.finish_panel.glows
	editor = main.editor
	mesh = main.body_view.species.mesh
	var piel: Array = Tools.by_id("cuerpo")["partes"].filter(func(p: Array) -> bool: return p[0] == "Piel")[0][1]
	check("sección «Runas y venas» en Cuerpo › Piel, tras «Manchas y rayas»", piel.find("runas") == piel.find("dibujo") + 1
		and Tools.title("runas") == "Runas y venas")
	check("hay panel y empieza en Ninguno", panel != null and _glow().is_empty() and not panel.edit_box.visible
		and panel.type_button.selected == 0)
	if panel != null:
		_check_type_and_drag()
		_check_controls()
		_check_with_pattern()
		_check_save()
		_check_none()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _glow() -> Dictionary:
	return BodyMaterial.get_glow(mesh)


func _lit() -> bool:
	return (mesh.material_override as ShaderMaterial).get_shader_parameter("skin_glow_layer") != null


func _choose(button: OptionButton, value: String) -> void:
	for i: int in button.item_count:
		if button.get_item_metadata(i) == value:
			button.select(i)
			button.item_selected.emit(i)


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
	_choose(panel.type_button, "venas")
	check("elegir Venas lo pinta", _glow().get("tipo") == "venas" and _lit() and panel.edit_box.visible)
	print("MEDIDA pintar al elegir (venas): %.3f s" % panel.last_seconds)
	check("elegir es un paso de Deshacer", editor._undo.size() == steps + 1)
	_choose(panel.type_button, "runas")
	check("cambiar a Runas conserva lo demás", _glow()["tipo"] == "runas" and editor._undo.size() == steps + 2)
	var paints: int = panel.paints
	var during := _drag(panel.sliders["tamano"], [1.2, 1.5, 1.8, 2.0])
	check("el arrastre no pinta hasta soltar", during == 0, "pintó %d veces" % during)
	check("al soltar pinta una vez", panel.paints == paints + 1 and is_equal_approx(_glow()["tamano"], 2.0))
	print("MEDIDA pintar al soltar (tamaño): %.3f s" % panel.last_seconds)
	check("un arrastre = un paso", editor._undo.size() == steps + 3)
	editor.undo()
	check("deshacer el arrastre: tamaño 1 (y la barra)", _glow()["tamano"] == 1.0 and panel.sliders["tamano"].value == 1.0)
	editor.redo()
	check("rehacer el arrastre", is_equal_approx(_glow()["tamano"], 2.0))
	panel.sliders["brillo"].value = 2.5
	check("Brillo sin arrastre: al momento, en el shader", is_equal_approx(_glow()["brillo"], 2.5) and is_equal_approx(
		(mesh.material_override as ShaderMaterial).get_shader_parameter("skin_glow_strength"), 2.5))


func _check_controls() -> void:
	var steps: int = editor._undo.size()
	panel.color_button.color = Color(0.1, 0.6, 1.0)
	panel.color_button.popup_closed.emit()
	check("el color cambia al cerrar el selector (un paso)", _glow()["color"] == [0.1, 0.6, 1.0]
		and editor._undo.size() == steps + 1)
	editor.undo()
	check("deshacer el color", _glow()["color"] != [0.1, 0.6, 1.0])
	var seed: int = _glow()["semilla"]
	panel.seed_label.get_parent().get_child(1).pressed.emit()
	check("«Otro» cambia la semilla (y la muestra)", _glow()["semilla"] != seed and panel.seed_label.text == str(_glow()["semilla"]))
	panel.zone_boxes[5].button_pressed = false  # espalda
	check("quitar la zona Espalda", _glow()["zonas"][5] == 0 and _glow()["zonas"][4] == 1)
	editor.undo()
	check("deshacer la zona (la casilla también)", _glow()["zonas"][5] == 1 and panel.zone_boxes[5].button_pressed)
	panel.top_box.button_pressed = true
	check("«Solo por encima»", _glow()["solo_encima"])


func _check_with_pattern() -> void:
	var patterns: VBoxContainer = main.finish_panel.patterns
	_choose(patterns.type_button, "tigre")
	check("con rayas de tigre a la vez: los dos", BodyMaterial.get_pattern(mesh).get("tipo") == "tigre"
		and _glow().get("tipo") == "runas" and _lit())
	_choose(patterns.type_button, "")


func _check_save() -> void:
	var glow := _glow()
	DirAccess.make_dir_recursive_absolute(DIR)
	for path: String in [DIR.path_join("con_brillo.json"), DIR.path_join("con_brillo.gmolde")]:
		check("guardar " + path.get_extension(), main.body_actions.save_preset(path) == OK)
		_choose(panel.type_button, "")
		check("quitado", _glow().is_empty() and not panel.edit_box.visible and not _lit())
		check("abrir " + path.get_extension(), main.body_actions.open_preset(path) == "")
		check("abrir: vuelve el brillo y el panel lo muestra (" + path.get_extension() + ")", _glow() == glow and _lit()
			and panel.type_button.get_item_metadata(panel.type_button.selected) == "runas" and panel.edit_box.visible
			and is_equal_approx(panel.sliders["brillo"].value, 2.5), str(_glow()))


func _check_none() -> void:
	_choose(panel.type_button, "")
	check("Ninguno quita el brillo", _glow().is_empty() and panel.type_button.selected == 0 and not _lit())
	editor.undo()
	check("deshacer Ninguno: vuelven las runas", _glow().get("tipo") == "runas" and panel.edit_box.visible)
