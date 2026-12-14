extends SceneTree
# M13 (ficha ruta/pasos/M13_foto_estudio.md): la foto del estudio en la ventana (main.gd + studio_panel.gd).
# Lente en mm; ortográfica (alejar la cámara no cambia el tamaño); PNG a 2× = el doble, 4× con tope y memoria medida;
# hoja de giro (4 vistas, fondo transparente); cada modo de dibujo da lo que debe; al salir, cámara y resplandor como
# estaban. Con ventana. También con Mobile: añadir --rendering-method mobile tras --path pruebas/godot.
# Uso: (ulimit -v 4000000; timeout 120 godot --path pruebas/godot -s probar_foto_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en StudioPhoto.render, target.size = size / 2 -> falla «2× mide el doble»; en DrawModes,
# profundidad con 0.5 - 0.5 * ahead -> falla «cabeza más clara»; normales sin to_linear -> falla «pecho azul»; arcilla
# sin la normal plana (NORMAL = …) -> falla «tramos»; en save_sheet, sin character.rotation.y -> falla «frente > lado».

const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (como probar_estudio_pestana)
const SIZE_TOL := 1  # px: el alto del personaje en ortográfica al alejar la cámara
const PERSPECTIVE_MIN := 10  # PROVISIONAL (M13): px que encoge en perspectiva al alejar 2 m (control)
const COLOR_TOL := 3.0 / 255.0  # PROVISIONAL (M13): un color exacto, leído del PNG de 8 bits
const RUN_RATIO := 2.0  # PROVISIONAL (M13): tramos de color igual del facetado ≥ esto × los de normales
const IOU_RANGE := Vector2(0.3, 0.97)  # PROVISIONAL (M13): silueta de las cajas frente a la del cuerpo
const SIDE_RATIO := 1.3  # PROVISIONAL (M13): de frente (brazos en T) ≥ esto × de lado
const OUT := "user://m13"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioPhoto: GDScript
var DrawModes: GDScript
var main: Control
var studio


func _initialize() -> void:
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	DrawModes = load(godot_dir.path_join("addons/creador/draw_modes.gd"))
	print("  MEDIDA M13: renderizador %s" % RenderingServer.get_current_rendering_method())
	main.body_view.set_glow(0.5)
	var camera: Camera3D = main.body_view.camera
	var fov_before := camera.fov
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
		_check_lens()
		await _check_ortho()
		await _check_sizes()
		await _check_sheet()
		await _check_modes()
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	check("al salir, la cámara como estaba", camera.fov == fov_before and camera.max_distance == camera.MAX_DISTANCE
		and camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "%s° %s m" % [camera.fov, camera.max_distance])
	check("al salir, el resplandor como estaba", is_equal_approx(main.body_view.get_glow(), 0.5),
		str(main.body_view.get_glow()))
	main.body_view.set_glow(0.0)
	for name: String in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(OUT.path_join(name))
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_lens() -> void:
	var wide: float = StudioPhoto.fov_for(24.0)
	var tele: float = StudioPhoto.fov_for(135.0)
	check("24 mm → 53,1° y 135 mm → 10,2°", absf(wide - 53.13) < 0.01 and absf(tele - 10.16) < 0.01, "%.2f° %.2f°" % [wide, tele])
	studio.set_lens(135.0, false)
	var camera: Camera3D = studio.view.camera
	print("  MEDIDA M13: con 135 mm la cámara está a %.2f m" % camera.distance)
	check("con 135 mm la cámara se aleja más de 8 m", camera.distance > camera.MAX_DISTANCE and absf(camera.fov - tele) < 0.01)
	var capped: Vector2i = StudioPhoto.photo_size(Vector2i(1500, 1000), 4.0)
	var thin: Vector2i = StudioPhoto.photo_size(Vector2i(2000, 100), 4.0)
	check("tope de tamaño (píxeles y lado)", capped == Vector2i(3547, 2364) and capped.x * capped.y <= StudioPhoto.MAX_PIXELS
		and thin == Vector2i(4096, 204) and StudioPhoto.photo_size(Vector2i(500, 400), 2.0) == Vector2i(1000, 800),
		"%s %s" % [capped, thin])


