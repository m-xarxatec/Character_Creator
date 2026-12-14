extends SceneTree
# M54c (ficha ruta/pasos/M54c_formatos_vineta.md): formatos de viñeta. Núcleo (frame_rect, crop_to_ratio, tope Android) y
# Estudio real: foto y capas con la proporción pedida (±1 px), «libre» sin cambios, marco que sigue al tamaño de la vista.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_formatos_vineta.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: quitar crop_to_ratio de render_image -> fallan «foto» y «capas».

const ENTER_FRAMES := 1200
var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioPhoto: GDScript
var Platform: GDScript
var main: Control


func _initialize() -> void:
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	Platform = load(godot_dir.path_join("app/platform.gd"))
	check("7 formatos, el primero libre", StudioPhoto.FORMATS.size() == 7 and StudioPhoto.FORMATS[0][1] == 0.0)
	for entry: Array in StudioPhoto.FORMATS:
		var ratio: float = entry[1]
		var image := Image.create(1200, 700, false, Image.FORMAT_RGBA8)
		var cropped: Image = StudioPhoto.crop_to_ratio(image, ratio)
		check("núcleo %s" % entry[0], ratio == 0.0 and cropped.get_size() == Vector2i(1200, 700) or _near(cropped.get_size(), ratio))
		var big: Image = StudioPhoto.crop_to_ratio(Image.create(9000, 5000, false, Image.FORMAT_RGBA8), ratio)
		var fitted: Image = StudioPhoto.fit_side(big, Platform.max_image_side("android"))
		check("Android %s <= 4096" % entry[0], maxi(fitted.get_width(), fitted.get_height()) <= 4096
			and (ratio == 0.0 or _near(fitted.get_size(), ratio, 2.0)), str(fitted.get_size()))
	var rect: Rect2i = StudioPhoto.frame_rect(Vector2i(800, 600), 3.0)
	check("marco 3:1 centrado en 800×600", rect == Rect2i(0, 166, 800, 267), str(rect))
	rect = StudioPhoto.frame_rect(Vector2i(400, 900), 3.0 / 4.0)
	check("marco se ajusta a otra vista", rect.size == Vector2i(400, 533) and rect.position == Vector2i(0, 183), str(rect))
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	main.select_tool("pose")  # IB.3: la herramienta Pose (antes, la pestaña Estudio)
	var frames := 0
	while not main.studio_panel.is_open() and frames < ENTER_FRAMES:
		await process_frame
		frames += 1
	check("entrar en el estudio", main.studio_panel.is_open())
	if main.studio_panel.is_open():
		for f in 3:
			await process_frame
		await _studio(main.studio_panel)
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	DirAccess.remove_absolute("user://m54c.ora")
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _studio(panel) -> void:
	var studio = panel.studio
	var view_size: Vector2i = panel.view.viewport.size
	var free: Image = await studio.render_image(1.0)
	check("libre 1×: tamaño de la vista", free.get_size() == view_size, str(free.get_size()))
	var free2: Image = await studio.render_image(2.0)
	check("libre 2×: la misma forma que la vista", absf(float(free2.get_width()) / free2.get_height() - float(view_size.x) / view_size.y) < 0.01)
	for i in StudioPhoto.FORMATS.size():
		panel.set_format(i)
		var ratio: float = StudioPhoto.FORMATS[i][1]
		var name: String = StudioPhoto.FORMATS[i][0]
		if ratio > 0.0:
			var want: Rect2i = StudioPhoto.frame_rect(Vector2i(panel.frame.size), ratio)
			check("marco %s dentro de la vista" % name, want.size.x > 0 and Rect2i(Vector2i.ZERO, Vector2i(panel.frame.size)).encloses(want) and _near(want.size, ratio, 2.0))
		for scale in [1.0, 2.0]:
			var image: Image = await studio.render_image(scale)
			check("foto %s %d×" % [name, scale], ratio == 0.0 or _near(image.get_size(), ratio), str(image.get_size()))
	panel.set_format(0)
	panel.set_format(5)  # 2:3
	check("save_png 2:3", await studio.save_png("user://m54c.png", 1.0) == OK and _near(studio.last_size, 2.0 / 3.0), str(studio.last_size))
	check("save_layers_ora 3:1", await _ora(panel, 6) == OK and _near(studio.last_size, 3.0), str(studio.last_size))
	check("save_layers 16:9", await _layers(panel, 4) == OK and _near(studio.last_size, 16.0 / 9.0), str(studio.last_size))
	panel.set_format(0)
	panel.frame.size = Vector2(500, 500)
	panel.set_format(1)
	var sq: Rect2i = StudioPhoto.frame_rect(Vector2i(panel.frame.size), 1.0)
	check("marco sigue el tamaño de la vista", sq.size == Vector2i(500, 500))
	panel.set_format(0)
	DirAccess.remove_absolute("user://m54c.png")


func _ora(panel, index: int) -> Error:
	panel.set_format(index)
	return await panel.studio.save_layers_ora("user://m54c.ora", 1.0)


func _layers(panel, index: int) -> Error:
	panel.set_format(index)
	var error: Error = await panel.studio.save_layers("user://capas_m54c", 1.0)
	for file in DirAccess.get_files_at("user://capas_m54c"):
		var img := Image.load_from_file("user://capas_m54c/" + file)
		check("capa %s 16:9" % file, img != null and _near(img.get_size(), 16.0 / 9.0), str(img.get_size() if img else 0))
		DirAccess.remove_absolute("user://capas_m54c/" + file)
	return error


func _near(size: Vector2i, ratio: float, slack := 1.0) -> bool:
	# ±1 px en el lado corto o largo: el recorte redondea una vez.
	var by_height := roundi(size.y * ratio)
	var by_width := roundi(size.x / ratio)
	return absi(by_height - size.x) <= slack or absi(by_width - size.y) <= slack


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
