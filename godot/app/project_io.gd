extends RefCounted
# Paso 10.2: guardar y abrir el personaje de la vista como proyecto .gmolde (addons/creador/project_file.gd), con una
# miniatura de la vista. Lo que el proyecto traiga y el editor aún no usa (piezas, pose, escena, otros personajes,
# campos desconocidos) se conserva al volver a guardar. Sin interfaz: los botones están en body_actions.gd.
# Uso:
#   var project := ProjectIO.build(path, body_view, editor.values, last_project)  # last_project: el abierto, o {}
#   var error := ProjectIO.write(path, project)
#   var loaded := ProjectIO.read(path, body_view)  # {error, proyecto, preset (como Preset.from_dict), avisos}
#   var icon := ProjectIO.thumbnail(path)          # Texture2D o null (para «Recientes»)
#   var warnings := ProjectIO.wear_pieces(body_view, project["personajes"][0]["piezas"], project.get("materiales", []),
#       preset.get("material_piel", ""))  # M75: el material propio de la piel, ya con los del proyecto
#   var places := ProjectIO.moved_places(body_view)  # paso 13.1b: para saber si hay cambios sin guardar
# Paso AB.13: el bloque «piezas» guarda las piezas puestas (pack, pieza, sha256, ranura y color); las que este programa
# no tiene se conservan tal cual. Paso 13.3e: también las que tiene pero no se pudieron poner (archivo roto o cambiado).
# Paso 13.3g: y las ocultas de la biblioteca (con su propio aviso).
# Paso MZ.4: cada pieza con zonas guarda las suyas (código, material y color) y el proyecto lleva completos los
# materiales propios que usan («materiales»): al abrirlo en otro ordenador, los que falten se añaden a su biblioteca.
# M15: los largos de una prenda (manga, pernera, falda; 0–1) van en "parametros": {"largos": {…}}, solo los < 1
# (sin ninguno, "parametros": {} como antes). Sin formato nuevo: "parametros" ya era un objeto libre.
# M71b: de 0 a 2 (más de 1 = más larga que la prenda); se guardan los distintos de 1. Un programa anterior los
# recorta a 1 y abre la prenda sin alargar.
# M17: el tamaño y la posición de una pieza (PieceAdjust) van en "parametros": {"ajuste": {…}}, solo los no neutros.
# M22: los colores de un peinado (HairColors) van en "parametros": {"pelo_colores": {modo, color, donde, suavidad}},
# solo si no son los de partida.
# M71a: el dobladillo de una prenda con largos va en "parametros": {"dobladillo": true}, solo si está puesto.
# M16: undo_state y wear_state son las piezas para Deshacer (BodyEditor.watch, en main.gd).
# M59 (ruta/pasos/M59_proyecto_con_piezas.md): con piezas importadas (user://packs/propia_*), el .gmolde es un ZIP con
# el texto y esos packs (ProjectBundle); al abrirlo, los que falten se copian a user://packs (no en Android).
# D4b (ruta/pasos/D4b_taller_en_gmolde.md): también las piezas del Taller puestas (user://packs/taller_*).
# M75 (ruta/pasos/M75_materiales_propios_piel.md): el material propio de la piel va también en «materiales»; si al abrir
# no está, aviso y piel normal.

const ProjectFile := preload("../addons/creador/project_file.gd")
const Preset := preload("../addons/creador/preset.gd")
const PresetFile := preload("preset_file.gd")
const BodyMaterial := preload("../addons/creador/body_material.gd")
const PackLibrary := preload("../addons/creador/pack_library.gd")
const RigidPiece := preload("../addons/creador/rigid_piece.gd")
const PieceAdjust := preload("../addons/creador/piece_adjust.gd")  # M17
const HairColors := preload("../addons/creador/hair_colors.gd")  # M22
const GarmentLength := preload("../addons/creador/garment_length.gd")  # M71b: MAX_VALUE
const ProjectBundle := preload("../addons/creador/project_bundle.gd")  # M59
const Platform := preload("platform.gd")  # M59: packs del usuario, solo donde los hay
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
		var ids: Array = view.own_materials_used()
		var skin_id := BodyMaterial.own_skin_material(view.species.mesh)  # M75
		if skin_id != "" and not skin_id in ids:
			ids.append(skin_id)
		var used: Array = ids.map(func(id: String) -> Dictionary: return view.materials.to_project(id))
		if not used.is_empty():
			project["materiales"] = used
	project["miniatura"] = _capture(view)
	return project


