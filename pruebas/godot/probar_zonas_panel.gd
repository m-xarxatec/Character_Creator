extends SceneTree
# Paso MZ.4: panel de zonas, materiales propios y zonas en el .gmolde, con el programa entero (main.gd) y el casco
# felino de serie (claude_cascos_felinos_v2, con «zonas» desde MZ.3).
# - Formato: «zonas» de una pieza y «materiales» del proyecto, opcionales; mal escritos se quitan con aviso.
# - Panel: «Zonas» solo con la pieza puesta; una fila por zona; color y material cambian la zona; «Editar» avisa.
# - Editor: guardar un material de serie desde una zona pasa la zona a la copia «(mío)» y la pinta; borrar uno propio
#   devuelve sus zonas al de serie; renombrar.
# - Proyecto: guarda las zonas y el material propio completo; al abrirlo donde ese material no existe, se añade.
# Los materiales propios van a una carpeta de prueba (se borra al acabar).
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_zonas_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en ProjectIO.worn_pieces, quitar el bloque «zonas» -> fallan las de «proyecto».

const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const ProjectIO := preload("res://../../godot/app/project_io.gd")
const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")
const PACK := "claude_cascos_felinos_v2"
const PIECE := "casco_felino_v2"
const MATERIALS_DIR := "user://prueba_zonas_materiales"

var failures := 0


func _initialize() -> void:
	_clean()
	_check_format()
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	view.materials.user_dir = MATERIALS_DIR
	var key := PACK + "/" + PIECE
	check("el casco se pone", view.set_piece(PACK, PIECE, true))
	var panel = main.piece_panels.values().filter(func(p) -> bool: return p.zone_buttons.has(key))
	check("su pestaña tiene «Zonas»", panel.size() == 1)
	if panel.size() == 1 and view.is_on(key):
		_check_panel(main, view, panel[0], key)
		_check_editor(main, view, key)
		_check_project(view, key)
	main.free()
	_clean()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_format() -> void:
	var piece := {"pack": "a", "pieza": "b", "hueso": "Root", "zonas": [{"codigo": [1, 0, 0], "material": "metal", "color": [1, 0, 0]}]}
	var base := {"formato": "gamemolde-proyecto", "version": 1, "personajes": [{"id": "p", "preset": {"version": 1, "especie": "humana"},
		"piezas": [piece]}], "materiales": [{"id": "x"}]}
	var good := ProjectFile.from_dict(base.duplicate(true))
	check("formato: «zonas» y «materiales» se aceptan sin avisos", good["error"] == "" and good["avisos"].is_empty()
		and good["proyecto"]["personajes"][0]["piezas"][0].has("zonas"), str(good.get("avisos")))
	var bad := base.duplicate(true)
	bad["personajes"][0]["piezas"][0]["zonas"] = [{"codigo": [1, 0], "material": "metal", "color": [1, 0, 0]}]
	bad["materiales"] = {"x": 1}
	var read := ProjectFile.from_dict(bad)
	check("formato: mal escritos se quitan con aviso", read["error"] == "" and read["avisos"].size() == 2
		and not read["proyecto"]["personajes"][0]["piezas"][0].has("zonas") and not read["proyecto"].has("materiales"), str(read.get("avisos")))


func _check_panel(main: Control, view, panel, key: String) -> void:
	panel.show_zones(key, true)
	var box: VBoxContainer = panel.zone_boxes.get(key)
	var rows: int = box.get_child_count() - (1 if box.has_node("Pintar") else 0) if box != null else 0  # M61c: sin «Pintar»
	check("panel: una fila por zona", rows == view.zones_of(key).size(), str(view.zones_of(key).size()))
	if box == null:
		return
	var row: HBoxContainer = box.get_child(1)  # zona 1: el visor
	(row.get_child(1) as Button).color_changed.emit(Color(1, 0, 0))
	check("panel: el color cambia la zona", view.get_zone_color(key, 1).is_equal_approx(Color(1, 0, 0)))
	var option: OptionButton = row.get_child(2)
	var metal: int = range(option.item_count).filter(func(i: int) -> bool: return option.get_item_metadata(i) == "metal")[0]
	option.item_selected.emit(metal)
	check("panel: el material cambia la zona", view.get_zone_material(key, 1) == "metal")
	var asked := []
	panel.edit_material.connect(func(k: String, c: int) -> void: asked.append([k, c]))
	(row.get_child(3) as Button).pressed.emit()
	check("panel: «Editar» avisa con la pieza y la zona", asked == [[key, 1]])
	view.set_piece(PACK, PIECE, false)
	panel.refresh()
	check("panel: sin la pieza, «Zonas» desactivado y cerrado", panel.zone_buttons[key].disabled and not panel.zone_boxes.has(key))
	view.set_piece(PACK, PIECE, true)
	view.set_zone_material(key, 1, "metal")
	panel.refresh()


