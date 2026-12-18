class_name PackLibrary
extends RefCounted
## Paso 11.1 (= AB.2): biblioteca de piezas. Un pack es una carpeta con pack.json y sus .glb (ruta/ARQUITECTURA.md §6):
## los de serie en res://packs/<id>/ y los del usuario en user://packs/<id>/. Sin interfaz.
## - Un pack sin licencia permitida (LICENSES) o con algo mal se RECHAZA entero, y scan() dice por qué.
## - Un id de pack repetido: gana el primero que se lee (las carpetas, en el orden que se pasan).
## - Las piezas se abren con GLTFDocument, como cuerpo.glb; sus .glb van con importer="keep" (viajan tal cual en el .pck).
## - Paso AB.9a: una pieza con «derivada»: {"mascara", "separacion"} no tiene archivo: la hace BodyDerived con caras
##   del cuerpo (load_piece da null; quien la pone llama a BodyDerived.build).
## - Paso 12.1b: una pieza con «oculta»: {"archivo", "sha256"} (opcional) trae un PNG RGBA sobre las UV del cuerpo con la
##   piel que tapa (A = oculta); lo da hide_image y lo une SkinHide.
## - Paso 13.3g: las piezas de «hidden» no salen en pieces() (piece, piece_file y load_piece sí las dan: un «corte» usa
##   su origen aunque esté oculto). Un pack propio (user://packs/propia_*) se borra con delete_own.
## - Paso MZ.2: «zonas» (opcional): [{"codigo": [r, g, b] (0 o 1, sin repetir), "nombre", "material", "color": [r, g, b]}].
##   Si falta, la pieza es una sola zona (0, 0, 0). Que el material exista lo mira quien la pone (si no, «tela» con aviso).
## - Paso MP.1b: una pieza que sigue al cuerpo puede traer «mapa»: {"archivo", "sha256"} (opcional): BodyFit calcula con él
##   sus formas al ponerla (ruta/pasos/mp_mapa_cuerpo.md). No vale con «corte», «derivada» ni «generador»; lo da map_file.
## - M15: «largos» (opcional): ["manga", "pernera" o "falda"]: deslizadores de largo de la prenda (GarmentLength).
## - M17: «categoria» (opcional, texto; "alas", "cola"…): sus ajustes de tamaño y posición, de categorias.json (PieceAdjust).
## - M66b: «postura» (opcional, texto): la postura de la mano que la lleva (HandGrip), antes que la de su categoría.
## - M61b3 (ruta/pasos/M61b_mas_zonas.md §M61b3): hasta 32 «zonas»; «codigo» [r, g, b] (0–7) o un entero 0–31 (8–31 solo
##   con mapa). «mapa_zonas»: {"archivo", "sha256"} (opcional, con «zonas»; no con «corte», «derivada» ni «generador»): PNG
##   en las UV de la pieza, id = rojo (o gris); lo da zone_map, ya comprobado, al ponerla (scan no abre el PNG).
## - M63 (ruta/pasos/M63_texturas_pelo_quaternius.md): «textura»: {"archivo", "sha256"} (opcional; no con «corte»,
##   «derivada» ni «generador»): PNG de color en las UV de la pieza, que tiñe su color; lo da texture (RGB8) al ponerla.
## - M68 (ruta/pasos/M68_dientes_colmillos.md): «por_estilo» (opcional): {estilo: {"archivo", "sha256"}}: el .glb de la pieza con
##   ese estilo (los que no están, su «archivo»); lo dan piece_file y load_piece con el estilo.
## - D4 (TA.6): «especies»: ["*"] = cualquier especie (las piezas del Taller). Un pack del Taller (user://packs/taller_*)
##   se reconoce con is_workshop.
## - M47b (ruta/pasos/M47_piezas_rigidas_ligeras.md §10; pack «version» 2): «rigida» (opcional): {forma: [[tx, ty, tz],
##   [sx, sy, sz]]} (metros; s > 0): las formas de una pieza que se mueve entera (RigidShapes), sin expresiones; su .glb
##   no trae formas. Solo en una pieza que sigue al cuerpo, sin «mapa», «corte», «derivada» ni «generador»; load_piece
##   lo pone en el meta RigidShapes.SHAPES_META de la malla ({forma: [Vector3 t, Vector3 s]}).
## - D22 (ruta/pasos/D22_ropa_holgada.md): «holgura» (opcional, true o false; solo con «mapa»): false → BodyFit no suaviza
##   la tela suelta de la pieza (h = 0 en todo); sin él o true, automática.
## Uso:
##   var library := PackLibrary.new()
##   var warnings := library.scan(PackedStringArray(["res://packs", "user://packs"]))
##   for piece in library.pieces("ropa", "humana"): …   # fichas, con "pack", "autor" y "licencia" añadidos
##   var node := library.load_piece("base", "tights")    # null si falta o si el sha256 no coincide