static func write(path: String, project: Dictionary) -> Error:
	var text := ProjectFile.to_text(project) + "\n"
	var folders := own_pack_folders(project)
	if not folders.is_empty():  # M59
		return OK if ProjectBundle.write(path, text, folders) == "" else ERR_FILE_CANT_WRITE
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK


## M59: las carpetas de los packs propios (piezas importadas; D4b: y del Taller) que usa algún personaje y están en
## user://packs.
static func own_pack_folders(project: Dictionary) -> Array[String]:
	var folders: Array[String] = []
	for character: Dictionary in project["personajes"]:
		for piece: Dictionary in character["piezas"]:
			var pack := String(piece["pack"])
			var folder := PackLibrary.USER_ROOT.path_join(pack)
			if (pack.begins_with(PackLibrary.OWN_PREFIX) or pack.begins_with(PackLibrary.WORKSHOP_PREFIX)) \
					and not folder in folders and DirAccess.dir_exists_absolute(folder):
				folders.append(folder)
	return folders


## {error, proyecto, preset, avisos}. El editor enseña el primer personaje; lo demás sale en los avisos.
## M59: de un ZIP, el texto se comprueba antes de copiar sus packs a user://packs.
static func read(path: String, view: SubViewportContainer) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "no existe el archivo"}
	if not ProjectBundle.is_bundle(path):
		return prepare(ProjectFile.from_text(FileAccess.get_file_as_string(path)), view)
	var bundle := ProjectBundle.read(path)
	if bundle["error"] != "":
		return {"error": bundle["error"]}
	var loaded := prepare(ProjectFile.from_text(bundle["texto"]), view)
	if loaded["error"] != "" or bundle["packs"].is_empty():
		return loaded
	if not Platform.can("packs_usuario"):
		loaded["avisos"].append("este equipo no guarda piezas importadas ni del Taller: las %d del proyecto no se ponen" % bundle["packs"].size())
		return loaded
	var extracted := ProjectBundle.extract(bundle["packs"], PackLibrary.USER_ROOT)
	loaded["avisos"].append_array(extracted["avisos"])
	if not extracted["nuevos"].is_empty():
		view.rescan_packs()
	return loaded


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
			"colores": {} if own else {"principal": [color.r, color.g, color.b]}, "parametros": _worn_params(view, key)})
		if card.has("zonas") and view.piece_zones.has(key):  # MZ.4
			worn[-1]["zonas"] = worn_zones(view.zones_of(key))
		if view.painted_map(key) != null:  # M61c: el mapa pintado, PNG en base64
			worn[-1]["mapa_zonas"] = painted_text(view, key)
	return worn


## M15: {"largos": {largo: valor}} con los largos cambiados de la pieza (acortados o, M71b, alargados; {} si no tiene
## ninguno) y, si lo lleva, "dobladillo": true (M71a).
static func _worn_lengths(view: SubViewportContainer, key: String) -> Dictionary:
	var short := {}
	var lengths: Dictionary = view.lengths_of(key)
	for kind: String in lengths:
		if lengths[kind] != 1.0:
			short[kind] = lengths[kind]
	var params := {} if short.is_empty() else {"largos": short}
	if view.hem_of(key):
		params["dobladillo"] = true
	return params


