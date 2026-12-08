extends SceneTree
# M12 (ficha ruta/pasos/M12_poses.md): biblioteca, espejo, mezcla, partes bloqueadas y gestos de mano en la pestaña
# Estudio (studio_panel.gd y el núcleo pose_tools.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path godot -s "$PWD/pruebas/godot/probar_poses_estudio.gd" 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en PoseTools.mirror_side, cambiar de lado sin reflejar -> falla «sube
# el derecho»; en PoseTools.blend, no recortar -> falla «fuera de rango sale recortada»; en PoseTools.merge, keep = false
# -> fallan los de bloqueo; en _CURLED, z positiva -> falla «puño hacia la palma»; en PoseFile.library, solo [builtin]
# -> falla «la biblioteca lista las del usuario».

const WorldPose := preload("res://addons/creador/world_pose.gd")
const PoseTools := preload("res://addons/creador/pose_tools.gd")
const PoseFile := preload("res://addons/creador/pose_file.gd")
const JointLimits := preload("res://addons/creador/joint_limits.gd")
const BUILTIN := ["brazos_abajo", "brazos_en_jarra", "saludo"]
const USER_POSE := "prueba_m12"
## Una pose v1 escrita a mano: el brazo izquierdo subido 60°.
const V1_TEXT := '{"formato": "gamemolde-pose", "version": 1, "especie": "humana", "cadera": [0, 0, 0], "huesos": {"LeftUpperArm": [0, 0, 0.5, 0.866025]}}'
const DEG_TOL := 0.01  # PROVISIONAL (M12): grados entre dos giros que deben ser el mismo
const JOINT_MAX := 0.0001  # PROVISIONAL (M12): metros entre articulaciones de la misma pose (como M11)
const MOVED_MIN := 0.05  # PROVISIONAL (M12): metros que se mueve una mano cuando la pose cambia de verdad
const CURL_MIN := 0.005  # PROVISIONAL (M12): metros que baja hacia la palma (−Y) la articulación del medio de cada dedo con el puño
const CHANGED_DEG := 1.0  # un giro que cambia de verdad, en grados

var failures := 0
var view
var panel
var skeleton: Skeleton3D


func _initialize() -> void:
	view = load("res://app/body_view.gd").new()
	root.add_child(view)
	await process_frame
	panel = load("res://app/studio_panel.gd").new()
	root.add_child(panel)
	panel.setup(view)
	check("carga la especie y entra en el estudio", view.error == "" and panel.studio.enter(view) == OK, view.error)
	if failures == 0:
		skeleton = panel.studio.skeleton
		DirAccess.make_dir_recursive_absolute(PoseFile.FOLDER)
		var file := FileAccess.open(PoseFile.path_for(USER_POSE), FileAccess.WRITE)
		file.store_string(V1_TEXT)
		file.close()
		panel.open()
		_check_library()
		_check_mirror()
		_check_blend()
		_check_locks()
		_check_gestures()
		panel.close()
	DirAccess.remove_absolute(PoseFile.path_for(USER_POSE))
	panel.free()
	view.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_library() -> void:
	var names: Array = panel.library.map(func(e: Dictionary) -> String: return e["name"])
	check("la biblioteca lista las de serie", BUILTIN.all(func(n: String) -> bool:
		return n in names and not panel.library[names.find(n)]["mine"]), str(names))
	check("la biblioteca lista las del usuario", USER_POSE in names and panel.library[names.find(USER_POSE)]["mine"], str(names))
	check("una fila por pose en la lista", panel.library_list.item_count == panel.library.size())
	check("una pose v1 escrita a mano abre", not PoseFile.from_text(V1_TEXT).is_empty())
	var worst := 0.0
	for name: String in BUILTIN:
		var pose := PoseFile.load_file("res://datos/poses/%s.json" % name)
		check("«%s» es v1 y abre" % name, pose.get("version") == 1 and not pose["huesos"].is_empty())
		var own := PoseTools.own_turns(skeleton, WorldPose.from_data(pose.get("huesos", {})))
		for bone: String in own:
			if view.joint_limits.has(bone):
				worst = maxf(worst, _deg(own[bone], JointLimits.clamp_turn(own[bone], view.joint_limits[bone])))
	print("  MEDIDA M12: las poses de serie salen de su rango %.4f° como mucho" % worst)
	check("las poses de serie están dentro de los límites", worst <= DEG_TOL, "%.4f°" % worst)
	panel.reset_pose()
	var head_y := _head("Head").y
	panel.library_list.item_clicked.emit(names.find("saludo"), Vector2.ZERO, MOUSE_BUTTON_LEFT)
	check("un toque en «saludo» la pone (mano derecha sobre la cabeza)", _head("RightHand").y > head_y,
		"%.3f > %.3f" % [_head("RightHand").y, head_y])
	panel.reset_pose()
	panel.library_list.item_clicked.emit(names.find(USER_POSE), Vector2.ZERO, MOUSE_BUTTON_LEFT)
	check("un toque en la del usuario (v1) la pone", _deg(_own()["LeftUpperArm"], Quaternion(Vector3.BACK, PI / 3)) <= DEG_TOL)