func _check_ortho() -> void:
	studio.set_draw_mode("silueta")
	var heights := []
	for ortho: bool in [true, false]:
		studio.set_lens(50.0, ortho)
		var camera: Camera3D = studio.view.camera
		var near: Image = await studio.render_image()
		camera.position += camera.basis.z * 2.0  # alejar sin tocar size
		var far: Image = await studio.render_image()
		heights.append([near.get_used_rect().size.y, far.get_used_rect().size.y])
	print("  MEDIDA M13: alto al alejar 2 m: ortográfica %s, perspectiva %s px" % [heights[0], heights[1]])
	check("ortográfica: alejar no cambia el tamaño", absi(heights[0][0] - heights[0][1]) <= SIZE_TOL, str(heights[0]))
	check("perspectiva: alejar lo encoge (control)", heights[1][0] - heights[1][1] >= PERSPECTIVE_MIN, str(heights[1]))
	studio.set_lens(50.0, false)
	studio.set_draw_mode("normal")


func _check_sizes() -> void:
	var images := {}
	for scale: float in [1.0, 2.0]:
		var path := OUT.path_join("x%d.png" % scale)
		var error: Error = await studio.save_png(path, scale)
		images[scale] = Image.load_from_file(ProjectSettings.globalize_path(path)) if error == OK else null
	if images[1.0] == null or images[2.0] == null:
		check("guardar a 1× y 2×", false)
		return
	var one: Image = images[1.0]
	var two: Image = images[2.0]
	check("2× mide el doble", two.get_size() == one.get_size() * 2, "%s → %s" % [one.get_size(), two.get_size()])
	var rect_one := one.get_used_rect()
	var rect_two := two.get_used_rect()
	var gap := (Vector2(rect_two.position) / 2.0 - Vector2(rect_one.position)).length() \
		+ (Vector2(rect_two.size) / 2.0 - Vector2(rect_one.size)).length()
	check("2×: el mismo encuadre", gap <= 4.0, "%s / %s" % [rect_one, rect_two])
	check("2×: esquinas transparentes", _corners(two) == 0.0)
	var base := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var peak := {"video": base, "on": true}
	_sample(peak)
	var error: Error = await studio.save_png(OUT.path_join("x4.png"), 4.0)
	peak["on"] = false
	var expected: Vector2i = StudioPhoto.photo_size(studio.view.viewport.size, 4.0)
	print("  MEDIDA M13: 4× = %s (vista %s); vídeo +%.0f MB (pico)" % [studio.last_size, studio.view.viewport.size,
		(peak["video"] - base) / 1048576.0])
	check("4×: guardada, con su tamaño y el tope", error == OK and studio.last_size == expected
		and maxi(expected.x, expected.y) <= StudioPhoto.MAX_SIDE and expected.x * expected.y <= StudioPhoto.MAX_PIXELS,
		str(studio.last_size))
	base = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	peak = {"video": base, "on": true}
	_sample(peak)
	var top: Vector2i = StudioPhoto.photo_size(Vector2i(2, 1), 99999.0)  # lo más grande que se dibuja
	var biggest: Image = await StudioPhoto.render(studio.view.camera, top, studio.view.viewport)
	peak["on"] = false
	print("  MEDIDA M13: en el tope %s: vídeo +%.0f MB (pico); imagen en RAM %.0f MB; pico de memoria de Godot %.0f MB" % [
		top, (peak["video"] - base) / 1048576.0, top.x * top.y * 4 / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0])
	check("en el tope, la imagen sale", biggest != null and biggest.get_size() == top)


