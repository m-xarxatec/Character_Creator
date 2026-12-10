extends SceneTree
# Paso 15.2a: la tabla de funciones por plataforma (godot/app/platform.gd). Sin ventana; los dos «WARNING» esperados son
# los de la función desconocida.
# Uso: prlimit --as=4096000000 timeout 120 godot --headless --path pruebas/godot -s probar_plataforma.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR'
# Que detecta el fallo: dar ANDROID a «exportar_glb» -> falla «android no exporta»; en current(), no mirar simulated ->
# falla «simulado: android».
# M50 (15.2b): la ventana según la plataforma; con «-- --guardar-referencia» guarda el árbol de PC
# (pruebas/capturas/15.2/arbol_pc.txt) y, sin él, exige que sea igual. Que detecta el fallo: crear el botón Exportar
# sin preguntar -> falla «android: no existe Exportar».

## función → [la tiene el PC, la tiene Android] (ARQUITECTURA.md §8)
const EXPECTED := {
	"editar_cuerpo": [true, true], "editar_cara": [true, true], "estudio": [true, true],
	"abrir_proyecto": [true, true], "guardar_proyecto": [true, true], "exportar_glb": [true, false],
	"exportar_vrm": [true, false], "banco_de_pruebas": [true, false], "importar_pieza": [true, false],
	"escultura": [true, false], "packs_usuario": [true, false], "desenfoque": [true, false]}  # M53

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var platform: GDScript = load(godot_dir.path_join("app/platform.gd"))
	check_table(platform)
	check_current(platform)
	var godot_app := godot_dir.path_join("app")
	await check_window(platform, godot_dir, "pc")
	await check_window(platform, godot_dir, "android")
	check_no_other_asks(godot_app, godot_dir.path_join("addons"))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures > 0 else 0)


func check_table(platform: GDScript) -> void:
	var names: Array = platform.FEATURES.keys()
	names.sort()
	var wanted: Array = EXPECTED.keys()
	wanted.sort()
	check("la tabla tiene las 12 funciones y ninguna más", names == wanted, str(names))
	for feature: String in EXPECTED:
		check("pc: «%s» %s" % [feature, EXPECTED[feature][0]], platform.can(feature, "pc") == EXPECTED[feature][0])
		check("android: «%s» %s" % [feature, EXPECTED[feature][1]],
			platform.can(feature, "android") == EXPECTED[feature][1])
	check("android no exporta", not platform.can("exportar_glb", "android"))
	check("función desconocida: no, en las dos", not platform.can("exportar_gbl", "pc")
		and not platform.can("exportar_gbl", "android"))
	check("plataforma desconocida: nada", EXPECTED.keys().all(
		func(feature: String) -> bool: return not platform.can(feature, "consola")))
	check("imagen: 8192 en pc y 4096 en android",
		platform.max_image_side("pc") == 8192 and platform.max_image_side("android") == 4096)
	check("imagen: plataforma desconocida, la de android", platform.max_image_side("consola") == 4096)


func check_current(platform: GDScript) -> void:
	check("de serie no se simula nada", platform.simulated == "")
	check("en el PC de pruebas: pc", platform.current() == "pc" and not platform.is_mobile(), platform.current())
	check("sin plataforma manda la actual (pc)", platform.can("exportar_glb") and platform.max_image_side() == 8192)
	platform.simulated = "android"
	check("simulado: android", platform.current() == "android" and platform.is_mobile(), platform.current())
	check("simulado: sin plataforma manda android", not platform.can("exportar_glb")
		and platform.can("guardar_proyecto") and platform.max_image_side() == 4096)
	check("simulado: la plataforma pedida manda sobre la simulada", platform.can("exportar_glb", "pc"))
	platform.simulated = ""
	check("al dejar de simular vuelve a pc", platform.current() == "pc")


