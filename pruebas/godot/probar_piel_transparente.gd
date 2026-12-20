extends SceneTree
# D20a (ruta/pasos/D20_pieles_especiales.md): piel transparente. Con el programa entero (main.gd). Sin ventana.
# - Material: con 0, el de siempre (shader, contorno, cadena); con > 0, la copia transparente (SkinClear), el contorno
#   transparente detrás de lo transparente (prioridad 1) y la prepasada antes (−1); recorte, NaN y piezas rechazadas;
#   los ojos no cambian; unlit, cambio de estilo y vuelta a 0.
# - Preset: sin transparencia, el texto de siempre; con ella, ida y vuelta; lectura tolerante.
# - Material de piel: Cristal pone su transparencia; uno opaco tras él, 0; entre opacos no cambia.
# - .tres: los shaders transparentes incrustados y las pasadas; .glb: BLEND y alfa del vértice (piel 1 − t, prenda 1);
#   con 0 tras volver de > 0, el mismo archivo (sha256). Deshacer en Acabado.
# - D20b: «Fantasma», el último de serie: transparente (pone 0,6 en la barra), con borde y emisión.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_piel_transparente.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en skin_clear.gd, put() sin «link(material)» -> fallan las de la cadena; en glb_exporter.gd,
# _material sin TRANSPARENCY_ALPHA -> falla «BLEND»; D20b: Fantasma sin «transparencia» en materiales.json -> falla «Fantasma».

const CLEAR := 0.5
const ALPHA_TOLERANCE := 0.01  # PROVISIONAL (D20a): el alfa del vértice del .glb releído (8 bits o float)
var failures := 0
var repo: String
var bm: GDScript
var clear_script: GDScript
var main: Control
var mesh: MeshInstance3D


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	bm = load(repo.path_join("godot/addons/creador/body_material.gd"))
	clear_script = bm.SkinClear
	main = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		mesh = main.body_view.species.mesh
		main.body_view.set_style_name("anime")
		_check_shaders()
		var glb_before := _export_sha("user://piel_clara_antes.glb")
		var text_before := _preset_text()
		_check_material()
		_check_preset(text_before)
		_check_choice()
		_check_tres()
		_check_glb()
		check(".glb con 0 tras volver de > 0: el mismo archivo", _export_sha("user://piel_clara_despues.glb") == glb_before)
		_check_undo()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_shaders() -> void:
	for soft: bool in [true, false]:
		var code: String = clear_script.shader(soft).code
		check("copia %s: transparente, alfa y prenda del .glb" % ("anime" if soft else "clásica"),
			code.contains("blend_mix") and code.contains("ALPHA = mix(1.0 - skin_clear") and code.contains("clear_vertex_alpha(COLOR.a)"))
	var line: String = clear_script.outline_shader().code
	check("contorno transparente", line.contains("blend_mix") and line.contains("ALPHA = 1.0 - skin_clear")
		and line.contains("clear_vertex_alpha(COLOR.a)"))


func _check_material() -> void:
	var material := mesh.material_override as ShaderMaterial
	var outline := material.get_meta("outline") as ShaderMaterial
	var color: Color = bm.get_color(mesh, "skin_color")
	var eyes: Array = main.body_view.eyes.map(func(e: MeshInstance3D) -> Array: return [e.material_override.shader, e.material_override.render_priority])
	_check_opaque("con 0")
	check("pone 0,5", bm.set_skin_clear(mesh, CLEAR) and is_equal_approx(bm.skin_clear(mesh), CLEAR))
	check("shader: la copia transparente del anime", material.shader == clear_script.shader(true) and bm.is_soft(mesh)
		and bm.style_id(mesh) == "anime")
	check("los parámetros siguen (color de piel)", bm.get_color(mesh, "skin_color") == color)
	check("contorno transparente, con su alfa, después de lo transparente", outline.shader == clear_script.outline_shader()
		and outline.render_priority == 1 and is_equal_approx(outline.get_shader_parameter("skin_clear"), CLEAR))
	var pre := material.get_meta(clear_script.PRE_META) as ShaderMaterial
	check("cadena: material → contorno → prepasada (−1)", material.next_pass == outline and outline.next_pass == pre
		and pre != null and pre.render_priority == -1)
	check("los ojos no cambian (opacos)", main.body_view.eyes.map(func(e: MeshInstance3D) -> Array:
		return [e.material_override.shader, e.material_override.render_priority]) == eyes)
	check("recorte al máximo", bm.set_skin_clear(mesh, 5.0) and is_equal_approx(bm.skin_clear(mesh), clear_script.MAX))
	check("NaN rechazado", not bm.set_skin_clear(mesh, NAN) and is_equal_approx(bm.skin_clear(mesh), clear_script.MAX))
	var hair := main.body_view.species.mesh.duplicate() as MeshInstance3D
	bm.apply(hair, true)
	check("una pieza no se vuelve transparente", not bm.set_skin_clear(hair, CLEAR))
	hair.free()
	bm.set_skin_clear(mesh, CLEAR)
	bm.set_unlit(mesh, true)
	check("unlit: sin contorno, con prepasada", material.next_pass == pre)
	bm.set_unlit(mesh, false)
	check("sin unlit: vuelve el contorno", material.next_pass == outline and outline.next_pass == pre)
	main.body_view.set_style_name("semirrealista")
	check("otro estilo (SH.10: semirrealista): sigue transparente", is_equal_approx(bm.skin_clear(mesh), CLEAR)
		and material.shader == clear_script.shader(true) and bm.style_id(mesh) == "semirrealista")
	main.body_view.set_style_name("anime")
	check("vuelta al anime: sigue transparente", is_equal_approx(bm.skin_clear(mesh), CLEAR) and bm.is_soft(mesh))
	bm.set_skin_clear(mesh, 0.0)
	_check_opaque("vuelta a 0")


