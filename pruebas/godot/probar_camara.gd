extends SceneTree
# Paso F13: vistas rápidas, zoom hacia el ratón, espejo de la vista y doble clic para centrar (godot/app/orbit_camera.gd,
# view_bar.gd, body_view.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_camara.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: frente y espalda cambiados en VIEWS; zoom_toward que no mueve «pan» (zoom al centro); espejo que
# toca los valores; doble clic en el vacío que no recentra.

const PIXELS := 2.0  # PROVISIONAL: lo que puede alejarse del cursor el punto tras el zoom (px)
const EPS := 1e-3

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	root.add_child(screen)
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	screen.add_child(main)
	await process_frame
	await process_frame
	var view = main.body_view
	var camera: Camera3D = view.camera
	camera.instant = true
	camera.snap()
	_views(camera)
	var pixel := Vector2(view.viewport.size) * 0.5
	_zoom(view, camera, pixel)
	_mirror(view, camera, main, pixel)
	_double_click(view, camera, pixel)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	screen.free()
	quit(1 if failures else 0)


## Dirección de la cámara respecto al centro, en el plano del suelo.
func _side(camera: Camera3D) -> Vector3:
	var offset: Vector3 = camera.position - (camera.target + camera.pan)
	return Vector3(offset.x, 0, offset.z).normalized()


func _views(camera: Camera3D) -> void:
	camera.look_view("frente")
	check("frente: la cámara está en +Z (el personaje mira a +Z)", _side(camera).is_equal_approx(Vector3(0, 0, 1)), str(_side(camera)))
	check("frente: mira al personaje", (camera.basis * Vector3.FORWARD).z < -0.9)
	camera.look_view("espalda")
	check("espalda: la cámara está en -Z", _side(camera).is_equal_approx(Vector3(0, 0, -1)), str(_side(camera)))
	camera.look_view("perfil")
	check("perfil: la cámara está en +X", _side(camera).is_equal_approx(Vector3(1, 0, 0)), str(_side(camera)))
	camera.look_view("perfil")
	check("perfil otra vez: pasa al otro lado (-X)", _side(camera).is_equal_approx(Vector3(-1, 0, 0)), str(_side(camera)))
	camera.look_view("tres_cuartos")
	var s := _side(camera)
	check("3/4: entre el frente y el perfil", s.z > 0.5 and absf(absf(s.x) - s.z) < EPS, str(s))
	camera.pan = Vector3(0.3, 0, 0)
	camera.look_view("frente")
	check("una vista rápida quita el desplazamiento", camera.pan == Vector3.ZERO)
	camera._unhandled_input(_key(KEY_4))
	check("la tecla 4 lleva a la espalda", _side(camera).is_equal_approx(Vector3(0, 0, -1)))
	camera._unhandled_input(_key(KEY_KP_1))
	check("el 1 del teclado numérico lleva al frente", _side(camera).is_equal_approx(Vector3(0, 0, 1)))
	camera.instant = false  # suave: llega con el tiempo
	camera.look_view("tres_cuartos")
	camera._process(0.05)
	check("suave: gira hacia la vista sin saltar", camera.yaw > 0.1 and camera.yaw < 44.9, str(camera.yaw))
	for i in 200:
		camera._process(0.05)
	check("suave: acaba en la vista", is_equal_approx(camera.yaw, 45.0) and is_nan(camera.goal_yaw))
	camera.instant = true
	camera.look_view("frente")


