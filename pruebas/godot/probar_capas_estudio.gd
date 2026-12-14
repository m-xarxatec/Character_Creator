extends SceneTree
# M54a (ficha ruta/pasos/M54a_capas_png.md): «Guardar capas» del Estudio (main.gd + studio_panel.gd). Las líneas sin
# el papel (StudioPhoto.lines_only); seis PNG del mismo encuadre, solo el personaje sobre transparente aunque haya un
# objeto y un fondo liso; líneas solo de tinta; silueta de un color; al acabar, modo, objeto y fondo como estaban.
# Con ventana.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_capas_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: sin scene.detach() en StudioView.save_layers -> falla «mismo sitio que la referencia» (el fondo
# liso llena la imagen).

const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (como probar_foto_estudio)
const RECT_TOL := 4  # PROVISIONAL (M54a): px entre el rectángulo opaco de cada capa y el de la silueta de referencia
const OUT := "user://m54a"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioPhoto: GDScript
var DrawModes: GDScript
var main: Control
var studio


func _initialize() -> void:
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	DrawModes = load(godot_dir.path_join("addons/creador/draw_modes.gd"))
	_check_lines_only()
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
	studio = main.studio_panel.studio
	check("entrar en el estudio", main.studio_panel.is_open())
	if main.studio_panel.is_open():
		for f in 3:
			await process_frame
		await _check_layers()
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	for folder: String in DirAccess.get_directories_at(OUT):
		for name: String in DirAccess.get_files_at(OUT.path_join(folder)):
			DirAccess.remove_absolute(OUT.path_join(folder).path_join(name))
		DirAccess.remove_absolute(OUT.path_join(folder))
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## 1. Blanco, tinta, gris medio y transparente.
func _check_lines_only() -> void:
	var ink: Color = DrawModes.INK
	var image := Image.create_empty(4, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color.WHITE)
	image.set_pixel(1, 0, ink)
	image.set_pixel(2, 0, Color(0.5, 0.5, 0.5))
	image.set_pixel(3, 0, Color(0, 0, 0, 0))
	var lines: Image = StudioPhoto.lines_only(image, ink)
	var alphas := []
	for x in 4:
		alphas.append(lines.get_pixel(x, 0).a8)
	print("  MEDIDA M54a: alfa de las líneas (blanco, tinta, gris, transparente) %s" % [alphas])
	check("líneas: el blanco se va y la tinta queda", alphas[0] == 0 and alphas[1] == 255 and alphas[3] == 0, str(alphas))
	check("líneas: el gris, a medias y del color de la tinta", alphas[2] > 64 and alphas[2] < 192
		and lines.get_pixel(2, 0).r8 == ink.r8, str(lines.get_pixel(2, 0)))


func _check_layers() -> void:
	studio.set_draw_mode("silueta")
	var reference: Image = await studio.render_image()
	var wanted: Rect2i = reference.get_used_rect()
	studio.set_draw_mode("plano")
	studio.scene.add_prop("cubo")
	studio.scene.set_background("liso", Color(0.55, 0.7, 0.9), Color(0.95, 0.93, 0.88))
	var folder := OUT.path_join("capas")
	var start := Time.get_ticks_msec()
	var error: Error = await studio.save_layers(folder, 1.0)
	print("  MEDIDA M54a: capas a 1× en %d ms" % (Time.get_ticks_msec() - start))
	check("guardar las capas", error == OK, error_string(error))
	var layers := {}
	for i in StudioPhoto.LAYERS.size():
		var name: String = StudioPhoto.LAYERS[i][0]
		var path := ProjectSettings.globalize_path(folder.path_join("%d_%s.png" % [i + 1, name]))
		layers[name] = Image.load_from_file(path) if FileAccess.file_exists(path) else null
	check("%d capas" % StudioPhoto.LAYERS.size(), layers.values().all(func(image: Image) -> bool: return image != null),
		str(layers.keys().filter(func(key: String) -> bool: return layers[key] == null)))
	if layers.values().has(null):
		return
	var size: Vector2i = reference.get_size()
	check("todas del tamaño de la vista", layers.values().all(func(image: Image) -> bool: return image.get_size() == size))
	for name: String in layers:
		var rect: Rect2i = layers[name].get_used_rect()
		var off := maxi(maxi(absi(rect.position.x - wanted.position.x), absi(rect.position.y - wanted.position.y)),
			maxi(absi(rect.end.x - wanted.end.x), absi(rect.end.y - wanted.end.y)))
		print("  MEDIDA M54a: %s: rectángulo %s, %d px de la referencia %s" % [name, rect, off, wanted])
		check("%s: el personaje en el mismo sitio que la referencia, sin fondo ni objeto" % name, off <= RECT_TOL, str(off))
	_check_ink(layers["lineas"], layers["silueta"])
	check("después, el modo de antes", studio.draw_mode == "plano", studio.draw_mode)
	check("después, el objeto y el fondo siguen", studio.scene.nodes.size() == 1 and not studio.view.viewport.transparent_bg)
	studio.set_draw_mode("normal")
	studio.scene.remove_prop(0)
	studio.scene.set_background("transparente", Color.BLACK, Color.BLACK)


## Líneas: solo tinta y menos que la silueta; silueta: un solo color.
func _check_ink(lines: Image, silhouette: Image) -> void:
	var ink: Color = DrawModes.INK
	var line_px := 0
	var shape_px := 0
	var other_ink := 0
	var colors := {}
	for y in lines.get_height():
		for x in lines.get_width():
			var c := lines.get_pixel(x, y)
			if c.a > 0.0:
				line_px += 1
				other_ink += 0 if c.r8 == ink.r8 and c.g8 == ink.g8 and c.b8 == ink.b8 else 1
			var s := silhouette.get_pixel(x, y)
			if s.a > 0.5:
				shape_px += 1
				colors[s.to_html(false)] = true
	print("  MEDIDA M54a: líneas %d px visibles, silueta %d px" % [line_px, shape_px])
	check("líneas: solo tinta", other_ink == 0, str(other_ink))
	check("líneas: menos que la silueta (el papel se fue)", line_px > 0 and line_px < shape_px / 2, "%d / %d" % [line_px, shape_px])
	check("silueta: un solo color", colors.size() == 1, str(colors.keys().slice(0, 3)))