func _check_editor(main: Control, view, key: String) -> void:
	main.edit_zone_material(key, 1)
	var editor = main.material_editor
	check("editor: se abre con el material de la zona", editor.current == "metal")
	editor.set_value("metal", 0.3)
	var copy: String = editor.save()
	check("editor: guardar el de serie pasa la zona a la copia «(mío)»", copy != "metal" and view.get_zone_material(key, 1) == copy)
	var mesh: MeshInstance3D = view.meshes_of(key)[0]
	check("editor: la zona se pinta con la copia", is_equal_approx(mesh.material_override.get_shader_parameter("zone_metal")[1], 0.3))
	main.select_tool("cuerpo")  # IB.4: el editor es la herramienta Materiales; cerrarlo es ir a otra
	check("editor: al cerrarlo, ya no hay zona en edición", main.editing_zone.is_empty())
	check("editor: renombrar uno propio", editor.rename("Mi metal") and view.materials.material_name(copy) == "Mi metal")
	check("editor: uno de serie no se renombra", (func() -> bool: editor.select("tela"); return not editor.rename("x")).call())
	editor.select(copy)
	check("editor: borrar uno propio devuelve sus zonas al de serie", editor.delete_current() == "metal"
		and view.get_zone_material(key, 1) == "metal" and not view.materials.has(copy))


func _check_project(view, key: String) -> void:
	var copy: String = view.materials.duplicate_material("cristal")
	view.materials.set_values(copy, {"transparencia": 0.4})
	view.set_zone_material(key, 1, copy)
	view.set_zone_color(key, 2, Color(0, 0, 1))
	var project := {"personajes": [{"piezas": []}]}
	project["personajes"][0]["piezas"] = ProjectIO.worn_pieces(view)
	var used: Array = view.own_materials_used().map(func(id: String) -> Dictionary: return view.materials.to_project(id))
	var worn: Dictionary = project["personajes"][0]["piezas"].filter(func(p: Dictionary) -> bool: return p["pieza"] == PIECE)[0]
	check("proyecto: la pieza guarda sus zonas", worn.has("zonas") and worn["zonas"].size() == view.zones_of(key).size()
		and worn["zonas"][1]["material"] == copy and worn["zonas"][2]["color"] == [0.0, 0.0, 1.0])
	check("proyecto: el material propio va completo", used.size() == 1 and used[0]["id"] == copy
		and is_equal_approx(used[0]["valores"]["transparencia"], 0.4))
	view.materials.delete_own(copy)  # otro ordenador: no lo tiene
	var warnings: Array[String] = ProjectIO.wear_pieces(view, project["personajes"][0]["piezas"], used)
	check("proyecto: al abrirlo, el material que falta se añade y la zona lo usa", warnings.is_empty()
		and view.materials.has(copy) and view.get_zone_material(key, 1) == copy
		and view.get_zone_color(key, 2).is_equal_approx(Color(0, 0, 1)), str(warnings))
	worn["zonas"].append({"codigo": [1, 1, 1], "material": "tela", "color": [1, 1, 1]})
	worn["zonas"][0]["material"] = "no_existe"
	warnings = ProjectIO.wear_pieces(view, project["personajes"][0]["piezas"])
	check("proyecto: zona que no tiene o material que falta, con aviso", warnings.size() == 2, str(warnings))


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(MATERIALS_DIR):
		return
	for file: String in DirAccess.get_files_at(MATERIALS_DIR):
		DirAccess.remove_absolute(MATERIALS_DIR.path_join(file))
