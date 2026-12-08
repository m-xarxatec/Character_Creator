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
## Uso:
##   var library := PackLibrary.new()
##   var warnings := library.scan(PackedStringArray(["res://packs", "user://packs"]))
##   for piece in library.pieces("ropa", "humana"): …   # fichas, con "pack", "autor" y "licencia" añadidos
##   var node := library.load_piece("base", "tights")    # null si falta o si el sha256 no coincide

const FORMAT := "gamemolde-pack"
const VERSION := 1
const LICENSES := ["CC0-1.0", "propia"]  # CC-BY solo si se aprueba D19
const TYPES := ["pelo", "ropa", "accesorio", "ojos", "cejas"]
const SLOTS := ["pelo", "cejas", "ojos", "ropa_interior", "ropa_torso", "ropa_piernas", "ropa_pies", "ropa_exterior",
	"cabeza", "accesorio"]  # cabeza: cascos (con «cubre» pelo quitan el peinado sin ser pelo: sin su física)
const MULTI_SLOT := "accesorio"  # la única ranura que admite varias piezas a la vez
const USER_ROOT := "user://packs"  # los del usuario
const OWN_PREFIX := "propia_"  # carpeta de una pieza importada (PieceImport): la única que se borra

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
			if (type == "" or piece["tipo"] == type) and (species == "" or species in piece["especies"]) \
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


## Borra de verdad la carpeta de un pack propio y lo saca de la biblioteca. Con otro pack, ERR_UNAUTHORIZED y nada.
func delete_own(pack_id: String) -> Error:
	if not is_own(pack_id):
		return ERR_UNAUTHORIZED
	var error := _remove_tree(packs[pack_id]["carpeta"])
	if error == OK:
		packs.erase(pack_id)
	return error


## La escena de la pieza, o null si falta, si no se puede abrir o si su sha256 no coincide con la ficha.
func load_piece(pack_id: String, piece_id: String) -> Node3D:
	var path := piece_file(pack_id, piece_id)
	if path == "":
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	return document.generate_scene(state) as Node3D


## La ruta del archivo de la pieza, o "" si no tiene, si falta o si su sha256 no coincide con la ficha.
func piece_file(pack_id: String, piece_id: String) -> String:
	var card := piece(pack_id, piece_id)
	if card.is_empty() or card["archivo"] == "":
		return ""
	var path: String = (packs[pack_id]["carpeta"] as String).path_join(card["archivo"])
	if not FileAccess.file_exists(path) or (card["sha256"] != "" and FileAccess.get_sha256(path) != card["sha256"]):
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
	if error != "":
		return error
	var lengths: Variant = card.get("largos", [])  # M15: largos que admite (GarmentLength); los desconocidos se ignoran
	if typeof(lengths) != TYPE_ARRAY or lengths.any(func(kind: Variant) -> bool: return typeof(kind) != TYPE_STRING) \
			or (not lengths.is_empty() and not card["sigue_al_cuerpo"]):
		return "pieza %s: «largos» no es una lista de textos, o la pieza no sigue al cuerpo" % id
	if typeof(card.get("categoria", "")) != TYPE_STRING:  # M17
		return "pieza %s: «categoria» no es un texto" % id
	card["fisica"] = card.get("fisica", [])
	card["colores"] = card.get("colores", [])
	if not _is_numbers(card.get("color", [0.8, 0.8, 0.8]), 3):
		return "pieza %s: «color» no son 3 números" % id
	card["color"] = card.get("color", [0.8, 0.8, 0.8])  # color de partida (RGB de 0 a 1)
	return _check_zones(card, id)


## Paso MZ.2: «zonas» bien escrito; pone «nombre», «material» y «color» por defecto donde falten.
static func _check_zones(card: Dictionary, id: Variant) -> String:
	var zones: Variant = card.get("zonas")
	if zones == null:
		return ""
	if typeof(zones) != TYPE_ARRAY or zones.is_empty() or zones.size() > 8:
		return "pieza %s: «zonas» debe ser una lista de 1 a 8 zonas" % id
	var seen := {}
	for zone: Variant in zones:
		if typeof(zone) != TYPE_DICTIONARY or not _is_numbers(zone.get("codigo"), 3) \
				or zone["codigo"].any(func(bit: Variant) -> bool: return bit != 0 and bit != 1):
			return "pieza %s: una zona no tiene «codigo» de tres 0 o 1" % id
		var code := zone_code(zone["codigo"])
		if seen.has(code):
			return "pieza %s: el código de zona %s está repetido" % [id, str(zone["codigo"])]
		seen[code] = true
		if zone.has("color") and not _is_numbers(zone["color"], 3):
			return "pieza %s: el «color» de una zona no son 3 números" % id
		if typeof(zone.get("material", "tela")) != TYPE_STRING or typeof(zone.get("nombre", "")) != TYPE_STRING:
			return "pieza %s: «material» o «nombre» de una zona no son texto" % id
		zone["nombre"] = zone.get("nombre", "Zona %d" % code)
		zone["material"] = zone.get("material", "tela")
		zone["color"] = zone.get("color", card["color"])
	return ""


## Paso MZ.2: el número de zona (0–7) de un código [r, g, b] (el de PieceShader: r + 2g + 4b).
static func zone_code(bits: Array) -> int:
	return int(bits[0]) + 2 * int(bits[1]) + 4 * int(bits[2])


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
