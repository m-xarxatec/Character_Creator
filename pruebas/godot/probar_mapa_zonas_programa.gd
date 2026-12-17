extends SceneTree
# Paso M61b3b (ruta/pasos/M61b_mas_zonas.md §M61b3): una pieza de pack con «mapa_zonas», con el programa entero (main.gd).
# Pack de prueba user://packs/prueba_mapa_zonas: el casco felino de serie con un mapa de franjas de u (zonas 0, 3, 12,
# 9 cristal, 20 neón y 31 metal). Puesta: el mapa en el material y sus 6 zonas; «Zonas ▾» da 6 filas; el color de la 20
# va al índice 20 del shader; el proyecto guarda la 3 como [1, 1, 0] y la 20 como 20 y, al reabrirlo, vuelve su color;
# el .glb sale con «_mapa» y «_zona9»; con el PNG cambiado (sha256), sin mapa.
# Igual byte a byte que antes de M61b3: el .glb y el .gmolde del casco de serie (7 zonas, sin mapa).
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_mapa_zonas_programa.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en body_view._set_zones, no llamar a _zone_map -> «el mapa, en el material»; en
# ProjectIO.worn_zones, siempre [r, g, b] -> «el proyecto guarda la 20 como 20».
# Con «-- --guardar» el pack se queda en los packs del editor (app_userdata/GameMolde/packs) para probarlo a mano.

