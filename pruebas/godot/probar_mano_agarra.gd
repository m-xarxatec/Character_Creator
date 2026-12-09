extends SceneTree
# M38 (ruta/pasos/M38_mano_agarra_sola.md): la mano agarra sola. Con una pieza en socket_hand_r o socket_hand_l, los
# dedos de esa mano se cierran con la postura de su «categoria» (agarres.json «manos»), en la vista y en el estudio.
# - Hacha en la derecha: sus dedos giran hacia la palma (postura «puno»); la izquierda sigue abierta.
# - Escudo en la izquierda: postura «asa»; ningún nudillo ni punta entra en la barra del asa (holgura medida).
# - Con una animación, la mano que agarra sigue cerrada; quitar la pieza abre solo esa mano.
# - El .glb exportado con la mano cerrada es igual, byte a byte, que con la mano abierta (sale en pose T).
# - Estudio: entra con la mano cerrada y la pose guardada no lleva esos dedos.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_mano_agarra.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en HandGrip.apply, sin la llamada a _curl de los dedos -> «hacha: dedos cerrados» y «estudio:
# dedos cerrados»; en BodyView.grip_hands, sin HandGrip.open -> «quitar el hacha abre la derecha».
# M38b: el hacha se cuelga girada (agarres.json «manos» → «giros» → «puno»): el mango pasa por dentro del puño y ningún
# nudillo ni punta entra en él. Sin el giro de socket_hand_r -> «hacha: los dedos no se meten en el mango».

const HandGrip := preload("res://../../godot/addons/creador/hand_grip.gd")
const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const AXE := "claude_objetos/hacha"
const SHIELD := "claude_escudos/escudo_redondo"
const CLOSED_DEG := 30.0  # PROVISIONAL (M38): giro mínimo de la falange intermedia de una mano que agarra (medido: 70–80°)
const OPEN_DEG := 0.1  # PROVISIONAL (M38): una mano vacía está en su reposo (medido: 0,04°, lo que ya separa el giro
# de pose inicial de la vista de su reposo)
const SHIELD_GAP_MM := 0.0  # PROVISIONAL (M38): holgura de nudillos y puntas a la barra del asa (medido: 6,5 mm;
# 3,5 en M38, con la punta estimada más larga)
const BAR := Vector3(0.065, 0.014, 0.010)  # semiejes de la barra del asa (assets_3d_codex/claude_escudos/generar_escudos.py)
const GRIP_HALF := 0.11  # medio largo del puño de cuero del hacha (assets_3d_codex/claude_objetos/generar_objetos.py)
const GRIP_RADIUS := 0.0195  # PROVISIONAL (M38b): radio del puño de cuero del hacha; los nudillos (centros de hueso) y las
# puntas quedan fuera (medido: 24,4 mm del eje)
const OUT_A := "user://prueba_mano_agarra_a.glb"
const OUT_B := "user://prueba_mano_agarra_b.glb"

var failures := 0


