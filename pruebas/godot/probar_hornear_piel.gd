extends SceneTree
# Paso M4 (PO.5, ruta/pasos/M4_hornear_piel.md): la piel del .glb lleva también las pecas por zona y la sombra de ojos
# (SkinPaint); la línea de arriba del ojo, el grosor del delineado (EyeTexture); el .tres, los mapas de la piel solo si
# se usan. De serie, todo igual que antes. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_hornear_piel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en skin_paint.gd, `_region` que devuelve siempre 1.0 → «pecas por zona…»; en `_paint_shadow`,
# `* amounts[c]` quitado → «sombra 0,5…» y «solo su máscara»; en eye_texture.gd, sin `* v["liner_thickness"]` → «delineado…».

const SIZE := 1024  # = el ancho de los mapas (el exportador usa 2048)
const SKIN := Color(0.96, 0.80, 0.70)
const GREEN := Color(0.2, 0.8, 0.3)
const TOLERANCE := 2  # /255
const REGION_SHARE := 0.95  # PROVISIONAL: parte de las pecas que cae en su región (el resto, celdas en el borde)

var repo: String
var paint
var material
var species
var zones: Image
var regions: Image
var makeup: Image
var peaks := []  # el píxel de maquillaje.png con más R, G y B
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	paint = load(repo.path_join("godot/addons/creador/skin_paint.gd"))
	material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	species = load(repo.path_join("godot/addons/creador/species_data.gd")).new()
	species.load_folder(repo.path_join("godot/datos/humana"))
	zones = species.skin_zones.get_image()
	regions = species.skin_regions.get_image()
	makeup = species.skin_makeup.get_image()
	for channel in 3:
		peaks.append(_peak(channel))
	_check_defaults()
	_check_regions()
	_check_shadow()
	_check_liner()
	await _check_export()
	print("RESULTADO: TODO BIEN" if failures == 0 else "RESULTADO: %d FALLOS" % failures)
	quit(0 if failures == 0 else 1)


func _paint(params: Dictionary, with_maps := true) -> Image:
	return paint.skin_image(SIZE, SKIN, zones, params, regions if with_maps else null, makeup if with_maps else null)


## De serie, con o sin mapas, la misma imagen (el .glb de siempre).
func _check_defaults() -> void:
	var start: Dictionary = material.SKIN_START.duplicate()
	_check(_paint(start).get_data() == _paint(start, false).get_data(), "de serie: igual con y sin mapas")
	start["freckles"] = 5.0
	_check(_paint(start).get_data() == _paint(start, false).get_data(), "pecas nivel 5, regiones a 1: igual con y sin mapas")


## Cuántos píxeles cambian, por región (0: fuera de las 9).
func _changed_by_region(image: Image) -> Dictionary:
	var counts := {}
	for y in SIZE:
		for x in SIZE:
			if _distance(image.get_pixel(x, y), SKIN) > 1:
				var id := roundi(regions.get_pixel(x * regions.get_width() / SIZE, y * regions.get_height() / SIZE).r8 / 25.0)
				counts[id] = counts.get(id, 0) + 1
	return counts


func _total(counts: Dictionary) -> int:
	var total := 0
	for id: int in counts:
		total += counts[id]
	return total


func _check_regions() -> void:
	var cheeks := _changed_by_region(_paint({"freckles": 0.0, "freckle_cheeks": 2.0}))
	var share := float(cheeks.get(2, 0)) / maxi(_total(cheeks), 1)
	print("MEDIDA nivel 0, mejillas a 2: %d píxeles, %.3f en la región 2 (%s)" % [_total(cheeks), share, str(cheeks)])
	_check(_total(cheeks) > 0 and share >= REGION_SHARE, "pecas por zona: nivel 0 y mejillas a 2, pecas en las mejillas")
	var none := {"freckles": 5.0}
	for name: String in paint.REGIONS:
		none[name] = 0.0
	_check(_total(_changed_by_region(_paint(none))) == 0, "pecas por zona: todas las regiones a 0, ninguna peca")
	var all := _changed_by_region(_paint({"freckles": 10.0}))
	var no_legs := _changed_by_region(_paint({"freckles": 10.0, "freckle_legs": 0.0}))
	print("MEDIDA nivel 10, piernas: %d píxeles; con piernas a 0: %d" % [all.get(9, 0), no_legs.get(9, 0)])
	_check(all.get(9, 0) > 0 and no_legs.get(9, 0) <= all.get(9, 0) * (1.0 - REGION_SHARE),
		"pecas por zona: piernas a 0, casi nada en las piernas")