func _check_opaque(label: String) -> void:
	var material := mesh.material_override as ShaderMaterial
	var outline := material.get_meta("outline") as ShaderMaterial
	check(label + ": el material de siempre", material.shader == bm.SOFT_SHADER and outline.shader == bm.OUTLINE_SHADER
		and outline.render_priority == 0 and material.next_pass == outline and outline.next_pass == null
		and not material.has_meta(clear_script.PRE_META) and bm.skin_clear(mesh) == 0.0)


func _check_preset(text_before: String) -> void:
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	check("preset con 0: el texto de siempre, sin la clave", _preset_text() == text_before
		and not text_before.contains("transparencia_piel"))
	bm.set_skin_clear(mesh, 0.37)
	var data: Dictionary = _preset_dict()
	check("preset con 0,37: la clave", is_equal_approx(data.get("transparencia_piel", -1.0), 0.37))
	var loaded: Dictionary = preset.from_dict(data, main.body_view.SPECIES, main.body_view.species.sliders)
	bm.set_skin_clear(mesh, 0.0)
	preset.apply_look(mesh, loaded)
	check("preset: ida y vuelta", loaded["error"] == "" and is_equal_approx(bm.skin_clear(mesh), 0.37), loaded["error"])
	for wrong: Array in [["texto", 0.0], [5.0, clear_script.MAX], [-1.0, 0.0]]:
		data["transparencia_piel"] = wrong[0]
		loaded = preset.from_dict(data, main.body_view.SPECIES, main.body_view.species.sliders)
		check("preset: %s → %s" % wrong, loaded["error"] == "" and is_equal_approx(loaded["transparencia_piel"], wrong[1]))
	data.erase("transparencia_piel")
	preset.apply_look(mesh, preset.from_dict(data, main.body_view.SPECIES, main.body_view.species.sliders))
	check("preset sin la clave: opaca", bm.skin_clear(mesh) == 0.0)


func _check_choice() -> void:
	var ids: Array = bm.skin_material_ids()
	bm.set_skin_choice(mesh, ids.find("cristal") + 1)
	check("Cristal pone su transparencia (0,85)", is_equal_approx(bm.skin_clear(mesh), 0.85), str(bm.skin_clear(mesh)))
	bm.set_skin_choice(mesh, ids.find("piedra") + 1)
	check("Piedra tras Cristal: opaca", bm.skin_clear(mesh) == 0.0)
	bm.set_skin_clear(mesh, 0.3)
	bm.set_skin_choice(mesh, ids.find("metal") + 1)
	check("entre opacos no cambia", is_equal_approx(bm.skin_clear(mesh), 0.3))
	var ghost: Dictionary = bm.skin_material_values(ids.find("fantasma") + 1)
	check("Fantasma: el último de serie, con borde y emisión", ids.back() == "fantasma" and ghost["zone_rim"] > 0.0
		and ghost["zone_emission"] > 0.0, str(ghost))
	bm.set_skin_choice(mesh, ids.find("fantasma") + 1)
	check("Fantasma pone su transparencia (0,6)", is_equal_approx(bm.skin_clear(mesh), 0.6), str(bm.skin_clear(mesh)))
	bm.set_skin_choice(mesh, 0)
	check("piel normal tras Fantasma: opaca", bm.skin_clear(mesh) == 0.0)
	bm.set_skin_clear(mesh, 0.0)


