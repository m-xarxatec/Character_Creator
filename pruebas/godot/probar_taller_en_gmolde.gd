extends SceneTree
# D4b (ruta/pasos/D4b_taller_en_gmolde.md): un .gmolde con una pieza del Taller puesta lleva dentro su carpeta
# (con la imagen de origen en fuentes/); al abrirlo sin ella, vuelve, se pone y el Taller la lista sin avisos. Si ya
# hay una taller_<id> distinta, no se pisa y sale un aviso. Las rutas raras de taller_* se rechazan sin escribir nada.
# Escribe en user://prueba_d4b/ y un taller_* en user://packs; lo borra todo al acabar. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_taller_en_gmolde.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en project_io.gd, own_pack_folders sin las taller_* -> falla «es un ZIP con la pieza del Taller».

const DIR := "user://prueba_d4b"
const USER_PACKS := "user://packs"
const SOURCE := "fuentes/mi figura é.png"  # con espacio y acento, como los deja ImageSource._source_name
const OPTIONS := {"umbral_alfa": 0.4, "tolerancia": 0.2, "simplificacion": 1.5, "invertir": false}
const CHECKS := 15  # un error de script no da «TODO BIEN»

var core: String
var failures := 0
var checks := 0


func _initialize() -> void:
	var app := ProjectSettings.globalize_path("res://").path_join("../../godot/app").simplify_path()
	core = app.path_join("../addons/creador").simplify_path()
	var ProjectIO = load(app.path_join("project_io.gd"))
	var Bundle = load(core.path_join("project_bundle.gd"))
	var store = load(core.path_join("taller_assets/asset_store.gd")).new()
	var main: Control = load(app.path_join("main.gd")).new()
	root.add_child(main)
	await process_frame
	var view: SubViewportContainer = main.body_view
	DirAccess.make_dir_recursive_absolute(DIR)

	# Guardar con la pieza del Taller puesta: ZIP con su carpeta.
	var saved: Dictionary = store.save(_image_entry("Figura D4b", 1.5))
	var id: String = saved.get("id", "")
	view.rescan_packs()
	check("pieza del Taller puesta", id != "" and view.set_piece(id, "pieza", true), saved.error)
	var path := DIR.path_join("con_taller.gmolde")
	check("se guarda", ProjectIO.write(path, ProjectIO.build(path, view, view.values, {})) == OK)
	var reader := ZIPReader.new()
	var entries := reader.get_files() if reader.open(path) == OK else PackedStringArray()
	reader.close()
	var inside := "packs/%s/" % id
	check("es un ZIP con la pieza del Taller", Bundle.is_bundle(path) and (inside + "pack.json") in entries
		and (inside + "pieza.glb") in entries and (inside + "edicion.json") in entries
		and (inside + SOURCE) in entries, str(entries))

	# Otro equipo: sin la carpeta.
	view.set_piece(id, "pieza", false)
	var mine := FileAccess.get_file_as_bytes(USER_PACKS.path_join(id).path_join("pieza.glb"))
	_remove_tree(USER_PACKS.path_join(id))
	view.rescan_packs()
	var loaded: Dictionary = ProjectIO.read(path, view)
	check("se abre", loaded["error"] == "" and loaded.get("avisos", []).is_empty(),
		"%s %s" % [loaded["error"], loaded.get("avisos")])
	check("la carpeta vuelve con su imagen de origen", FileAccess.get_file_as_bytes(
		USER_PACKS.path_join(id).path_join("pieza.glb")) == mine and FileAccess.file_exists(USER_PACKS.path_join(id).path_join(SOURCE)))
	if loaded["error"] == "":
		var warnings: Array = ProjectIO.wear_pieces(view, loaded["proyecto"]["personajes"][0]["piezas"])
		check("se pone, sin avisos", view.is_on(id.path_join("pieza")) and warnings.is_empty(), str(warnings))
		view.set_piece(id, "pieza", false)
	var listed: Dictionary = store.list()
	check("el Taller la lista sana", listed.avisos.is_empty() and listed.piezas.any(
		func(card: Dictionary) -> bool: return card.id == id), str(listed.avisos))
	check("y se abre en el Taller", store.open(id).get("error", "x") == "")

	# Conflicto: mismo id, otra pieza. La del usuario no se pisa.
	store.remove(id)
	var other: Dictionary = store.save(_image_entry("Figura D4b", 0.8))
	check("otra con el mismo id", other.get("id", "") == id, str(other))
	var theirs := FileAccess.get_sha256(USER_PACKS.path_join(id).path_join("pieza.glb"))
	loaded = ProjectIO.read(path, view)
	check("no se pisa", FileAccess.get_sha256(USER_PACKS.path_join(id).path_join("pieza.glb")) == theirs)
	check("y sale el aviso", "ya tienes una pieza del Taller «Figura D4b» distinta: se usa la tuya" in loaded.get("avisos", []),
		str(loaded.get("avisos")))

	# Rechazos: nada escrito.
	store.remove(id)
	var text: String = Bundle.read_text(path)
	var card := '{"id": "taller_x", "piezas": [{"id": "pieza", "edicion_sha256": ""}]}'
	_reject(ProjectIO, view, "ruta ..", "ruta no permitida", {"proyecto.gmolde": text, "packs/taller_x/pack.json": card,
		"packs/taller_x/../y": "x"})
	_reject(ProjectIO, view, "otra subcarpeta", "ruta no permitida", {"proyecto.gmolde": text,
		"packs/taller_x/pack.json": card, "packs/taller_x/otra/y.png": "x"})
	_reject(ProjectIO, view, "archivo oculto", "ruta no permitida", {"proyecto.gmolde": text,
		"packs/taller_x/pack.json": card, "packs/taller_x/.oculto": "x"})
	_reject(ProjectIO, view, "pack.json sin pieza", "pack.json", {"proyecto.gmolde": text,
		"packs/taller_x/pack.json": '{"id": "taller_x", "piezas": []}'})

	_remove_tree(DIR)
	view.rescan_packs()
	main.free()
	check("todo borrado", not DirAccess.dir_exists_absolute(DIR) and not DirAccess.dir_exists_absolute(USER_PACKS.path_join(id)))
	check("todas las comprobaciones", checks == CHECKS + 1, str(checks))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Una figura extruida desde imagen (con imagen de origen en fuentes/), de esa altura.
