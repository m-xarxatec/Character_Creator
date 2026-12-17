extends SceneTree
# Paso AB.2: biblioteca de piezas (godot/addons/creador/pack_library.gd) con el pack de serie (godot/packs/base) y packs
# rotos hechos aquí en user://packs_prueba. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_packs.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PackLibrary._add, quitar la comprobación de LICENSES -> falla «licencia CC-BY: rechazado».
# Paso MP.1b: el campo «mapa» (válido, sha256 que no coincide, sin «sigue_al_cuerpo», con «corte», con «derivada» o
# «generador»). Que detecta el fallo: en PackLibrary._check_map, quitar el bucle de «corte», «derivada» y «generador»
# -> fallan «mapa con corte» y «mapa con derivada o generador».
# Paso MZ.2: el campo «zonas» (bien, con lo que falta por defecto; código repetido, código que no es 0/1, más de 8 y
# color mal: rechazados). Que detecta el fallo: en PackLibrary._check_zones, no mirar `seen` -> falla «zonas rotas».
# M63: las texturas del pack quaternius (2 PNG en gris de 1024², cada peinado con la suya) y el campo «textura» (válido,
# sha256 que no coincide, sin archivo, con corte). Que detecta el fallo: en PackLibrary.texture, no mirar el sha256 ->
# falla «textura con sha256 que no coincide».

const BASE_PIECES := ["tights", "hair", "casquete", "melena", "cuernos", "halo"]

## Paso RE.1a: el pack de MakeHuman (ranura de cada pieza y tamaño total del pack).
const MH_SLOTS := {"short02": "pelo", "bob02": "pelo", "long01": "pelo", "ponytail01": "pelo", "afro01": "pelo",
	"bob01": "pelo", "braid01": "pelo", "short01": "pelo", "short03": "pelo", "short04": "pelo",
	"cortu_shaggy_green_hair": "pelo", "cortu_short_messy_hair": "pelo", "cortu_straight_bangs": "pelo",
	"cortu_strawberry_cloud_hair": "pelo", "culturalibre_hair_05": "pelo", "culturalibre_hair_06": "pelo",
	"faydaen_hair_1": "pelo", "toigo_blunt_bob": "pelo", "toigo_blunt_bob_with_bangs": "pelo",
	"toigo_curled_under_bob": "pelo", "toigo_curled_under_bob_with_bangs": "pelo", "toigo_inverted_bob": "pelo",
	"toigo_inverted_bob_with_bangs": "pelo",
	"female_casualsuit01": "ropa_torso", "female_sportsuit01": "ropa_torso", "male_casualsuit02": "ropa_torso",
	"male_casualsuit04": "ropa_torso",
	"cortu_jeans_shorts": "ropa_piernas",
	"toigo_basic_tucked_t-shirt": "ropa_torso", "joepal_crude_t-shirt_female": "ropa_torso",
	"elvs_crude_t-shirt_male": "ropa_torso", "namuhekam_male_polo_shirt": "ropa_torso",
	"toigo_camisole_top": "ropa_torso", "toigo_keyhole_tank_top": "ropa_torso", "toigo_fisherman_sweater": "ropa_torso"}
const MH_SUITS := ["female_casualsuit01", "female_sportsuit01", "male_casualsuit02", "male_casualsuit04"]  # cubren ropa_piernas
const MH_MAX_BYTES := 44000000  # PROVISIONAL: era 30 MB; medido 43,99 MB; lo autorizó el responsable el 2026-11-21 hasta revisar los assets

## Paso RE.1b: los 5 peinados de Quaternius.
const QU_PIECES := ["hair_buns", "hair_buzzed", "hair_buzzed_female", "hair_long", "hair_simple_parted"]
const QU_MAX_BYTES := 8000000  # PROVISIONAL: medido 2,42 MB; M63: 2,81 MB con las 2 texturas
const QU_TEXTURES := {"hair_buns": "t_hair_2.png", "hair_long": "t_hair_2.png", "hair_buzzed": "t_hair_1.png",
	"hair_buzzed_female": "t_hair_1.png", "hair_simple_parted": "t_hair_1.png"}  # M63: MI_Hair_1 y MI_Hair_2
const QU_TEXTURE_SIZE := 1024  # M63: px de lado (exportar_quaternius.TEXTURE_SIZE)

