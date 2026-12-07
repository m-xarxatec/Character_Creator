extends SceneTree
# Paso F39: personajes de ejemplo (godot/app/example_list.gd, menú «Ejemplos» de main.gd, open_example de body_actions.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_ejemplos.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Guarda un proyecto actual en user://ejemplos_f39/ (no toca godot/datos/ejemplos/; proyecto_v1.gmolde ya no abre en el editor).
# Que detecta el fallo: en example_list.gd, quitar el filtro de extensión -> falla «solo los .gmolde»; en open_example,
# quitar `current_path = ""` -> falla «el ejemplo queda sin ruta».

const OUT := "user://ejemplos_f39"

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var ExampleList: GDScript = load(godot_dir.path_join("app/example_list.gd"))
	var full := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(full.path_join("llena"))
	DirAccess.make_dir_recursive_absolute(full.path_join("vacia"))
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga sin error", main.body_view.error == "", main.body_view.error)
	if main.body_view.error != "":
		main.free()
		print("RESULTADO: 1 FALLOS")
		quit(1)
		return
	# proyecto_v1.gmolde es un archivo fijo del formato y ya no lo abre el editor (acabado antiguo): se guarda uno actual.
	var ProjectIO: GDScript = load(godot_dir.path_join("app/project_io.gd"))
	var copy := full.path_join("llena/beta.gmolde")
	var built: Dictionary = ProjectIO.build(copy, main.body_view, main.editor.values, {})
	check("se guarda el proyecto de prueba", ProjectIO.write(copy, built) == OK)
	ProjectIO.write(full.path_join("llena/alfa.gmolde"), built)
	_write(full.path_join("llena/notas.txt"), "no es un proyecto")
	var paths: Array[String] = ExampleList.list(full.path_join("llena"))
	check("la lista sale ordenada", paths.size() == 2 and paths[0].get_file() == "alfa.gmolde"
			and paths[1].get_file() == "beta.gmolde", str(paths))
	check("solo los .gmolde", not paths.any(func(p: String) -> bool: return p.ends_with(".txt")))
	check("el título es el nombre sin extensión", ExampleList.title(paths[1]) == "beta")
	check("carpeta vacía: lista vacía", ExampleList.list(full.path_join("vacia")).is_empty())
	check("carpeta que no existe: lista vacía, sin fallo", ExampleList.list(full.path_join("nada")).is_empty())
	_check_menu(main)
	_check_open(main, copy)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_menu(main: Control) -> void:
	var menu: MenuButton = null
	for button: Node in main.top_bar.actions.get_children():
		if button is MenuButton and button.text == "Ejemplos":
			menu = button
	check("hay menú «Ejemplos» en la barra de arriba", menu != null)
	if menu == null:
		return
	menu.about_to_popup.emit()  # res://datos/ejemplos no existe en este proyecto de pruebas: vacío
	var popup := menu.get_popup()
	check("sin ejemplos: una entrada desactivada «No hay ejemplos»", popup.item_count == 1
			and popup.get_item_text(0) == "No hay ejemplos" and popup.is_item_disabled(0))


func _check_open(main: Control, path: String) -> void:
	var bar = main.body_actions
	bar.current_path = "/otro/sitio/mio.gmolde"
	var error: String = bar.open_example(path)
	check("abrir el ejemplo no da error", error == "", error)
	check("el ejemplo queda sin ruta", bar.current_path == "", bar.current_path)
	check("el nombre sale «Personaje nuevo»", bar.file_name() == "Personaje nuevo")
	check("queda con cambios (Guardar pide dónde)", bar.has_changes())
	check("un ejemplo roto avisa y no cambia la ruta", bar.open_example(path + ".no_existe") != "" and bar.current_path == "")


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
