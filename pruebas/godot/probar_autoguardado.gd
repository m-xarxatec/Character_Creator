extends SceneTree
# Paso F7: autoguardado (godot/addons/creador/autosave.gd + body_actions.gd). Sin ventana, en una carpeta temporal.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_autoguardado.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Detecta el fallo: quitar el Autosave.clear de discard_autosave -> falla «cierre normal borra»;
# en Autosave.save escribir directo a FILE (sin temporal) -> falla «no queda temporal».

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var Auto: GDScript = load(godot_dir.path_join("addons/creador/autosave.gd"))
	var base := OS.get_user_data_dir().path_join("probar_autoguardado")
	var folder := base.path_join("auto")
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base)
	_check_core(Auto, folder, base)
	await _check_app(godot_dir, Auto, folder)
	_wipe(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_core(Auto: GDScript, folder: String, base: String) -> void:
	check("sin copia no hay nada que recuperar", Auto.pending(folder) == "")
	check("sin cambios no se guarda", not Auto.needs_save(false, "a", ""))
	check("texto igual al de la última copia no se guarda", not Auto.needs_save(true, "a", "a"))
	check("con cambios nuevos se guarda", Auto.needs_save(true, "b", "a"))
	check("guarda", Auto.save(folder, "uno") == OK and Auto.pending(folder) == folder.path_join("autoguardado.gmolde"))
	check("no queda temporal", not FileAccess.file_exists(folder.path_join(Auto.TEMP)))
	check("guardar otra vez sustituye (una sola copia)", Auto.save(folder, "dos") == OK
		and FileAccess.get_file_as_string(Auto.pending(folder)) == "dos"
		and DirAccess.get_files_at(folder).size() == 1)
	Auto.clear(folder)
	check("cierre normal borra la copia", Auto.pending(folder) == "" and DirAccess.get_files_at(folder).is_empty())
	var half := FileAccess.open(folder.path_join(Auto.TEMP), FileAccess.WRITE)  # murió escribiendo
	half.store_string("a medias")
	half.close()
	check("un temporal sin renombrar no se ofrece", Auto.pending(folder) == "")
	Auto.clear(folder)
	check("clear también borra el temporal", not FileAccess.file_exists(folder.path_join(Auto.TEMP)))
	FileAccess.open(base.path_join("ajeno.txt"), FileAccess.WRITE).close()
	Auto.save(folder, "x")
	Auto.clear(folder)
	check("nunca toca fuera de su carpeta", FileAccess.file_exists(base.path_join("ajeno.txt")))


func _check_app(godot_dir: String, Auto: GDScript, folder: String) -> void:
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var actions = main.body_actions
	actions.autosave_folder = folder
	check("sin cambios no escribe", not actions.autosave() and Auto.pending(folder) == "")
	main.editor.set_value("height", 0.8)
	var before: float = main.editor.values.height
	check("con cambios escribe", actions.autosave() and Auto.pending(folder) != "")
	check("sin cambios nuevos no repite", not actions.autosave())
	main.editor.set_value("muscle", 0.9)
	var muscle: float = main.editor.values.muscle
	check("un cambio nuevo escribe otra vez", actions.autosave())
	main.editor.set_value("height", 0.3)  # se «pierde» al cerrar de golpe
	check("hay copia pendiente", Auto.pending(folder) != "")
	check("recuperar abre la copia", actions.recover(Auto.pending(folder)) == ""
		and is_equal_approx(main.editor.values.height, before) and is_equal_approx(main.editor.values.muscle, muscle))
	check("lo recuperado cuenta como sin guardar y sin nombre", actions.has_changes() and actions.current_path == "")
	actions.discard_autosave()
	check("cierre normal (descartar) borra la copia", Auto.pending(folder) == "")
	main.free()


func _wipe(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		for f in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(f))
		for d in DirAccess.get_directories_at(path):
			_wipe(path.path_join(d))
		DirAccess.remove_absolute(path)


func check(label: String, ok: bool, detail := "") -> void:
	print(("ok    " if ok else "FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
