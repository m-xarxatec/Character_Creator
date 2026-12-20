extends SceneTree
# Paso D19b (ruta/pasos/D19_manchas_rayas_escamas.md §5.5): relieve del dibujo de la piel, solo en el semirrealista.
# Sin ventana: lo visual lo juzga el usuario.
# - Shader: pattern_relief y pattern_bump (0 de serie); pattern_height y skin_height (SH.13),
#   leídas del shader y evaluadas con Expression sobre la altura de verdad de unas escamas: con relief_bump 1 el centro
#   de la escama queda más alto que su surco; con relief_bump 0 (anime y clásico), «Relieve» 0 o en la prenda, nada.
#   El clásico (toon.gdshader) no la lee.
# - Material: con dibujo y «Relieve», textura y fuerza puestas (y vuelven tras pasar por el anime); sin dibujo o con
#   «Relieve» 0, ninguna (el material de antes). Guardado: «relieve» de serie 0,5, recortado a 0–1.
# - Exportar: semirrealista, el .glb más oscuro en un surco con relieve que sin él y el .tres con la altura a 512²;
#   anime, el .glb idéntico con y sin relieve y el .tres sin ella.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_dibujo_piel_relieve.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft, «(relief_depth(uv, skin) - pattern_height(uv, skin))» → «relief_depth(uv, skin)» (no sumar el dibujo)
# → falla «el centro de la escama, más alto que el surco».

const MIN_STEP := 0.0003  # PROVISIONAL: m entre el centro de una escama y su surco con «Relieve» 1 (semirrealista)
const MIN_DARK := 8  # PROVISIONAL (/255): cuánto más oscuro sale un surco en el .glb con relieve 1

var failures := 0
var repo: String
var code: String
var pattern_script: GDScript
var body_material: GDScript
var view
var mesh: MeshInstance3D


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var addon := repo.path_join("godot/addons/creador")
	code = FileAccess.get_file_as_string(addon.path_join("toon_soft.gdshader"))
	pattern_script = load(addon.path_join("skin_pattern.gd"))
	body_material = load(addon.path_join("body_material.gd"))
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await _wait(5)
	mesh = view.species.mesh
	body_material.set_garment_visible(mesh, false)
	_check_clean()
	_check_shader()
	_check_material()
	_check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _pattern(type: String, extra := {}) -> Dictionary:
	var one := {"tipo": type}
	one.merge(extra, true)
	return pattern_script.clean(one)


func _check_clean() -> void:
	check("guardado: «relieve» de serie 0,5 y recortado a 0–1", _pattern("tigre")["relieve"] == 0.5
		and _pattern("tigre", {"relieve": 7})["relieve"] == 1.0 and _pattern("tigre", {"relieve": -1})["relieve"] == 0.0)


## Una expresión del shader con sus nombres, como Expression de Godot (o null).
func _expression(text: String, names: PackedStringArray) -> Expression:
	var expr := Expression.new()
	if expr.parse(text, names) != OK:
		print("ERROR: no se lee «%s» (%s)" % [text, expr.get_error_text()])
		return null
	return expr


func _check_shader() -> void:
	check("uniforms pattern_relief y pattern_bump (0 de serie)", code.contains("uniform sampler2D pattern_relief : hint_default_black")
		and code.contains("uniform float pattern_bump : hint_range(0.0, 1.0) = 0.0;"))
	var classic := FileAccess.get_file_as_string(repo.path_join("godot/addons/creador/toon.gdshader"))
	check("el clásico no lee la altura del dibujo", not classic.contains("pattern_relief"))
	check("con pattern_bump 0, pattern_height da 0", code.contains("\tif (pattern_bump <= 0.0) { return 0.0; }"))
	var ret := RegEx.create_from_string("float pattern_height\\(vec2 uv, float skin\\) \\{[\\s\\S]*?\\n\\treturn (.*);\\n\\}").search(code)
	var line := RegEx.create_from_string("float skin_height\\(vec2 uv, float skin\\) \\{\\n\\treturn ([^;]*);").search(code)  # SH.13
	var unit := RegEx.create_from_string("const float PATTERN_HEIGHT = ([0-9.]+);").search(code)
	var meters := RegEx.create_from_string("const float RELIEF_HEIGHT = ([0-9.]+);").search(code)
	if ret == null or line == null or unit == null or meters == null:
		check("pattern_height, skin_height y sus constantes se leen del shader", false)
		return
	var pattern_height := _expression(ret.get_string(1).replace("texture(pattern_relief, uv).r", "high"),
		["PATTERN_HEIGHT", "pattern_bump", "high", "skin"])
	var height := _expression(line.get_string(1).replace("pattern_height(uv, skin)", "ph").replace("relief_depth(uv, skin)", "depth"),
		["RELIEF_HEIGHT", "relief_bump", "depth", "ph"])
	if pattern_height == null or height == null:
		check("pattern_height y height se evalúan", false)
		return
	var high: Image = pattern_script.relief(mesh, _pattern("dragon", {"relieve": 1.0}), view.species.skin_regions)
	var low_high := _extremes(high)
	var at := func(h: float, bump: float, relief_bump: float, skin: float) -> float:
		var ph: float = pattern_height.execute([float(unit.get_string(1)), bump, h, skin])
		return height.execute([float(meters.get_string(1)), relief_bump, 0.0, ph])
	var step: float = at.call(low_high[1], 1.0, 1.0, 1.0) - at.call(low_high[0], 1.0, 1.0, 1.0)
	print("MEDIDA altura del dragón (0–1): surco %.3f, centro %.3f → %.2f mm" % [low_high[0], low_high[1], step * 1000.0])
	check("semirrealista: el centro de la escama, más alto que el surco", step >= MIN_STEP, "%.5f m" % step)
	check("relief_bump 0 (anime y clásico): sin altura", at.call(low_high[1], 1.0, 0.0, 1.0) == 0.0)
	check("«Relieve» 0: sin altura", at.call(low_high[1], 0.0, 1.0, 1.0) == 0.0)
	check("en la prenda: sin altura", at.call(low_high[1], 1.0, 1.0, 0.0) == 0.0)


