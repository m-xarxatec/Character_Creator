extends RefCounted
# Paso 10.2: guardar y abrir el personaje de la vista como proyecto .gmolde (addons/creador/project_file.gd), con una
# miniatura de la vista. Lo que el proyecto traiga y el editor aún no usa (piezas, pose, escena, otros personajes,
# campos desconocidos) se conserva al volver a guardar. Sin interfaz: los botones están en body_actions.gd.
# Uso:
#   var project := ProjectIO.build(path, body_view, editor.values, last_project)  # last_project: el abierto, o {}
#   var error := ProjectIO.write(path, project)
#   var loaded := ProjectIO.read(path, body_view)  # {error, proyecto, preset (como Preset.from_dict), avisos}
#   var icon := ProjectIO.thumbnail(path)          # Texture2D o null (para «Recientes»)
#   var warnings := ProjectIO.wear_pieces(body_view, project["personajes"][0]["piezas"], project.get("materiales", []))
#   var places := ProjectIO.moved_places(body_view)  # paso 13.1b: para saber si hay cambios sin guardar
# Paso AB.13: el bloque «piezas» guarda las piezas puestas (pack, pieza, sha256, ranura y color); las que este programa
# no tiene se conservan tal cual. Paso 13.3e: también las que tiene pero no se pudieron poner (archivo roto o cambiado).
# Paso 13.3g: y las ocultas de la biblioteca (con su propio aviso).
# Paso MZ.4: cada pieza con zonas guarda las suyas (código, material y color) y el proyecto lleva completos los
# materiales propios que usan («materiales»): al abrirlo en otro ordenador, los que falten se añaden a su biblioteca.
# M15: los largos de una prenda (manga, pernera, falda; 0–1) van en "parametros": {"largos": {…}}, solo los < 1
# (sin ninguno, "parametros": {} como antes). Sin formato nuevo: "parametros" ya era un objeto libre.
# M16: undo_state y wear_state son las piezas para Deshacer (BodyEditor.watch, en main.gd).

const ProjectFile := preload("../addons/creador/project_file.gd")
const Preset := preload("../addons/creador/preset.gd")
const PresetFile := preload("preset_file.gd")
const BodyMaterial := preload("../addons/creador/body_material.gd")
const PackLibrary := preload("../addons/creador/pack_library.gd")
const RigidPiece := preload("../addons/creador/rigid_piece.gd")
const EXTENSION := "gmolde"
const THUMB := 256  # px de la miniatura: cuadrada, con fondo transparente (la vista lo tiene)
const FOLDER := "user://proyectos"  # carpeta por defecto de Guardar y Abrir
const TURN_MIN := 0.001  # (13.1c): un giro (cuaternión) más corto que esto no es un giro


static func is_project(path: String) -> bool:
	return path.get_extension().to_lower() == EXTENSION


## Carpeta por defecto como ruta del sistema (la crea si falta).
static func default_folder() -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	return ProjectSettings.globalize_path(FOLDER)


## El proyecto que se guardaría: el último (o uno nuevo) con el personaje de la vista y una miniatura nueva.
static func build(path: String, view: SubViewportContainer, values: Dictionary, last_project: Dictionary) -> Dictionary:
	var title := path.get_file().get_basename()
	var preset := PresetFile.to_dict(title, view, values)
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	var project: Dictionary
	if last_project.is_empty():
		project = ProjectFile.new_project(title, preset, version)
	else:
		project = last_project.duplicate(true)
		project["personajes"][0]["preset"] = preset
	project["programa"] = version
	project["nombre"] = title
	var unbuilt: Array = view.get_meta("unbuilt_pieces", [])  # paso 13.3e: las deja wear_pieces
	var kept: Array = project["personajes"][0]["piezas"].filter(func(piece: Dictionary) -> bool:
		var key := String(piece["pack"]).path_join(piece["pieza"])
		return view.library == null or view.library.piece(piece["pack"], piece["pieza"]).is_empty() \
				or ((view.library.is_hidden(piece["pack"], piece["pieza"]) or key in unbuilt) and not view.is_on(key)))
	project["personajes"][0]["piezas"] = worn_pieces(view) + kept
	project.erase("materiales")  # MZ.4: solo los propios en uso
	if view.materials != null:
		var used: Array = view.own_materials_used().map(func(id: String) -> Dictionary: return view.materials.to_project(id))
		if not used.is_empty():
			project["materiales"] = used
	project["miniatura"] = _capture(view)
	return project


