extends Control
# IB.3 (ruta/pasos/IB.3_ventana_y_menus.md): la capa de la interfaz B sobre la vista 3D, que ocupa toda la ventana
# (diseno/maqueta_v3.md §2 y §3.1). Arriba a la izquierda, ☰ y el nombre del archivo (• si hay cambios); arriba a la
# derecha, Deshacer, Rehacer y Exportar; la barra de herramientas (barra_herramientas.gd) a la izquierda; el panel
# (panel_herramienta.gd) a la derecha; abajo, la pastilla de vistas, animación y ▶ Probar huesos; abajo a la izquierda,
# «Medidas e informe ▸»; y los menús (menus_b.gd). Todo lo vacío deja pasar el ratón a la vista (mouse_filter IGNORE).
# Los botones con su función los da main.gd: aquí solo se colocan.
# Uso: capa.setup(contenidos, almacen); capa.top_right.add_child(botón); capa.view_pill_box.add_child(…)

const Bar := preload("barra_herramientas.gd")
const ToolPanel := preload("panel_herramienta.gd")
const Menus := preload("menus_b.gd")
const Platform := preload("platform.gd")
const ThemeBuilder := preload("tema/theme_builder.gd")
const Tokens := preload("tema/tokens.gd")

var menu_button: Button  # ☰
var file_label: Label
var top_right: HBoxContainer  # Deshacer, Rehacer, Exportar
var bar: Control  # BarraHerramientas
var panel: Control  # PanelHerramienta
var view_pill: PanelContainer
var view_pill_box: HBoxContainer
var info_button: Button  # «Medidas e informe ▸»; IB.6: si toca la pastilla, solo el icono (como ☰)
var info_text := ""
const INFO_GAP := 8  # IB.6: lo mínimo entre el botón de medidas y la pastilla
var menus: Control  # MenusB


func setup(contents: Dictionary, store: Node) -> void:
	name = "CapaVista"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar = Bar.new()
	bar.name = "Barra"
	add_child(bar)
	bar.setup(Platform.current())
	panel = ToolPanel.new()
	panel.name = "Panel"
	add_child(panel)
	panel.setup(contents, store)
	_add_top_left()
	_add_top_right()
	_add_view_pill()
	_add_info()
	menus = Menus.new()
	add_child(menus)


func _add_top_left() -> void:
	var row := HBoxContainer.new()
	row.name = "ArribaIzquierda"
	row.add_theme_constant_override("separation", 10)
	row.position = Vector2(Tokens.BORDE_VENTANA, Tokens.BORDE_VENTANA)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	menu_button = Button.new()
	menu_button.name = "Menu"
	menu_button.icon = ThemeBuilder.icon("menu")
	menu_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_button.custom_minimum_size = Vector2(40, 40)
	menu_button.theme_type_variation = "BotonFlotante"
	menu_button.tooltip_text = "Archivo y ajustes"
	menu_button.focus_mode = Control.FOCUS_NONE
	row.add_child(menu_button)
	file_label = Label.new()
	file_label.name = "Archivo"
	file_label.theme_type_variation = "Archivo"
	row.add_child(file_label)


func _add_top_right() -> void:
	var card := PanelContainer.new()
	card.name = "ArribaDerecha"
	card.theme_type_variation = "FlotanteCompacto"
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, Tokens.BORDE_VENTANA)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(card)
	top_right = HBoxContainer.new()
	top_right.add_theme_constant_override("separation", 6)
	card.add_child(top_right)


func _add_view_pill() -> void:
	view_pill = PanelContainer.new()
	view_pill.name = "PastillaVistas"
	view_pill.theme_type_variation = "PastillaVista"
	view_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, Tokens.BORDE_VENTANA)
	view_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	view_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(view_pill)
	view_pill_box = HBoxContainer.new()
	view_pill_box.add_theme_constant_override("separation", 2)
	view_pill.add_child(view_pill_box)


func _add_info() -> void:
	info_button = Button.new()
	info_button.name = "MedidasEInforme"
	info_button.theme_type_variation = "BotonFlotantePequeno"
	info_button.focus_mode = Control.FOCUS_NONE
	info_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, Tokens.BORDE_VENTANA + 4)
	info_button.offset_left = Tokens.BORDE_VENTANA
	info_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(info_button)
	resized.connect(fit_info)
	view_pill.resized.connect(fit_info)


## IB.6: texto del botón de medidas (resumen y «Medidas e informe ▸»); se queda en icono si no cabe.
func set_info(text: String) -> void:
	info_text = text
	fit_info()


## IB.6: con el texto entero, ¿toca la pastilla de vistas? Entonces, botón redondo con el icono de la regla.
func fit_info() -> void:
	if info_button == null or view_pill == null:
		return
	info_button.text = info_text
	info_button.icon = null
	info_button.theme_type_variation = "BotonFlotantePequeno"
	info_button.custom_minimum_size = Vector2.ZERO
	var right := info_button.offset_left + info_button.get_combined_minimum_size().x
	var pill_left := (size.x - view_pill.get_combined_minimum_size().x) / 2.0
	if right + INFO_GAP > pill_left:
		info_button.text = ""
		info_button.icon = ThemeBuilder.icon("medidas")
		info_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info_button.theme_type_variation = "BotonFlotante"
		info_button.custom_minimum_size = Vector2(40, 40)
	info_button.tooltip_text = info_text if info_button.text == "" else "Medidas e informe de deformación"
	info_button.reset_size()
	info_button.offset_top = info_button.offset_bottom - info_button.get_combined_minimum_size().y


## Separador vertical para la pastilla (su color, del tema).
static func pill_separator() -> Control:
	var line := VSeparator.new()
	line.custom_minimum_size = Vector2(1, 18)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## Nombre del archivo con • si hay cambios sin guardar.
func set_file(file_name: String, changed: bool) -> void:
	file_label.text = file_name + ("  •" if changed else "")
