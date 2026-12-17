extends SceneTree
# D10 (ficha ruta/pasos/D10_posar_arrastrando.md): posar arrastrando manos y pies. D10a: LimbIK (núcleo) en el
# horneado del Estudio, cuerpo neutro y con brazos y piernas largos (y una pierna distinta, D14). D10b: círculos y
# arrastre en el Estudio (studio_view.gd), con y sin espejo, y en el panel (studio_panel.gd) con eventos de ratón y una
# parte bloqueada. D10c: mover por un eje y girar el extremo (gizmo), elegir y quitar el gizmo desde el panel, y el
# gizmo con la vista en espejo. Con el editor de verdad (main.gd, interfaz B): en la herramienta «Pose» el panel vive en
# el almacén oculto y aun así hay círculos, arrastrar mueve la mano y sale el gizmo. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path godot -s ../pruebas/godot/probar_posar_arrastrando.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: sin el paso keep_end de LimbIK.reach -> falla «la mano no gira»; con el lado del codo cambiado
# de signo (_bend_side) -> falla «se dobla del mismo lado»; sin el espejo en StudioView.drag_end -> falla «con espejo»;
# sin mirar locked() en StudioPanel._drag_handle -> falla «bloqueado no se mueve»; sin _unmirrored en TransformGizmo ->
# falla «gizmo con espejo»; turn_end sin parent_turn.inverse() -> falla «girar la mano»; con is_visible_in_tree() en
# StudioPanel._active (como antes del arreglo) -> fallan las del editor.

const LimbIK := preload("res://addons/creador/limb_ik.gd")
const REACH_MM := 1.0  # PROVISIONAL: el extremo, del punto pedido (a su alcance)
const STRETCH_MM := 2.0  # PROVISIONAL: estirado del todo, de l1 + l2 (FULL_STRETCH deja ~1 mm en la pierna)
const SAME_DEG := 0.01  # giros que no deben cambiar
const PIXEL_MAX := 1.0  # el extremo arrastrado, del píxel pedido
const MOVED_MIN := 0.05  # metros que se mueve la mano arrastrada por el panel (la prueba no es vacía)
const ENDS := ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]
## Direcciones (espacio del esqueleto) y fracción del alcance para los objetivos.
const AIMS := [[Vector3(0, -1, 0.3), 0.6], [Vector3(0.3, 1, 0.5), 0.8], [Vector3(0, 0, 1), 0.95],
	[Vector3(1, -0.5, 0), 0.7], [Vector3(-0.2, -1, -0.4), 0.9], [Vector3(0.5, 0.2, 1), 0.5]]
const LONG := {"arm_bone_length_l": 1.0, "arm_bone_length_r": 1.0, "leg_bone_length_l": 1.0, "leg_bone_length_r": 0.8}

var failures := 0


func _initialize() -> void:
	var view: SubViewportContainer = load("res://app/body_view.gd").new()
	root.add_child(view)
	await process_frame
	var studio = load("res://app/studio_view.gd").new()
	check("carga la especie y entra en el Estudio", view.error == "" and studio.enter(view) == OK, view.error)
	if failures == 0:
		_check_core(studio.skeleton, "neutro")
		_check_studio(view, studio)
		studio.leave()
		await _check_panel(view)
		var values: Dictionary = view.values.duplicate()
		values.merge(LONG, true)
		check("pone huesos largos", view.set_values(values).is_empty())
		studio.reset_pose()
		check("entra con huesos largos", studio.enter(view) == OK)
		if studio.character != null:
			_check_core(studio.skeleton, "largos")
			studio.leave()
		view.free()
		await _check_editor()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures > 0 else 0)


