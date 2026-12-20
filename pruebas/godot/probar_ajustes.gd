extends SceneTree
# Paso IU.9: diálogo «Ajustes» (godot/app/settings_dialog.gd): tema, tamaño de la interfaz y «Reducir animaciones»,
# aplicados al momento y guardados en user://ajustes.cfg (settings_file.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_ajustes.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: quitar «if instant: snap()» de orbit_camera.gd -> falla la 5; no buscar el más cercano de
# SCALES en get_ui_scale -> falla la 4.
# Paso SL.6 (las 7): luz de vista previa. Sin ajuste, «estudio» = la luz de antes (LIGHT_ANGLES, energía 1, sin
# contraluz ni ambiente); un estilo de serie desde el diálogo se aplica (color, contraluz, relleno, resplandor) y se
# recuerda al reiniciar; un deslizador pasa a «Personalizado»; «Volver al de serie»; valores rotos se recortan.
# Que detecta el fallo: en BodyView.set_preview_light, quitar «back_light.visible = …» -> falla la 7 del contraluz.

var failures := 0
var Main: GDScript
var Settings: GDScript


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	Main = load(godot_dir.path_join("app/main.gd"))
	Settings = load(godot_dir.path_join("app/settings_file.gd"))
	var file := ProjectSettings.globalize_path(Settings.PATH)
	DirAccess.remove_absolute(file)
	var screen: float = Settings.nearest_scale(DisplayServer.screen_get_scale())

	# 1. Sin archivo: valores por defecto.
	var main: Control = await _start()
	check("1 sin archivo: oscuro, tamaño de la pantalla, sin reducir",
		main.dark and is_equal_approx(main.ui_scale, screen) and not main.reduce_motion
		and is_equal_approx(root.content_scale_factor, screen) and not main.body_view.camera.instant,
		"%s %s %s" % [main.dark, main.ui_scale, main.reduce_motion])

	# 2. Desde el diálogo: se aplican al momento y se guardan.
	main.open_settings()
	check("2 al 100 % no hay aviso de tamaño", not main.settings.scale_warning.visible)
	main.settings.theme_option.select(1)
	main.settings.theme_option.item_selected.emit(1)
	main.settings.scale_option.select(3)
	main.settings.scale_option.item_selected.emit(3)
	main.settings.reduce_box.button_pressed = true
	check("2 a más del 100 % avisa (menos nítido, panel cortado)", main.settings.scale_warning.visible)
	main.settings.hide()
	check("2 Claro cambia el tema y el sol/luna", not main.dark
		and main.menu_items[main.THEME_ITEM].tooltip_text == "Pasar al tema oscuro", main.menu_items[main.THEME_ITEM].tooltip_text)
	check("2 125 % escala la ventana", is_equal_approx(root.content_scale_factor, 1.25), str(root.content_scale_factor))
	check("2 Reducir pone la cámara de golpe", main.body_view.camera.instant)
	check("2 los tres quedan en el archivo", not Settings.get_dark() and is_equal_approx(Settings.get_ui_scale(), 1.25)
		and Settings.get_reduce_motion())
	await process_frame  # liberar en el mismo fotograma en que se cierra el diálogo hace caer a Godot
	main.free()

	# 3. Reinicio: un main nuevo los lee.
	root.content_scale_factor = 1.0
	main = await _start()
	check("3 al reiniciar sigue igual", not main.dark and is_equal_approx(root.content_scale_factor, 1.25)
		and main.body_view.camera.instant)

	# 5. Con Reducir, el encuadre llega sin esperar fotogramas; sin Reducir, no.
	var camera: Camera3D = main.body_view.camera
	camera.frame(AABB(Vector3(0.5, 0, 0), Vector3(1, 3, 1)), 1.0)
	check("5 con Reducir, frame() llega de golpe", camera.target.is_equal_approx(camera.goal_target))
	main.set_reduce_motion(false)
	camera.frame(AABB(Vector3(-0.5, 0, 0), Vector3(1, 1, 1)), 1.0)
	check("5 sin Reducir, la cámara llega poco a poco", not camera.target.is_equal_approx(camera.goal_target))

	# 7. SL.6: luz de vista previa.
	main = await _check_light(main)
	main.set_reduce_motion(true)

	# 6. El sol/luna y el diálogo van a la par.
	main.menu_items[main.THEME_ITEM].pressed.emit()
	main.open_settings()
	check("6 el diálogo enseña el tema del sol/luna", main.dark and main.settings.theme_option.selected == 0)
	main.settings.hide()
	await process_frame
	main.free()

	# 4. Archivos rotos o fuera de rango.
	_write_text(file, "esto no es [un archivo de ajustes\n= = =")
	root.content_scale_factor = 1.0
	main = await _start()
	check("4 archivo roto: valores por defecto y arranca", main.dark and is_equal_approx(main.ui_scale, screen)
		and not main.reduce_motion and main.body_view.error == "")
	main.free()
	_write_text(file, "[interfaz]\ntamano=3.0\nreducir_animaciones=7\n")
	check("4 tamaño 3,0 → 1,5", is_equal_approx(Settings.get_ui_scale(), 1.5), str(Settings.get_ui_scale()))
	check("4 reducir = 7 → no", not Settings.get_reduce_motion())
	_write_text(file, "[interfaz]\ntamano=1.2\n")
	check("4 tamaño 1,2 → 1,25 (el más cercano)", is_equal_approx(Settings.get_ui_scale(), 1.25), str(Settings.get_ui_scale()))
	_write_text(file, "[interfaz]\ntamano=\"abc\"\n")
	check("4 tamaño \"abc\" → el de la pantalla", is_equal_approx(Settings.get_ui_scale(), screen), str(Settings.get_ui_scale()))

	DirAccess.remove_absolute(file)  # otras pruebas suponen oscuro y 100 %
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures > 0 else 0)


