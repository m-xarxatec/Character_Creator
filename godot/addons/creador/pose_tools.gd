extends RefCounted
## M12 (ficha ruta/pasos/M12_poses.md): espejo, mezcla, partes bloqueadas y gestos de mano. Sin interfaz.
##
## Uso:
##   const PoseTools := preload("res://addons/creador/pose_tools.gd")
##   var now := PoseTools.own_turns(skeleton, WorldPose.all_deltas(skeleton))     # la pose actual
##   var other := PoseTools.own_turns(skeleton, WorldPose.from_data(pose["huesos"]))   # una de PoseFile
##   var mixed := PoseTools.blend(now, other, 0.5, limits)                       # limits: {} = sin límites
##   var result := PoseTools.merge(now, mixed, ["left_arm"])                     # el brazo izquierdo no cambia
##   WorldPose.apply(skeleton, PoseTools.world_deltas(skeleton, result))
##   PoseTools.mirror_side(now, "Left")    # la izquierda, reflejada sobre la derecha; mirror_all(now): todo
##   PoseTools.gesture("fist", "Right")    # giros propios de los 15 dedos de esa mano
## Giro propio = lo que gira el hueso respecto a su padre, desde la pose T y en los ejes del personaje (X a su
## izquierda, Y arriba, Z al frente), como JointLimits. Con los giros en el mundo de WorldPose: propio = D[padre]⁻¹ · D.
## El esqueleto solo da nombres y padres. Lado = el del personaje (Left = su izquierda).

const WorldPose := preload("world_pose.gd")
const JointLimits := preload("joint_limits.gd")

const ZONES := {"head": "Cabeza", "torso": "Torso", "left_arm": "Brazo izquierdo", "right_arm": "Brazo derecho",
	"left_hand": "Mano izquierda", "right_hand": "Mano derecha", "left_leg": "Pierna izquierda",
	"right_leg": "Pierna derecha"}
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Little"]
const ARM := ["Shoulder", "UpperArm", "LowerArm", "Hand"]
const LEG := ["UpperLeg", "LowerLeg", "Foot", "Toes"]
const HEAD := ["Head", "Neck", "Jaw", "LeftEye", "RightEye"]
const FINGER_BONES := ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal", "IndexProximal", "IndexIntermediate",
	"IndexDistal", "MiddleProximal", "MiddleIntermediate", "MiddleDistal", "RingProximal", "RingIntermediate",
	"RingDistal", "LittleProximal", "LittleIntermediate", "LittleDistal"]
const GESTURE_NAMES := {"fist": "Puño", "open": "Abierta", "point": "Señalar", "peace": "Paz"}
## Grados propios de los dedos de la mano izquierda (la derecha, en espejo). z = cerrar (−), y = separar; pulgar: x +
## lo cierra hacia la palma. Lo que no sale aquí, recto (pose T).
const _CURLED := {"Proximal": Vector3(0, 0, -80), "Intermediate": Vector3(0, 0, -100), "Distal": Vector3(0, 0, -60)}
const _THUMB_IN := {"ThumbMetacarpal": Vector3(30, 0, 0), "ThumbProximal": Vector3(35, 0, 0),
	"ThumbDistal": Vector3(40, 0, 0)}
const _SPREAD := {"IndexProximal": Vector3(0, -10, 0), "MiddleProximal": Vector3(0, 8, 0)}
const SAME_RAD := 1e-6  # world_deltas no escribe un hueso que gira menos que esto respecto a su padre


## Las 8 partes: la de un hueso por su nombre (Root, Hips y el tronco, «torso»).
static func zone_of(bone: String) -> String:
	if bone in HEAD:
		return "head"
	for side: String in ["Left", "Right"]:
		if not bone.begins_with(side):
			continue
		var part := bone.substr(side.length())
		var prefix := side.to_lower() + "_"
		if FINGERS.any(func(f: String) -> bool: return part.begins_with(f)):
			return prefix + "hand"
		if part in ARM:
			return prefix + "arm"
		if part in LEG:
			return prefix + "leg"
	return "torso"