## Paso RE.1c: las prendas de OverScore que pasan todos los límites, con su ranura.
const OS_SLOTS := {"os_golf_shorts": "ropa_piernas", "os_short_shorts": "ropa_piernas", "os_vneck_top": "ropa_torso", "os_scrubs_top": "ropa_torso",
	"os_tank_top": "ropa_torso", "os_camisole_top": "ropa_torso"}
const OS_MAX_BYTES := 12000000  # PROVISIONAL: aceptado hasta 12 MB; medido 1,32 MB

## Paso MP.3 (integración): los packs claude_* hechos por nosotros (licencia propia). Tamaño de cada uno (.glb y .mapa)
## PROVISIONAL: el límite es su medida real del 2026-11-29 (con el mapa del cuerpo donde cabe).
const CLAUDE_MAX_BYTES := {
	"claude_alas": 708356,
	"claude_armadura_modular": 8368556,
	"claude_arnes_sexy": 8110508,
	"claude_bikinis": 2618752,
	"claude_bodysuit_arnes": 2495076,
	"claude_bodysuit_dorado": 2884684,
	"claude_bodysuit_espalda": 2172376,
	"claude_bomber": 3628996,
	"claude_botas": 5126568,
	"claude_botas_futuristas": 5911960,
	"claude_cargo": 8634620,
	"claude_cargo_tactico": 9831884,
	"claude_cascos": 10706916,
	"claude_chaqueta_cyber": 2493988,
	"claude_cola_tiburon": 2256624,
	"claude_colas": 17213932,
	"claude_conejo": 2039172,
	"claude_conjunto_amarillo": 8413704,
	"claude_conjunto_tecno": 9294156,
	"claude_corazas": 14902880,
	"claude_escudos": 313484,  # M20b: medida real 2026-12-08
	"claude_evas": 22403056,
	"claude_faldas": 6471672,
	"claude_gorras": 12474232,
	"claude_guanteletes": 2575660,
	"claude_guanteletes_medievales": 5381268,
	"claude_jersey_rosa": 3816812,
	"claude_kigurumis": 3149992,
	"claude_leotardo_mangas": 4909784,
	"claude_leotardos": 1852308,
	"claude_luces": 64496,  # M39: medida real 2026-12-09 (antorcha, linterna y orbe)
	"claude_dientes": 4304328,  # M68: medida real 2026-12-14 (dientes y dientes_anime)
	"claude_medias_danza": 4583336,
	"claude_mono": 8803092,
	"claude_objetos": 90980,  # M20c: medida real 2026-12-08 (bastón, hacha y maza)
	"claude_orejas": 1452996,
	"claude_piezas_crecen": 576040,  # M33: medida real 2026-12-09 (cuernos, púas, placas y cristales de muestra)
	"claude_short_cuero": 4014696,
	"claude_shorts": 2734892,
	"claude_sombreros": 11778312,
	"claude_sudaderas": 1657944,
	"claude_tentaculos": 18984700,
	"claude_top_arnes": 2588856,
	"claude_traje_plumas": 2691092,
	"claude_traje_sexy_neos": 4962808,
	"claude_traje_top": 5908820,
	"claude_trajes": 10794428,
	"claude_vestidos": 7428740,
	"claude_zapatillas": 5464936,
	"claude_zapatillas_futuristas": 6970556,
}  # PROVISIONAL

