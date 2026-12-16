class_name PoseRetarget
extends RefCounted
## Pasa la pose de un esqueleto animado (la fuente) a un personaje con otros huesos de reposo.
##
## Uso:
##   var retarget := PoseRetarget.new(animations.skeleton, species.skeleton, animations.bones, animations.hips)
##   updater.update(values, true)      # el personaje en pose T: es su pose de referencia
##   retarget.capture()                # repetir después de cada update (el reajuste cambia los huesos)
##   retarget.apply()                  # en cada fotograma, después de mover la fuente
## Regla: cada hueso gira, respecto a su pose de referencia, lo mismo que el hueso de la fuente respecto a la suya
## (giros globales). La referencia de la fuente es su reposo, que debe ser una pose T; la del personaje, su pose T.
## El hueso `hips` además se desplaza lo que la fuente, por la proporción entre las alturas de las dos caderas.
## Solo cambia giros (y la posición de `hips`): la escala de Proporción no se toca. Los huesos sin pareja
## (anclajes, o los que falten en otra especie) siguen a su padre. PE.4b: solo mueve los huesos que había al crearlo;
## los que se añadan después (cadenas de pelo, al final) se quedan con su pose.
## D9 (ruta/pasos/D9_pies_al_suelo.md): cuando la fuente apoya un pie (su pie más bajo a menos de PLANTED de su reposo),
## `hips` sube o baja para que el pie más bajo del personaje quede a la misma altura sobre su suelo (la de su pose T),
## por hips_ratio. Así las piernas de otra medida no flotan ni se hunden con las rodillas dobladas. Entre PLANTED y
## RELEASED la corrección se apaga poco a poco (saltos y carrera, sin tirón). Pies: los huesos *Foot y *Toes con pareja.
## F22: con `limits` (JointLimits.load_file), apply recorta cada articulación a su rango; {} = sin recorte.
## F49: `retarget.start_blend()` al cambiar de clip y `retarget.apply(delta)` en cada fotograma: la pose pasa de la de
## antes a la nueva en BLEND s (sin `delta`, apply no avanza la mezcla). `stop_blend()` la corta.

const JointLimits := preload("joint_limits.gd")
const BLEND := 0.25  # F49, PROVISIONAL: segundos de mezcla al cambiar de clip
const FOOT_BONES := ["Foot", "Toes"]  # D9: sufijos de los huesos que se apoyan (como FootGround)
const PLANTED := 0.02  # D9, PROVISIONAL: m de la fuente sobre su reposo: hasta aquí, el pie está apoyado
const RELEASED := 0.06  # D9, PROVISIONAL: desde aquí, sin corrección (el pie está en el aire)

var source: Skeleton3D
var target: Skeleton3D
var pairs: PackedInt32Array  ## por hueso del personaje: índice en la fuente, o -1
var hips := -1
var source_ref: Array[Quaternion]  ## giro global de cada hueso de la fuente en su reposo
var target_ref: Array[Quaternion]  ## giro global de cada hueso del personaje al llamar a capture()
var target_hips: Vector3
var hips_ratio := 1.0
var feet: PackedInt32Array  ## D9: pies del personaje con pareja en la fuente
var source_floor := 0.0  ## D9: pie más bajo de la fuente en su reposo
var target_floor := 0.0  ## D9: pie más bajo del personaje al llamar a capture()
var limits := {}  ## F22: rangos por hueso
var limits_ref: Array[Quaternion]  ## F22: la pose T de capture, encadenada desde la pose (no va por detrás)
var blend_from: Array[Quaternion] = []  ## F49: giros locales del personaje al empezar la mezcla
var blend_hips := Vector3.ZERO
var blend_left := 0.0  ## F49: segundos de mezcla que quedan


func _init(source_skeleton: Skeleton3D, target_skeleton: Skeleton3D, bones: Dictionary, hips_bone: String) -> void:
	source = source_skeleton
	target = target_skeleton
	pairs.resize(target.get_bone_count())
	pairs.fill(-1)
	for bone: String in bones:
		var index := target.find_bone(bone)
		if index >= 0:
			pairs[index] = source.find_bone(bones[bone])
	hips = target.find_bone(hips_bone)
	for bone in source.get_bone_count():
		source_ref.append(_rotation(source.get_bone_global_rest(bone)))
	for bone in pairs.size():
		var name := target.get_bone_name(bone)
		if pairs[bone] >= 0 and FOOT_BONES.any(func(suffix: String) -> bool: return name.ends_with(suffix)):
			feet.append(bone)
	source_floor = _lowest_foot(true)


