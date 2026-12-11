extends RefCounted
## Paso MZ.1 (ruta/pasos/mz_material_por_zona.md §2): biblioteca de materiales. Un material son DATOS: valores de unos
## mismos parámetros (los de «parametros» de materiales.json, con rango y valor por defecto), no un shader. Sin interfaz.
## - De serie: materiales.json, junto a este script (no se editan; con edit_builtin = true, el modo responsable, sí).
## - Propios: user://materiales/<id>.json, en el mismo formato, con un material y «de» (el de serie del que salen).
## - Reglas de crecimiento: un parámetro que falta toma su valor por defecto; un valor fuera de rango se recorta; un
##   campo o parámetro desconocido se ignora con aviso.
## Uso:
##   var library := MaterialLibrary.new()
##   var warnings := library.load_all()
##   var values := library.values("metal")              # {color: Color, brillo_tamano: 0.1, …}
##   var uniforms := MaterialLibrary.to_shader(values)  # para PieceShader.set_zone
##   var id := library.duplicate_material("metal")      # «Metal (mío)», guardado en user://materiales/

const FORMAT := "gamemolde-materiales"
const VERSION := 1
const BUILTIN_PATH := "res://addons/creador/materiales.json"
const USER_DIR := "user://materiales"
const FIELDS := ["formato", "version", "parametros", "materiales"]
const MATERIAL_FIELDS := ["id", "nombre", "valores", "de"]
const DEFAULT := "tela"
const IMPORT_MAX_BYTES := 262144  # PROVISIONAL (M61a): un archivo de materiales sube a 256 KB como mucho
const IMPORT_MAX_MATERIALS := 50  # PROVISIONAL (M61a): materiales por archivo importado
const FUR_LENGTH := 0.02  # PROVISIONAL (MZ.7): metros de pelo con «Largo del pelo» = 1
const FUR_DENSITY_MIN := 150.0  # PROVISIONAL (MZ.7): pelos por metro con «Densidad» = 0
const FUR_DENSITY_MAX := 1000.0  # PROVISIONAL (MZ.7): y con «Densidad» = 1
const TEX_CELL_MIN := 0.003  # PROVISIONAL (M27): metros por celda de la textura con «Tamaño» = 0
const TEX_CELL_MAX := 0.04  # PROVISIONAL (M27): y con «Tamaño» = 1

var parameters := {}  # nombre → {"min", "max", "defecto"} (color: solo "defecto")
var materials := {}  # id → {"id", "nombre", "valores": {…completos}, "de": id de serie o "", "propio": bool}
var order: Array[String] = []  # los de serie primero, luego los propios
var builtin_path := BUILTIN_PATH  # _init: junto a este script (vale también desde pruebas/godot)
var user_dir := USER_DIR
var edit_builtin := false  # modo responsable (--editar-serie): guardar escribe en materiales.json


func _init() -> void:
	builtin_path = (get_script() as Script).resource_path.get_base_dir().path_join("materiales.json")


## Lee los de serie y los propios. Devuelve los avisos.
func load_all() -> Array[String]:
	parameters.clear()
	materials.clear()
	order.clear()
	var warnings: Array[String] = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(builtin_path)) if FileAccess.file_exists(builtin_path) else null
	if typeof(data) != TYPE_DICTIONARY or data.get("formato") != FORMAT:
		warnings.append("materiales de serie: no se pueden leer (%s)" % builtin_path)
		return warnings
	_warn_unknown(data, FIELDS, "materiales de serie", warnings)
	for name: String in data.get("parametros", {}):
		parameters[name] = data["parametros"][name]
	for entry: Variant in data.get("materiales", []):
		_add(entry, false, "materiales de serie", warnings)
	for file: String in (DirAccess.get_files_at(user_dir) if DirAccess.dir_exists_absolute(user_dir) else PackedStringArray()):
		if file.get_extension() != "json":
			continue
		var own: Variant = JSON.parse_string(FileAccess.get_file_as_string(user_dir.path_join(file)))
		if typeof(own) != TYPE_DICTIONARY or own.get("formato") != FORMAT:
			warnings.append("material propio %s: no se puede leer" % file)
			continue
		_warn_unknown(own, FIELDS, file, warnings)
		for entry: Variant in own.get("materiales", []):
			_add(entry, true, file, warnings)
	return warnings


func ids() -> Array[String]:
	return order.duplicate()


func has(id: String) -> bool:
	return materials.has(id)


func is_own(id: String) -> bool:
	return materials.has(id) and materials[id]["propio"]


func material_name(id: String) -> String:
	return materials[id]["nombre"] if materials.has(id) else id


## Los valores completos del material (copia); el de DEFAULT si no está.
func values(id: String) -> Dictionary:
	var material: Dictionary = materials.get(id, materials.get(DEFAULT, {}))
	return (material.get("valores", defaults()) as Dictionary).duplicate()


## Los valores por defecto de todos los parámetros.
func defaults() -> Dictionary:
	var result := {}
	for name: String in parameters:
		result[name] = _value(name, parameters[name].get("defecto"))
	return result


