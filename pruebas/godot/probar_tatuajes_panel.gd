extends SceneTree
# Paso PO.3b (ruta/pasos/PO3_tatuajes.md): la sección «Tatuajes» de Acabado (godot/app/tattoo_panel.gd), a través del
# panel real de la ventana (main.gd). Sin ventana.
# - Añadir pone un tatuaje y lo pinta; arrastrar una barra NO pinta hasta soltarla y es UN paso de Deshacer.
# - Zona, color (al cerrar el selector), «Espejo» y Quitar cambian la lista; deshacer y rehacer la devuelven.
# - Guardar y abrir (.json y .gmolde) devuelve la lista y el panel la muestra.
# - Bibliotecas del usuario (TattooLibrary.add_folders): una carpeta con PNG es una biblioteca; un PNG grande se salta.
# - MEDIDA: lo que tarda pintar al soltar (10 cm y 40 cm).
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_tatuajes_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en tattoo_panel.gd _add_slider, sin el «if not slider.has_meta("arrastrando")» → «el arrastre
# no pinta»; sin el editor.watch de setup → «deshacer».

const TattooLibrary := preload("res://../../godot/addons/creador/tattoo_library.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const DIR := "user://tatuajes_panel"

var failures := 0
var main: Control
var panel: VBoxContainer
var editor
var mesh: MeshInstance3D


func _initialize() -> void:
	main = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	panel = main.finish_panel.tattoos
	editor = main.editor
	mesh = main.body_view.species.mesh
	check("hay sección Tatuajes y empieza vacía", panel != null and _list().is_empty() and not panel.edit_box.visible)
	if panel != null:
		_check_add_and_drag()
		_check_controls()
		_check_remove()
		_check_save()
	_check_user_library()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _list() -> Array:
	return BodyMaterial.get_tattoos(mesh)


## Un arrastre de barra: empezar, varios valores, soltar. Devuelve las veces que pintó DURANTE el arrastre.
func _drag(slider: HSlider, values: Array) -> int:
	var before: int = panel.paints
	slider.drag_started.emit()
	for value: float in values:
		slider.value = value
	var during: int = panel.paints - before
	slider.drag_ended.emit(true)
	return during


func _check_add_and_drag() -> void:
	var steps: int = editor._undo.size()
	panel.add_button.pressed.emit()
	check("Añadir pone un tatuaje y lo pinta", _list().size() == 1 and BodyMaterial.tattoo_image(mesh) != null
		and panel.edit_box.visible and panel.list_button.item_count == 1)
	check("Añadir es un paso de Deshacer", editor._undo.size() == steps + 1)
	var paints: int = panel.paints
	var during := _drag(panel.sliders["x"], [0.01, 0.03, 0.05, 0.06])
	check("el arrastre no pinta hasta soltar", during == 0, "pintó %d veces" % during)
	check("al soltar pinta una vez y mueve el tatuaje", panel.paints == paints + 1 and is_equal_approx(_list()[0]["x"], 0.06))
	print("MEDIDA pintar al soltar (10 cm): %.3f s" % panel.last_seconds)
	check("un arrastre = un paso", editor._undo.size() == steps + 2)
	editor.undo()
	check("deshacer el arrastre: vuelve a x = 0 y el tatuaje sigue", _list().size() == 1 and _list()[0]["x"] == 0.0
		and panel.sliders["x"].value == 0.0)
	editor.redo()
	check("rehacer el arrastre", _list().size() == 1 and is_equal_approx(_list()[0]["x"], 0.06))
	_drag(panel.sliders["tamano"], [0.2, 0.3, 0.4])
	print("MEDIDA pintar al soltar (40 cm): %.3f s" % panel.last_seconds)
	editor.undo()
	check("deshacer el tamaño", _list()[0]["tamano"] == 0.1)
	paints = panel.paints
	panel.sliders["giro"].value = 30.0  # con teclado (sin arrastre): pinta al momento
	check("sin arrastre pinta al momento", panel.paints == paints + 1 and _list()[0]["giro"] == 30.0)


func _check_controls() -> void:
	var index: int = -1
	for i: int in panel.zone_button.item_count:
		if panel.zone_button.get_item_metadata(i) == "espalda_alta":
			index = i
	panel.zone_button.select(index)
	panel.zone_button.item_selected.emit(index)
	check("Zona cambia la zona", _list()[0]["zona"] == "espalda_alta")
	panel.design_button.select(3)
	panel.design_button.item_selected.emit(3)
	check("Diseño cambia el diseño", _list()[0]["diseno"] == panel.design_button.get_item_metadata(3))
	var steps: int = editor._undo.size()
	panel.color_button.color = Color(0.8, 0.1, 0.1)
	panel.color_button.popup_closed.emit()
	check("el color cambia al cerrar el selector (un paso)", _list()[0]["color"] == [0.8, 0.1, 0.1]
		and editor._undo.size() == steps + 1)
	panel.mirror_box.button_pressed = true
	check("Espejo", _list()[0]["espejo"])
	editor.undo()
	check("deshacer Espejo (la casilla también)", not _list()[0]["espejo"] and not panel.mirror_box.button_pressed)
	var marks := -1  # M23: al elegir un diseño de «marcas», sale con su zona y sitio de serie
	for i: int in panel.library_button.item_count:
		if panel.library_button.get_item_metadata(i) == "marcas":
			marks = i
	if marks >= 0:
		panel.library_button.select(marks)
		panel.library_button.item_selected.emit(marks)
		var tattoo: Dictionary = _list()[0]
		var first: Dictionary = panel.library["bibliotecas"][marks]["disenos"][0]["inicial"]
		check("biblioteca «marcas»: el primer diseño sale con su zona y tamaño de serie", tattoo["biblioteca"] == "marcas"
			and tattoo["zona"] == first["zona"] and is_equal_approx(tattoo["tamano"], first["tamano"]), str(tattoo["zona"]))
		panel.library_button.select(0)
		panel.library_button.item_selected.emit(0)
		for i: int in panel.zone_button.item_count:  # la zona de antes, para lo que sigue
			if panel.zone_button.get_item_metadata(i) == "espalda_alta":
				panel.zone_button.select(i)
				panel.zone_button.item_selected.emit(i)
	else:
		check("biblioteca «marcas» en la lista", false)


func _check_remove() -> void:
	panel.add_button.pressed.emit()
	check("segundo tatuaje, elegido", _list().size() == 2 and panel.chosen == 1)
	panel.list_button.item_selected.emit(0)
	panel.remove_button.pressed.emit()
	check("Quitar quita el elegido", _list().size() == 1 and _list()[0]["diseno"] == TattooLibrary.DEFAULT["diseno"])
	editor.undo()
	check("deshacer Quitar", _list().size() == 2 and _list()[0]["zona"] == "espalda_alta")
	editor.redo()
	check("rehacer Quitar", _list().size() == 1)
	editor.undo()


func _check_save() -> void:
	var list := _list()
	DirAccess.make_dir_recursive_absolute(DIR)
	for path: String in [DIR.path_join("con_tatuajes.json"), DIR.path_join("con_tatuajes.gmolde")]:
		check("guardar " + path.get_extension(), main.body_actions.save_preset(path) == OK)
		panel.remove_button.pressed.emit()
		panel.remove_button.pressed.emit()
		check("quitados", _list().is_empty() and not panel.edit_box.visible)
		check("abrir " + path.get_extension(), main.body_actions.open_preset(path) == "")
		check("abrir: vuelve la lista y el panel la muestra (" + path.get_extension() + ")", _list() == list
			and panel.list_button.item_count == list.size(), str(_list()))


func _check_user_library() -> void:
	var folder := DIR.path_join("usuario")
	DirAccess.make_dir_recursive_absolute(folder.path_join("Mios"))
	var small := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	small.fill(Color(1, 0, 0, 1))
	small.save_png(folder.path_join("Mios/Gato.png"))
	Image.create(1100, 8, false, Image.FORMAT_RGBA8).save_png(folder.path_join("Mios/grande.png"))
	var file := FileAccess.open(folder.path_join("Mios/nota.txt"), FileAccess.WRITE)
	file.store_string("no es un diseño")
	file.close()
	var library := {"bibliotecas": [], "zonas": {}}
	var warnings := TattooLibrary.add_folders(library, folder)
	var mine: Dictionary = library["bibliotecas"][0] if library["bibliotecas"].size() == 1 else {}
	check("biblioteca del usuario: id en minúsculas, un diseño", mine.get("id") == "mios" and mine.get("nombre") == "Mios"
		and mine["disenos"].size() == 1 and mine["disenos"][0]["id"] == "gato", str(mine.get("disenos", []).size()))
	check("el PNG demasiado grande se salta con aviso", warnings.size() == 1, str(warnings))
	check("TattooLibrary.design la encuentra", TattooLibrary.design(library, "mios", "gato") != null)
	check("añadirla otra vez no la repite", TattooLibrary.add_folders(library, folder).is_empty()
		and library["bibliotecas"].size() == 1)
	check("sin carpeta: nada", TattooLibrary.add_folders(library, DIR.path_join("no_existe")).is_empty())