const FORMAT := "gamemolde-pack"
const VERSION := 2  # M47b: «rigida»; sigue leyendo la 1
const LICENSES := ["CC0-1.0", "propia"]  # CC-BY solo si se aprueba D19
const TYPES := ["pelo", "ropa", "accesorio", "ojos", "cejas"]
const SLOTS := ["pelo", "cejas", "ojos", "ropa_interior", "ropa_torso", "ropa_piernas", "ropa_pies", "ropa_exterior",
	"cabeza", "accesorio"]  # cabeza: cascos (con «cubre» pelo quitan el peinado sin ser pelo: sin su física)
const MULTI_SLOT := "accesorio"  # la única ranura que admite varias piezas a la vez
const USER_ROOT := "user://packs"  # los del usuario
const OWN_PREFIX := "propia_"  # carpeta de una pieza importada (PieceImport): la única que se borra
const WORKSHOP_PREFIX := "taller_"  # D4: carpeta de una pieza del Taller (AssetStore)
const ANY_SPECIES := "*"  # D4: en «especies», vale para cualquiera
const PieceContain := preload("piece_contain.gd")  # D7
const ZONE_MAP_MAX := 2048  # PROVISIONAL (M61b3): lado máximo del mapa de zonas (y del horneado sin textura, M61b2)
const PNG_SIGNATURE := "89504e470d0a1a0a"  # M61b3: la firma de un PNG; sin ella no se intenta leer
const PieceShader := preload("piece_shader.gd")  # M61b3: ZONES, las zonas que admite una pieza
const PieceChains := preload("piece_chains.gd")  # D6a: entradas de «fisica» con «desde»
const RigidShapes := preload("rigid_shapes.gd")  # M47b: el meta de «rigida»

var packs := {}  # id → {"carpeta": String, "datos": Dictionary}
var hidden := {}  # "pack/pieza" → true: piezas ocultas; quien usa la biblioteca la rellena. Un id que no esté se ignora


## Vuelve a leer los packs de las carpetas. Devuelve los avisos (pack rechazado y por qué).
func scan(folders: PackedStringArray) -> Array[String]:
	packs.clear()
	var warnings: Array[String] = []
	for root: String in folders:
		if not DirAccess.dir_exists_absolute(root):
			continue
		for name: String in DirAccess.get_directories_at(root):
			var folder := root.path_join(name)
			var error := _add(folder)
			if error != "":
				warnings.append("pack %s: %s" % [folder, error])
	return warnings


## Fichas de las piezas (copias) no ocultas, del tipo y la especie pedidos ("" = todas), con el pack, el autor y la
## licencia.
func pieces(type := "", species := "") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for pack_id: String in packs:
		var data: Dictionary = packs[pack_id]["datos"]
		for piece: Dictionary in data["piezas"]:
			if (type == "" or piece["tipo"] == type) and (species == "" or species in piece["especies"]
					or ANY_SPECIES in piece["especies"]) \
					and not is_hidden(pack_id, piece["id"]):
				var card := piece.duplicate(true)
				card["pack"] = pack_id
				card["autor"] = data["autor"]
				card["licencia"] = data["licencia"]
				found.append(card)
	return found


