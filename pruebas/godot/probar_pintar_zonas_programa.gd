extends SceneTree
# M61c3 y M61c4 (ruta/pasos/M61c_pintar_zonas.md): pintar zonas con el programa entero (main.gd). El casco felino de
# serie: «Zonas ▾» trae la fila «Pintar»; «Zona nueva» da la 8 y crea el mapa; un trazo sobre el casco pone la 8 en el
# mapa del material; Deshacer quita el trazo y luego la zona (y el mapa); Rehacer los devuelve; el proyecto guarda el
# mapa y, al reabrirlo, vuelve igual (bytes) con su zona; un mapa mal escrito, aviso y sin él; el .glb sale con
# «_mapa». Las piezas sin «zonas» (MakeHuman) y sin UV (escudo) no se pintan.
# Igual byte a byte sin pintar: el .glb y la entrada del .gmolde del casco de serie (las referencias de M61b3/F124).
# Uso: (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_pintar_zonas_programa.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
#   Con ventana (bateria.sh, CON_VENTANA) mira además la textura del material; sin ella (--headless), todo lo demás.
# Que detecta el fallo: en ProjectIO.worn_pieces, no guardar «mapa_zonas» -> «Deshacer quita el trazo» (y no llega a
# reabrirlo); en body_view.continue_zone_stroke, no llamar a update -> «el trazo, en la textura del material» (con ventana).

