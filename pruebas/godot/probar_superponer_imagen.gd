extends SceneTree
# M57b: en «Desde imagen» el botón «Imagen» pone la imagen de origen semitransparente sobre el visor. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_superponer_imagen.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Trabaja en user://m57b y lo borra. Detecta el fallo: quitar «_refresh_overlay()» de load_image_file -> falla «el botón sale con imagen»;
# quitar el «current_mode == IMAGE and» de _refresh_overlay -> falla «en la espada no hay botón».

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var base := ProjectSettings.globalize_path("user://m57b")
	DirAccess.make_dir_recursive_absolute(base)
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var page = main.workshop_page
	var png := base.path_join("f.png")
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			img.set_pixel(x, y, Color.RED if x > 3 and x < 12 and y > 3 and y < 12 else Color(0, 0, 0, 0))
	img.save_png(png)
	page.select_mode(1)
	check("sin imagen no hay botón", not page.overlay_button.visible, "")
	check("la imagen carga", page.load_image_file(png), page.diagnosis.text)
	check("el botón sale con imagen", page.overlay_button.visible, "")
	check("empieza apagada", not page.overlay.visible, "")
	page.overlay_button.button_pressed = true
	check("encendida: se ve y es semitransparente", page.overlay.visible and page.overlay.texture != null
		and page.overlay.modulate.a > 0.0 and page.overlay.modulate.a < 1.0, "")
	check("no atrapa el ratón", page.overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE, "")
	page.select_mode(0)
	check("en la espada no hay botón ni imagen", not page.overlay_button.visible and not page.overlay.visible, "")
	page.select_mode(1)
	check("al volver sigue encendida", page.overlay.visible, "")
	page.overlay_button.button_pressed = false
	check("apagada", not page.overlay.visible, "")
	DirAccess.remove_absolute(png)
	DirAccess.remove_absolute(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		print("FALLO: ", label, " ", detail)
