extends SceneTree
# Paso F11: exportar en lote (batch_export.gd y batch_dialog.gd). Sin ventana. Escribe en una carpeta temporal de user://
# (se borra al final) o en la que se pase con `-- <carpeta>`.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_exportar_lote.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR:')
# Comprueba: 3 .glb con su nombre; distintos entre sí; el mismo lote da los mismos bytes; una zona con candado igual en
# los 3 (y la vista recibe los valores del plan); el personaje de antes queda igual (valores, referencia y su .glb);
# cancelar a mitad deja los hechos; no sobrescribe; el del diálogo (con hilo) sale byte a byte como el síncrono; cada
# .glb pasa CharacterChecks (el de probar_comprobaciones.gd) y los anclajes de comparar_glb.gd (el de probar_exportar.gd).
# Que detecta el fallo: en batch_export.gd, `rng.seed = first_seed` (la misma semilla en todos) -> falla «distintos entre
# sí»; quitar `restore.call()` -> falla «el personaje queda como estaba».
# Límite: solo el tiempo por personaje (MAX_SECONDS_EACH), con la medida de cada ejecución en MEDIDA.

const Compare := preload("comparar_glb.gd")

const COUNT := 3
const SEED := 500
const LOCKED := ["Brazos"]
const BOLD := 1.0
const MAX_SECONDS_EACH := 20.0  # aprobado (2026-12-06): mide ~1,8 s sin ventana

var failures := 0
var main: Control
var batch_script: GDScript
var folder := ""


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	batch_script = load(root_dir.path_join("godot/addons/creador/batch_export.gd"))
	main = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else OS.get_user_data_dir().path_join("probar_exportar_lote")
	_clean(folder)
	_check_plan()
	await _check_core()
	await _check_cancel_and_overwrite()
	await _check_dialog()
	_clean(folder)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	main.free()
	quit(1 if failures else 0)


func _view() -> SubViewportContainer:
	return main.body_view


func _plan(first_seed := SEED, count := COUNT) -> Array[Dictionary]:
	return batch_script.plan(_view().values, _view().species.sliders, count, first_seed, LOCKED, BOLD, folder.path_join("x"))


## El plan es puro: límites de cantidad, semillas, candado y nombres.
func _check_plan() -> void:
	main.editor.set_value("height", 0.7)  # un personaje de partida que no es el de serie
	var items := _plan()
	check("el plan tiene %d personajes con sus nombres" % COUNT, items.size() == COUNT
		and items[0]["ruta"].get_file() == "lote_500_001.glb" and items[2]["ruta"].get_file() == "lote_500_003.glb")
	check("las semillas son inicial + i", items[0]["semilla"] == SEED + 1 and items[2]["semilla"] == SEED + 3)
	check("los 3 personajes son distintos entre sí", items[0]["valores"] != items[1]["valores"]
		and items[1]["valores"] != items[2]["valores"] and items[0]["valores"] != items[2]["valores"])
	check("el plan repetido da los mismos valores", items[1]["valores"] == _plan()[1]["valores"])
	var locked_same := true
	var free_differs := false
	for row: Dictionary in _view().species.sliders:
		for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
			var key: String = row["id"] + side
			if not _view().values.has(key):
				continue
			if row["zona"] in LOCKED:
				for item: Dictionary in items:
					locked_same = locked_same and item["valores"][key] == _view().values[key]
			elif items[0]["valores"][key] != items[1]["valores"][key]:
				free_differs = true
	check("la zona con candado (Brazos) es igual en los 3 y a la de partida", locked_same)
	check("lo demás sí cambia de uno a otro", free_differs)
	check("la cantidad se limita a 1–100", _plan(SEED, 0).size() == 1 and _plan(SEED, 500).size() == 100)


