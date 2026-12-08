extends RefCounted
## M11 (D73): una pose del estudio en un archivo JSON propio, sencillo y con versión. Sin interfaz.
##
## Uso:
##   const PoseFile := preload("res://addons/creador/pose_file.gd")
##   var pose := PoseFile.build(skeleton, "humana")       # la pose actual (WorldPose.capture)
##   PoseFile.save(pose, "saludo")                        # → user://poses/saludo.json (OK o un Error)
##   var read := PoseFile.load_file(PoseFile.path_for("saludo"))   # {} si no vale (avisa con push_warning)
##   WorldPose.apply(skeleton, WorldPose.from_data(read["huesos"]))
##   PoseFile.list()                                      # nombres de las poses guardadas, ordenados
##   PoseFile.library("res://datos/poses")                # M12: [{name, path, mine}], las de serie y luego las del usuario
## Formato: {"formato": "gamemolde-pose", "version": 1, "especie": "humana", "huesos": {hueso: [x, y, z, w]},
## "cadera": [0, 0, 0]}. «huesos» son los giros en el mundo respecto a la pose T (WorldPose.to_data): la misma pose vale
## para cualquier cuerpo de la especie. «huesos» y «cadera» son como la «pose» del .gmolde. Una versión mayor que
## VERSION no se abre (como D18). La especie se guarda pero no se comprueba (hoy solo hay una).

const WorldPose := preload("world_pose.gd")

const FORMAT := "gamemolde-pose"
const VERSION := 1
const FOLDER := "user://poses"


static func build(skeleton: Skeleton3D, species: String) -> Dictionary:
	return {"formato": FORMAT, "version": VERSION, "especie": species,
		"huesos": WorldPose.to_data(WorldPose.capture(skeleton)), "cadera": [0, 0, 0]}


static func to_text(pose: Dictionary) -> String:
	return JSON.stringify(pose, "  ", true) + "\n"


## La pose leída, o {} si no es una pose de GameMolde que este programa entienda.
static func from_text(text: String) -> Dictionary:
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or data.get("formato") != FORMAT:
		return {}
	var version: Variant = data.get("version")
	if typeof(version) != TYPE_FLOAT or version != floorf(version) or version < 1 or version > VERSION:
		return {}
	var bones: Variant = data.get("huesos")
	var hips: Variant = data.get("cadera", [0, 0, 0])
	if typeof(bones) != TYPE_DICTIONARY or (not bones.is_empty() and WorldPose.from_data(bones).is_empty()):
		return {}
	if typeof(hips) != TYPE_ARRAY or hips.size() != 3 or not hips.all(func(v: Variant) -> bool: return typeof(v) == TYPE_FLOAT):
		return {}
	return {"formato": FORMAT, "version": int(version), "especie": str(data.get("especie", "")), "huesos": bones,
		"cadera": hips}


## Nombre de archivo seguro: minúsculas, letras sin tilde, números, «_» y «-»; el resto, «_». "" si no queda nada.
static func safe_name(text: String) -> String:
	var name := ""
	for c in text.strip_edges().to_lower().replace(" ", "_"):
		name += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-" else "_"
	return name.trim_prefix("_").trim_suffix("_")


static func path_for(name: String) -> String:
	return FOLDER.path_join(safe_name(name) + ".json")


static func save(pose: Dictionary, name: String) -> Error:
	if safe_name(name).is_empty():
		return ERR_INVALID_PARAMETER
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(path_for(name), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(to_text(pose))
	return OK


static func load_file(path: String) -> Dictionary:
	var pose := from_text(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if pose.is_empty():
		push_warning("No se puede abrir la pose: " + path)
	return pose


static func list(folder := FOLDER) -> PackedStringArray:
	var names := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return names
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "json":
			names.append(file.get_basename())
	names.sort()
	return names


## M12: la biblioteca: las poses de serie (builtin) y las del usuario (FOLDER, mine = true), cada grupo ordenado.
static func library(builtin: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for folder: String in [builtin, FOLDER]:
		for name in list(folder):
			entries.append({"name": name, "path": folder.path_join(name + ".json"), "mine": folder == FOLDER})
	return entries
