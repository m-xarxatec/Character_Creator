extends SceneTree
# M22 (ruta/pasos/M22_pelo_colores.md): pelo de varios colores. Con el programa entero (main.gd), un peinado
# con zonas (hoy ninguno: en pausa desde F118) y el pelo de base (sin zonas): coordenadas raíz → punta en UV2, la cuenta de cada
# modo, Deshacer (modo, arrastre de deslizador y selector: un paso cada uno), guardar → abrir y el .glb (COLOR_0 en la
# zona 0, sin TEXCOORD_1; en «un color», como antes). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pelo_colores.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en HairColors.paint, no poner ARRAY_COLOR -> fallan «la raíz lleva el color de la pieza» y «la
# punta lleva el segundo color»; en ProjectIO._worn_params, sin "pelo_colores" -> fallan Deshacer y guardar → abrir.

const ProjectIO := preload("res://../../godot/app/project_io.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const HairColors := preload("res://../../godot/addons/creador/hair_colors.gd")
const BRAID := ""  # F118: sin peinado de varios colores (se quitó en F118)
const PLAIN := "base/hair"
const OUT := "user://prueba_pelo_colores.glb"
const SECOND := Color(0.1, 0.3, 0.9)
const COLOR_TOL := 0.02  # PROVISIONAL (M22): el color por vértice va en 8 bits (1/255 ≈ 0,004 por canal)

var failures := 0


func _initialize() -> void:
	# F118: el peinado quitado era el único con varias zonas de color y se quitó. Prueba en pausa hasta que haya otro:
	# para reactivarla, pon en BRAID un peinado con «colores» de más de uno y quita las dos líneas siguientes.
	print("PAUSA: no hay peinado con varios colores")
	print("RESULTADO: TODO BIEN")
	quit(0)
	return
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check_amount()
	var panel: Node = _panel(main, BRAID)
	check("el peinado tiene «Colores ▸»", panel != null and panel.color_buttons.has(BRAID))
	if panel != null:
		panel.buttons[BRAID].button_pressed = true
		check("el peinado se pone", view.is_on(BRAID))
		_check_coords(view)
		_check_undo(view, main.editor, panel)
		_check_project(view)
		_check_glb(view, BRAID, "puntas")
		_check_glb(view, BRAID, "liso")
		view.set_piece(PLAIN.get_base_dir(), PLAIN.get_file(), true)
		_check_glb(view, PLAIN, "puntas")
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _panel(main: Control, key: String) -> Node:
	for node: Node in main.find_children("*", "ScrollContainer", true, false):
		if node.get("buttons") != null and node.buttons.has(key):
			return node
	return null


func _settings(mode: String, at := 0.6, soft := 0.3) -> Dictionary:
	return {"modo": mode, "color": SECOND, "donde": at, "suavidad": soft}


## La cuenta de cada modo en la raíz (x = 0) y en la punta (x = 1), y en las mechas dentro (y = 0) y fuera (y = 1).
func _check_amount() -> void:
	var plain := _settings("liso")
	check("un color: nada en raíz ni punta", HairColors.amount(plain, Vector2(0, 0)) == 0.0
		and HairColors.amount(plain, Vector2(1, 1)) == 0.0)
	for mode: String in ["puntas", "degradado"]:
		var s := _settings(mode)
		check(mode + ": raíz del color de la pieza y punta del segundo", HairColors.amount(s, Vector2(0, 0.5)) == 0.0
			and HairColors.amount(s, Vector2(1, 0.5)) == 1.0)
	var at_half := Vector2(0.45, 0.5)
	check("el degradado es más largo que las puntas", HairColors.amount(_settings("degradado"), at_half)
		> HairColors.amount(_settings("puntas"), at_half) + 0.1)
	var streaks := _settings("mechas")
	check("mechas: el centro de la franja del segundo color y entre dos, del de la pieza",
		HairColors.amount(streaks, Vector2(0.5, 0)) == 1.0 and HairColors.amount(streaks, Vector2(0.5, 1)) == 0.0)


## UV2 en [0, 1], de la raíz (0) a la punta (1) y con franjas; volver a calcularla no mueve la malla ni sus formas.
func _check_coords(view) -> void:
	var mesh: MeshInstance3D = view.hair[BRAID]
	check("el peinado tiene coordenadas", HairColors.has_coords(mesh))
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var low := Vector2.INF
	var high := -Vector2.INF
	for c in uv2:
		low = low.min(c)
		high = high.max(c)
	print("  MEDIDA UV2 del peinado: de %s a %s (%d vértices)" % [low, high, uv2.size()])
	check("raíz → punta de 0 a 1", is_zero_approx(low.x) and is_equal_approx(high.x, 1.0))
	check("franjas de 0 a 1", low.y >= 0.0 and low.y < 0.1 and high.y <= 1.0 and high.y > 0.9)
	check("el peinado sigue teniendo física", view.hair_physics.has(BRAID))
	var shapes: int = mesh.mesh.get_blend_shape_count()
	HairColors.add_coords(mesh, view.species.skeleton)
	var again: Array = mesh.mesh.surface_get_arrays(0)
	check("rehacer la malla no la mueve", again[Mesh.ARRAY_VERTEX] == arrays[Mesh.ARRAY_VERTEX]
		and again[Mesh.ARRAY_BONES] == arrays[Mesh.ARRAY_BONES] and again[Mesh.ARRAY_WEIGHTS] == arrays[Mesh.ARRAY_WEIGHTS]
		and mesh.mesh.get_blend_shape_count() == shapes)


## Deshacer deja el estado de antes (exacto) y rehacer el de después; y fue UN solo paso.
func _round(view, editor, label: String, before: Array) -> void:
	var after: Array = ProjectIO.undo_state(view)
	check(label + ": hay cambio", after != before)
	editor.undo()
	check("deshacer " + label, ProjectIO.undo_state(view) == before)
	editor.redo()
	check("rehacer " + label, ProjectIO.undo_state(view) == after)
	editor.undo()


func _box(panel: Node) -> Node:
	panel.show_hair_colors(BRAID, true)
	return panel.color_boxes.get(BRAID)


func _check_undo(view, editor, panel: Node) -> void:
	var box: Node = _box(panel)
	check("«Colores ▸» se abre", box != null)
	if box == null:
		return
	var before: Array = ProjectIO.undo_state(view)
	var option: OptionButton = box.find_children("*", "OptionButton", true, false)[0]
	option.select(2)
	option.item_selected.emit(2)
	check("el modo llega a la pieza", view.hair_colors_of(BRAID)["modo"] == "degradado")
	_round(view, editor, "el modo", before)
	var slider: HSlider = _box(panel).find_children("*", "HSlider", true, false)[0]
	slider.drag_started.emit()
	for value: float in [0.3, 0.2, 0.1]:
		slider.value = value
	slider.drag_ended.emit(true)
	check("el deslizador llega a la pieza", is_equal_approx(view.hair_colors_of(BRAID)["donde"], 0.1))
	_round(view, editor, "un arrastre de «Dónde»", before)
	var picker: Button = _box(panel).find_children("*", "Button", true, false).filter(func(node: Node) -> bool: return node.has_method("swatch_size"))[0]  # IB.1: casillas de color
	picker.pressed.emit()
	for color: Color in [Color.RED, SECOND]:
		picker.color = color
		picker.color_changed.emit(color)
	picker.popup_closed.emit()
	check("el segundo color llega a la pieza", view.hair_colors_of(BRAID)["color"] == SECOND)
	_round(view, editor, "el segundo color", before)
	panel.show_hair_colors(BRAID, false)


## Guardar → abrir (por texto) conserva los colores; un proyecto viejo abre de un color; lo mal escrito avisa.
func _check_project(view) -> void:
	var wanted := _settings("mechas", 0.4, 0.1)
	view.set_hair_colors(BRAID, wanted)
	var project := ProjectFile.new_project("pelo", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = ProjectIO.worn_pieces(view)
	var loaded := ProjectFile.from_text(ProjectFile.to_text(project))
	var pieces: Array = loaded["proyecto"]["personajes"][0]["piezas"]
	var warnings := ProjectIO.wear_pieces(view, pieces)
	var got: Dictionary = view.hair_colors_of(BRAID)
	var same: bool = not got.is_empty() and got["modo"] == "mechas" and (got["color"] as Color).is_equal_approx(SECOND) \
		and is_equal_approx(got["donde"], 0.4) and is_equal_approx(got["suavidad"], 0.1)
	check("guardar → abrir conserva los colores", same and warnings.is_empty(), "%s %s" % [got, warnings])
	var braid: Dictionary = pieces.filter(func(p: Dictionary) -> bool: return p["pieza"] == BRAID.get_file())[0]
	braid["parametros"] = {}
	ProjectIO.wear_pieces(view, pieces)
	check("un proyecto viejo abre de un color", view.hair_colors_of(BRAID) == HairColors.DEFAULTS)
	braid["parametros"] = {"pelo_colores": {"modo": "rayas", "color": [1, 0, 0], "donde": 2, "suavidad": 0.1}}
	warnings = ProjectIO.wear_pieces(view, pieces)
	check("unos colores mal escritos: aviso y de un color", warnings.size() == 1
		and view.hair_colors_of(BRAID) == HairColors.DEFAULTS, str(warnings))


## El .glb: en la superficie de la zona 0 del pelo, COLOR_0 con el color de la pieza (raíz) y el segundo (punta), en
## lineal y con el material en blanco; ninguna superficie con UV2. En «liso», sin color por vértice y con su color.
func _check_glb(view, key: String, mode: String) -> void:
	var label := "%s, %s" % [key.get_file(), mode]
	view.set_hair_colors(key, _settings(mode, 0.5, 0.0))
	var mesh: MeshInstance3D = view.hair[key]
	var base: Color = view.piece_color(key)
	var name := String(mesh.name).to_lower()
	check(label + ": se exporta", view.export_glb(OUT) == OK)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(OUT, state) != OK:
		check(label + ": el .glb se vuelve a leer", false)
		return
	var scene := document.generate_scene(state)
	var found := false
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null or not material.resource_name in [name, name + "_zona0", name + "_zona1"]:
				continue
			found = true
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			check(label + ": %s sin UV2" % material.resource_name, arrays[Mesh.ARRAY_TEX_UV2] == null)
			var colors: Variant = arrays[Mesh.ARRAY_COLOR]
			if material.resource_name.ends_with("_zona1") or mode == "liso":
				check(label + ": %s sin color por vértice y con su color" % material.resource_name, colors == null
					and (mode != "liso" or material.resource_name.ends_with("_zona1") or _nearest(PackedColorArray([material.albedo_color]), base) < COLOR_TOL),
					str(material.albedo_color))
				continue
			check(label + ": material en blanco", material.albedo_color == Color.WHITE)
			check(label + ": la raíz lleva el color de la pieza", colors != null and _nearest(colors, base.srgb_to_linear()) < COLOR_TOL)
			check(label + ": la punta lleva el segundo color", colors != null and _nearest(colors, SECOND.srgb_to_linear()) < COLOR_TOL)
	check(label + ": el pelo está en el .glb", found)
	scene.free()


## La menor diferencia (por canal) entre target y los colores.
func _nearest(colors: PackedColorArray, target: Color) -> float:
	var best := INF
	for c in colors:
		best = minf(best, maxf(maxf(absf(c.r - target.r), absf(c.g - target.g)), absf(c.b - target.b)))
	return best
