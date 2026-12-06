class_name CharacterCode
extends RefCounted
## Paso F8: «código de personaje»: un texto corto para compartir un personaje sin archivos. Núcleo: no sabe de la interfaz.
## No tiene lista de campos: parte del proyecto .gmolde (ProjectIO.build) y solo le quita lo que NO es el personaje
## (EXCLUDED y EXCLUDED_CHARACTER). Todo lo demás, también lo que se añada al .gmolde más adelante, viaja solo.
##
## Formato: «GM1:» + base64 seguro para URL (sin «=») de [texto del proyecto, comprimido con DEFLATE].
## El prefijo lleva la versión del código; la del proyecto va dentro (ProjectFile la migra o la rechaza al leer).
## Uso:
##   var code := CharacterCode.encode(project)       # project: lo que da ProjectIO.build
##   var loaded := CharacterCode.decode(code)        # {error, proyecto, avisos}: como ProjectFile.from_text
## Las piezas de packs van por identificador (pack, pieza, sha256), no la malla: si falta alguna, el que aplica
## el proyecto (ProjectIO.wear_pieces) pone el resto y avisa.

const ProjectFile := preload("project_file.gd")
const PREFIX := "GM"  # «GM» + versión + «:»
const VERSION := 1
const MAX_CODE := 400 * 1024  # PROVISIONAL: caracteres de un código; un personaje típico mide unos pocos miles
const MAX_RAW := 1024 * 1024  # PROVISIONAL: bytes ya descomprimidos (protege de bombas de compresión)
## Del proyecto: no son el personaje (miniatura, escena con luces y cámaras, nombre y versión del programa).
const EXCLUDED := ["miniatura", "escena", "programa", "nombre"]
## Del personaje: pose y colocación en la escena (el personaje es solo lo que lo define).
const EXCLUDED_CHARACTER := ["pose", "posicion", "giro_y"]


static func _head() -> String:
	return "%s%d:" % [PREFIX, VERSION]


## El código del primer personaje del proyecto (y los materiales propios que usa).
static func encode(project: Dictionary) -> String:
	var data := project.duplicate(true)
	for key: String in EXCLUDED:
		data.erase(key)
	data["personajes"] = [data["personajes"][0]]
	for key: String in EXCLUDED_CHARACTER:
		data["personajes"][0].erase(key)
	var raw := ProjectFile.to_text(data).to_utf8_buffer()
	var packed := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	return _head() + packed.replace("+", "-").replace("/", "_").replace("=", "")


## {error, proyecto, avisos}. Con error, no hay proyecto y no se ha cambiado nada.
static func decode(code: String) -> Dictionary:
	code = code.strip_edges()
	if not code.begins_with(PREFIX):
		return _fail("esto no es un código de personaje (debe empezar por «%s»)" % _head())
	var colon := code.find(":")
	var version := code.substr(PREFIX.length(), colon - PREFIX.length()) if colon > 0 else ""
	if not version.is_valid_int():
		return _fail("esto no es un código de personaje (debe empezar por «%s»)" % _head())
	if int(version) > VERSION:
		return _fail("este código es de una versión más nueva (%d); actualiza el programa (lee hasta la %d)" % [int(version), VERSION])
	if int(version) < 1:
		return _fail("versión de código no válida")
	var body := code.substr(colon + 1)
	if body.length() > MAX_CODE:
		return _fail("el código es demasiado largo")
	if body == "" or not _is_base64_url(body):
		return _fail("el código está incompleto o tiene caracteres que no son suyos")
	var packed := Marshalls.base64_to_raw(body.replace("-", "+").replace("_", "/") + "===".substr(0, (4 - body.length() % 4) % 4))
	var raw := packed.decompress_dynamic(MAX_RAW, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return _fail("el código está roto o es demasiado grande")
	var loaded := ProjectFile.from_text(raw.get_string_from_utf8())
	if loaded["error"] != "":
		loaded["error"] = "el código no es válido: " + loaded["error"]
	return loaded


static func _is_base64_url(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 95
		if not ok:
			return false
	return text.length() % 4 != 1


static func _fail(message: String) -> Dictionary:
	return {"error": message, "proyecto": {}, "avisos": [] as Array[String]}
