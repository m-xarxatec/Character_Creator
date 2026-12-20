class_name Preset

## Preset de un personaje: valores de los deslizadores, colores, prenda y acabado, en un Dictionary o en texto JSON.
## No decide carpetas ni nombres de archivo.
##
## Uso:
##   var data := Preset.to_dict("Mi preset", "humana", values, colors, true, BodyMaterial.get_finish(species.mesh),
##       "anime", BodyMaterial.get_skin(species.mesh), EyeStyle.style(eyes))
##   # values: Forma y Proporción juntos; sin acabado, el del estilo; sin estilo, "anime"; sin piel, SKIN_START
##   var text := Preset.to_text(data)                                           # claves ordenadas: mismo valor, mismo texto
##   var loaded := Preset.from_text(text, "humana", species.sliders)
##   if loaded["error"]: push_error(loaded["error"])
##   else: Preset.apply_look(species.mesh, loaded)
## Cargado: {error, nombre, valores, colores: {skin_color: Color, …}, prenda_visible, acabado: {softness: 0.04, …},
## estilo, piel: {edge_strength: 0.6, …}, ojos: {l: {iris_color: Color, …}, r: {…}}, desconocidas}.
## M70: "contorno" (opcional): {zona: [r, g, b]} con los colores de línea elegidos (zonas de BodyMaterial.LINE_ZONES); solo se
## escribe si hay alguno; al leer, {} si falta (los del estilo). Sin subir VERSION.
## PO.3a (D77): "tatuajes" (opcional): lista de TattooLibrary; se escribe solo si hay alguno; al leer, [] si falta.
## PO.4a (D78): "piercings" (opcional): lista de PiercingPiece; igual que "tatuajes".
## D19a: "dibujo_piel" (opcional): el dibujo de SkinPattern; se escribe solo si hay uno; al leer, {} si falta.
## M75: "material_piel" (opcional): id del material propio de la piel (MaterialLibrary); se escribe solo si hay uno (y
## entonces piel.skin_material = 0); al leer, "" si falta o no es texto. apply_look lo pone si la biblioteca lo tiene.
## D20a: "transparencia_piel" (opcional): transparencia de la piel (0 a SkinClear.MAX); se escribe solo si es > 0; al
## leer, 0 si falta o no es un número, recortada si se sale. Sin subir VERSION.
## D20c: "brillo_piel" (opcional): venas o runas de SkinGlow; como "dibujo_piel". Sin subir VERSION.
##
## Formato (version 4: la del formato del preset, no la del manifiesto de datos/ ni la del .gmolde):
##   {"version": 4, "especie": "humana", "nombre": "…", "prenda_visible": true,
##    "valores": {"gender": 0.5, "hand_size_l": 0.5, "hand_size_r": 0.5, …},
##    "colores": {"skin_color": [r, g, b], "garment_color": [r, g, b], "brow_color": [r, g, b]},  (brow_color: AC.6c.4a, opcional)
##    "acabado": {"softness": 0.09, "rim_strength": 0.075, "rim_width": 0.3, "width_px": 1.25},
##    "estilo": "anime", "piel": {"edge_strength": 0.6, "gloss_strength": 0.35, …},
##    "ojos": {"l": {"iris_color": [r, g, b], "pupil_shape": 0, "tear": 0.0, …}, "r": {…}}}
## Carga estricta: los diez campos son obligatorios y no hay otros; los deslizadores de dos lados llevan _l y _r.
## "acabado" (paso 4.7; claves y rangos en BodyMaterial.FINISH): el que falta toma su valor por defecto (el del
## estilo), el de fuera de rango se recorta y el desconocido es un error.
## "estilo" (SH.7a): "anime"; M8: el nombre de cualquier estilo que StyleLibrary lea bien. SH.10: uno quitado ("clasico") se
## abre con el que lo sustituye (StyleLibrary.RETIRED) y con su acabado: el guardado era para otro shader. "piel" (SH.7a; claves y rangos en BodyMaterial.SKIN): como "acabado"; el que
## falta toma BodyMaterial.SKIN_START. Solo se usa con un estilo de sombreado anime (toon_soft).
## "ojos" (F63; claves, rangos y de serie en EyeStyle): se escriben los dos ojos completos; al leer, el lado o la clave
## que falta toma el de serie, el de fuera de rango se recorta y el lado o la clave desconocidos son un error.
## Se siguen leyendo la versión 1 (sin "acabado": el acabado por defecto), la 2 (sin "estilo" ni "piel": eran del estilo
## clásico, hoy anime) y la 3 (sin "ojos": los de serie). Siempre se guarda la 4.
## Números a 4 decimales. De "valores": el que falta toma su valor neutro, el desconocido se ignora y se lista en
## "desconocidas" (así un preset viejo sigue cargando cuando se añaden formas) y el de fuera de [0, 1] se recorta.
## Si algo más falla, error y nada más.