## Valores completos y en rango desde unos parciales (los que faltan, por defecto; los desconocidos, fuera).
func complete(partial: Dictionary) -> Dictionary:
	var result := defaults()
	for name: String in partial:
		if parameters.has(name):
			result[name] = _clamp(name, _value(name, partial[name]))
	return result


## Copia propia de un material: «<nombre> (mío)», guardada. Devuelve el id nuevo, o "" si no se pudo guardar.
func duplicate_material(id: String) -> String:
	if not materials.has(id):
		return ""
	var base: String = materials[id]["de"] if materials[id]["propio"] else id
	var new_id := _free_id(base + "_mio")
	var material := {"id": new_id, "nombre": material_name(id) + " (mío)", "valores": values(id), "de": base, "propio": true}
	materials[new_id] = material
	order.append(new_id)
	return new_id if save(new_id) == OK else ""


## Cambia valores de un material y lo guarda. Uno de serie (sin modo responsable) no se toca: se duplica y se cambia
## la copia. Devuelve el id del material cambiado ("" si no se pudo).
func set_values(id: String, new_values: Dictionary) -> String:
	if not materials.has(id):
		return ""
	var target := id
	if not materials[id]["propio"] and not edit_builtin:
		target = duplicate_material(id)
		if target == "":
			return ""
	materials[target]["valores"] = complete(new_values)
	return target if save(target) == OK else ""


## Guarda un material: el propio en user_dir/<id>.json; uno de serie, solo en modo responsable (todo materiales.json).
func save(id: String) -> Error:
	if not materials.has(id):
		return ERR_DOES_NOT_EXIST
	if not materials[id]["propio"]:
		return _save_builtin() if edit_builtin else ERR_UNAUTHORIZED
	DirAccess.make_dir_recursive_absolute(user_dir)
	var data := {"formato": FORMAT, "version": VERSION, "materiales": [_to_json(materials[id])]}
	var file := FileAccess.open(user_dir.path_join(id + ".json"), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t") + "\n")
	return OK


## Borra un material propio (archivo incluido). Devuelve el de serie del que salía, o "" si no era propio.
func delete_own(id: String) -> String:
	if not is_own(id):
		return ""
	var base: String = materials[id]["de"]
	DirAccess.remove_absolute(user_dir.path_join(id + ".json"))
	materials.erase(id)
	order.erase(id)
	return base if materials.has(base) else DEFAULT


func rename_own(id: String, new_name: String) -> bool:
	if not is_own(id) or new_name.strip_edges() == "":
		return false
	materials[id]["nombre"] = new_name.strip_edges()
	return save(id) == OK


## Los uniforms de una zona (PieceShader.ZONE_KEYS) desde los valores de un material. La exportación (MZ.5) traduce los
## mismos parámetros, nunca el id.
static func to_shader(material_values: Dictionary) -> Dictionary:
	return {"zone_gloss": float(material_values.get("brillo_fuerza", 0.0)),
		"zone_gloss_size": 0.3 * float(material_values.get("brillo_tamano", 0.0)),
		"zone_metal": float(material_values.get("metal", 0.0)), "zone_rim": float(material_values.get("borde", 0.0)),
		"zone_alpha": float(material_values.get("transparencia", 0.0)), "zone_emission": float(material_values.get("emision", 0.0)),
		"zone_soft": 0.4 * float(material_values.get("suavidad", 0.0)),
		# MZ.7: pelaje; sin capas, sin pelo (zone_fur = 0)
		"zone_fur": FUR_LENGTH * float(material_values.get("pelo_largo", 0.0)) if roundi(material_values.get("capas", 0.0)) > 0 else 0.0,
		"zone_fur_density": FUR_DENSITY_MIN + (FUR_DENSITY_MAX - FUR_DENSITY_MIN) * float(material_values.get("pelo_densidad", 0.0)),
		"zone_fur_layers": float(roundi(material_values.get("capas", 0.0))),
		# M27: textura (MaterialPattern.KINDS); sin textura, fuerza 0
		"zone_tex": float(roundi(material_values.get("textura", 0.0))),
		"zone_tex_strength": float(material_values.get("textura_fuerza", 0.0)) if roundi(material_values.get("textura", 0.0)) > 0 else 0.0,
		"zone_tex_cell": TEX_CELL_MIN + (TEX_CELL_MAX - TEX_CELL_MIN) * float(material_values.get("textura_tamano", 0.0))}


## ¿Necesita la superficie transparente (MZ.2)?
static func is_transparent(material_values: Dictionary) -> bool:
	return float(material_values.get("transparencia", 0.0)) > 0.0


## MZ.4: un material propio como va en el .gmolde (valores completos), para que se vea igual en otro ordenador.
func to_project(id: String) -> Dictionary:
	return _to_json(materials[id]) if materials.has(id) else {}


## MZ.4: añade (y guarda) un material propio que trae un proyecto. Si ya hay uno con ese id, se queda el de aquí.
## Devuelve los avisos.
func add_from_project(entry: Variant) -> Array[String]:
	var warnings: Array[String] = []
	if typeof(entry) == TYPE_DICTIONARY and materials.has(str(entry.get("id", ""))):
		return warnings
	var before := order.size()
	_add(entry, true, "el proyecto", warnings)
	if order.size() > before and save(order[-1]) != OK:
		warnings.append("no se pudo guardar el material «%s» del proyecto" % order[-1])
	return warnings


## M61a: importa los materiales de un `.json` (el mismo formato que guarda «Guardar»: user://materiales/<id>.json) como
## propios y los guarda. Un id que ya existe o con caracteres raros se cambia por uno libre (nunca pisa nada).
## Devuelve {"ids": [los nuevos], "warnings": [avisos]}.
func import_file(path: String) -> Dictionary:
	var result := {"ids": [], "warnings": [] as Array[String]}
	var warnings: Array[String] = result["warnings"]
	if not FileAccess.file_exists(path) or FileAccess.get_size(path) > IMPORT_MAX_BYTES:
		warnings.append("%s: no existe o es demasiado grande" % path.get_file())
		return result
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or data.get("formato") != FORMAT or typeof(data.get("materiales")) != TYPE_ARRAY:
		warnings.append("%s: no es un archivo de materiales de GameMolde" % path.get_file())
		return result
	_warn_unknown(data, FIELDS, path.get_file(), warnings)
	for entry: Variant in data["materiales"]:
		if result["ids"].size() >= IMPORT_MAX_MATERIALS:
			warnings.append("%s: se importan solo los %d primeros" % [path.get_file(), IMPORT_MAX_MATERIALS])
			break
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("id")) != TYPE_STRING or entry["id"] == "":
			warnings.append("%s: un material sin id" % path.get_file())
			continue
		var fixed: Dictionary = entry.duplicate()
		fixed["id"] = _free_id(_safe_id(entry["id"]))
		var before := order.size()
		_add(fixed, true, path.get_file(), warnings)
		if order.size() > before:
			if save(order[-1]) == OK:
				result["ids"].append(order[-1])
			else:
				warnings.append("no se pudo guardar el material «%s»" % order[-1])
	return result


