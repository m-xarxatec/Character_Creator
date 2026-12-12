extends SceneTree
# Paso M61b3a (ruta/pasos/M61b_mas_zonas.md §M61b3): el formato del mapa de zonas, sin el programa.
# - pack.json: hasta 32 «zonas», «codigo» [r, g, b] o entero 0–31 (8–31 solo con «mapa_zonas»); «mapa_zonas» con su
#   archivo, solo con «zonas» y no con «corte». Cada pack roto se rechaza con su motivo.
# - PackLibrary.zone_map: el PNG (gris o color) en R8 con sus ids; sha256 cambiado, más de 2048 px, no PNG o un id que no
#   está en «zonas», con error.
# - .gmolde: «codigo» entero 0–31 además de [r, g, b]; 32, 2,5 o 33 zonas se quitan con aviso; proyecto_v1.gmolde sale
#   con el mismo texto que antes de M61b3.
# Packs hechos aquí, en user://prueba_pack_mapa_zonas (se borra al acabar), con el .glb del casco felino de serie.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_pack_mapa_zonas.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en PackLibrary._check_zones, «> PieceShader.ZONES» → «> 8» -> falla «pack con 12 zonas…».

const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const PackLibrary := preload("res://../../godot/addons/creador/pack_library.gd")
const ROOT := "user://prueba_pack_mapa_zonas"
const GLB := "res://../../godot/packs/claude_cascos_felinos_v2/casco_felino_v2.glb"
const V1 := "res://datos/proyecto_v1.gmolde"
const V1_SHA := "70cb57a9addeb2cfc80aef639c41c004ebb51e9af76708b36f7ce03288c255c0"  # medido antes de M61b3
const CHECKS := 17  # las de arriba, contadas
const IDS := [0, 1, 3, 5, 7, 8, 9, 12, 16, 20, 24, 31]  # las 12 zonas del pack bueno (franjas del mapa)

var failures := 0
var checks := 0  # sin todas, la prueba no pasa (un error de script corta una función sin FALLO)


func _initialize() -> void:
	_clean()
	_check_good()
	_check_broken()
	_check_map_errors()
	_check_project()
	_clean()
	check("se hicieron las %d comprobaciones" % CHECKS, checks == CHECKS, str(checks))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Las 12 zonas: las 0–7 con [r, g, b] (salvo la 7, entera) y las demás enteras.
func _zones() -> Array:
	var zones := []
	for id: int in IDS:
		zones.append({"codigo": [id & 1, (id >> 1) & 1, (id >> 2) & 1] if id < 7 else id, "nombre": "Z%d" % id})
	return zones


## Mapa en franjas de x, un id por franja; gris (L8) o en color (el id en el rojo).
func _map(ids: Array, width := 48, format := Image.FORMAT_L8) -> Image:
	var map := Image.create(width, 4, false, format)
	for x in width:
		var id: int = ids[x * ids.size() / width]
		map.fill_rect(Rect2i(x, 0, 1, 4), Color8(id, 0 if format == Image.FORMAT_L8 else 77, 0))
	return map


