class_name StyleLibrary
extends RefCounted
## Paso M8 (ruta/pasos/M8_estilo_archivo.md): un estilo es un archivo, estilos/<nombre>.json junto a este script.
## Un estilo nuevo es un archivo nuevo: se lista y se aplica sin tocar código. Sin interfaz.
## Formato ("formato": "gamemolde-estilo", "version": 1; todos los campos obligatorios):
##   "nombre": el de la lista de Acabado · "orden": número, el menor antes · "sombreado": "toon" (el del Clásico, que se
##   quitó en SH.10; su shader se borra en la fase 2) o "toon_soft" (anime y semirrealista) · "material": sombras y luz del shader (claves de BodyMaterial.DEFAULTS o SOFT_DEFAULTS que no
##   son colores del usuario, piel, unlit ni de la boca; la que falta, la del shader) · "contorno": {"grosor_px", "color"}
##   · "luz": {"sombra_proyectada": la luz del editor proyecta sombra (D53)}. Colores [r, g, b] en [0, 1].
##   M9: "contorno" admite "zonas" (opcional): {zona: {"grosor": × grosor_px, "max_mm": máximo en mm del mundo (0: sin
##   máximo), "color": [r, g, b]}}, zona en BodyMaterial.LINE_ZONES (cuerpo, cara, manos, pelo, piezas); lo que falta, 1,
##   0 y el "color" del contorno (sin "zonas", todo neutro).
##   D17a: "piel" (opcional): {clave de BodyMaterial.SKIN: número en su rango}, la piel de partida del cuerpo en este
##   estilo (lo que falta, la de BodyMaterial.SKIN_START); solo en "toon_soft".
##   D17b: "normales" (opcional): {"suavizado": pasos enteros 0–10, "cara": 0–1}, las del cuerpo (StyleNormals); lo que
##   falta, 10 y 1 (las de siempre).
##   SH.15: "luz" admite "vista" (opcional): el id de la luz de vista previa que le va al estilo (PreviewLight; sin él,
##   "estudio"), y "oclusion" (opcional, true o false): sombra suave en pliegues y contactos, solo en el PC.
##   Campo o clave desconocidos, tipo mal o acabado fuera de BodyMaterial.FINISH: error con el nombre del archivo.
## Uso:
##   var names := StyleLibrary.names()                      # ["anime", "semirrealista"]: los que se leen bien, por "orden"
##   var style := StyleLibrary.read("anime")                # {error: "", id, nombre, orden, soft, material, acabado, …}
##   var error := StyleLibrary.use(species.mesh, "anime")   # "" o el error; con true al final, una pieza
##   var finish := StyleLibrary.default_finish("anime")     # el acabado de partida del estilo
##   var id := StyleLibrary.current("clasico")              # SH.10: "anime": el que sustituye a un estilo quitado
##   var skin := StyleLibrary.start_skin("semirrealista")  # D17a: la piel de partida del estilo

const BodyMaterial := preload("body_material.gd")
const FORMAT := "gamemolde-estilo"
const VERSION := 1
const FIELDS := ["formato", "version", "nombre", "orden", "sombreado", "material", "contorno", "luz"]
const OPTIONAL := ["piel", "normales"]  # D17a, D17b
const NORMALS := {"suavizado": [0, 10], "cara": [0.0, 1.0]}  # D17b: su rango
const SHADINGS := {"toon": false, "toon_soft": true}  # → soft
## SH.10: estilos que ya no existen → el que los sustituye. Un personaje guardado con uno de ellos se abre con el otro.
const RETIRED := {"clasico": "anime"}
## No son del estilo: los elige el usuario o la vista (colores, piel, interruptores, boca D58, banda del pelo, cabeza).
const NOT_STYLE := ["unlit", "mouth_color", "hair_head", "hair_band_strength", "pattern_bump",  # F121: el «Relieve» del dibujo es del usuario
	"skin_glow_color", "skin_glow_strength"]  # D20c: el brillo de la piel también
static var folder := ""  # "" = estilos/ junto a este script; las pruebas ponen otra


static func get_folder() -> String:
	return folder if folder != "" else BodyMaterial.SHADER.resource_path.get_base_dir().path_join("estilos")


## Los estilos que se leen bien, por "orden" y luego por nombre. Los rotos se avisan y no salen.
static func names() -> Array[String]:
	var found: Array[Dictionary] = []
	var dir := get_folder()
	for file: String in (DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()):
		if file.get_extension() != "json":
			continue
		var style := read(file.get_basename())
		if style["error"] != "":
			push_warning(style["error"])
			continue
		found.append(style)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["orden"] < b["orden"] or (a["orden"] == b["orden"] and a["id"] < b["id"]))
	var result: Array[String] = []
	for style: Dictionary in found:
		result.append(style["id"])
	return result