const BodyMaterial := preload("body_material.gd")
const EyeStyle := preload("eye_style.gd")
const StyleLibrary := preload("style_library.gd")  # M8
const TattooLibrary := preload("tattoo_library.gd")  # PO.3a
const PiercingPiece := preload("piercing_piece.gd")  # PO.4a
const SkinPattern := preload("skin_pattern.gd")  # D19a
const SkinGlow := preload("skin_glow.gd")  # D20c
const Proportions := preload("proportions.gd")
const ShapeWeights := preload("shape_weights.gd")

const VERSION := 4  # F63: 4 añade "ojos"
const FIELDS := ["version", "especie", "nombre", "valores", "colores", "prenda_visible", "acabado", "estilo", "piel", "ojos"]
## PO.3a (D77): campos opcionales, sin subir VERSION: si faltan, su valor por defecto; se escriben solo si no lo son.
## Para que uno deje de ser opcional: pasarlo a FIELDS y escribirlo siempre (los presets viejos, con _migrate).
const OPTIONAL_FIELDS := {"tatuajes": [], "contorno": {}, "piercings": [], "dibujo_piel": {}, "material_piel": "", "transparencia_piel": 0.0, "brillo_piel": {}}  # M70: colores del contorno por zona que cambian los del estilo; PO.4a: piercings
## Claves de "acabado" que guardaba el formato v1 y ya no existen (F56). Se retiraron en el paso 3.10c (la sombra se calcula
## del color base) sin subir la versión del preset, así que los archivos viejos las conservan: al cargar se ignoran en silencio.
## Cualquier otra clave desconocida se sigue rechazando.
const RETIRED_FINISH_KEYS := ["mid_shade", "shadow_shade"]
const COLORS := ["skin_color", "garment_color"]
## AC.6c.4a: colores opcionales (BodyMaterial.EXTRA_COLORS): se escriben siempre y, si faltan al leer, va el de serie.
## Así un preset o un .gmolde de antes se abre igual, sin subir VERSION ni tocar los presets de serie.
const OPTIONAL_COLORS := ["brow_color", "blush_color", "lips_color", "freckle_color", "shadow_color", "liner_color", "shade_color", "paint_color", "glow_color"]  # M24b: iluminador; M24a: pintura facial; PO.1: rubor, labios y pecas; PO.2: maquillaje de ojos; F26: sombra a mano
const DECIMALS := 0.0001


