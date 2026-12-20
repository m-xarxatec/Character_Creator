extends SceneTree
# Paso SH.8c: SkinPaint pinta el rubor, los labios y las pecas en la textura del .glb (estilo anime). Constantes iguales
# a las de toon_soft; con todo a 0 la piel es lisa; el rubor y los labios caen en sus zonas con el color de tint_of; las
# pecas solo oscurecen, crecen con el nivel y nunca salen donde G = 0. El .glb exportado en anime las lleva; sin
# rubor, la piel lisa. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 600 godot --headless --path pruebas/godot -s probar_pintar_piel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo (en una copia, con -- --paint=<ruta>): FRECKLE_OPACITY = -0.6; `_paint_blush` sin `* blush`;
# `var reach := 1.0` (el nivel 1 cubre todo).
# Paso PO.1: con «elegido» (blush_pick, lips_pick, freckle_pick a 1) va el color elegido; freckle_size y freckle_density
# cambian cuánto ocupan las pecas. Que detecta el fallo: en _picked, devolver PICKED[name] sin mirar params -> falla
# «PO.1: rubor elegido».
# Paso M69d: el relieve (relieve.png) pintado como relief_depth de toon_soft con la luz de frente: generales a 0, imagen
# idéntica; Definición 1, el abdomen (G de regiones.png = 2) más oscuro; def_abs 0, el abdomen igual; bajo la prenda
# (GarmentTexture), sin cambio; el .glb lo lleva. Que detecta el fallo: en `_paint_relief`, `muscle[0]` en vez de
# `muscle[muscle_id …]` (sin × zona) → «def_abs 0: el abdomen igual».
# Paso M69e: la oscuridad natural (B de relieve.png, la raja de las nalgas): con Surcos 1 la raja (B > 0,5 y zona de
# surco 2) más oscura que sin ella (relief_dark 0 = antes de M69e); fold_buttocks 0, la raja igual; Surcos 0, relief_dark
# no cambia nada. Que detecta el fallo: en `_paint_relief`, `fold[0]` en vez de `fold[fold_id …]` en `dark` → «M69e:
# fold_buttocks 0, la raja igual».

const SIZE := 512  # para la prueba; el exportador usa 2048
const SKIN := Color(0.96, 0.80, 0.70)
const TOLERANCE := 2  # /255
const ABS_ID := 2  # M69d: def_abs, id 2 de G de regiones.png (BodyMaterial.RELIEF_ZONES)
const ABS_DARKER := 0.0015  # PROVISIONAL: cuánto baja como mínimo el brillo medio (V) del abdomen con Definición 1 (medido 0,0028)
const CLEFT_ID := 2  # M69e: fold_buttocks, id 2 de B de regiones.png
const CLEFT_DARKER := 0.03  # PROVISIONAL: cuánto más baja el brillo medio (V) de la raja con Surcos 1 que sin B (relief_dark 0)

var repo: String
var paint
var species
var zones: Image
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	paint = load(repo.path_join("godot/addons/creador/skin_paint.gd"))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--paint="):  # una copia rota (no cambia la exportación, que usa la del núcleo)
			paint = GDScript.new()
			paint.source_code = FileAccess.get_file_as_string(argument.trim_prefix("--paint="))
			paint.reload()
	species = load(repo.path_join("godot/addons/creador/species_data.gd")).new()
	species.load_folder(repo.path_join("godot/datos/humana"))
	zones = species.skin_zones.get_image()
	_check_constants()
	_check_paint()
	_check_picks()
	_check_relief()
	await _check_export()
	print("RESULTADO: TODO BIEN" if failures == 0 else "RESULTADO: %d FALLOS" % failures)
	quit(0 if failures == 0 else 1)