static func write(path: String, project: Dictionary) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(ProjectFile.to_text(project) + "\n")
	file.close()
	return OK


## {error, proyecto, preset, avisos}. El editor enseña el primer personaje; lo demás sale en los avisos.
static func read(path: String, view: SubViewportContainer) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "no existe el archivo"}
	return prepare(ProjectFile.from_text(FileAccess.get_file_as_string(path)), view)


## Paso F8: lo de `read` sobre un proyecto ya leído (de un archivo o de un código de personaje).
static func prepare(loaded: Dictionary, view: SubViewportContainer) -> Dictionary:
	if loaded["error"] != "":
		return loaded
	var project: Dictionary = loaded["proyecto"]
	var character: Dictionary = project["personajes"][0]
	var preset := Preset.from_dict(character["preset"], view.SPECIES, view.species.sliders)
	if preset["error"] != "":
		return {"error": "el personaje: " + preset["error"]}
	var warnings: Array[String] = loaded["avisos"].duplicate()
	for key: String in preset["desconocidas"]:
		warnings.append("el personaje tiene un ajuste que este programa no conoce: '%s' (se ignora)" % key)
	if project["personajes"].size() > 1:
		warnings.append("el editor enseña solo el primer personaje; los otros %d se conservan" % (project["personajes"].size() - 1))
	return {"error": "", "proyecto": project, "preset": preset, "avisos": warnings}


## Paso AB.13: las piezas puestas en la vista, como el bloque «piezas» del proyecto. Las que siguen al cuerpo van con
## hueso Root; los accesorios (paso 13.1c), con su hueso y su colocación respecto a él. Paso 13.3e: una pieza importada
## con los colores de sus partes (own_colors) va sin colores, para que al abrir no se pinte toda de uno.
static func worn_pieces(view: SubViewportContainer) -> Array:
	var worn := []
	for key: String in view.pieces.keys() + view.accessories.keys():
		var card: Dictionary = view.library.piece(key.get_base_dir(), key.get_file())
		var color: Color = view.piece_color(key)
		var holder: BoneAttachment3D = view.accessories.get(key)
		var own: bool = holder != null and holder.has_meta("own_colors")
		worn.append({"pack": key.get_base_dir(), "pieza": key.get_file(), "sha256": card.get("sha256", ""),
			"ranura": card.get("ranura", ""), "hueso": "Root" if holder == null else String(holder.bone_name),
			"transform": ProjectFile.NO_TRANSFORM.duplicate() if holder == null
				else RigidPiece.to_array(RigidPiece.get_place(holder)),
			"colores": {} if own else {"principal": [color.r, color.g, color.b]}, "parametros": _worn_lengths(view, key)})
		if card.has("zonas") and view.piece_zones.has(key):  # MZ.4
			worn[-1]["zonas"] = worn_zones(view.zones_of(key))
	return worn


## M15: {"largos": {largo: valor}} con los largos acortados de la pieza; {} si no tiene ninguno.
static func _worn_lengths(view: SubViewportContainer, key: String) -> Dictionary:
	var short := {}
	var lengths: Dictionary = view.lengths_of(key)
	for kind: String in lengths:
		if lengths[kind] < 1.0:
			short[kind] = lengths[kind]
	return {} if short.is_empty() else {"largos": short}


## MZ.4: las zonas de una pieza (código → {nombre, material, color}) como van en el proyecto, por código.
static func worn_zones(zones: Dictionary) -> Array:
	var codes := zones.keys()
	codes.sort()
	var list := []
	for code: int in codes:
		var color: Color = zones[code]["color"]
		list.append({"codigo": [code & 1, (code >> 1) & 1, (code >> 2) & 1], "material": zones[code]["material"],
			"color": [color.r, color.g, color.b]})
	return list