var failures := 0
var root_dir: String
var library_script: GDScript
var test_root := "user://packs_prueba"


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	library_script = load(root_dir.path_join("godot/addons/creador/pack_library.gd"))
	_check_base()
	_check_makehuman()
	_check_quaternius()
	_check_overscore()
	_check_conflicts()
	_check_hide()
	_check_claude()
	_check_rejected()
	_check_map()
	_check_zones()
	_check_texture_field()
	_clean()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_base() -> void:
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	check("el pack base se lee sin avisos", warnings.is_empty() and library.packs.has("base"), str(warnings))
	var own := _of_pack(library, "base")
	var ids: Array = own.map(func(card: Dictionary) -> String: return card["id"])
	check("trae las %d piezas" % BASE_PIECES.size(), ids.size() == BASE_PIECES.size()
		and BASE_PIECES.all(func(id: String) -> bool: return id in ids), str(ids))
	check("todas CC0-1.0 y con autor", own.all(func(card: Dictionary) -> bool:
		return card["licencia"] == "CC0-1.0" and card["autor"] != ""))
	check("filtro por tipo: pelo = volumen, casquete y melena", _of_pack(library, "base", "pelo").size() == 3)
	check("filtro por especie: ninguna de otra especie", library.pieces("", "otra").is_empty())
	var node: Node3D = library.load_piece("base", "tights")
	check("load_piece(tights): una malla con piel y formas", node != null
		and node.find_children("*", "MeshInstance3D", true, false).size() == 1
		and (node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.get_blend_shape_count() > 100)
	if node != null:
		node.free()
	check("las derivadas y los generadores no tienen archivo (load_piece da null)",
		library.load_piece("base", "casquete") == null and library.load_piece("base", "cuernos") == null)
	check("una pieza que no existe da null", library.load_piece("base", "no_existe") == null and library.piece("x", "y").is_empty())


func _of_pack(library, pack_id: String, type := "") -> Array:
	return library.pieces(type, "humana").filter(func(card: Dictionary) -> bool: return card["pack"] == pack_id)


## Paso RE.1a: PackLibrary.conflicts. Mismo sitio, o un traje y unos shorts; no una camiseta y unos shorts.
func _check_conflicts() -> void:
	var library = library_script.new()
	library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	var suit: Dictionary = library.piece("makehuman", "female_casualsuit01")
	var shirt: Dictionary = library.piece("makehuman", "toigo_camisole_top")
	var shorts: Dictionary = library.piece("makehuman", "cortu_jeans_shorts")
	var hair: Dictionary = library.piece("makehuman", "short02")
	var horns: Dictionary = library.piece("base", "cuernos")
	check("choque: traje con shorts (y al revés)", library_script.conflicts(suit, shorts) and library_script.conflicts(shorts, suit))
	check("choque: traje con camiseta (misma ranura)", library_script.conflicts(suit, shirt) and library_script.conflicts(shirt, suit))
	check("sin choque: camiseta con shorts", not library_script.conflicts(shirt, shorts) and not library_script.conflicts(shorts, shirt))
	check("sin choque: pelo con traje, y accesorios con todo", not library_script.conflicts(hair, suit)
		and not library_script.conflicts(horns, suit) and not library_script.conflicts(shorts, horns))
	check("una pieza con su misma ranura choca (dos peinados)", library_script.conflicts(hair, library.piece("makehuman", "bob01")))


## Paso 12.1b: máscaras de piel oculta (PackLibrary.hide_image) y su unión (SkinHide.union).
func _check_hide() -> void:
	var skin_hide: GDScript = load(root_dir.path_join("godot/addons/creador/skin_hide.gd"))
	var library = library_script.new()
	library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	var cards: Array = library.pieces("ropa").filter(func(card: Dictionary) -> bool: return card.has("oculta"))
	var bad: Array = cards.filter(func(card: Dictionary) -> bool:
		var image: Image = library.hide_image(card["pack"], card["id"])
		return image == null or image.get_format() != Image.FORMAT_RGBA8 or image.get_size() != Vector2i(1024, 1024))
	check("hide_image abre las %d máscaras (RGBA8 de 1024²)" % cards.size(), cards.size() >= 7 and bad.is_empty(), str(bad.map(
		func(card: Dictionary) -> String: return card["id"])))
	check("una pieza sin «oculta» da null", library.hide_image("makehuman", "short02") == null)
	check("sin piezas, la unión es null", skin_hide.union([] as Array[Image]) == null
		and skin_hide.union([null] as Array[Image]) == null)
	var shirt: Image = library.hide_image("makehuman", "elvs_crude_t-shirt_male")
	var shorts: Image = library.hide_image("makehuman", "cortu_jeans_shorts")
	var joined: ImageTexture = skin_hide.union([shirt, shorts] as Array[Image])
	var a := shirt.get_data()
	var b := shorts.get_data()
	var c := joined.get_image().get_data() if joined != null else PackedByteArray()
	var wrong := 0
	var only_b := 0
	for i in range(3, c.size(), 4):
		wrong += 1 if c[i] + 1 < maxi(a[i], b[i]) else 0  # 1/255 de redondeo de blend_rect; medido 0 píxeles
		only_b += 1 if b[i] > 127 and a[i] <= 127 else 0
	check("la unión de camiseta y shorts tiene lo oculto de las dos", c.size() == a.size() and wrong == 0 and only_b > 0,
		"%d píxeles por debajo; %d solo de los shorts" % [wrong, only_b])
	# Otros tamaños (pack de usuario): una de 2² y otra de 8² sobre una primera de 4².
	var first := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var small := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	small.set_pixel(1, 0, Color.WHITE)
	var big := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	big.fill_rect(Rect2i(0, 4, 4, 4), Color.WHITE)
	var expected := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	expected.fill_rect(Rect2i(2, 0, 2, 2), Color.WHITE)
	expected.fill_rect(Rect2i(0, 2, 2, 2), Color.WHITE)
	var mixed: Image = skin_hide.union([first, small, big] as Array[Image]).get_image()
	check("la unión reescala al tamaño de la primera (al más cercano) sin tocar las originales",
		mixed.get_size() == Vector2i(4, 4) and mixed.get_data() == expected.get_data()
		and small.get_size() == Vector2i(2, 2) and big.get_size() == Vector2i(8, 8))
	# hidden_vertices: 4 vértices en los 4 cuartos de las UV y solo el de arriba a la derecha (u alta, v baja) oculto.
	var quarters := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	quarters.set_pixel(1, 0, Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.ONE])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(1, 1)])
	var instance := MeshInstance3D.new()
	instance.mesh = ArrayMesh.new()
	instance.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	var marks: PackedByteArray = skin_hide.hidden_vertices(instance, ImageTexture.create_from_image(quarters))
	check("hidden_vertices: solo el vértice cuya UV cae en el píxel oculto", marks == PackedByteArray([0, 1, 0, 0]), str(marks))
	check("hidden_vertices: sin máscara, ninguno", skin_hide.hidden_vertices(instance, null) == PackedByteArray([0, 0, 0, 0]))
	instance.free()