## Guarda la pose actual del personaje como referencia (debe estar en pose T).
func capture() -> void:
	target_ref.clear()
	limits_ref = JointLimits.t_reference(target, false)
	for bone in target.get_bone_count():
		target_ref.append(_rotation(target.get_bone_global_pose(bone)))
	if hips >= 0 and pairs[hips] >= 0:
		target_hips = target.get_bone_global_pose(hips).origin
		hips_ratio = target_hips.y / source.get_bone_global_rest(pairs[hips]).origin.y
	target_floor = _lowest_foot(false)


## F49: guarda la pose actual del personaje para mezclar desde ella.
func start_blend() -> void:
	blend_from.clear()
	for bone in mini(pairs.size(), target.get_bone_count()):
		blend_from.append(target.get_bone_pose_rotation(bone))
	blend_hips = target.get_bone_pose_position(hips) if hips >= 0 else Vector3.ZERO
	blend_left = BLEND


func stop_blend() -> void:
	blend_left = 0.0


func apply(delta := 0.0) -> void:
	var globals: Array[Quaternion] = []
	for bone in mini(pairs.size(), target_ref.size()):  # en un Skeleton3D el padre siempre va antes que el hijo
		var parent := target.get_bone_parent(bone)
		var parent_rotation := Quaternion.IDENTITY if parent < 0 else globals[parent]
		var pair := pairs[bone]
		if pair < 0:
			globals.append(parent_rotation * target.get_bone_pose_rotation(bone))
			continue
		var turn := _rotation(source.get_bone_global_pose(pair)) * source_ref[pair].inverse()
		globals.append(turn * target_ref[bone])
		target.set_bone_pose_rotation(bone, (parent_rotation.inverse() * globals[bone]).normalized())
		if bone == hips:
			_move_hips(pair, parent)
	if not limits.is_empty():
		JointLimits.apply(target, limits_ref, limits)
	_plant_feet()
	if blend_left > 0.0:
		_blend(delta)


## F49: mezcla la pose recién puesta con la guardada (peso suave: sin tirón al empezar ni al acabar).
func _blend(delta: float) -> void:
	blend_left = maxf(blend_left - delta, 0.0)
	var weight := smoothstep(0.0, 1.0, 1.0 - blend_left / BLEND)
	for bone in mini(blend_from.size(), target_ref.size()):
		if pairs[bone] >= 0:
			target.set_bone_pose_rotation(bone, blend_from[bone].slerp(target.get_bone_pose_rotation(bone), weight))
	if hips >= 0 and pairs[hips] >= 0:
		target.set_bone_pose_position(hips, blend_hips.lerp(target.get_bone_pose_position(hips), weight))


func _move_hips(pair: int, parent: int) -> void:
	var moved := source.get_bone_global_pose(pair).origin - source.get_bone_global_rest(pair).origin
	var wanted := target_hips + moved * hips_ratio
	var parent_pose := Transform3D.IDENTITY if parent < 0 else target.get_bone_global_pose(parent)
	target.set_bone_pose_position(hips, parent_pose.affine_inverse() * wanted)


## D9: sube o baja `hips` para que el pie más bajo del personaje quede sobre su suelo lo que el de la fuente sobre el
## suyo (por hips_ratio), con todo el peso si la fuente apoya el pie y nada si lo tiene en el aire.
func _plant_feet() -> void:
	if hips < 0 or pairs[hips] < 0 or feet.is_empty():
		return
	var lift := _lowest_foot(true, true) - source_floor
	var weight := 1.0 - smoothstep(PLANTED, RELEASED, lift)
	if weight <= 0.0:
		return
	var rise := (target_floor + lift * hips_ratio - _lowest_foot(false)) * weight
	var parent := target.get_bone_parent(hips)
	var parent_pose := Transform3D.IDENTITY if parent < 0 else _global(parent)
	var wanted := _global(hips).origin + Vector3.UP * rise
	target.set_bone_pose_position(hips, parent_pose.affine_inverse() * wanted)


## D9: altura del pie más bajo; in_source: el de la fuente (posed: en su pose; si no, en su reposo), o el del personaje.
func _lowest_foot(in_source: bool, posed := false) -> float:
	var low := INF
	for bone in feet:
		var y := _global(bone).origin.y if not in_source else 0.0
		if in_source:
			var pair := pairs[bone]
			y = (source.get_bone_global_pose(pair) if posed else source.get_bone_global_rest(pair)).origin.y
		low = minf(low, y)
	return low


## F123: pose global de un hueso del personaje, encadenando sus poses locales. get_bone_global_pose no se actualiza
## con el esqueleto fuera del árbol (la copia que hornea ExportScene): con él, los pies se leían sin mover.
func _global(bone: int) -> Transform3D:
	var pose := target.get_bone_pose(bone)
	var parent := target.get_bone_parent(bone)
	while parent >= 0:
		pose = target.get_bone_pose(parent) * pose
		parent = target.get_bone_parent(parent)
	return pose


static func _rotation(transform: Transform3D) -> Quaternion:
	return transform.basis.get_rotation_quaternion()