func _check_constants() -> void:
	var code := FileAccess.get_file_as_string(repo.path_join("godot/addons/creador/toon_soft.gdshader"))
	var same: bool = code.contains("const float FRECKLE_CELLS = %.1f;" % paint.FRECKLE_CELLS) \
		and code.contains("const float FRECKLE_FIRST = %s;" % str(paint.FRECKLE_FIRST)) \
		and code.contains("const float FRECKLE_OPACITY = %s;" % str(paint.FRECKLE_OPACITY))
	for tint: Array in [paint.BLUSH, paint.LIPS, paint.FRECKLE]:
		same = same and code.contains("tint_of(color, %s, %.1f, %s, %s)" % [str(tint[0]), tint[1], str(tint[2]), str(tint[3])])
	_check(same, "las constantes y los tint_of son los de toon_soft")
	var shade: bool = code.contains("const float RELIEF_FAT = %s;" % str(paint.RELIEF_FAT)) \
		and code.contains("float build = clamp(body_muscle - RELIEF_FAT * (body_weight - 0.5), 0.0, 1.5);") \
		and code.contains("color = mix(color, relief_shade, min(relief_tint * depth + dark, 1.0));") \
		and code.contains("float dark = relief_dark * relief_darkness(UV, skin);") \
		and code.contains("uniform float relief_dark : hint_range(0.0, 1.0) = %s;" % str(paint.RELIEF_DARK)) \
		and code.contains("const float DARK_FLOOR = %.1f / 255.0;" % (paint.DARK_FLOOR * 255.0)) \
		and code.contains("const float SHADE_MIN_DROP = %.1f / 255.0;" % (paint.SHADE_MIN_DROP * 255.0)) \
		and code.contains("const float SHADE_HUE_DEGREES = %.1f;" % paint.SHADE_HUE_DEGREES) \
		and code.contains("float muscles[8] = float[8](%s);" % ", ".join(paint.RELIEF_ZONES.slice(0, 8))) \
		and code.contains("float folds[6] = float[6](%s);" % ", ".join(paint.RELIEF_ZONES.slice(8)))
	for name: String in ["SHADE_VALUE_LIGHT", "SHADE_VALUE_DARK", "SHADE_SATURATION", "SHADE_SATURATION_LIGHT"]:
		shade = shade and code.contains("const float %s = %s;" % [name, str(paint.get(name))])
	_check(shade, "M69d: las constantes del relieve y de shade_of son las de toon_soft")


## El píxel de piel.png con más valor en el canal, en coordenadas UV (centro del píxel).
func _peak(channel: int) -> Vector2:
	var best := -1.0
	var at := Vector2.ZERO
	for y in range(0, zones.get_height(), 2):
		for x in range(0, zones.get_width(), 2):
			var value: float = zones.get_pixel(x, y)[channel]
			if value > best:
				best = value
				at = Vector2(x + 0.5, y + 0.5) / zones.get_width()
	return at


func _at(image: Image, uv: Vector2) -> Color:
	return image.get_pixelv(Vector2i(uv * image.get_width()))


