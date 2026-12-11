extends RefCounted
## TA.1a — Valida la receta editable del Taller. Dimensiones en metros, Y arriba y frente +Z.
## Uso: var result := AssetRecipe.normalize(data)  # {error, receta} o {error}

const FORMAT := "gamemolde-asset-receta"
const REQUIRED := ["formato", "version", "id", "modo", "autor", "licencia"]
const SWORD_SCALES := ["escala_punta", "escala_guarda", "escala_mango", "escala_pomo"]
## TA.3c: medidas admitidas de la hoja, en metros (50–150 % de los valores iniciales).
const SWORD_LIMITS := {"longitud_m": [0.5, 1.5], "ancho_hoja_m": [0.045, 0.135], "grosor_m": [0.009, 0.027]}
## TA.4c: medidas admitidas de la pieza hecha desde una imagen, en metros.
const EXTRUSION_LIMITS := {"altura_m": [0.10, 3.00], "grosor_m": [0.002, 0.200]}
const LIMITS := {"espada_parametrica": SWORD_LIMITS, "extrusion_imagen": EXTRUSION_LIMITS}
## M56a: la versión 2 añade el campo opcional «textura» (el dibujo como textura). La 1 se sigue abriendo igual.
const VERSIONS := [1, 2, 3]
## M56b, M57c y M57d: la versión 3 añade «pivote», «lados» (espada) y «zonas» (imagen), todos opcionales.
const PIVOTS := {"espada_parametrica": ["mango", "base", "centro"], "extrusion_imagen": ["base", "centro"]}
const SIDES := [6, 32]  # PROVISIONAL: lados del mango y del pomo; hoy 8
const DEFAULT_SIDES := 8
const ZONES := [2, 8]  # PROVISIONAL: con una sola zona la pieza no lleva el campo
const MIN_SCALE := 0.5
const MAX_SCALE := 1.5
const HEX := "0123456789abcdefABCDEF"
const DEFAULTS := {
	"espada_parametrica": {
		"parametros": {"longitud_m": 1.0, "ancho_hoja_m": 0.09, "grosor_m": 0.018},
		"colores": {"hoja": "#B9C0C8", "guarda": "#77747A", "mango": "#514336"}},
	"extrusion_imagen": {
		"parametros": {"altura_m": 1.0, "grosor_m": 0.02}, "colores": {"principal": "#FFFFFF"}},
	"camiseta_basica": {
		"parametros": {"holgura_m": 0.0}, "colores": {"principal": "#FFFFFF"}},
}


static func normalize(data: Dictionary) -> Dictionary:
	for field: String in REQUIRED:
		if not data.has(field):
			return {"error": "Falta el campo '%s'" % field}
	if not data.formato is String or data.formato != FORMAT:
		return {"error": "formato de receta desconocido"}
	if typeof(data.version) not in [TYPE_INT, TYPE_FLOAT] or not VERSIONS.has(int(data.version)) \
			or data.version != int(data.version):  # del JSON vuelve como 1.0: has() no iguala 1.0 y 1
		return {"error": "El campo 'version' debe valer 1, 2 o 3"}
	if not data.id is String or not _uses_alphabet(data.id, "abcdefghijklmnopqrstuvwxyz0123456789_"):
		return {"error": "id debe contener letras minúsculas ASCII, dígitos o guion bajo"}
	if not data.modo is String or not DEFAULTS.has(data.modo):
		return {"error": "modo de receta desconocido"}
	if not data.autor is String or data.autor.strip_edges().is_empty():
		return {"error": "Falta el nombre del autor"}
	if data.licencia not in ["propia", "CC0-1.0"]:
		return {"error": "licencia debe ser propia o CC0-1.0"}

	var fields := REQUIRED + ["parametros", "colores"]
	if data.modo == "extrusion_imagen":
		fields += ["fuente", "simetria"]
		if data.version >= 2:
			fields.append("textura")
		if data.has("textura") and not data.textura is bool:
			return {"error": "textura debe ser verdadero o falso"}
		if data.version == 3:
			fields.append("zonas")
		var source_error := _source_error(data.get("fuente"))
		if not source_error.is_empty():
			return {"error": source_error}
	if data.has("simetria") and data.modo == "extrusion_imagen":
		var mirror_error := _mirror_error(data.simetria)
		if not mirror_error.is_empty():
			return {"error": mirror_error}
	if data.version == 3:
		fields.append("pivote")
		if data.modo == "espada_parametrica":
			fields.append("lados")
	for key in data:
		if key not in fields:
			return {"error": "Campo desconocido '%s'" % str(key)}
	var v3_error := _v3_error(data)
	if not v3_error.is_empty():
		return {"error": v3_error}

	var defaults: Dictionary = DEFAULTS[data.modo]
	var recipe := {}
	for field: String in REQUIRED:
		recipe[field] = data[field]
	recipe.version = int(data.version)
	if data.has("textura") and "textura" in fields:
		recipe.textura = data.textura
	if data.has("fuente"):
		recipe.fuente = data.fuente.duplicate()
	if data.has("simetria"):  # F42: opcional; sin el campo, la pieza no se refleja
		recipe.simetria = {"x": data.simetria.x, "y": data.simetria.y}
	if data.has("pivote"):
		recipe.pivote = data.pivote
	if data.has("lados"):
		recipe.lados = int(data.lados)
	if data.has("zonas"):
		recipe.zonas = []
		for zone: Dictionary in data.zonas:
			recipe.zonas.append({"muestra": zone.muestra.to_upper(), "color": zone.color.to_upper()})
	for group: String in defaults:
		var values: Variant = data.get(group, {})
		if not values is Dictionary:
			return {"error": "%s debe ser un objeto" % group}
		var normalized: Dictionary = defaults[group].duplicate()
		for key in values:
			var field := "%s.%s" % [group, str(key)]
			var scale_field: bool = data.modo == "espada_parametrica" and group == "parametros" and key in SWORD_SCALES
			if not normalized.has(key) and not scale_field:
				return {"error": "Campo desconocido '%s'" % field}
			var value: Variant = values[key]
			if group == "colores":
				if not _is_rgb(value):
					return {"error": "%s debe ser un color #RRGGBB" % field}
				normalized[key] = value.to_upper()
			else:
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value):
					return {"error": "%s debe ser un número finito" % field}
				if scale_field and (value < MIN_SCALE or value > MAX_SCALE):
					return {"error": "Escala fuera de rango en %s" % field}
				if value < 0 or (value == 0 and key != "holgura_m") or _outside_limits(data.modo, key, value):
					return {"error": "Dimensión fuera de rango en %s" % field}
				normalized[key] = float(value)
		recipe[group] = normalized
	return {"error": "", "receta": recipe}