## Paso SL.6: la luz de vista previa (de serie, desde el diálogo, recordada y recortada).
func _check_light(main: Control) -> Control:
	var view = main.body_view
	check("7 sin ajuste, «estudio»: la luz de antes", view.light.rotation_degrees.is_equal_approx(view.LIGHT_ANGLES)
		and is_equal_approx(view.light.light_energy, 1.0) and not view.back_light.visible
		and view.environment.ambient_light_energy == 0.0, str(view.light.rotation_degrees))
	var dialog = main.settings
	main.open_settings()
	var index: int = Settings.PreviewLight.NAMES.keys().find("atardecer")
	dialog.light_option.select(index)
	dialog.light_option.item_selected.emit(index)
	var sunset: Dictionary = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/preview_light.gd")).preset("atardecer")
	check("7 «Atardecer» se aplica: color, contraluz, relleno y resplandor", view.light.light_color.is_equal_approx(sunset["color"])
		and view.back_light.visible and is_equal_approx(view.back_light.light_energy, sunset["contraluz"])
		and is_equal_approx(view.environment.ambient_light_energy, sunset["relleno"])
		and is_equal_approx(view.get_glow(), sunset["resplandor"]), str(main.preview_light))
	check("7 y se guarda", Settings.get_preview_light()["color"].is_equal_approx(sunset["color"]))
	(dialog.light_controls["altura"] as HSlider).value = 70.0
	check("7 un deslizador cambia la luz y pasa a «Personalizado»", is_equal_approx(view.light.rotation_degrees.x, -70.0)
		and dialog.light_option.selected == dialog.light_option.item_count - 1)
	dialog.hide()
	await process_frame
	main.free()
	main = await _start()
	view = main.body_view
	check("7 al reiniciar, la misma luz", is_equal_approx(view.light.rotation_degrees.x, -70.0) and view.back_light.visible)
	main.open_settings()
	check("7 el diálogo la enseña", is_equal_approx((main.settings.light_controls["altura"] as HSlider).value, 70.0))
	for child in main.settings.find_children("*", "Button", true, false):
		if child.text == "Volver al de serie":
			child.pressed.emit()
	check("7 «Volver al de serie»: «estudio»", view.light.rotation_degrees.is_equal_approx(view.LIGHT_ANGLES)
		and not view.back_light.visible and main.settings.light_option.selected == 0)
	main.settings.hide()
	await process_frame
	var clean: Dictionary = Settings.PreviewLight.clean({"altura": 500, "color": "rojo", "contraluz": -3})
	check("7 valores rotos: al rango o de serie", clean["altura"] == 85.0 and clean["color"] == Color(1, 1, 1) and clean["contraluz"] == 0.0)
	return main


func _start() -> Control:
	var main: Control = Main.new()
	root.add_child(main)
	await process_frame
	return main


func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func check(text: String, ok: bool, detail := "") -> void:
	if ok:
		print("  bien  ", text)
	else:
		failures += 1
		print("  FALLO ", text, "  ", detail)