## Paso AB.13: quita las piezas de la vista y pone las del proyecto, con su color y, en los accesorios, su hueso y
## colocación (13.1c; con «Root», el anclaje de serie). Devuelve avisos de las piezas o huesos que faltan y de las
## colocaciones no válidas (la pieza se queda en su anclaje de serie).
static func wear_pieces(view: SubViewportContainer, pieces: Array, project_materials: Array = []) -> Array[String]:
	for key: String in view.pieces.keys() + view.accessories.keys():
		view.set_piece(key.get_base_dir(), key.get_file(), false)
	var warnings: Array[String] = []
	for entry: Variant in project_materials:  # MZ.4: los propios que este ordenador no tiene
		warnings.append_array(view.materials.add_from_project(entry))
	var unbuilt: Array[String] = []
	view.set_meta("unbuilt_pieces", unbuilt)
	for piece: Dictionary in pieces:
		if not view.set_piece(piece["pack"], piece["pieza"], true):
			unbuilt.append(String(piece["pack"]).path_join(piece["pieza"]))
			var text := "falta la pieza %s del pack %s (se conserva en el archivo)"
			if view.library.is_hidden(piece["pack"], piece["pieza"]) \
					and not view.library.piece(piece["pack"], piece["pieza"]).is_empty():  # paso 13.3g
				text = "la pieza %s del pack %s está oculta: se recupera con «Restaurar» (se conserva en el archivo)"
			warnings.append(text % [piece["pieza"], piece["pack"]])
			continue
		warnings.append_array(_dress(view, piece))
	return warnings


## A una pieza recién puesta: su color, sus zonas, sus largos y, en un accesorio, su hueso y colocación. Avisos.
static func _dress(view: SubViewportContainer, piece: Dictionary) -> Array[String]:
	var key := String(piece["pack"]).path_join(piece["pieza"])
	var color: Variant = piece["colores"].get("principal")
	if color is Array and color.size() == 3:
		view.set_piece_color(key, PackLibrary.to_color(color))
	var warnings := _wear_zones(view, key, piece.get("zonas", []))
	warnings.append_array(_wear_lengths(view, key, piece["parametros"].get("largos", {})))
	if not view.accessories.has(key) or piece["hueso"] == "Root":
		return warnings
	if not _is_place(piece["transform"]):
		warnings.append("la pieza %s tiene una colocación no válida: vuelve a su sitio" % piece["pieza"])
	elif not RigidPiece.set_place(view.accessories[key], piece["hueso"], RigidPiece.to_place(piece["transform"])):
		warnings.append("la pieza %s iba en el hueso %s, que no existe: vuelve a su sitio" % [piece["pieza"], piece["hueso"]])
	return warnings


## M16: las piezas puestas para Deshacer: worn_pieces ordenadas por clave (el mismo estado da siempre lo mismo); los
## accesorios llevan además su colocación exacta ("sitio", Transform3D: los 8 números redondean el giro).
static func undo_state(view: SubViewportContainer) -> Array:
	var worn := worn_pieces(view)
	for piece: Dictionary in worn:
		var holder: BoneAttachment3D = view.accessories.get(String(piece["pack"]).path_join(piece["pieza"]))
		if holder != null:
			piece["sitio"] = RigidPiece.get_place(holder)
	worn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["pack"]).path_join(a["pieza"]) < String(b["pack"]).path_join(b["pieza"]))
	return worn


## M16: deja las piezas de un undo_state: quita las que sobran, pone las que faltan con todo lo suyo (_dress) y a las
## que siguen les devuelve los largos (su color y su sitio no entran en Deshacer). Una que ya no se puede poner se salta.
static func wear_state(view: SubViewportContainer, state: Array) -> void:
	var wanted := {}
	for piece: Dictionary in state:
		wanted[String(piece["pack"]).path_join(piece["pieza"])] = piece
	for key: String in view.pieces.keys() + view.accessories.keys():
		if not wanted.has(key):
			view.set_piece(key.get_base_dir(), key.get_file(), false)
	for key: String in wanted:
		if not view.is_on(key):
			if view.set_piece(key.get_base_dir(), key.get_file(), true):
				_dress(view, wanted[key])
				if wanted[key].has("sitio"):
					RigidPiece.set_place(view.accessories[key], wanted[key]["hueso"], wanted[key]["sitio"])
			continue
		var lengths: Dictionary = wanted[key]["parametros"].get("largos", {})
		var now: Dictionary = view.lengths_of(key)
		for kind: String in now:
			if now[kind] != lengths.get(kind, 1.0):
				view.set_piece_length(key, kind, lengths.get(kind, 1.0))


