extends SceneTree
# Paso 4.7b: panel Acabado (godot/app/finish_panel.gd) dentro de la ventana (main.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_acabado.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Paso P.5a: nombres sin «Rim» y ayuda en cada deslizador. Detecta el fallo: volver a «Rim (fuerza)».
# M8: el interruptor es ahora la lista «Estilo» (_choose); se comprueba lo mismo.
# SH.7a: el interruptor «Estilo anime (beta)» pasa cuerpo y piezas a toon_soft sin perder colores, la sección Piel solo
# se ve en estilo anime, sus barras mueven el material (Pecas, de uno en uno) y el preset guardado lleva estilo y piel.
# Detecta el fallo (en una copia): set_anime_style sin el bucle de las piezas; Pecas con step 0,1.
# AC.6c.4b: la sección Cejas está en estilo anime, sus barras y su color llegan a las dos cejas y Restablecer acabado las
# devuelve a serie. Rotura: una barra de Cejas sin conectar (sin view.sync_lines()).
# PO.2: la barra Delineado llega a las dos líneas de arriba (linea_l, linea_r). Rotura: quitar liner_thickness de
# SYNC_KEYS en finish_panel.gd.

var failures := 0
var BodyMaterial: GDScript


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	BodyMaterial = load(root_dir.path_join("godot/addons/creador/body_material.gd"))
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga sin error", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		_check_panel(main.finish_panel, main.body_view)
		_check_names(main.finish_panel)
		_check_anime(main.finish_panel, main.body_view)
		_check_brows(main.finish_panel, main.body_view)  # IB.4: la sección Cejas está en main.contents
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Paso P.5a: sin «Rim» y con ayuda en cada deslizador.
func _check_names(panel) -> void:
	var labels: Array[String] = []  # IB.4: las filas van por secciones (en el almacén); el nombre largo, en la ayuda
	for label: Label in panel.get_parent().find_children("*", "Label", true, false):
		labels.append(label.text)
		labels.append(label.tooltip_text.get_slice("\n", 0))
	check("ningún nombre del panel dice «Rim» (paso P.5a)", not " ".join(labels).contains("Rim")
		and labels.has("Brillo de borde"), str(labels))
	var without_help := 0
	for slider: HSlider in panel.sliders.values():
		without_help += int(slider.tooltip_text == "")
	check("cada deslizador tiene su ayuda", without_help == 0, "%d sin ayuda" % without_help)


## SH.7a: interruptor de estilo y sección Piel.
func _check_anime(panel, view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var placed: bool = view.set_piece("makehuman", "short02", true)
	check("se pone una pieza para la prueba", placed)
	var piece: MeshInstance3D = view.pieces.values()[0] if placed else null
	var skin := Color(0.3, 0.19, 0.14)
	BodyMaterial.set_color(mesh, "skin_color", skin)
	panel.refresh()
	check("SH.7: el personaje nuevo empieza en estilo anime, con la sección Piel", _chosen(panel) == "anime"
		and panel.skin_box.visible and BodyMaterial.is_soft(piece))
	_choose(panel, "clasico")
	check("apagado: el cuerpo y la pieza pasan al clásico, sin la sección Piel", not BodyMaterial.is_soft(mesh)
		and not BodyMaterial.is_soft(piece) and not panel.skin_box.visible)
	var before: Material = mesh.material_override
	_choose(panel, "anime")
	check("encendido: el mismo material, con otro shader (StyleView lo ve sin refrescar)", mesh.material_override == before
		and view.style.material_override == mesh.material_override)
	check("encendido: el cuerpo y la pieza pasan al estilo anime", BodyMaterial.is_soft(mesh) and piece != null and BodyMaterial.is_soft(piece))
	check("encendido: conserva el color de piel y el de la pieza", BodyMaterial.get_color(mesh, "skin_color").is_equal_approx(skin)
		and BodyMaterial.get_color(piece, "skin_color").is_equal_approx(view.piece_color("makehuman/short02")))
	check("encendido: se ve la sección Piel con la piel de partida", panel.skin_box.visible
		and _skin_values(panel) == BodyMaterial.SKIN_START, str(_skin_values(panel)))
	check("encendido: el acabado es el del estilo anime", BodyMaterial.get_finish(mesh) == BodyMaterial.default_finish(true),
		str(BodyMaterial.get_finish(mesh)))
	check("una barra por cada valor de la piel, con ayuda", panel.skin_sliders.keys() == BodyMaterial.SKIN.keys()
		and panel.skin_sliders.values().all(func(s: HSlider) -> bool: return s.tooltip_text != "" and not s.scrollable))
	var freckles: HSlider = panel.skin_sliders["freckles"]
	check("Pecas va de 0 a 10, de uno en uno", freckles.min_value == 0.0 and freckles.max_value == 10.0 and freckles.step == 1.0)
	freckles.value = 7
	panel.skin_sliders["blush_amount"].value = 0.8
	check("mover las barras de Piel cambia el material del cuerpo", BodyMaterial.get_skin(mesh)["freckles"] == 7.0
		and is_equal_approx(BodyMaterial.get_skin(mesh)["blush_amount"], 0.8))
	var text: String = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/preset_file.gd")).to_text(
		"Prueba", view, view.values)
	check("el preset guardado lleva estilo anime y la piel", text.contains("\"estilo\": \"anime\"") and text.contains("\"freckles\": 7.0"))
	panel.reset()
	check("Restablecer en estilo anime: la piel de partida, sin cambiar de estilo", BodyMaterial.is_soft(mesh)
		and _skin_values(panel) == BodyMaterial.SKIN_START)
	_choose(panel, "clasico")
	check("apagado: el cuerpo y la pieza vuelven al clásico y se oculta Piel", not BodyMaterial.is_soft(mesh)
		and not BodyMaterial.is_soft(piece) and not panel.skin_box.visible)
	check("apagado: el acabado clásico", BodyMaterial.get_finish(mesh) == BodyMaterial.default_finish())
	view.set_piece("makehuman", "short02", false)


