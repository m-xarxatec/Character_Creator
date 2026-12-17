class_name ShoulderCorrectives
extends RefCounted
## D11a (ficha `ruta/pasos/D11_hombro_brazo_arriba.md`, D82): formas correctivas del hombro. El skinning lineal de Godot
## (LBS) mete hacia dentro la piel que reparte su peso entre el brazo y el pecho cuando el brazo gira mucho (hasta ~13 mm
## con el brazo arriba o abajo). Por cada brazo y postura clave (arriba, abajo, adelante) se guarda la forma que lleva el
## LBS a lo que daría el skinning de cuaternión dual (DQS, que conserva el volumen). Un controlador la enciende según el
## ángulo del brazo: 0 en el reposo, 1 en la postura clave.
##
## Uso:
##   var shapes := ShoulderCorrectives.compute(vertices, bones, weights, binds, parents, names, globals)  # {nombre: deltas}
##   # en el espacio de reposo de la malla (el horneado), solo las que mueven algo; se añaden como formas a 0
##   ShoulderCorrectives.apply(skeleton)        # cada fotograma o tras posar: pesos de las formas de sus mallas
## Postura clave: el brazo (UpperArm y todo lo que cuelga de él) gira desde su dirección de reposo hacia la dirección
## clave (vista en el pecho en reposo), como mucho MAX_DEGREES. Con solo dos matrices (identidad y el giro R), LBS y DQS
## tienen forma cerrada: LBS = v + w·(R·(v − p) + p − v) y DQS = el giro de w·θ alrededor del mismo eje (p, la
## articulación del brazo; w, el peso del brazo en el vértice). La forma es d = ((1 − w)·I + w·R)⁻¹ · (DQS − LBS).
## Las copias del controlador en ExportScene.SETUP (sin el addon) deben dar los mismos pesos (probar_hombro_correctivo).

const PREFIX := "corr_"
const SIDES := {"r": ["RightUpperArm", "RightLowerArm"], "l": ["LeftUpperArm", "LeftLowerArm"]}
const CHEST := "UpperChest"
## Direcciones clave en el mundo del reposo (Y arriba, mirando a +Z).
const POSES := {"up": Vector3.UP, "down": Vector3.DOWN, "forward": Vector3.BACK}
const MAX_DEGREES := 90.0  # tope del giro de la postura clave (con más, una sola forma reparte mal los ángulos de en medio)
## Si la clave queda más lejos (reposo en pose A, la vista principal: arriba son ~135°), una segunda forma («_far») lleva
## de los 90° hasta ella, como mucho FAR_MAX_DEGREES (a 180°, (1 − w)·I + w·R no se invierte). En la T no sale.
const FAR_MARGIN := 5.0
const FAR_MAX_DEGREES := 160.0
const MAX_DELTA := 0.1  # m por vértice: tope de seguridad (medido: el cuerpo extremo pide hasta ~60 mm en la postura clave)
const MIN_DELTA := 0.0001  # m: por debajo, la forma no mueve nada y no se guarda


static func shape_name(pose: String, side: String, far := false) -> String:
	return "%sshoulder_%s_%s%s" % [PREFIX, pose, side, "_far" if far else ""]


static func is_corrective(shape: String) -> bool:
	return shape.begins_with(PREFIX)


## {nombre: desplazamientos} de una malla en su espacio de reposo. bones/weights: los arrays de la malla (índices de
## bind); binds: bind → hueso; parents/names: los del esqueleto; globals: reposo global de cada hueso.
static func compute(vertices: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array,
		binds: PackedInt32Array, parents: PackedInt32Array, names: PackedStringArray,
		globals: Array[Transform3D]) -> Dictionary:
	var out := {}
	var chest := names.find(CHEST)
	if chest < 0:
		return out
	for side: String in SIDES:
		var arm := names.find(SIDES[side][0])
		var elbow := names.find(SIDES[side][1])
		if arm < 0 or elbow < 0:
			continue
		var moving := _subtree(arm, parents)
		var arm_weight := _arm_weights(bones, weights, binds, moving)
		var joint := globals[arm].origin
		var rest_dir := (globals[elbow].origin - joint).normalized()
		for pose: String in POSES:
			var target: Vector3 = POSES[pose]
			var full := rest_dir.angle_to(target)
			var angle := minf(full, deg_to_rad(MAX_DEGREES))
			var axis := rest_dir.cross(target)
			if angle < 0.01 or axis.length() < 1e-6:
				continue
			var deltas := _deltas(vertices, arm_weight, joint, axis.normalized(), angle)
			if not deltas.is_empty():
				out[shape_name(pose, side)] = deltas
			if _has_far(full):
				var far := _deltas(vertices, arm_weight, joint, axis.normalized(), minf(full, deg_to_rad(FAR_MAX_DEGREES)))
				if not far.is_empty():
					for i in mini(deltas.size(), far.size()):
						far[i] -= deltas[i]  # la segunda forma se suma a la primera, ya entera
					out[shape_name(pose, side, true)] = far
	return out


