extends SceneTree
# Paso M59 (ruta/pasos/M59_proyecto_con_piezas.md): un .gmolde con una pieza importada es un ZIP con el texto y su pack;
# al abrirlo en un equipo sin ese pack, el pack vuelve a user://packs y la pieza se pone. Sin piezas importadas, el
# .gmolde sigue siendo texto. Los ZIP con rutas no permitidas, cortados o sin proyecto se rechazan sin escribir nada.
# Escribe en user://prueba_m59/ y un propia_* en user://packs; lo borra todo al acabar. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 200 godot --headless --path pruebas/godot -s probar_proyecto_con_piezas.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en project_bundle.gd, _read_entries, aceptar cualquier ruta (quitar el «return _failed» de
# «ruta no permitida») -> falla «rechaza: ruta ../».

const DIR := "user://prueba_m59"
const USER_PACKS := "user://packs"
const META := {"nombre": "Caja M59", "autor": "", "origen": "", "especie": "humana", "hueso": "socket_hand_r"}

var failures := 0
var checks := 0


func _initialize() -> void:
	var app := ProjectSettings.globalize_path("res://").path_join("../../godot/app").simplify_path()
	var ProjectIO = load(app.path_join("project_io.gd"))
	var Bundle = load(app.path_join("../addons/creador/project_bundle.gd"))
	var PieceImport = load(app.path_join("../addons/creador/piece_import.gd"))
	var main: Control = load(app.path_join("main.gd")).new()
	root.add_child(main)
	await process_frame
	var view: SubViewportContainer = main.body_view
	DirAccess.make_dir_recursive_absolute(DIR)
	var had_packs := DirAccess.dir_exists_absolute(USER_PACKS)

	# Sin piezas importadas: texto.
	var plain := DIR.path_join("sin_piezas.gmolde")
	check("sin piezas importadas se guarda", ProjectIO.write(plain, ProjectIO.build(plain, view, view.values, {})) == OK)
	check("y es el texto de siempre (empieza por {)", not Bundle.is_bundle(plain)
		and FileAccess.get_file_as_string(plain).begins_with("{"))

	# Con una pieza importada: ZIP.
	var saved: Dictionary = PieceImport.save([_part()], META, USER_PACKS)
	var id: String = saved["pack"] if saved["error"] == "" else ""
	var key := id.path_join(id)
	view.rescan_packs()
	check("pieza importada puesta", id != "" and view.set_piece(id, id, true) and view.is_on(key), saved["error"])
	var path := DIR.path_join("con_pieza.gmolde")
	var project: Dictionary = ProjectIO.build(path, view, view.values, {})
	project["miniatura"] = Marshalls.raw_to_base64(Image.create(2, 2, false, Image.FORMAT_RGBA8).save_png_to_buffer())
	check("con la pieza se guarda", ProjectIO.write(path, project) == OK)
	var reader := ZIPReader.new()
	var entries := reader.get_files() if reader.open(path) == OK else PackedStringArray()
	reader.close()
	check("y es un ZIP con el proyecto y el pack", Bundle.is_bundle(path) and "proyecto.gmolde" in entries
		and "packs/%s/pieza.glb" % id in entries and "packs/%s/pack.json" % id in entries, str(entries))
	check("read_text da el texto de dentro", JSON.parse_string(Bundle.read_text(path)) is Dictionary)
	check("la miniatura se lee del ZIP", ProjectIO.thumbnail(path) != null)

	# Otro equipo: sin el pack.
	view.set_piece(id, id, false)
	_remove_tree(USER_PACKS.path_join(id))
	view.rescan_packs()
	check("de partida, el pack no está", view.library.piece(id, id).is_empty())
	var loaded: Dictionary = ProjectIO.read(path, view)
	check("se abre", loaded["error"] == "", loaded["error"])
	check("el pack vuelve a user://packs", FileAccess.file_exists(USER_PACKS.path_join(id).path_join("pieza.glb"))
		and not view.library.piece(id, id).is_empty())
	if loaded["error"] == "":
		var warnings: Array = ProjectIO.wear_pieces(view, loaded["proyecto"]["personajes"][0]["piezas"])
		check("la pieza se pone, sin avisos", view.is_on(key) and warnings.is_empty(), str(warnings))
		view.set_piece(id, id, false)

	# Rechazos: nada escrito en user://packs.
	_remove_tree(USER_PACKS.path_join(id))
	view.rescan_packs()
	var text: String = Bundle.read_text(path)
	var files := {}
	for entry: String in entries:
		if entry.begins_with("packs/"):
			files[entry.get_file()] = _entry(path, entry)
	var card: Dictionary = JSON.parse_string(files["pack.json"].get_string_from_utf8()) if files.has("pack.json") else {}
	card["id"] = "propia_000000000000"
	_reject(ProjectIO, view, id, "ruta ../", "ruta no permitida", {"proyecto.gmolde": text, "../malo.txt": "x"})
	_reject(ProjectIO, view, id, "otro pack", "ruta no permitida", {"proyecto.gmolde": text, "packs/base/pack.json": "{}"})
	_reject(ProjectIO, view, id, "pack.json de otra carpeta", "pack.json", {"proyecto.gmolde": text,
		"packs/%s/pack.json" % id: JSON.stringify(card), "packs/%s/pieza.glb" % id: files.get("pieza.glb", "")})
	_reject(ProjectIO, view, id, "sin proyecto.gmolde", "no lleva", {"packs/%s/pack.json" % id: files.get("pack.json", "")})
	var bytes := FileAccess.get_file_as_bytes(path)
	var cut := DIR.path_join("malo.gmolde")
	FileAccess.open(cut, FileAccess.WRITE).store_buffer(bytes.slice(0, bytes.size() / 2))
	check("rechaza: ZIP cortado", ProjectIO.read(cut, view)["error"] != ""
		and not DirAccess.dir_exists_absolute(USER_PACKS.path_join(id)))

	_remove_tree(DIR)
	_remove_tree(USER_PACKS.path_join(id))
	if not had_packs and DirAccess.get_directories_at(USER_PACKS).is_empty():
		DirAccess.remove_absolute(USER_PACKS)
	view.rescan_packs()
	main.free()
	check("todo borrado", not DirAccess.dir_exists_absolute(DIR) and not DirAccess.dir_exists_absolute(USER_PACKS.path_join(id)))
	check("todas las comprobaciones", checks == 17, str(checks))  # un error de script no da «TODO BIEN»
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Una caja de 7 × 11 × 13 cm (su id, un hash del contenido, no coincide con el de otras pruebas).
func _part() -> Dictionary:
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.11, 0.13)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	return {"mesh": mesh, "color": Color(0.2, 0.5, 0.9), "textura": null}


## Escribe un ZIP con esas entradas (texto o bytes) y comprueba que no se abre, por ese motivo, ni deja el pack.
func _reject(ProjectIO, view, id: String, label: String, reason: String, entries: Dictionary) -> void:
	var path := DIR.path_join("malo.gmolde")
	var packer := ZIPPacker.new()
	packer.open(path)
	for entry: String in entries:
		packer.start_file(entry)
		packer.write_file(entries[entry] if entries[entry] is PackedByteArray else String(entries[entry]).to_utf8_buffer())
		packer.close_file()
	packer.close()
	var error: String = ProjectIO.read(path, view)["error"]
	check("rechaza: " + label, reason in error and not DirAccess.dir_exists_absolute(USER_PACKS.path_join(id)), error)


func _entry(path: String, entry: String) -> PackedByteArray:
	var reader := ZIPReader.new()
	reader.open(path)
	var bytes := reader.read_file(entry)
	reader.close()
	return bytes


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	for folder: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(folder))
	DirAccess.remove_absolute(path)
