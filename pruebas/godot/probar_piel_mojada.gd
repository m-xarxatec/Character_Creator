extends SceneTree
# Paso M25 (ruta/pasos/M25_piel_mojada.md): piel con sudor o mojada (wet_amount, wet_mode) en toon_soft. Con ventana.
# - Claves: de 0 a 1, de serie 0; el tipo va de uno en uno; el panel Acabado tiene sus barras y el nombre del tipo.
# - Vista (sin guardar capturas), en piel clara y oscura: sudor cambia la cara y no la mano; mojada cambia la mano y la
#   oscurece; volver a 0 deja la imagen igual que antes.
# - Guardar y abrir (Preset): vuelven los dos valores. Exportar: la textura del .glb es idéntica con y sin mojado (D66);
#   el .tres lleva los valores y, con sudor, el mapa de regiones.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_piel_mojada.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft wet_cover, sweat[id] → 1.0 → «sudor: no toca la mano»; sin la línea de
# WET_DARK → «mojada: la mano, más oscura».

const CELL := Vector2i(320, 320)
const FACE := [0.0, 2.0, Vector3(0, 1.55, 0.05), 6.0]  # [yaw, pitch, objetivo, fov], como probar_brillo_translucidez
const HAND := [20.0, 10.0, Vector3(0.45, 0.85, 0.05), 8.0]
const SKINS := {"clara": Color(0.96, 0.80, 0.70), "oscura": Color(0.30, 0.19, 0.14)}
const CHANGED := 20  # píxeles distintos para decir que algo cambia (como probar_pecas_maquillaje)

var failures := 0
var repo: String
var body_material: GDScript
var view
var panel


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	_check_keys()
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
		view.life_on = false  # M34: sin parpadeo (capturas estables)
		view.set_anime_style(true)
		panel = load(repo.path_join("godot/app/finish_panel.gd")).new()
		root.add_child(panel)
		panel.setup(view)
		_check_panel()
		_check_save()
		_check_export()
		await _check_render()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	var ok := true
	for key: String in ["wet_amount", "wet_mode"]:
		ok = ok and body_material.SKIN.get(key) == [0.0, 1.0] and body_material.SKIN_START.get(key) == 0.0 \
			and body_material.SOFT_DEFAULTS.get(key) == 0.0
	check("wet_amount y wet_mode: de 0 a 1, de serie 0", ok)
	check("el tipo va de uno en uno", "wet_mode" in body_material.WHOLE_SKIN)


func _check_panel() -> void:
	var has: bool = panel.skin_sliders.has("wet_amount") and panel.skin_sliders.has("wet_mode")
	check("Acabado: barras Mojado y Tipo", has)
	if not has:
		return
	panel.skin_sliders["wet_mode"].value = 1.0
	var name_shown: String = panel.named_labels["wet_mode"].text
	panel.skin_sliders["wet_amount"].value = 0.5
	var material := view.species.mesh.material_override as ShaderMaterial
	check("Acabado: las barras llegan al material y el tipo dice «Mojada»", material.get_shader_parameter("wet_mode") == 1.0
		and material.get_shader_parameter("wet_amount") == 0.5 and name_shown == "Mojada", name_shown)
	panel.skin_sliders["wet_amount"].value = 0.0
	panel.skin_sliders["wet_mode"].value = 0.0


func _check_save() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	body_material.set_skin(mesh, "wet_amount", 0.7)
	body_material.set_skin(mesh, "wet_mode", 1.0)
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, view.species.sliders)["valores"]
	var text: String = preset_file.to_text("", view, values)
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	var loaded: Dictionary = preset.from_text(text, view.SPECIES, view.species.sliders)
	check("abrir el preset guardado: sin error", loaded["error"] == "", str(loaded["error"]))
	if loaded["error"] != "":
		return
	preset.apply_look(mesh, loaded)
	var skin: Dictionary = body_material.get_skin(mesh)
	check("guardar y abrir: Mojado y Tipo vuelven", absf(skin["wet_amount"] - 0.7) < 0.001 and skin["wet_mode"] == 1.0,
		"%s %s" % [skin["wet_amount"], skin["wet_mode"]])
	body_material.set_skin(mesh, "wet_amount", 0.0)
	body_material.set_skin(mesh, "wet_mode", 0.0)


func _check_export() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var plain := _export("user://mojada_seca.glb")
	body_material.set_skin(mesh, "wet_amount", 1.0)
	var wet := _export("user://mojada_sudor.glb")
	check("exportar: la textura del .glb es igual con y sin mojado (D66)", plain != null and wet != null
		and plain.get_data() == wet.get_data())
	var tres: ShaderMaterial = load("user://mojada_sudor.tres")
	check("exportar: el .tres lleva Mojado, Tipo y las regiones", tres != null and tres.get_shader_parameter("wet_amount") == 1.0
		and tres.get_shader_parameter("wet_mode") == 0.0 and tres.get_shader_parameter("skin_regions") != null)
	body_material.set_skin(mesh, "wet_amount", 0.0)


func _check_render() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var light: Dictionary = load(repo.path_join("godot/app/preview_light.gd")).preset("estudio")
	light["resplandor"] = 0.0  # sin el halo de SL.2: se mide solo el efecto
	view.set_preview_light(light)
	for skin: String in SKINS:
		body_material.set_color(mesh, "skin_color", SKINS[skin])
		var face := await _capture(FACE)
		var hand := await _capture(HAND)
		body_material.set_skin(mesh, "wet_amount", 1.0)
		var sweat_face := _different(face, await _capture(FACE))
		var sweat_hand := _different(hand, await _capture(HAND))
		check("%s: sudor cambia la cara" % skin, sweat_face > CHANGED, str(sweat_face))
		check("%s: sudor no toca la mano" % skin, sweat_hand == 0, str(sweat_hand))
		body_material.set_skin(mesh, "wet_mode", 1.0)
		var wet_hand := await _capture(HAND)
		var wet_changed := _different(hand, wet_hand)
		var darker := _darker(hand, wet_hand)
		check("%s: mojada cambia la mano" % skin, wet_changed > CHANGED, str(wet_changed))
		check("%s: mojada: la mano, más oscura" % skin, darker > CHANGED, str(darker))
		body_material.set_skin(mesh, "wet_amount", 0.0)
		body_material.set_skin(mesh, "wet_mode", 0.0)
		var back := _different(face, await _capture(FACE)) + _different(hand, await _capture(HAND))
		check("%s: Mojado a 0: la imagen es la de antes" % skin, back == 0, str(back))
		print("MEDIDA %s, píxeles: sudor cara %d y mano %d; mojada mano %d (más oscuros %d)"
			% [skin, sweat_face, sweat_hand, wet_changed, darker])


func _export(path: String) -> Image:
	var error: Error = view.export_glb(path)
	if error != OK:
		check("exportar %s" % path, false, "error %d" % error)
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for found: Material in state.get_materials():
		if found is StandardMaterial3D and found.resource_name == "cuerpo" and found.albedo_texture != null:
			var image: Image = found.albedo_texture.get_image()
			image.convert(Image.FORMAT_RGB8)
			return image
	return null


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


## Píxeles claramente más oscuros en b que en a.
func _darker(a: Image, b: Image) -> int:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if (p.r + p.g + p.b) - (q.r + q.g + q.b) > 3.0 / 255.0:
				count += 1
	return count


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
