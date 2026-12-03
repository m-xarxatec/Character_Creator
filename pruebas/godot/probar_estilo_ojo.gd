extends SceneTree
# Paso OV.2: estilo de los ojos (eye_style.gd) y su pestaña «Cara y ojos» (eyes_panel.gd), con el programa entero.
# - EyeStyle: un ojo o los dos, recorte a su rango, listas, clave que no existe.
# - Panel: con «Ojos iguales», cambia los dos; apagado, solo el elegido (heterocromía); al volver a encenderlo, el
#   derecho copia al izquierdo. «Restablecer ojos».
# - Con --ventana: los de serie puestos a mano dejan el ojo igual (0 píxeles distintos); corazón y humedad lo cambian.
# Uso: (ulimit -v 8000000; timeout 300 godot [--headless] --path pruebas/godot -s probar_estilo_ojo.gd [-- --ventana] 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en eye_layers.gdshader pupil_cover, devolver siempre la redonda -> «el corazón cambia el ojo».

const EyeStyle := preload("res://../../godot/addons/creador/eye_style.gd")

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var eyes: Array = view.eyes
	_check_style(eyes)
	_check_panel(main, eyes)
	if "--ventana" in OS.get_cmdline_user_args():
		await _check_render(main)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_style(eyes: Array) -> void:
	check("de serie: los del shader", EyeStyle.values(eyes, "l") == EyeStyle.DEFAULTS, str(EyeStyle.values(eyes, "l")))
	EyeStyle.set_value(eyes, "r", "iris_color", Color(0.1, 0.3, 0.9))
	check("un ojo: solo el derecho", EyeStyle.get_value(eyes, "r", "iris_color") == Color(0.1, 0.3, 0.9)
		and EyeStyle.get_value(eyes, "l", "iris_color") == EyeStyle.DEFAULTS["iris_color"])
	EyeStyle.set_value(eyes, "", "pupil_size", 9.0)
	EyeStyle.set_value(eyes, "", "pupil_shape", 7)
	check("los dos, recortado a su rango y a la lista", EyeStyle.get_value(eyes, "l", "pupil_size") == 1.8
		and EyeStyle.get_value(eyes, "r", "pupil_shape") == 3)
	check("una clave que no existe no se pone", not EyeStyle.set_value(eyes, "", "no_existe", 1))
	EyeStyle.reset(eyes)
	check("restablecer: los dos, de serie", EyeStyle.values(eyes, "l") == EyeStyle.DEFAULTS and EyeStyle.values(eyes, "r") == EyeStyle.DEFAULTS)


func _check_panel(main: Control, eyes: Array) -> void:
	var panel = main.eyes_panel
	check("la pestaña Cara y ojos es el panel de ojos", main.tabs.get_child(1) == panel)
	(panel.controls["iris_color"] as ColorPickerButton).color_changed.emit(Color(0.2, 0.6, 0.3))
	check("con «Ojos iguales», cambia los dos", EyeStyle.get_value(eyes, "l", "iris_color") == Color(0.2, 0.6, 0.3)
		and EyeStyle.get_value(eyes, "r", "iris_color") == Color(0.2, 0.6, 0.3))
	panel.same_box.button_pressed = false
	panel.side_option.select(1)
	panel.side_option.item_selected.emit(1)
	(panel.controls["iris_color"] as ColorPickerButton).color_changed.emit(Color(0.8, 0.5, 0.1))
	check("apagado, solo el elegido (heterocromía)", EyeStyle.get_value(eyes, "r", "iris_color") == Color(0.8, 0.5, 0.1)
		and EyeStyle.get_value(eyes, "l", "iris_color") == Color(0.2, 0.6, 0.3))
	panel.same_box.button_pressed = true
	check("al volver a «Ojos iguales», el derecho copia al izquierdo", EyeStyle.get_value(eyes, "r", "iris_color") == Color(0.2, 0.6, 0.3))
	for child in panel.find_children("*", "Button", true, false):
		if child.text == "Restablecer ojos":
			child.pressed.emit()
	check("«Restablecer ojos»", EyeStyle.values(eyes, "l") == EyeStyle.DEFAULTS
		and (panel.controls["iris_color"] as ColorPickerButton).color == EyeStyle.DEFAULTS["iris_color"])


func _check_render(main: Control) -> void:
	var view = main.body_view
	view.gaze_mode = "frente"
	for i in 30:  # la ventana termina de abrirse
		await process_frame
	view.frame_timer.stop()  # que no vuelva a encuadrar el cuerpo entre captura y captura
	view.viewport.size_changed.disconnect(view.frame_character)
	var plain := await _eyes_image(view)
	EyeStyle.reset(view.eyes)
	var again := await _eyes_image(view)
	check("los de serie puestos a mano dejan el ojo igual", _different(plain, again) == 0, str(_different(plain, again)))
	EyeStyle.set_value(view.eyes, "", "pupil_size", 1.6)
	var round_eye := await _eyes_image(view)
	EyeStyle.set_value(view.eyes, "", "pupil_shape", 3)
	var heart := await _eyes_image(view)
	check("el corazón cambia el ojo (a igual tamaño)", _different(round_eye, heart) > 20, str(_different(round_eye, heart)))
	EyeStyle.reset(view.eyes)
	EyeStyle.set_value(view.eyes, "", "tear", 1.0)
	check("la humedad cambia el ojo", _different(plain, await _eyes_image(view)) > 20)
	EyeStyle.reset(view.eyes)


func _eyes_image(view) -> Image:
	var eyes: Dictionary = view.species.eyes
	var target: Vector3 = view.species.mesh.global_transform * Vector3(0.0, eyes["l"]["centro"][1], eyes["l"]["centro"][2])
	var camera = view.camera
	camera.fov = 7.0
	camera.yaw = 0.0
	camera.pitch = 0.0
	camera.goal_target = target
	camera.goal_distance = 1.0
	camera.snap()
	for i in 12:
		await process_frame
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _different(a: Image, b: Image) -> int:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 3.0 / 255.0:
				count += 1
	return count