## M17: los parámetros de la pieza: sus largos (M15) y {"ajuste": {ajuste: valor}} con los que no son neutros.
static func _worn_params(view: SubViewportContainer, key: String) -> Dictionary:
	var params := _worn_lengths(view, key)
	var moved := {}
	var adjust: Dictionary = view.adjust_of(key)
	for name: String in adjust:
		if adjust[name] != PieceAdjust.NEUTRAL[name]:
			moved[name] = adjust[name]
	if not moved.is_empty():
		params["ajuste"] = moved
	var colors: Dictionary = view.hair_colors_of(key)  # M22
	if not colors.is_empty() and colors != HairColors.DEFAULTS:
		var color: Color = colors["color"]
		params["pelo_colores"] = {"modo": colors["modo"], "color": [color.r, color.g, color.b], "donde": colors["donde"],
			"suavidad": colors["suavidad"]}
	return params


## M22: pone los colores del pelo guardados (sin ellos, los de partida). Un valor no válido: aviso y los de partida.
static func _wear_hair_colors(view: SubViewportContainer, key: String, saved: Dictionary) -> Array[String]:
	var warnings: Array[String] = []
	if view.hair_colors_of(key).is_empty():
		return warnings
	var settings := HairColors.DEFAULTS.duplicate()
	if not saved.is_empty():
		var color: Variant = saved.get("color")
		var valid: bool = saved.get("modo") in HairColors.MODES and color is Array and color.size() == 3 \
			and Array(color).all(func(v: Variant) -> bool: return v is float or v is int) \
			and _is_unit(saved.get("donde")) and _is_unit(saved.get("suavidad"))
		if valid:
			settings = {"modo": saved["modo"], "color": PackLibrary.to_color(color), "donde": float(saved["donde"]),
				"suavidad": float(saved["suavidad"])}
		else:
			warnings.append("la pieza %s tiene colores de pelo no válidos: va de un color" % key.get_file())
	view.set_hair_colors(key, settings)
	return warnings


static func _is_unit(value: Variant) -> bool:
	return (value is float or value is int) and value >= 0.0 and value <= 1.0


## MZ.4: las zonas de una pieza (código → {nombre, material, color}) como van en el proyecto, por código.
## M61b3: las 0–7, [r, g, b] (como siempre: el texto de los proyectos de hoy no cambia); las 8–31, el número.
static func worn_zones(zones: Dictionary) -> Array:
	var codes := zones.keys()
	codes.sort()
	var list := []
	for code: int in codes:
		var color: Color = zones[code]["color"]
		list.append({"codigo": [code & 1, (code >> 1) & 1, (code >> 2) & 1] if code < 8 else code, "material": zones[code]["material"],
			"color": [color.r, color.g, color.b]})
	return list


## M61c: el mapa pintado de la pieza como va en el proyecto (PNG gris en base64); "" si no está pintada.
static func painted_text(view: SubViewportContainer, key: String) -> String:
	var map: Image = view.painted_map(key)
	return "" if map == null else Marshalls.raw_to_base64(map.save_png_to_buffer())