func _check_paint() -> void:
	var plain: Image = paint.skin_image(SIZE, SKIN, zones, {})
	var stats := plain.get_used_rect()
	_check(_distance(plain.get_pixel(10, 10), SKIN) <= 1 and _distance(_at(plain, _peak(0)), SKIN) <= 1 and stats.size.x == SIZE,
		"todo a 0: piel lisa")
	var start := Time.get_ticks_msec()
	var blush: Image = paint.skin_image(SIZE, SKIN, zones, {"blush_amount": 1.0})
	print("MEDIDA rubor %d px: %d ms" % [SIZE, Time.get_ticks_msec() - start])
	var cheek := _peak(0)
	var peak_r: float = zones.get_pixelv(Vector2i(cheek * zones.get_width())).r
	var expected: Color = SKIN.srgb_to_linear().lerp(paint.tint_of(SKIN.srgb_to_linear(), paint.BLUSH), peak_r).linear_to_srgb()
	print("MEDIDA mejilla: piel %s, con rubor %s, esperado %s" % [_bytes(SKIN), _bytes(_at(blush, cheek)), _bytes(expected)])
	_check(_distance(_at(blush, cheek), expected) <= TOLERANCE, "rubor: en la mejilla, el color de tint_of")
	var half: Image = paint.skin_image(SIZE, SKIN, zones, {"blush_amount": 0.5})
	var expected_half: Color = SKIN.srgb_to_linear().lerp(paint.tint_of(SKIN.srgb_to_linear(), paint.BLUSH), peak_r * 0.5).linear_to_srgb()
	_check(_distance(_at(half, cheek), expected_half) <= TOLERANCE, "rubor 0,5: la mitad de camino", _bytes(_at(half, cheek)))
	var lips: Image = paint.skin_image(SIZE, SKIN, zones, {"lips_amount": 1.0})
	var mouth := _peak(2)
	_check(_at(lips, mouth).v < SKIN.v - 0.05 and _at(lips, mouth).s > SKIN.s, "labios: más oscuros y saturados en la boca")
	var counts := {}
	for level: float in [0.0, 1.0, 5.0, 10.0]:
		start = Time.get_ticks_msec()
		var image: Image = paint.skin_image(SIZE, SKIN, zones, {"freckles": level})
		var ms := Time.get_ticks_msec() - start
		var changed := 0
		var lighter := 0
		var forbidden := 0
		var outside := 0  # nivel 1: pecas más allá de su alcance (cercanía G < 1 - sqrt(FRECKLE_FIRST))
		for y in SIZE:
			for x in SIZE:
				var p := image.get_pixel(x, y)
				if _distance(p, SKIN) > 1:
					changed += 1
					lighter += 1 if p.get_luminance() > SKIN.get_luminance() else 0
					var zone_x := int(float(x) / SIZE * zones.get_width())
					var zone_y := int(float(y) / SIZE * zones.get_height())
					var near: float = zones.get_pixel(zone_x, zone_y).g
					forbidden += 1 if near == 0.0 else 0
					outside += 1 if near < 1.0 - sqrt(paint.FRECKLE_FIRST) - 0.05 else 0
		counts[level] = changed
		print("MEDIDA pecas nivel %d: %d píxeles (%d ms); más claros %d; donde G = 0: %d" % [level, changed, ms, lighter, forbidden])
		_check(lighter == 0, "pecas nivel %d: solo oscurecen" % level)
		_check(forbidden <= changed / 50, "pecas nivel %d: casi nada donde G = 0 (%d, borde de píxel)" % [level, forbidden])
		if level == 1.0:
			_check(outside <= changed / 20, "pecas nivel 1: solo en la nariz y las mejillas (%d fuera)" % outside)
	_check(counts[0.0] == 0 and counts[1.0] > 0 and counts[1.0] < counts[5.0] and counts[5.0] < counts[10.0],
		"pecas: 0 nada; más nivel, más pecas")


## PO.1: colores elegidos y tamaño y cantidad de las pecas.
func _check_picks() -> void:
	var green := Color(0.2, 0.8, 0.3)
	var cheek := _peak(0)
	var picked: Image = paint.skin_image(SIZE, SKIN, zones, {"blush_amount": 1.0, "blush_pick": 1.0, "blush_color": green})
	var plain_blush: Image = paint.skin_image(SIZE, SKIN, zones, {"blush_amount": 1.0})
	_check(_at(picked, cheek).g > _at(picked, cheek).r and _distance(_at(picked, cheek), green) < _distance(_at(plain_blush, cheek), green),
		"PO.1: rubor elegido, en la mejilla hacia el color elegido", _bytes(_at(picked, cheek)))
	var mouth := _peak(2)
	var red := Color(0.9, 0.05, 0.1)
	var natural: Image = paint.skin_image(SIZE, SKIN, zones, {"lips_amount": 1.0})
	var chosen: Image = paint.skin_image(SIZE, SKIN, zones, {"lips_amount": 1.0, "lips_pick": 1.0, "lips_color": red})
	_check(_distance(_at(chosen, mouth), red) < _distance(_at(natural, mouth), red), "PO.1: labios elegidos, más cerca del color elegido")
	var counts := {}
	var blue := {}  # elegido → media de (azul − rojo) en los píxeles con pecas
	for case: Array in [[1.0, 1.0, 0.0], [2.0, 1.0, 0.0], [1.0, 2.0, 0.0], [0.5, 1.0, 0.0], [1.0, 1.0, 1.0]]:
		var image: Image = paint.skin_image(SIZE, SKIN, zones, {"freckles": 5.0, "freckle_size": case[0],
			"freckle_density": case[1], "freckle_pick": case[2], "freckle_color": Color(0.1, 0.2, 0.9)})
		var changed := 0
		var sum := 0.0
		for y in range(0, SIZE, 2):
			for x in range(0, SIZE, 2):
				var p := image.get_pixel(x, y)
				if _distance(p, SKIN) > 1:
					changed += 1
					sum += p.b - p.r
		counts[case] = changed
		if case[0] == 1.0 and case[1] == 1.0:
			blue[case[2]] = sum / maxi(changed, 1)
	print("MEDIDA PO.1 pecas (tamaño, cantidad, elegido): %s" % str(counts))
	_check(counts[[2.0, 1.0, 0.0]] > counts[[1.0, 1.0, 0.0]] and counts[[0.5, 1.0, 0.0]] < counts[[1.0, 1.0, 0.0]],
		"PO.1: más tamaño, más piel con pecas")
	_check(counts[[1.0, 2.0, 0.0]] > counts[[1.0, 1.0, 0.0]], "PO.1: más cantidad, más pecas")
	_check(blue[1.0] > blue[0.0] + 0.05, "PO.1: pecas elegidas, hacia el color elegido (azul)", str(blue))


