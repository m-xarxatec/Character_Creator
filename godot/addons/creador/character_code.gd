class_name CharacterCode
extends RefCounted
## Paso F8: «código de personaje»: un texto corto para compartir un personaje sin archivos. Núcleo: no sabe de la interfaz.
## No tiene lista de campos: parte del proyecto .gmolde (ProjectIO.build) y solo le quita lo que NO es el personaje
## (EXCLUDED y EXCLUDED_CHARACTER). Todo lo demás, también lo que se añada al .gmolde más adelante, viaja solo.
##
## Formato actual «GM2:» (M64a): base64 seguro para URL (sin «=») de [JSON compacto de SOLO lo que cambia respecto al
## personaje por defecto congelado (CharacterDefault), números a 3 decimales (error máx. 0,0005), DEFLATE]. No acorta
## el sha256 de las piezas y no es binario. «GM1:» (texto completo del proyecto + DEFLATE) se sigue leyendo.
## El prefijo lleva la versión del código; la del proyecto va dentro (ProjectFile la migra o la rechaza al leer).
## Uso:
##   var code := CharacterCode.encode(project)       # project: lo que da ProjectIO.build
##   var loaded := CharacterCode.decode(code)        # {error, proyecto, avisos}: como ProjectFile.from_text
## Las piezas de packs van por identificador (pack, pieza, sha256), no la malla: si falta alguna, el que aplica
## el proyecto (ProjectIO.wear_pieces) pone el resto y avisa.

const ProjectFile := preload("project_file.gd")
const Default := preload("character_default.gd")
const PREFIX := "GM"  # «GM» + versión + «:»
const VERSION := 2
const DECIMALS := 0.001  # GM2: error máximo 0,0005
const MAX_CODE := 400 * 1024  # PROVISIONAL: caracteres de un código; un personaje típico mide unos pocos miles
const MAX_RAW := 1024 * 1024  # PROVISIONAL: bytes ya descomprimidos (protege de bombas de compresión)
## Del proyecto: no son el personaje (miniatura, escena con luces y cámaras, nombre y versión del programa).
const EXCLUDED := ["miniatura", "escena", "programa", "nombre"]
## Del personaje: pose y colocación en la escena (el personaje es solo lo que lo define).
const EXCLUDED_CHARACTER := ["pose", "posicion", "giro_y"]


static func _head() -> String:
	return "%s%d:" % [PREFIX, VERSION]


## El proyecto sin lo que no es el personaje; «personajes» pasa a «personaje» (el primero), para comparar por campos.
static func _stripped(project: Dictionary) -> Dictionary:
	var data := project.duplicate(true)
	for key: String in EXCLUDED:
		data.erase(key)
	data["personaje"] = data["personajes"][0]
	data.erase("personajes")
	for key: String in EXCLUDED_CHARACTER:
		data["personaje"].erase(key)
	return data


## El código del primer personaje del proyecto (y los materiales propios que usa).
static func encode(project: Dictionary) -> String:
	var delta := _diff(_round(_stripped(project)), _round(JSON.parse_string(Default.GM2_JSON)))
	var raw := JSON.stringify(delta, "", true).to_utf8_buffer()
	return _head() + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)).replace("+", "-").replace("/", "_").replace("=", "")


## Números a 3 decimales (los enteros siguen siendo enteros).
static func _round(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var number := snappedf(value, DECIMALS)
			return int(number) if number == floorf(number) and absf(number) < 1e15 else number
		TYPE_DICTIONARY:
			var copy := {}
			for key: Variant in value:
				copy[key] = _round(value[key])
			return copy
		TYPE_ARRAY:
			return value.map(_round)
	return value


## Solo lo que `a` tiene distinto de `b`: los diccionarios por campo (lo que falta en `a` va como null); el resto, entero.
static func _diff(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in a:
		if not b.has(key):
			out[key] = a[key]
		elif typeof(a[key]) == TYPE_DICTIONARY and typeof(b[key]) == TYPE_DICTIONARY:
			var inner := _diff(a[key], b[key])
			if not inner.is_empty():
				out[key] = inner
		elif a[key] != b[key]:
			out[key] = a[key]
	for key: Variant in b:
		if not a.has(key):
			out[key] = null
	return out


## Lo contrario de _diff: pone los cambios sobre el personaje por defecto (null = quitar el campo).
static func _apply(base: Dictionary, delta: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for key: Variant in delta:
		if delta[key] == null:
			out.erase(key)
		elif typeof(delta[key]) == TYPE_DICTIONARY and typeof(out.get(key)) == TYPE_DICTIONARY:
			out[key] = _apply(out[key], delta[key])
		else:
			out[key] = delta[key]
	return out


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
	var text := raw.get_string_from_utf8()
	if int(version) >= 2:
		var delta: Variant = JSON.parse_string(text)
		if typeof(delta) != TYPE_DICTIONARY:
			return _fail("el código no es válido: no es un personaje")
		var data := _apply(JSON.parse_string(Default.GM2_JSON), delta)
		if typeof(data.get("personaje")) != TYPE_DICTIONARY:
			return _fail("el código no es válido: no es un personaje")
		data["personajes"] = [data["personaje"]]
		data.erase("personaje")
		text = ProjectFile.to_text(data)
	var loaded := ProjectFile.from_text(text)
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