## Lote de 3 síncrono, repetido, y el personaje de antes intacto.
func _check_core() -> void:
	var view := _view()
	var ref: Dictionary = view.values
	var before := ref.duplicate()
	var undo_before: bool = main.editor.can_undo()
	var editor_before: Dictionary = main.editor.values.duplicate()
	var first_glb := folder.path_join("antes.glb")
	DirAccess.make_dir_recursive_absolute(folder)
	check("exportar el personaje de antes", view.export_glb(first_glb) == OK)
	var a := await _run(folder.path_join("a"))
	check("sale %d .glb en la carpeta, sin fallos" % COUNT, a["hechos"].size() == COUNT and a["fallos"].is_empty()
		and not a["cancelado"] and _glbs(folder.path_join("a")).size() == COUNT)
	var shas := _shas(a["hechos"])
	check("los 3 .glb son distintos entre sí (sha256)", shas.size() == COUNT and shas[0] != shas[1] and shas[1] != shas[2]
		and shas[0] != shas[2])
	var b := await _run(folder.path_join("b"))
	check("repetir el lote da los mismos .glb, byte a byte", _shas(b["hechos"]) == shas)
	check("los nombres son lote_<semilla>_001…", a["hechos"].map(func(p: String) -> String: return p.get_file())
		== ["lote_500_001.glb", "lote_500_002.glb", "lote_500_003.glb"])
	check("el personaje queda como estaba (valores)", view.values == before and is_same(view.values, ref))
	check("el editor no se entera (valores y Deshacer)", main.editor.values == editor_before
		and main.editor.can_undo() == undo_before)
	var after_glb := folder.path_join("despues.glb")
	check("exportar después", view.export_glb(after_glb) == OK)
	check("el personaje queda como estaba (su .glb sale igual)", FileAccess.get_sha256(first_glb) == FileAccess.get_sha256(after_glb))
	_check_rules(a["hechos"])


## Cancelar a mitad y no sobrescribir.
func _check_cancel_and_overwrite() -> void:
	var view := _view()
	var before: Dictionary = view.values.duplicate()
	var batch = batch_script.new()
	var done := []
	var export := func(path: String) -> Error:
		var error: Error = view.export_glb(path)
		done.append(path)
		if done.size() == 2:
			batch.cancel()  # a mitad: el segundo termina y el tercero ya no empieza
		return error
	var folder_c := folder.path_join("c")
	var result: Dictionary = await batch.run(_plan_in(folder_c), func(values: Dictionary) -> void: view.set_values(values),
		export, func() -> void: view.set_values(before))
	check("cancelar a mitad: quedan los 2 ya exportados y el resultado dice «cancelado»",
		result["hechos"].size() == 2 and result["cancelado"] and _glbs(folder_c).size() == 2)
	check("cancelar deja el personaje como estaba", view.values == before)
	check("tras cancelar se puede lanzar otro lote", not batch.running)
	var sha_before := FileAccess.get_sha256(result["hechos"][0])
	var again := await _run(folder_c, false)
	check("no sobrescribe: salta los 2 que había y hace el que faltaba",
		again["saltados"].size() == 2 and again["hechos"].size() == 1 and FileAccess.get_sha256(result["hechos"][0]) == sha_before)


## El diálogo con los controles reales, exportando en el hilo: mismos bytes que el síncrono.
func _check_dialog() -> void:
	var dialog = main.batch_dialog
	check("el diálogo existe y su botón está en «Más ▾» (I1)", dialog != null and main.more_box.get_children().any(
		func(node: Node) -> bool: return node is Button and node.text == "Exportar en lote…"))
	var picker = main.zone_picker
	for zone: String in picker.locks:
		picker.locks[zone].button_pressed = zone in LOCKED
	picker.boldness_slider.value = BOLD
	var folder_d := folder.path_join("d")
	dialog.count_box.value = COUNT
	dialog.seed_box.value = SEED
	dialog.folder_edit.text = folder_d
	var before: Dictionary = _view().values.duplicate()
	var start := Time.get_ticks_msec()
	var result: Dictionary = await dialog.start_batch()
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	print("MEDIDA diálogo (hilo): %d personajes en %.1f s (%.1f s cada uno)" % [COUNT, seconds, seconds / COUNT])
	check("el diálogo exporta %d y lo cuenta («%s»)" % [COUNT, dialog.summary], result["hechos"].size() == COUNT
		and dialog.summary.begins_with("Hechos: %d." % COUNT) and dialog.progress_bar.value == COUNT)
	check("el del hilo sale byte a byte como el síncrono",
		_shas(result["hechos"]) == _shas(_glbs_in(folder.path_join("a"))))
	check("después: el botón de exportar libre y el personaje como estaba",
		not main.body_actions.export_running() and not dialog.get_ok_button().disabled and _view().values == before)
	check("cada personaje tarda menos de %d s" % MAX_SECONDS_EACH, seconds / COUNT < MAX_SECONDS_EACH)


