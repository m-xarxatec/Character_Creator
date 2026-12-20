extends SceneTree
# SH.14 (ruta/pasos/SH.14_sombra_nitida.md): la sombra proyectada, nítida a cualquier distancia y también en las hojas.
# - Sin ventana: el alcance de la sombra sigue a la cámara (de cerca, del busto, de lejos con teleobjetivo: siempre hasta
#   detrás del personaje y poco más); en ortográfica, sus planos se ajustan y, al volver, son los de siempre; las cámaras de
#   las hojas de giro y de expresiones dejan al personaje entero entre near y far, y poco más; el shader de las piezas no
#   se adelanta en el mapa de sombra.
# - Con ventana (--ventana): una pieza adelantada (ranura exterior, 15 mm) no se da sombra a sí misma.
# Uso:
#   (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_sombra_nitida.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
#   (ulimit -v 8000000; timeout 120 godot [--rendering-method mobile] --path pruebas/godot -s probar_sombra_nitida.gd -- --ventana 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en BodyView, quitar «_fit_shadow()» de _process -> «alcance»; en PieceShader, quitar
# «if (!IN_SHADOW_PASS)» -> «no se da sombra a sí misma».

const DISTANCES := [1.0, 3.2, 8.0, 13.0]  # m: cara, cuerpo entero, la más lejana del editor y un teleobjetivo del estudio
const SPARE := 2.0  # m que puede sobrar por detrás del personaje (medido: 1,55)
const BODY_DEPTH := 1.0  # m: medio cuerpo de perfil con el brazo hacia la cámara, con margen
const SIZE := 96
const PULL := 0.015  # m: BodyMaterial.PIECE_PULL × la capa de ropa_exterior
const SAME := 2  # /255: la pieza adelantada, frente a la que no lo está (medido: 0)

var repo: String
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	await _check_reach()
	var piece: String = load(repo.path_join("godot/addons/creador/piece_shader.gd")).compose(true)
	_check(piece.contains("if (!IN_SHADOW_PASS) {"), "piezas: en el mapa de sombra, en su sitio")
	if "--ventana" in OS.get_cmdline_user_args():
		print("MEDIDA renderizador: ", RenderingServer.get_current_rendering_method())
		await _check_self_shadow()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check(ok: bool, text: String, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + text, " ", detail)
	if not ok:
		failures += 1


func _check_reach() -> void:
	var view = load(repo.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	var camera = view.camera
	camera.max_distance = 20.0  # como la pone el estudio para los teleobjetivos
	camera.zoom = 1.0
	for distance: float in DISTANCES:
		camera.goal_distance = distance
		camera.snap()
		await process_frame
		var behind: float = view.light.directional_shadow_max_distance - camera.distance
		print("MEDIDA a %.1f m: la sombra llega %.2f m por detrás del punto mirado" % [distance, behind])
		_check(behind >= BODY_DEPTH and behind <= SPARE, "alcance a %.1f m" % distance, "%.2f" % behind)
	_check(view.light.directional_shadow_fade_start == 1.0, "la sombra no se apaga antes de su alcance")
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	await process_frame
	_check(camera.near < camera.distance - BODY_DEPTH and camera.far > camera.distance + BODY_DEPTH and camera.far < camera.distance + 10.0,
		"ortográfica: planos justos alrededor del personaje", "%.2f a %.2f" % [camera.near, camera.far])
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	await process_frame
	_check(is_equal_approx(camera.near, 0.05) and is_equal_approx(camera.far, 4000.0), "de vuelta a la perspectiva: los de siempre")
	# Las cámaras de las hojas, con el personaje vivo en lugar del horneado.
	var studio = load(repo.path_join("godot/app/studio_view.gd")).new()
	studio.view = view
	studio.skeleton = view.species.skeleton
	studio.character = view.species.scene
	for id: String in ["_sheet_camera", "_face_camera"]:
		var sheet: Camera3D = studio.call(id)
		var away: float = sheet.global_position.z - view.species.scene.global_position.z
		_check(sheet.near <= away - BODY_DEPTH and sheet.far >= away + BODY_DEPTH and sheet.far - sheet.near <= 4.0 * SPARE,
			"%s: el personaje entero entre sus planos, y poco más" % id, "%.2f a %.2f, a %.2f m" % [sheet.near, sheet.far, away])
		sheet.free()
	studio.character = null
	view.free()


## Una esfera de pieza, con y sin adelanto, bajo una luz con sombra en diagonal: la misma imagen.
func _check_self_shadow() -> void:
	var still: Image = await _sphere(0.0)
	var pulled: Image = await _sphere(PULL)
	var worst := 0
	for y in range(SIZE / 4, SIZE * 3 / 4):
		for x in range(SIZE / 4, SIZE * 3 / 4):
			var a := still.get_pixel(x, y)
			var b := pulled.get_pixel(x, y)
			worst = maxi(worst, maxi(absi(a.r8 - b.r8), maxi(absi(a.g8 - b.g8), absi(a.b8 - b.b8))))
	print("MEDIDA pieza adelantada %.0f mm: peor píxel del centro, %d/255" % [PULL * 1000.0, worst])
	_check(worst <= SAME, "la pieza adelantada no se da sombra a sí misma", "%d/255" % worst)


func _sphere(pull: float) -> Image:
	var body_material: GDScript = load(repo.path_join("godot/addons/creador/body_material.gd"))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 1.0)
	camera.fov = 30.0
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 1.5
	light.shadow_bias = 0.03
	viewport.add_child(light)
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	mesh.mesh = ball
	body_material.apply(mesh, true, true)
	body_material.set_color(mesh, "skin_color", Color(0.4, 0.5, 0.3))
	body_material.set_outline_width(mesh, 0.0)
	(mesh.material_override as ShaderMaterial).set_shader_parameter("depth_pull", pull)
	viewport.add_child(mesh)
	for i in 6:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	await process_frame
	return image