## La ficha de una pieza (copia), o {} si no está.
func piece(pack_id: String, piece_id: String) -> Dictionary:
	if not packs.has(pack_id):
		return {}
	for item: Dictionary in packs[pack_id]["datos"]["piezas"]:
		if item["id"] == piece_id:
			return item.duplicate(true)
	return {}


func is_hidden(pack_id: String, piece_id: String) -> bool:
	return hidden.has(pack_id.path_join(piece_id))


## ¿Es una pieza propia, de las que se borran? Su carpeta es user://packs/propia_*.
func is_own(pack_id: String) -> bool:
	if not packs.has(pack_id):
		return false
	var folder: String = packs[pack_id]["carpeta"]
	return folder.get_base_dir() == USER_ROOT and folder.get_file().begins_with(OWN_PREFIX)


## D4: ¿es una pieza del Taller? Su carpeta es user://packs/taller_* (por la carpeta, nunca por el nombre).
func is_workshop(pack_id: String) -> bool:
	if not packs.has(pack_id):
		return false
	var folder: String = packs[pack_id]["carpeta"]
	return folder.get_base_dir() == USER_ROOT and folder.get_file().begins_with(WORKSHOP_PREFIX)


## Borra de verdad la carpeta de un pack propio y lo saca de la biblioteca. Con otro pack, ERR_UNAUTHORIZED y nada.
func delete_own(pack_id: String) -> Error:
	if not is_own(pack_id):
		return ERR_UNAUTHORIZED
	var error := _remove_tree(packs[pack_id]["carpeta"])
	if error == OK:
		packs.erase(pack_id)
	return error


## La escena de la pieza, o null si falta, si no se puede abrir o si su sha256 no coincide con la ficha.
## style (M68): con «por_estilo», el archivo de ese estilo.
func load_piece(pack_id: String, piece_id: String, style := "") -> Node3D:
	var path := piece_file(pack_id, piece_id, style)
	if path == "":
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	var scene := document.generate_scene(state) as Node3D
	var rigid: Variant = piece(pack_id, piece_id).get("rigida")
	if scene == null or rigid == null:
		return scene
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() == 1:  # M47b: sus formas rígidas, de la ficha
		var shapes := {}
		for name: String in rigid:
			shapes[name] = [_vector(rigid[name][0]), _vector(rigid[name][1])]
		meshes[0].set_meta(RigidShapes.SHAPES_META, shapes)
	return scene


static func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


## La ruta del archivo de la pieza, o "" si no tiene, si falta o si su sha256 no coincide con la ficha.
## style (M68): si la ficha trae ese estilo en «por_estilo», su archivo.
func piece_file(pack_id: String, piece_id: String, style := "") -> String:
	var card := piece(pack_id, piece_id)
	if card.is_empty() or card["archivo"] == "":
		return ""
	var file: Dictionary = card.get("por_estilo", {}).get(style, {"archivo": card["archivo"], "sha256": card["sha256"]})
	var path: String = (packs[pack_id]["carpeta"] as String).path_join(file["archivo"])
	if not FileAccess.file_exists(path) or (file["sha256"] != "" and FileAccess.get_sha256(path) != file["sha256"]):
		return ""
	return path


## Paso MP.1b: la ruta del mapa del cuerpo de la pieza, o "" si no tiene, si falta o si su sha256 no coincide.
func map_file(pack_id: String, piece_id: String) -> String:
	var card := piece(pack_id, piece_id)
	if card.get("mapa") == null:
		return ""
	var path: String = (packs[pack_id]["carpeta"] as String).path_join(card["mapa"]["archivo"])
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != card["mapa"]["sha256"]:
		return ""
	return path