## D10b: los círculos y el arrastre de la vista del Estudio, con los límites apagados (precisión) y con espejo.
func _check_studio(view, studio) -> void:
	view.size = Vector2(1280, 720)
	view.limits_on = false
	studio.reset_pose()
	var all: Dictionary = studio.handles()
	check("Estudio: un círculo por mano y pie", all.size() == 4, "%d" % all.size())
	var hand: int = studio.skeleton.find_bone("RightHand")
	check("Estudio: tocar el círculo de la mano la elige", all.has(hand) and studio.pick_handle(all[hand]) == hand)
	check("Estudio: lejos de los círculos, ninguno", studio.pick_handle(Vector2(-200, -200)) == -1)
	for mirrored: bool in [false, true]:
		view.set_mirror(mirrored)
		studio.reset_pose()
		var camera: Camera3D = view.camera
		var start: Vector3 = studio.skeleton.global_transform * LimbIK.posed_globals(studio.skeleton)[hand].origin
		var wanted := start - camera.global_basis.y * 0.25 + camera.global_basis.x * 0.1
		var pixel: Vector2 = studio._on_screen(wanted)
		studio.begin_drag(hand)
		studio.drag_end(hand, pixel, true)
		var now: Vector3 = studio.skeleton.global_transform * LimbIK.posed_globals(studio.skeleton)[hand].origin
		var off: float = studio._on_screen(now).distance_to(pixel)
		check("Estudio: la mano cae bajo el cursor%s (≤ %.0f px)" % [" con espejo" if mirrored else "", PIXEL_MAX],
			off <= PIXEL_MAX and now.distance_to(start) > MOVED_MIN, "%.3f px, %.3f m" % [off, now.distance_to(start)])
	view.set_mirror(false)
	_check_axes(studio, hand)
	view.limits_on = true
	studio.reset_pose()


## D10c: mover por cada eje del gizmo (ejes del personaje) y girar solo la mano.
func _check_axes(studio, hand: int) -> void:
	var frame: Transform3D = studio.end_frame(hand)
	var names := ["X (a su lado)", "Y (arriba)", "Z (al frente)"]
	for i in 3:
		studio.reset_pose()
		_bend(studio.skeleton, hand)
		var axis: Vector3 = frame.basis[i].normalized()
		var start := _world_of(studio, hand)
		studio.move_end(hand, axis, 0.05)
		var step := _world_of(studio, hand) - start
		var along := step.dot(axis)
		var aside := (step - axis * along).length()
		check("Gizmo: mover por %s" % names[i], absf(along - 0.05) * 1000.0 <= REACH_MM and aside * 1000.0 <= REACH_MM,
			"%.4f m, %.4f mm de lado" % [along, aside * 1000.0])
	studio.reset_pose()
	var start := _world_of(studio, hand)
	var before := _global_turn(studio.skeleton, hand)
	studio.turn_end(hand, Vector3.UP, 0.3)
	var turned := _degrees(before, _global_turn(studio.skeleton, hand))
	var axis_kept := (_global_turn(studio.skeleton, hand) * before.inverse()).get_axis()
	check("Gizmo: girar la mano 0,3 rad sin moverla", absf(turned - rad_to_deg(0.3)) <= SAME_DEG
		and absf(absf(axis_kept.dot(studio.skeleton.global_basis.inverse() * Vector3.UP)) - 1.0) < 1e-4
		and _world_of(studio, hand).distance_to(start) < 1e-6, "%.4f°" % turned)


## El brazo doblado, con la mano al 75 % del hombro y algo abajo y delante: a su alcance por todos los ejes.
func _bend(skeleton: Skeleton3D, hand: int) -> void:
	var g := LimbIK.posed_globals(skeleton)
	var shoulder := g[LimbIK.chain(skeleton, hand)[0]].origin
	LimbIK.reach(skeleton, hand, shoulder + (g[hand].origin - shoulder) * 0.75 + Vector3(0, -0.1, 0.05))


func _world_of(studio, bone: int) -> Vector3:
	return studio.skeleton.global_transform * LimbIK.posed_globals(studio.skeleton)[bone].origin


