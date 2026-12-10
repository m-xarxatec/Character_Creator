extends SceneTree
# Paso PO.2: pecas por zona (regiones.png) y maquillaje de ojos (maquillaje.png), con la vista del editor. Con ventana.
# - Mapas: regiones.png tiene las 9 regiones; maquillaje.png tiene párpado, bajo el ojo y rabillo, y en A los brillos de
#   cara (SL.3; antes, A libre para ellos; su contenido lo mide probar_brillo_translucidez).
# - Claves: las nuevas de BodyMaterial.SKIN, con su valor de serie en SKIN_START (las pecas, 1; el maquillaje, 0).
# - Imagen (píxeles distintos, sin guardar capturas): con todo de serie, poner los de serie a mano no cambia nada;
#   brazos a 2 con el nivel a 0 pone pecas en la mano; nariz y mejillas a 0 quita las del nivel 3 en la cara; sombra
#   de ojos y delineado cambian la cara.
# Uso: (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_pecas_maquillaje.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft.gdshader freckle_region, devolver siempre 1.0 -> fallan las dos de pecas; con
# EyeMesh.LINER_ROWS vacío -> falla «la línea de arriba tiene sitio».

const CELL := Vector2i(320, 320)
const FACE := [0.0, 2.0, Vector3(0, 1.55, 0), 0.35]  # [yaw, pitch, objetivo, distancia]
const EYE := [0.0, 2.0, Vector3(0.034, 1.553, 0.1), 0.12]
const HAND := [20.0, 10.0, null, 0.35]
const FOV_NEAR := 35.0  # campo de visión de la cámara del editor (orbit_camera.gd), el de las distancias de arriba
const CHANGED := 20  # píxeles distintos para decir que algo cambia

var failures := 0
var repo: String
var body_material: GDScript
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	_check_maps()
	_check_keys()
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.life_on = false  # M34: sin parpadeo (capturas estables)
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	view.gaze_mode = "frente"
	view.set_anime_style(true)
	body_material.set_color(view.species.mesh, "skin_color", Color(0.96, 0.80, 0.70))
	await _check_render()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_maps() -> void:
	var regions := Image.load_from_file(repo.path_join("godot/datos/humana/regiones.png"))
	var makeup := Image.load_from_file(repo.path_join("godot/datos/humana/maquillaje.png"))
	var found := {}
	var lit := [0, 0, 0]
	var alpha := 0
	for y in range(0, 1024, 2):
		for x in range(0, 1024, 2):
			found[roundi(regions.get_pixel(x, y).r8 / 25.0)] = true
			var m := makeup.get_pixel(x, y)
			lit[0] += int(m.r8 > 0)
			lit[1] += int(m.g8 > 0)
			lit[2] += int(m.b8 > 0)
			alpha += int(m.a8 > 0)
	check("regiones.png: las 9 regiones y el fondo", range(10).all(func(i: int) -> bool: return found.has(i)), str(found.keys()))
	check("maquillaje.png: párpado, bajo el ojo y rabillo; A, los brillos de cara (SL.3)", lit.all(func(n: int) -> bool: return n > 50) and alpha > 0,
		"%s, A %d" % [lit, alpha])


func _check_keys() -> void:
	var start: Dictionary = body_material.SKIN_START
	check("pecas por región: 9 claves, de 0 a 2, de serie 1", body_material.FRECKLE_REGIONS.size() == 9
		and body_material.FRECKLE_REGIONS.all(func(k: String) -> bool: return body_material.SKIN[k] == [0.0, 2.0] and start[k] == 1.0))
	check("maquillaje de serie: sin sombra y delineado 1", start["shadow_amount"] == 0.0 and start["shadow_under"] == 0.0
		and start["shadow_wing"] == 0.0 and start["liner_thickness"] == 1.0)


func _check_render() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var face := await _capture(FACE)
	var hand := await _capture(HAND)
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	view.sync_lines()
	check("los de serie puestos a mano no cambian la cara", _different(face, await _capture(FACE)) == 0)
	body_material.set_skin(mesh, "freckle_arms", 2.0)
	body_material.set_skin(mesh, "freckle_hands", 2.0)
	var spotted := _different(hand, await _capture(HAND))
	check("brazos y manos a 2 con el nivel a 0: pecas en la mano", spotted > CHANGED, str(spotted))
	body_material.set_skin(mesh, "freckle_arms", 1.0)
	body_material.set_skin(mesh, "freckle_hands", 1.0)
	body_material.set_skin(mesh, "freckles", 3.0)
	var level := await _capture(FACE)
	body_material.set_skin(mesh, "freckle_cheeks", 0.0)
	body_material.set_skin(mesh, "freckle_face", 0.0)
	var cleaned := _different(level, await _capture(FACE))
	check("nivel 3 con cara, nariz y mejillas a 0: se quitan sus pecas", cleaned > CHANGED, str(cleaned))
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	var eye := await _capture(EYE)
	body_material.set_skin(mesh, "shadow_amount", 1.0)
	var shadow := _different(eye, await _capture(EYE))
	check("la sombra de ojos cambia el párpado", shadow > CHANGED, str(shadow))
	body_material.set_skin(mesh, "shadow_amount", 0.0)
	body_material.set_skin(mesh, "liner_thickness", 2.5)
	body_material.set_color(mesh, "liner_color", Color(0.1, 0.2, 0.8))
	view.sync_lines()
	var liner := _different(eye, await _capture(EYE))
	check("grosor y color del delineado cambian la línea", liner > CHANGED, str(liner))
	var reach := 0.0
	for strip: MeshInstance3D in view.eyes:
		if String(strip.name) == "linea_l":
			for uv: Vector2 in strip.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
				reach = maxf(reach, uv.y)
	var need: float = 0.15 * 0.003 * body_material.SKIN["liner_thickness"][1]  # (1 - inward) · w_peak de eye_line, al máximo
	check("la línea de arriba tiene sitio para el delineado más grueso (EyeMesh.LINER_ROWS, hasta 3 mm)",
		reach >= need, "llega a %.4f m; hace falta %.4f m" % [reach, need])
	print("MEDIDA píxeles: pecas en la mano %d, quitadas en la cara %d, sombra %d, delineado %d" % [spotted, cleaned, shadow, liner])


func _capture(shot: Array) -> Image:
	var target: Vector3 = shot[2] if shot[2] != null else Vector3.ZERO
	if shot[2] == null:
		var skeleton: Skeleton3D = view.species.skeleton
		target = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand")).origin
	view.frame_timer.stop()  # que la vista no reencuadre entre disparos
	var camera = view.camera
	camera.yaw = shot[0]
	camera.pitch = shot[1]
	camera.zoom = 1.0
	camera.goal_target = target
	camera.target = target
	# La cámara no baja de MIN_DISTANCE (1 m): se queda a 1 m y el campo de visión se estrecha para encuadrar lo mismo
	# que a la distancia pedida (como probar_brillo_translucidez).
	var near: float = shot[3]
	camera.goal_distance = 1.0
	camera.fit_distance = 1.0
	camera.distance = 1.0
	camera.fov = rad_to_deg(2.0 * atan(near * tan(deg_to_rad(FOV_NEAR) / 2.0)))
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


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