## M61b3: el mapa de zonas de la pieza: {"imagen": Image R8 (id por píxel) o null, "error": ""}. Sin mapa: null y "".
## Con error (falta, ha cambiado el sha256, no es un PNG, tamaño o ids que no valen): null y el motivo.
func zone_map(pack_id: String, piece_id: String) -> Dictionary:
	var card := piece(pack_id, piece_id)
	if card.get("mapa_zonas") == null:
		return {"imagen": null, "error": ""}
	var path: String = (packs[pack_id]["carpeta"] as String).path_join(card["mapa_zonas"]["archivo"])
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != card["mapa_zonas"]["sha256"]:
		return {"imagen": null, "error": "su mapa de zonas falta o ha cambiado (sha256)"}
	var codes := {0: true}  # la 0 siempre vale: quien pone la pieza la crea
	for zone: Dictionary in card["zonas"]:
		codes[zone_code(zone["codigo"])] = true
	return read_zone_map(FileAccess.get_file_as_bytes(path), codes)


## M61b3: un PNG como mapa de zonas (gris o color: manda el rojo) → {"imagen": Image R8 o null, "error"}. Cada id del
## mapa tiene que estar en codes ({código: true}). Sin archivo ni pack: también vale para un mapa pintado (M61c).
static func read_zone_map(png: PackedByteArray, codes: Dictionary) -> Dictionary:
	var image := Image.new()
	if png.slice(0, 8).hex_encode() != PNG_SIGNATURE or image.load_png_from_buffer(png) != OK:
		return {"imagen": null, "error": "su mapa de zonas no es un PNG"}
	if image.get_width() > ZONE_MAP_MAX or image.get_height() > ZONE_MAP_MAX:
		return {"imagen": null, "error": "su mapa de zonas mide más de %d px de lado" % ZONE_MAP_MAX}
	image.convert(Image.FORMAT_R8)  # gris (L8, LA8): el gris; color: el rojo (medido en M61b3)
	var ids := image.get_data()
	ids.sort()  # los ids que hay, sin recorrer cada píxel en GDScript
	for id in 256:
		var at := ids.bsearch(id)
		if at < ids.size() and ids[at] == id and not codes.has(id):
			return {"imagen": null, "error": "su mapa de zonas tiene la zona %d, que no está en «zonas»" % id}
	return {"imagen": image, "error": ""}


## M63: la textura de color de la pieza (RGB8, sRGB), o null si no tiene, si falta, si su sha256 no coincide o no es un PNG.
func texture(pack_id: String, piece_id: String) -> Image:
	var card := piece(pack_id, piece_id)
	if card.get("textura") == null:
		return null
	var path: String = (packs[pack_id]["carpeta"] as String).path_join(card["textura"]["archivo"])
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != card["textura"]["sha256"]:
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	image.convert(Image.FORMAT_RGB8)  # el gris (L8) también: así se lee en sRGB y sale igual en el .glb
	return image


## Paso 12.1b: la máscara de piel oculta de la pieza (RGBA8), o null si no tiene, si falta o si su sha256 no coincide.
func hide_image(pack_id: String, piece_id: String) -> Image:
	var card := piece(pack_id, piece_id)
	if card.get("oculta") == null:  # no está la pieza o no trae máscara
		return null
	var path: String = (packs[pack_id]["carpeta"] as String).path_join(card["oculta"]["archivo"])
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != card["oculta"]["sha256"]:
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


func _add(folder: String) -> String:
	var path := folder.path_join("pack.json")
	if not FileAccess.file_exists(path):
		return "no tiene pack.json"
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return "pack.json no es un objeto JSON válido"
	var data: Dictionary = json.data
	if data.get("formato") != FORMAT:
		return "no es un pack de GameMolde (falta \"formato\": \"%s\")" % FORMAT
	if not _is_number(data.get("version")) or data["version"] < 1 or data["version"] > VERSION:
		return "versión de pack no válida o más nueva que este programa (lee hasta la %d)" % VERSION
	for field: String in ["id", "nombre", "autor", "licencia"]:
		if typeof(data.get(field)) != TYPE_STRING or data[field] == "":
			return "falta '%s'" % field
	if not data["licencia"] in LICENSES:
		return "licencia «%s» no permitida (solo %s)" % [data["licencia"], ", ".join(LICENSES)]
	if packs.has(data["id"]):
		return "el id «%s» ya está en otro pack" % data["id"]
	if typeof(data.get("piezas")) != TYPE_ARRAY or data["piezas"].is_empty():
		return "no tiene piezas"
	var ids := {}
	for item: Variant in data["piezas"]:
		var error := _check_piece(item, folder, ids)
		if error != "":
			return error
	data["origen"] = data.get("origen", "")
	packs[data["id"]] = {"carpeta": folder, "datos": data}
	return ""