## MZ.4: pone a una pieza puesta las zonas del proyecto. Una zona que la pieza ya no tiene, o un material que no
## existe, se queda como viene en el pack (con aviso).
static func _wear_zones(view: SubViewportContainer, key: String, zones: Array) -> Array[String]:
	var warnings: Array[String] = []
	for zone: Dictionary in zones:
		var code := PackLibrary.zone_code(zone["codigo"])
		if not view.set_zone_color(key, code, PackLibrary.to_color(zone["color"])):
			warnings.append("la pieza %s ya no tiene la zona %s" % [key.get_file(), str(zone["codigo"])])
		elif not view.set_zone_material(key, code, zone["material"]):
			warnings.append("la pieza %s: falta el material «%s» (se queda el del pack)" % [key.get_file(), zone["material"]])
	return warnings


## M15: pone los largos del proyecto a una pieza puesta. Uno que la pieza no admite o que no es un número, con aviso.
static func _wear_lengths(view: SubViewportContainer, key: String, lengths: Variant) -> Array[String]:
	var warnings: Array[String] = []
	if typeof(lengths) != TYPE_DICTIONARY:
		return ["la pieza %s: 'largos' no es válido (se ignora)" % key.get_file()]
	for kind: Variant in lengths:
		if not (lengths[kind] is float or lengths[kind] is int) or not view.set_piece_length(key, str(kind), lengths[kind]):
			warnings.append("la pieza %s no admite el largo «%s» (se ignora)" % [key.get_file(), kind])
	return warnings


## Paso 13.1b: los accesorios fuera de su sitio de serie (clave, hueso y 8 números), como texto; sirve para saber si hay
## colocaciones sin guardar. Poner o quitar una pieza en su sitio no lo cambia.
static func moved_places(view: SubViewportContainer) -> String:
	var moved := []
	var keys: Array = view.accessories.keys()
	keys.sort()
	for key: String in keys:
		var holder: BoneAttachment3D = view.accessories[key]
		var now := [String(holder.bone_name), RigidPiece.to_array(RigidPiece.get_place(holder))]
		var card: Dictionary = view.library.piece(key.get_base_dir(), key.get_file())
		var usual := {} if card.is_empty() else RigidPiece.default_place(card)
		if usual.is_empty() or now != [usual["hueso"], RigidPiece.to_array(usual["place"])]:
			moved.append([key] + now)
	return str(moved)


## Paso 13.1c: ¿sirven estos 8 números (de un archivo que se puede editar a mano)? Finitos, también ya como
## Transform3D, escala mayor que 0 y giro con longitud (to_place lo normaliza).
static func _is_place(numbers: Array) -> bool:
	if not numbers.all(func(n: float) -> bool: return is_finite(n)):
		return false
	var turn := Quaternion(numbers[3], numbers[4], numbers[5], numbers[6]).length()
	return numbers[7] > 0.0 and is_finite(turn) and turn > TURN_MIN and RigidPiece.to_place(numbers).is_finite()


## La miniatura guardada en un proyecto, o null.
static func thumbnail(path: String) -> Texture2D:
	if not is_project(path) or not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if text.length() > ProjectFile.MAX_TEXT or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return null
	var encoded: Variant = json.data.get("miniatura")
	if typeof(encoded) != TYPE_STRING or encoded == "":
		return null
	var image := Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(encoded)) != OK:
		return null
	return ImageTexture.create_from_image(image)


## PNG de la vista recortado al centro, en base64. Sin ventana (pruebas) no hay imagen: "".
static func _capture(view: SubViewportContainer) -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var image: Image = view.viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return ""
	var side := mini(image.get_width(), image.get_height())
	image = image.get_region(Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side))
	image.resize(THUMB, THUMB, Image.INTERPOLATE_LANCZOS)
	return Marshalls.raw_to_base64(image.save_png_to_buffer())
