extends SceneTree
# M54f (ruta/pasos/M54f_rejilla_perspectiva.md): rejilla de perspectiva en el Estudio (StudioScene, studio_view.gd y la
# sección «Escena» del panel). Sin mirar imágenes: se leen píxeles.
# - Núcleo: el horizonte cae donde Camera3D.unproject_position pone un punto lejano a la altura del ojo (perspectiva,
#   dos lentes); en ortográfica no hay horizonte (sin punto de fuga) y las líneas salen paralelas; tamaño del cuadro;
#   la capa es transparente fuera de las líneas.
# - Estudio (con ventana): la rejilla en la escena, no sale en la foto por defecto y sí al elegirlo, el personaje la
#   tapa, capa «rejilla» aparte (también en el .ora, arriba y oculta), y al salir se va y al volver vuelve.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_rejilla_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en StudioView._hide_reference, no ocultar la rejilla -> falla «la foto no lleva la rejilla por defecto».

const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (como probar_capas_estudio)
const HORIZON_TOL := 0.5  # PROVISIONAL (M54f): px entre horizon_y y unproject_position (medido: 0,000 con 10° y 40°)
const CELL_TOL := 1.5  # PROVISIONAL (M54f): px entre el paso de las líneas y cuadro × px por metro (medido: 0,0)
const COLOR_TOL := 0.02  # como M54e: el personaje igual con y sin la rejilla detrás
const SIZE := Vector2i(800, 600)
const OUT := "user://m54f"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioScene: GDScript
var main: Control
var studio
var panel


func _initialize() -> void:
	StudioScene = load(godot_dir.path_join("addons/creador/studio_scene.gd"))
	DirAccess.make_dir_recursive_absolute(OUT)
	await _check_core()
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
	panel = main.studio_panel
	studio = panel.studio
	check("entrar en el estudio", panel.is_open())
	if panel.is_open():
		for f in 3:
			await process_frame
		await _check_studio()
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	_clean(OUT)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_core() -> void:
	var viewport := SubViewport.new()
	viewport.size = SIZE
	root.add_child(viewport)
	await process_frame  # en _initialize la raíz aún no está en el árbol
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.current = true
	for setup: Array in [[10.0, Vector3(-1.0, 0.6, 8.0), Vector3(0.0, 1.2, 0.0)], [40.0, Vector3(0.3, 1.5, 3.0), Vector3(0.0, 0.9, 0.0)]]:
		camera.fov = setup[0]
		camera.look_at_from_position(setup[1], setup[2])
		var look := -camera.global_basis.z
		look.y = 0.0
		var far: Vector3 = camera.global_position + look.normalized() * 1000.0
		var expected := camera.unproject_position(far).y
		var y: float = StudioScene.horizon_y(camera, SIZE)
		print("  MEDIDA M54f: horizonte con fov %.0f: %.3f px (unproject_position: %.3f)" % [setup[0], y, expected])
		check("horizonte = punto lejano a la altura del ojo (fov %.0f)" % setup[0], absf(y - expected) < HORIZON_TOL)
		var layer: Image = StudioScene.grid_layer(camera, SIZE, 0.5)
		check("capa: el horizonte dibujado a esa altura", _same(layer.get_pixel(SIZE.x / 2, roundi(y)), StudioScene.HORIZON_COLOR))
		_check_only_lines(layer, "perspectiva")
	var gaps := _gaps(StudioScene.grid_layer(camera, SIZE, 0.5))
	check("perspectiva: las líneas se juntan hacia el horizonte", gaps.size() == 2 and gaps[0] < gaps[1] - 2.0, str(gaps))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0
	camera.look_at_from_position(Vector3(0.0, 3.0, 3.0), Vector3(0.0, 0.0, 0.0))
	check("ortográfica: sin horizonte (no hay punto de fuga)", is_nan(StudioScene.horizon_y(camera, SIZE)))
	for cell: float in [0.5, 1.0]:
		var layer: Image = StudioScene.grid_layer(camera, SIZE, cell)
		var steps := _gaps(layer)
		var expected := cell * SIZE.y / camera.size  # KEEP_HEIGHT: el alto de la imagen son camera.size metros
		print("  MEDIDA M54f: ortográfica, cuadro %.1f m: pasos %s px (esperado %.2f)" % [cell, steps, expected])
		check("ortográfica: líneas paralelas y cuadro de %.1f m" % cell, steps.size() == 2
			and absf(steps[0] - expected) < CELL_TOL and absf(steps[1] - expected) < CELL_TOL)
		_check_only_lines(layer, "ortográfica")
	var scene = StudioScene.new()
	scene.set_grid_cell(99.0)
	check("cuadro con tope", scene.grid["cell"] == StudioScene.MAX_CELL)
	viewport.free()


## Transparente fuera de las líneas: casi toda la capa con alfa 0 y lo demás, solo los colores de la rejilla.
func _check_only_lines(layer: Image, label: String) -> void:
	var empty := 0
	var others := 0
	for y in range(0, layer.get_height(), 3):
		for x in range(0, layer.get_width(), 3):
			var c := layer.get_pixel(x, y)
			if c.a == 0.0:
				empty += 1
			elif not _same(c, StudioScene.GRID_COLOR) and not _same(c, StudioScene.HORIZON_COLOR):
				others += 1
	var total := ceili(layer.get_height() / 3.0) * ceili(layer.get_width() / 3.0)
	check("capa transparente fuera de las líneas (%s)" % label, empty > total * 0.6 and empty < total and others == 0,
		"%d de %d vacíos, %d de otro color" % [empty, total, others])