## [la más baja, la más alta] de la altura (0–1) en una fila con dibujo cerca del centro de la imagen.
func _extremes(high: Image) -> Array:
	if high == null:
		return [0.0, 0.0]
	var bytes := high.get_data()
	var low := 255
	var top := 0
	for i: int in pattern_script.coverage(mesh, _pattern("dragon", {"relieve": 1.0}), view.species.skin_regions)["idx"]:
		low = mini(low, bytes[i])
		top = maxi(top, bytes[i])
	return [low / 255.0, top / 255.0]


func _check_material() -> void:
	view.set_style_name("semirrealista")
	var material := mesh.material_override as ShaderMaterial
	body_material.set_pattern(mesh, _pattern("serpiente", {"relieve": 0.8}))
	check("con dibujo y relieve: textura y fuerza puestas", material.get_shader_parameter("pattern_relief") is Texture2D
		and is_equal_approx(material.get_shader_parameter("pattern_bump"), 0.8))
	view.set_style_name("anime")
	view.set_style_name("semirrealista")
	material = mesh.material_override as ShaderMaterial
	check("tras pasar por el anime, vuelven", material.get_shader_parameter("pattern_relief") is Texture2D
		and is_equal_approx(material.get_shader_parameter("pattern_bump"), 0.8))
	body_material.set_pattern(mesh, _pattern("serpiente", {"relieve": 0.0}))
	check("«Relieve» 0: ninguna", material.get_shader_parameter("pattern_relief") == null
		and material.get_shader_parameter("pattern_bump") == null)
	body_material.set_pattern(mesh, {})
	check("sin dibujo: ninguna (el material de antes)", material.get_shader_parameter("pattern_relief") == null
		and material.get_shader_parameter("pattern_bump") == null and not material.has_meta("dibujo_relieve"))


func _check_export() -> void:
	var pattern := {"usar_tono": false, "color": [0.3, 0.5, 0.3], "solo_encima": false}
	view.set_style_name("semirrealista")
	body_material.set_pattern(mesh, _pattern("dragon", pattern.merged({"relieve": 1.0})))
	var grooves: Image = body_material.pattern_grooves(mesh)
	var at := -1
	if grooves != null:
		var bytes := grooves.get_data()
		for i: int in grooves.get_meta("pintados"):
			if bytes[i] > 200:
				at = i
				break
	var with := _export("user://dibujo_relieve_semi.glb")
	var tres: ShaderMaterial = load("user://dibujo_relieve_semi.tres")
	body_material.set_pattern(mesh, _pattern("dragon", pattern.merged({"relieve": 0.0})))
	var without := _export("user://dibujo_relieve_semi_0.glb")
	var flat: ShaderMaterial = load("user://dibujo_relieve_semi_0.tres")
	var size: int = pattern_script.SIZE
	var texel := Vector2i(at % size, at / size)
	var drop := -1
	if at >= 0 and with != null and without != null:
		drop = without.get_pixelv(texel).r8 - with.get_pixelv(texel).r8
	print("MEDIDA .glb: un surco del dragón sale %d/255 más oscuro con relieve 1" % drop)
	check("semirrealista: el .glb más oscuro en el surco con relieve", drop >= MIN_DARK, str(drop))
	var small: Texture2D = tres.get_shader_parameter("pattern_relief") if tres != null else null
	check("semirrealista: el .tres con la altura a 512² (y sin relieve, ninguna)", small != null
		and small.get_size() == Vector2(512, 512) and is_equal_approx(tres.get_shader_parameter("pattern_bump"), 1.0)
		and flat != null and flat.get_shader_parameter("pattern_relief") == null)
	view.set_style_name("anime")
	body_material.set_pattern(mesh, _pattern("dragon", pattern.merged({"relieve": 1.0})))
	check("anime: sin surcos que pintar", body_material.pattern_grooves(mesh) == null)
	var anime := _export("user://dibujo_relieve_anime.glb")
	var anime_tres: ShaderMaterial = load("user://dibujo_relieve_anime.tres")
	body_material.set_pattern(mesh, _pattern("dragon", pattern.merged({"relieve": 0.0})))
	var anime_flat := _export("user://dibujo_relieve_anime_0.glb")
	check("anime: el .glb idéntico con y sin relieve", anime != null and anime_flat != null
		and anime.get_data() == anime_flat.get_data())
	check("anime: el .tres sin la altura", anime_tres != null and anime_tres.get_shader_parameter("pattern_relief") == null)
	body_material.set_pattern(mesh, {})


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


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
