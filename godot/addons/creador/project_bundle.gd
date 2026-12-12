extends RefCounted
## M59 (ruta/pasos/M59_proyecto_con_piezas.md): un .gmolde con piezas importadas es un ZIP con «proyecto.gmolde» (el
## texto de siempre) y «packs/propia_<12 hex>/<archivo>». Sin piezas importadas, el .gmolde sigue siendo solo el texto.
## Sin interfaz. No decide qué packs van ni dónde están los del usuario: se lo dice quien lo usa (ProjectIO).
## Uso:
##   if ProjectBundle.is_bundle(path): …
##   var error := ProjectBundle.write(path, text, ["user://packs/propia_0123456789ab"])   # "" si fue bien
##   var r := ProjectBundle.read(path)        # {error, texto, packs: {id: {archivo: bytes}}}; todo en memoria
##   var e := ProjectBundle.extract(r["packs"], "user://packs")   # {nuevos: [id], avisos}; los que ya están, se dejan
##   var text := ProjectBundle.read_text(path)   # el texto, sea ZIP o no ("" si no se puede)
## - Una ruta que no sea esas dos rechaza el archivo entero (nada de «../» ni de otros packs).
## - Cada pack trae pack.json con su «id» igual a la carpeta y licencia «propia»; luego lo valida PackLibrary al leerlo.

const PackLibrary := preload("pack_library.gd")
const ProjectFile := preload("project_file.gd")
const PROJECT_ENTRY := "proyecto.gmolde"
const PACKS_DIR := "packs/"
const SIGNATURE := [0x50, 0x4b, 0x03, 0x04]  # «PK\x03\x04», el principio de un ZIP
const MAX_FILES := 256  # PROVISIONAL (M59): entradas del ZIP
const MAX_BYTES := 512 * 1024 * 1024  # PROVISIONAL (M59): bytes leídos en total
const OWN_LICENSE := "propia"


## ¿Empieza el archivo como un ZIP?
static func is_bundle(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() >= SIGNATURE.size() and Array(file.get_buffer(SIGNATURE.size())) == SIGNATURE


## Escribe el ZIP: el texto y los archivos de cada carpeta de pack (sin subcarpetas). Devuelve "" o el error.
static func write(path: String, text: String, folders: Array) -> String:
	var packer := ZIPPacker.new()
	if packer.open(path) != OK:
		return "no se puede escribir el archivo"
	var error := _put(packer, PROJECT_ENTRY, text.to_utf8_buffer())
	for folder: String in folders:
		for file_name: String in DirAccess.get_files_at(folder):
			if error == "":
				error = _put(packer, PACKS_DIR + folder.get_file() + "/" + file_name,
					FileAccess.get_file_as_bytes(folder.path_join(file_name)))
	packer.close()
	if error != "":
		DirAccess.remove_absolute(path)
	return error


## Lee y comprueba el ZIP entero en memoria, sin escribir nada. {error, texto, packs: {id: {archivo: bytes}}}.
static func read(path: String) -> Dictionary:
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return _failed("el archivo está roto (no es un ZIP válido)")
	var result := _read_entries(reader)
	reader.close()
	if result["error"] == "":
		result["error"] = _check_packs(result["packs"])
	return result


## Copia a root los packs que no estén ya. {nuevos: [id], avisos}.
static func extract(packs: Dictionary, root: String) -> Dictionary:
	var added: Array[String] = []
	var warnings: Array[String] = []
	for id: String in packs:
		var folder := root.path_join(id)
		if DirAccess.dir_exists_absolute(folder):
			continue
		if _write_pack(folder, packs[id]):
			added.append(id)
		else:
			warnings.append("no se pudo copiar la pieza importada %s a %s" % [id, root])
	return {"nuevos": added, "avisos": warnings}


## El texto del proyecto, sea ZIP o texto suelto ("" si no se puede leer). Solo lee esa entrada.
static func read_text(path: String) -> String:
	if not is_bundle(path):
		return FileAccess.get_file_as_string(path)
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return ""
	var text := ""
	if reader.file_exists(PROJECT_ENTRY):
		text = reader.read_file(PROJECT_ENTRY).get_string_from_utf8()
	reader.close()
	return text


static func _put(packer: ZIPPacker, entry: String, bytes: PackedByteArray) -> String:
	if packer.start_file(entry) != OK or packer.write_file(bytes) != OK or packer.close_file() != OK:
		return "no se pudo escribir %s en el archivo" % entry
	return ""


static func _read_entries(reader: ZIPReader) -> Dictionary:
	var files := reader.get_files()
	if files.size() > MAX_FILES:
		return _failed("tiene demasiados archivos (%d; máximo %d)" % [files.size(), MAX_FILES])
	var file_rule := RegEx.create_from_string("^packs/(%s[0-9a-f]{12})/([a-z0-9_-][a-z0-9_.-]*)$" % PackLibrary.OWN_PREFIX)
	var folder_rule := RegEx.create_from_string("^packs/(%s[0-9a-f]{12}/)?$" % PackLibrary.OWN_PREFIX)
	var text: Variant = null
	var packs := {}
	var total := 0
	for entry: String in files:
		if folder_rule.search(entry) != null:
			continue
		var found := file_rule.search(entry)
		if entry != PROJECT_ENTRY and found == null:
			return _failed("tiene una ruta no permitida: «%s»" % entry)
		var bytes := reader.read_file(entry)
		total += bytes.size()
		if total > MAX_BYTES:
			return _failed("ocupa demasiado (máximo %d MiB)" % (MAX_BYTES / 1024 / 1024))
		if found == null:
			if bytes.size() > ProjectFile.MAX_TEXT:
				return _failed("el proyecto de dentro es demasiado grande")
			text = bytes.get_string_from_utf8()
		else:
			if not packs.has(found.get_string(1)):
				packs[found.get_string(1)] = {}
			packs[found.get_string(1)][found.get_string(2)] = bytes
	if text == null:
		return _failed("no lleva %s" % PROJECT_ENTRY)
	return {"error": "", "texto": text, "packs": packs}


## Cada pack, con pack.json de su misma carpeta y licencia «propia».
static func _check_packs(packs: Dictionary) -> String:
	for id: String in packs:
		var card: Variant = JSON.parse_string(packs[id].get("pack.json", PackedByteArray()).get_string_from_utf8())
		if typeof(card) != TYPE_DICTIONARY or card.get("id") != id or card.get("licencia") != OWN_LICENSE:
			return "la pieza importada %s no trae un pack.json válido" % id
	return ""


static func _write_pack(folder: String, files: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	for file_name: String in files:
		var file := FileAccess.open(folder.path_join(file_name), FileAccess.WRITE)
		if file == null or not file.store_buffer(files[file_name]):
			if file != null:
				file.close()
			for written: String in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder.path_join(written))
			DirAccess.remove_absolute(folder)
			return false
		file.close()
	return true


static func _failed(error: String) -> Dictionary:
	return {"error": error, "texto": "", "packs": {}}
