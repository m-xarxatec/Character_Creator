extends SceneTree
# Paso OV.1: la mirada con los huesos de los ojos (eye_gaze.gd) y la vista (body_view.gd, gaze_mode). Sin ventana.
# - En reposo, el iris no se mueve; mirar a la izquierda del personaje (+X) lo lleva a +x en los dos ojos; arriba, a +y.
# - El giro no pasa de MIRADA_MAX: mirando a 90°, el desplazamiento es TURN_RADIUS × sen(MIRADA_MAX).
# - apply() pone el desplazamiento en el uniform «gaze» del iris.
# - La vista: con «camara» y la cámara a un lado, el iris se mueve hacia ella; con «frente», vuelve a 0.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_mirada.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en EyeGaze.aim, quitar el límite (el «if angle > …») -> «no pasa de MIRADA_MAX».

const EyeGaze := preload("res://../../godot/addons/creador/eye_gaze.gd")

var failures := 0


func _initialize() -> void:
	var view = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/body_view.gd").simplify_path()).new()
	view.size = Vector2i(320, 240)
	root.add_child(view)
	for i in 5:
		await process_frame
	var skeleton: Skeleton3D = view.species.skeleton
	var eyes: Dictionary = view.species.eyes
	check("hay ojos y huesos de ojos", not eyes.is_empty() and skeleton.find_bone("LeftEye") >= 0 and skeleton.find_bone("RightEye") >= 0)
	view.gaze_mode = "frente"
	await process_frame
	var center := _eyes_center(view)
	check("en reposo, el iris no se mueve", _shift(skeleton, eyes, "l").length() < 1e-6 and _shift(skeleton, eyes, "r").length() < 1e-6,
		str(_shift(skeleton, eyes, "l")))
	EyeGaze.aim(skeleton, eyes, center + Vector3(0.3, 0.0, 1.0))
	var left := [_shift(skeleton, eyes, "l"), _shift(skeleton, eyes, "r")]
	check("mirar a la izquierda del personaje (+X) lleva el iris a +x en los dos ojos", left[0].x > 0.003 and left[1].x > 0.003
		and absf(left[0].y) < 0.001, str(left))
	EyeGaze.aim(skeleton, eyes, center + Vector3(0.0, 0.3, 1.0))
	check("mirar arriba lo lleva a +y", _shift(skeleton, eyes, "l").y > 0.003, str(_shift(skeleton, eyes, "l")))
	EyeGaze.aim(skeleton, eyes, center + Vector3(5.0, 0.0, 0.0))
	var most := EyeGaze.TURN_RADIUS * sin(deg_to_rad(EyeGaze.MIRADA_MAX))
	var side := _shift(skeleton, eyes, "l").length()
	check("mirando a 90°, no pasa de MIRADA_MAX (%.1f mm)" % (most * 1000.0), absf(side - most) < most * 0.08, "%.2f mm" % (side * 1000.0))
	EyeGaze.apply(skeleton, eyes, view.eyes)
	var iris := _iris(view, "ojo_l")
	check("apply pone el desplazamiento en el uniform «gaze» del iris", iris != null
		and (iris.get_shader_parameter("gaze") as Vector2).is_equal_approx(_shift(skeleton, eyes, "l")))
	view.gaze_mode = "camara"
	view.camera.yaw = 40.0
	view.camera._place()
	for i in 3:
		await process_frame
	var toward: Vector2 = _iris(view, "ojo_l").get_shader_parameter("gaze")
	check("la vista: con «camara» y la cámara a la izquierda del personaje, el iris va hacia ella", toward.x > 0.002, str(toward))
	view.gaze_mode = "frente"
	for i in 2:
		await process_frame
	check("con «frente», el iris vuelve al centro", (_iris(view, "ojo_l").get_shader_parameter("gaze") as Vector2).length() < 1e-6)
	check("el iris con profundidad y reflejo de la luz (EyeMesh.DEPTH_VALUES)", iris.get_shader_parameter("iris_depth") > 0.0
		and iris.get_shader_parameter("shine_follow") == 1.0)
	view.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _shift(skeleton: Skeleton3D, eyes: Dictionary, side: String) -> Vector2:
	return EyeGaze.iris_shift(skeleton, eyes[side], EyeGaze.BONES[side])


func _iris(view, name: String) -> ShaderMaterial:
	for mesh: MeshInstance3D in view.eyes:
		if mesh.name == name:
			return mesh.material_override.next_pass
	return null


func _eyes_center(view) -> Vector3:
	var eyes: Dictionary = view.species.eyes
	var sum := Vector3.ZERO
	for side: String in ["l", "r"]:
		sum += Vector3(eyes[side]["centro"][0], eyes[side]["centro"][1], eyes[side]["centro"][2])
	return view.species.mesh.global_transform * (sum / 2.0)
