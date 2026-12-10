extends SceneTree
# Paso M23 (ruta/pasos/M23_cicatrices_lunares_marcas.md): la biblioteca «marcas» (cicatrices, lunares y marcas) del
# sistema de tatuajes. Con ventana (el .glb sale del visor).
# - Biblioteca: 17 diseños 512² RGBA, cada uno con tono, rojo e inicial; su zona existe y su ancla también.
# - Cada diseño, con su valor inicial, pinta; los de la cara caen donde la cara (misma región que el lunar de prueba).
# - Color desde la piel: con piel clara y oscura el color es otro; «tono» positivo queda más claro que la piel y
#   negativo más oscuro, en las dos; al cambiar la piel con tatuajes puestos, la capa se vuelve a pintar.
# - Sin «tono» (la biblioteca de serie) el color sigue siendo el del tatuaje, aunque cambie la piel.
# - Guardar y abrir (preset) y .glb: las marcas vuelven y salen con el color de la piel.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 280 godot --path pruebas/godot -s probar_marcas.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en TattooLibrary.tone_color, devolver siempre skin → «claro/oscuro»; en set_color, quitar el
# repintado → «al cambiar la piel»; en TattooPaint.layer, no pasar skin → «piel clara y oscura».

const LIGHT := Color(0.96, 0.80, 0.70)
const DARK := Color(0.33, 0.20, 0.14)
const TOLERANCE := 2  # /255
const MIN_PAINTED := 30  # PROVISIONAL: texels (2048²) que pinta el diseño más pequeño (el lunar, 7 mm)
const FACE_REGION := 0.9  # PROVISIONAL: parte de lo pintado de cada diseño de cara que cae en la región de la cara
const CELL := Vector2i(320, 320)

var failures := 0
var repo: String
var library_script: GDScript
var paint_script: GDScript
var body_material: GDScript
var view
var mesh: MeshInstance3D
var regions: Image
var library: Dictionary


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	library_script = load(repo.path_join("godot/addons/creador/tattoo_library.gd"))
	paint_script = load(repo.path_join("godot/addons/creador/tattoo_paint.gd"))
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.life_on = false  # M34: sin parpadeo (capturas estables)
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.set_anime_style(true)
	mesh = view.species.mesh
	body_material.set_garment_visible(mesh, false)
	regions = view.species.skin_regions.get_image()
	regions.clear_mipmaps()
	regions.convert(Image.FORMAT_RGBA8)
	library = library_script.shared()
	_check_library()
	_check_paint()
	_check_skin_color()
	_check_save()
	_check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _marks() -> Array:
	var found: Array = library["bibliotecas"].filter(func(b: Dictionary) -> bool: return b["id"] == "marcas")
	return found[0]["disenos"] if found.size() == 1 else []


## Un tatuaje de la biblioteca con los valores iniciales del diseño.
func _mark(design: String, extra := {}) -> Dictionary:
	var one := {"biblioteca": "marcas", "diseno": design}
	one.merge(library_script.entry(library, "marcas", design).get("inicial", {}), true)
	one.merge(extra, true)
	return one


func _painted(layer: Image) -> PackedInt32Array:
	var out := PackedInt32Array()
	var bytes := layer.get_data()
	for i in layer.get_width() * layer.get_height():
		if bytes[4 * i + 3] > 0:
			out.append(i)
	return out


func _region(index: int) -> int:
	var size: int = paint_script.SIZE
	var x := (index % size) * regions.get_width() / size
	var y := (index / size) * regions.get_height() / size
	return roundi(regions.get_pixel(x, y).r * 255.0 / 25.0)


func _dominant(texels: PackedInt32Array) -> Array:
	var count := {}
	for i in texels:
		var r := 1 if _region(i) == 2 else _region(i)  # 1 y 2 de regiones.png: cara y mejillas = la cara
		count[r] = count.get(r, 0) + 1
	var best := [-1, 0]
	for region: int in count:
		if count[region] > best[1]:
			best = [region, count[region]]
	return [best[0], float(best[1]) / maxf(texels.size(), 1)]


## El texel de más alfa de la capa (o -1 si no hay o es menor de 0,3).
func _opaque(layer: Image) -> int:
	var bytes := layer.get_data()
	var best := -1
	var best_alpha := 76
	for i in _painted(layer):
		if bytes[4 * i + 3] > best_alpha:
			best = i
			best_alpha = bytes[4 * i + 3]
			if best_alpha == 255:
				break
	return best


func _pixel(layer: Image, index: int) -> Color:
	var size: int = paint_script.SIZE
	return layer.get_pixel(index % size, index / size)


func _luma(color: Color) -> float:
	return 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b