## D10b: el panel con eventos de ratón: arrastrar el círculo mueve la mano; con «Brazo derecho» bloqueado, no.
func _check_panel(view) -> void:
	var panel = load("res://app/studio_panel.gd").new()
	root.add_child(panel)
	panel.setup(view)
	panel.open()
	await panel.studio.entered
	var studio = panel.studio
	studio.reset_pose()
	var hand: int = studio.skeleton.find_bone("RightHand")
	for locked: bool in [false, true]:
		panel.lock_boxes["right_arm"].button_pressed = locked
		studio.reset_pose()
		var start: Vector3 = LimbIK.posed_globals(studio.skeleton)[hand].origin
		var at: Vector2 = studio.handles()[hand]
		_mouse(panel, at, true)
		_move(panel, at + Vector2(30, 60))
		_move(panel, at + Vector2(60, 120))
		_mouse(panel, at + Vector2(60, 120), false)
		var moved: float = LimbIK.posed_globals(studio.skeleton)[hand].origin.distance_to(start)
		if locked:
			check("Panel: bloqueado no se mueve", moved < 0.0001, "%.4f m" % moved)
		else:
			check("Panel: arrastrar el círculo mueve la mano", moved > MOVED_MIN and panel.dragging == -1, "%.4f m" % moved)
			check("Panel: la mano queda elegida con el gizmo", panel.chosen_end == hand and panel.gizmo.visible)
	panel.lock_boxes["right_arm"].button_pressed = false
	await _check_panel_gizmo(view, panel, hand)
	panel.close()
	panel.free()


## D10c: arrastrar la flecha del gizmo (como llega en la ventana: primero la vista, luego el gizmo) mueve la mano por ese
## eje, también con espejo; un toque fuera del personaje quita el gizmo.
func _check_panel_gizmo(view, panel, hand: int) -> void:
	var studio = panel.studio
	view.limits_on = false
	for mirrored: bool in [false, true]:
		view.set_mirror(mirrored)
		studio.reset_pose()
		_bend(studio.skeleton, hand)
		panel.choose_end(hand)
		panel.set_gizmo_mode(0)  # TransformGizmo.Mode.MOVE
		var camera: Camera3D = view.camera
		var frame: Transform3D = studio.end_frame(hand)
		var tip: Vector2 = studio._on_screen(frame.origin + frame.basis.y.normalized() * panel.gizmo._length(camera) * 0.9)
		var start := _world_of(studio, hand)
		check("Gizmo%s: la flecha verde bajo el ratón" % [" con espejo" if mirrored else ""],
			panel.gizmo.handle_at(tip) == 1, "%d" % panel.gizmo.handle_at(tip))
		_both(panel, _button(tip, true))
		_both(panel, _motion(tip + Vector2(0, -40)))
		_both(panel, _button(tip + Vector2(0, -40), false))
		var step := _world_of(studio, hand) - start
		var up: Vector3 = frame.basis.y.normalized()
		check("Gizmo%s: arrastrar la flecha verde sube la mano" % [" con espejo" if mirrored else ""],
			step.dot(up) > 0.02 and (step - up * step.dot(up)).length() < 0.001 and panel.chosen_end == hand,
			"%.4f m" % step.dot(up))
	view.set_mirror(false)
	view.limits_on = true
	_mouse(panel, Vector2(3, 3), true)
	_mouse(panel, Vector2(3, 3), false)
	check("Panel: un toque fuera quita el gizmo", panel.chosen_end == -1 and not panel.gizmo.visible)


func _both(panel, event: InputEvent) -> void:
	panel._on_view_input(event)
	panel.gizmo._unhandled_input(event)