## Comprueba una ficha de pieza y le pone los valores por defecto de lo que falte.
## Paso MP.1b: «mapa» bien escrito, con su archivo, y solo en una pieza que sigue al cuerpo con su propio .glb.
static func _check_map(card: Dictionary, folder: String, id: Variant) -> String:
	var map: Variant = card.get("mapa")
	if map == null:
		return ""
	if typeof(map) != TYPE_DICTIONARY or typeof(map.get("archivo")) != TYPE_STRING or typeof(map.get("sha256")) != TYPE_STRING \
			or not FileAccess.file_exists(folder.path_join(map["archivo"])):
		return "pieza %s: «mapa» no es válido o falta su archivo" % id
	if not card["sigue_al_cuerpo"]:
		return "pieza %s: «mapa» solo vale en una pieza que sigue al cuerpo" % id
	for other: String in ["corte", "derivada", "generador"]:
		if card.has(other):
			return "pieza %s: «mapa» no vale con «%s»" % [id, other]
	return ""


func _check_piece(item: Variant, folder: String, ids: Dictionary) -> String:
	if typeof(item) != TYPE_DICTIONARY:
		return "una pieza no es un objeto"
	var card: Dictionary = item
	var id: Variant = card.get("id")
	if typeof(id) != TYPE_STRING or id == "" or ids.has(id):
		return "una pieza no tiene id, o está repetido"
	ids[id] = true
	if not card.get("tipo") in TYPES or not card.get("ranura") in SLOTS:
		return "pieza %s: tipo o ranura desconocidos" % id
	var generator: Variant = card.get("generador")  # paso AB.11: accesorio rígido hecho por un generador (RigidPiece)
	if generator != null and (typeof(generator) != TYPE_DICTIONARY or typeof(generator.get("tipo")) != TYPE_STRING):
		return "pieza %s: «generador» no es válido" % id
	var cut: Variant = card.get("corte")  # paso AB.5: prenda recortada de otra pieza del mismo pack (GarmentCut)
	if cut != null and (typeof(cut) != TYPE_DICTIONARY or typeof(cut.get("de")) != TYPE_STRING):
		return "pieza %s: «corte» no es válido" % id
	var derived: Variant = card.get("derivada")
	if derived != null and (typeof(derived) != TYPE_DICTIONARY or typeof(derived.get("mascara")) != TYPE_STRING
			or not _is_number(derived.get("separacion"))):
		return "pieza %s: «derivada» no es válida" % id
	if derived == null and generator == null and cut == null and (typeof(card.get("archivo")) != TYPE_STRING
			or not FileAccess.file_exists(folder.path_join(card["archivo"]))):
		return "pieza %s: falta su archivo" % id
	var hide: Variant = card.get("oculta")  # paso 12.1b: máscara de piel oculta (SkinHide)
	if hide != null and (typeof(hide) != TYPE_DICTIONARY or typeof(hide.get("archivo")) != TYPE_STRING
			or typeof(hide.get("sha256")) != TYPE_STRING or not FileAccess.file_exists(folder.path_join(hide["archivo"]))):
		return "pieza %s: «oculta» no es válida o falta su archivo" % id
	var covers: Variant = card.get("cubre", [])  # paso RE.1a: otras ranuras que esta pieza ocupa (un traje: ropa_piernas)
	if typeof(covers) != TYPE_ARRAY or covers.any(func(slot: Variant) -> bool: return not slot in SLOTS):
		return "pieza %s: «cubre» no es una lista de ranuras" % id
	card["cubre"] = covers
	card["archivo"] = card.get("archivo", "")
	if typeof(card.get("especies", [])) != TYPE_ARRAY or typeof(card.get("colores", [])) != TYPE_ARRAY \
			or typeof(card.get("fisica", [])) != TYPE_ARRAY:
		return "pieza %s: «especies», «colores» o «fisica» no son listas" % id
	for entry: Dictionary in PieceChains.entries_of(card):  # D6a: cadenas de la pieza
		if PieceChains.check_entry(entry) != "":
			return "pieza %s: «fisica»: %s" % [id, PieceChains.check_entry(entry)]
	var anchor: Variant = card.get("anclaje", {"hueso": "", "transform": [0, 0, 0, 0, 0, 0, 1, 1]})
	if typeof(anchor) != TYPE_DICTIONARY or typeof(anchor.get("hueso", "")) != TYPE_STRING \
			or not _is_numbers(anchor.get("transform", [0, 0, 0, 0, 0, 0, 1, 1]), 8):
		return "pieza %s: «anclaje» no es válido" % id
	card["nombre"] = card.get("nombre", id)
	card["especies"] = card.get("especies", [])
	card["sha256"] = card.get("sha256", "")
	card["miniatura"] = card.get("miniatura", "")
	card["anclaje"] = {"hueso": anchor.get("hueso", ""), "transform": anchor.get("transform", [0, 0, 0, 0, 0, 0, 1, 1])}
	card["sigue_al_cuerpo"] = card.get("sigue_al_cuerpo", false) == true
	var error := _check_map(card, folder, id)
	if error == "":
		error = _check_zone_map(card, folder, id)  # M61b3
	if error == "":
		error = _check_texture(card, folder, id)  # M63
	if error == "":
		error = _check_styles(card, folder, id)  # M68
	if error == "":
		error = _check_rigid(card, id)  # M47b
	if error != "":
		return error
	var lengths: Variant = card.get("largos", [])  # M15: largos que admite (GarmentLength); los desconocidos se ignoran
	if typeof(lengths) != TYPE_ARRAY or lengths.any(func(kind: Variant) -> bool: return typeof(kind) != TYPE_STRING) \
			or (not lengths.is_empty() and not card["sigue_al_cuerpo"]):
		return "pieza %s: «largos» no es una lista de textos, o la pieza no sigue al cuerpo" % id
	if PieceContain.check(card.get("contiene")) != "":  # D7
		return "pieza %s: %s" % [id, PieceContain.check(card.get("contiene"))]
	if typeof(card.get("categoria", "")) != TYPE_STRING:  # M17
		return "pieza %s: «categoria» no es un texto" % id
	if typeof(card.get("postura", "")) != TYPE_STRING:  # M66b
		return "pieza %s: «postura» no es un texto" % id
	if card.has("holgura") and (typeof(card["holgura"]) != TYPE_BOOL or card.get("mapa") == null):  # D22
		return "pieza %s: «holgura» no es true ni false, o la pieza no tiene «mapa»" % id
	card["fisica"] = card.get("fisica", [])
	card["colores"] = card.get("colores", [])
	if not _is_numbers(card.get("color", [0.8, 0.8, 0.8]), 3):
		return "pieza %s: «color» no son 3 números" % id
	card["color"] = card.get("color", [0.8, 0.8, 0.8])  # color de partida (RGB de 0 a 1)
	return _check_zones(card, id)