func _check_mirror() -> void:
	panel.reset_pose()
	var t_left := _head("LeftHand")
	_raise_left_arm()
	var left := _head("LeftHand")
	panel.mirror("Left")
	var right := _head("RightHand")
	var gap := right.distance_to(left * Vector3(-1, 1, 1))
	print("  MEDIDA M12: izquierda → derecha, mano derecha a %.7f m del reflejo de la izquierda" % gap)
	check("izquierda → derecha sube el derecho (como el reflejo del izquierdo)", gap <= JOINT_MAX and right.y > t_left.y
		+ MOVED_MIN, "%.7f m" % gap)
	check("izquierda → derecha deja el izquierdo", _head("LeftHand").distance_to(left) <= JOINT_MAX)
	panel.reset_pose()
	_raise_left_arm()
	panel.mirror("Right")
	check("derecha → izquierda (derecho en T) baja el izquierdo a la T", _head("LeftHand").distance_to(t_left) <= JOINT_MAX)
	panel.apply_entry(_index("saludo"))
	panel.set_gesture("point", "Right")
	var before := _heads()
	panel.mirror("all")
	var once := _gap(before, _heads())
	panel.mirror("all")
	var twice := _gap(before, _heads())
	print("  MEDIDA M12: espejo completo dos veces: %.7f m (una vez: %.3f m)" % [twice, once])
	check("espejo completo cambia la pose", once > MOVED_MIN, "%.3f m" % once)
	check("espejo completo dos veces = la pose original", twice <= JOINT_MAX, "%.7f m" % twice)


func _check_blend() -> void:
	var a := _file_own("brazos_abajo")
	var b := _file_own("saludo")
	var limits: Dictionary = view.joint_limits
	check("mezcla 0 = A", _worst(PoseTools.blend(a, b, 0.0, limits), a) <= DEG_TOL)
	check("mezcla 1 = B", _worst(PoseTools.blend(a, b, 1.0, limits), b) <= DEG_TOL)
	var half := PoseTools.blend(a, b, 0.5, limits)
	var between := true
	var inside := 0.0
	for bone: String in half:
		var ab := _deg(a[bone], b[bone])
		between = between and _deg(half[bone], a[bone]) <= ab + DEG_TOL and _deg(half[bone], b[bone]) <= ab + DEG_TOL
		if limits.has(bone):
			inside = maxf(inside, _deg(half[bone], JointLimits.clamp_turn(half[bone], limits[bone])))
	var arm: String = "RightUpperArm"
	check("mezcla 0,5 entre A y B", between and _deg(half[arm], a[arm]) > CHANGED_DEG and _deg(half[arm], b[arm]) > CHANGED_DEG)
	check("mezcla 0,5 dentro de los límites", inside <= DEG_TOL, "%.4f°" % inside)
	var wrong := a.duplicate()
	wrong["LeftLowerArm"] = JointLimits.compose(Vector3(0, 40, 0), JointLimits.dial_limit({}, "LeftLowerArm", false))
	var elbow: Vector3 = JointLimits.degrees(PoseTools.blend(a, wrong, 1.0, limits)["LeftLowerArm"], limits["LeftLowerArm"])
	check("una B fuera de rango (codo hacia atrás) sale recortada", elbow.y <= DEG_TOL, str(elbow))
	panel.blend_lists[0].select(_index("brazos_abajo"))
	panel.blend_lists[1].select(_index("saludo"))
	panel.apply_entry(_index("brazos_abajo"))
	var y_a := _head("RightHand").y
	panel.apply_entry(_index("saludo"))
	var y_b := _head("RightHand").y
	panel.blend_slider.value = 0.5
	var y_half := _head("RightHand").y
	check("el deslizador de mezcla pone una pose entre A y B", y_half > y_a + MOVED_MIN and y_half < y_b - MOVED_MIN,
		"%.3f < %.3f < %.3f" % [y_a, y_half, y_b])
	panel.blend_slider.value = 0.0
	check("el deslizador a 0 = A", absf(_head("RightHand").y - y_a) <= JOINT_MAX)