static func to_dict(preset_name: String, species_id: String, values: Dictionary, colors: Dictionary, garment_visible: bool,
		finish := {}, style := "anime", skin := {}, eyes := {}, tattoos := [], line := {}, piercings := [], pattern := {}, own_skin := "", clear := 0.0, glow := {}) -> Dictionary:
	var rounded := {}
	for key: String in values:
		rounded[key] = snappedf(values[key], DECIMALS)
	var rgb := {}
	for color_name: String in colors:
		var c: Color = colors[color_name]
		rgb[color_name] = [snappedf(c.r, DECIMALS), snappedf(c.g, DECIMALS), snappedf(c.b, DECIMALS)]
	for color_name: String in OPTIONAL_COLORS:
		if not rgb.has(color_name):
			var c: Color = BodyMaterial.EXTRA_COLORS[color_name]
			rgb[color_name] = [snappedf(c.r, DECIMALS), snappedf(c.g, DECIMALS), snappedf(c.b, DECIMALS)]
	var rounded_finish: Dictionary = StyleLibrary.default_finish(style)
	for key: String in rounded_finish:
		rounded_finish[key] = snappedf(finish.get(key, rounded_finish[key]), DECIMALS)
	var rounded_skin: Dictionary = BodyMaterial.SKIN_START.duplicate()
	for key: String in rounded_skin:
		rounded_skin[key] = snappedf(skin.get(key, rounded_skin[key]), DECIMALS)
	var out := {"version": VERSION, "especie": species_id, "nombre": preset_name, "valores": rounded, "colores": rgb,
		"prenda_visible": garment_visible, "acabado": rounded_finish, "estilo": style, "piel": rounded_skin,
		"ojos": _eyes_dict(eyes)}
	var clean_tattoos := TattooLibrary.clean(tattoos)  # PO.3a: opcional
	if not clean_tattoos.is_empty():
		out["tatuajes"] = clean_tattoos
	if not line.is_empty():  # M70: opcional, solo las zonas con color propio
		var rgb_line := {}
		for zone: String in line:
			var c: Color = line[zone]
			rgb_line[zone] = [snappedf(c.r, DECIMALS), snappedf(c.g, DECIMALS), snappedf(c.b, DECIMALS)]
		out["contorno"] = rgb_line
	var clean_piercings := PiercingPiece.clean(piercings)  # PO.4a: opcional
	if not clean_piercings.is_empty():
		out["piercings"] = clean_piercings
	var clean_pattern := SkinPattern.clean(pattern)  # D19a: opcional
	if not clean_pattern.is_empty():
		out["dibujo_piel"] = clean_pattern
	if own_skin != "":  # M75: opcional; manda sobre el número
		out["material_piel"] = own_skin
		rounded_skin["skin_material"] = 0.0
	if clear > 0.0:  # D20a: opcional
		out["transparencia_piel"] = snappedf(clear, DECIMALS)
	var clean_glow := SkinGlow.clean(glow)  # D20c: opcional
	if not clean_glow.is_empty():
		out["brillo_piel"] = clean_glow
	return out


## F63: los dos ojos completos (lo que falta, el de serie), con colores [r, g, b] y números a 4 decimales.
static func _eyes_dict(eyes: Dictionary) -> Dictionary:
	var out := {}
	for side: String in EyeStyle.SIDES:
		var source: Dictionary = eyes.get(side, {})
		var one := {}
		for key: String in EyeStyle.DEFAULTS:
			var value: Variant = EyeStyle.clean(key, source.get(key, EyeStyle.DEFAULTS[key]))
			if value is Color:
				one[key] = [snappedf(value.r, DECIMALS), snappedf(value.g, DECIMALS), snappedf(value.b, DECIMALS)]
			else:
				one[key] = value if value is int else snappedf(value, DECIMALS)
		out[side] = one
	return out


static func to_text(data: Dictionary) -> String:
	return JSON.stringify(data, "\t", true)


static func from_text(text: String, species_id: String, sliders: Array) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return _fail("JSON no válido (línea %d): %s" % [json.get_error_line(), json.get_error_message()])
	if typeof(json.data) != TYPE_DICTIONARY:
		return _fail("el preset no es un objeto")
	return from_dict(json.data, species_id, sliders)


