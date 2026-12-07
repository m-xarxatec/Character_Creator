extends SceneTree
# Paso F46: entrar en el estudio en un hilo (StudioView.enter_async) no congela la ventana, sale igual que enter y no
# deja hilos, errores ni nodos huérfanos al salir, volver a entrar o cerrar a mitad. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_estudio_hilo.gd) 2>&1 \
#   | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR|WARNING|thread|Thread' | grep -v 'ya está en otro pack'
#   (cualquier ERROR, WARNING o aviso de hilos en la salida es un fallo; los de packs repetidos en user:// no son de aquí)
# Que detecta el fallo: sin comprobar el turno tras compute en _bake_async -> «cambiar el cuerpo a mitad» y huérfanos;
# con el trabajo en el hilo principal (_in_thread con work.call()) -> «la ventana sigue dibujando»; sin conectar stop a
# tree_exiting -> «cerrar la vista a mitad» y avisos de hilo al salir.

const MAX_VERTEX := 0.000001  # PROVISIONAL (F46): metros entre el horneado síncrono y el del hilo (medido 0)
const MAX_BONE := 0.000001  # PROVISIONAL (F46): metros entre las articulaciones de los dos (medido 0)
const MAX_RETURN_MS := 150  # PROVISIONAL (F46): lo que tarda en volver enter_async (medido 25–26 ms; enter 903–945 ms)
const MAX_GAP_RATIO := 0.6  # PROVISIONAL (F46): hueco mayor entre fotogramas frente a enter síncrono (medido 156 ms de 945: 0,17)
const MIN_FRAMES := 5  # PROVISIONAL (F46): fotogramas mientras hornea (medido 128–130 sin ventana)
const CYCLES := 20
const WORN := {"base/tights": Color(0.1, 0.6, 0.3), "makehuman/bob02": Color(0.7, 0.3, 0.1)}

var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var failures := 0
var entered_count := 0
var studio  # StudioView; aquí y no en _initialize: como en la ventana, vive hasta que se cierra el programa