## SH.10: el id del estilo que se usa hoy para ese nombre (el mismo, salvo que se haya quitado).
static func current(style_name: String) -> String:
	return RETIRED.get(style_name, style_name)


## El estilo listo para BodyMaterial.set_style, o {"error": mensaje}.
static func read(style_name: String) -> Dictionary:
	style_name = current(style_name)
	if style_name == "" or not style_name.is_valid_filename():
		return _fail(style_name, "nombre no válido")
	var path := get_folder().path_join(style_name + ".json")
	if not FileAccess.file_exists(path):
		return _fail(style_name, "no existe %s" % path)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return _fail(style_name, "JSON no válido (línea %d): %s" % [json.get_error_line(), json.get_error_message()])
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return _fail(style_name, "no es un objeto")
	for field: Variant in data:
		if not field in FIELDS and not field in OPTIONAL:
			return _fail(style_name, "campo desconocido '%s'" % field)
	for field: String in FIELDS:
		if not data.has(field):
			return _fail(style_name, "falta el campo '%s'" % field)
	if data["formato"] != FORMAT or data["version"] != VERSION:
		return _fail(style_name, "formato o versión desconocidos (se lee %s %d)" % [FORMAT, VERSION])
	if typeof(data["nombre"]) != TYPE_STRING or not _is_number(data["orden"]) or not data["sombreado"] in SHADINGS \
			or typeof(data["material"]) != TYPE_DICTIONARY or typeof(data["contorno"]) != TYPE_DICTIONARY \
			or typeof(data["luz"]) != TYPE_DICTIONARY:
		return _fail(style_name, "tipo de campo no válido o sombreado desconocido")
	var soft: bool = SHADINGS[data["sombreado"]]
	var material := _load_material(data["material"], soft)
	if material.has("error"):
		return _fail(style_name, material["error"])
	var outline: Dictionary = data["contorno"]
	if outline.keys().any(func(k: Variant) -> bool: return not k in ["grosor_px", "color", "zonas"]) \
			or not _is_number(outline.get("grosor_px")) or not _is_color(outline.get("color")):
		return _fail(style_name, "'contorno' debe ser {\"grosor_px\": número, \"color\": [r, g, b], \"zonas\"?: {…}}")
	var skin := _load_skin(data.get("piel", {}), soft)  # D17a
	if skin.has("error"):
		return _fail(style_name, skin["error"])
	var normals: Dictionary = data.get("normales", {})  # D17b
	if typeof(normals) != TYPE_DICTIONARY or normals.keys().any(func(k: Variant) -> bool: return not NORMALS.has(k) \
			or not _is_number(normals[k]) or normals[k] < NORMALS[k][0] or normals[k] > NORMALS[k][1] \
			or (k == "suavizado" and normals[k] != roundf(normals[k]))):
		return _fail(style_name, "'normales' debe ser {\"suavizado\"?: entero 0–10, \"cara\"?: 0–1}")
	var zones := _load_zones(outline.get("zonas", {}))  # M9
	if zones.has("error"):
		return _fail(style_name, zones["error"])
	var light: Dictionary = {"vista": "estudio", "oclusion": false}.merged(data["luz"], true)  # SH.15
	if light.size() != 3 or typeof(light.get("sombra_proyectada")) != TYPE_BOOL or typeof(light["vista"]) != TYPE_STRING \
			or typeof(light["oclusion"]) != TYPE_BOOL:
		return _fail(style_name, "'luz' debe ser {\"sombra_proyectada\": true o false, \"vista\"?: id, \"oclusion\"?: true o false}")
	var values: Dictionary = (BodyMaterial.SOFT_DEFAULTS if soft else BodyMaterial.DEFAULTS).merged(material, true)  # M32: manda el archivo
	var finish := {}
	for key: String in BodyMaterial.FINISH:
		finish[key] = outline["grosor_px"] if key == "width_px" else values[key]
		var limits: Array = BodyMaterial.FINISH[key]
		if finish[key] < limits[0] or finish[key] > limits[1]:
			return _fail(style_name, "'%s' fuera de [%s, %s]" % [key, limits[0], limits[1]])
	var rgb: Array = outline["color"]
	return {"error": "", "id": style_name, "nombre": data["nombre"], "orden": data["orden"], "soft": soft,
		"material": material, "piel": skin, "normales": normals.duplicate(), "acabado": finish, "outline_color": Color(rgb[0], rgb[1], rgb[2]),
		"zonas_contorno": BodyMaterial.line_zones(zones, Color(rgb[0], rgb[1], rgb[2])),
		"luz": light}