## M69d: el relieve pintado, a 1024 (un píxel por texel de regiones.png y de relieve.png).
func _check_relief() -> void:
	var regions: Image = species.skin_regions.get_image()
	var relief: Image = species.skin_relief.get_image()
	var size := regions.get_width()
	var base := {"blush_amount": 0.35, "lips_amount": 0.45, "freckles": 3.0}
	var plain: Image = paint.skin_image(size, SKIN, zones, base, regions)
	var zero: Image = paint.skin_image(size, SKIN, zones, base.merged({"def_abs": 2.0, "fold_navel": 0.0}), regions, null, relief)
	_check(zero.get_data() == plain.get_data(), "M69d: generales a 0, la imagen idéntica byte a byte")
	var start := Time.get_ticks_msec()
	var defined: Image = paint.skin_image(size, SKIN, zones, base.merged({"muscle_definition": 1.0}), regions, null, relief)
	print("MEDIDA relieve %d px: %d ms" % [size, Time.get_ticks_msec() - start])
	var no_abs: Image = paint.skin_image(size, SKIN, zones, base.merged({"muscle_definition": 1.0, "def_abs": 0.0}),
		regions, null, relief)
	var abdomen := _abdomen(regions, size)
	var means := [_mean_v(plain, abdomen), _mean_v(defined, abdomen), _mean_v(no_abs, abdomen)]
	print("MEDIDA abdomen (%d px), brillo medio: sin relieve %.4f, Definición 1 %.4f, def_abs 0 %.4f" % [abdomen.size(),
		means[0], means[1], means[2]])
	_check(abdomen.size() > 1000 and means[1] < means[0] - ABS_DARKER, "M69d: Definición 1, el abdomen más oscuro")
	var moved := abdomen.filter(func(p: Vector2i) -> bool: return no_abs.get_pixelv(p) != plain.get_pixelv(p)).size()
	_check(moved == 0, "M69d: def_abs 0: el abdomen igual que sin relieve", "(%d px cambian)" % moved)
	var deepest := abdomen[0]  # el de más surco muscular: el color de la fórmula (cuerpo neutro: × 0,5)
	for p: Vector2i in abdomen:
		deepest = p if relief.get_pixelv(p).r > relief.get_pixelv(deepest).r else deepest
	var linear := SKIN.srgb_to_linear()
	var amount := minf((0.15 + 0.5 * 0.35) * relief.get_pixelv(deepest).r * 0.5, 1.0)
	var expected: Color = linear.lerp(paint.shade_of(linear, 1.0), amount).linear_to_srgb()
	_check(_distance(defined.get_pixelv(deepest), expected) <= TOLERANCE, "M69d: el surco más hondo del abdomen, el color de la fórmula",
		"%s, esperado %s" % [_bytes(defined.get_pixelv(deepest)), _bytes(expected)])
	var green := Color(0.2, 0.8, 0.3)
	var picked: Image = paint.skin_image(size, SKIN, zones, base.merged({"muscle_definition": 1.0, "shade_pick": 1.0,
		"shade_color": green}), regions, null, relief)
	_check(picked.get_pixelv(deepest).g - picked.get_pixelv(deepest).r > defined.get_pixelv(deepest).g - defined.get_pixelv(deepest).r,
		"M69d: con la sombra elegida (shade_pick), hacia su color", _bytes(picked.get_pixelv(deepest)))
	_check_relief_garment(size, plain, paint.skin_image(size, SKIN, zones, base.merged({"muscle_definition": 1.0,
		"fold_amount": 1.0}), regions, null, relief))
	_check_cleft(size, base, plain, regions, relief)