static func from_dict(data: Dictionary, species_id: String, sliders: Array) -> Dictionary:
	data = _migrate(data)
	for field: String in FIELDS:
		if not data.has(field):
			return _fail("falta el campo '%s'" % field)
	for field: Variant in data:
		if not field in FIELDS and not OPTIONAL_FIELDS.has(field):
			return _fail("campo desconocido '%s'" % field)
	if not _is_number(data["version"]) or data["version"] != VERSION:
		return _fail("versión %s; este código lee la %d" % [data["version"], VERSION])
	if typeof(data["especie"]) != TYPE_STRING or data["especie"] != species_id:
		return _fail("especie %s; se esperaba '%s'" % [data["especie"], species_id])
	if typeof(data["nombre"]) != TYPE_STRING or typeof(data["prenda_visible"]) != TYPE_BOOL \
			or typeof(data["valores"]) != TYPE_DICTIONARY or typeof(data["colores"]) != TYPE_DICTIONARY \
			or typeof(data["acabado"]) != TYPE_DICTIONARY or typeof(data["piel"]) != TYPE_DICTIONARY \
			or typeof(data["ojos"]) != TYPE_DICTIONARY:
		return _fail("tipo de campo no válido")
	if typeof(data["estilo"]) != TYPE_STRING or StyleLibrary.read(data["estilo"])["error"] != "":
		return _fail("estilo '%s' desconocido" % data["estilo"])
	var values := _load_values(data["valores"], sliders)
	if values.has("error"):
		return values
	var colors := _load_colors(data["colores"])
	if colors.has("error"):
		return colors
	var style := StyleLibrary.current(data["estilo"])
	var finish := _load_finish(data["acabado"], style)
	if finish.has("error"):
		return finish
	if style != data["estilo"]:  # SH.10: el suyo se quitó: el que lo sustituye, con su acabado (el guardado era para otro shader)
		finish = _load_finish({}, style)
	var skin := _load_skin(data["piel"])
	if skin.has("error"):
		return skin
	var eyes := _load_eyes(data["ojos"])
	if eyes.has("error"):
		return eyes
	var line := _load_line(data.get("contorno", {}))  # M70
	if line.has("error"):
		return line
	return {"error": "", "nombre": data["nombre"], "valores": values["valores"], "desconocidas": values["desconocidas"],
		"colores": colors["colores"], "prenda_visible": data["prenda_visible"], "acabado": finish["acabado"],
		"estilo": style, "piel": skin["piel"], "ojos": eyes["ojos"],
		"tatuajes": TattooLibrary.clean(data.get("tatuajes", OPTIONAL_FIELDS["tatuajes"])),  # PO.3a: lectura tolerante
		"contorno": line["contorno"],
		"piercings": PiercingPiece.clean(data.get("piercings", OPTIONAL_FIELDS["piercings"])),  # PO.4a: lectura tolerante
		"dibujo_piel": SkinPattern.clean(data.get("dibujo_piel", OPTIONAL_FIELDS["dibujo_piel"])),  # D19a: lectura tolerante
		"material_piel": _own_skin(data.get("material_piel")),  # M75: lectura tolerante
		"transparencia_piel": _clear(data.get("transparencia_piel")),  # D20a: lectura tolerante
		"brillo_piel": SkinGlow.clean(data.get("brillo_piel", OPTIONAL_FIELDS["brillo_piel"]))}  # D20c: lectura tolerante


