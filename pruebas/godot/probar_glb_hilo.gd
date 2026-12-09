extends SceneTree
# M43: el .glb se escribe en un hilo sin bloquear la ventana, a un temporal que se renombra al final.
# Uso (la fase final de exportar, con y sin hilo): (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_glb_hilo.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: sin hilo (write_part en el principal) el hueco mayor es el tiempo de escribir y pasa del límite;
# si write_end no borra el temporal, falla «un fallo no deja temporal»; si quit() no espera, falla «cerrar a mitad».
# Las medidas que valen son con ventana (DISPLAY=:1, ulimit -v 8000000, sin --headless).

const MAX_GAP_MS := 120  # PROVISIONAL: la medida va en la ficha M43 (sin hilo, el hueco era el tiempo de escribir)

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var actions = main.body_actions
	var view = main.body_view
	var folder := OS.get_user_data_dir().path_join("probar_glb_hilo")
	DirAccess.make_dir_recursive_absolute(folder)
	var sync_path := folder.path_join("sin_hilo.glb")
	var thread_path := folder.path_join("hilo.glb")
	var partial: String = load(godot_dir.path_join("addons/creador/glb_exporter.gd")).partial_path(thread_path)
	var waited := 0
	while not view.style.show_if_current() and waited < 1200:
		await process_frame
		waited += 1

	# Referencia: todo en el principal.
	var job: Dictionary = view.start_export()
	var GlbExporter: GDScript = load(godot_dir.path_join("addons/creador/glb_exporter.gd"))
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var t := Time.get_ticks_msec()
	var error: Error = view.finish_export(job, sync_path)
	var sync_ms := Time.get_ticks_msec() - t
	print("MEDIDA finish_export en el principal: %d ms" % sync_ms)
	check("el de referencia sale bien", error == OK)

	# Con hilo: solo la fase final (las dos primeras ya iban en hilo).
	job = view.start_export()
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var running := [true]
	var result := [OK]
	var task := func() -> void:
		result[0] = await actions._finish_in_thread(job, thread_path)
		running[0] = false
	task.call()
	var frames := 0
	var gaps: Array[int] = []
	var last := Time.get_ticks_msec()
	var saw_partial := false
	while running[0]:
		await process_frame
		var now := Time.get_ticks_msec()
		gaps.append(now - last)
		last = now
		frames += 1
		saw_partial = saw_partial or FileAccess.file_exists(partial)
	# El peor fotograma es la subida de las mallas nuevas a la tarjeta (pasa igual sin hilo, antes de escribir): no es
	# de la escritura. Se mide el segundo peor.
	gaps.sort()
	var worst: int = gaps[-1]
	var gap: int = gaps[-2]
	print("MEDIDA con hilo: peor fotograma %d ms (subida de mallas), segundo %d ms, %d fotogramas; sin hilo: %d ms bloqueados" % [
		worst, gap, frames, sync_ms])
	check("con hilo sale bien", result[0] == OK)
	check("la ventana sigue dibujando durante la escritura (%d fotogramas)" % frames, frames >= 2)
	check("segundo hueco mayor %d ms < %d" % [gap, MAX_GAP_MS], gap < MAX_GAP_MS)
	check("el .glb es el mismo, byte a byte", FileAccess.get_sha256(sync_path) == FileAccess.get_sha256(thread_path))
	check("no queda el temporal", not FileAccess.file_exists(partial))

	# Un fallo no deja temporal ni .glb.
	var bad := folder.path_join("malo.glb")
	var f := FileAccess.open(GlbExporter.partial_path(bad), FileAccess.WRITE)
	f.store_string("a medias")
	f.close()
	var dummy := Node3D.new()
	GlbExporter.write_end(dummy, null, bad, FAILED)
	check("un fallo no deja temporal", not FileAccess.file_exists(GlbExporter.partial_path(bad)))
	check("un fallo no deja .glb", not FileAccess.file_exists(bad))

	# Cerrar a mitad: quit() espera; el archivo sale entero y sin temporal.
	var closing := folder.path_join("cerrando.glb")
	actions._on_file_selected(closing)
	check("hay exportación en marcha", actions.export_running())
	actions.quit()
	check("cerrar a mitad se aplaza (no cierra aún)", actions.quit_after_export and actions.export_running())
	while actions.export_running():
		await process_frame
	check("cerrar a mitad: el .glb está entero", FileAccess.file_exists(closing)
		and FileAccess.get_sha256(closing) == FileAccess.get_sha256(sync_path))
	check("cerrar a mitad: no queda el temporal", not FileAccess.file_exists(GlbExporter.partial_path(closing)))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(text: String, ok: bool) -> void:
	print(("BIEN  " if ok else "FALLO ") + text)
	if not ok:
		failures += 1