func _zoom(view, camera: Camera3D, pixel: Vector2) -> void:
	var start := Time.get_ticks_msec()
	var hit: Vector3 = view.point_at(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
	print("  MEDIDA punto bajo el ratón: %d ms" % (Time.get_ticks_msec() - start))
	check("el centro de la vista toca el cuerpo", hit.is_finite())
	start = Time.get_ticks_msec()
	view.point_at(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
	print("  MEDIDA segundo punto (un paso de rueda): %d ms" % (Time.get_ticks_msec() - start))
	var shown: Vector2 = camera.unproject_position(hit)
	var distance: float = camera.distance
	camera.zoom_toward(-4, hit)
	check("acercar: la cámara se acerca", camera.distance < distance - 0.1)
	var drift: float = camera.unproject_position(hit).distance_to(shown)
	print("  MEDIDA zoom: el punto se mueve %.3f px" % drift)
	check("acercar: el punto sigue bajo el cursor", drift < PIXELS, "%.2f px" % drift)
	camera.zoom_toward(2, hit)
	check("alejar: sigue bajo el cursor", camera.unproject_position(hit).distance_to(shown) < PIXELS)
	# Con un punto de lado, lejos del centro: un zoom al centro no lo mantendría.
	camera.recenter()
	camera.zoom = 1.0
	camera._update_distance()
	var side: Vector3 = camera.target + camera.basis.x * 0.25
	var side_px: Vector2 = camera.unproject_position(side)
	camera.zoom_toward(-3, side)
	check("acercar a un punto de lado: sigue bajo el cursor", camera.unproject_position(side).distance_to(side_px) < PIXELS,
		"%.2f px" % camera.unproject_position(side).distance_to(side_px))
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = pixel
	camera.recenter()
	camera.zoom = 1.0
	camera._update_distance()
	var plane_point: Vector3 = camera._body_point(Vector2(5, 5))  # fuera del cuerpo: el plano del centro
	check("fuera del cuerpo, el punto sale del plano del centro",
		plane_point.is_finite() and absf((plane_point - camera.target).dot(camera.basis.z)) < EPS)
	camera._unhandled_input(wheel)
	check("la rueda acerca", camera.zoom < 1.0)
	camera.zoom_by(-1000)
	check("el zoom respeta el mínimo", camera.distance >= camera.MIN_DISTANCE - EPS)
	camera.zoom_toward(1000, plane_point)
	check("el zoom respeta el máximo", camera.distance <= camera.MAX_DISTANCE + EPS)
	camera.recenter()
	camera.zoom = 1.0
	camera._update_distance()


func _mirror(view, camera: Camera3D, main: Control, pixel: Vector2) -> void:
	var values_before: Dictionary = view.values.duplicate(true)
	var yaw: float = camera.yaw
	camera.rotate_by(Vector2(50, 0))
	var turn: float = angle_difference(deg_to_rad(yaw), deg_to_rad(camera.yaw))
	camera.yaw = yaw
	view.set_mirror(true)
	check("espejo: encendido", camera.mirrored and view.material != null)
	check("espejo: el botón se ve pulsado", main.find_child("BarraDeVistas", true, false).mirror_button.button_pressed)
	camera.rotate_by(Vector2(50, 0))
	check("espejo: arrastrar gira al revés (como se ve)", angle_difference(deg_to_rad(yaw), deg_to_rad(camera.yaw)) * turn < 0.0)
	camera.yaw = yaw
	check("espejo: no cambia los valores del personaje", view.values == values_before)
	var unmirrored := Vector2(pixel.x - 5, pixel.y)
	view.set_mirror(false)
	var zone: String = view.zone_at(unmirrored)
	view.set_mirror(true)
	check("espejo: la zona bajo el ratón es la que se ve (zona «%s»)" % zone,
		view.zone_at(Vector2(view.size.x - unmirrored.x, unmirrored.y)) == zone and zone != "")
	camera._unhandled_input(_key(KEY_M))
	check("la tecla M apaga el espejo", not camera.mirrored and view.material == null)
	camera._unhandled_input(_key(KEY_M))
	check("la tecla M lo enciende", camera.mirrored)
	main.find_child("BarraDeVistas", true, false).mirror_button.button_pressed = false
	check("el botón lo apaga", not camera.mirrored and view.material == null)
	check("el espejo no toca los valores tras apagarlo", view.values == values_before)


func _double_click(view, camera: Camera3D, pixel: Vector2) -> void:
	camera.recenter()
	camera._unhandled_input(_click(pixel))
	var hit: Vector3 = view.point_at(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
	check("doble clic en el cuerpo: el centro pasa a ese punto",
		camera.pan.length() > 0.01 and (camera.target + camera.pan).distance_to(hit) < 0.02, str(camera.pan))
	camera._unhandled_input(_click(Vector2(2, 2)))
	check("doble clic en el vacío: vuelve a centrar en el personaje", camera.pan == Vector3.ZERO)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func _click(at: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.double_click = true
	event.position = at
	return event


func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("FALLO: ", name, "  ", detail)