func _check_sheet() -> void:
	var path := OUT.path_join("hoja.png")
	var error: Error = await studio.save_sheet(path, 1.0)
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(path)) if error == OK else null
	check("guardar la hoja de giro", sheet != null, error_string(error))
	check("el personaje vuelve de frente", studio.character.rotation.y == 0.0)
	if sheet == null:
		return
	var count: int = StudioPhoto.SHEET_YAWS.size()
	var gap: int = StudioPhoto.SHEET_GAP
	var cell := (sheet.get_width() - gap * (count - 1)) / count
	check("%d vistas del mismo ancho" % count, cell > 0 and cell * count + gap * (count - 1) == sheet.get_width(),
		"%dx%d" % [sheet.get_width(), sheet.get_height()])
	check("hoja: esquinas transparentes", _corners(sheet) == 0.0)
	var widths := []
	var gaps_clear := true
	for i in count:
		var start := i * (cell + gap)
		widths.append(_opaque_columns(sheet, start, start + cell))
		if i < count - 1:
			gaps_clear = gaps_clear and _opaque_columns(sheet, start + cell, start + cell + gap) == 0
	print("  MEDIDA M13: hoja %dx%d, ancho con personaje por vista %s" % [sheet.get_width(), sheet.get_height(), widths])
	check("cada vista tiene personaje", widths.min() > 0, str(widths))
	check("los huecos, transparentes", gaps_clear)
	check("de frente (brazos en T) más ancho que de lado", widths[0] >= widths[2] * SIDE_RATIO, str(widths))


func _check_modes() -> void:
	var meshes: Array = studio.modes.meshes
	var originals := meshes.map(func(mesh: MeshInstance3D) -> Material: return mesh.material_override)
	var shots := {}
	var hidden := false
	for mode: String in ["silueta", "contorno", "plano", "facetado", "cajas", "normales"]:
		check("modo %s" % mode, studio.set_draw_mode(mode))
		shots[mode] = await studio.render_image()
		if mode in ["facetado", "normales"]:  # a 4×, las caras se ven de varios píxeles
			shots[mode + "_4x"] = await studio.render_image(4.0)
		hidden = hidden or (mode == "cajas" and meshes.all(func(mesh: MeshInstance3D) -> bool: return not mesh.visible))
	check("con un modo, sin resplandor", main.body_view.get_glow() == 0.0)
	var chest := _screen_of("Chest")
	_check_silhouette(shots["silueta"])
	_check_lines(shots["contorno"])
	var color: Color = shots["plano"].get_pixelv(chest)
	var material: ShaderMaterial = originals[0]
	var wanted := [material.get_shader_parameter("skin_color"), material.get_shader_parameter("garment_color")]
	print("  MEDIDA M13: color plano en el pecho %s; piel %s, prenda %s" % [color, wanted[0], wanted[1]])
	check("color plano: el pecho del color de la piel o de la prenda", wanted.any(func(c: Color) -> bool:
		return _same(color, c)), str(color))
	var facets := _mean_run(shots["facetado_4x"])
	var smooth := _mean_run(shots["normales_4x"])
	print("  MEDIDA M13: tramos de color igual: facetado %.2f px, normales %.2f px" % [facets, smooth])
	check("facetado: tramos de color igual largos (caras planas)", facets >= smooth * RUN_RATIO, "%.2f / %.2f" % [facets, smooth])
	_check_boxes(shots["cajas"], shots["silueta"], chest, hidden)
	var normal: Color = shots["normales"].get_pixelv(chest)
	print("  MEDIDA M13: normal en el pecho %s" % normal)
	check("normales: el pecho, de frente, azul", normal.b > 0.85 and absf(normal.r - 0.5) < 0.15 and absf(normal.g - 0.5) < 0.15,
		str(normal))
	await _check_depth()
	studio.set_draw_mode("normal")
	var back := true
	for i in meshes.size():
		back = back and meshes[i].material_override == originals[i] and meshes[i].visible
	check("«Normal» devuelve materiales y mallas", back and studio.modes.boxes.all(func(box: Node3D) -> bool: return not box.visible))
	check("en «Normal», el resplandor vuelve", is_equal_approx(main.body_view.get_glow(), 0.5))


func _check_silhouette(image: Image) -> void:
	var colors := {}
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.5:
				colors[Color(c.r, c.g, c.b)] = true
	var ink: Color = DrawModes.INK
	check("silueta: un solo color, el de la tinta", colors.size() == 1 and _same(colors.keys()[0], ink), str(colors.keys().slice(0, 3)))