## Paso AB.13: quita las piezas de la vista y pone las del proyecto, con su color y, en los accesorios, su hueso y
## colocación (13.1c; con «Root», el anclaje de serie). Devuelve avisos de las piezas o huesos que faltan y de las
## colocaciones no válidas (la pieza se queda en su anclaje de serie).
## M75: después, el material propio de la piel (skin_id) o, si no está, aviso y piel normal.
static func wear_pieces(view: SubViewportContainer, pieces: Array, project_materials: Array = [],
		skin_id := "") -> Array[String]:
	for key: String in view.pieces.keys() + view.accessories.keys():
		view.set_piece(key.get_base_dir(), key.get_file(), false)
	var warnings: Array[String] = []
	for entry: Variant in project_materials:  # MZ.4: los propios que este ordenador no tiene
		warnings.append_array(view.materials.add_from_project(entry))
	if skin_id != "" and BodyMaterial.is_soft(view.species.mesh) \
			and not BodyMaterial.set_own_skin_material(view.species.mesh, skin_id):
		warnings.append("el material de piel «%s» no está: se usa la piel normal" % skin_id)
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
	var warnings := _wear_painted(view, key, piece)  # M61c: antes que las zonas (las propias necesitan el mapa)
	warnings.append_array(_wear_zones(view, key, piece.get("zonas", [])))
	warnings.append_array(_wear_hem(view, key, piece["parametros"].get("dobladillo", false)))  # M71a: antes que los largos
	warnings.append_array(_wear_lengths(view, key, piece["parametros"].get("largos", {})))
	warnings.append_array(_wear_adjust(view, key, piece["parametros"].get("ajuste", {})))  # M17
	warnings.append_array(_wear_hair_colors(view, key, piece["parametros"].get("pelo_colores", {})))  # M22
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
## que siguen les devuelve color, zonas (M72), largos, ajuste (M17) y sitio (M72). Una que ya no se puede poner se salta.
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
		var hem: Variant = wanted[key]["parametros"].get("dobladillo", false)  # M71a
		if view.hem_of(key) != hem:
			view.set_piece_hem(key, hem)
		var lengths: Dictionary = wanted[key]["parametros"].get("largos", {})
		var now: Dictionary = view.lengths_of(key)
		for kind: String in now:
			if now[kind] != lengths.get(kind, 1.0):
				view.set_piece_length(key, kind, lengths.get(kind, 1.0))
		var adjust: Dictionary = wanted[key]["parametros"].get("ajuste", {})  # M17
		var current: Dictionary = view.adjust_of(key)
		for name: String in current:
			if current[name] != adjust.get(name, PieceAdjust.NEUTRAL[name]):
				view.set_piece_adjust(key, name, adjust.get(name, PieceAdjust.NEUTRAL[name]))
		var hair_colors: Dictionary = wanted[key]["parametros"].get("pelo_colores", {})  # M22
		if _worn_params(view, key).get("pelo_colores", {}) != hair_colors:
			_wear_hair_colors(view, key, hair_colors)
		_restore_look(view, key, wanted[key])


## M72: a una pieza que sigue puesta le devuelve su color, sus zonas y, si es accesorio, su hueso y su sitio exacto,
## solo lo que cambió. F69: un accesorio de colores propios (sin «principal») al que se eligió un color se vuelve a
## poner, para que sus partes recuperen cada una el suyo (sus zonas y su sitio se devuelven después).
static func _restore_look(view: SubViewportContainer, key: String, piece: Dictionary) -> void:
	var worn: BoneAttachment3D = view.accessories.get(key)
	if piece["colores"].is_empty() and worn != null and not worn.has_meta("own_colors"):
		view.set_piece(key.get_base_dir(), key.get_file(), false)
		view.set_piece(key.get_base_dir(), key.get_file(), true)
	var color: Variant = piece["colores"].get("principal")
	if color is Array and color.size() == 3 and view.piece_color(key) != PackLibrary.to_color(color):
		view.set_piece_color(key, PackLibrary.to_color(color))
	if piece.get("mapa_zonas", "") != painted_text(view, key):  # M61c
		_wear_painted(view, key, piece)
	if piece.has("zonas") and view.piece_zones.has(key) and worn_zones(view.zones_of(key)) != piece["zonas"]:
		_wear_zones(view, key, piece["zonas"])
	var holder: BoneAttachment3D = view.accessories.get(key)
	if holder != null and piece.has("sitio") and piece["hueso"] != "Root" \
			and (RigidPiece.get_place(holder) != piece["sitio"] or String(holder.bone_name) != piece["hueso"]):
		RigidPiece.set_place(holder, piece["hueso"], piece["sitio"])