## La versión más baja que guarda los campos de la receta: así una pieza sin nada nuevo la abre un programa anterior.
static func lowest_version(recipe: Dictionary) -> int:
	if recipe.has("pivote") or recipe.has("lados") or recipe.has("zonas"):
		return 3
	return 2 if recipe.has("textura") else 1


## Los campos ya están admitidos por versión y modo: aquí solo sus valores.
static func _v3_error(data: Dictionary) -> String:
	if data.has("pivote") and (not data.pivote is String or data.pivote not in PIVOTS[data.modo]):
		return "pivote debe ser uno de: " + ", ".join(PIVOTS[data.modo])
	if data.has("lados") and (typeof(data.lados) not in [TYPE_INT, TYPE_FLOAT] or data.lados != int(data.lados)
			or data.lados < SIDES[0] or data.lados > SIDES[1]):
		return "lados debe ser un entero de %d a %d" % SIDES
	if not data.has("zonas"):
		return ""
	if not data.zonas is Array or data.zonas.size() < ZONES[0] or data.zonas.size() > ZONES[1]:
		return "zonas debe ser una lista de %d a %d zonas" % ZONES
	if data.get("textura", false):
		return "zonas y textura no pueden ir juntas"
	for zone: Variant in data.zonas:
		if not zone is Dictionary or zone.size() != 2 or not _is_rgb(zone.get("muestra")) or not _is_rgb(zone.get("color")):
			return "cada zona necesita muestra y color #RRGGBB"
	return ""


## grosor_m existe en la espada y en la extrusión: cada modo tiene su propio límite.
static func _outside_limits(mode: String, key: Variant, value: float) -> bool:
	var limits: Dictionary = LIMITS.get(mode, {})
	if not limits.has(key):
		return false
	return value < limits[key][0] or value > limits[key][1]


## F42: reflejo de la silueta en X (izquierda-derecha) y en Y (arriba-abajo), solo en extrusion_imagen.
static func _mirror_error(value: Variant) -> String:
	if not value is Dictionary or value.size() != 2 or not value.has("x") or not value.has("y"):
		return "simetria debe tener solo x e y"
	if not value.x is bool or not value.y is bool:
		return "simetria.x y simetria.y deben ser verdadero o falso"
	return ""


static func _source_error(source: Variant) -> String:
	if not source is Dictionary:
		return "Se necesita el objeto fuente de la imagen"
	for key in source:
		if key not in ["archivo", "sha256"]:
			return "Campo desconocido 'fuente.%s'" % str(key)
	var path: Variant = source.get("archivo")
	if not path is String or not path.begins_with("fuentes/"):
		return "fuente.archivo debe estar en fuentes/"
	var filename: String = path.trim_prefix("fuentes/")
	if not filename.is_valid_filename() or filename.length() <= 4 or filename.get_extension().to_lower() != "png":
		return "fuente.archivo debe ser un nombre de archivo PNG dentro de fuentes/"
	for i in filename.length():
		if filename.unicode_at(i) < 32:
			return "fuente.archivo contiene un carácter de control"
	var hash_value: Variant = source.get("sha256")
	if not hash_value is String or hash_value.length() != 64 or not _uses_alphabet(hash_value, HEX):
		return "fuente.sha256 debe contener 64 dígitos hexadecimales"
	return ""


static func _uses_alphabet(value: String, alphabet: String) -> bool:
	for ch in value:
		if not alphabet.contains(ch):
			return false
	return not value.is_empty()


static func _is_rgb(value: Variant) -> bool:
	return value is String and value.length() == 7 and value.begins_with("#") and _uses_alphabet(value.substr(1), HEX)
