extends RefCounted
## M38 (ruta/pasos/M38_mano_agarra_sola.md): la mano agarra sola. Con una pieza en socket_hand_r o socket_hand_l, los
## dedos de esa mano se cierran con la postura de su categoría (pack.json «categoria» → agarres.json «manos»). Sin interfaz.
## Uso:
##   var sides := HandGrip.hands([[holder.bone_name, card], …])   # {"Right": "puno", "Left": "asa"}; mano vacía = sin clave
##   HandGrip.apply(skeleton, sides)    # cada frame, tras la animación o la pose: los dedos de esas manos, cerrados
##   HandGrip.open(skeleton, "Right")   # al soltar: los dedos de esa mano, a su reposo (abierta)
##   HandGrip.posture_of(card)          # M38b: su postura ("" = ninguna); RigidPiece.grip_place la usa para su giro en la mano
## M66b: una ficha con «postura» (pack.json) usa esa, si existe en la tabla, antes que la de su «categoria» (el puño
## según el grosor del mango).
## Los dedos de una mano que agarra los pone la postura (no se suman a la animación): giro de reposo × curva. La curva
## gira cada falange hacia la palma, sobre un eje sacado del reposo (dedo × normal de la palma): vale con cualquier
## pose del brazo y con el reposo A de la vista o el T del horneado. No toca reposo, malla ni .glb.

const GRIPS := preload("agarres.json")
const SOCKETS := {"socket_hand_r": "Right", "socket_hand_l": "Left"}
const FINGERS := ["Index", "Middle", "Ring", "Little"]
const PHALANGES := ["Proximal", "Intermediate", "Distal"]
const THUMB := ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]


## Lado → postura de lo que llevan las manos (la primera pieza con postura manda). held: [[hueso, ficha], …].
static func hands(held: Array) -> Dictionary:
	var sides := {}
	for pair: Array in held:
		var side: String = SOCKETS.get(pair[0], "")
		var posture := posture_of(pair[1])
		if side != "" and not sides.has(side) and posture != "":
			sides[side] = posture
	return sides


## La postura de una ficha: su «postura» (M66b) o la de su «categoria» (o la de defecto); "" si no hay en la tabla.
static func posture_of(card: Dictionary) -> String:
	var table := _table()
	var postures: Dictionary = table.get("posturas", {})
	if postures.has(card.get("postura", "")):
		return card["postura"]
	var posture: String = table.get("categorias", {}).get(card.get("categoria", ""), table.get("defecto", ""))
	return posture if postures.has(posture) else ""


## M38b: el sitio de la pieza en esa mano según su postura ({giro, posicion} de agarres.json «giros»), o {}.
static func hand_place(card: Dictionary, bone: String) -> Dictionary:
	return _table().get("giros", {}).get(posture_of(card), {}).get(bone, {})


## Cierra los dedos de cada mano de sides con su postura (giros en grados de agarres.json).
static func apply(skeleton: Skeleton3D, sides: Dictionary) -> void:
	var postures: Dictionary = _table().get("posturas", {})
	for side: String in sides:
		var posture: Dictionary = postures[sides[side]]
		var palm := _palm(skeleton, side)
		if palm == Vector3.ZERO:
			continue
		for finger: String in FINGERS:
			for k in PHALANGES.size():
				_curl(skeleton, side + finger + PHALANGES[k], palm, posture.get("dedos", [0, 0, 0])[k])
		for k in THUMB.size():
			_curl(skeleton, side + THUMB[k], palm, posture.get("pulgar", [0, 0, 0])[k])


## Los dedos de esa mano, a su giro de reposo.
static func open(skeleton: Skeleton3D, side: String) -> void:
	for name: String in bones(side):
		var bone := skeleton.find_bone(name)
		if bone >= 0:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())


## Los huesos de dedos de esa mano (los que mueve la postura).
static func bones(side: String) -> Array[String]:
	var names: Array[String] = []
	for finger: String in FINGERS:
		for phalanx: String in PHALANGES:
			names.append(side + finger + phalanx)
	for name: String in THUMB:
		names.append(side + name)
	return names


## Hacia dónde mira la palma, en el reposo (espacio del esqueleto). En la pose T la palma mira abajo, el índice
## delante y los dedos hacia fuera: (dedos × índice-meñique) sale arriba en la derecha y abajo en la izquierda.
static func _palm(skeleton: Skeleton3D, side: String) -> Vector3:
	var ids := [side + "Hand", side + "MiddleProximal", side + "IndexProximal", side + "LittleProximal"].map(
		func(n: String) -> int: return skeleton.find_bone(n))
	if ids.has(-1):
		return Vector3.ZERO
	var at := ids.map(func(b: int) -> Vector3: return skeleton.get_bone_global_rest(b).origin)
	var palm: Vector3 = (at[1] - at[0]).cross(at[2] - at[3]).normalized()
	return palm if side == "Left" else -palm


## Gira el hueso degrees hacia la palma desde su giro de reposo, sobre el eje (dedo × palma) visto desde el hueso.
static func _curl(skeleton: Skeleton3D, name: String, palm: Vector3, degrees: float) -> void:
	var bone := skeleton.find_bone(name)
	if bone < 0:
		return
	var rest := skeleton.get_bone_global_rest(bone)
	var children := skeleton.get_bone_children(bone)
	var parent := skeleton.get_bone_parent(bone)
	var along := (skeleton.get_bone_global_rest(children[0]).origin - rest.origin) if not children.is_empty() \
		else rest.origin - skeleton.get_bone_global_rest(parent).origin
	var axis := rest.basis.orthonormalized().inverse() * along.cross(palm).normalized()
	var turn := Quaternion(axis.normalized(), deg_to_rad(degrees))
	skeleton.set_bone_pose_rotation(bone, (skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * turn).normalized())


## La tabla «manos» de agarres.json ({} si el formato no es el suyo).
static func _table() -> Dictionary:
	var data: Variant = (GRIPS as JSON).data
	return data.get("manos", {}) if data is Dictionary and data.get("formato") == "gamemolde-agarres" else {}