func _is_clean(card: Dictionary) -> bool:
	var human: bool = "humana" in card["especies"]
	return card["licencia"] == "CC0-1.0" and card["autor"] != "" and human and card["sigue_al_cuerpo"] and card["nombre"] != ""


## Paso RE.1a: assets CC0 de MakeHuman (pelo y ropa) que siguen al cuerpo.
func _check_makehuman() -> void:
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	check("el pack makehuman se lee sin avisos", warnings.is_empty() and library.packs.has("makehuman"), str(warnings))
	var cards := _of_pack(library, "makehuman")
	var ids: Array = cards.map(func(card: Dictionary) -> String: return card["id"])
	ids.sort()
	var expected: Array = MH_SLOTS.keys()
	expected.sort()
	check("trae las %d piezas" % MH_SLOTS.size(), ids == expected, str(ids))
	check("todas CC0-1.0, con autor, humanas y que siguen al cuerpo", cards.all(_is_clean))
	check("los trajes completos cubren ropa_piernas y nada más lo hace", cards.all(func(card: Dictionary) -> bool:
		return (card["cubre"] == ["ropa_piernas"]) == (card["id"] in MH_SUITS)))
	check("cada pieza en su ranura", cards.all(func(card: Dictionary) -> bool: return MH_SLOTS.get(card["id"], "") == card["ranura"]))
	var total := 0
	var loaded := true
	for card: Dictionary in cards:
		var node: Node3D = library.load_piece("makehuman", card["id"])
		var meshes: Array = [] if node == null else node.find_children("*", "MeshInstance3D", true, false)
		loaded = loaded and meshes.size() == 1 and (meshes[0] as MeshInstance3D).skin != null \
			and (meshes[0] as MeshInstance3D).mesh.get_blend_shape_count() > 0
		if node != null:
			node.free()
		total += FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/makehuman").path_join(card["archivo"])).size()
	check("load_piece abre las %d (sha256 bien) con piel y formas" % MH_SLOTS.size(), loaded)
	print("  MEDIDA pack makehuman: %.2f MB" % (total / 1e6))
	check("el pack pesa menos de %d MB" % (MH_MAX_BYTES / 1000000), total < MH_MAX_BYTES)


