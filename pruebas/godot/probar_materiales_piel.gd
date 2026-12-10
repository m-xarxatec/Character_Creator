extends SceneTree
# Paso M26 (ruta/pasos/M26_materiales_piel.md): materiales de serie (materiales.json) en la piel. Con ventana.
# - Clave «skin_material» (0 piel normal; 1 a SKIN_MATERIALS los de serie), de uno en uno; barra y nombre en Acabado.
# - Vista (sin guardar capturas): con 0, la imagen es la del shader sin M26; Tela, como la normal; los demás cambian
#   la piel; volver a 0 deja la imagen igual.
# - Guardar y abrir (Preset). Exportar: sin material, «cuerpo» metálico 0 y rugosidad 1; con Metal, los de ZoneExport
#   (sin prenda, en factores; con prenda, en textura de metal y rugosidad); el .tres lleva los uniforms.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_materiales_piel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: sin la línea «lips_shine += skin_mat_gloss» en toon_soft → «Plástico: cambia la piel»; sin el
# bloque job["orm"] de glb_exporter → «exportar con prenda: textura de metal y rugosidad».

const CELL := Vector2i(320, 320)
const FACE := [20.0, 2.0, Vector3(0, 1.5, 0.05), 20.0]  # [yaw, pitch, objetivo, fov]: la cabeza entera (el borde, en su silueta)
const SKINS := {"clara": Color(0.96, 0.80, 0.70), "oscura": Color(0.30, 0.19, 0.14)}
const CHANGED := 20  # píxeles distintos para decir que algo cambia (como probar_piel_mojada)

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


func _index(id: String) -> int:
	return body_material.skin_material_ids().find(id) + 1


func _check_keys() -> void:
	var ids: Array = body_material.skin_material_ids()
	check("skin_material: de 0 al número de materiales de serie", body_material.SKIN.get("skin_material")
		== [0.0, float(body_material.SKIN_MATERIALS)] and ids.size() == body_material.SKIN_MATERIALS, str(ids.size()))
	check("skin_material: de serie 0, de uno en uno", body_material.SKIN_START.get("skin_material") == 0.0
		and "skin_material" in body_material.WHOLE_SKIN)
	check("uniforms del material: a 0 de serie", body_material.SKIN_MATERIAL_KEYS.keys().all(
		func(k: String) -> bool: return body_material.SOFT_DEFAULTS.get(k) == 0.0))
	check("los nombres empiezan por «Piel normal» y siguen los de serie",
		body_material.skin_material_names().size() == ids.size() + 1 and body_material.skin_material_names()[0] == "Piel normal")


func _check_panel() -> void:
	check("Acabado: barra Material", panel.skin_sliders.has("skin_material"))
	if not panel.skin_sliders.has("skin_material"):
		return
	panel.skin_sliders["skin_material"].value = _index("metal")
	var name_shown: String = panel.named_labels["skin_material"].text
	var material := view.species.mesh.material_override as ShaderMaterial
	check("Acabado: la barra llega al material y dice «Metal»", is_equal_approx(material.get_shader_parameter("skin_mat_metal"), 0.9)
		and name_shown == "Metal", name_shown)
	panel.skin_sliders["skin_material"].value = 0.0
	check("Acabado: a 0, «Piel normal» y uniforms a 0", panel.named_labels["skin_material"].text == "Piel normal"
		and body_material.SKIN_MATERIAL_KEYS.keys().all(func(k: String) -> bool: return material.get_shader_parameter(k) == 0.0))


func _check_save() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	body_material.set_skin(mesh, "skin_material", _index("latex"))
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, view.species.sliders)["valores"]
	var text: String = preset_file.to_text("", view, values)
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	var loaded: Dictionary = preset.from_text(text, view.SPECIES, view.species.sliders)
	check("abrir el preset guardado: sin error", loaded["error"] == "", str(loaded["error"]))
	if loaded["error"] != "":
		return
	preset.apply_look(mesh, loaded)
	var material := mesh.material_override as ShaderMaterial
	check("guardar y abrir: vuelve el material (Látex) con sus valores", body_material.get_skin(mesh)["skin_material"] == _index("latex")
		and is_equal_approx(material.get_shader_parameter("skin_mat_gloss"), 0.9), str(body_material.get_skin(mesh)["skin_material"]))
	body_material.set_skin(mesh, "skin_material", 0.0)