func check(what: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
	print("  %s  %s%s" % ["bien" if ok else "FALLO", what, "" if detail.is_empty() else " (%s)" % detail])


## M50: los nodos que no existen en Android (find_child sin dueño: se crean por código).
const ANDROID_MISSING := ["Exportar", "ProbarHuesos", "Animacion", "Expresion", "MasClips", "ExportarLote",
	"InformeDeformacion", "ExportarPieza"]


func check_window(platform: GDScript, godot_dir: String, name: String) -> void:
	platform.simulated = name  # antes de crear la ventana: todo se decide en _ready
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var pc := name == "pc"
	for node_name: String in ANDROID_MISSING:
		check("%s: %s %s" % [name, "existe" if pc else "no existe", node_name],
			(main.find_child(node_name, true, false) != null) == pc)
	check("%s: Ctrl+E %s" % [name, "exporta" if pc else "no hace nada"], _ctrl_e_buttons(main) == (1 if pc else 0))
	var dialogs := _glb_dialogs(main.body_actions)
	check("%s: diálogo *.glb del personaje %s" % [name, "sí" if pc else "no"], dialogs == (1 if pc else 0), str(dialogs))
	dialogs = _glb_dialogs(main.workshop_page)
	check("%s: diálogo *.glb del Taller %s" % [name, "sí" if pc else "no"], dialogs == (1 if pc else 0), str(dialogs))
	main.workshop_page.request_export()  # sin diálogo no falla
	var labels: Array = main.commands.grid.get_children().map(func(label: Label) -> String: return label.text)
	check("%s: Comandos %s «Ctrl + E»" % [name, "con" if pc else "sin"], ("Ctrl + E" in labels) == pc)
	check("%s: botón del informe %s" % [name, "visible" if pc else "oculto"], main.status_bar.report_button.visible == pc)
	var actions: Array = main.top_bar.actions.get_children()
	check("%s: Abrir y Guardar arriba" % name, main.body_actions.open_button in actions
		and main.body_actions.save_button in actions)
	check("%s: hay Estudio" % name, main.studio_panel != null)
	_check_photo_side(main, name)
	main.body_actions.set_pose_t(false)  # sin su control no falla
	main.body_actions.set_animation(0)
	main.update_report()
	if pc:
		_compare_tree(main)
	main.free()
	platform.simulated = ""


## F90: la hoja de giro más ancha (5792 × 1448) sale de 4096 de lado en android, con su forma, y sin cambios en pc.
func _check_photo_side(main: Control, name: String) -> void:
	var studio = main.studio_panel.studio
	var error: Error = studio._save(Image.create(5792, 1448, false, Image.FORMAT_RGBA8), "user://f90_foto.png")
	var want := Vector2i(5792, 1448) if name == "pc" else Vector2i(4096, 1024)
	check("%s: la foto grande sale de %s" % [name, want], error == OK and studio.last_size == want, str(studio.last_size))
	var core: GDScript = load(ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador/studio_photo.gd"))
	check("%s: fit_side 5000×2500 → 4096×2048, 3000×2000 igual" % name, core.fit_side(
		Image.create(5000, 2500, false, Image.FORMAT_RGBA8), 4096).get_size() == Vector2i(4096, 2048)
		and core.fit_side(Image.create(3000, 2000, false, Image.FORMAT_RGBA8), 4096).get_size() == Vector2i(3000, 2000))


## Clase, texto y atajo de cada botón de la barra de arriba, la de abajo y la de estado, en orden.
func _compare_tree(main: Control) -> void:
	var lines: Array[String] = []
	for bar: Node in [main.top_bar, main.body_actions, main.status_bar]:
		_buttons(bar, lines)
	var text := "\n".join(lines) + "\n"
	var reference := ProjectSettings.globalize_path("res://").path_join("../capturas/15.2/arbol_pc.txt").simplify_path()
	if "--guardar-referencia" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(reference.get_base_dir())
		FileAccess.open(reference, FileAccess.WRITE).store_string(text)
		print("  referencia guardada: %d botones" % lines.size())
		return
	var saved := FileAccess.get_file_as_string(reference)
	check("pc: la barra es igual que antes de M50", saved != "" and saved == text,
		"sin referencia" if saved == "" else "%d botones" % lines.size())


func _buttons(node: Node, lines: Array[String]) -> void:
	if node is BaseButton:
		var keys: String = node.shortcut.get_as_text() if node.shortcut != null else ""
		lines.append("%s|%s|%s" % [node.get_class(), node.get("text"), keys])
	if node is TabBar:
		for i in node.tab_count:
			lines.append("TabBar|%s|" % node.get_tab_title(i))
	for child: Node in node.get_children():
		_buttons(child, lines)


func _ctrl_e_buttons(node: Node) -> int:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.ctrl_pressed = true
	var count := 1 if node is BaseButton and node.shortcut != null and node.shortcut.matches_event(event) else 0
	for child: Node in node.get_children():
		count += _ctrl_e_buttons(child)
	return count


func _glb_dialogs(node: Node) -> int:
	var count := 1 if node is FileDialog and ",".join(node.filters).contains("*.glb") else 0
	for child: Node in node.get_children():
		count += _glb_dialogs(child)
	return count


## Fuera de platform.gd nadie pregunta la plataforma.
func check_no_other_asks(app_dir: String, addons_dir: String) -> void:
	var found: Array[String] = []
	for folder: String in [app_dir, addons_dir]:
		_scan_asks(folder, found)
	check("solo platform.gd pregunta la plataforma", found.is_empty(), ", ".join(found))


func _scan_asks(folder: String, found: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(folder):
		var text := FileAccess.get_file_as_string(folder.path_join(file)) if file.ends_with(".gd") else ""
		if file != "platform.gd" and (text.contains("OS.get_name") or text.contains('has_feature("mobile"')
				or text.contains('has_feature("android"')):
			found.append(file)
	for sub: String in DirAccess.get_directories_at(folder):
		_scan_asks(folder.path_join(sub), found)