## El píxel de maquillaje.png con más valor en el canal (en píxeles).
func _peak(channel: int) -> Vector2i:
	var best := -1.0
	var at := Vector2i.ZERO
	for y in makeup.get_height():
		for x in makeup.get_width():
			var value: float = makeup.get_pixel(x, y)[channel]
			if value > best:
				best = value
				at = Vector2i(x, y)
	return at


func _check_shadow() -> void:
	var off := _paint({"shadow_amount": 0.0})
	_check(off.get_data() == _paint({}, false).get_data(), "sombra a 0: la piel sin cambios")
	var names := ["shadow_amount", "shadow_under", "shadow_wing"]
	for channel in 3:
		var params := {"shadow_soft": 0.0, "shadow_color": GREEN}
		params[names[channel]] = 1.0
		var started := Time.get_ticks_msec()
		var image := _paint(params)
		var at: Vector2i = peaks[channel] * SIZE / makeup.get_width()
		print("MEDIDA %s (%d ms): %s en el pico" % [names[channel], Time.get_ticks_msec() - started, _bytes(image.get_pixelv(at))])
		_check(_distance(image.get_pixelv(at), GREEN) <= TOLERANCE and _distance(image.get_pixel(10, 10), SKIN) <= 1,
			"sombra: %s a 1, el color elegido en su máscara y nada lejos" % names[channel])
		for other in 3:  # en el pico de otra máscara donde la suya no llega a 0,5, nada
			var there: Vector2i = peaks[other]
			if other != channel and makeup.get_pixelv(there)[channel] < 0.5:
				_check(_distance(image.get_pixelv(there * SIZE / makeup.get_width()), SKIN) <= 1,
					"sombra: %s, solo su máscara (nada en el pico de %s)" % [names[channel], names[other]])
	var half := _paint({"shadow_amount": 0.5, "shadow_soft": 0.0, "shadow_color": GREEN})
	var expected := SKIN.srgb_to_linear().lerp(GREEN.srgb_to_linear(), 0.5).linear_to_srgb()
	_check(_distance(half.get_pixelv(peaks[0] * SIZE / makeup.get_width()), expected) <= TOLERANCE, "sombra 0,5: mitad de camino")


func _check_liner() -> void:
	var eye_texture = load(repo.path_join("godot/addons/creador/eye_texture.gd"))
	var uvs := PackedVector2Array([Vector2(0.0, -0.003), Vector2(1.0, 0.003)])
	var counts := []
	for thickness: float in [1.0, 3.0]:
		var values: Dictionary = eye_texture.LINE_DEFAULTS.duplicate()
		values["liner_thickness"] = thickness
		var image: Image = eye_texture.bake_line(uvs, values, 256)["image"]
		var inked := 0
		for y in image.get_height():
			for x in image.get_width():
				inked += 1 if image.get_pixel(x, y).a > 0.5 else 0
		counts.append(inked)
	print("MEDIDA delineado, píxeles con tinta (grosor 1 y 3): %s" % str(counts))
	_check(counts[1] > counts[0], "delineado: grosor 3, más línea que grosor 1")


