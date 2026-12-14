extends SceneTree
# IB.5 (ruta/pasos/IB.5_inventario_y_cierre.md): inventario de la interfaz B. Recorre cada herramienta, parte y sección
# (abriéndolas) y los menús ☰, Azar, Simetría, Ver y «Medidas e informe», y apunta el texto de cada control que se ve
# (nombre de fila, botón, casilla). Compara con pruebas/godot/datos/inventario_b.json:
#   (1) cada sección tiene sus controles, cada uno las veces apuntadas (nada se pierde ni se repite dentro);
#   (2) lo que el inventario marca como único (p. ej. «Prenda base», «Tobillo») sale una sola vez en toda la interfaz.
# Las listas de piezas (datos que cambian con los packs) solo cuentan como sección. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_inventario_b.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
#      con «-- --guardar» vuelve a escribir el inventario (solo tras un cambio buscado de la interfaz).
# Que detecta el fallo: quitar la fila «Tobillo» (zona Pies) -> falla (1); poner otra casilla «Prenda base» en una
# sección -> falla (2).

const DATA := "datos/inventario_b.json"
const DATA_ONLY := ["pelo/Peinado/peinados", "ropa/Prendas/puestas", "extras/Piezas/puestas", "materiales/Biblioteca/lista",
	"pose/Poses/biblioteca", "taller/Biblioteca/guardadas"]
const MENUS := ["archivo", "azar", "sim", "ver", "info"]

var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	root.add_child(screen)
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	screen.add_child(main)
	await process_frame
	var found := {}  # clave → {texto: veces}
	for tool: Dictionary in main.Tools.for_platform(main.Platform.current()):
		if tool["tipo"] != "panel":
			continue
		main.select_tool(tool["id"])
		for part: String in main.Tools.parts(tool["id"]):
			main.capa.panel.show_part(part)
			for section: Node in main.capa.panel.sections:
				section.set_open(true)
				found[section.key] = {} if section.key in DATA_ONLY else _texts(section.content)
			main.capa.panel.show_part(part)  # todo cerrado: vuelve al almacén
	main.select_tool("cuerpo")
	for id: String in MENUS:
		if main.capa.menus.menus.has(id):
			found["menu/" + id] = _texts(main.capa.menus.menus[id])
	var path := ProjectSettings.globalize_path("res://").path_join(DATA)
	if "--guardar" in OS.get_cmdline_user_args():
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"secciones": found, "unicos": _unique(found)}, "\t", true) + "\n")
		file.close()
		print("Inventario guardado en ", path)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check("el inventario se lee", saved is Dictionary)
	if saved is Dictionary:
		_compare(found, saved)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Textos de los controles a la vista bajo node: etiquetas, botones y casillas (sin números ni vacíos).
func _texts(node: Node) -> Dictionary:
	var counts := {}
	for child: Node in node.find_children("*", "Control", true, false):
		var control: Control = child
		if not control.visible or not (control is Label or control is Button) or control is OptionButton:
			continue
		if not _shown(control, node):
			continue
		var text: String = control.text.strip_edges()
		if text == "" or text.is_valid_float() or text.trim_suffix("%").is_valid_float():
			continue
		counts[text] = counts.get(text, 0) + 1
	return counts


func _shown(control: Control, top: Node) -> bool:
	var at: Node = control
	while at != null and at != top:
		if at is CanvasItem and not at.visible:
			return false
		at = at.get_parent()
	return true


## Textos que salen una sola vez en toda la interfaz.
func _unique(found: Dictionary) -> Array:
	var total := {}
	for key: String in found:
		for text: String in found[key]:
			total[text] = total.get(text, 0) + found[key][text]
	var once := total.keys().filter(func(text: String) -> bool: return total[text] == 1)
	once.sort()
	return once


func _compare(found: Dictionary, saved: Dictionary) -> void:
	var sections: Dictionary = saved["secciones"]
	var missing: Array[String] = []
	var wrong: Array[String] = []
	for key: String in sections:
		if not found.has(key):
			missing.append(key)
			continue
		for text: String in sections[key]:
			var want := int(sections[key][text])
			var have: int = found[key].get(text, 0)
			if have != want:
				wrong.append("%s «%s»: %d de %d" % [key, text, have, want])
		for text: String in found[key]:
			if not sections[key].has(text):
				wrong.append("%s «%s»: nuevo" % [key, text])
	check("(1) están todas las secciones y menús (%d)" % sections.size(), missing.is_empty(), str(missing))
	check("(1) cada sección tiene sus controles, cada uno las veces apuntadas", wrong.is_empty(), str(wrong.slice(0, 12)))
	var total := {}
	for key: String in found:
		for text: String in found[key]:
			total[text] = total.get(text, 0) + found[key][text]
	var repeated: Array[String] = []
	for text: String in saved["unicos"]:
		if total.get(text, 0) != 1:
			repeated.append("«%s» × %d" % [text, total.get(text, 0)])
	check("(2) lo único sale una sola vez (%d controles)" % saved["unicos"].size(), repeated.is_empty(), str(repeated))
	for text: String in ["Prenda base", "Tobillo"]:
		check("«%s» está en el inventario de únicos" % text, text in saved["unicos"])
