extends SceneTree
# Paso F22: límites al posar (godot/addons/creador/joint_limits.gd y godot/datos/animaciones/limites.json). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_limites.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Sobre el vivo en pose T: comprueba en el esqueleto real hacia dónde va cada eje (los signos de la tabla), recorta
# giros sueltos, deja intactas la pose T y las poses fijas del 5.2, mide muñecas y codos en los clips (PoseRetarget.limits)
# antes y después y el coste por fotograma, y prueba la casilla «Límites» del editor.
# Que detecta el fallo: en limites.json, la muñeca con "z": [-70, 80] -> falla «muñeca flexionada 150° queda a 80°»;
# en JointLimits.apply, salir sin recortar -> fallan «… queda en su rango» de los clips y las muñecas; en PoseRetarget.apply,
# no recortar -> fallan los clips y «en el editor, Atacar…»; en BodyView.set_limits, no tocar retarget.limits -> falla
# «apagar la casilla quita el recorte».

const JointLimits := preload("res://../../godot/addons/creador/joint_limits.gd")
const LIMITS := "res://../../godot/datos/animaciones/limites.json"
const EXACT_DEG := 0.01  # PROVISIONAL: grados de error al recortar (medida real: ver MEDIDA)
const RANDOM_TURNS := 300
const CLIP_STEPS := 40
const WATCHED := ["LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm"]
const COST_MS := 1.0  # PROVISIONAL: lo que puede costar el recorte por fotograma (medida real: ver MEDIDA)

var failures := 0
var species
var updater
var animations
var skeleton: Skeleton3D
var limits: Dictionary
var reference: Array[Quaternion]
var t_rotations: Array[Quaternion] = []


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var addon := root_dir.path_join("godot/addons/creador")
	species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	skeleton = species.skeleton
	updater = load(addon.path_join("character_updater.gd")).new(species)
	animations = load(addon.path_join("animation_set.gd")).new()
	var error: String = animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json"))
	root.add_child(animations.scene)
	await process_frame
	limits = JointLimits.load_file(LIMITS)
	check("la tabla carga (muñecas, codos, rodillas, dedos)", ["LeftHand", "RightHand", "LeftLowerArm", "RightLowerLeg",
		"LeftIndexDistal"].all(func(b: String) -> bool: return limits.has(b)), str(limits.size()))
	check("cada hueso de la tabla existe en el esqueleto",
		limits.keys().all(func(b: String) -> bool: return skeleton.find_bone(b) >= 0))
	updater.update({}, true)
	reference = JointLimits.t_reference(skeleton, false)
	for bone in skeleton.get_bone_count():
		t_rotations.append(skeleton.get_bone_pose_rotation(bone))
	_check_axes()
	_check_clamp()
	_check_pose_t()
	if error == "":
		_check_static_poses()
		_check_clips()
	else:
		check("el juego de animaciones carga", false, error)
	animations.scene.free()
	species.scene.free()
	await _check_window(root_dir)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


# Los signos de limites.json, en el esqueleto real: girar un hueso (giro propio del lado izquierdo) y ver su hijo.
func _check_axes() -> void:
	for side: String in ["Left", "Right"]:
		var thumb_front := _at(side + "ThumbDistal").z - _at(side + "LittleProximal").z
		check("%s: pose T con la palma abajo (pulgar delante del meñique)" % side, thumb_front > 0.0, "%.1f mm" % (thumb_front * 1000))
		_check_move(side + "Hand", Vector3(0, 0, -30), side + "MiddleProximal", Vector3.DOWN, "muñeca z− = flexión (dedos hacia la palma)")
		_check_move(side + "Hand", Vector3(0, -15, 0), side + "MiddleProximal", Vector3.BACK, "muñeca y− = desviación radial (hacia el pulgar)")
		_check_move(side + "LowerArm", Vector3(0, -30, 0), side + "Hand", Vector3.BACK, "codo y− = flexión (antebrazo al frente)")
		_check_move(side + "UpperArm", Vector3(0, 0, 30), side + "LowerArm", Vector3.UP, "hombro z+ = subir")
		_check_move(side + "UpperLeg", Vector3(-30, 0, 0), side + "LowerLeg", Vector3.BACK, "cadera x− = flexión (muslo adelante)")
		_check_move(side + "LowerLeg", Vector3(30, 0, 0), side + "Foot", Vector3.FORWARD, "rodilla x+ = flexión (pie atrás)")
		_check_move(side + "Foot", Vector3(30, 0, 0), side + "Toes", Vector3.DOWN, "tobillo x+ = punta abajo")
		_check_move(side + "IndexProximal", Vector3(0, 0, -30), side + "IndexIntermediate", Vector3.DOWN, "nudillo z− = cerrar")
	_check_move("Spine", Vector3(20, 0, 0), "Neck", Vector3.BACK, "cintura x+ = inclinar adelante")
	_check_move("Neck", Vector3(20, 0, 0), "Head", Vector3.BACK, "cuello x+ = adelante")
	for bone: String in ["LeftHand", "LeftLowerArm", "LeftLowerLeg"]:  # para la ficha: el eje de flexión en el hueso
		var index := skeleton.find_bone(bone)
		var flexion: Vector3 = {"LeftHand": Vector3(0, 0, -1), "LeftLowerArm": Vector3(0, -1, 0), "LeftLowerLeg": Vector3(1, 0, 0)}[bone]
		print("  MEDIDA %s: eje de flexión en los ejes locales del hueso (vivo, MakeHuman) = %s" % [bone,
			(reference[index].inverse() * flexion).snapped(Vector3.ONE * 0.01)])