## Pone el estilo, los colores, el interruptor de la prenda, el acabado y la piel en el material del cuerpo
## (BodyMaterial.apply ya hecho). Las piezas las pasa al estilo quien las tiene (BodyView.set_style_name).
static func apply_look(mesh: MeshInstance3D, loaded: Dictionary) -> void:
	var error := StyleLibrary.use(mesh, loaded.get("estilo", "anime"))  # M8
	if error != "":
		push_error(error)
	var anime := BodyMaterial.is_soft(mesh)
	for color_name: String in loaded["colores"]:
		BodyMaterial.set_color(mesh, color_name, loaded["colores"][color_name])
	BodyMaterial.set_garment_visible(mesh, loaded["prenda_visible"])
	var finish: Dictionary = loaded.get("acabado", {})
	for key: String in finish:
		BodyMaterial.set_finish(mesh, key, finish[key])
	if anime:
		var skin: Dictionary = loaded.get("piel", BodyMaterial.SKIN_START)
		for key: String in skin:
			BodyMaterial.set_skin(mesh, key, skin[key])
		if loaded.get("material_piel", "") != "":  # M75: si falta, piel normal (el .gmolde avisa en wear_pieces)
			BodyMaterial.set_own_skin_material(mesh, loaded["material_piel"])
	BodyMaterial.set_pattern(mesh, loaded.get("dibujo_piel", {}), false)  # D19a: la capa la pinta set_tattoos
	BodyMaterial.set_tattoos(mesh, loaded.get("tatuajes", []))  # PO.3a: se ven solo en anime (D77)
	BodyMaterial.set_line_colors(mesh, loaded.get("contorno", {}))  # M70, M70b: la vista llama luego a sync_lines
	BodyMaterial.set_skin_clear(mesh, loaded.get("transparencia_piel", 0.0))  # D20a: en los dos estilos
	BodyMaterial.set_glow(mesh, loaded.get("brillo_piel", {}))  # D20c: se ve solo en anime y semirrealista


## Un preset viejo pasa a la versión 4: la 1 recibe "acabado" vacío (valores por defecto); la 1 y la 2, estilo
## "clasico" (SH.10: from_dict lo abre en anime) y "piel" vacía; la 1, la 2 y la 3, "ojos" vacío (los de serie, F63). El original no cambia.
static func _migrate(data: Dictionary) -> Dictionary:
	var version: Variant = data.get("version")
	if not _is_number(version):
		return data
	var newer := data.has("estilo") or data.has("piel")
	var migrated := data.duplicate()
	if (version == 1 and not data.has("acabado") and not newer) or (version == 2 and data.has("acabado") and not newer):
		if version == 1:
			migrated["acabado"] = {}
		migrated["estilo"] = "clasico"
		migrated["piel"] = {}
	elif version != 3 or data.has("ojos"):
		return data
	if not migrated.has("ojos"):
		migrated["ojos"] = {}
	migrated["version"] = VERSION
	return migrated


## M70: {"contorno": {zona: Color}}; una zona desconocida o un color que no es [r, g, b] de 0 a 1 es un error.
static func _load_line(source: Variant) -> Dictionary:
	if typeof(source) != TYPE_DICTIONARY:
		return _fail("'contorno' debe ser un objeto")
	var out := {}
	for zone: Variant in source:
		var rgb: Variant = source[zone]
		if typeof(zone) != TYPE_STRING or not BodyMaterial.LINE_ZONES.has(zone) or typeof(rgb) != TYPE_ARRAY or rgb.size() != 3 \
				or not rgb.all(func(v: Variant) -> bool: return _is_number(v) and v >= 0.0 and v <= 1.0):
			return _fail("'contorno': zona o color no válido en '%s'" % zone)
		out[zone] = Color(rgb[0], rgb[1], rgb[2])
	return {"contorno": out}


## F63: {"ojos": {"l": {…}, "r": {…}}} completo, con Color en los colores.
static func _load_eyes(source: Dictionary) -> Dictionary:
	var eyes := {}
	for side: Variant in source:
		if not side in EyeStyle.SIDES:
			return _fail("ojo desconocido '%s'" % side)
		if typeof(source[side]) != TYPE_DICTIONARY:
			return _fail("el ojo '%s' no es un objeto" % side)
	for side: String in EyeStyle.SIDES:
		var one: Dictionary = source.get(side, {})
		var out := {}
		for key: Variant in one:
			if not EyeStyle.DEFAULTS.has(key):
				return _fail("ojo desconocido '%s' en '%s'" % [key, side])
		for key: String in EyeStyle.DEFAULTS:
			if not one.has(key):
				out[key] = EyeStyle.DEFAULTS[key]
				continue
			var value: Variant = one[key]
			if key in EyeStyle.COLORS:
				if typeof(value) != TYPE_ARRAY or value.size() != 3 or not _is_numbers01(value):
					return _fail("ojo no válido en '%s' ('%s')" % [key, side])
				value = Color(value[0], value[1], value[2])
			elif not _is_number(value) or not is_finite(value):
				return _fail("ojo no válido en '%s' ('%s')" % [key, side])
			out[key] = EyeStyle.clean(key, value)
		eyes[side] = out
	return {"ojos": eyes}