## M47b: «rigida» bien escrita ({forma: [[3 números], [3 números > 0]]}, no vacía), en una pieza que sigue al cuerpo
## con su propio .glb y sin mapa.
static func _check_rigid(card: Dictionary, id: Variant) -> String:
	var rigid: Variant = card.get("rigida")
	if rigid == null:
		return ""
	if typeof(rigid) != TYPE_DICTIONARY or rigid.is_empty() or not card["sigue_al_cuerpo"]:
		return "pieza %s: «rigida» no es válida, o la pieza no sigue al cuerpo" % id
	for name: Variant in rigid:
		var fit: Variant = rigid[name]
		if typeof(fit) != TYPE_ARRAY or fit.size() != 2 or not _is_numbers(fit[0], 3) or not _is_numbers(fit[1], 3) \
				or fit[1].any(func(scale: Variant) -> bool: return scale <= 0):
			return "pieza %s: «rigida»: la forma %s no es [[tx, ty, tz], [sx, sy, sz]] (s > 0)" % [id, name]
	for other: String in ["mapa", "corte", "derivada", "generador"]:
		if card.has(other):
			return "pieza %s: «rigida» no vale con «%s»" % [id, other]
	return ""


## M63: «textura» bien escrita, con su archivo, en una pieza con su propio .glb. El PNG no se abre aquí.
static func _check_texture(card: Dictionary, folder: String, id: Variant) -> String:
	var texture: Variant = card.get("textura")
	if texture == null:
		return ""
	if typeof(texture) != TYPE_DICTIONARY or typeof(texture.get("archivo")) != TYPE_STRING \
			or typeof(texture.get("sha256")) != TYPE_STRING or not FileAccess.file_exists(folder.path_join(texture["archivo"])):
		return "pieza %s: «textura» no es válida o falta su archivo" % id
	for other: String in ["corte", "derivada", "generador"]:
		if card.has(other):
			return "pieza %s: «textura» no vale con «%s»" % [id, other]
	return ""