## Giros en el mundo ({hueso: Quaternion}, los que falten siguen a su padre) → giros propios de TODOS los huesos.
static func own_turns(skeleton: Skeleton3D, deltas: Dictionary) -> Dictionary:
	var world: Array[Quaternion] = []
	var own := {}
	for bone in skeleton.get_bone_count():  # en un Skeleton3D el padre siempre va antes que el hijo
		var parent := skeleton.get_bone_parent(bone)
		var parent_delta := Quaternion.IDENTITY if parent < 0 else world[parent]
		var name := skeleton.get_bone_name(bone)
		world.append((deltas[name] as Quaternion).normalized() if deltas.has(name) else parent_delta)
		own[name] = (parent_delta.inverse() * world[bone]).normalized()
	return own


## Lo contrario de own_turns: giros en el mundo, solo de los huesos que giran respecto a su padre (para WorldPose.apply).
static func world_deltas(skeleton: Skeleton3D, own: Dictionary) -> Dictionary:
	var world: Array[Quaternion] = []
	var deltas := {}
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var parent_delta := Quaternion.IDENTITY if parent < 0 else world[parent]
		var name := skeleton.get_bone_name(bone)
		var turn: Quaternion = own.get(name, Quaternion.IDENTITY)
		world.append((parent_delta * turn).normalized())
		if WorldPose.angle_between(Basis.IDENTITY, Basis(turn.normalized())) > SAME_RAD:
			deltas[name] = world[bone]
	return deltas


## La nueva pose, salvo las partes bloqueadas, que conservan los giros de la actual.
static func merge(current: Dictionary, target: Dictionary, locked: Array) -> Dictionary:
	var result := {}
	for bone: String in current.keys() + target.keys():
		var keep := zone_of(bone) in locked
		result[bone] = current.get(bone, Quaternion.IDENTITY) if keep else target.get(bone, Quaternion.IDENTITY)
	return result


## Espejo completo: izquierda ↔ derecha y el centro reflejado.
static func mirror_all(own: Dictionary) -> Dictionary:
	return WorldPose.mirror(own)


## Un lado (from: "Left" o "Right") reflejado sobre el otro; ese lado y el centro no cambian.
static func mirror_side(own: Dictionary, from: String) -> Dictionary:
	var side := {}
	for bone: String in own:
		if bone.begins_with(from):
			side[bone] = own[bone]
	var result := own.duplicate()
	result.merge(WorldPose.mirror(side), true)
	return result


## Mezcla hueso a hueso (0 = a, 1 = b); con limits ({} = sin límites), cada articulación recortada a su rango.
static func blend(a: Dictionary, b: Dictionary, weight: float, limits: Dictionary) -> Dictionary:
	var result := {}
	for bone: String in a.keys() + b.keys():
		var from: Quaternion = a.get(bone, Quaternion.IDENTITY)
		var turn := from.slerp(b.get(bone, Quaternion.IDENTITY), clampf(weight, 0.0, 1.0)).normalized()
		result[bone] = JointLimits.clamp_turn(turn, limits[bone]) if limits.has(bone) else turn
	return result


## Giros propios de los 15 dedos de una mano (side: "Left" o "Right") con ese gesto (una clave de GESTURE_NAMES).
static func gesture(name: String, side: String) -> Dictionary:
	var straight: Array = {"fist": [], "open": FINGERS, "point": ["Index"], "peace": ["Index", "Middle"]}[name]
	var result := {}
	for bone: String in FINGER_BONES:
		var finger: String = FINGERS.filter(func(f: String) -> bool: return bone.begins_with(f))[0]
		var angles := Vector3.ZERO
		if finger == "Thumb":
			angles = Vector3.ZERO if "Thumb" in straight else _THUMB_IN[bone]
		elif not finger in straight:
			angles = _CURLED[bone.substr(finger.length())]
		elif name == "peace":
			angles = _SPREAD.get(bone, Vector3.ZERO)
		result[side + bone] = JointLimits.compose(angles, JointLimits.dial_limit({}, side + bone, false))
	return result