## Paso RE.1b: peinados CC0 de Quaternius, en la ranura de pelo y con su sha256.
func _check_quaternius() -> void:
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	check("el pack quaternius se lee sin avisos", warnings.is_empty() and library.packs.has("quaternius"), str(warnings))
	var cards := _of_pack(library, "quaternius")
	var ids: Array = cards.map(func(card: Dictionary) -> String: return card["id"])
	ids.sort()
	check("Quaternius: trae los %d peinados" % QU_PIECES.size(), ids == QU_PIECES, str(ids))
	check("Quaternius: todos CC0-1.0, de Quaternius, humanos y que siguen al cuerpo", cards.all(func(card: Dictionary) -> bool:
		return _is_clean(card) and card["autor"] == "Quaternius"))
	check("Quaternius: todos en la ranura y el tipo pelo", cards.all(func(card: Dictionary) -> bool:
		return card["ranura"] == "pelo" and card["tipo"] == "pelo"))
	var total := 0
	var loaded := true
	for card: Dictionary in cards:
		var node: Node3D = library.load_piece("quaternius", card["id"])
		var meshes: Array = [] if node == null else node.find_children("*", "MeshInstance3D", true, false)
		loaded = loaded and meshes.size() == 1 and (meshes[0] as MeshInstance3D).skin != null \
			and (meshes[0] as MeshInstance3D).mesh.get_blend_shape_count() > 0
		if node != null:
			node.free()
		total += FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/quaternius").path_join(card["archivo"])).size()
	check("Quaternius: load_piece abre los %d (sha256 bien) con piel y formas" % QU_PIECES.size(), loaded)
	var textured := true  # M63
	for card: Dictionary in cards:
		var image: Image = library.texture("quaternius", card["id"])
		textured = textured and card.get("textura", {}).get("archivo") == QU_TEXTURES[card["id"]] and image != null \
			and image.get_width() == QU_TEXTURE_SIZE and image.get_height() == QU_TEXTURE_SIZE \
			and image.get_format() == Image.FORMAT_RGB8
	check("Quaternius: cada peinado con su textura (%d², RGB8, sha256 bien)" % QU_TEXTURE_SIZE, textured)
	for file: String in ["t_hair_1.png", "t_hair_2.png"]:
		total += FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/quaternius").path_join(file)).size()
	print("  MEDIDA pack quaternius: %.2f MB" % (total / 1e6))
	check("Quaternius: el pack pesa menos de %d MB" % (QU_MAX_BYTES / 1000000), total < QU_MAX_BYTES)


## Paso RE.1c: prendas CC0 de OverScore, cada una en su ranura y con su sha256.
func _check_overscore() -> void:
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	check("el pack overscore se lee sin avisos", warnings.is_empty() and library.packs.has("overscore"), str(warnings))
	var cards := _of_pack(library, "overscore")
	check("OverScore: trae las %d prendas" % OS_SLOTS.size(), cards.size() == OS_SLOTS.size()
		and cards.all(func(card: Dictionary) -> bool: return OS_SLOTS.get(card["id"], "") == card["ranura"] and card["tipo"] == "ropa"))
	check("OverScore: todas CC0-1.0, de overscore_media, humanas y que siguen al cuerpo", cards.all(func(card: Dictionary) -> bool:
		return _is_clean(card) and card["autor"] == "overscore_media"))
	check("OverScore: ninguna cubre otra ranura", cards.all(func(card: Dictionary) -> bool: return card["cubre"].is_empty()))
	var total := 0
	var loaded := true
	for card: Dictionary in cards:
		var node: Node3D = library.load_piece("overscore", card["id"])
		var meshes: Array = [] if node == null else node.find_children("*", "MeshInstance3D", true, false)
		loaded = loaded and meshes.size() == 1 and (meshes[0] as MeshInstance3D).skin != null \
			and (meshes[0] as MeshInstance3D).mesh.get_blend_shape_count() > 0
		if node != null:
			node.free()
		total += FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/overscore").path_join(card["archivo"])).size()
	check("OverScore: load_piece las abre (sha256 bien) con piel y formas", loaded)
	print("  MEDIDA pack overscore: %.2f MB" % (total / 1e6))
	check("OverScore: el pack pesa menos de %d MB" % (OS_MAX_BYTES / 1000000), total < OS_MAX_BYTES)