func _initialize() -> void:
	var view: SubViewportContainer = load(godot_dir.path_join("app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	check("carga la especie", view.error == "", view.error)
	if failures == 0:
		for key: String in WORN:
			view.set_piece(key.get_base_dir(), key.get_file(), true)
			view.set_piece_color(key, WORN[key])
		studio = load(godot_dir.path_join("app/studio_view.gd")).new()
		studio.entered.connect(func(_e: Error) -> void: entered_count += 1)
		await _check_same(view, studio)
		await _check_leave_midway(view, studio)
		await _check_body_change(view, studio)
		await _check_cycles(view, studio)
		await _check_close(view, studio)
		studio.enter_async(view)  # salir del programa a mitad: stop() desde tree_exiting (la salida no debe avisar)
		check("al salir del programa trabaja", studio.busy())
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Igual que enter, sin bloquear; entrar dos veces seguidas no lanza otro hilo.
func _check_same(view, studio) -> void:
	var start := Time.get_ticks_msec()
	check("enter síncrono", studio.enter(view) == OK)
	var sync_ms := Time.get_ticks_msec() - start
	var reference := _snapshot(studio)
	studio.leave()
	await process_frame
	var started: int = studio.threads_started
	start = Time.get_ticks_msec()
	studio.enter_async(view)
	var back_ms := Time.get_ticks_msec() - start
	var thread: Thread = studio._thread
	studio.enter_async(view)
	check("entrar dos veces seguidas no lanza otro hilo", studio._thread == thread and studio.threads_started == started + 1)
	var wait := await _wait(studio)
	print("  MEDIDA F46: enter %d ms; enter_async vuelve en %d ms; hueco mayor %d ms en %d fotogramas" % [sync_ms, back_ms,
		wait["gap"], wait["frames"]])
	check("enter_async vuelve en ≤ %d ms" % MAX_RETURN_MS, back_ms <= MAX_RETURN_MS, "%d ms" % back_ms)
	check("la ventana sigue dibujando mientras hornea", wait["frames"] >= MIN_FRAMES
		and wait["gap"] <= sync_ms * MAX_GAP_RATIO, "%d fotogramas, hueco %d ms de %d" % [wait["frames"], wait["gap"], sync_ms])
	check("dos partes, dos hilos", studio.threads_started == started + 2, str(studio.threads_started - started))
	check("entra y avisa una vez", studio.character != null and studio.character.is_inside_tree() and entered_count == 1,
		str(entered_count))
	if studio.character != null:
		var gaps := _compare(reference, _snapshot(studio))
		print("  MEDIDA F46: con hilo frente a síncrono: vértice %.9f m, articulación %.9f m" % gaps)
		check("con hilo sale igual que síncrono", gaps[0] <= MAX_VERTEX and gaps[1] <= MAX_BONE, str(gaps))
	studio.leave()


## Salir a mitad: no pone nada, el hilo se recoge solo y el vivo vuelve.
func _check_leave_midway(view, studio) -> void:
	var orphans := _orphans()
	var count := entered_count
	studio.enter_async(view)
	await process_frame
	studio.leave()
	check("al salir a mitad trabajaba", studio.busy())
	await _wait(studio)
	check("salir a mitad: sin hilo, sin personaje, sin aviso", not studio.busy() and studio.character == null
		and entered_count == count)
	check("salir a mitad: el vivo a la vista", view.species.scene.visible)
	check("salir a mitad: sin nodos huérfanos nuevos", _orphans() == orphans, "%d" % (_orphans() - orphans))


## Salir, cambiar el cuerpo y volver a entrar mientras trabaja: sale el cuerpo nuevo (el viejo se descarta).
func _check_body_change(view, studio) -> void:
	var start: Dictionary = view.values.duplicate()
	var orphans := _orphans()
	var started: int = studio.threads_started
	studio.enter_async(view)
	while studio.threads_started < started + 2:  # hasta la segunda parte: así hay un personaje viejo que descartar
		await process_frame
	studio.leave()
	var values := start.duplicate()
	values["height"] = 1.0
	view.set_values(values)
	studio.enter_async(view)
	await _wait(studio)
	var async_shot := _snapshot(studio) if studio.character != null else {}
	studio.leave()
	check("enter síncrono con el cuerpo nuevo", studio.enter(view) == OK)
	var gaps := _compare(_snapshot(studio), async_shot)
	print("  MEDIDA F46: cambiar el cuerpo a mitad, frente al síncrono: vértice %.9f m, articulación %.9f m" % gaps)
	check("cambiar el cuerpo a mitad pone el nuevo", gaps[0] <= MAX_VERTEX and gaps[1] <= MAX_BONE, str(gaps))
	studio.leave()
	view.set_values(start)
	await process_frame
	check("cambiar el cuerpo a mitad: sin nodos huérfanos nuevos", _orphans() == orphans, "%d" % (_orphans() - orphans))


## CYCLES entradas y salidas, la mitad a medias: sin hilos ni huérfanos.
func _check_cycles(view, studio) -> void:
	var orphans := _orphans()
	var fine := true
	for i in CYCLES:
		studio.enter_async(view)
		if i % 2 == 0:
			for f in i % 5 + 1:
				await process_frame
		else:
			await _wait(studio)
			fine = fine and studio.character != null
		studio.leave()
	await _wait(studio)
	print("  MEDIDA F46: %d entradas y salidas, huérfanos %d" % [CYCLES, _orphans() - orphans])
	check("%d entradas y salidas: entran las completas" % CYCLES, fine)
	check("%d entradas y salidas: sin hilo ni nodos huérfanos" % CYCLES, not studio.busy() and _orphans() == orphans)


## Cerrar la vista a mitad: stop() espera al hilo enseguida (tree_exiting) y no queda nada.
func _check_close(view, studio) -> void:
	studio.enter_async(view)
	await process_frame
	root.remove_child(view)
	check("cerrar la vista a mitad: sin hilo ni personaje", not studio.busy() and studio.character == null)
	for f in 3:
		await process_frame
	check("cerrar la vista a mitad: no entra después", studio.character == null)
	root.add_child(view)
	await process_frame


## Fotogramas y hueco mayor (ms) hasta que deja de trabajar.
func _wait(studio) -> Dictionary:
	var frames := 0
	var gap := 0
	var last := Time.get_ticks_msec()
	while studio.busy() and frames < 100000:
		await process_frame
		var now := Time.get_ticks_msec()
		gap = maxi(gap, now - last)
		last = now
		frames += 1
	return {"frames": frames, "gap": gap}


func _orphans() -> int:
	return Node.get_orphan_node_ids().size()


func _snapshot(studio) -> Dictionary:
	var shot := {"bones": PackedVector3Array()}
	for bone in studio.skeleton.get_bone_count():
		shot["bones"].append(studio.skeleton.get_bone_global_pose(bone).origin)
	for mesh: MeshInstance3D in studio.character.find_children("*", "MeshInstance3D", true, false):
		shot[mesh.name] = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return shot


## [vértice más lejos, articulación más lejos]; 1 m si no tienen lo mismo.
func _compare(a: Dictionary, b: Dictionary) -> Array:
	if a.is_empty() or a.keys() != b.keys():
		return [1.0, 1.0]
	var worst := [0.0, 0.0]
	for key: String in a:
		var x: PackedVector3Array = a[key]
		var y: PackedVector3Array = b[key]
		if x.size() != y.size():
			return [1.0, 1.0]
		var slot := 1 if key == "bones" else 0
		for i in x.size():
			worst[slot] = maxf(worst[slot], x[i].distance_to(y[i]))
	return worst