## M8: elige un estilo en la lista «Estilo» como el usuario (la opción con ese nombre).
func _choose(panel, style_name: String) -> void:
	for index: int in panel.style_button.item_count:
		if panel.style_button.get_item_metadata(index) == style_name:
			panel.style_button.select(index)
			panel.style_button.item_selected.emit(index)


## M8: el nombre del estilo elegido en la lista.
func _chosen(panel) -> String:
	return panel.style_button.get_item_metadata(panel.style_button.selected)


## AC.6c.4b: sección Cejas de Acabado.
func _check_brows(panel, view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	_choose(panel, "anime")
	check("Cejas: la sección está en estilo anime, con Altura, Grosor, Tamaño y Color", panel.skin_box.visible
		and BodyMaterial.BROW_SKIN.all(func(k: String) -> bool: return panel.skin_sliders.has(k))
		and panel.brow_button != null and panel.get_parent().get_parent().contents["cara/Cejas/cejas"].is_ancestor_of(panel.brow_button))
	var cejas: Array = view.eyes.filter(func(n: Node) -> bool: return String(n.name).begins_with("ceja_"))
	check("Cejas: hay dos cejas en la vista", cejas.size() == 2)
	var limits: Array = BodyMaterial.SKIN["brow_thickness"]
	var slider: HSlider = panel.skin_sliders["brow_thickness"]
	check("Cejas: Grosor va de %s a %s" % limits, slider.min_value == limits[0] and slider.max_value == limits[1])
	slider.value = 2.5
	panel.skin_sliders["brow_lift"].value = -0.002
	panel.skin_sliders["brow_size"].value = 1.4
	_check_liner(panel, view)
	var reached := cejas.size() == 2  # antes del color: su botón también llama a sync_lines y taparía una barra sin conectar
	for ceja: MeshInstance3D in cejas:
		var m := ceja.material_override as ShaderMaterial
		reached = reached and is_equal_approx(m.get_shader_parameter("brow_thickness"), 2.5)
		reached = reached and is_equal_approx(m.get_shader_parameter("brow_lift"), -0.002)
		reached = reached and is_equal_approx(m.get_shader_parameter("brow_size"), 1.4)
	check("Cejas: mover las barras cambia las dos cejas", reached)
	var green := Color(0.2, 0.6, 0.3)
	panel.brow_button.color_changed.emit(green)
	reached = cejas.size() == 2
	for ceja: MeshInstance3D in cejas:
		reached = reached and ((ceja.material_override as ShaderMaterial).get_shader_parameter("brow_color") as Color) \
			.is_equal_approx(green)
	check("Cejas: el color cambia las dos cejas", reached)
	panel.reset()
	var back := cejas.size() == 2
	for ceja: MeshInstance3D in cejas:
		var m := ceja.material_override as ShaderMaterial
		for key: String in BodyMaterial.BROW_SKIN:
			back = back and m.get_shader_parameter(key) == BodyMaterial.SKIN_START[key]
		back = back and (m.get_shader_parameter("brow_color") as Color).is_equal_approx(BodyMaterial.EXTRA_COLORS["brow_color"])
	check("Cejas: Restablecer acabado las devuelve a serie (material, cejas y panel)", back
		and panel.brow_button.color.is_equal_approx(BodyMaterial.EXTRA_COLORS["brow_color"])
		and BodyMaterial.BROW_SKIN.all(func(k: String) -> bool: return panel.skin_sliders[k].value == BodyMaterial.SKIN_START[k]))


func _skin_values(panel) -> Dictionary:
	var values := {}
	for key: String in panel.skin_sliders:
		values[key] = panel.skin_sliders[key].value
	return values


func _check_panel(panel, view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var defaults: Dictionary = BodyMaterial.default_finish(true)  # SH.7: el personaje nuevo es anime
	var skin: Color = BodyMaterial.DEFAULTS["skin_color"]
	check("un deslizador por cada valor del acabado", panel.sliders.keys() == BodyMaterial.FINISH.keys(), str(panel.sliders.keys()))
	check("el panel empieza como el material", panel.skin_button.color == skin and _slider_values(panel) == defaults,
		str(_slider_values(panel)))
	check("la piel no lleva transparencia", not panel.skin_button.edit_alpha)
	for key: String in panel.sliders:
		var slider: HSlider = panel.sliders[key]
		var limits: Array = BodyMaterial.FINISH[key]
		check("'%s': la barra va de %s a %s y no sigue a la rueda" % [key, limits[0], limits[1]],
			slider.min_value == limits[0] and slider.max_value == limits[1] and not slider.scrollable)
		slider.value = slider.max_value
		var top: float = BodyMaterial.get_finish(mesh)[key]
		slider.value = slider.min_value
		check("'%s': mover la barra cambia el material" % key, top == limits[1] and BodyMaterial.get_finish(mesh)[key] == limits[0])
	var green := Color(0.2, 0.7, 0.3)
	panel.skin_button.color_changed.emit(green)
	check("elegir un color cambia la piel", BodyMaterial.get_color(mesh, "skin_color").is_equal_approx(green))
	check("la prenda no cambia", BodyMaterial.get_color(mesh, "garment_color") == BodyMaterial.DEFAULTS["garment_color"])
	check("la copia con estilo de la vista usa el mismo material", view.style.material_override == mesh.material_override)
	var copy: ShaderMaterial = BodyMaterial.standalone(mesh)
	check("el .tres saldría con la piel y el acabado elegidos", (copy.get_shader_parameter("skin_color") as Color).is_equal_approx(green)
		and copy.get_shader_parameter("softness") == 0.0 and copy.next_pass.get_shader_parameter("width_px") == 0.0)
	panel.reset_button.pressed.emit()
	check("Restablecer acabado: piel y acabado por defecto, en el material y en el panel",
		BodyMaterial.get_color(mesh, "skin_color") == skin and BodyMaterial.get_finish(mesh) == defaults
		and panel.skin_button.color == skin and _slider_values(panel) == defaults, str(BodyMaterial.get_finish(mesh)))


func _slider_values(panel) -> Dictionary:
	var values := {}
	for key: String in panel.sliders:
		values[key] = panel.sliders[key].value
	return values


## PO.2: la barra Delineado mueve el grosor de las dos líneas de arriba del ojo, sin tocar el color.
func _check_liner(panel, view) -> void:
	var lines: Array = view.eyes.filter(func(n: Node) -> bool:
		return String(n.name).begins_with("linea_") and not String(n.name).begins_with("linea_inferior_"))
	panel.skin_sliders["liner_thickness"].value = 4.0
	check("Delineado: la barra llega a las dos líneas de arriba", lines.size() == 2 and lines.all(func(n: MeshInstance3D) -> bool:
		return is_equal_approx((n.material_override as ShaderMaterial).get_shader_parameter("liner_thickness"), 4.0)))
	panel.skin_sliders["liner_thickness"].value = BodyMaterial.SKIN_START["liner_thickness"]