const ProjectIO := preload("res://../../godot/app/project_io.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const SOURCE := "res://../../godot/packs/claude_cascos_felinos_v2"
const SERIES := "claude_cascos_felinos_v2/casco_felino_v2"
const PACK := "prueba_mapa_zonas"
const PIECE := "casco_felino_v2"
const FOLDER := "user://packs/" + PACK
const OUT := "user://prueba_mapa_zonas_programa.glb"
const SIZE := 256  # lado del mapa
const STRIPES := [[0, 0.0, "Carcasa", "tela"], [3, 0.1, "Franja", "tela"], [12, 0.2, "Orejas", "tela"],
	[9, 1.0 / 3.0, "Visera", "cristal"], [20, 2.0 / 3.0, "Neón", "neon"], [31, 0.85, "Metal", "metal"]]  # id, u inicial…
const REF_GLB := "05020dea4f0e0c544a817c556296ce829a896bc919de68cb6cb9c4c00a691b9c"  # medido antes de M61b3; al día el 2026-12-17: D11 añade las formas corr_* del hombro y M47a quita las expresiones del casco; M47b, el casco sin formas (pack v2: redondeo, ≤ 0,00012 mm)
const REF_GMOLDE := "c5814ac3104cd9e12b62b642658e0ce0e3865a7557738b7c6fca3da49e2c62e3"  # F124: la entrada del casco en el .gmolde (7 zonas, sin mapa; 2026-12-16)
const CHECKS := 12

var failures := 0
var checks := 0


func _initialize() -> void:
	_remove(FOLDER)
	_write_pack()
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check_same(main, view)
	var key := PACK + "/" + PIECE
	check("el casco con mapa se pone", view.set_piece(PACK, PIECE, true))
	if view.is_on(key):
		var mesh: MeshInstance3D = view.meshes_of(key)[0]
		var material := mesh.material_override as ShaderMaterial
		check("el mapa, en el material", material.get_shader_parameter("has_zone_map") == true
			and material.get_shader_parameter("zone_map") != null)
		var codes: Array = view.zones_of(key).keys()
		codes.sort()
		check("sus 6 zonas", codes == [0, 3, 9, 12, 20, 31], str(codes))
		_check_panel(main, key)
		view.set_zone_color(key, 20, Color(0.1, 0.9, 0.2))
		check("el color de la 20, en el índice 20 del shader",
			(material.get_shader_parameter("zone_color") as PackedColorArray)[20].is_equal_approx(Color(0.1, 0.9, 0.2)))
		_check_project(view, key)
		_check_export(view)
		_check_changed(view, key)
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	if "--guardar" in OS.get_cmdline_user_args():
		_keep()
	_remove(FOLDER)
	check("se hicieron las %d comprobaciones" % CHECKS, checks == CHECKS, str(checks))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## El pack: el pack.json del de serie con otro id, las 6 zonas y el mapa; el mismo .glb.
func _write_pack() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute(SOURCE.path_join(PIECE + ".glb"), FOLDER.path_join(PIECE + ".glb"))
	_map().save_png(FOLDER.path_join("zonas.png"))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE.path_join("pack.json")))
	data["id"] = PACK
	data["nombre"] = "Prueba: mapa de zonas"
	data["licencia"] = "propia"
	var card: Dictionary = data["piezas"][0]
	card["nombre"] = "Casco con mapa de zonas (prueba)"
	card["zonas"] = STRIPES.map(func(s: Array) -> Dictionary:
		return {"codigo": [s[0] & 1, (s[0] >> 1) & 1, (s[0] >> 2) & 1] if s[0] < 8 else s[0], "nombre": s[2], "material": s[3]})
	card["mapa_zonas"] = {"archivo": "zonas.png", "sha256": FileAccess.get_sha256(FOLDER.path_join("zonas.png"))}
	data["piezas"] = [card]
	var file := FileAccess.open(FOLDER.path_join("pack.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data, " "))
	file.close()


## Franjas de u (gris: id = valor).
func _map() -> Image:
	var map := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	for x in SIZE:
		var id := 0
		for stripe: Array in STRIPES:
			if (x + 0.5) / SIZE >= stripe[1]:
				id = stripe[0]
		map.fill_rect(Rect2i(x, 0, 1, SIZE), Color8(id, id, id))
	return map


## El casco de serie, con un color y un material cambiados: el .glb y el .gmolde, como antes de M61b3.
func _check_same(main: Control, view) -> void:
	view.set_piece(SERIES.get_base_dir(), SERIES.get_file(), true)
	view.set_zone_color(SERIES, 2, Color(0, 0, 1))
	view.set_zone_material(SERIES, 1, "metal")
	view.export_glb(OUT)
	check("el .glb del casco de serie, igual que antes (sha256)", FileAccess.get_sha256(OUT) == REF_GLB, FileAccess.get_sha256(OUT))
	var project: Dictionary = ProjectIO.build("user://ref.gmolde", view, main.editor.values, {})
	project["miniatura"] = ""
	project["programa"] = ""
	var piece_text := JSON.stringify(project["personajes"][0]["piezas"], "", true, true)  # F124: solo la pieza (el resto crece con cada deslizador)
	check("el .gmolde del casco de serie, igual que antes", piece_text.sha256_text() == REF_GMOLDE, piece_text.sha256_text())
	view.set_piece(SERIES.get_base_dir(), SERIES.get_file(), false)


func _check_panel(main: Control, key: String) -> void:
	var panels: Array = main.piece_panels.values().filter(func(p) -> bool: return p.zone_buttons.has(key))
	if panels.size() != 1:
		check("su pestaña tiene «Zonas»", false)
		return
	panels[0].show_zones(key, true)
	var rows: int = panels[0].zone_boxes[key].get_child_count() if panels[0].zone_boxes.has(key) else 0
	rows -= 1 if panels[0].zone_boxes.has(key) and panels[0].zone_boxes[key].has_node("Pintar") else 0  # M61c: sin «Pintar»
	check("«Zonas ▾»: una fila por zona (6)", rows == 6, str(rows))
	panels[0].show_zones(key, false)


func _check_project(view, key: String) -> void:
	var worn: Array = ProjectIO.worn_pieces(view).filter(func(p: Dictionary) -> bool: return p["pack"] == PACK)
	var zones: Array = worn[0].get("zonas", []) if worn.size() == 1 else []
	var codes: Array = zones.map(func(z: Dictionary) -> Variant: return z["codigo"])
	check("el proyecto guarda la 3 como [1, 1, 0] y la 20 como 20", codes == [[0, 0, 0], [1, 1, 0], 9, 12, 20, 31], str(codes))
	var project := ProjectFile.new_project("p", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = worn
	var loaded: Dictionary = ProjectFile.from_text(ProjectFile.to_text(project))
	view.set_zone_color(key, 20, Color(1, 1, 1))
	var warnings: Array[String] = ProjectIO.wear_pieces(view, loaded["proyecto"]["personajes"][0]["piezas"])
	check("al reabrirlo, vuelve el color de la 20", warnings.is_empty() and loaded["avisos"].is_empty()
		and view.get_zone_color(key, 20).is_equal_approx(Color(0.1, 0.9, 0.2)), str(warnings + loaded["avisos"]))


func _check_export(view) -> void:
	check("se exporta", view.export_glb(OUT) == OK)
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var json: Dictionary = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())
	var names: Array = json.get("materials", []).map(func(m: Dictionary) -> String: return m.get("name", ""))
	check("el .glb lleva las zonas opacas horneadas y el cristal aparte",
		names.any(func(n: String) -> bool: return n.ends_with("_mapa")) and names.any(func(n: String) -> bool: return n.ends_with("_zona9")),
		str(names))


## Con el PNG cambiado (no coincide el sha256), la pieza se pone sin mapa.
func _check_changed(view, key: String) -> void:
	view.set_piece(PACK, PIECE, false)
	var png := FileAccess.get_file_as_bytes(FOLDER.path_join("zonas.png"))
	var image := _map()
	image.set_pixel(0, 0, Color8(3, 3, 3))
	image.save_png(FOLDER.path_join("zonas.png"))
	var on: bool = view.set_piece(PACK, PIECE, true)
	var material := view.meshes_of(key)[0].material_override as ShaderMaterial if on else null
	check("con el PNG cambiado: se pone, sin mapa", on and material.get_shader_parameter("has_zone_map") != true)
	var file := FileAccess.open(FOLDER.path_join("zonas.png"), FileAccess.WRITE)
	file.store_buffer(png)
	file.close()


## «-- --guardar»: copia el pack a los packs del editor (otro user://: el del proyecto GameMolde).
func _keep() -> void:
	var target := OS.get_user_data_dir().get_base_dir().path_join("GameMolde/packs").path_join(PACK)
	DirAccess.make_dir_recursive_absolute(target)
	for name: String in DirAccess.get_files_at(FOLDER):
		DirAccess.copy_absolute(FOLDER.path_join(name), target.path_join(name))
	print("  pack guardado en ", target)


func _remove(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