## Packs rotos: cada uno en su carpeta; scan los rechaza y dice por qué.
func _check_rejected() -> void:
	_clean()
	var glb := FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/base/hair.glb"))
	var good := {"formato": "gamemolde-pack", "version": 1, "id": "bueno", "nombre": "Bueno", "autor": "Prueba",
		"licencia": "CC0-1.0", "piezas": [{"id": "falda", "tipo": "ropa", "ranura": "ropa_piernas", "archivo": "falda.glb",
		"sha256": "0".repeat(64), "sigue_al_cuerpo": true,
		"oculta": {"archivo": "falda_oculta.png", "sha256": "0".repeat(64)}}]}
	var cases := {
		"licencia CC-BY": {"licencia": "CC-BY-4.0"},
		"sin autor": {"autor": ""},
		"versión más nueva": {"version": library_script.VERSION + 1},  # M47b: la 2 ya vale
		"otro formato": {"formato": "otra-cosa"},
		"ranura desconocida": {"piezas": [{"id": "a", "tipo": "ropa", "ranura": "cola", "archivo": "falda.glb"}]},
		"falta el archivo": {"piezas": [{"id": "a", "tipo": "ropa", "ranura": "pelo", "archivo": "no.glb"}]},
		"falta la máscara": {"piezas": [{"id": "a", "tipo": "ropa", "ranura": "pelo", "archivo": "falda.glb",
			"oculta": {"archivo": "no.png", "sha256": ""}}]},
	}
	var n := 0
	for label: String in cases:
		var data := good.duplicate(true)
		data.merge(cases[label], true)
		data["id"] = "p%d" % n
		_write_pack("p%d" % n, data, glb)
		n += 1
	_write_pack("bueno", good, glb)
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([test_root]))
	check("%d packs rotos: %d avisos y fuera" % [cases.size(), cases.size()], warnings.size() == cases.size()
		and library.packs.keys() == ["bueno"], str(library.packs.keys()))
	check("licencia CC-BY: rechazado y el aviso lo dice", warnings.any(func(w: String) -> bool: return w.contains("CC-BY-4.0")))
	check("sha256 que no coincide: load_piece da null", library.load_piece("bueno", "falda") == null)
	check("sha256 de la máscara que no coincide: hide_image da null", library.hide_image("bueno", "falda") == null)
	check("falta la máscara: el aviso lo dice", warnings.any(func(w: String) -> bool: return w.contains("«oculta»")))


## Paso MP.3 (integración): los packs claude_* de godot/packs se leen sin avisos, cada pieza se abre (y su mapa, si lo
## trae) y cada pack pesa lo medido (CLAUDE_MAX_BYTES).
func _check_claude() -> void:
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	check("packs de serie sin avisos (con los %d claude_*)" % CLAUDE_MAX_BYTES.size(), warnings.is_empty(), str(warnings))
	var missing := []
	var heavy := []
	var broken := []
	var maps := 0
	for id: String in CLAUDE_MAX_BYTES:
		if not library.packs.has(id):
			missing.append(id)
			continue
		var folder: String = library.packs[id]["carpeta"]
		var total := 0
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in ["glb", "mapa"]:
				total += FileAccess.get_file_as_bytes(folder.path_join(file)).size()
		if total > CLAUDE_MAX_BYTES[id]:
			heavy.append("%s %d > %d" % [id, total, CLAUDE_MAX_BYTES[id]])
		for card: Dictionary in library.packs[id]["datos"]["piezas"]:
			var node: Node3D = library.load_piece(id, card["id"])
			var ok := node != null and node.find_children("*", "MeshInstance3D", true, false).size() == 1
			if card.has("mapa"):
				maps += 1
				ok = ok and library.map_file(id, card["id"]) != ""
			if not ok:
				broken.append("%s/%s" % [id, card["id"]])
			if node != null:
				node.free()
	print("  MEDIDA packs claude_*: %d, con %d piezas con mapa" % [CLAUDE_MAX_BYTES.size() - missing.size(), maps])
	check("están los %d packs claude_*" % CLAUDE_MAX_BYTES.size(), missing.is_empty(), str(missing))
	check("cada pack claude_* pesa como mucho lo medido", heavy.is_empty(), str(heavy))
	check("cada pieza claude_* se abre con una malla (y su mapa, si lo trae)", broken.is_empty(), str(broken))