func _check_export() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var plain := _export("user://material_piel_normal.glb")
	check("exportar sin material: metálico 0, rugosidad 1, sin textura", plain != null and plain.metallic == 0.0
		and plain.roughness == 1.0 and plain.metallic_texture == null)
	body_material.set_skin(mesh, "skin_material", _index("metal"))
	var values: Dictionary = body_material.skin_material_values(_index("metal"))
	values.merge({"color": Color.WHITE, "zone_alpha": 0.0, "zone_emission": 0.0}, true)
	var expected: StandardMaterial3D = load(repo.path_join("godot/addons/creador/zone_export.gd")).material(values, "x")
	var garment: bool = body_material.is_garment_visible(mesh)
	body_material.set_garment_visible(mesh, true)
	var dressed := _export("user://material_piel_metal_prenda.glb")
	var orm: Image = dressed.metallic_texture.get_image() if dressed != null and dressed.metallic_texture != null else null
	var tones := {}
	if orm != null:
		orm.decompress()
		for y in range(0, orm.get_height(), 16):
			for x in range(0, orm.get_width(), 16):
				var p := orm.get_pixel(x, y)
				tones[Vector2(snappedf(p.g, 0.02), snappedf(p.b, 0.02))] = true
	var skin_tone := Vector2(snappedf(expected.roughness, 0.02), snappedf(expected.metallic, 0.02))
	check("exportar con prenda: textura de metal y rugosidad (piel y prenda)", orm != null and tones.has(skin_tone)
		and tones.has(Vector2(1.0, 0.0)), str(tones.keys()))
	body_material.set_garment_visible(mesh, false)
	var bare := _export("user://material_piel_metal.glb")
	check("exportar sin prenda: metálico y rugosidad del material", bare != null and absf(bare.metallic - expected.metallic) < 0.01
		and absf(bare.roughness - expected.roughness) < 0.01, "%s %s" % [bare.metallic if bare else -1.0, bare.roughness if bare else -1.0])
	var tres: ShaderMaterial = load("user://material_piel_metal.tres")
	check("exportar: el .tres lleva el metal", tres != null and is_equal_approx(tres.get_shader_parameter("skin_mat_metal"), 0.9))
	body_material.set_garment_visible(mesh, garment)
	body_material.set_skin(mesh, "skin_material", 0.0)


func _check_render() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var material := mesh.material_override as ShaderMaterial
	var light: Dictionary = load(repo.path_join("godot/app/preview_light.gd")).preset("estudio")
	light["resplandor"] = 0.0
	view.set_preview_light(light)
	var shader: Shader = material.shader
	var before := Shader.new()  # el shader sin M26: sin el material, todo se salta
	before.code = shader.code.replace("float mat_on = (!unlit && skin_mat_gloss + skin_mat_metal + skin_mat_rim + skin_mat_emission > 0.0) ? skin : 0.0;",
		"float mat_on = 0.0;").replace("	lips_shine += skin_mat_gloss * mat_on;", "")
	check("se puede montar el shader sin M26", before.code != shader.code and not "lips_shine += skin_mat_gloss" in before.code)
	for skin: String in SKINS:
		body_material.set_color(mesh, "skin_color", SKINS[skin])
		var face := await _capture(FACE)
		material.shader = before
		var old := _different(face, await _capture(FACE))
		material.shader = shader
		check("%s: Piel normal: igual que el shader sin M26" % skin, old == 0, str(old))
		var report := []
		for id: String in body_material.skin_material_ids():
			body_material.set_skin(mesh, "skin_material", _index(id))
			var changed := _different(face, await _capture(FACE))
			if id == "tela":
				check("%s: Tela: como la piel normal (sin brillo, metal, borde ni emisión)" % skin, changed == 0, str(changed))
			else:
				check("%s: %s: cambia la piel" % [skin, body_material.skin_material_names()[_index(id)]], changed > CHANGED, str(changed))
			report.append("%s %d" % [id, changed])
		body_material.set_skin(mesh, "skin_material", 0.0)
		var back := _different(face, await _capture(FACE))
		check("%s: material a 0: la imagen es la de antes" % skin, back == 0, str(back))
		print("MEDIDA %s, píxeles cambiados: %s" % [skin, ", ".join(report)])


## El material «cuerpo» del .glb exportado (importado de nuevo).
func _export(path: String) -> StandardMaterial3D:
	var error: Error = view.export_glb(path)
	if error != OK:
		check("exportar %s" % path, false, "error %d" % error)
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for found: Material in state.get_materials():
		if found is StandardMaterial3D and found.resource_name == "cuerpo":
			return found
	return null


func _capture(shot: Array) -> Image:
	view.frame_timer.stop()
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