## Pone el estilo en la malla (si ya lo tiene, nada). Devuelve "" o el error (y entonces no cambia nada).
static func use(mesh: MeshInstance3D, style_name: String, piece := false) -> String:
	style_name = current(style_name)
	if mesh.material_override != null and BodyMaterial.style_id(mesh) == style_name \
			and mesh.material_override.has_meta("zonas_contorno"):  # M9: sin zonas, set_style se las pone
		return ""
	var style := read(style_name)
	if style["error"] == "":
		BodyMaterial.set_style(mesh, style["soft"], piece, style)
	return style["error"]


## El acabado de partida del estilo; si no se lee, el del shader del anime.
static func default_finish(style_name: String) -> Dictionary:
	var style := read(style_name)
	return style["acabado"].duplicate() if style["error"] == "" else BodyMaterial.default_finish(true)


## D17a: la piel de partida del cuerpo en el estilo (SKIN_START con su "piel"); si no se lee, SKIN_START.
static func start_skin(style_name: String) -> Dictionary:
	var style := read(style_name)
	return BodyMaterial.SKIN_START.merged(style["piel"] if style["error"] == "" else {}, true)


static func _load_material(source: Dictionary, soft: bool) -> Dictionary:
	var defaults: Dictionary = BodyMaterial.SOFT_DEFAULTS if soft else BodyMaterial.DEFAULTS
	var material := {}
	for key: Variant in source:
		if not defaults.has(key) or key in NOT_STYLE or key in BodyMaterial.KEEP_ON_SWITCH or BodyMaterial.SKIN.has(key):
			return {"error": "clave desconocida en 'material': '%s'" % key}
		var value: Variant = source[key]
		match typeof(defaults[key]):
			TYPE_COLOR:
				if not _is_color(value):
					return {"error": "'%s' no es un color [r, g, b] en [0, 1]" % key}
				value = Color(value[0], value[1], value[2])
			TYPE_FLOAT:
				if not _is_number(value) or not is_finite(value):
					return {"error": "'%s' no es un número" % key}
				value = float(value)
			_:
				return {"error": "'%s' no se puede cambiar en un estilo" % key}
		material[key] = value
	return material


## D17a: la "piel" del estilo con sus números a float, o {"error": …}: claves de BodyMaterial.SKIN, dentro de su rango.
static func _load_skin(source: Variant, soft: bool) -> Dictionary:
	if typeof(source) != TYPE_DICTIONARY or (not soft and not source.is_empty()):
		return {"error": "'piel' debe ser un objeto, y solo en un estilo \"toon_soft\""}
	var skin := {}
	for key: Variant in source:
		var value: Variant = source[key]
		if not BodyMaterial.SKIN.has(key) or not _is_number(value) or not is_finite(value) \
				or value < BodyMaterial.SKIN[key][0] or value > BodyMaterial.SKIN[key][1]:
			return {"error": "'piel': '%s' desconocida, no es un número o fuera de rango" % key}
		skin[key] = float(value)
	return skin


## M9: "zonas" del contorno ya convertidas (números a float, colores a Color), o {"error": …}.
static func _load_zones(source: Variant) -> Dictionary:
	if typeof(source) != TYPE_DICTIONARY:
		return {"error": "'zonas' del contorno debe ser un objeto"}
	var zones := {}
	for zone: Variant in source:
		if not zone in BodyMaterial.LINE_ZONES or typeof(source[zone]) != TYPE_DICTIONARY:
			return {"error": "zona del contorno desconocida o no es un objeto: '%s'" % zone}
		zones[zone] = {}
		for key: Variant in source[zone]:
			var value: Variant = source[zone][key]
			if key == "color" and _is_color(value):
				zones[zone][key] = Color(value[0], value[1], value[2])
			elif BodyMaterial.LINE_ZONE_LIMITS.has(key) and _is_number(value) and is_finite(value) \
					and value >= BodyMaterial.LINE_ZONE_LIMITS[key][0] and value <= BodyMaterial.LINE_ZONE_LIMITS[key][1]:
				zones[zone][key] = float(value)
			else:
				return {"error": "zona '%s' del contorno: '%s' desconocida o fuera de rango" % [zone, key]}
	return zones


static func _is_color(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != 3:
		return false
	for channel: Variant in value:
		if not _is_number(channel) or not is_finite(channel) or channel < 0.0 or channel > 1.0:
			return false
	return true


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _fail(style_name: String, message: String) -> Dictionary:
	return {"error": "estilo '%s': %s" % [style_name, message]}