func _initialize() -> void:
	var main: Control = load(_app("main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("carga la especie", view.error == "", view.error)
	if failures == 0:
		await _check_view(view)
		await _check_animation(view)
		_check_glb(view)
		_check_studio(view)
	main.free()
	for path: String in [OUT_A, OUT_B]:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


static func _app(file: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../godot/app").path_join(file).simplify_path()


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Lo que menos gira, respecto a su reposo, una falange intermedia de esa mano (grados).
static func _least_turn(skeleton: Skeleton3D, side: String) -> float:
	var least := INF
	for finger: String in HandGrip.FINGERS:
		least = minf(least, _turn(skeleton, side + finger + "Intermediate"))
	return least


## Lo que más gira, respecto a su reposo, un hueso de dedo de esa mano (grados).
static func _most_turn(skeleton: Skeleton3D, side: String) -> float:
	var most := 0.0
	for name: String in HandGrip.bones(side):
		most = maxf(most, _turn(skeleton, name))
	return most


static func _turn(skeleton: Skeleton3D, name: String) -> float:
	var bone := skeleton.find_bone(name)
	var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	return rad_to_deg(rest.angle_to(skeleton.get_bone_pose_rotation(bone)))


## Hacia dónde mira la palma derecha en la pose de la vista (como HandGrip._palm, con la pose y no el reposo).
static func _posed_palm(skeleton: Skeleton3D) -> Vector3:
	var at := ["RightHand", "RightMiddleProximal", "RightIndexProximal", "RightLittleProximal"].map(
		func(n: String) -> Vector3: return skeleton.get_bone_global_pose(skeleton.find_bone(n)).origin)
	return -(at[1] - at[0]).cross(at[2] - at[3]).normalized()


## M38b: lo más cerca que llegan nudillos (también los de la palma) y puntas al eje del mango (+Y de la pieza colgada,
## con su sitio), a lo largo del puño de cuero.
static func _handle_gap(skeleton: Skeleton3D, holder: BoneAttachment3D) -> float:
	var socket := skeleton.get_bone_global_pose(skeleton.find_bone(holder.bone_name))
	var handle := socket * RigidPiece.get_place(holder).orthonormalized()
	var points := _joints(skeleton, "Right")
	for finger: String in HandGrip.FINGERS:
		points.append(skeleton.get_bone_global_pose(skeleton.find_bone("Right" + finger + "Proximal")).origin)
	var near := INF
	for point: Vector3 in points:
		var at: Vector3 = handle.affine_inverse() * point
		if absf(at.y) < GRIP_HALF:
			near = minf(near, Vector2(at.x, at.z).length())
	return near


## Nudillos y punta (estimada: la distal alargada un 70 %) de cada dedo, en el espacio del esqueleto.
static func _joints(skeleton: Skeleton3D, side: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for finger: String in HandGrip.FINGERS + ["Thumb"]:
		var distal := skeleton.find_bone(side + finger + "Distal")
		var middle := skeleton.get_bone_global_pose(skeleton.get_bone_parent(distal)).origin
		var tip := skeleton.get_bone_global_pose(distal).origin
		points.append_array([middle, tip, tip + (tip - middle) * 0.7])
	return points


func _check_view(view) -> void:
	var skeleton: Skeleton3D = view.species.skeleton
	var palm := _posed_palm(skeleton)
	var tips_before := _joints(skeleton, "Right")
	check("sin nada, las dos manos abiertas", view.grips.is_empty() and _most_turn(skeleton, "Right") < OPEN_DEG
		and _most_turn(skeleton, "Left") < OPEN_DEG, "%.3f° / %.3f°" % [_most_turn(skeleton, "Right"), _most_turn(skeleton, "Left")])
	check("se pone el hacha", view.set_piece(AXE.get_base_dir(), AXE.get_file(), true))
	await process_frame
	var turn := _least_turn(skeleton, "Right")
	print("  MEDIDA M38: hacha, falange intermedia que menos gira: %.1f°" % turn)
	check("hacha: postura «puno» en la derecha", view.grips == {"Right": "puno"}, str(view.grips))
	check("hacha: dedos cerrados (≥ %.0f°)" % CLOSED_DEG, turn >= CLOSED_DEG, "%.1f°" % turn)
	var tips_after := _joints(skeleton, "Right")
	var moves := range(4).map(func(f: int) -> float: return snappedf((tips_after[f * 3] - tips_before[f * 3]).dot(palm) * 1000.0, 0.1))
	check("hacha: los nudillos medios van hacia la palma", moves.all(func(mm: float) -> bool: return mm > 0.0), "mm: %s" % str(moves))
	var near := _handle_gap(skeleton, view.accessories[AXE])
	print("  MEDIDA M38b: hacha, nudillos y puntas al eje del mango: %.1f mm (radio del puño de cuero: %.1f mm)"
		% [near * 1000.0, GRIP_RADIUS * 1000.0])
	check("hacha: los dedos no se meten en el mango (≥ %.1f mm)" % (GRIP_RADIUS * 1000.0), near >= GRIP_RADIUS)
	check("hacha: la izquierda sigue abierta", _most_turn(skeleton, "Left") < OPEN_DEG)
	check("se pone el escudo", view.set_piece(SHIELD.get_base_dir(), SHIELD.get_file(), true))
	await process_frame
	check("escudo: postura «asa» en la izquierda", view.grips == {"Right": "puno", "Left": "asa"}, str(view.grips))
	check("escudo: dedos cerrados", _least_turn(skeleton, "Left") >= CLOSED_DEG, "%.1f°" % _least_turn(skeleton, "Left"))
	var socket := skeleton.get_bone_global_pose(skeleton.find_bone("socket_hand_l")).affine_inverse()
	var gap := INF
	for point: Vector3 in _joints(skeleton, "Left"):
		var at: Vector3 = (socket * point).abs()
		gap = minf(gap, (at - BAR).max(Vector3.ZERO).length() if not (at.x < BAR.x and at.y < BAR.y and at.z < BAR.z)
			else -1.0)
	print("  MEDIDA M38: escudo, holgura de los dedos a la barra del asa: %.1f mm" % (gap * 1000.0))
	check("escudo: los dedos no entran en el asa (> %.1f mm)" % SHIELD_GAP_MM, gap * 1000.0 > SHIELD_GAP_MM)
	view.set_piece(AXE.get_base_dir(), AXE.get_file(), false)
	await process_frame
	check("quitar el hacha abre la derecha", _most_turn(skeleton, "Right") < OPEN_DEG, "%.3f°" % _most_turn(skeleton, "Right"))
	check("y la izquierda sigue cerrada", view.grips == {"Left": "asa"} and _least_turn(skeleton, "Left") >= CLOSED_DEG)


## Con un clip, la mano que agarra sigue con su postura (la misma que sin clip).
func _check_animation(view) -> void:
	var skeleton: Skeleton3D = view.species.skeleton
	var still := _turn(skeleton, "LeftMiddleIntermediate")
	check("pone el clip «caminar»", view.set_animation("caminar"))
	for i in 5:
		await process_frame
	var walking := _turn(skeleton, "LeftMiddleIntermediate")
	check("caminando, la izquierda sigue con su postura", absf(walking - still) < 0.01, "%.3f° / %.3f°" % [walking, still])
	view.set_animation("")
	await process_frame


## El .glb sale igual con la mano cerrada que abierta: el agarre no toca el reposo (pose T).
func _check_glb(view) -> void:
	var skeleton: Skeleton3D = view.species.skeleton
	check("antes de exportar, la izquierda cerrada", _least_turn(skeleton, "Left") >= CLOSED_DEG)
	check("exporta con la mano cerrada", view.export_glb(OUT_A) == OK)
	HandGrip.open(skeleton, "Left")
	check("exporta con la mano abierta", view.export_glb(OUT_B) == OK)
	var a := FileAccess.get_file_as_bytes(OUT_A)
	var b := FileAccess.get_file_as_bytes(OUT_B)
	check(".glb igual con la mano cerrada que abierta", not a.is_empty() and a == b, "%d / %d bytes" % [a.size(), b.size()])
	HandGrip.apply(skeleton, view.grips)


func _check_studio(view) -> void:
	var studio = load(_app("studio_view.gd")).new()
	check("entra en el estudio", studio.enter(view) == OK)
	if studio.character == null:
		return
	var turn := _least_turn(studio.skeleton, "Left")
	check("estudio: dedos cerrados con el escudo", turn >= CLOSED_DEG, "%.1f°" % turn)
	check("estudio: la derecha abierta", _most_turn(studio.skeleton, "Right") < OPEN_DEG)
	studio.leave()
	var kept: Array = studio.pose["huesos"].keys().filter(func(n: String) -> bool: return n in HandGrip.bones("Left"))
	check("estudio: la pose guardada no lleva los dedos del agarre", kept.is_empty(), str(kept))