## Paso medio (px) entre las líneas de la rejilla que cruzan dos filas, una alta y una baja, de la parte con suelo.
static func _gaps(layer: Image) -> Array:
	var rows := []
	for y in range(layer.get_height() - 1, 0, -1):
		var hits := []
		for x in layer.get_width():
			if layer.get_pixel(x, y).a > 0.0:
				hits.append(x)
		if hits.size() >= 4 and hits.size() < layer.get_width() / 4:  # no una línea de lado a lado
			rows.append(float(hits[-1] - hits[0]) / (hits.size() - 1))
	if rows.size() < 20:
		return []
	return [rows[rows.size() - 10], rows[10]]  # arriba (lejos) y abajo (cerca)


func _check_studio() -> void:
	var plain: Image = await studio.render_image(1.0)
	panel.set_grid(true)
	check("panel: pone la rejilla", studio.scene.grid_node != null and studio.scene.grid_node.get_parent().name == "escena_estudio")
	var size: Vector2i = studio.view.viewport.size
	var layer: Image = StudioScene.grid_layer(studio.view.camera, size, studio.scene.grid["cell"])
	var spot := _spot(layer, plain, 0.0)
	var hidden: Image = await studio.render_image(1.0)
	check("la foto no lleva la rejilla por defecto", spot.x >= 0 and _around(hidden, spot) == 0.0, str(spot))
	check("después de la foto se sigue viendo", studio.scene.grid_node.visible)
	panel.set_grid_in_photo(true)
	var shown: Image = await studio.render_image(1.0)
	check("con «Sale en la foto», sí (donde la capa)", spot.x >= 0 and _around(shown, spot) > 0.0, str(spot))
	var body := _spot(layer, plain, 1.0)
	var gap := _gap(plain.get_pixelv(body), shown.get_pixelv(body)) if body.x >= 0 else 1.0
	print("  MEDIDA M54f: diferencia del personaje con la rejilla detrás %.4f" % gap)
	check("el personaje tapa la rejilla", gap < COLOR_TOL, str(body))
	await _check_layers()
	var view: SubViewportContainer = studio.view
	studio.leave()
	check("al salir se va", view.viewport.find_children("rejilla", "", true, false).is_empty())
	check("entra otra vez", studio.enter(view) == OK)
	panel._on_entered(OK)
	check("al volver, vuelve", studio.scene.grid_node != null and studio.scene.grid_node.is_inside_tree())
	panel.set_grid_in_photo(false)
	panel.set_grid(false)
	check("quitar", studio.scene.grid_node == null)


func _check_layers() -> void:
	var folder := OUT.path_join("capas")
	var file: String = studio.grid_file()
	check("capas con la rejilla", await studio.save_layers(folder, 1.0) == OK and FileAccess.file_exists(folder.path_join(file)))
	var color := Image.load_from_file(folder.path_join("1_color.png"))
	var grid := Image.load_from_file(folder.path_join(file))
	check("la capa de la rejilla mide lo mismo", grid != null and color != null and grid.get_size() == color.get_size())
	if grid != null:
		grid.convert(Image.FORMAT_RGBA8)
		_check_only_lines(grid, "Estudio, sin el personaje")
	_clean(folder)
	var ora := OUT.path_join("capas.ora")
	var saved: Error = await studio.save_layers_ora(ora, 1.0)
	var stack := _ora_stack(ora)
	check("el .ora la lleva, arriba y oculta", saved == OK and stack.find("name=\"rejilla\"") >= 0
		and stack.find("name=\"rejilla\"") < stack.find("name=\"color\"")
		and stack.contains("name=\"rejilla\" src=\"data/7_rejilla.png\" visibility=\"hidden\""), stack.left(300))
	DirAccess.remove_absolute(ora)
	panel.set_grid(false)
	check("sin rejilla, sin su capa", await studio.save_layers(folder, 1.0) == OK and not FileAccess.file_exists(folder.path_join(file)))
	_clean(folder)
	panel.set_grid(true)


## Un píxel con línea en la capa (lejos del borde) donde la foto sin rejilla tiene alfa alpha; (-1, -1) si no hay.
static func _spot(layer: Image, photo: Image, alpha: float) -> Vector2i:
	for y in range(photo.get_height() - 3, 2, -1):
		for x in range(2, photo.get_width() - 2):
			if layer.get_pixel(x, y).a > 0.0 and _around(photo, Vector2i(x, y), alpha == 1.0) == alpha:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## El alfa mayor (o, con lowest, el menor) en los 3 × 3 píxeles alrededor de at.
static func _around(image: Image, at: Vector2i, lowest := false) -> float:
	var result := 1.0 if lowest else 0.0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var a := image.get_pixelv(at + Vector2i(dx, dy)).a
			result = minf(result, a) if lowest else maxf(result, a)
	return result


static func _ora_stack(path: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return ""
	var text := zip.read_file("stack.xml").get_string_from_utf8()
	zip.close()
	return text


## Igual en 8 bits por canal (lo que guarda la capa).
static func _same(a: Color, b: Color) -> bool:
	return _gap(a, b) < 1.0 / 255.0


static func _gap(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))


static func _clean(folder: String) -> void:
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for sub: String in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(sub))
	DirAccess.remove_absolute(folder)
