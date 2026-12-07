extends SceneTree
# Paso F38: modo presentación (spinning) de godot/app/orbit_camera.gd. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_presentacion.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')

const SECONDS := 2.0
const SPEED := 18.0  # PROVISIONAL: grados por segundo esperados (SPIN_SPEED)
const TOLERANCE := 0.5  # PROVISIONAL: grados de margen

var failures := 0


func _initialize() -> void:
	var camera: Camera3D = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/orbit_camera.gd").simplify_path()).new()
	root.add_child(camera)
	await process_frame
	check("apagado por defecto", not camera.spinning)
	camera.yaw = 10.0
	_run(camera, 10)
	check("apagado: el yaw no cambia", camera.yaw == 10.0, str(camera.yaw))
	camera.spinning = true
	var before: float = camera.yaw
	_run(camera, 10)
	var turned := fposmod(camera.yaw - before, 360.0)
	print("MEDIDA: giro en ", SECONDS, " s = ", turned, " grados")
	check("encendido: el yaw avanza a la velocidad lenta", absf(turned - SPEED * SECONDS) < TOLERANCE, str(turned))
	camera._on_key(KEY_P)
	check("tecla P apaga", not camera.spinning)
	camera._on_key(KEY_P)
	check("tecla P enciende", camera.spinning)
	camera.rotate_by(Vector2(5, 0))
	check("arrastrar lo apaga", not camera.spinning)
	var yaw: float = camera.yaw
	_run(camera, 10)
	check("tras arrastrar no gira", camera.yaw == yaw)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	camera.free()
	quit(1 if failures else 0)


func _run(camera: Camera3D, steps: int) -> void:
	for i in steps:
		camera._process(SECONDS / 10.0)


func check(label: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("FALLO: ", label, " ", detail)
