class_name JointLimits
extends RefCounted
## Paso F22: límites al posar. Recorta el giro de cada articulación a su rango (que no se doble hacia donde no puede).
##
## Uso:
##   var limits := JointLimits.load_file("res://datos/animaciones/limites.json")   # {} si no se puede leer
##   var reference := JointLimits.t_reference(skeleton)        # pose T: el reposo (horneado); false = la pose actual (vivo en T)
##   JointLimits.apply(skeleton, reference, limits)            # recorta la pose actual (solo giros de pose)
##   M11 (estudio): var row := JointLimits.dial_limit(limits, "LeftLowerArm", true)
##   JointLimits.set_own_degrees(skeleton, reference, bone, Vector3(0, -90, 0), row)   # y own_degrees para leerlos
## Giro propio de un hueso = lo que gira respecto a su padre, medido desde la pose T y en los ejes del personaje
## (X a su izquierda, Y arriba, Z al frente), como StaticPose y rom.gd: own = ref[padre] * pose_local * ref[hueso]⁻¹.
## No depende de los ejes locales de los huesos: vale igual para el vivo (MakeHuman) y el horneado (perfil de Godot).
## Método (giro y balanceo): el giro propio se parte en «giro» sobre el eje del hueso (`giro` en el archivo) y
## «balanceo» (el resto, perpendicular a él). El giro es un ángulo; el balanceo, un vector de giro (eje × ángulo) cuyas
## dos componentes son la flexión y la desviación. Cada uno se recorta a su [mín, máx] en grados y se vuelve a montar.
## Los rangos son del lado izquierdo; el derecho usa el espejo (x, −y, −z), como rom.gd. Un giro dentro del rango no
## cambia (ni un bit); recortar dos veces da lo mismo. Los huesos sin fila no se tocan.
## La tabla es de una especie (humana: datos/animaciones/limites.json); otra especie trae la suya con el mismo formato.

const AXES := {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}
const MAX_SWING := 179.0  # grados: un balanceo recortado nunca pasa de aquí (a 180° el giro y el balanceo se confunden)