# Pone el giro propio `degrees` (lado izquierdo; el derecho en espejo) y mira que `child` se mueve hacia `towards`
# (en espejo para el derecho, como la tabla).
func _check_move(bone: String, degrees: Vector3, child: String, towards: Vector3, label: String) -> void:
	var before := _at(child)
	var turn := _turn(degrees)
	var mirrored := bone.begins_with("Right")
	_set_own(bone, Quaternion(turn.x, -turn.y, -turn.z, turn.w) if mirrored else turn)
	var moved := _at(child) - before
	_reset()
	var wanted := Vector3(-towards.x, towards.y, towards.z) if mirrored else towards
	var along := moved.normalized().dot(wanted)
	check("%s (%s)" % [label, bone], along > 0.5, "%.2f" % along)


func _check_clamp() -> void:
	var hand: Dictionary = limits["LeftHand"]
	var inside := _turn(Vector3(5, -10, 40))
	check("un giro dentro del rango no cambia", JointLimits.clamp_turn(inside, hand) == inside)
	# Muñeca flexionada 150°: se mide con la geometría (ángulo de los dedos con la mano en T), no con la tabla.
	for side: String in ["Left", "Right"]:
		var bone := side + "Hand"
		var turn := _turn(Vector3(0, 0, -150))
		if side == "Right":
			turn = Quaternion(turn.x, -turn.y, -turn.z, turn.w)
		var t_dir := (_at(side + "MiddleProximal") - _at(bone)).normalized()
		_set_own(bone, turn)
		JointLimits.apply(skeleton, reference, limits)
		var dir := (_at(side + "MiddleProximal") - _at(bone)).normalized()
		var angle := rad_to_deg(dir.angle_to(t_dir))
		_reset()
		check("%s: muñeca flexionada 150° queda a 80° (tope de flexión)" % side, absf(angle - 80.0) < 0.5 and dir.y < t_dir.y,
			"%.2f°" % angle)
	var knee: Dictionary = limits["LeftLowerLeg"]
	var hyper := JointLimits.degrees(JointLimits.clamp_turn(_turn(Vector3(-20, 0, 0)), knee), knee)
	check("la rodilla no se hiperextiende (−20° queda en 0°)", hyper.length() < EXACT_DEG, str(hyper))
	var deep := JointLimits.degrees(JointLimits.clamp_turn(_turn(Vector3(170, 0, 0)), knee), knee)
	check("rodilla doblada 170° queda en 140°", absf(deep.x - 140.0) < EXACT_DEG and Vector2(deep.y, deep.z).length() < EXACT_DEG, str(deep))
	var right_knee: Dictionary = limits["RightLowerLeg"]
	var right_hyper := JointLimits.degrees(JointLimits.clamp_turn(_turn(Vector3(-20, 0, 0)), right_knee), right_knee)
	check("la rodilla derecha tampoco se hiperextiende", right_hyper.length() < EXACT_DEG, str(right_hyper))
	_check_random()


