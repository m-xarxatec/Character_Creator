extends SceneTree
# Paso SL.0 (ruta/pasos/sl_piel_luminosa.md): capturas de referencia de la piel con el núcleo del editor: 5 escenas
# (cuerpo, cara de frente, cara de tres cuartos, contraluz y mano) × 3 tonos de piel × anime y semirrealista, con pelo y top.
# Con ventana. Las de SL.1… se comparan con comparar_capturas.gd (con todas las mejoras a 0, idénticas).
# Uso:
#   (ulimit -v 8000000; timeout 600 godot --path pruebas/godot -s capturar_piel.gd -- <carpeta> [opciones] 2>&1 | grep -E 'MEDIDA|FALLO|RESULTADO|ERROR')
#   <carpeta>: relativa a la raíz del repositorio (p. ej. pruebas/capturas/sl/referencia).
#   --glow: con el resplandor de la escena (SL.0: prueba en una copia).
#   --resplandor=<0–1>: con el resplandor de la vista (SL.2: BodyView.set_glow).
#   --luz=<id>: con un estilo de luz de vista previa (SL.6: PreviewLight.PRESETS; la toma «contraluz» no mueve la luz).
#   --agx: con el tonemap AgX (solo para comparar; D63: se queda Linear).
#   --piel=clave:valor,...: valores de BodyMaterial.SKIN en el cuerpo (los demás, los de serie).
#   --fps: además, FPS medios con la escena del cuerpo (vsync apagado, 1280 × 720).
#   --rendering-method mobile (antes de --path): con el renderizador Mobile.
# Que detecta el fallo: comparar dos carpetas hechas con --piel distintos da diferencias (lo usa SL.1).

const CELL := Vector2i(420, 560)
const TONES := {"clara": Color(0.96, 0.80, 0.70), "media": Color(0.72, 0.50, 0.36), "oscura": Color(0.30, 0.19, 0.14)}
const HAIR := ["quaternius", "hair_long"]
const TOP := ["overscore", "os_tank_top"]
const HAIR_COLOR := Color(0.30, 0.20, 0.15)
const TOP_COLOR := Color(0.85, 0.85, 0.82)
const BACK_LIGHT := Vector3(-20, 200, 0)  # la luz viene de detrás del personaje
## [nombre, yaw, pitch, objetivo, distancia, contraluz]
const SHOTS := [["cuerpo", 25.0, 8.0, Vector3(0, 0.95, 0), 4.0, false],
	["cara", 0.0, 4.0, Vector3(0, 1.55, 0), 0.9, false],
	["cara34", 35.0, 4.0, Vector3(0, 1.55, 0), 0.9, false],
	["contraluz", 20.0, 4.0, Vector3(0, 1.45, 0), 1.6, true],
	["mano", 20.0, 10.0, null, 0.6, false]]  # null: en la mano izquierda (hueso LeftHand)
const FPS_FRAMES := 300

var repo: String
var view
var body_material
var failures := 0
var options := {}


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var paths: Array = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--resplandor="):
			options["resplandor"] = float(arg.trim_prefix("--resplandor="))
		elif arg.begins_with("--luz="):
			options["luz"] = arg.trim_prefix("--luz=")
		elif arg.begins_with("--piel="):
			for pair: String in arg.trim_prefix("--piel=").split(","):
				options[pair.get_slice(":", 0)] = float(pair.get_slice(":", 1))
		elif arg.begins_with("--"):
			options[arg] = true
		else:
			paths.append(arg)
	if paths.is_empty():
		print("  FALLO falta la carpeta de salida")
		print("RESULTADO: 1 FALLOS")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(120, 90)
	await _run(repo.path_join(paths[0]))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _run(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	_environment()
	for piece: Array in [HAIR, TOP]:
		if not view.set_piece(piece[0], piece[1], true):
			failures += 1
			print("  FALLO no se pone ", piece[1])
	view.set_piece_color(HAIR[0].path_join(HAIR[1]), HAIR_COLOR)
	view.set_piece_color(TOP[0].path_join(TOP[1]), TOP_COLOR)
	var front: Vector3 = view.light.rotation_degrees
	for anime: bool in [true, false]:
		view.set_anime_style(anime)
		if anime:
			for key: String in options:
				if body_material.SKIN.has(key):
					body_material.set_skin(view.species.mesh, key, options[key])
		for tone: String in TONES:
			body_material.set_color(view.species.mesh, "skin_color", TONES[tone])
			for shot: Array in SHOTS:
				view.light.rotation_degrees = BACK_LIGHT if shot[5] and not options.has("luz") else front
				var image: Image = await _capture(shot)
				image.save_png(out.path_join("%s_%s_%s.png" % [shot[0], tone, "anime" if anime else "semirrealista"]))
	view.light.rotation_degrees = front
	if options.has("--fps"):
		await _fps()


## La copia de la escena de SL.0: resplandor o AgX, sin tocar el programa.
func _environment() -> void:
	var world: WorldEnvironment = view.viewport.find_children("*", "WorldEnvironment", true, false)[0]
	if options.has("--glow"):
		world.environment.glow_enabled = true
		world.environment.glow_hdr_threshold = 1.0
		world.environment.glow_intensity = 0.8
		world.environment.glow_bloom = 0.0
	if options.has("luz"):
		view.set_preview_light(load(repo.path_join("godot/app/preview_light.gd")).preset(options["luz"]))
	if options.has("resplandor"):
		view.set_glow(options["resplandor"])
	if options.has("--agx"):
		world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX


func _fps() -> void:
	view.set_anime_style(true)
	view.viewport.size = Vector2i(1280, 720)
	await _capture(SHOTS[0])
	await _wait(60)
	var start := Time.get_ticks_usec()
	for i in FPS_FRAMES:
		await process_frame
	var seconds := (Time.get_ticks_usec() - start) / 1e6
	print("MEDIDA fps %s%s: %.1f" % [RenderingServer.get_current_rendering_method(),
		" glow" if options.has("--glow") else "", FPS_FRAMES / seconds])


func _capture(shot: Array) -> Image:
	var camera = view.camera
	if shot[3] == null:
		var skeleton: Skeleton3D = view.species.skeleton
		shot = shot.duplicate()
		shot[3] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand")).origin
	camera.yaw = shot[1]
	camera.pitch = shot[2]
	camera.zoom = 1.0
	camera.goal_target = shot[3]
	camera.target = shot[3]
	camera.goal_distance = shot[4]
	camera.fit_distance = shot[4]
	camera.distance = shot[4]
	camera.snap()
	await _wait(12)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
