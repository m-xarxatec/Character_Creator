extends SceneTree
# M51: cada error del Taller sale con su mensaje en español. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_errores_taller.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Trabaja en user://m51_errores y lo borra al terminar.
# Detecta el fallo: en workshop_page.autosave() quitar «pending.text = AUTOSAVE_FAILED» -> falla «copia que no se escribe»;
# quitar el «elif not found.is_empty()» de recover_autosave() -> falla «copia que no se recupera».

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var base := ProjectSettings.globalize_path("user://m51_errores")
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base.path_join("packs"))
	var Core: GDScript = load(godot_dir.path_join("addons/creador/taller_assets/workshop_autosave.gd"))
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var page = main.workshop_page
	page.store = load(godot_dir.path_join("addons/creador/taller_assets/asset_store.gd")).new(base.path_join("packs"), base.path_join("temporal"))
	_check_files(page, base)
	_check_export(page, base)
	_check_autosave(page, Core, base)
	_wipe(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_files(page, base: String) -> void:
	page.select_mode(1)
	var missing: String = base.path_join("no_existe.png")
	check("archivo que no se abre", not page.load_image_file(missing) and page.diagnosis.visible
		and page.diagnosis.text.begins_with("No se pudo cargar la imagen"), page.diagnosis.text)
	var text: String = base.path_join("no_es.png")
	var file := FileAccess.open(text, FileAccess.WRITE)
	file.store_string("esto no es un png")
	file.close()
	check("imagen no válida", not page.load_image_file(text) and page.diagnosis.text.contains("PNG"), page.diagnosis.text)
	var big: String = base.path_join("grande.png")
	Image.create_empty(page.ImageMask.MAX_SOURCE_SIDE + 1, 1, false, Image.FORMAT_L8).save_png(big)
	check("imagen demasiado grande", not page.load_image_file(big) and page.diagnosis.text.contains("el máximo es"), page.diagnosis.text)
	var empty: String = base.path_join("vacia.png")
	Image.create_empty(16, 16, false, Image.FORMAT_RGBA8).save_png(empty)
	check("imagen sin silueta", not page.load_image_file(empty) and page.diagnosis.text.begins_with("No se pudo"), page.diagnosis.text)


func _check_export(page, base: String) -> void:
	page.select_mode(0)
	check("exportar con otra extensión", page.export_piece(base.path_join("x.txt")) != ""
		and page.pending.text.begins_with("No se pudo exportar: "), page.pending.text)
	check("exportar dentro de la biblioteca", page.export_piece(base.path_join("packs/x.glb")).contains("fuera")
		and page.pending.text.begins_with("No se pudo exportar: "), page.pending.text)
	check("exportar a una carpeta que no existe", page.export_piece(base.path_join("nada/x.glb")) != ""
		and page.pending.text.begins_with("No se pudo exportar: "), page.pending.text)
	page.select_mode(1)
	page.image_mesh = null
	check("exportar sin pieza", page.export_piece(base.path_join("x.glb")) == "No hay pieza que exportar."
		and page.pending.text.contains("No hay pieza"), page.pending.text)


func _check_autosave(page, Core: GDScript, base: String) -> void:
	page.select_mode(0)
	page._on_sword_edited("parametros", "longitud_m", 1.3)
	var blocker: String = base.path_join("bloqueo")
	var file := FileAccess.open(blocker, FileAccess.WRITE)
	file.close()
	check("copia que no se escribe", not page.autosave(blocker.path_join("dentro")) and page.pending.text == page.AUTOSAVE_FAILED, page.pending.text)
	var folder: String = base.path_join("auto")
	Core.save(folder, Core.encode({"modo": "espada_parametrica", "version": 99}, {}))
	check("copia que no se recupera", not page.recover_autosave(folder) and page.pending.text == page.RECOVER_FAILED, page.pending.text)


func _wipe(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		for f in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(f))
		for d in DirAccess.get_directories_at(path):
			_wipe(path.path_join(d))
		DirAccess.remove_absolute(path)


func check(label: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("FALLO: ", label, " ", detail)