func _check_locks() -> void:
	panel.reset_pose()
	_raise_left_arm()
	panel.lock_boxes["left_arm"].button_pressed = true
	var arm := _zone(_own(), "left_arm")
	panel.apply_entry(_index("brazos_abajo"))
	check("con el brazo izquierdo bloqueado, poner una pose no lo cambia", _worst(_zone(_own(), "left_arm"), arm) <= DEG_TOL)
	check("... y el derecho sí cambia", _deg(_own()["RightUpperArm"], Quaternion.IDENTITY) > CHANGED_DEG)
	panel.mirror("Right")
	check("espejar no cambia la parte bloqueada", _worst(_zone(_own(), "left_arm"), arm) <= DEG_TOL)
	panel.blend_to(0.5)
	check("mezclar no cambia la parte bloqueada", _worst(_zone(_own(), "left_arm"), arm) <= DEG_TOL)
	panel.lock_boxes["left_hand"].button_pressed = true
	var hand := _zone(_own(), "left_hand")
	panel.set_gesture("fist", "Left")
	check("un gesto no cambia una mano bloqueada", _worst(_zone(_own(), "left_hand"), hand) <= DEG_TOL)
	for box: CheckBox in panel.lock_boxes.values():
		box.button_pressed = false


func _check_gestures() -> void:
	panel.reset_pose()
	var t := _heads()
	var worst_drop := INF
	for side: String in ["Left", "Right"]:
		var other := "Right" if side == "Left" else "Left"
		var other_hand := _zone(_own(), other.to_lower() + "_hand")
		panel.set_gesture("fist", side)
		for finger: String in PoseTools.FINGERS:  # la articulación del medio (en el pulgar, la última) baja a la palma
			var joint := side + finger + ("Distal" if finger == "Thumb" else "Intermediate")
			worst_drop = minf(worst_drop, t[_bone(joint)].y - _head(joint).y)
		check("un gesto no toca la otra mano (%s)" % side, _worst(_zone(_own(), other.to_lower() + "_hand"), other_hand) <= DEG_TOL)
		panel.set_gesture("point", side)
		check("señalar deja el índice recto y cierra el corazón (%s)" % side, _straight(side, "Index")
			and not _straight(side, "Middle"))
		panel.set_gesture("peace", side)
		check("paz deja índice y corazón rectos y cierra el anular (%s)" % side, _straight(side, "Index")
			and _straight(side, "Middle") and not _straight(side, "Ring"))
		panel.set_gesture("open", side)
	print("  MEDIDA M12: con el puño, el dedo que menos baja hacia la palma baja %.3f m" % worst_drop)
	check("puño: los 5 dedos van hacia la palma, en las dos manos", worst_drop >= CURL_MIN, "%.3f m" % worst_drop)
	var gap := _gap(t, _heads())
	check("abierta vuelve los dedos a la pose T", gap <= JOINT_MAX, "%.7f m" % gap)


## Un dedo recto: sus falanges media y distal sin doblar (la primera puede separarse, como en «paz»).
func _straight(side: String, finger: String) -> bool:
	var own := _own()
	return _deg(own[side + finger + "Intermediate"], Quaternion.IDENTITY) <= DEG_TOL \
		and _deg(own[side + finger + "Distal"], Quaternion.IDENTITY) <= DEG_TOL


func _raise_left_arm() -> void:
	panel.studio.set_own_degrees(_bone("LeftUpperArm"), Vector3(0, 0, 60))
	panel.studio.set_own_degrees(_bone("LeftLowerArm"), Vector3(0, -40, 0))


func _own() -> Dictionary:
	return PoseTools.own_turns(skeleton, WorldPose.all_deltas(skeleton))


func _file_own(name: String) -> Dictionary:
	return PoseTools.own_turns(skeleton, WorldPose.from_data(PoseFile.load_file("res://datos/poses/%s.json" % name)["huesos"]))


func _zone(own: Dictionary, zone: String) -> Dictionary:
	var result := {}
	for bone: String in own:
		if PoseTools.zone_of(bone) == zone:
			result[bone] = own[bone]
	return result


func _index(name: String) -> int:
	for i in panel.library.size():
		if panel.library[i]["name"] == name and not panel.library[i]["mine"]:
			return i
	return -1


func _bone(name: String) -> int:
	return skeleton.find_bone(name)


func _heads() -> PackedVector3Array:
	return panel.studio._posed_heads()


func _head(name: String) -> Vector3:
	return _heads()[_bone(name)]


func _deg(a: Quaternion, b: Quaternion) -> float:
	return rad_to_deg(WorldPose.angle_between(Basis(a), Basis(b)))


## El mayor ángulo entre los giros de dos poses (los huesos de b).
func _worst(a: Dictionary, b: Dictionary) -> float:
	var worst := 0.0
	for bone: String in b:
		worst = maxf(worst, _deg(a.get(bone, Quaternion.IDENTITY), b[bone]))
	return worst


func _gap(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst
