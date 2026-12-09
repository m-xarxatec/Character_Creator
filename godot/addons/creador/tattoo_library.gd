extends RefCounted
## Paso PO.3a (ruta/pasos/PO3_tatuajes.md): bibliotecas de diseños de tatuaje, zonas del cuerpo y la lista de tatuajes
## de un personaje (lo que guarda el preset). Sin interfaz. Lo pinta tattoo_paint.gd.
## Bibliotecas: <raíz>/bibliotecas.json lista carpetas; cada una con biblioteca.json ({"disenos": [{id, nombre,
## archivo}]}) y sus PNG RGBA (RGB: «a color»; A: la tinta). Añadir una (M23) = una carpeta y una línea, sin código.
## Uso:
##   var library := TattooLibrary.shared()                # la de datos/tatuajes, leída una vez
##   var other := TattooLibrary.read([TattooLibrary.root(), "user://otra_raiz"])   # {bibliotecas, zonas, avisos}
##   var image := TattooLibrary.design(library, "serie", "rosa")   # Image RGBA8 o null
##   var list := TattooLibrary.clean(lista_leida)       # tolerante: lo que falta, de serie; lo que sobra de 12, fuera
##   TattooLibrary.add_folders(TattooLibrary.shared(), "user://tatuajes")   # PO.3b: cada carpeta, una biblioteca más
## M23: un diseño puede llevar "tono" (de -1 a 1: aclara (+) u oscurece (-) el tono de la piel), "rojo" (0 a 1: lo
## acerca a un rojo cálido) e "inicial" (zona, x, y, giro, tamano, espejo y opacidad con que sale al elegirlo). Con
## "tono", el color sale de la piel (tone_color) y el color o «a color» del tatuaje no cuentan; sin él, como siempre.
## Un tatuaje: {"biblioteca", "diseno", "zona", "x", "y" (metros sobre la piel), "giro" (grados), "tamano" (ancho en
## metros), "color" [r, g, b] (sRGB), "a_color" (RGB del PNG en vez del color), "opacidad", "espejo" (copia al otro lado)}.

const MAX_TATTOOS := 12  # PROVISIONAL (po_piel_y_ojos.md §A.4)
const MAX_DESIGN := 1024  # lado máximo de un PNG de diseño
const MAX_BYTES := 2 * 1024 * 1024  # PO.3b: PNG del usuario de hasta 2 MB
const DECIMALS := 0.0001
const DEFAULT := {"biblioteca": "serie", "diseno": "estrella", "zona": "brazo_l", "x": 0.0, "y": 0.0, "giro": 0.0,
	"tamano": 0.1, "color": [0.08, 0.08, 0.1], "a_color": false, "opacidad": 1.0, "espejo": false}
const RANGES := {"x": [-0.2, 0.2], "y": [-0.2, 0.2], "giro": [-180.0, 180.0], "tamano": [0.02, 0.4], "opacidad": [0.0, 1.0]}

static var _shared: Dictionary


## datos/tatuajes del proyecto (res://datos/tatuajes; junto al addon, también si se carga desde otro proyecto).
static func root() -> String:
	return preload("toon_soft.gdshader").resource_path.get_base_dir().path_join("../../datos/tatuajes").simplify_path()


static func shared() -> Dictionary:
	if _shared.is_empty():
		_shared = read([root()])
		for warning: String in _shared["avisos"]:
			push_warning(warning)
	return _shared


## Lee las bibliotecas de cada raíz (en orden) y las zonas de la primera que las tenga.
static func read(roots: Array) -> Dictionary:
	var out := {"bibliotecas": [], "zonas": {}, "avisos": []}
	for root: String in roots:
		var listed: Variant = _json(root.path_join("bibliotecas.json"))
		if listed is Dictionary and listed.get("bibliotecas") is Array:
			for entry: Variant in listed["bibliotecas"]:
				if entry is Dictionary and entry.get("id") is String and entry.get("carpeta") is String:
					out["bibliotecas"].append(_library(root.path_join(entry["carpeta"]), entry, out["avisos"]))
		elif FileAccess.file_exists(root.path_join("bibliotecas.json")):
			out["avisos"].append("bibliotecas.json no válido en " + root)
		if out["zonas"].is_empty():
			out["zonas"] = _zones(root.path_join("zonas.json"))
	return out


## PO.3b: añade a library cada carpeta de folder como una biblioteca (sin json): id y nombre = la carpeta, diseños =
## sus PNG (id = nombre del archivo; hasta MAX_DESIGN px y MAX_BYTES). Una carpeta ya añadida o vacía se salta.
## Devuelve los avisos (PNG que no vale).
static func add_folders(library: Dictionary, folder: String) -> Array:
	var warnings := []
	if not DirAccess.dir_exists_absolute(folder):
		return warnings
	var known: Array = library["bibliotecas"].map(func(one: Dictionary) -> String: return one["id"])
	for name: String in DirAccess.get_directories_at(folder):
		var id := name.to_lower()
		if id in known:
			continue
		var out := {"id": id, "nombre": name, "disenos": []}
		for file: String in DirAccess.get_files_at(folder.path_join(name)):
			if file.get_extension().to_lower() != "png":
				continue
			var path := folder.path_join(name).path_join(file)
			var image := _png(path) if FileAccess.get_size(path) <= MAX_BYTES else null
			if image == null:
				warnings.append("no se puede leer %s (PNG de hasta %d px y 2 MB)" % [path, MAX_DESIGN])
				continue
			out["disenos"].append({"id": file.get_basename().to_lower(), "nombre": file.get_basename(), "imagen": image})
		if not out["disenos"].is_empty():
			library["bibliotecas"].append(out)
			known.append(id)
	return warnings


## La entrada de un diseño ({id, nombre, imagen, y tono, rojo, inicial si los tiene}) o {}.
static func entry(library: Dictionary, library_id: String, design_id: String) -> Dictionary:
	for one: Dictionary in library.get("bibliotecas", []):
		if one["id"] == library_id:
			for found: Dictionary in one["disenos"]:
				if found["id"] == design_id:
					return found
	return {}


## M23: ¿algún tatuaje de la lista toma su color de la piel?
static func uses_tone(list: Array, library := {}) -> bool:
	if library.is_empty():
		library = shared()
	return list.any(func(one: Dictionary) -> bool: return entry(library, one.get("biblioteca", ""), one.get("diseno", "")).has("tono"))


## M23: color sRGB [r, g, b] de una marca sobre la piel skin: tono > 0 aclara y < 0 oscurece (mezcla en lineal con
## blanco o negro); rojo lo acerca a un rojo cálido sacado de la misma piel.
static func tone_color(skin: Color, tone: float, red: float) -> Array:
	var lin := Vector3(_to_linear(skin.r), _to_linear(skin.g), _to_linear(skin.b))
	lin = lin.lerp(Vector3.ONE if tone > 0.0 else Vector3.ZERO, clampf(absf(tone), 0.0, 1.0))
	lin = lin.lerp(Vector3(minf(1.0, lin.x * 1.1 + 0.1), lin.y * 0.45, lin.z * 0.45), clampf(red, 0.0, 1.0))
	return [_to_srgb(lin.x), _to_srgb(lin.y), _to_srgb(lin.z)]


static func _to_linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


static func _to_srgb(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return v * 12.92 if v <= 0.0031308 else 1.055 * pow(v, 1.0 / 2.4) - 0.055


static func design(library: Dictionary, library_id: String, design_id: String) -> Image:
	for one: Dictionary in library.get("bibliotecas", []):
		if one["id"] == library_id:
			for entry: Dictionary in one["disenos"]:
				if entry["id"] == design_id:
					return entry["imagen"]
	return null


## Lista tolerante: cada tatuaje completo (lo que falta o no vale, de serie; números recortados), como lo guarda el
## preset. Lo que no es un objeto se salta; más de MAX_TATTOOS, se cortan. Biblioteca, diseño o zona desconocidos se
## conservan (no se pintan; TattooPaint avisa).
static func clean(list: Variant) -> Array:
	var out := []
	if not list is Array:
		return out
	for entry: Variant in list:
		if not entry is Dictionary or out.size() >= MAX_TATTOOS:
			continue
		var one: Dictionary = DEFAULT.duplicate(true)
		for key: String in DEFAULT:
			var value: Variant = entry.get(key)
			if DEFAULT[key] is String and value is String:
				one[key] = value
			elif DEFAULT[key] is bool and value is bool:
				one[key] = value
			elif RANGES.has(key) and _is_number(value):
				one[key] = snappedf(clampf(value, RANGES[key][0], RANGES[key][1]), DECIMALS)
			elif key == "color":
				one[key] = _color(value)
		out.append(one)
	return out


static func _color(value: Variant) -> Array:
	if value is Color:
		value = [value.r, value.g, value.b]
	if value is Array and value.size() == 3 and value.all(func(v: Variant) -> bool: return _is_number(v)):
		return value.map(func(v: float) -> float: return snappedf(clampf(v, 0.0, 1.0), DECIMALS))
	return DEFAULT["color"].duplicate()


static func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


static func _library(folder: String, entry: Dictionary, warnings: Array) -> Dictionary:
	var out := {"id": entry["id"], "nombre": entry.get("nombre", entry["id"]), "disenos": []}
	var data: Variant = _json(folder.path_join("biblioteca.json"))
	if not data is Dictionary or not data.get("disenos") is Array:
		warnings.append("biblioteca.json no válido en " + folder)
		return out
	for design_entry: Variant in data["disenos"]:
		if not design_entry is Dictionary or not design_entry.get("id") is String or not design_entry.get("archivo") is String:
			warnings.append("diseño no válido en " + folder)
			continue
		var image := _png(folder.path_join(design_entry["archivo"]))
		if image == null:
			warnings.append("no se puede leer %s (PNG de hasta %d px)" % [folder.path_join(design_entry["archivo"]), MAX_DESIGN])
			continue
		var one := {"id": design_entry["id"], "nombre": design_entry.get("nombre", design_entry["id"]), "imagen": image}
		for key: String in ["tono", "rojo"]:  # M23
			if _is_number(design_entry.get(key)):
				one[key] = clampf(design_entry[key], -1.0, 1.0)
		if design_entry.get("inicial") is Dictionary:
			one["inicial"] = design_entry["inicial"]
		out["disenos"].append(one)
	return out


static func _png(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or image.is_empty() \
			or image.get_width() > MAX_DESIGN or image.get_height() > MAX_DESIGN:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


## Las zonas de zonas.json, con las del lado derecho de las que tienen «par».
static func _zones(path: String) -> Dictionary:
	var data: Variant = _json(path)
	var out := {}
	if not data is Dictionary or not data.get("zonas") is Array:
		return out
	for zone: Variant in data["zonas"]:
		if not zone is Dictionary or not zone.get("id") is String:
			continue
		out[zone["id"]] = zone
		if zone.get("par", false):
			var right: Dictionary = zone.duplicate(true)
			right["id"] = (zone["id"] as String).trim_suffix("_l") + "_r"
			for key: String in ["hueso", "hasta"]:
				right[key] = (zone[key] as String).replace("Left", "Right")
			for key: String in ["hacia", "arriba"]:
				if zone.has(key):
					right[key] = [-zone[key][0], zone[key][1], zone[key][2]]
			zone["lado"] = "l"
			right["lado"] = "r"
			out[right["id"]] = right
	return out


## La zona del otro lado (la misma si no tiene par).
static func mirror_zone(zone_id: String) -> String:
	if zone_id.ends_with("_l"):
		return zone_id.trim_suffix("_l") + "_r"
	if zone_id.ends_with("_r"):
		return zone_id.trim_suffix("_r") + "_l"
	return zone_id


static func _json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