func _check_library() -> void:
	var marks := _marks()
	var good := marks.size() == 17 and marks.all(_complete)
	check("biblioteca «marcas»: 17 diseños 512² RGBA con tono, rojo e inicial", good, str(marks.size()))
	var bad := []
	var base: Dictionary = paint_script.base_of(mesh)
	for entry: Dictionary in marks:
		var zone: String = entry["inicial"].get("zona", "")
		if not library["zonas"].has(zone) or paint_script.anchor(base, library["zonas"], zone).is_empty():
			bad.append(entry["id"] + " → " + zone)
	check("la zona de serie de cada diseño existe y tiene ancla", bad.is_empty(), str(bad))
	var spots := {"ojo_l": Vector3(0.03, 1.55, 0.12), "ojo_r": Vector3(-0.03, 1.55, 0.12), "mejilla_l": Vector3(0.04, 1.51, 0.12),
		"mejilla_r": Vector3(-0.04, 1.51, 0.12), "puente": Vector3(0.0, 1.54, 0.13), "boca": Vector3(0.0, 1.49, 0.14)}
	var lost := []
	for zone_id: String in spots:
		var frame: Dictionary = paint_script.anchor(base, library["zonas"], zone_id)
		if frame.is_empty() or frame["c"].distance_to(spots[zone_id]) > 0.03 or frame["n"].z < 0.99:
			lost.append("%s %s" % [zone_id, frame.get("c")])
	check("zonas de la cara: ojos, mejillas, puente y boca, en su sitio (a menos de 3 cm) y mirando hacia delante", lost.is_empty(), str(lost))
	var names := marks.map(func(d: Dictionary) -> String: return d["id"])
	check("nombres distintos", names.size() == _unique(names).size())


func _complete(d: Dictionary) -> bool:
	return d["imagen"].get_size() == Vector2i(512, 512) and d["imagen"].get_format() == Image.FORMAT_RGBA8 \
		and d.has("tono") and d.has("rojo") and d.has("inicial")


func _unique(list: Array) -> Array:
	var out := []
	for item: Variant in list:
		if not item in out:
			out.append(item)
	return out


func _check_paint() -> void:
	var skin := Color(0.8, 0.8, 0.8)
	var face_region := 1
	var weak := []
	var off_face := []
	var total := 0
	for entry: Dictionary in _marks():
		var layer: Image = paint_script.layer(mesh, [_mark(entry["id"])], {}, skin)
		var texels := _painted(layer)
		total += texels.size()
		if texels.size() < MIN_PAINTED or not (layer.get_meta("avisos") as Array).is_empty():
			weak.append("%s %d" % [entry["id"], texels.size()])
		if entry["inicial"]["zona"] in ["ojo_l", "mejilla_l", "mejilla_r", "puente", "boca"]:
			var found := _dominant(texels)
			if found[0] != face_region or found[1] < FACE_REGION:
				off_face.append("%s región %d %.2f" % [entry["id"], found[0], found[1]])
		print("MEDIDA ", entry["id"], ": ", texels.size(), " texels, región ", _dominant(texels)[0])
	check("cada diseño pinta con su zona y sitio de serie, sin avisos", weak.is_empty(), str(weak))
	check("los diseños de la cara caen en las regiones de cara y mejillas", off_face.is_empty(), str(off_face))
	var mirrored: int = _painted(paint_script.layer(mesh, [_mark("ojeras")])).size()
	var single: int = _painted(paint_script.layer(mesh, [_mark("ojeras", {"espejo": false})])).size()
	check("ojeras: el espejo pinta también el otro ojo", mirrored > single * 1.8, "%d y %d" % [single, mirrored])


