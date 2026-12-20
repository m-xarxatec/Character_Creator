extends SceneTree
# D20a (ruta/pasos/D20_pieles_especiales.md): la piel transparente en la vista. Con ventana. Sin guardar capturas.
# Detrás del cuerpo, un panel azul sin luz; piel rojiza. En el centro del pecho (media de un cuadrado de BOX px):
# - con 0, casi nada de azul; con CLEAR, el azul del panel se ve a través (anime y semirrealista);
# - sin la prepasada, el contorno de las caras de atrás oscurece el pecho: con ella, más claro;
# - volver a 0 deja la imagen igual que al principio.
# Uso: (ulimit -v 8000000; timeout 300 xvfb-run -a godot --path pruebas/godot -s probar_piel_transparente_vista.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en skin_clear.gd, ALPHA_CODE con «ALPHA = 1.0;» -> falla «se ve el azul»; sin la prepasada en
# link() -> falla «la prepasada tapa el contorno de atrás».

const CELL := Vector2i(200, 200)
const CHEST := [0.0, 0.0, Vector3(0, 1.3, 0.0), 12.0]  # [yaw, pitch, objetivo, fov]: el pecho llena el centro
const BOX := 5
const CLEAR := 0.6
const SKIN := Color(0.85, 0.35, 0.25)
const BLUE_SEEN := 0.25  # PROVISIONAL (D20a): azul que tiene que subir el pecho con CLEAR (se ve el panel)
const PREPASS_GAIN := 0.1  # PROVISIONAL (D20a): cuánto más claro (suma RGB) con la prepasada que sin ella; medido 0,33 y 0,29

var failures := 0
var repo: String
var bm: GDScript
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	bm = load(repo.path_join("godot/addons/creador/body_material.gd"))
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	check("la vista carga sin error", view.error == "", view.error)
	if view.error == "":
		view.stretch = false
		view.viewport.size = CELL
		view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.camera.instant = true
		view.gaze_mode = "frente"
		view.life_on = false
		var light: Dictionary = load(repo.path_join("godot/app/preview_light.gd")).preset("estudio")
		light["resplandor"] = 0.0
		view.set_preview_light(light)
		view.viewport.add_child(_blue_panel())
		var mesh: MeshInstance3D = view.species.mesh
		for style: String in ["anime", "semirrealista"]:
			view.set_style_name(style)
			bm.set_color(mesh, "skin_color", SKIN)
			await _check_style(style, mesh)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_style(style: String, mesh: MeshInstance3D) -> void:
	var start := await _capture()
	var opaque := _chest(start)
	bm.set_skin_clear(mesh, CLEAR)
	var clear := _chest(await _capture())
	check("%s: se ve el azul a través del pecho" % style, clear.b - opaque.b > BLUE_SEEN, "%s → %s" % [opaque, clear])
	var material := mesh.material_override as ShaderMaterial
	var pre: ShaderMaterial = material.get_meta(bm.SkinClear.PRE_META)
	material.remove_meta(bm.SkinClear.PRE_META)
	bm.SkinClear.link(material)
	var without := _chest(await _capture())
	material.set_meta(bm.SkinClear.PRE_META, pre)
	bm.SkinClear.link(material)
	if style == "anime":  # SH.10: el semirrealista no lleva contorno que tapar
		var gain := (clear.r + clear.g + clear.b) - (without.r + without.g + without.b)
		check("%s: la prepasada tapa el contorno de atrás" % style, gain > PREPASS_GAIN, "%.3f" % gain)
	print("MEDIDA %s: pecho opaco %s, transparente %s, sin prepasada %s" % [style, opaque, clear, without])
	bm.set_skin_clear(mesh, 0.0)
	var back := _different(start, await _capture())
	check("%s: volver a 0 deja la imagen igual" % style, back == 0, str(back))


## Un panel azul sin luz, grande, 0,6 m detrás del cuerpo.
func _blue_panel() -> MeshInstance3D:
	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.0, 4.0)
	panel.mesh = quad
	panel.position = Vector3(0, 1.3, -0.6)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0, 0, 1)
	panel.material_override = material
	return panel


## La media del cuadrado central.
func _chest(image: Image) -> Color:
	var sum := Color(0, 0, 0, 0)
	var center := CELL / 2
	for y in range(-BOX / 2, BOX / 2 + 1):
		for x in range(-BOX / 2, BOX / 2 + 1):
			sum += image.get_pixel(center.x + x, center.y + y)
	return sum / float(BOX * BOX)


func _capture() -> Image:
	view.frame_timer.stop()
	var camera = view.camera
	camera.yaw = CHEST[0]
	camera.pitch = CHEST[1]
	camera.zoom = 1.0
	camera.goal_target = CHEST[2]
	camera.target = CHEST[2]
	camera.goal_distance = 1.0
	camera.fit_distance = 1.0
	camera.distance = 1.0
	camera.fov = CHEST[3]
	camera.snap()
	await _wait(10)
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


func check(label: String, ok: bool, detail := "") -> void:
	print(("ok     " if ok else "FALLO  ") + label + ("" if ok or detail == "" else "  -> " + detail))
	if not ok:
		failures += 1


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