## M69e: la oscuridad natural de la raja, pintada (fija): más oscura con Surcos 1; con fold_buttocks 0, igual que sin
## relieve; con Surcos 0, relief_dark no cambia ni un byte.
func _check_cleft(size: int, base: Dictionary, plain: Image, regions: Image, relief: Image) -> void:
	var defined: Dictionary = base.merged({"muscle_definition": 1.0})
	var still: Image = paint.skin_image(size, SKIN, zones, defined.merged({"relief_dark": 0.0}), regions, null, relief)
	var same: Image = paint.skin_image(size, SKIN, zones, defined, regions, null, relief)
	_check(still.get_data() == same.get_data(), "M69e: Surcos 0, relief_dark no cambia nada (byte a byte)")
	var folds: Dictionary = base.merged({"fold_amount": 1.0})
	var before: Image = paint.skin_image(size, SKIN, zones, folds.merged({"relief_dark": 0.0}), regions, null, relief)
	var after: Image = paint.skin_image(size, SKIN, zones, folds, regions, null, relief)
	var off: Image = paint.skin_image(size, SKIN, zones, folds.merged({"fold_buttocks": 0.0}), regions, null, relief)
	var cleft: Array[Vector2i] = []
	for y in size:
		for x in size:
			if relief.get_pixel(x, y).b > 0.5 and roundi(regions.get_pixel(x, y).b8 / 25.0) == CLEFT_ID:
				cleft.append(Vector2i(x, y))
	var means := [_mean_v(plain, cleft), _mean_v(before, cleft), _mean_v(after, cleft)]
	print("MEDIDA raja (%d px), brillo medio: sin relieve %.4f, Surcos 1 sin B (antes de M69e) %.4f, Surcos 1 %.4f"
		% [cleft.size(), means[0], means[1], means[2]])
	_check(cleft.size() > 100 and means[2] < means[1] - CLEFT_DARKER, "M69e: Surcos 1, la raja más oscura que sin B")
	var moved := cleft.filter(func(p: Vector2i) -> bool: return off.get_pixelv(p) != plain.get_pixelv(p)).size()
	_check(moved == 0, "M69e: fold_buttocks 0, la raja igual que sin relieve", "(%d px cambian)" % moved)
	var darkest := cleft[0]
	for p: Vector2i in cleft:
		darkest = p if relief.get_pixelv(p).b > relief.get_pixelv(darkest).b else darkest
	var linear := SKIN.srgb_to_linear()
	var amount := minf((0.15 + 0.5 * 0.35) * relief.get_pixelv(darkest).g + paint.RELIEF_DARK * relief.get_pixelv(darkest).b, 1.0)
	var expected: Color = linear.lerp(paint.shade_of(linear, 1.0), amount).linear_to_srgb()
	print("MEDIDA raja, el centro: %s antes de M69e, %s ahora (B %.2f, G %.2f)" % [_bytes(before.get_pixelv(darkest)),
		_bytes(after.get_pixelv(darkest)), relief.get_pixelv(darkest).b, relief.get_pixelv(darkest).g])
	_check(_distance(after.get_pixelv(darkest), expected) <= TOLERANCE, "M69e: el centro de la raja, el color de la fórmula",
		"%s, esperado %s" % [_bytes(after.get_pixelv(darkest)), _bytes(expected)])