# Giros al azar en todos los huesos con límite: el resultado queda en su rango y recortar dos veces da lo mismo.
func _check_random() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var worst_out := 0.0
	var worst_twice := 0.0
	for k in RANDOM_TURNS:
		var limit: Dictionary = limits[limits.keys()[k % limits.size()]]
		var turn := Quaternion(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
			rng.randf_range(0, PI))
		var once := JointLimits.clamp_turn(turn, limit)
		var twice := JointLimits.clamp_turn(once, limit)
		worst_out = maxf(worst_out, _outside(JointLimits.degrees(once, limit), limit))
		var gap := (JointLimits.degrees(twice, limit) - JointLimits.degrees(once, limit)).abs()  # angle_to pierde 0,04° en float
		worst_twice = maxf(worst_twice, maxf(gap.x, maxf(gap.y, gap.z)))
	print("  MEDIDA giros al azar: fuera de rango tras recortar %.5f°, recortar dos veces %.5f°" % [worst_out, worst_twice])
	check("giros al azar: quedan en su rango", worst_out < EXACT_DEG, "%.5f°" % worst_out)
	check("recortar dos veces da lo mismo", worst_twice < EXACT_DEG, "%.5f°" % worst_twice)


func _check_pose_t() -> void:
	JointLimits.apply(skeleton, reference, limits)
	var same := true
	for bone in skeleton.get_bone_count():
		same = same and skeleton.get_bone_pose_rotation(bone) == t_rotations[bone]
	check("la pose T queda intacta (bit a bit)", same)


func _check_static_poses() -> void:
	var static_pose: GDScript = load("res://../../godot/addons/creador/static_pose.gd")
	for pose: Dictionary in animations.poses:
		_reset()
		static_pose.apply(skeleton, pose["bones"], animations.hips, animations.feet)
		var free := _poses()
		_reset()
		static_pose.apply(skeleton, pose["bones"], animations.hips, animations.feet, limits)
		check("la pose fija «%s» (5.2) está dentro: con límites queda igual" % pose["id"], _poses() == free)
	_reset()
	static_pose.apply(skeleton, {"LeftHand": [0, 0, -150]}, animations.hips, animations.feet, limits)
	var bent := _own_degrees("LeftHand").z
	check("StaticPose con límites: muñeca a −150° queda en −80°", absf(bent + 80.0) < EXACT_DEG, "%.3f°" % bent)
	_reset()


# Cada clip por PoseRetarget en CLIP_STEPS instantes, sin límites y con ellos (retarget.limits): muñecas y codos antes y
# después; con los límites quitados ({}), lo mismo que sin ellos, bit a bit. Y el coste del recorte por fotograma.
func _check_clips() -> void:
	var script: GDScript = load("res://../../godot/addons/creador/pose_retarget.gd")
	var free = script.new(animations.skeleton, skeleton, animations.bones, animations.hips)
	var limited = script.new(animations.skeleton, skeleton, animations.bones, animations.hips)
	free.capture()
	limited.capture()
	limited.limits = limits
	var cost_us := 0
	var frames := 0
	var off_same := true
	for clip: Dictionary in animations.clips:
		animations.play(clip["id"])
		var before := {}
		var after := {}
		var worst_after := 0.0
		for k in CLIP_STEPS:
			animations.seek(animations.length() * k / CLIP_STEPS)
			free.apply()
			_widen(before, WATCHED)
			var plain := _poses()
			var started := Time.get_ticks_usec()
			JointLimits.apply(skeleton, free.limits_ref, limits)
			cost_us += Time.get_ticks_usec() - started
			frames += 1
			limited.apply()
			_widen(after, WATCHED)
			for bone: String in limits:
				worst_after = maxf(worst_after, _outside(_own_degrees(bone), limits[bone]))
			limited.limits = {}
			limited.apply()
			off_same = off_same and _poses() == plain
			limited.limits = limits
		for bone: String in WATCHED:
			print("  MEDIDA %s, %s (z / y / x, grados, lado izquierdo): antes %s · después %s" % [
				clip["id"], bone, _ranges(before[bone]), _ranges(after[bone])])
		check("%s: con límites, cada articulación queda en su rango en los %d instantes" % [clip["id"], CLIP_STEPS],
			worst_after < EXACT_DEG, "%.5f°" % worst_after)
	var cost_ms := cost_us / 1000.0 / maxi(frames, 1)
	print("  MEDIDA coste del recorte por fotograma: %.3f ms (media de %d)" % [cost_ms, frames])
	check("con los límites quitados, los clips quedan como sin ellos (bit a bit)", off_same)
	check("el recorte cuesta menos de %s ms por fotograma" % COST_MS, cost_ms < COST_MS, "%.3f ms" % cost_ms)
	_reset()


func _poses() -> Array:
	var out := []
	for bone in skeleton.get_bone_count():
		out.append([skeleton.get_bone_pose_rotation(bone), skeleton.get_bone_pose_position(bone)])
	return out