static func _is_numbers01(values: Array) -> bool:
	for channel: Variant in values:
		if not _is_number(channel) or not is_finite(channel) or channel < 0.0 or channel > 1.0:
			return false
	return true


static func _load_skin(source: Dictionary) -> Dictionary:
	var skin: Dictionary = BodyMaterial.SKIN_START.duplicate()
	for key: Variant in source:
		if not skin.has(key):
			return _fail("piel desconocida '%s'" % key)
		if not _is_number(source[key]) or not is_finite(source[key]):
			return _fail("piel no válida en '%s'" % key)
		var limits: Array = BodyMaterial.SKIN[key]
		skin[key] = clampf(source[key], limits[0], limits[1])
	return {"piel": skin}


static func _load_finish(source: Dictionary, style := "anime") -> Dictionary:
	var finish: Dictionary = StyleLibrary.default_finish(style)  # M8: el del archivo del estilo
	for key: Variant in source:
		if key in RETIRED_FINISH_KEYS:
			continue
		if not finish.has(key):
			return _fail("acabado desconocido '%s'" % key)
		if not _is_number(source[key]) or not is_finite(source[key]):
			return _fail("acabado no válido en '%s'" % key)
		var limits: Array = BodyMaterial.FINISH[key]
		finish[key] = clampf(source[key], limits[0], limits[1])
	return {"acabado": finish}


static func _load_values(source: Dictionary, sliders: Array) -> Dictionary:
	var values: Dictionary = ShapeWeights.neutral_values(sliders)
	values.merge(Proportions.neutral_values(sliders))
	var unknown: Array[String] = []
	for key: String in source:
		if not values.has(key):
			unknown.append(key)
		elif not _is_number(source[key]) or not ShapeWeights.set_value(values, key, source[key], false):
			return _fail("valor no válido en '%s'" % key)
	return {"valores": values, "desconocidas": unknown}


static func _load_colors(source: Dictionary) -> Dictionary:
	var colors := {}
	for color_name: String in COLORS + OPTIONAL_COLORS:
		if not source.has(color_name):
			if color_name in OPTIONAL_COLORS:  # AC.6c.4a: de un archivo de antes, el de serie
				colors[color_name] = BodyMaterial.EXTRA_COLORS[color_name]
				continue
			return _fail("falta el color '%s'" % color_name)
		var rgb: Variant = source[color_name]
		if typeof(rgb) != TYPE_ARRAY or rgb.size() != 3:
			return _fail("el color '%s' no es [r, g, b]" % color_name)
		for channel: Variant in rgb:
			if not _is_number(channel) or not is_finite(channel) or channel < 0.0 or channel > 1.0:
				return _fail("el color '%s' tiene un valor fuera de [0, 1]" % color_name)
		colors[color_name] = Color(rgb[0], rgb[1], rgb[2])
	for color_name: Variant in source:
		if not color_name in COLORS + OPTIONAL_COLORS:
			return _fail("color desconocido en 'colores'")
	return {"colores": colors}


## M75: el id del material propio de la piel ("" si no es texto).
static func _own_skin(value: Variant) -> String:
	return value.strip_edges() if value is String else ""


## D20a: la transparencia de la piel (0 si no es un número; recortada a [0, SkinClear.MAX]).
static func _clear(value: Variant) -> float:
	return clampf(value, 0.0, BodyMaterial.SkinClear.MAX) if _is_number(value) and is_finite(value) else 0.0


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _fail(message: String) -> Dictionary:
	return {"error": message}
