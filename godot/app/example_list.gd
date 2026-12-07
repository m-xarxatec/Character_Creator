extends RefCounted
# Paso F39: lista de personajes de ejemplo (archivos .gmolde de res://datos/ejemplos/, que viaja dentro del programa).
# Sin interfaz: el menú «Ejemplos» está en main.gd; abrir uno, en body_actions.gd (open_example).
# Uso: var paths := ExampleList.list()  # rutas ordenadas; ExampleList.title(path) → nombre para el menú

const FOLDER := "res://datos/ejemplos"
const EXTENSION := "gmolde"


## Los .gmolde de la carpeta, ordenados por nombre. Carpeta que falta o vacía: [].
static func list(folder := FOLDER) -> Array[String]:
	var paths: Array[String] = []
	if not DirAccess.dir_exists_absolute(folder):
		return paths
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() == EXTENSION:
			paths.append(folder.path_join(file))
	paths.sort()
	return paths


static func title(path: String) -> String:
	return path.get_file().get_basename()