## MZ.4: pone a una pieza puesta las zonas del proyecto. Una zona que la pieza ya no tiene, o un material que no
## existe, se queda como viene en el pack (con aviso).
## M61c: las zonas propias que no están en la lista se quitan, y las que faltan se crean si la pieza tiene mapa pintado.
static func _wear_zones(view: SubViewportContainer, key: String, zones: Array) -> Array[String]:
	var warnings: Array[String] = []
	var listed := {}
	for zone: Dictionary in zones:
		listed[PackLibrary.zone_code(zone["codigo"])] = true
	for code: int in view.zones_of(key):
		if not listed.has(code):
			view.remove_own_zone(key, code)
	for zone: Dictionary in zones:
		var code := PackLibrary.zone_code(zone["codigo"])
		if view.painted_map(key) != null and not view.zones_of(key).has(code):
			view.add_zone(key, code)
		if not view.set_zone_color(key, code, PackLibrary.to_color(zone["color"])):
			warnings.append("la pieza %s ya no tiene la zona %s" % [key.get_file(), str(zone["codigo"])])
		elif not view.set_zone_material(key, code, zone["material"]):
			warnings.append("la pieza %s: falta el material «%s» (se queda el del pack)" % [key.get_file(), zone["material"]])
	return warnings


## M61c: pone a una pieza puesta el mapa pintado del proyecto o, sin él, le quita el que tenga. Uno que no se lee, con
## ids que no son zonas de la pieza ni del proyecto o en una pieza que no se puede pintar: aviso y sin él.
static func _wear_painted(view: SubViewportContainer, key: String, piece: Dictionary) -> Array[String]:
	var text: Variant = piece.get("mapa_zonas")
	if text == null:
		if view.painted_map(key) != null:
			view.set_painted_map(key, null)
		return []
	if not view.can_paint_zones(key):
		return ["la pieza %s no admite zonas pintadas (se ignoran)" % key.get_file()]
	var codes := {0: true}
	for code: int in view.zones_of(key):
		codes[code] = true
	for zone: Dictionary in piece.get("zonas", []):
		codes[PackLibrary.zone_code(zone["codigo"])] = true
	var read: Dictionary = PackLibrary.read_zone_map(Marshalls.base64_to_raw(text), codes)
	if read["imagen"] == null:
		return ["la pieza %s: %s; va sin sus zonas pintadas" % [key.get_file(), read["error"]]]
	view.set_painted_map(key, read["imagen"])
	return []


## M15: pone los largos del proyecto a una pieza puesta. Uno que la pieza no admite, que no es un número o (M71b)
## que no va de 0 a 2, con aviso.
static func _wear_lengths(view: SubViewportContainer, key: String, lengths: Variant) -> Array[String]:
	var warnings: Array[String] = []
	if typeof(lengths) != TYPE_DICTIONARY:
		return ["la pieza %s: 'largos' no es válido (se ignora)" % key.get_file()]
	for kind: Variant in lengths:
		if not (lengths[kind] is float or lengths[kind] is int) or lengths[kind] < 0.0 \
				or lengths[kind] > GarmentLength.MAX_VALUE or not view.set_piece_length(key, str(kind), lengths[kind]):
			warnings.append("la pieza %s no admite el largo «%s» (se ignora)" % [key.get_file(), kind])
	return warnings


## M71a: pone el dobladillo del proyecto a una pieza puesta. Uno que no es true/false o en una pieza sin largos, aviso.
static func _wear_hem(view: SubViewportContainer, key: String, hem: Variant) -> Array[String]:
	if typeof(hem) != TYPE_BOOL:
		return ["la pieza %s: 'dobladillo' no es válido (se ignora)" % key.get_file()]
	if hem and not view.set_piece_hem(key, true):
		return ["la pieza %s no admite dobladillo (se ignora)" % key.get_file()]
	return []


## M17: pone el ajuste del proyecto a una pieza puesta. Uno que la pieza no admite o que no es un número, con aviso.
static func _wear_adjust(view: SubViewportContainer, key: String, adjust: Variant) -> Array[String]:
	var warnings: Array[String] = []
	if typeof(adjust) != TYPE_DICTIONARY:
		return ["la pieza %s: 'ajuste' no es válido (se ignora)" % key.get_file()]
	for name: Variant in adjust:
		if not (adjust[name] is float or adjust[name] is int) or not view.set_piece_adjust(key, str(name), adjust[name]):
			warnings.append("la pieza %s no admite el ajuste «%s» (se ignora)" % [key.get_file(), name])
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
	var text := ProjectBundle.read_text(path)  # M59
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