## El id va en el nombre de un archivo: solo letras minúsculas, cifras y «_».
static func _safe_id(raw: String) -> String:
	var out := ""
	for ch in raw.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" else "_"
	return out.left(40)


func _add(entry: Variant, own: bool, source: String, warnings: Array[String]) -> void:
	if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("id")) != TYPE_STRING or entry["id"] == "":
		warnings.append("%s: un material sin id" % source)
		return
	var id: String = entry["id"]
	if materials.has(id):
		warnings.append("%s: el material «%s» ya existe" % [source, id])
		return
	_warn_unknown(entry, MATERIAL_FIELDS, "%s/%s" % [source, id], warnings)
	var partial: Dictionary = entry.get("valores", {}) if typeof(entry.get("valores")) == TYPE_DICTIONARY else {}
	for name: String in partial:
		if not parameters.has(name):
			warnings.append("%s/%s: parámetro desconocido «%s» (se ignora)" % [source, id, name])
	materials[id] = {"id": id, "nombre": str(entry.get("nombre", id)), "valores": complete(partial),
		"de": str(entry.get("de", "")) if own else "", "propio": own}
	order.append(id)


func _save_builtin() -> Error:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(builtin_path))
	var list := []
	for id: String in order:
		if not materials[id]["propio"]:
			var entry := _to_json(materials[id])
			entry.erase("de")
			list.append(entry)
	data["materiales"] = list
	var file := FileAccess.open(builtin_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t", false) + "\n")
	return OK


func _to_json(material: Dictionary) -> Dictionary:
	var stored := {}
	for name: String in material["valores"]:
		var value: Variant = material["valores"][name]
		stored[name] = [snappedf(value.r, 0.001), snappedf(value.g, 0.001), snappedf(value.b, 0.001)] if value is Color else snappedf(value, 0.001)
	return {"id": material["id"], "nombre": material["nombre"], "valores": stored, "de": material["de"]}


func _value(name: String, raw: Variant) -> Variant:
	if name == "color":
		if raw is Color:
			return raw
		if raw is Array and raw.size() >= 3:
			return Color(float(raw[0]), float(raw[1]), float(raw[2]))
		return Color(0.8, 0.8, 0.8)
	return float(raw) if typeof(raw) in [TYPE_FLOAT, TYPE_INT] else float(parameters[name].get("defecto", 0.0))


func _clamp(name: String, value: Variant) -> Variant:
	if value is Color or not parameters[name].has("min"):
		return value
	return clampf(value, float(parameters[name]["min"]), float(parameters[name]["max"]))


func _free_id(base: String) -> String:
	var id := base
	var n := 2
	while materials.has(id):
		id = "%s_%d" % [base, n]
		n += 1
	return id


static func _warn_unknown(data: Dictionary, known: Array, source: String, warnings: Array[String]) -> void:
	for key: String in data:
		if not key in known:
			warnings.append("%s: campo desconocido «%s» (se ignora)" % [source, key])