func _image_entry(title: String, height: float) -> Dictionary:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(16, 8, 24, 48), Color.WHITE)
	var bytes := image.save_png_to_buffer()
	var contour: PackedVector2Array = load(core.path_join("taller_assets/image_mask.gd")).analyze(image, OPTIONS).contorno
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	var data := {"formato": "gamemolde-asset-receta", "version": 1, "id": "pieza", "modo": "extrusion_imagen",
		"autor": "Taller", "licencia": "propia", "fuente": {"archivo": SOURCE, "sha256": hashing.finish().hex_encode()},
		"parametros": {"altura_m": height, "grosor_m": 0.04}, "colores": {"principal": "#4968AA"}}
	var mesh: ArrayMesh = load(core.path_join("taller_assets/silhouette_mesh.gd")).generate(data, contour).malla
	return {"nombre": title, "receta": data, "malla": mesh, "miniatura": null, "contorno": contour,
		"ajustes": OPTIONS.duplicate(), "fuente_bytes": bytes}


## Escribe un ZIP con esas entradas y comprueba que no se abre, por ese motivo, ni deja taller_x.
func _reject(ProjectIO, view, label: String, reason: String, entries: Dictionary) -> void:
	var path := DIR.path_join("malo.gmolde")
	var packer := ZIPPacker.new()
	packer.open(path)
	for entry: String in entries:
		packer.start_file(entry)
		packer.write_file(String(entries[entry]).to_utf8_buffer())
		packer.close_file()
	packer.close()
	var error: String = ProjectIO.read(path, view)["error"]
	check("rechaza: " + label, reason in error and not DirAccess.dir_exists_absolute(USER_PACKS.path_join("taller_x")), error)


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	for folder: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(folder))
	DirAccess.remove_absolute(path)
