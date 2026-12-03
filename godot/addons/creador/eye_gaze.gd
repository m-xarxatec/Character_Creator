extends RefCounted
## Paso OV.1 (ruta/pasos/po_piel_y_ojos.md §B.1, elegida la A de OV.0): la mirada sale de los huesos LeftEye y
## RightEye (sin pesos, 9.3). aim() los gira hacia un punto, como mucho MIRADA_MAX; apply() lleva el giro de cada hueso
## (venga de aim, de una animación o de un juego) al iris: se desplaza TURN_RADIUS × seno del giro en el plano del ojo
## (uniform «gaze» de eye_layers.gdshader), como si girara un globo de ese radio. Sin interfaz.
## Uso:
##   EyeGaze.aim(skeleton, species.eyes, camera.global_position)   # o EyeGaze.rest(skeleton): al frente
##   EyeGaze.apply(skeleton, species.eyes, eyes)                    # eyes: las mallas de EyeMesh.build

const MIRADA_MAX := 25.0  # PROVISIONAL: grados que gira el ojo como mucho
const TURN_RADIUS := 0.016  # metros: el radio del globo de la hoja A/B de OV.0
const BONES := {"l": "LeftEye", "r": "RightEye"}
## En reposo los ojos miran al frente de la cabeza (+Z, como el personaje) con el iris centrado; no a la normal de su
## superficie, que se abre unos 15° hacia fuera (con ella, mirar a la cámara los ponía bizcos).
const FORWARD := Vector3(0.0, 0.0, 1.0)


## Gira los huesos de los ojos para que miren a target (en el mundo), como mucho MIRADA_MAX desde su frente.
static func aim(skeleton: Skeleton3D, eyes: Dictionary, target: Vector3) -> void:
	var local_target := skeleton.global_transform.affine_inverse() * target
	for side: String in BONES:
		var bone := skeleton.find_bone(BONES[side])
		if bone < 0 or not eyes.has(side):
			continue
		var parent := skeleton.get_bone_parent(bone)
		var parent_pose := skeleton.get_bone_global_pose(parent)
		var head_turn := parent_pose.basis * skeleton.get_bone_global_rest(parent).basis.inverse()
		var front := (head_turn * FORWARD).normalized()
		var rest := parent_pose * skeleton.get_bone_rest(bone)
		var look := (local_target - rest.origin).normalized()
		var angle := front.angle_to(look)
		if angle > deg_to_rad(MIRADA_MAX):
			look = front.slerp(look, deg_to_rad(MIRADA_MAX) / angle)
		var turned := Basis(Quaternion(front, look)) * rest.basis
		skeleton.set_bone_pose_rotation(bone, (parent_pose.basis.inverse() * turned).get_rotation_quaternion())


## Los ojos al frente (su reposo).
static func rest(skeleton: Skeleton3D) -> void:
	for side: String in BONES:
		var bone := skeleton.find_bone(BONES[side])
		if bone >= 0:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())


## Pone en el iris de cada ojo (ojo_l, ojo_r) el desplazamiento del giro de su hueso.
static func apply(skeleton: Skeleton3D, eyes: Dictionary, meshes: Array) -> void:
	for mesh: MeshInstance3D in meshes:
		var side := String(mesh.name).trim_prefix("ojo_")
		if not BONES.has(side) or not eyes.has(side) or mesh.material_override == null:
			continue
		var iris := mesh.material_override.next_pass as ShaderMaterial
		if iris != null:
			iris.set_shader_parameter("gaze", iris_shift(skeleton, eyes[side], BONES[side]))


## Desplazamiento del iris (m, en el plano del ojo: x hacia +X, y hacia arriba) por el giro del hueso desde su reposo.
static func iris_shift(skeleton: Skeleton3D, _eye: Dictionary, bone_name: String) -> Vector2:
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return Vector2.ZERO
	var rest_turn := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	var turn := skeleton.get_bone_pose_rotation(bone) * rest_turn.inverse()  # en el espacio del padre
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var look := (parent * turn * parent.inverse()) * FORWARD
	return Vector2(look.x, look.y) * TURN_RADIUS