const ProjectIO := preload("res://../../godot/app/project_io.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const KEY := "claude_cascos_felinos_v2/casco_felino_v2"
const OUT := "user://prueba_pintar_zonas_programa.glb"
const REF_GLB := "05020dea4f0e0c544a817c556296ce829a896bc919de68cb6cb9c4c00a691b9c"  # = probar_mapa_zonas_programa
const REF_GMOLDE := "c5814ac3104cd9e12b62b642658e0ce0e3865a7557738b7c6fca3da49e2c62e3"
const NOT_PAINTABLE := ["makehuman/", "claude_escudos/"]  # sin «zonas»; sin UV
const CHECKS := 17  # sin ventana, 16 (+1: el pincel se apaga al cambiar de herramienta): la textura del material no se puede leer (renderizador de mentira)

var failures := 0
var checks := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check_same(main, view)
	_check_not_paintable(view)
	check("el casco se pone y se puede pintar", view.set_piece(KEY.get_base_dir(), KEY.get_file(), true) and view.can_paint_zones(KEY))
	var panel = main.piece_panels.values().filter(func(p) -> bool: return p.zone_buttons.has(KEY))[0]
	panel.show_zones(KEY, true)
	check("«Zonas ▾» trae la fila «Pintar»", panel.zone_boxes[KEY].get_node_or_null("Pintar") != null)
	check("«Zona nueva» da la 8 y crea el mapa", panel.add_zone(KEY) == 8 and view.zones_of(KEY).has(8)
		and view.painted_map(KEY) != null)
	var before: PackedByteArray = view.painted_map(KEY).get_data()
	panel._start_painting(KEY)
	await process_frame
	_stroke(view)
	var after: Image = view.painted_map(KEY)
	var painted := after.get_data().count(8)
	check("el trazo pone la 8 en el mapa", painted > 0, "%d píxeles" % painted)
	var material := view.meshes_of(KEY)[0].material_override as ShaderMaterial
	if DisplayServer.get_name() != "headless":
		check("el trazo, en la textura del material",
			(material.get_shader_parameter("zone_map") as Texture2D).get_image().get_data().count(8) == painted)
	main.editor.undo()
	check("Deshacer quita el trazo", view.painted_map(KEY) != null and view.painted_map(KEY).get_data() == before)
	main.editor.undo()
	check("Deshacer otra vez quita la zona y el mapa", not view.zones_of(KEY).has(8) and view.painted_map(KEY) == null)
	main.editor.redo()
	main.editor.redo()
	check("Rehacer los devuelve", view.zones_of(KEY).has(8) and view.painted_map(KEY) != null
		and view.painted_map(KEY).get_data().count(8) == painted)
	_check_project(view, painted)
	_check_export(view)
	panel._start_painting(KEY)
	main.select_tool("materiales")  # interfaz B: el panel vive oculto; cambiar de herramienta apaga el pincel
	check("cambiar de herramienta apaga el pincel", panel.painting == "" and view.zone_brush.is_empty())
	panel._stop_painting()
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	var expected := CHECKS if DisplayServer.get_name() != "headless" else CHECKS - 1
	check("se hicieron las %d comprobaciones" % expected, checks == expected, str(checks))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Un trazo corto sobre el centro del casco, como con el ratón (pulsar, mover, soltar).
func _stroke(view) -> void:
	var mesh: MeshInstance3D = view.meshes_of(KEY)[0]
	var center: Vector3 = (mesh.global_transform * mesh.get_aabb()).get_center()
	var at: Vector2 = view.camera.unproject_position(center)
	var start := Time.get_ticks_msec()
	var began: bool = view.begin_zone_stroke(at)
	print("  MEDIDA empezar un trazo: %d ms (rayo: refresh %d ms)" % [Time.get_ticks_msec() - start, view.paint_ray.refresh_ms])
	for k in 5:
		view.continue_zone_stroke(at + Vector2(2 * k, 0))
	view.end_zone_stroke()
	if not began:
		print("  (el trazo no tocó el casco en ", at, ")")


## Sin pintar, como antes de M61c.
func _check_same(main: Control, view) -> void:
	view.set_piece(KEY.get_base_dir(), KEY.get_file(), true)
	view.set_zone_color(KEY, 2, Color(0, 0, 1))
	view.set_zone_material(KEY, 1, "metal")
	view.export_glb(OUT)
	check("sin pintar: el .glb del casco, igual que antes (sha256)", FileAccess.get_sha256(OUT) == REF_GLB, FileAccess.get_sha256(OUT))
	var project: Dictionary = ProjectIO.build("user://ref.gmolde", view, main.editor.values, {})
	var piece_text := JSON.stringify(project["personajes"][0]["piezas"], "", true, true)
	check("sin pintar: la entrada del .gmolde, igual que antes", piece_text.sha256_text() == REF_GMOLDE, piece_text.sha256_text())
	view.set_piece(KEY.get_base_dir(), KEY.get_file(), false)


func _check_not_paintable(view) -> void:
	var refused := 0
	for prefix: String in NOT_PAINTABLE:
		for card: Dictionary in view.library.pieces("accesorio", view.SPECIES) + view.library.pieces("ropa", view.SPECIES):
			var key: String = card["pack"].path_join(card["id"])
			if key.begins_with(prefix) and view.set_piece(card["pack"], card["id"], true):
				refused += 0 if view.can_paint_zones(key) else 1
				view.set_piece(card["pack"], card["id"], false)
				break
	check("una de MakeHuman (sin «zonas») y un escudo (sin UV) no se pintan", refused == 2, str(refused))


func _check_project(view, painted: int) -> void:
	var start := Time.get_ticks_msec()
	var worn: Array = ProjectIO.worn_pieces(view)
	print("  MEDIDA guardar las piezas con el mapa pintado: %d ms" % (Time.get_ticks_msec() - start))
	var project := ProjectFile.new_project("p", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = worn
	var text := ProjectFile.to_text(project)
	var map: PackedByteArray = view.painted_map(KEY).get_data()
	view.set_piece(KEY.get_base_dir(), KEY.get_file(), false)
	var loaded: Dictionary = ProjectFile.from_text(text)
	var warnings: Array[String] = ProjectIO.wear_pieces(view, loaded["proyecto"]["personajes"][0]["piezas"])
	check("al reabrirlo, el mismo mapa y su zona 8", warnings.is_empty() and loaded["avisos"].is_empty()
		and view.painted_map(KEY) != null and view.painted_map(KEY).get_data() == map and view.zones_of(KEY).has(8),
		str(warnings + loaded["avisos"]))
	check("el texto del proyecto lleva «mapa_zonas»", text.contains("\"mapa_zonas\""))
	var broken: Dictionary = loaded["proyecto"].duplicate(true)
	broken["personajes"][0]["piezas"][0]["mapa_zonas"] = Marshalls.raw_to_base64(PackedByteArray([1, 2, 3]))
	var again: Dictionary = ProjectFile.from_text(ProjectFile.to_text(broken))
	check("un mapa mal escrito: aviso al leerlo", again["avisos"].any(func(w: String) -> bool: return w.contains("mapa_zonas")),
		str(again["avisos"]))
	ProjectIO.wear_pieces(view, loaded["proyecto"]["personajes"][0]["piezas"])  # vuelve el bueno para exportar


func _check_export(view) -> void:
	check("se exporta", view.export_glb(OUT) == OK)
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var json: Dictionary = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())
	var names: Array = json.get("materials", []).map(func(m: Dictionary) -> String: return m.get("name", ""))
	check("el .glb lleva las zonas pintadas horneadas («_mapa»)", names.any(func(n: String) -> bool: return n.ends_with("_mapa")),
		str(names))
