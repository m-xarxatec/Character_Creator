class_name Autosave
extends RefCounted
## Paso F7: copia de seguridad automática del personaje (texto de un .gmolde), en su propia carpeta.
## No sabe de la interfaz ni arma el proyecto: recibe el texto ya hecho. Solo escribe dentro de la carpeta dada.
##
## Uso:
##   Autosave.save(Autosave.FOLDER, text)      # escritura segura: temporal y luego renombrar
##   var path := Autosave.pending(folder)      # "" si no hay copia buena que recuperar
##   Autosave.clear(folder)                    # cierre normal: borra la copia y los temporales
## - Solo se guarda UNA copia (la última): las anteriores se sustituyen.
## - Un temporal sin renombrar (el programa murió escribiendo) nunca se ofrece: pending() solo mira la copia final.

const FOLDER := "user://autoguardado"  # Linux: ~/.local/share/godot/app_userdata/<programa>/autoguardado
const FILE := "autoguardado.gmolde"
const TEMP := "autoguardado.gmolde.tmp"
const INTERVAL := 120.0  # s: cada cuánto se mira si hay algo que guardar


## ¿Toca guardar? Solo con cambios sin guardar y si el texto cambió desde la última copia.
static func needs_save(has_changes: bool, text: String, last_text: String) -> bool:
	return has_changes and text != last_text


## Escribe `text` en un temporal y lo renombra a la copia final. Devuelve el error.
static func save(folder: String, text: String) -> Error:
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return made
	var temp := folder.path_join(TEMP)
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return DirAccess.rename_absolute(temp, folder.path_join(FILE))


## La ruta de la copia pendiente, o "" si no hay (o está vacía).
static func pending(folder: String) -> String:
	var path := folder.path_join(FILE)
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).strip_edges() != "":
		return path
	return ""


## Borra la copia y el temporal (solo esos dos nombres, solo en `folder`).
static func clear(folder: String) -> void:
	for name: String in [FILE, TEMP]:
		var path := folder.path_join(name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