## {hueso: {"giro": "x", "x": [mín, máx], "y": […], "z": […], "espejo": bool}}; {} si el archivo no vale.
static func load_file(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary or data.get("version") != 1.0 or not data.get("limites") is Array:
		push_warning("No se pueden leer los límites al posar: " + path)
		return {}
	var limits := {}
	for row: Dictionary in data["limites"]:
		for bone: String in row["huesos"]:
			if int(row.get("lados", 1)) == 1:
				limits[bone] = _limit(row, false)
			else:
				limits["Left" + bone] = _limit(row, false)
				limits["Right" + bone] = _limit(row, true)
	return limits


## Giro global de cada hueso en la pose de referencia (pose T): del reposo, o de la pose actual con from_rest = false.
static func t_reference(skeleton: Skeleton3D, from_rest := true) -> Array[Quaternion]:
	var globals: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():  # en un Skeleton3D el padre siempre va antes que el hijo
		var parent := skeleton.get_bone_parent(bone)
		var local := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() if from_rest \
				else skeleton.get_bone_pose_rotation(bone)
		globals.append(local if parent < 0 else globals[parent] * local)
	return globals


## Recorta la pose actual del esqueleto. Solo escribe el giro de pose de los huesos que se salen de su rango.
static func apply(skeleton: Skeleton3D, reference: Array[Quaternion], limits: Dictionary) -> void:
	for bone in mini(skeleton.get_bone_count(), reference.size()):
		var limit: Dictionary = limits.get(skeleton.get_bone_name(bone), {})
		if limit.is_empty():
			continue
		var parent := skeleton.get_bone_parent(bone)
		var parent_ref := Quaternion.IDENTITY if parent < 0 else reference[parent]
		var own := parent_ref * skeleton.get_bone_pose_rotation(bone) * reference[bone].inverse()
		var clamped := clamp_turn(own, limit)
		if clamped != own:
			skeleton.set_bone_pose_rotation(bone, (parent_ref.inverse() * clamped * reference[bone]).normalized())


## El giro propio recortado a su rango. Devuelve el mismo Quaternion si ya está dentro.
static func clamp_turn(turn: Quaternion, limit: Dictionary) -> Quaternion:
	var angles := degrees(turn, limit)
	var clamped := Vector3()
	for i in 3:
		var bounds: Array = limit["xyz"[i]]
		clamped[i] = clampf(angles[i], bounds[0], bounds[1])
	if clamped == angles:
		return turn
	return compose(clamped, limit)


## M11: lo contrario de degrees: el giro propio con esos grados por eje (balanceo hasta MAX_SWING).
static func compose(angles: Vector3, limit: Dictionary) -> Quaternion:
	var axis: Vector3 = AXES[limit["giro"]]
	var swing := (angles - axis * angles.dot(axis)).limit_length(MAX_SWING)  # más de 180° daría la vuelta
	var swing_q := Quaternion(swing.normalized(), deg_to_rad(swing.length())) if swing.length() > 0.0 else Quaternion.IDENTITY
	var result := swing_q * Quaternion(axis, deg_to_rad(angles.dot(axis)))
	return _mirror(result) if limit["espejo"] else result


## M11 (estudio): la fila con la que se mueve un hueso a mano. Con límites, la de la tabla; sin fila o sin límites,
## ±180° en los tres ejes (giro sobre Y, o el de su fila). El lado derecho, en espejo.
static func dial_limit(limits: Dictionary, bone: String, limited: bool) -> Dictionary:
	var row: Dictionary = limits.get(bone, {})
	if limited and not row.is_empty():
		return row
	var free := [-180.0, 180.0]
	return {"giro": row.get("giro", "y"), "x": free, "y": free, "z": free, "espejo": bone.begins_with("Right")}


## M11: grados propios del hueso en la pose actual (como apply: respecto a su padre, desde la pose T).
static func own_degrees(skeleton: Skeleton3D, reference: Array[Quaternion], bone: int, limit: Dictionary) -> Vector3:
	return degrees(_parent_ref(skeleton, reference, bone) * skeleton.get_bone_pose_rotation(bone)
		* reference[bone].inverse(), limit)


## M11: pone el giro propio del hueso con esos grados, recortados a su fila. Solo escribe su giro de pose: los hijos
## le siguen. Devuelve los grados que quedan.
static func set_own_degrees(skeleton: Skeleton3D, reference: Array[Quaternion], bone: int, angles: Vector3,
		limit: Dictionary) -> Vector3:
	var clamped := Vector3()
	for i in 3:
		var bounds: Array = limit["xyz"[i]]
		clamped[i] = clampf(angles[i], bounds[0], bounds[1])
	var parent_ref := _parent_ref(skeleton, reference, bone)
	skeleton.set_bone_pose_rotation(bone, (parent_ref.inverse() * compose(clamped, limit) * reference[bone]).normalized())
	return clamped


static func _parent_ref(skeleton: Skeleton3D, reference: Array[Quaternion], bone: int) -> Quaternion:
	var parent := skeleton.get_bone_parent(bone)
	return Quaternion.IDENTITY if parent < 0 else reference[parent]


## Grados por eje del personaje (lado izquierdo): en el eje del hueso, el giro; en los otros dos, el balanceo.
static func degrees(turn: Quaternion, limit: Dictionary) -> Vector3:
	var q := _mirror(turn) if limit["espejo"] else turn
	if q.w < 0.0:
		q = -q
	var axis: Vector3 = AXES[limit["giro"]]
	var along := axis * Vector3(q.x, q.y, q.z).dot(axis)
	var twist := Quaternion(along.x, along.y, along.z, q.w)
	twist = twist.normalized() if twist.length_squared() > 1e-12 else Quaternion.IDENTITY
	var swing := q * twist.inverse()
	var swing_vector := swing.get_axis() * swing.get_angle() if swing.get_angle() > 1e-9 else Vector3.ZERO
	var twist_angle := twist.get_angle() * signf(Vector3(twist.x, twist.y, twist.z).dot(axis))
	var radians := swing_vector - axis * swing_vector.dot(axis) + axis * twist_angle
	return radians * (180.0 / PI)


static func _limit(row: Dictionary, mirrored: bool) -> Dictionary:
	return {"giro": row["giro"], "x": row["x"], "y": row["y"], "z": row["z"], "espejo": mirrored}


## Lado derecho visto como el izquierdo (y al revés): espejo en X de un giro.
static func _mirror(q: Quaternion) -> Quaternion:
	return Quaternion(q.x, -q.y, -q.z, q.w)