## Paso MP.1b: el campo «mapa» de una pieza (PackLibrary.map_file).
func _check_map() -> void:
	_clean()
	var glb := FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/base/hair.glb"))
	var map := "GMMP de prueba".to_utf8_buffer()
	var piece := {"id": "falda", "tipo": "ropa", "ranura": "ropa_piernas", "archivo": "falda.glb", "sigue_al_cuerpo": true}
	var cases := {
		"válido": {"mapa": {"archivo": "falda.mapa", "sha256": _sha(map)}},
		"sha256 que no coincide": {"mapa": {"archivo": "falda.mapa", "sha256": "0".repeat(64)}},
		"sin sigue_al_cuerpo": {"mapa": {"archivo": "falda.mapa", "sha256": _sha(map)}, "sigue_al_cuerpo": false},
		"con corte": {"mapa": {"archivo": "falda.mapa", "sha256": _sha(map)}, "corte": {"de": "falda"}},
		"con derivada": {"mapa": {"archivo": "falda.mapa", "sha256": _sha(map)},
			"derivada": {"mascara": "torso", "separacion": 0.002}},
		"con generador": {"mapa": {"archivo": "falda.mapa", "sha256": _sha(map)}, "generador": {"tipo": "halo"}},
	}
	var folders := {}
	for label: String in cases:
		var card := piece.duplicate(true)
		card.merge(cases[label], true)
		folders[label] = "m%d" % folders.size()
		_write_pack(folders[label], {"formato": "gamemolde-pack", "version": 1, "id": folders[label], "nombre": label,
			"autor": "Prueba", "licencia": "CC0-1.0", "piezas": [card]}, glb)
		var file := FileAccess.open(test_root.path_join(folders[label]).path_join("falda.mapa"), FileAccess.WRITE)
		file.store_buffer(map)
		file.close()
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([test_root]))
	var has := func(label: String) -> bool: return library.packs.has(folders[label])
	var said := func(text: String) -> bool: return warnings.any(func(w: String) -> bool: return w.contains(text))
	check("mapa válido: map_file da su ruta", has.call("válido")
		and library.map_file(folders["válido"], "falda").ends_with("falda.mapa"))
	check("mapa con sha256 que no coincide: map_file da \"\"", has.call("sha256 que no coincide")
		and library.map_file(folders["sha256 que no coincide"], "falda") == "")
	check("mapa sin sigue_al_cuerpo: rechazado y el aviso lo dice", not has.call("sin sigue_al_cuerpo")
		and said.call("«mapa» solo vale en una pieza que sigue al cuerpo"))
	check("mapa con corte: rechazado y el aviso lo dice", not has.call("con corte") and said.call("no vale con «corte»"))
	check("mapa con derivada o generador: rechazados y el aviso lo dice", not has.call("con derivada")
		and not has.call("con generador") and said.call("no vale con «derivada»") and said.call("no vale con «generador»"))
	check("una pieza sin mapa: map_file da \"\"", library.map_file("no_existe", "falda") == "")


## M63: el campo «textura» (usa la PNG de 2×1 que escribe _write_pack).
func _check_texture_field() -> void:
	_clean()
	var glb := FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/base/hair.glb"))
	var png := "falda_oculta.png"
	var cases := {"válido": {}, "sha256 que no coincide": {"sha256": "0".repeat(64)}, "sin archivo": {"archivo": "no.png"},
		"con corte": {"corte": {"de": "falda"}}}
	var folders := {}
	for label: String in cases:
		folders[label] = "t%d" % folders.size()
		_write_pack(folders[label], {}, glb)
		var card := {"id": "falda", "tipo": "pelo", "ranura": "pelo", "archivo": "falda.glb", "sigue_al_cuerpo": true,
			"textura": {"archivo": png, "sha256": FileAccess.get_sha256(test_root.path_join(folders[label]).path_join(png))}}
		if cases[label].has("corte"):
			card["corte"] = cases[label]["corte"]
		else:
			card["textura"].merge(cases[label], true)
		_write_pack(folders[label], _pack(folders[label], card), glb)
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([test_root]))
	var has := func(label: String) -> bool: return library.packs.has(folders[label])
	var said := func(text: String) -> bool: return warnings.any(func(w: String) -> bool: return w.contains(text))
	var image: Image = library.texture(folders["válido"], "falda") if has.call("válido") else null
	check("textura válida: texture da la imagen en RGB8", image != null and image.get_format() == Image.FORMAT_RGB8
		and image.get_size() == Vector2i(2, 1))
	check("textura con sha256 que no coincide: texture da null", has.call("sha256 que no coincide")
		and library.texture(folders["sha256 que no coincide"], "falda") == null)
	check("textura sin archivo o con corte: rechazadas y el aviso lo dice", not has.call("sin archivo")
		and not has.call("con corte") and said.call("«textura» no es válida") and said.call("«textura» no vale con «corte»"),
		str(warnings))
	check("una pieza sin textura: texture da null", library.texture(folders["válido"], "no_existe") == null)