# El editor (main.gd): la casilla «Límites» empieza encendida; con ella la muñeca de Atacar queda en su rango y apagada
# vuelve a salirse; las poses fijas también reciben los límites.
func _check_window(root_dir: String) -> void:
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var bar = main.body_actions
	check("la casilla «Límites» existe y empieza encendida", bar.limits_check != null and bar.limits_check.button_pressed
		and not bar.limits_check.disabled and view.limits_on)
	if view.animations != null and bar.limits_check != null:
		view.set_animation("atacar")
		var on := _worst_ulnar(view)
		bar.limits_check.button_pressed = false  # como un clic: llama a set_limits(false)
		var off := _worst_ulnar(view)
		print("  MEDIDA editor, Atacar, mano derecha hacia el meñique: con límites %.1f°, sin ellos %.1f°" % [on, off])
		check("en el editor, Atacar con límites deja la muñeca en su rango", on <= 30.0 + EXACT_DEG, "%.2f°" % on)
		check("apagar la casilla quita el recorte", not view.limits_on and off > 60.0, "%.2f°" % off)
		bar.limits_check.button_pressed = true
		view.set_animation("sentadilla")
		check("las poses fijas reciben los límites (no el rango de movimiento)", view.pose_limits() == view.joint_limits
			and not view.joint_limits.is_empty())
		view.set_animation("")
	main.free()


func _worst_ulnar(view) -> float:
	var worst := -INF
	var skeleton: Skeleton3D = view.species.skeleton
	var bone := skeleton.find_bone("RightHand")
	var parent := skeleton.get_bone_parent(bone)
	for k in CLIP_STEPS:
		view.animations.seek(view.animations.length() * k / CLIP_STEPS)
		view.retarget.apply()
		var ref: Array[Quaternion] = view.retarget.limits_ref
		var own: Quaternion = ref[parent] * skeleton.get_bone_pose_rotation(bone) * ref[bone].inverse()
		worst = maxf(worst, JointLimits.degrees(own, limits["RightHand"]).y)
	return worst


# Amplía el [mín, máx] por eje del giro propio de cada hueso (en grados, convención del lado izquierdo).
func _widen(ranges: Dictionary, bones: Array) -> void:
	for bone: String in bones:
		var angles := _own_degrees(bone)
		if not ranges.has(bone):
			ranges[bone] = [angles, angles]
		ranges[bone] = [ranges[bone][0].min(angles), ranges[bone][1].max(angles)]


func _ranges(pair: Array) -> String:
	var low: Vector3 = pair[0]
	var high: Vector3 = pair[1]
	return "z [%.0f, %.0f] y [%.0f, %.0f] x [%.0f, %.0f]" % [low.z, high.z, low.y, high.y, low.x, high.x]


func _outside(angles: Vector3, limit: Dictionary) -> float:
	var worst := 0.0
	for i in 3:
		var bounds: Array = limit["xyz"[i]]
		worst = maxf(worst, maxf(bounds[0] - angles[i], angles[i] - bounds[1]))
	return worst


func _own_degrees(bone: String) -> Vector3:
	var index := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_parent(index)
	var own := reference[parent] * skeleton.get_bone_pose_rotation(index) * reference[index].inverse()
	return JointLimits.degrees(own, limits[bone])


func _set_own(bone: String, own: Quaternion) -> void:
	var index := skeleton.find_bone(bone)
	var parent_ref := reference[skeleton.get_bone_parent(index)]
	skeleton.set_bone_pose_rotation(index, parent_ref.inverse() * own * reference[index])


# Giro con ese vector de giro (eje × ángulo, en grados): una sola componente = un giro sobre ese eje.
func _turn(degrees: Vector3) -> Quaternion:
	return Quaternion.IDENTITY if degrees == Vector3.ZERO else Quaternion(degrees.normalized(), deg_to_rad(degrees.length()))


func _reset() -> void:
	updater.update({}, true)


func _rotations() -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		out.append(skeleton.get_bone_pose_rotation(bone))
	return out


# Posición del hueso encadenando la pose (get_bone_global_pose puede ir un cambio por detrás).
func _at(bone: String) -> Vector3:
	var index := skeleton.find_bone(bone)
	var transform := Transform3D.IDENTITY
	while index >= 0:
		transform = skeleton.get_bone_pose(index) * transform
		index = skeleton.get_bone_parent(index)
	return transform.origin
