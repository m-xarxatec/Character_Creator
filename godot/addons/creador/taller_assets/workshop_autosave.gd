extends RefCounted
## F47: copia automática de las piezas del Taller sin guardar, junto a la del personaje (F7), en archivos aparte.
## Sin interfaz: recibe estados ya hechos y devuelve datos. Solo escribe dentro de la carpeta dada.
##
## Uso:
##   var text := WorkshopAutosave.encode(receta_espada_o_vacia, imagen_o_vacia)   # imagen: {valores, ajustes, contorno, origen}
##   WorkshopAutosave.save(folder, text, png_bytes)   # el PNG solo si cambió (pesa más que el texto); vacío = no tocarlo
##   var data := WorkshopAutosave.pending(folder)     # {} si no hay; si hay: {espada?, imagen?, ruta_png}
##   WorkshopAutosave.clear(folder)                   # al guardar, descartar o cerrar con normalidad
## - Escritura segura: temporal y luego renombrar. El PNG se escribe antes que el texto que lo cita.
## - Un temporal sin renombrar (el programa murió escribiendo) nunca se ofrece.

const FILE := "autoguardado_taller.json"
const IMAGE_FILE := "autoguardado_taller.png"
const FORMAT := "gamemolde-taller-autoguardado"


static func encode(sword: Dictionary, image: Dictionary) -> String:
	var doc := {"formato": FORMAT, "version": 1}
	if not sword.is_empty():
		doc.espada = sword
	if not image.is_empty():
		var copy := image.duplicate()
		var flat: Array = []
		for point: Vector2 in image.contorno:
			flat.append_array([point.x, point.y])
		copy.contorno = flat
		doc.imagen = copy
	return JSON.stringify(doc)


## Escribe el texto (y el PNG si se da). Devuelve el error.
static func save(folder: String, text: String, png := PackedByteArray()) -> Error:
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return made
	if not png.is_empty():
		var png_error := _write(folder.path_join(IMAGE_FILE), png)
		if png_error != OK:
			return png_error
	return _write(folder.path_join(FILE), text.to_utf8_buffer())


## Lo recuperable, o {} si no hay copia buena. Un contorno o una receta mal formados se descartan.
static func pending(folder: String) -> Dictionary:
	var path := folder.path_join(FILE)
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var doc: Variant = parser.data
	if typeof(doc) != TYPE_DICTIONARY or doc.get("formato", "") != FORMAT or doc.get("version", 0) != 1:
		return {}
	var found := {}
	if typeof(doc.get("espada")) == TYPE_DICTIONARY:
		found.espada = doc.espada
	var image: Variant = doc.get("imagen")
	if typeof(image) == TYPE_DICTIONARY and _image_ok(image):
		var points := PackedVector2Array()
		for i in range(0, image.contorno.size() - 1, 2):
			points.append(Vector2(image.contorno[i], image.contorno[i + 1]))
		image.contorno = points
		found.imagen = image
	if found.is_empty():
		return {}
	found.ruta_png = folder.path_join(IMAGE_FILE) if FileAccess.file_exists(folder.path_join(IMAGE_FILE)) else ""
	return found


## Borra la copia, el PNG y los temporales (solo esos nombres, solo en `folder`).
static func clear(folder: String) -> void:
	for name: String in [FILE, IMAGE_FILE, FILE + ".tmp", IMAGE_FILE + ".tmp"]:
		var path := folder.path_join(name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _image_ok(image: Dictionary) -> bool:
	var contour: Variant = image.get("contorno")
	var values: Variant = image.get("valores")
	return typeof(contour) == TYPE_ARRAY and contour.size() >= 6 and contour.size() % 2 == 0 \
		and typeof(values) == TYPE_DICTIONARY and values.has("parametros") and values.has("colores") \
		and typeof(image.get("ajustes")) == TYPE_DICTIONARY and typeof(image.get("origen")) == TYPE_DICTIONARY \
		and image.origen.has("archivo") and image.origen.has("sha256")


static func _write(path: String, bytes: PackedByteArray) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.close()
	return DirAccess.rename_absolute(temp, path)