static func _sha(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


## Paso MZ.2: el campo «zonas».
func _check_zones() -> void:
	_clean()
	var glb := FileAccess.get_file_as_bytes(root_dir.path_join("godot/packs/base/hair.glb"))
	var piece := {"id": "casco", "tipo": "accesorio", "ranura": "accesorio", "archivo": "falda.glb", "color": [0.2, 0.3, 0.4]}
	var good := piece.duplicate(true)
	good["zonas"] = [{"codigo": [0, 0, 0], "nombre": "Carcasa", "material": "plastico", "color": [1, 0, 0]},
		{"codigo": [1, 0, 0]}]
	var cases := {"repetido": [{"codigo": [0, 0, 0]}, {"codigo": [0, 0, 0]}], "no 0/1": [{"codigo": [2, 0, 0]}],
		"más de 8": [], "color mal": [{"codigo": [0, 0, 0], "color": [1, 0]}], "sin código": [{"nombre": "x"}]}
	for i in 9:
		cases["más de 8"].append({"codigo": [i % 2, (i / 2) % 2, (i / 4) % 2]})
	var n := 0
	for label: String in cases:
		var broken := piece.duplicate(true)
		broken["zonas"] = cases[label]
		_write_pack("z%d" % n, _pack("z%d" % n, broken), glb)
		n += 1
	_write_pack("zonas", _pack("zonas", good), glb)
	var library = library_script.new()
	var warnings: Array = library.scan(PackedStringArray([test_root]))
	check("zonas rotas: %d avisos y fuera" % cases.size(), warnings.size() == cases.size() and library.packs.keys() == ["zonas"],
		str(warnings))
	var zones: Array = library.piece("zonas", "casco").get("zonas", [])
	check("zonas: la que falta toma nombre, «tela» y el color de la pieza", zones.size() == 2
		and zones[0]["material"] == "plastico" and zones[1]["material"] == "tela" and zones[1]["nombre"] == "Zona 1"
		and zones[1]["color"] == [0.2, 0.3, 0.4], str(zones))
	check("zone_code: r + 2g + 4b", library_script.zone_code([1, 0, 1]) == 5 and library_script.zone_code([0, 1, 0]) == 2)
	_clean()


func _pack(id: String, card: Dictionary) -> Dictionary:
	return {"formato": "gamemolde-pack", "version": 1, "id": id, "nombre": id, "autor": "Prueba", "licencia": "CC0-1.0",
		"piezas": [card]}


func _write_pack(folder: String, data: Dictionary, glb: PackedByteArray) -> void:
	var path := test_root.path_join(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path.path_join("pack.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	file = FileAccess.open(path.path_join("falda.glb"), FileAccess.WRITE)
	file.store_buffer(glb)
	file.close()
	var image := Image.create(2, 1, false, Image.FORMAT_RGBA8)  # paso 12.1b: máscara de la ficha (sha256 mal)
	image.save_png(path.path_join("falda_oculta.png"))


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(test_root):
		return
	for folder: String in DirAccess.get_directories_at(test_root):
		for file: String in DirAccess.get_files_at(test_root.path_join(folder)):
			DirAccess.remove_absolute(test_root.path_join(folder).path_join(file))
		DirAccess.remove_absolute(test_root.path_join(folder))
