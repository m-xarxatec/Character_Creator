extends SceneTree
# Paso SL.3: brillos de cara (A de maquillaje.png, face_shine) y translucidez (grosor.png, translucency), en la ventana
# del editor (main.gd). Con ventana.
# - Mapas: grosor.png está en el manifiesto; orejas y puntas de los dedos, finas; el torso, no. La A de maquillaje.png
#   brilla en la punta de la nariz y en ningún sitio fuera de la cara.
# - Claves: las dos nuevas de BodyMaterial.SKIN (0 a 1, de serie 0) en SOFT_DEFAULTS; el mapa de grosor llega al
#   material de la vista y no se pierde al cambiar de estilo.
# - Imagen (píxeles distintos, sin guardar capturas; sin resplandor, para medir solo el efecto), en piel clara y oscura:
#   las barras del panel Acabado llegan al material; translucidez con luz de frente no cambia nada; con contraluz cambia
#   la cara y la mano; los brillos cambian la cara y no la mano.
# Uso: (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_brillo_translucidez.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft.gdshader, through_amount = 0.0 -> fallan las de contraluz; face_spot sin la máscara
# (face_shine * skin) -> falla «los brillos no tocan la mano».

const CELL := Vector2i(320, 320)
const FACE := [0.0, 2.0, Vector3(0, 1.55, 0.05), 6.0]  # [yaw, pitch, objetivo, fov]: la cara a 1 m (MIN_DISTANCE)
const HAND := [20.0, 10.0, Vector3(0.45, 0.85, 0.05), 8.0]
const SKINS := {"clara": Color(0.96, 0.80, 0.70), "oscura": Color(0.30, 0.19, 0.14)}
const CHANGED := 20  # píxeles distintos para decir que algo cambia (como probar_pecas_maquillaje)
const MIN_THIN_EARS := 0.3  # PROVISIONAL: finura media de las orejas (medida 0,42)
const MIN_THIN_FINGERS := 0.3  # PROVISIONAL: y de las puntas de los dedos (medida 0,41)
const MAX_THIN_TORSO := 0.05  # PROVISIONAL: y del torso (medida 0,00)
const MAX_SHINE_PIXELS := 0.05  # PROVISIONAL: los brillos de cara, como mucho esta parte de la imagen de la cara

var failures := 0
var repo: String
var body_material: GDScript
var main: Control
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	_check_keys()
	main = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await _wait(5)
	view = main.body_view
	check("la vista carga sin error", view.error == "", view.error)
	if view.error == "":
		_check_maps()
		await _check_render()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	var ok := true
	for key: String in ["face_shine", "translucency"]:
		ok = ok and body_material.SKIN.get(key) == [0.0, 1.0] and body_material.SKIN_START.get(key) == 0.0 \
			and body_material.SOFT_DEFAULTS.get(key) == 0.0
	check("face_shine y translucency: de 0 a 1, de serie 0 (igual que antes)", ok)
	check("el mapa de grosor se queda al cambiar de estilo", "skin_thickness" in body_material.KEEP_ON_SWITCH)


func _check_maps() -> void:
	var manifest: Dictionary = view.species.manifest
	check("grosor.png está en el manifiesto", manifest["files"].has("grosor.png"))
	var thick := Image.load_from_file(repo.path_join("godot/datos/humana/grosor.png"))
	var makeup := Image.load_from_file(repo.path_join("godot/datos/humana/maquillaje.png"))
	var arrays: Array = view.species.mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var thin := {"orejas": [], "dedos": [], "torso": []}
	var nose := Vector3(0, 0, -1)
	var nose_shine := 0.0
	var shine_off_face := 0
	for i in points.size():
		var p := points[i]
		var pixel := Vector2i((uvs[i] * 1024.0).clamp(Vector2.ZERO, Vector2(1023, 1023)))
		var value := thick.get_pixelv(pixel).r
		if absf(p.x) > 0.072 and absf(p.y - 1.55) < 0.04:
			thin["orejas"].append(value)
		elif absf(p.x) > 0.5:
			thin["dedos"].append(value)
		elif absf(p.x) < 0.1 and p.y > 1.0 and p.y < 1.3:
			thin["torso"].append(value)
		if absf(p.x) < 0.002 and p.y > 1.49 and p.y < 1.54 and p.z > nose.z:
			nose = p
			nose_shine = makeup.get_pixelv(pixel).a
		if p.y < 1.40 and makeup.get_pixelv(pixel).a > 0.0:
			shine_off_face += 1
	var mean := {}
	for key: String in thin:
		mean[key] = thin[key].reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxf(thin[key].size(), 1)
	print("MEDIDA finura media: orejas %.2f, puntas de los dedos %.2f, torso %.2f; brillo en la punta de la nariz %.2f"
		% [mean["orejas"], mean["dedos"], mean["torso"], nose_shine])
	check("grosor.png: orejas y puntas de los dedos finas, torso no", mean["orejas"] >= MIN_THIN_EARS
		and mean["dedos"] >= MIN_THIN_FINGERS and mean["torso"] <= MAX_THIN_TORSO, str(mean))
	check("maquillaje.png: A brilla en la punta de la nariz y en nada por debajo del cuello", nose_shine > 0.5
		and shine_off_face == 0, "nariz %.2f, vértices fuera %d" % [nose_shine, shine_off_face])