func _check_skin_color() -> void:
	var lighter: Array = library_script.tone_color(LIGHT, 0.3, 0.0)
	var darker: Array = library_script.tone_color(DARK, -0.4, 0.0)
	check("tone_color: + aclara y - oscurece, con piel clara y oscura",
		_luma(Color(lighter[0], lighter[1], lighter[2])) > _luma(LIGHT) and _luma(Color(darker[0], darker[1], darker[2])) < _luma(DARK))
	var scar := [_mark("corte_recto", {"opacidad": 1.0})]  # tono +
	var mole := [_mark("lunar", {"tamano": 0.04})]  # tono −
	body_material.set_color(mesh, "skin_color", LIGHT)
	body_material.set_tattoos(mesh, scar + mole)  # los dos a la vez, en la cara, sin encimarse: ver abajo
	var results := {}
	for tone: Array in [["clara", LIGHT], ["oscura", DARK]]:
		body_material.set_color(mesh, "skin_color", tone[1])  # con tatuajes puestos: se vuelve a pintar
		for design: String in ["corte_recto", "lunar", "ojeras", "manchas_claras", "quemadura"]:
			var layer: Image = paint_script.layer(mesh, [_mark(design, {"opacidad": 1.0, "tamano": 0.05})], {},
				body_material.skin_tone(mesh))
			var at := _opaque(layer)
			results[design + tone[0]] = _pixel(layer, at) if at >= 0 else Color(-1, 0, 0)
	for design: String in ["corte_recto", "lunar", "ojeras", "manchas_claras", "quemadura"]:
		var tone: float = library_script.entry(library, "marcas", design)["tono"]
		var light_mark: Color = results[design + "clara"]
		var dark_mark: Color = results[design + "oscura"]
		var found := light_mark.r >= 0.0 and dark_mark.r >= 0.0
		var red: float = library_script.entry(library, "marcas", design)["rojo"]
		var relative := found and (red > 0.2 or (tone > 0.0 and _luma(light_mark) > _luma(LIGHT) and _luma(dark_mark) > _luma(DARK))
			or (tone < 0.0 and _luma(light_mark) < _luma(LIGHT) and _luma(dark_mark) < _luma(DARK)))
		check("%s (tono %+.2f): piel clara y oscura dan colores distintos y relativos a la piel" % [design, tone], relative
			and _luma(light_mark) - _luma(dark_mark) > 0.1, "%s / %s" % [light_mark, dark_mark])
	# Cambiar la piel con marcas puestas repinta la capa del material.
	body_material.set_color(mesh, "skin_color", LIGHT)
	body_material.set_tattoos(mesh, [_mark("lunar", {"tamano": 0.04, "opacidad": 1.0})])
	var layer_light: Image = body_material.tattoo_image(mesh)
	var at := _opaque(layer_light)
	var before := _pixel(layer_light, at)
	body_material.set_color(mesh, "skin_color", DARK)
	var after := _pixel(body_material.tattoo_image(mesh), at)
	check("al cambiar la piel con marcas puestas, la capa se vuelve a pintar", at >= 0 and _luma(before) - _luma(after) > 0.1,
		"%s → %s" % [before, after])
	# Sin «tono» (serie): el color del tatuaje no sigue a la piel.
	var plain := {"biblioteca": "serie", "diseno": "corazon", "zona": "antebrazo_l", "tamano": 0.1, "color": [0.2, 0.8, 0.3]}
	body_material.set_color(mesh, "skin_color", LIGHT)
	body_material.set_tattoos(mesh, [plain])
	var layer_a: Image = body_material.tattoo_image(mesh)
	var spot := _opaque(layer_a)
	body_material.set_color(mesh, "skin_color", DARK)
	check("un tatuaje de serie conserva su color con otra piel", spot >= 0
		and _distance(_pixel(body_material.tattoo_image(mesh), spot), Color(0.2, 0.8, 0.3)) <= TOLERANCE)
	body_material.set_tattoos(mesh, [])


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _check_save() -> void:
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	var sliders: Array = view.species.sliders
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, sliders)["valores"]
	var list: Array = library_script.clean([_mark("corte_cruz"), _mark("lunar_belleza"), _mark("ojeras"),
		_mark("manchas_claras")])
	body_material.set_color(mesh, "skin_color", DARK)
	body_material.set_tattoos(mesh, list)
	var text: String = preset_file.to_text("", view, values)
	body_material.set_tattoos(mesh, [])
	body_material.set_color(mesh, "skin_color", LIGHT)
	var again: Dictionary = preset.from_text(text, view.SPECIES, sliders)
	preset.apply_look(mesh, again)
	var layer: Image = body_material.tattoo_image(mesh)
	var made: Image = paint_script.layer(mesh, list, {}, DARK)
	var other: Image = paint_script.layer(mesh, list, {}, LIGHT)
	check("guardar y abrir: las marcas vuelven y toman el color de la piel guardada (no la anterior)",
		again["error"] == "" and body_material.get_tattoos(mesh) == list and layer != null and layer.get_meta("avisos").is_empty()
		and layer.get_data() == made.get_data() and layer.get_data() != other.get_data(), str(again["error"]))


func _check_export() -> void:
	body_material.set_color(mesh, "skin_color", DARK)
	body_material.set_tattoos(mesh, [])
	var plain := _export("user://marcas_sin.glb")
	body_material.set_tattoos(mesh, [_mark("lunar", {"tamano": 0.05, "opacidad": 1.0})])
	var layer: Image = body_material.tattoo_image(mesh)
	var at := _opaque(layer)
	var made := _export("user://marcas_lunar.glb")
	var size: int = paint_script.SIZE
	var texel := Vector2i(at % size, at / size)
	var want := _pixel(layer, at)
	check("exportar: el .glb lleva el lunar con el color de la piel", at >= 0 and made != null and plain != null
		and _distance(made.get_pixelv(texel), want) <= TOLERANCE and _distance(plain.get_pixelv(texel), want) > 8,
		"%s contra %s" % [made.get_pixelv(texel) if made != null and at >= 0 else "sin textura", want])
	body_material.set_tattoos(mesh, [])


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