## Exportar en anime con sombra de ojos, pecas de mejilla y delineado grueso; y de serie.
func _check_export() -> void:
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var mesh: MeshInstance3D = view.species.mesh
	material.set_color(mesh, "skin_color", SKIN)
	material.set_garment_visible(mesh, false)
	view.set_anime_style(true)
	var plain := _export(view, "user://hornear_serie.glb")
	var plain_tres: ShaderMaterial = load("user://hornear_serie.tres")
	print("MEDIDA .tres de serie: %d bytes" % _size("user://hornear_serie.tres"))
	_check(plain_tres != null and plain_tres.get_shader_parameter("skin_makeup") == null
		and plain_tres.get_shader_parameter("skin_regions") == null and plain_tres.get_shader_parameter("skin_thickness") == null,
		".tres de serie: sin mapas de regiones, maquillaje ni grosor")
	material.set_skin(mesh, "shadow_amount", 1.0)
	material.set_skin(mesh, "shadow_soft", 0.0)
	material.set_color(mesh, "shadow_color", GREEN)
	material.set_skin(mesh, "freckle_cheeks", 2.0)
	material.set_skin(mesh, "liner_thickness", 3.0)
	view.sync_lines()
	var job: Dictionary = view.start_export()
	var liner := -1.0
	for entry: Dictionary in job["eye_values"]:
		var line_name := String(entry["name"])
		if line_name.begins_with("linea_") and not line_name.begins_with("linea_inferior_"):
			liner = entry["values"].get("liner_thickness", -1.0)
	_check(liner == 3.0, "exportar: la línea de arriba lleva el grosor del delineado", str(liner))
	var started := Time.get_ticks_msec()
	var made := _export(view, "user://hornear_maquillaje.glb")
	print("MEDIDA exportar con sombra y pecas por zona: %d ms" % (Time.get_ticks_msec() - started))
	var at: Vector2i = peaks[0] * 2048 / makeup.get_width()
	_check(made != null and _distance(made.get_pixelv(at), GREEN) <= TOLERANCE, "exportar: el .glb lleva la sombra de ojos",
		_bytes(made.get_pixelv(at)) if made != null else "sin textura")
	var dotted := 0
	if made != null and plain != null:
		for y in range(0, 2048, 2):
			for x in range(0, 2048, 2):
				var id := roundi(regions.get_pixel(x / 2, y / 2).r8 / 25.0)
				dotted += 1 if id == 2 and _distance(made.get_pixel(x, y), plain.get_pixel(x, y)) > 1 else 0
	_check(dotted > 0, "exportar: el .glb lleva las pecas de las mejillas", str(dotted))
	var tres: ShaderMaterial = load("user://hornear_maquillaje.tres")
	print("MEDIDA .tres con regiones y maquillaje: %d bytes" % _size("user://hornear_maquillaje.tres"))
	_check(tres != null and tres.get_shader_parameter("skin_makeup") != null and tres.get_shader_parameter("skin_regions") != null
		and tres.get_shader_parameter("skin_thickness") == null, ".tres: lleva regiones y maquillaje (en uso), no el grosor")
	var mixed := 0  # regiones reducidas sin mezclar: solo múltiplos de 25 (id × 25)
	if tres != null and tres.get_shader_parameter("skin_regions") != null:
		var small: Image = tres.get_shader_parameter("skin_regions").get_image()
		for y in small.get_height():
			for x in small.get_width():
				mixed += 1 if small.get_pixel(x, y).r8 % 25 != 0 else 0
	_check(mixed == 0, ".tres: las regiones, sin mezclar", str(mixed))
	material.set_skin(mesh, "translucency", 0.5)
	_check(material.standalone(mesh).get_shader_parameter("skin_thickness") != null, ".tres: con translucidez, lleva el grosor")
	main.free()


func _export(view, path: String) -> Image:
	var error: Error = view.export_glb(path)
	if error != OK:
		_check(false, "exportar %s (error %d)" % [path, error])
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


func _size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file != null else -1


func _bytes(color: Color) -> String:
	return "(%d,%d,%d)" % [color.r8, color.g8, color.b8]


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _check(ok: bool, text: String, detail := "") -> bool:
	print(("  bien  " if ok else "  FALLO ") + text + (" " + detail if detail != "" else ""))
	failures += 0 if ok else 1
	return ok