func _button(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	return event


func _motion(at: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	return event


## El editor de verdad: herramienta «Pose» (el panel en el almacén oculto, IB.3): círculos, arrastre y gizmo.
func _check_editor() -> void:
	var main: Control = load("res://app/main.gd").new()
	root.add_child(main)
	await process_frame
	var panel = main.studio_panel
	main.select_tool("pose")
	if not panel.is_open():
		await panel.studio.entered
	var studio = panel.studio
	check("Editor: el panel del Estudio está en el almacén oculto", not panel.is_visible_in_tree())
	studio.reset_pose()
	var hand: int = studio.skeleton.find_bone("RightHand")
	var handles: Dictionary = studio.handles()
	check("Editor: en «Pose» hay círculos en manos y pies", handles.has(hand) and panel._active(), "%d" % handles.size())
	if handles.has(hand):
		var start: Vector3 = LimbIK.posed_globals(studio.skeleton)[hand].origin
		var at: Vector2 = handles[hand]
		_mouse(panel, at, true)
		_move(panel, at + Vector2(30, 60))
		_move(panel, at + Vector2(60, 120))
		_mouse(panel, at + Vector2(60, 120), false)
		var moved: float = LimbIK.posed_globals(studio.skeleton)[hand].origin.distance_to(start)
		check("Editor: arrastrar el círculo mueve la mano", moved > MOVED_MIN, "%.4f m" % moved)
		panel._place_gizmo()
		check("Editor: la mano queda elegida con el gizmo", panel.chosen_end == hand and panel.gizmo != null
			and panel.gizmo.visible)
	main.select_tool("cuerpo")
	check("Editor: al salir de «Pose» no quedan círculos", not panel._active())
	main.free()


func _mouse(panel, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	panel._on_view_input(event)


func _move(panel, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	panel._on_view_input(event)


func _check_core(skeleton: Skeleton3D, body: String) -> void:
	var rest := _local_turns(skeleton)
	for name: String in ENDS:
		var end := skeleton.find_bone(name)
		var bones := LimbIK.chain(skeleton, end)
		check("%s %s: cadena de tres huesos" % [body, name], bones.size() == 3)
		if bones.size() != 3:
			continue
		_check_reach(skeleton, bones, "%s %s" % [body, name])
		_check_far(skeleton, bones, "%s %s" % [body, name])
		_check_side_and_turns(skeleton, bones, "%s %s" % [body, name])
		_put(skeleton, rest)
	check("%s: la mano izquierda no es un pie ni el pecho tiene cadena" % body,
		LimbIK.chain(skeleton, skeleton.find_bone("Chest")).is_empty())


## A su alcance: el extremo llega al punto (con keep_end y sin él).
func _check_reach(skeleton: Skeleton3D, bones: PackedInt32Array, label: String) -> void:
	var rest := _local_turns(skeleton)
	var worst := 0.0
	for keep: bool in [true, false]:
		for aim: Array in AIMS:
			_put(skeleton, rest)
			var g := LimbIK.posed_globals(skeleton)
			var a := g[bones[0]].origin
			var span := a.distance_to(g[bones[1]].origin) + g[bones[1]].origin.distance_to(g[bones[2]].origin)
			var target: Vector3 = a + (aim[0] as Vector3).normalized() * span * float(aim[1])
			LimbIK.reach(skeleton, bones[2], target, keep)
			worst = maxf(worst, LimbIK.posed_globals(skeleton)[bones[2]].origin.distance_to(target))
	print("MEDIDA %s llega: %.4f mm" % [label, worst * 1000.0])
	check("%s: llega al punto (≤ %.1f mm)" % [label, REACH_MM], worst * 1000.0 <= REACH_MM, "%.4f mm" % (worst * 1000.0))
	_put(skeleton, rest)


## Fuera de su alcance: estirado hacia el punto, sin pasarse.
func _check_far(skeleton: Skeleton3D, bones: PackedInt32Array, label: String) -> void:
	var rest := _local_turns(skeleton)
	var g := LimbIK.posed_globals(skeleton)
	var a := g[bones[0]].origin
	var span := a.distance_to(g[bones[1]].origin) + g[bones[1]].origin.distance_to(g[bones[2]].origin)
	var direction := Vector3(0.2, -0.3, 1).normalized()
	LimbIK.reach(skeleton, bones[2], a + direction * span * 2.0)
	var c := LimbIK.posed_globals(skeleton)[bones[2]].origin
	var off_line := (c - a).cross(direction).length()
	var short := span - a.distance_to(c)
	check("%s: lejos, en la recta hacia el punto" % label, off_line * 1000.0 <= REACH_MM, "%.4f mm" % (off_line * 1000.0))
	check("%s: lejos, estirado sin pasarse" % label, short >= 0.0 and short * 1000.0 <= STRETCH_MM, "%.4f mm" % (short * 1000.0))
	_put(skeleton, rest)


## Desde la pose T: el codo atrás (la rodilla delante); un segundo arrastre se dobla del mismo lado; la mano conserva su
## giro en el mundo; los demás huesos no cambian; sin keep_end, la mano conserva su giro respecto al antebrazo.
func _check_side_and_turns(skeleton: Skeleton3D, bones: PackedInt32Array, label: String) -> void:
	var before := _local_turns(skeleton)
	var g := LimbIK.posed_globals(skeleton)
	var a := g[bones[0]].origin
	var span := a.distance_to(g[bones[1]].origin) + g[bones[1]].origin.distance_to(g[bones[2]].origin)
	var end_turn := _global_turn(skeleton, bones[2])
	LimbIK.reach(skeleton, bones[2], a + Vector3(0.1, -0.6, 0.6).normalized() * span * 0.7)
	var side := _side(skeleton, bones)
	var wanted := Vector3.BACK if skeleton.get_bone_name(bones[2]).ends_with("Foot") else Vector3.FORWARD
	check("%s: desde la T, se dobla hacia %s" % [label, "delante" if wanted == Vector3.BACK else "atrás"],
		side.dot(wanted) > 0.5, "%.3f" % side.dot(wanted))
	check("%s: la mano no gira (keep_end)" % label, _degrees(end_turn, _global_turn(skeleton, bones[2])) <= SAME_DEG,
		"%.4f°" % _degrees(end_turn, _global_turn(skeleton, bones[2])))
	LimbIK.reach(skeleton, bones[2], a + Vector3(-0.3, -0.2, 0.5).normalized() * span * 0.6)
	check("%s: se dobla del mismo lado" % label, _side(skeleton, bones).dot(side) > 0.0, "%.3f" % _side(skeleton, bones).dot(side))
	var after := _local_turns(skeleton)
	var others := 0
	for bone in skeleton.get_bone_count():
		if not bone in bones and _degrees(before[bone], after[bone]) > SAME_DEG:
			others += 1
	check("%s: los demás huesos no cambian" % label, others == 0, "%d" % others)
	var local_end := skeleton.get_bone_pose_rotation(bones[2])
	LimbIK.reach(skeleton, bones[2], a + Vector3(0.2, -0.8, 0.2).normalized() * span * 0.75, false)
	check("%s: sin keep_end, la mano sigue al antebrazo" % label,
		_degrees(local_end, skeleton.get_bone_pose_rotation(bones[2])) <= SAME_DEG)


## Lado hacia el que se dobla el codo: la parte de (codo − hombro) perpendicular a (mano − hombro).
func _side(skeleton: Skeleton3D, bones: PackedInt32Array) -> Vector3:
	var g := LimbIK.posed_globals(skeleton)
	var a := g[bones[0]].origin
	var line := (g[bones[2]].origin - a).normalized()
	var bend := g[bones[1]].origin - a
	return (bend - line * bend.dot(line)).normalized()


func _global_turn(skeleton: Skeleton3D, bone: int) -> Quaternion:
	var turn := Quaternion.IDENTITY
	while bone >= 0:
		turn = skeleton.get_bone_pose_rotation(bone) * turn
		bone = skeleton.get_bone_parent(bone)
	return turn


func _local_turns(skeleton: Skeleton3D) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		turns.append(skeleton.get_bone_pose_rotation(bone))
	return turns


func _put(skeleton: Skeleton3D, turns: Array[Quaternion]) -> void:
	for bone in turns.size():
		skeleton.set_bone_pose_rotation(bone, turns[bone])


func _degrees(a: Quaternion, b: Quaternion) -> float:
	return rad_to_deg(a.normalized().angle_to(b.normalized()))


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