## M68: «por_estilo» bien escrito ({estilo: {"archivo", "sha256"}}), con sus archivos, en una pieza con su propio .glb.
static func _check_styles(card: Dictionary, folder: String, id: Variant) -> String:
	var styles: Variant = card.get("por_estilo")
	if styles == null:
		return ""
	if typeof(styles) != TYPE_DICTIONARY or card["archivo"] == "":
		return "pieza %s: «por_estilo» no es válido" % id
	for style: Variant in styles:
		var file: Variant = styles[style]
		if typeof(style) != TYPE_STRING or typeof(file) != TYPE_DICTIONARY or typeof(file.get("archivo")) != TYPE_STRING \
				or typeof(file.get("sha256")) != TYPE_STRING or not FileAccess.file_exists(folder.path_join(file["archivo"])):
			return "pieza %s: «por_estilo» no es válido o falta su archivo" % id
	for other: String in ["corte", "derivada", "generador", "mapa"]:
		if card.has(other):
			return "pieza %s: «por_estilo» no vale con «%s»" % [id, other]
	return ""


## M61b3: «mapa_zonas» bien escrito, con su archivo, en una pieza con «zonas» y su propio .glb. El PNG no se abre aquí.
static func _check_zone_map(card: Dictionary, folder: String, id: Variant) -> String:
	var map: Variant = card.get("mapa_zonas")
	if map == null:
		return ""
	if typeof(map) != TYPE_DICTIONARY or typeof(map.get("archivo")) != TYPE_STRING or typeof(map.get("sha256")) != TYPE_STRING \
			or not FileAccess.file_exists(folder.path_join(map["archivo"])):
		return "pieza %s: «mapa_zonas» no es válido o falta su archivo" % id
	if card.get("zonas") == null:
		return "pieza %s: «mapa_zonas» necesita «zonas»" % id
	for other: String in ["corte", "derivada", "generador"]:
		if card.has(other):
			return "pieza %s: «mapa_zonas» no vale con «%s»" % [id, other]
	return ""