## Escribe un pack de una pieza (copia del casco) con lo de extra en su ficha y, si se da, su mapa zonas.png.
func _write(id: String, extra: Dictionary, png := PackedByteArray()) -> String:
	var folder := ROOT.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.copy_absolute(GLB, folder.path_join("casco.glb"))
	if not png.is_empty():
		var file := FileAccess.open(folder.path_join("zonas.png"), FileAccess.WRITE)
		file.store_buffer(png)
		file.close()
	var card := {"id": "casco", "tipo": "accesorio", "ranura": "cabeza", "archivo": "casco.glb"}
	card.merge(extra, true)
	var data := {"formato": "gamemolde-pack", "version": 1, "id": id, "nombre": id, "autor": "Prueba",
		"licencia": "CC0-1.0", "piezas": [card]}
	var file := FileAccess.open(folder.path_join("pack.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	return folder


func _with_map(zones: Array, png: PackedByteArray, sha := "") -> Dictionary:
	return {"zonas": zones, "mapa_zonas": {"archivo": "zonas.png", "sha256": sha if sha != "" else _sha(png)}}


func _sha(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()


func _scan() -> Dictionary:
	var library := PackLibrary.new()
	var warnings := library.scan(PackedStringArray([ROOT]))
	return {"library": library, "warnings": warnings}


func _check_good() -> void:
	var gray := _map(IDS).save_png_to_buffer()
	_write("bueno", _with_map(_zones(), gray), gray)
	var read := _scan()
	var library: PackLibrary = read["library"]
	check("pack con 12 zonas (códigos [r, g, b] y enteros) y mapa: aceptado", read["warnings"].is_empty()
		and library.packs.has("bueno"), str(read["warnings"]))
	if not library.packs.has("bueno"):
		return
	var codes: Array = library.piece("bueno", "casco")["zonas"].map(func(z: Dictionary) -> int: return PackLibrary.zone_code(z["codigo"]))
	check("los códigos se leen como 0–31", codes == IDS, str(codes))
	var map: Dictionary = library.zone_map("bueno", "casco")
	var image: Image = map["imagen"]
	check("zone_map: R8 con los ids pintados", map["error"] == "" and image != null and image.get_format() == Image.FORMAT_R8
		and image.get_data() == _map(IDS).get_data(), str(map["error"]))
	var rgba: Dictionary = PackLibrary.read_zone_map(_map(IDS, 48, Image.FORMAT_RGBA8).save_png_to_buffer(), _codes(IDS))
	check("un PNG en color da lo mismo que el gris (manda el rojo)", rgba["imagen"] != null
		and rgba["imagen"].get_data() == _map(IDS).get_data(), str(rgba["error"]))
	var big := _map(IDS, 1024)
	big.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
	var png := big.save_png_to_buffer()
	var start := Time.get_ticks_usec()
	var measured: Dictionary = PackLibrary.read_zone_map(png, _codes(IDS))
	print("  MEDIDA leer y comprobar un mapa de 1024²: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	check("el mapa de 1024² vale", measured["error"] == "", measured["error"])
	_write("sin_mapa", {"zonas": [{"codigo": [0, 0, 0]}, {"codigo": 5}]})
	library = _scan()["library"]
	check("sin «mapa_zonas», zone_map no da nada", library.zone_map("sin_mapa", "casco") == {"imagen": null, "error": ""})


func _codes(ids: Array) -> Dictionary:
	var codes := {}
	for id: int in ids:
		codes[id] = true
	return codes


func _check_broken() -> void:
	_clean()
	var png := _map([0, 9]).save_png_to_buffer()
	var many := []
	for id in 32:
		many.append({"codigo": id})
	many.append({"codigo": [1, 1, 1]})
	var cases := {
		"código 32": _with_map([{"codigo": 32}], png),
		"código 3,5": _with_map([{"codigo": 3.5}], png),
		"33 zonas": _with_map(many, png),
		"repetido entre formas": _with_map([{"codigo": [0, 0, 1]}, {"codigo": 4}], png),
		"zona 12 sin mapa": {"zonas": [{"codigo": 12}]},
		"mapa sin zonas": {"mapa_zonas": {"archivo": "zonas.png", "sha256": ""}},
		"mapa con corte": _with_map([{"codigo": 9}], png).merged({"corte": {"de": "otra"}}),
		"falta el PNG": {"zonas": [{"codigo": 9}], "mapa_zonas": {"archivo": "no_esta.png", "sha256": ""}},
	}
	var index := 0
	for label: String in cases:
		_write("roto_%d" % index, cases[label], png)
		index += 1
	var read := _scan()
	check("%d packs rotos: %d avisos y ninguno dentro" % [cases.size(), cases.size()],
		read["warnings"].size() == cases.size() and read["library"].packs.is_empty(), "\n    " + "\n    ".join(read["warnings"]))
	_clean()


func _check_map_errors() -> void:
	var zones := [{"codigo": [0, 0, 0]}, {"codigo": 9}]
	var good := _map([0, 9]).save_png_to_buffer()
	var cases := {
		"sha256 cambiado": [_with_map(zones, good, "0".repeat(64)), good],
		"más de 2048 px": [{}, _map([0, 9], 2049).save_png_to_buffer()],
		"id 40": [{}, _map([0, 40]).save_png_to_buffer()],
		"id 7 no declarado": [{}, _map([0, 7, 9]).save_png_to_buffer()],
		"no es un PNG": [{}, "no soy un png".to_utf8_buffer()],
	}
	var index := 0
	for label: String in cases:
		var extra: Dictionary = cases[label][0] if not cases[label][0].is_empty() else _with_map(zones, cases[label][1])
		_write("mapa_%d" % index, extra, cases[label][1])
		index += 1
	var library: PackLibrary = _scan()["library"]
	index = 0
	for label: String in cases:
		var map: Dictionary = library.zone_map("mapa_%d" % index, "casco")
		check("zone_map con %s: sin imagen y con el motivo" % label, map["imagen"] == null and map["error"] != "", map["error"])
		index += 1
	_clean()


func _check_project() -> void:
	var zones := [{"codigo": [1, 0, 0], "material": "metal", "color": [1, 0, 0]}, {"codigo": 20, "material": "tela", "color": [0, 1, 0]},
		{"codigo": 31.0, "material": "tela", "color": [0, 0, 1]}]
	var read := ProjectFile.from_dict(_project(zones))
	check("proyecto: códigos enteros 0–31 y [r, g, b], sin avisos", read["error"] == "" and read["avisos"].is_empty()
		and read["proyecto"]["personajes"][0]["piezas"][0].get("zonas", []).size() == 3, str(read.get("avisos")))
	var many := []
	for id in 33:
		many.append({"codigo": id % 32, "material": "tela", "color": [1, 1, 1]})
	for label: String in ["32", "2,5", "33 zonas"]:
		var bad: Array = many if label == "33 zonas" else [{"codigo": 32 if label == "32" else 2.5, "material": "tela", "color": [1, 1, 1]}]
		read = ProjectFile.from_dict(_project(bad))
		check("proyecto: código %s, se quita con aviso" % label if label != "33 zonas" else "proyecto: 33 zonas, se quitan con aviso",
			read["error"] == "" and read["avisos"].size() == 1 and not read["proyecto"]["personajes"][0]["piezas"][0].has("zonas"),
			str(read.get("avisos")))
	var v1 := ProjectFile.from_text(FileAccess.get_file_as_string(V1))
	check("proyecto_v1.gmolde: el mismo texto que antes de M61b3", ProjectFile.to_text(v1["proyecto"]).sha256_text() == V1_SHA)


func _project(zones: Array) -> Dictionary:
	return {"formato": "gamemolde-proyecto", "version": 1, "personajes": [{"id": "p", "preset": {"version": 1, "especie": "humana"},
		"piezas": [{"pack": "a", "pieza": "b", "hueso": "Root", "zonas": zones}]}]}


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(ROOT):
		return
	for folder: String in DirAccess.get_directories_at(ROOT):
		for name: String in DirAccess.get_files_at(ROOT.path_join(folder)):
			DirAccess.remove_absolute(ROOT.path_join(folder).path_join(name))
		DirAccess.remove_absolute(ROOT.path_join(folder))
	DirAccess.remove_absolute(ROOT)