func _check_lines(image: Image) -> void:
	var white := 0
	var dark := 0
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a <= 0.5:
				continue
			total += 1
			white += 1 if minf(c.r, minf(c.g, c.b)) > 0.98 else 0
			dark += 1 if maxf(c.r, maxf(c.g, c.b)) < 0.2 else 0
	print("  MEDIDA M13: contorno: blanco %d, línea %d, otros %d de %d px" % [white, dark, total - white - dark, total])
	check("contorno: blanco con línea oscura", white > total / 2 and dark > total / 200 and white + dark == total)


func _check_boxes(boxes: Image, body: Image, chest: Vector2i, hidden: bool) -> void:
	var count: int = studio.modes.boxes.size()
	check("cajas: al menos 15", count >= 15, str(count))
	check("cajas: las mallas, ocultas", hidden)
	check("cajas: el pecho, opaco", boxes.get_pixelv(chest).a == 1.0)
	var both := 0
	var either := 0
	for y in body.get_height():
		for x in body.get_width():
			var a := boxes.get_pixel(x, y).a > 0.5
			var b := body.get_pixel(x, y).a > 0.5
			both += 1 if a and b else 0
			either += 1 if a or b else 0
	var iou := float(both) / maxi(either, 1)
	print("  MEDIDA M13: cajas %d, coincidencia con la silueta del cuerpo %.3f" % [count, iou])
	check("cajas: parecida a la del cuerpo, pero otra", iou >= IOU_RANGE.x and iou <= IOU_RANGE.y, "%.3f" % iou)


## Desde arriba la cabeza está más cerca que los pies: más clara. Todo gris.
func _check_depth() -> void:
	var camera = studio.view.camera
	camera.pitch = 45.0
	camera.snap()
	studio.set_draw_mode("profundidad")
	var image: Image = await studio.render_image()
	var head := image.get_pixelv(_screen_of("Head"))
	var foot := image.get_pixelv(_screen_of("LeftFoot"))
	var gray := true
	var levels := {}
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.5:
				gray = gray and c.r == c.g and c.g == c.b
				levels[c.r] = true
	print("  MEDIDA M13: profundidad: cabeza %.3f, pie %.3f, %d grises" % [head.r, foot.r, levels.size()])
	check("profundidad: todo gris", gray)
	check("profundidad: un degradado", levels.size() >= 20, str(levels.size()))
	check("profundidad: desde arriba, la cabeza más clara que el pie", head.r > foot.r + 0.05, "%.3f / %.3f" % [head.r, foot.r])
	camera.pitch = 10.0
	camera.snap()


func _screen_of(bone: String) -> Vector2i:
	var at: Vector2 = studio.view.camera.unproject_position(studio._posed_heads()[studio.skeleton.find_bone(bone)])
	return Vector2i(at.round())


## Largo medio de los tramos de color igual en cada fila (solo lo opaco).
func _mean_run(image: Image) -> float:
	var runs := 0
	var pixels := 0
	for y in image.get_height():
		var last := Color(-1, -1, -1)
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a <= 0.5:
				last = Color(-1, -1, -1)
				continue
			pixels += 1
			if c != last:
				runs += 1
			last = c
	return float(pixels) / maxi(runs, 1)


func _opaque_columns(image: Image, from: int, to: int) -> int:
	var columns := 0
	for x in range(from, to):
		for y in image.get_height():
			if image.get_pixel(x, y).a > 0.0:
				columns += 1
				break
	return columns


func _corners(image: Image) -> float:
	var w := image.get_width() - 1
	var h := image.get_height() - 1
	return [image.get_pixel(0, 0).a, image.get_pixel(w, 0).a, image.get_pixel(0, h).a, image.get_pixel(w, h).a].max()


func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= COLOR_TOL and absf(a.g - b.g) <= COLOR_TOL and absf(a.b - b.b) <= COLOR_TOL


## Picos de memoria mientras se dibuja la foto grande (se llama sin await: corre a la vez).
func _sample(peak: Dictionary) -> void:
	while peak["on"]:
		peak["video"] = maxf(peak["video"], Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		await process_frame