func _check_render() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var panel = main.finish_panel
	check("el mapa de grosor llega al material de la vista",
		(mesh.material_override as ShaderMaterial).get_shader_parameter("skin_thickness") != null)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	view.gaze_mode = "frente"
	view.life_on = false  # M34: sin parpadeo (capturas estables)
	var light_script: GDScript = load(repo.path_join("godot/app/preview_light.gd"))
	var front: Dictionary = light_script.preset("estudio")
	front["resplandor"] = 0.0  # sin el halo de SL.2: se mide solo el efecto
	var back: Dictionary = front.duplicate()
	back["contraluz"] = 1.5
	back["contraluz_giro"] = 180.0
	for skin: String in SKINS:
		body_material.set_color(mesh, "skin_color", SKINS[skin])
		view.set_preview_light(front)
		var face := await _capture(FACE)
		var hand := await _capture(HAND)
		panel.skin_sliders["translucency"].value = 1.0
		panel.skin_sliders["face_shine"].value = 0.6
		var material := mesh.material_override as ShaderMaterial
		check("%s: las barras del panel llegan al material" % skin, material.get_shader_parameter("translucency") == 1.0
			and is_equal_approx(material.get_shader_parameter("face_shine"), 0.6))
		panel.skin_sliders["face_shine"].value = 0.0
		var lit := _different(face, await _capture(FACE))
		check("%s: translucidez con la luz de frente: nada cambia" % skin, lit == 0, str(lit))
		panel.skin_sliders["translucency"].value = 0.0
		view.set_preview_light(back)
		var face_back := await _capture(FACE)
		var hand_back := await _capture(HAND)
		panel.skin_sliders["translucency"].value = 1.0
		var through_face := _different(face_back, await _capture(FACE))
		var through_hand := _different(hand_back, await _capture(HAND))
		check("%s: translucidez con contraluz: cambian la cara y la mano" % skin, through_face > CHANGED and through_hand > CHANGED,
			"cara %d, mano %d" % [through_face, through_hand])
		panel.skin_sliders["translucency"].value = 0.0
		view.set_preview_light(front)
		panel.skin_sliders["face_shine"].value = 1.0
		var shine := _different(face, await _capture(FACE))
		var shine_hand := _different(hand, await _capture(HAND))
		panel.skin_sliders["face_shine"].value = 0.0
		check("%s: los brillos cambian la cara, poco" % skin, shine > CHANGED and shine <= MAX_SHINE_PIXELS * CELL.x * CELL.y,
			str(shine))
		check("%s: los brillos no tocan la mano" % skin, shine_hand == 0, str(shine_hand))
		print("MEDIDA %s, píxeles: translucidez de frente %d, con contraluz cara %d y mano %d; brillos cara %d y mano %d"
			% [skin, lit, through_face, through_hand, shine, shine_hand])


func _capture(shot: Array) -> Image:
	view.frame_timer.stop()  # que la vista no reencuadre entre disparos
	var camera = view.camera
	camera.yaw = shot[0]
	camera.pitch = shot[1]
	camera.zoom = 1.0
	camera.goal_target = shot[2]
	camera.target = shot[2]
	camera.goal_distance = 1.0
	camera.fit_distance = 1.0
	camera.distance = 1.0
	camera.fov = shot[3]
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