## Paso MZ.2: «zonas» bien escrito; pone «nombre», «material» y «color» por defecto donde falten.
## M61b3: hasta 32; «codigo» [r, g, b] de 0 o 1, o un entero 0–31 (de 8 en adelante, solo con «mapa_zonas»).
static func _check_zones(card: Dictionary, id: Variant) -> String:
	var zones: Variant = card.get("zonas")
	if zones == null:
		return ""
	if typeof(zones) != TYPE_ARRAY or zones.is_empty() or zones.size() > PieceShader.ZONES:
		return "pieza %s: «zonas» debe ser una lista de 1 a %d zonas" % [id, PieceShader.ZONES]
	var seen := {}
	for zone: Variant in zones:
		if typeof(zone) != TYPE_DICTIONARY or not is_zone_code(zone.get("codigo")):
			return "pieza %s: una zona no tiene «codigo» (tres 0 o 1, o un entero de 0 a %d)" % [id, PieceShader.ZONES - 1]
		var code := zone_code(zone["codigo"])
		if seen.has(code):
			return "pieza %s: el código de zona %d está repetido" % [id, code]
		if code > 7 and card.get("mapa_zonas") == null:
			return "pieza %s: la zona %d necesita «mapa_zonas» (el color por vértice llega a la 7)" % [id, code]
		seen[code] = true
		if zone.has("color") and not _is_numbers(zone["color"], 3):
			return "pieza %s: el «color» de una zona no son 3 números" % id
		if typeof(zone.get("material", "tela")) != TYPE_STRING or typeof(zone.get("nombre", "")) != TYPE_STRING:
			return "pieza %s: «material» o «nombre» de una zona no son texto" % id
		zone["nombre"] = zone.get("nombre", "Zona %d" % code)
		zone["material"] = zone.get("material", "tela")
		zone["color"] = zone.get("color", card["color"])
	return ""


## Paso MZ.2: el número de zona de un código: [r, g, b] → r + 2g + 4b (el de PieceShader, 0–7); M61b3: un número, él.
static func zone_code(code: Variant) -> int:
	if typeof(code) == TYPE_ARRAY:
		return int(code[0]) + 2 * int(code[1]) + 4 * int(code[2])
	return int(code)


## M61b3: ¿es un «codigo» de zona de pack? [r, g, b] de 0 o 1, o un entero de 0 a ZONES - 1 (JSON lo da como float).
static func is_zone_code(code: Variant) -> bool:
	if _is_numbers(code, 3):
		return code.all(func(bit: Variant) -> bool: return bit == 0 or bit == 1)
	return _is_number(code) and code == floorf(code) and code >= 0 and code < PieceShader.ZONES


## Borra la carpeta con todo, también lo oculto. De un enlace se borra el enlace, sin entrar en lo que señala.
static func _remove_tree(path: String) -> Error:
	var parent := DirAccess.open(path.get_base_dir())
	if parent == null:
		return DirAccess.get_open_error()
	if not parent.is_link(path):
		var folder := DirAccess.open(path)
		if folder == null:
			return DirAccess.get_open_error()
		folder.include_hidden = true
		for name: String in folder.get_directories():
			var error := _remove_tree(path.path_join(name))
			if error != OK:
				return error
		for name: String in folder.get_files():
			var error := folder.remove(path.path_join(name))
			if error != OK:
				return error
	return parent.remove(path)


## Paso RE.1a: ¿no pueden llevarse a la vez? Misma ranura (salvo accesorios), o una cubre la ranura de la otra
## (un traje completo y unos shorts). Una camiseta y unos shorts sí.
static func conflicts(a: Dictionary, b: Dictionary) -> bool:
	if a["ranura"] == MULTI_SLOT or b["ranura"] == MULTI_SLOT:
		return false
	return a["ranura"] == b["ranura"] or a["ranura"] in b.get("cubre", []) or b["ranura"] in a.get("cubre", [])


## Color de partida de una ficha.
static func color_of(card: Dictionary) -> Color:
	return to_color(card.get("color", [0.8, 0.8, 0.8]))


## [r, g, b] (de pack.json o del proyecto) como Color.
static func to_color(values: Array) -> Color:
	return Color(values[0], values[1], values[2])


static func _is_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(value)


static func _is_numbers(value: Variant, count: int) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != count:
		return false
	for item: Variant in value:
		if not _is_number(item):
			return false
	return true
