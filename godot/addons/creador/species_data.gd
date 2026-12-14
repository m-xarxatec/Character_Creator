class_name SpeciesData
extends RefCounted
## Carga la carpeta de una especie de datos/ (ver datos/FORMATO.md) y monta la malla y el esqueleto.
##
## Uso:
##   var species := SpeciesData.new()
##   if species.load_folder("res://datos/humana"): push_error(species.error)
##   else: add_child(species.scene)
## Comprueba la versión y el sha256 de cada archivo; si algo falla, deja el error y no carga nada.
## Abre el .glb con GLTFDocument (en tiempo de ejecución): vale en el editor y dentro de un juego.
## Personaje nuevo (paso 3.15): el editor carga species.preset_text() con Preset.from_text (presets/anime.json).

const VERSION := 3
const NEW_CHARACTER_PRESET := "presets/anime.json"
const EYES_FILE := "ojos.json"  # opcional (AC.3c): sin él, la especie no tiene capas de ojo
const SKIN_FILE := "piel.png"  # opcional (SH.8): zonas de rubor, labios y pecas; sin él, no hay
const REGIONS_FILE := "regiones.png"  # opcional (PO.2): región del cuerpo, para las pecas por zona
const MAKEUP_FILE := "maquillaje.png"  # opcional (PO.2): máscaras del maquillaje de ojos; SL.3: y brillos de cara (A)
const THICKNESS_FILE := "grosor.png"  # opcional (SL.3): finura de la piel, para la translucidez
const RELIEF_FILE := "relieve.png"  # opcional (M69b): surcos de músculos y de la piel, para el relieve
const FACE_SHADOW_FILE := "cara_sombra.png"  # opcional (D23b): umbrales de la sombra de cara limpia
const PIERCINGS_FILE := "piercings.json"  # opcional (PO.4a): puntos de piercing; sin él, la especie no tiene
const MeshBaker := preload("mesh_baker.gd")  # M21

var error := ""
var folder: String
var manifest: Dictionary
var scene: Node3D
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var joints: Dictionary  ## el diccionario "bones" de articulaciones.json
var sliders: Array[Dictionary]  ## una fila de deslizadores.csv por elemento: {columna: valor}
var eyes: Dictionary  ## ojos.json (vacío si la especie no lo tiene)
var skin_zones: ImageTexture  ## piel.png (null si la especie no lo tiene)
var skin_regions: ImageTexture  ## regiones.png (PO.2; null si no lo tiene)
var skin_makeup: ImageTexture  ## maquillaje.png (PO.2; null si no lo tiene)
var skin_thickness: ImageTexture  ## grosor.png (SL.3; null si no lo tiene)
var skin_relief: ImageTexture  ## relieve.png (M69b; null si no lo tiene)
var face_shadow: ImageTexture  ## cara_sombra.png (D23b; null si no lo tiene)
var piercing_points: Dictionary  ## piercings.json (PO.4a; vacío si no lo tiene; PiercingPoints.read lo comprueba)


## Devuelve el error ("" si todo va bien); también queda en error.
func load_folder(species_folder: String) -> String:
	folder = species_folder
	error = _load()
	if error and scene:
		scene.free()
		scene = null
	return error


func _load() -> String:
	manifest = _read_json(folder.path_join("manifiesto.json"))
	if manifest.is_empty():
		return "No se puede leer manifiesto.json en " + folder
	if manifest.get("version") != float(VERSION):
		return "Versión %s de datos/; se esperaba %d" % [manifest.get("version"), VERSION]
	for file: String in manifest["files"]:
		if FileAccess.get_sha256(folder.path_join(file)) != manifest["files"][file]["sha256"]:
			return "El sha256 de %s no coincide con el manifiesto" % file
	joints = _read_json(folder.path_join("articulaciones.json")).get("bones", {})
	sliders = _read_csv(folder.path_join("deslizadores.csv"))
	eyes = _read_json(folder.path_join(EYES_FILE)) if FileAccess.file_exists(folder.path_join(EYES_FILE)) else {}
	piercing_points = _read_json(folder.path_join(PIERCINGS_FILE)) if FileAccess.file_exists(folder.path_join(PIERCINGS_FILE)) else {}
	skin_zones = _read_png(folder.path_join(SKIN_FILE)) if FileAccess.file_exists(folder.path_join(SKIN_FILE)) else null
	skin_regions = _read_png(folder.path_join(REGIONS_FILE)) if FileAccess.file_exists(folder.path_join(REGIONS_FILE)) else null
	skin_makeup = _read_png(folder.path_join(MAKEUP_FILE)) if FileAccess.file_exists(folder.path_join(MAKEUP_FILE)) else null
	skin_thickness = _read_png(folder.path_join(THICKNESS_FILE)) if FileAccess.file_exists(folder.path_join(THICKNESS_FILE)) else null
	skin_relief = _read_png(folder.path_join(RELIEF_FILE)) if FileAccess.file_exists(folder.path_join(RELIEF_FILE)) else null
	face_shadow = _read_png(folder.path_join(FACE_SHADOW_FILE)) if FileAccess.file_exists(folder.path_join(FACE_SHADOW_FILE)) else null
	return _load_scene(folder.path_join("cuerpo.glb"))


func _load_scene(path: String) -> String:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return "No se puede abrir " + path
	scene = document.generate_scene(state)
	var skeletons := scene.find_children("*", "Skeleton3D", true, false)
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	if skeletons.size() != 1 or meshes.size() != 1:
		return "cuerpo.glb debe tener un esqueleto y una malla"
	skeleton = skeletons[0]
	mesh = meshes[0]
	var node: Node3D = mesh
	while node != scene:  # el núcleo trabaja en un solo espacio: el de articulaciones.json
		if not node.transform.is_equal_approx(Transform3D.IDENTITY):
			return "cuerpo.glb: el nodo %s no está en el origen" % node.name
		node = node.get_parent()
	if mesh.get_parent() != skeleton:
		return "cuerpo.glb: la malla debe colgar del esqueleto"
	mesh.skin = mesh.skin.duplicate()  # Skin propia: el reajuste de un personaje no toca a otro
	var bones: Array = manifest["bones"]["deform"] + manifest["bones"]["sockets"]
	if skeleton.get_bone_count() != bones.size() or bones.any(func(b: String) -> bool: return skeleton.find_bone(b) < 0):
		return "Los huesos de cuerpo.glb no son los del manifiesto"
	var sources := state.get_meshes()  # M21: las formas, en la CPU (leídas del glTF, no de la tarjeta)
	if sources.size() == 1 and mesh.mesh.get_blend_shape_count() > 0:
		MeshBaker.keep_shapes(sources[0].get_mesh(), mesh.mesh)
	return ""


## Un PNG guardado tal cual (importer="keep"), como textura con mipmaps; null si no se puede leer.
func _read_png(path: String) -> ImageTexture:
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Texto de un preset de la especie (ruta dentro de su carpeta; por defecto, el de personaje nuevo).
func preset_text(path := NEW_CHARACTER_PRESET) -> String:
	return FileAccess.get_file_as_string(folder.path_join(path))


static func _read_json(path: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func _read_csv(path: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return rows
	var header := file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == header.size():
			var row := {}
			for i in header.size():
				row[header[i]] = line[i]
			rows.append(row)
	return rows
