extends SceneTree
# F47: autoguardado de las piezas del Taller (workshop_autosave.gd + workshop_page.gd + main.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_autoguardado_taller.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Trabaja en user://f47_autoguardado y lo borra al terminar.
# Detecta el fallo: en workshop_page.autosave() quitar «if not has_changes()» -> falla «guardar la pieza borra la copia»;
# quitar el clear de esa rama -> falla lo mismo;
# en recover_autosave() poner open_pieces[...] = {"id": "x"} -> falla «recuperar deja la pieza sin ruta».

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var Core: GDScript = load(godot_dir.path_join("addons/creador/taller_assets/workshop_autosave.gd"))
	var Auto: GDScript = load(godot_dir.path_join("addons/creador/autosave.gd"))
	var base := ProjectSettings.globalize_path("user://f47_autoguardado")
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base)
	_check_core(Core, base.path_join("core"))
	await _check_app(godot_dir, Core, Auto, base)
	_wipe(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_core(Core: GDScript, folder: String) -> void:
	check("sin copia no hay nada", Core.pending(folder).is_empty())
	var image := {"valores": {"parametros": {"altura_m": 1.0}, "colores": {"principal": "#FFFFFF"}}, "ajustes": {},
		"contorno": PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]), "origen": {"archivo": "a.png", "sha256": "x"}}
	check("guarda", Core.save(folder, Core.encode({"modo": "espada_parametrica"}, image), PackedByteArray([1, 2])) == OK)
	var found: Dictionary = Core.pending(folder)
	check("recupera espada, imagen y contorno", found.has("espada") and found.has("imagen")
		and found.imagen.contorno == image.contorno and found.ruta_png != "")
	check("no quedan temporales", DirAccess.get_files_at(folder).size() == 2)
	Core.clear(folder)
	check("clear borra todo", DirAccess.get_files_at(folder).is_empty())
	var half := FileAccess.open(folder.path_join(Core.FILE + ".tmp"), FileAccess.WRITE)
	half.store_string("{")
	half.close()
	check("un temporal a medias no se ofrece", Core.pending(folder).is_empty())
	Core.clear(folder)
	Core.save(folder, "esto no es json")
	check("un texto roto no se ofrece", Core.pending(folder).is_empty())
	Core.save(folder, Core.encode({}, {}))
	check("una copia vacía no se ofrece", Core.pending(folder).is_empty())
	Core.clear(folder)


func _check_app(godot_dir: String, Core: GDScript, Auto: GDScript, base: String) -> void:
	var folder := base.path_join("auto")
	var store_script: GDScript = load(godot_dir.path_join("addons/creador/taller_assets/asset_store.gd"))
	var png := base.path_join("figura.png")
	var figure := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	figure.fill_rect(Rect2i(16, 8, 24, 48), Color.WHITE)
	figure.save_png(png)
	var main: Control = await _new_main(godot_dir, store_script, base, folder)
	var page = main.workshop_page
	var actions = main.body_actions
	check("sin cambios no escribe nada del Taller", not page.autosave(folder) and Core.pending(folder).is_empty())
	main.editor.set_value("height", 0.8)
	main._on_autosave_tick()
	check("el personaje sigue guardándose como antes", Auto.pending(folder) != "" and Core.pending(folder).is_empty())
	page._on_sword_edited("parametros", "longitud_m", 1.3)
	check("con cambios en la espada escribe", page.autosave(folder) and Core.pending(folder).has("espada"))
	check("sin cambios nuevos no repite", not page.autosave(folder))
	page.select_mode(1)
	check("carga la imagen", page.load_image_file(png), page.diagnosis.text)
	page._on_image_edited("parametros", "grosor_m", 0.04)
	check("con cambios en la imagen escribe", page.autosave(folder) and Core.pending(folder).has("imagen")
		and FileAccess.file_exists(folder.path_join(Core.IMAGE_FILE)))
	var sword_saved: Dictionary = page.sword_recipe.duplicate(true)
	var image_params: Dictionary = page.image_values.parametros.duplicate()
	var contour: PackedVector2Array = page.image_contour
	# Segunda instancia = programa nuevo tras un cierre a la fuerza.
	var main2: Control = await _new_main(godot_dir, store_script, base, folder)
	var page2 = main2.workshop_page
	check("el aviso ofrece las dos cosas", main2._has_pending_copy() and main2._recover_text().contains("personaje")
		and main2._recover_text().contains("Taller"))
	main2._on_recover()
	check("recuperar deja la misma espada", page2.sword_recipe == sword_saved)
	check("recuperar deja la misma imagen y contorno", page2.image_values.parametros == image_params
		and page2.image_contour == contour and page2.image_mesh != null and page2.image_problem == "")
	check("recuperar deja la pieza sin ruta y con cambios", page2.open_pieces[0].is_empty() and page2.open_pieces[1].is_empty()
		and page2.has_changes())
	check("la imagen recuperada se puede guardar", page2._can_save() and page2.current_mode == 1)
	check("recuperar no escribe en la biblioteca", DirAccess.get_directories_at(base.path_join("packs")).is_empty())
	check("el personaje también se recuperó", is_equal_approx(main2.editor.values.height, 0.8))
	check("la copia del Taller sigue hasta guardar o descartar", not Core.pending(folder).is_empty())
	main2.free()
	# La imagen solo se vuelve a escribir cuando cambia.
	var marker := FileAccess.open(folder.path_join(Core.IMAGE_FILE), FileAccess.WRITE)
	marker.store_string("x")
	marker.close()
	page._on_image_edited("parametros", "grosor_m", 0.05)
	check("un cambio nuevo escribe otra vez", page.autosave(folder))
	check("sin cambiar de imagen no se reescribe el PNG", FileAccess.get_file_as_bytes(folder.path_join(Core.IMAGE_FILE)).size() == 1)
	# Guardar la pieza borra la copia (la imagen vive ya en la biblioteca).
	page.select_mode(1)
	var result: Dictionary = await page.save_piece("Pieza f47", "yo", "propia")
	check("guarda la pieza en la biblioteca", result.error == "", result.error)
	page.autosave(folder)
	check("guardar la pieza de imagen deja solo la espada en la copia", Core.pending(folder).has("espada") and not Core.pending(folder).has("imagen"))
	page.select_mode(0)
	result = await page.save_piece("Espada f47", "yo", "propia")
	check("guarda la espada", result.error == "", result.error)
	page.autosave(folder)
	check("guardar la pieza borra la copia", Core.pending(folder).is_empty()
		and not FileAccess.file_exists(folder.path_join(Core.IMAGE_FILE)))
	# Descartar borra las dos copias.
	page._on_sword_edited("parametros", "longitud_m", 0.9)
	page.autosave(folder)
	check("hay copia otra vez", not Core.pending(folder).is_empty())
	actions.discard_autosave()
	check("descartar borra la copia del Taller y la del personaje", Core.pending(folder).is_empty() and Auto.pending(folder) == "")
	main.free()


func _new_main(godot_dir: String, store_script: GDScript, base: String, folder: String) -> Control:
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	DirAccess.make_dir_recursive_absolute(base.path_join("packs"))
	main.body_actions.autosave_folder = folder
	main.workshop_page.store = store_script.new(base.path_join("packs"), base.path_join("temporal"))
	return main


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