func _check_tres() -> void:
	bm.set_skin_clear(mesh, CLEAR)
	var copy: ShaderMaterial = bm.standalone(mesh)
	var outline := copy.get_meta("outline") as ShaderMaterial
	var pre := outline.next_pass as ShaderMaterial
	check(".tres: shaders transparentes incrustados", copy.shader.resource_path == ""
		and copy.shader.code == clear_script.shader(true).code and outline.shader.code == clear_script.outline_shader().code
		and is_equal_approx(copy.get_shader_parameter("skin_clear"), CLEAR))
	check(".tres: cadena y prioridades", copy.next_pass == outline and pre != null and pre.render_priority == -1
		and outline.render_priority == 1 and pre.shader.resource_path == "")
	bm.set_skin_clear(mesh, 0.0)
	check(".tres con 0: el de siempre", bm.standalone(mesh).shader.code == bm.SOFT_SHADER.code)


func _check_glb() -> void:
	bm.set_skin_clear(mesh, CLEAR)
	var path := "user://piel_clara.glb"
	check("exporta", main.body_view.export_glb(path) == OK)
	var state := GLTFState.new()
	var read := GLTFDocument.new().append_from_file(ProjectSettings.globalize_path(path), state)
	var json: Dictionary = state.json if read == OK else {}
	var body: Dictionary = {}
	for found: Dictionary in json.get("materials", []):
		if found.get("name", "") == "cuerpo":
			body = found
	check(".glb: el cuerpo con alphaMode BLEND", body.get("alphaMode", "") == "BLEND", str(body.get("alphaMode")))
	var alphas := _body_alphas(state)
	check(".glb: alfa del vértice 1 − t en la piel y 1 en la prenda", alphas.size() == 2
		and absf(alphas[0] - (1.0 - CLEAR)) < ALPHA_TOLERANCE and absf(alphas[1] - 1.0) < ALPHA_TOLERANCE, str(alphas))
	var game: StandardMaterial3D = load(repo.path_join("godot/addons/creador/glb_exporter.gd"))._material(
		{"clear": CLEAR, "game": true, "skin": Color.WHITE})
	check("«juego» (una malla): la piel opaca", game.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	bm.set_skin_clear(mesh, 0.0)


## [el alfa más bajo, el más alto] del color por vértice del cuerpo releído.
func _body_alphas(state: GLTFState) -> Array:
	for gltf_mesh: GLTFMesh in state.get_meshes():
		var imported: ImporterMesh = gltf_mesh.mesh
		for surface in imported.get_surface_count():
			var material := imported.get_surface_material(surface)
			if material == null or material.resource_name != "cuerpo":
				continue
			var colors: PackedColorArray = imported.get_surface_arrays(surface)[Mesh.ARRAY_COLOR]
			var low := 1.0
			var high := 0.0
			for c: Color in colors:
				low = minf(low, c.a)
				high = maxf(high, c.a)
			return [low, high]
	return []


func _check_undo() -> void:
	var panel = main.finish_panel
	var editor = main.editor
	var before: Dictionary = panel._finish_state()
	panel.clear_slider.value = 0.6
	var set_to: float = bm.skin_clear(mesh)
	check("Acabado: la barra pone la transparencia", absf(set_to - 0.6) < 0.01, str(set_to))
	editor.undo()
	check("Deshacer: vuelve a 0", bm.skin_clear(mesh) == 0.0 and panel._finish_state() == before)
	editor.redo()
	check("Rehacer: otra vez 0,6", is_equal_approx(bm.skin_clear(mesh), set_to))
	panel.reset()
	check("Restablecer acabado: opaca", bm.skin_clear(mesh) == 0.0 and panel.clear_slider.value == 0.0)


func _preset_dict() -> Dictionary:
	return load(repo.path_join("godot/app/preset_file.gd")).to_dict("x", main.body_view, main.editor.values)


func _preset_text() -> String:
	return load(repo.path_join("godot/app/preset_file.gd")).to_text("x", main.body_view, main.editor.values)


func _export_sha(path: String) -> String:
	return FileAccess.get_sha256(path) if main.body_view.export_glb(path) == OK else "error"


func check(label: String, ok: bool, detail := "") -> void:
	print(("ok     " if ok else "FALLO  ") + label + ("" if ok or detail == "" else "  -> " + detail))
	if not ok:
		failures += 1
