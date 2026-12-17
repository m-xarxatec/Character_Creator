extends RefCounted
# D10a (ficha ruta/pasos/D10_posar_arrastrando.md): cinemática inversa de dos huesos para posar arrastrando manos y
# pies. Solo gira el hueso superior, el inferior y (con keep_end) el extremo; la cadera y el resto no se mueven, así que
# la pose se guarda como siempre (solo giros). Todo en el espacio del esqueleto; posiciones encadenadas desde la pose
# (no get_bone_global_pose: trampa de 10.3). El personaje mira a +Z.
# Uso:
#   var end := skeleton.find_bone("RightHand")
#   var missing := LimbIK.reach(skeleton, end, Vector3(0.4, 1.2, 0.3))   # metros que faltan (0 si llega)
#   LimbIK.reach(skeleton, end, punto, false)   # la mano gira con el antebrazo (por defecto conserva su giro)
#   LimbIK.turn_end(skeleton, end, Vector3.UP, 0.3)   # D10c: gira solo el extremo (eje del esqueleto, radianes)

## Extremo → [superior, inferior].
const ENDS := {"LeftHand": ["LeftUpperArm", "LeftLowerArm"], "RightHand": ["RightUpperArm", "RightLowerArm"],
	"LeftFoot": ["LeftUpperLeg", "LeftLowerLeg"], "RightFoot": ["RightUpperLeg", "RightLowerLeg"]}
const MIN_BEND := 0.001  # metros: con menos, el miembro está recto y se dobla hacia el lado por defecto
const FULL_STRETCH := 0.999  # el miembro estirado del todo no salta (el codo no queda a 0°)


## [superior, inferior, extremo] o vacío si el hueso no es una mano o un pie de la cadena esperada.
static func chain(skeleton: Skeleton3D, end: int) -> PackedInt32Array:
	if end < 0 or not ENDS.has(skeleton.get_bone_name(end)):
		return PackedInt32Array()
	var names: Array = ENDS[skeleton.get_bone_name(end)]
	var upper := skeleton.find_bone(names[0])
	var lower := skeleton.find_bone(names[1])
	if upper < 0 or lower < 0 or skeleton.get_bone_parent(end) != lower or skeleton.get_bone_parent(lower) != upper:
		return PackedInt32Array()
	return PackedInt32Array([upper, lower, end])


## Transformaciones de cada hueso en el espacio del esqueleto, encadenadas desde la pose.
static func posed_globals(skeleton: Skeleton3D) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():  # el padre siempre va antes que el hijo
		var parent := skeleton.get_bone_parent(bone)
		globals.append(skeleton.get_bone_pose(bone) if parent < 0 else globals[parent] * skeleton.get_bone_pose(bone))
	return globals


## Lleva el extremo (mano o pie) hacia target (espacio del esqueleto). Devuelve los metros que faltan.
static func reach(skeleton: Skeleton3D, end: int, target: Vector3, keep_end := true) -> float:
	var bones := chain(skeleton, end)
	if bones.is_empty():
		return INF
	var globals := posed_globals(skeleton)
	var turns := _global_turns(skeleton)
	var a := globals[bones[0]].origin
	var b := globals[bones[1]].origin
	var c := globals[bones[2]].origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var to_target := target - a
	var d := clampf(to_target.length(), absf(l1 - l2) + MIN_BEND, (l1 + l2) * FULL_STRETCH)
	var u := to_target.normalized() if to_target.length() > MIN_BEND else (c - a).normalized()
	var p := _bend_side(skeleton, bones[2], a, b, c, u)
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var elbow := a + u * l1 * cos_a + p * l1 * sqrt(1.0 - cos_a * cos_a)
	var hand := a + u * d
	var first := _arc(b - a, elbow - a)
	var second := _arc(a + first * (c - a) - elbow, hand - elbow)
	var parent := skeleton.get_bone_parent(bones[0])
	var parent_turn := Quaternion.IDENTITY if parent < 0 else turns[parent]
	var upper_turn := (first * turns[bones[0]]).normalized()
	var lower_turn := (second * first * turns[bones[1]]).normalized()
	skeleton.set_bone_pose_rotation(bones[0], (parent_turn.inverse() * upper_turn).normalized())
	skeleton.set_bone_pose_rotation(bones[1], (upper_turn.inverse() * lower_turn).normalized())
	if keep_end:
		skeleton.set_bone_pose_rotation(bones[2], (lower_turn.inverse() * turns[bones[2]]).normalized())
	return posed_globals(skeleton)[bones[2]].origin.distance_to(target)


## D10c: gira el extremo sobre axis (espacio del esqueleto) sin mover nada más.
static func turn_end(skeleton: Skeleton3D, end: int, axis: Vector3, radians: float) -> void:
	if end < 0 or axis.length() < 1e-9:
		return
	var turns := _global_turns(skeleton)
	var parent := skeleton.get_bone_parent(end)
	var parent_turn := Quaternion.IDENTITY if parent < 0 else turns[parent]
	var turned := Quaternion(axis.normalized(), radians) * turns[end]
	skeleton.set_bone_pose_rotation(end, (parent_turn.inverse() * turned).normalized())


## El giro más corto de from a to (sin giro si ya van juntos).
static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var axis := from.cross(to)
	if axis.length() < 1e-9:
		return Quaternion.IDENTITY
	return Quaternion(axis.normalized(), from.angle_to(to))


## Hacia dónde se dobla el codo o la rodilla, perpendicular a u: el lado de ahora o, con el miembro recto, el de
## siempre (codo atrás, −Z; rodilla delante, +Z).
static func _bend_side(skeleton: Skeleton3D, end: int, a: Vector3, b: Vector3, c: Vector3, u: Vector3) -> Vector3:
	var line := (c - a).normalized()
	var side := (b - a) - line * (b - a).dot(line)
	if side.length() < MIN_BEND:
		side = Vector3.BACK if skeleton.get_bone_name(end).ends_with("Foot") else Vector3.FORWARD
	side -= u * side.dot(u)
	if side.length() < MIN_BEND:  # objetivo justo delante o detrás: cualquier perpendicular
		side = u.cross(Vector3.UP) if absf(u.dot(Vector3.UP)) < 0.9 else u.cross(Vector3.RIGHT)
	return side.normalized()


## Giro de cada hueso en el espacio del esqueleto (solo rotación, encadenada desde la pose).
static func _global_turns(skeleton: Skeleton3D) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var local := skeleton.get_bone_pose_rotation(bone)
		turns.append((local if parent < 0 else turns[parent] * local).normalized())
	return turns