## M69d: los píxeles de la imagen (size = ancho de regiones.png) en el abdomen (G de regiones.png = ABS_ID).
func _abdomen(regions: Image, size: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in size:
		for x in size:
			if roundi(regions.get_pixel(x, y).g8 / 25.0) == ABS_ID:
				found.append(Vector2i(x, y))
	return found


func _mean_v(image: Image, pixels: Array[Vector2i]) -> float:
	var sum := 0.0
	for p: Vector2i in pixels:
		sum += image.get_pixelv(p).v
	return sum / maxi(pixels.size(), 1)


## M69d: con la prenda horneada encima (GarmentTexture), el relieve no cambia ni un píxel de la prenda.
func _check_relief_garment(size: int, plain: Image, full: Image) -> void:
	var garment_texture = load(repo.path_join("godot/addons/creador/garment_texture.gd"))
	var arrays: Array = (species.mesh.mesh as ArrayMesh).surface_get_arrays(0)
	var blue := Color(0.0, 0.0, 1.0)
	var bakes := []
	for skin_image: Image in [plain, full]:
		bakes.append(garment_texture.bake_arrays(arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_COLOR],
			arrays[Mesh.ARRAY_INDEX], size, SKIN, blue, skin_image))
	var hidden := 0  # relieve tapado por la prenda
	var changed := 0  # píxeles de prenda que cambian
	for y in size:
		for x in size:
			if bakes[0].get_pixel(x, y) == blue:
				hidden += 1 if full.get_pixel(x, y) != plain.get_pixel(x, y) else 0
				changed += 1 if bakes[1].get_pixel(x, y) != blue else 0
	print("MEDIDA prenda: %d px con relieve debajo, %d cambian" % [hidden, changed])
	_check(hidden > 0 and changed == 0, "M69d: en la prenda, sin cambio")


## El .glb exportado lleva el rubor en su textura; sin rubor, la piel lisa de siempre.
func _check_export() -> void:
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	material.set_color(view.species.mesh, "skin_color", SKIN)
	material.set_garment_visible(view.species.mesh, false)
	view.set_anime_style(true)
	material.set_skin(view.species.mesh, "blush_amount", 0.0)
	var plain: Image = _exported_texture(view, "user://pintar_lisa.glb")
	material.set_skin(view.species.mesh, "blush_amount", 1.0)
	material.set_skin(view.species.mesh, "freckles", 5)
	var start := Time.get_ticks_msec()
	var anime: Image = _exported_texture(view, "user://pintar_anime.glb")
	print("MEDIDA exportar en anime (con la piel pintada a 2048 px): %d ms" % (Time.get_ticks_msec() - start))
	var cheek := _peak(0)
	_check(plain == null or _distance(_at(plain, cheek), SKIN) <= 1, "sin rubor: la mejilla del .glb, del color de la piel")
	_check(anime != null and _at(anime, cheek).s > SKIN.s + 0.05, "anime: el .glb lleva el rubor en la mejilla",
		_bytes(_at(anime, cheek)) if anime != null else "sin textura")
	material.set_skin(view.species.mesh, "muscle_definition", 1.0)  # M69d
	var relief: Image = _exported_texture(view, "user://pintar_relieve.glb")
	if anime != null and relief != null:
		var regions: Image = species.skin_regions.get_image()
		var abdomen: Array[Vector2i] = []
		for p: Vector2i in _abdomen(regions, regions.get_width()):
			abdomen.append(p * anime.get_width() / regions.get_width())
		var means := [_mean_v(anime, abdomen), _mean_v(relief, abdomen)]
		print("MEDIDA .glb, abdomen: sin relieve %.4f, Definición 1 %.4f" % means)
		_check(means[1] < means[0] - ABS_DARKER, "M69d: el .glb lleva el relieve (abdomen más oscuro)")
	else:
		_check(false, "M69d: el .glb lleva el relieve", "sin textura")
	main.free()


func _exported_texture(view, path: String) -> Image:
	var error: Error = view.export_glb(path)
	if error != OK:
		_check(false, "exportar %s (error %d)" % [path, error])
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for material: Material in state.get_materials():
		if material is StandardMaterial3D and material.resource_name == "cuerpo" and material.albedo_texture != null:
			var image: Image = material.albedo_texture.get_image()
			image.convert(Image.FORMAT_RGB8)
			return image
	return null


func _bytes(color: Color) -> String:
	return "(%d,%d,%d)" % [color.r8, color.g8, color.b8]


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _check(ok: bool, text: String, detail := "") -> bool:
	print(("  bien  " if ok else "  FALLO ") + text + (" " + detail if detail != "" else ""))
	failures += 0 if ok else 1
	return ok