## Peso de cada postura, de 0 a 1: avance del brazo desde su dirección de reposo hacia la clave, al cuadrado (la
## diferencia LBS − DQS crece casi con el cuadrado del ángulo). Todo en el espacio del pecho, para que valga con el
## cuerpo girado. {nombre: peso}, de las 6 formas.
static func weights_of(skeleton: Skeleton3D) -> Dictionary:
	var out := {}
	var chest := skeleton.find_bone(CHEST)
	if chest < 0:
		return out
	var chest_rest := skeleton.get_bone_global_rest(chest).basis.orthonormalized()
	var chest_pose := _pose_of(skeleton, chest).basis.orthonormalized()
	for side: String in SIDES:
		var arm := skeleton.find_bone(SIDES[side][0])
		var elbow := skeleton.find_bone(SIDES[side][1])
		if arm < 0 or elbow < 0:
			continue
		var rest_dir := chest_rest.inverse() * (skeleton.get_bone_global_rest(elbow).origin
			- skeleton.get_bone_global_rest(arm).origin).normalized()
		var dir := chest_pose.inverse() * (_pose_of(skeleton, elbow).origin - _pose_of(skeleton, arm).origin).normalized()
		for pose: String in POSES:
			var target: Vector3 = chest_rest.inverse() * (POSES[pose] as Vector3)
			var full := rest_dir.angle_to(target)
			var span := minf(full, deg_to_rad(MAX_DEGREES))
			var moved := full - dir.angle_to(target)
			var progress := clampf(moved / span, 0.0, 1.0) if span > 0.01 else 0.0
			out[shape_name(pose, side)] = progress * progress if progress > 0.001 else 0.0
			if _has_far(full):  # de 0 a 1 entre los 90° y la clave
				var far_span := minf(full, deg_to_rad(FAR_MAX_DEGREES)) - span
				out[shape_name(pose, side, true)] = pow(clampf((moved - span) / far_span, 0.0, 1.0), 2.0)
	return out


## Pose global encadenando las poses locales (get_bone_global_pose se pone al día en diferido: justo tras posar daría
## la de antes).
static func _pose_of(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(bone)
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose


## Pone los pesos de weights_of en las formas correctivas de las mallas que cuelgan del esqueleto.
static func apply(skeleton: Skeleton3D) -> void:
	var values := weights_of(skeleton)
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for name: String in values:
			var shape := mesh.find_blend_shape_by_name(name)
			if shape >= 0:
				mesh.set_blend_shape_value(shape, values[name])


static func _has_far(full: float) -> bool:
	return full > deg_to_rad(MAX_DEGREES + FAR_MARGIN)


## Huesos del brazo: él y todo lo que cuelga de él.
static func _subtree(root: int, parents: PackedInt32Array) -> PackedByteArray:
	var inside := PackedByteArray()
	inside.resize(parents.size())
	for bone in parents.size():
		var at := bone
		while at >= 0 and at != root:
			at = parents[at]
		inside[bone] = 1 if at == root else 0
	return inside


static func _arm_weights(bones: PackedInt32Array, weights: PackedFloat32Array, binds: PackedInt32Array,
		moving: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(bones.size() / 4)
	for i in out.size():
		var arm := 0.0
		var total := 0.0
		for k in range(4 * i, 4 * i + 4):
			total += weights[k]
			if weights[k] > 0.0 and moving[binds[bones[k]]] == 1:
				arm += weights[k]
		out[i] = arm / total if total > 0.0 else 0.0
	return out


## Desplazamientos de una postura (vacío si ninguno pasa de MIN_DELTA).
static func _deltas(vertices: PackedVector3Array, arm_weight: PackedFloat32Array, joint: Vector3, axis: Vector3,
		angle: float) -> PackedVector3Array:
	var turn := Basis(axis, angle)
	var out := PackedVector3Array()
	out.resize(vertices.size())
	var moved := false
	for i in vertices.size():
		var w := arm_weight[i]
		if w <= 0.001 or w >= 0.999:
			continue
		var local := vertices[i] - joint
		var lbs := local + w * (turn * local - local)
		var dqs := Basis(axis, w * angle) * local
		var mix := Basis(turn.x * w + Vector3(1.0 - w, 0, 0), turn.y * w + Vector3(0, 1.0 - w, 0),
			turn.z * w + Vector3(0, 0, 1.0 - w))  # (1 − w)·I + w·R
		var delta := mix.inverse() * (dqs - lbs)
		if delta.length() > MAX_DELTA:
			delta = delta.normalized() * MAX_DELTA
		if delta.length() > MIN_DELTA:
			out[i] = delta
			moved = true
	return out if moved else PackedVector3Array()
