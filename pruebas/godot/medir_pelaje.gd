extends SceneTree
# Paso MZ.7: coste del pelaje con volumen. Con el programa entero (main.gd) y las colas kitsune puestas (peluche en sus
# dos zonas, MZ.3): FPS con las capas del peluche, con CAPAS_MAX y sin pelaje (las zonas en tela), y una captura de cada
# caso de espaldas en pruebas/capturas/mz7/ (colas_<caso>.png). Vsync apagado, vista de 1280 × 720. Es una medida.
# Uso: (ulimit -v 8000000; timeout 300 godot [--rendering-method mobile] --path pruebas/godot -s medir_pelaje.gd 2>&1 | grep -E 'MEDIDA|RESULTADO|ERROR')

const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")
const KEY := "claude_colas/colas_kitsune"
const FRAMES := 300
const OUT := "pruebas/capturas/mz7"

var repo: String
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	view = main.body_view
	view.viewport.size = Vector2i(1280, 720)
	if not view.set_piece("claude_colas", "colas_kitsune", true):
		print("  FALLO no se pudieron poner las colas")
		quit(1)
		return
	var renderer := RenderingServer.get_current_rendering_method()
	var cases := {"peluche": "peluche", "capas_max": "peluche", "sin_pelaje": "tela"}
	for name: String in cases:
		var values: Dictionary = view.materials.values(cases[name])
		if name == "capas_max":
			values["capas"] = float(PieceShader.CAPAS_MAX)
		for code: int in view.zones_of(KEY):
			view.materials.materials[cases[name]]["valores"] = values if name == "capas_max" else view.materials.values(cases[name])
			view.set_zone_material(KEY, code, cases[name])
		var layers := PieceShader.fur_layers(view.meshes_of(KEY)[0].material_override)
		view.camera.yaw = 180.0  # de espaldas: las colas
		view.camera._place()
		await _wait(60)
		var start := Time.get_ticks_usec()
		await _wait(FRAMES)
		var fps := FRAMES / ((Time.get_ticks_usec() - start) / 1e6)
		print("MEDIDA fps %s %s (%d capas): %.1f" % [renderer, name, layers, fps])
		var path := repo.path_join(OUT).path_join("colas_%s_%s.png" % [name, renderer])
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		view.viewport.get_texture().get_image().save_png(path)
	view.materials.load_all()  # vuelve a los valores de serie (capas_max solo cambió la memoria)
	main.free()
	print("RESULTADO: TODO BIEN")
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