## Las comprobaciones que ya hay sobre cada .glb releído: CharacterChecks (con solo la malla del cuerpo, como las del
## personaje horneado) y los anclajes de comparar_glb.gd (en un .glb releído CharacterChecks no los reconoce).
func _check_rules(paths: Array) -> void:
	var checks: GDScript = load(ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador/character_checks.gd"))
	for path: String in paths:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var scene: Node = null
		if document.append_from_file(path, state) == OK:
			scene = document.generate_scene(state)
		check("%s se vuelve a leer" % path.get_file(), scene != null)
		if scene == null:
			continue
		var skeleton := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var sockets := Compare.sockets(skeleton, _view().species.manifest["bones"]["sockets"])
		for mesh in scene.find_children("*", "MeshInstance3D", true, false):
			if mesh.name != "Body":
				mesh.free()
		var bad: Array[String] = []
		for result: Dictionary in checks.run(scene, _view().species.manifest):
			if result["nivel"] == "error" and result["id"] != "anclajes":
				bad.append("%s: %s" % [result["id"], result["texto"]])
		check("%s cumple las reglas (pesos, 4 influencias, 56 huesos, escala, sin formas) y sus 4 anclajes" % path.get_file(),
			bad.is_empty() and sockets.size() == 4, str(bad))
		scene.free()


func _plan_in(target: String) -> Array[Dictionary]:
	return batch_script.plan(_view().values, _view().species.sliders, COUNT, SEED, LOCKED, BOLD, target)


## Un lote síncrono (view.export_glb) a esa carpeta, con la medida del tiempo. Con `verify`, comprueba que la vista
## recibió los valores del plan, en orden.
func _run(target: String, verify := true) -> Dictionary:
	var view := _view()
	var base: Dictionary = view.values
	var items := _plan_in(target)
	var seen := []
	var batch = batch_script.new()
	var start := Time.get_ticks_msec()
	var apply := func(values: Dictionary) -> void:
		seen.append(values.duplicate())
		view.set_values(values)
	var result: Dictionary = await batch.run(items, apply, func(path: String) -> Error: return view.export_glb(path),
		func() -> void: view.set_values(base))
	if verify:
		print("MEDIDA síncrono: %.1f s por personaje" % ((Time.get_ticks_msec() - start) / 1000.0 / items.size()))
		check("la vista recibió los valores del plan, en orden", seen.size() == items.size()
			and range(seen.size()).all(func(i: int) -> bool: return seen[i] == items[i]["valores"]))
	return result


func _glbs(dir: String) -> Array:
	return Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".glb"))


func _glbs_in(dir: String) -> Array:
	var files := _glbs(dir)
	files.sort()
	return files.map(func(f: String) -> String: return dir.path_join(f))


func _shas(paths: Array) -> Array:
	return paths.map(func(p: String) -> String: return FileAccess.get_sha256(p))


func _clean(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_clean(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func check(text: String, ok: bool, detail := "") -> void:
	print(("BIEN  " if ok else "FALLO ") + text, " ", detail if not ok else "")
	if not ok:
		failures += 1
