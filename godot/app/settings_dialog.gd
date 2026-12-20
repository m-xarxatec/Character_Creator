extends AcceptDialog
# Paso IU.9: ventana «Ajustes» con el tema, el tamaño de la interfaz y «Reducir animaciones». Solo avisa con señales:
# main.gd los aplica al momento y los guarda (settings_file.gd). La abre el botón «Ajustes» de la barra de abajo.
# Paso IU.7a: «Elegir zona tocando el cuerpo» (apagado por defecto) con su descripción breve al encenderlo.
# Paso IU.3: «Vista 3D»: rejilla (se guarda). OV.1: «Mirada» de los ojos (se guarda).
# Paso SL.6: «Luz de vista previa» (preview_light.gd): estilo de serie o personalizado, «Volver al de serie», luz
# principal, contraluz, relleno y resplandor. Cada cambio emite light_chosen con todos los valores; main.gd la guarda.
# Uso: var dialog := SettingsDialog.new(); add_child(dialog); dialog.refresh(dark, scale, reduce); dialog.popup_centered()

signal dark_chosen(dark: bool)
signal scale_chosen(scale: float)
signal reduce_motion_chosen(on: bool)
signal grid_chosen(on: bool)
signal touch_zones_chosen(on: bool)
signal light_chosen(values: Dictionary)  # SL.6: PreviewLight
signal gaze_chosen(mode: String)  # OV.1: "camara", "raton" o "frente"
signal life_chosen(on: bool)  # M34: parpadeo y ojos con vida

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const SettingsFile := preload("settings_file.gd")
const PreviewLight := preload("preview_light.gd")  # SL.6
## SL.6: deslizadores de la luz: clave de PreviewLight → [texto, paso, ayuda].
const LIGHT_SLIDERS := {
	"giro": ["Giro", 15.0, "Gira la luz alrededor del personaje"], "altura": ["Altura", 5.0, "Más baja (como al atardecer) o más alta"],
	"intensidad": ["Intensidad", 0.05, "Más o menos luz"],
	"contraluz": ["Intensidad", 0.05, "Luz por detrás: luce el borde. 0: apagada"], "contraluz_giro": ["Giro", 15.0, "De dónde viene el contraluz"],
	"contraluz_doble": ["A los dos lados", 0.05, "Otro contraluz igual al otro lado. 0: solo uno"],  # SH.15
	"relleno": ["Intensidad", 0.05, "Luz que llega a todo, también a la sombra"],
	"resplandor": ["Resplandor", 0.05, "Halo suave en lo más brillante (brillos, bordes, neón)"]}
const Tokens := preload("tema/tokens.gd")  # I4: alto de las pestañas (TAB_HEIGHT)
## SL.6: los grupos del panel, en orden: [título, claves] (los colores, con «_color» o «color»).
const LIGHT_GROUPS := [["Luz principal", ["giro", "altura", "intensidad", "color"]],
	["Contraluz", ["contraluz", "contraluz_giro", "contraluz_doble", "contraluz_color"]], ["Relleno", ["relleno", "relleno_color"]],
	["Ambiente", ["resplandor"]]]
const GAZE := {"camara": "A la cámara", "raton": "Al ratón", "frente": "Al frente"}  # OV.1
const LIGHT_HELP := "Solo para mirar: no se guarda en el personaje ni se exporta"
## Paso IU.7a: descripción breve que sale al encender la casilla (también va al manual).
const TOUCH_HELP := "Haz clic en el cuerpo para abrir su zona. Al pasar el ratón, la zona se ilumina."
## Aviso a más del 100 %: la vista 3D se dibuja a tamaño lógico (se amplía) y los paneles no se estrechan (medido en IU.9).
const SCALE_WARNING := "A más del 100 %, el personaje se ve menos nítido y, si la ventana es pequeña,\nel panel de la derecha puede quedar cortado."

var tabs: TabContainer  # IB.3: para abrir en una página (show_page)
var theme_option: OptionButton
var scale_option: OptionButton
var reduce_box: CheckBox
var scale_warning: Label
var grid_box: CheckBox
var touch_box: CheckBox
var touch_help: Label
var light_values := {}  # SL.6: los valores de la luz de ahora
var gaze_option: OptionButton  # OV.1
var life_box: CheckBox  # M34
var light_option: OptionButton  # SL.6: estilo de serie (o «Personalizado», el último)
var light_controls := {}  # SL.6: clave → HSlider o CasillaColor


func _init() -> void:
	title = "Ajustes"
	ok_button_text = "Cerrar"
	var grid := _new_grid()
	theme_option = OptionButton.new()
	theme_option.add_item("Oscuro")
	theme_option.add_item("Claro")
	theme_option.tooltip_text = "Colores de la ventana. El botón del sol o la luna hace lo mismo"
	theme_option.item_selected.connect(func(index: int) -> void: dark_chosen.emit(index == 0))
	_add_row(grid, "Tema", theme_option)
	scale_option = OptionButton.new()
	for scale: float in SettingsFile.SCALES:
		scale_option.add_item("%d %%" % roundi(scale * 100.0))
	scale_option.tooltip_text = "Tamaño de letras, botones y paneles"
	scale_option.item_selected.connect(_on_scale_selected)
	_add_row(grid, "Tamaño de la interfaz", scale_option)
	scale_warning = Label.new()
	scale_warning.text = SCALE_WARNING
	scale_warning.theme_type_variation = "Pista"
	reduce_box = CheckBox.new()
	reduce_box.text = "Reducir animaciones"
	reduce_box.tooltip_text = "La cámara salta al sitio nuevo en vez de moverse suave"
	reduce_box.toggled.connect(func(on: bool) -> void: reduce_motion_chosen.emit(on))
	_add_row(grid, "Movimiento", reduce_box)
	var general := VBoxContainer.new()
	general.add_child(grid)
	general.add_child(scale_warning)
	var view_grid := _new_grid()
	var light_grid := _new_grid()
	_add_view_rows(view_grid, light_grid)
	var view := VBoxContainer.new()
	view.add_child(view_grid)
	view.add_child(touch_help)
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(440, Tokens.TAB_HEIGHT)
	for page: Array in [["General", general, "Tema, tamaño de la interfaz y animaciones"],
			["Vista", view, "Rejilla, mirada, ojos con vida y zonas tocando el cuerpo"], ["Luz", light_grid, "Luz de la vista previa. " + LIGHT_HELP]]:
		_add_tab(tabs, page[0], page[1])
		tabs.set_tab_tooltip(tabs.get_tab_count() - 1, page[2])
	add_child(tabs)


## IB.3: abre en una página («General», «Vista» o «Luz»).
func show_page(page: String) -> void:
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == page:
			tabs.current_tab = i


## Pone los controles como están ahora, sin emitir señales (el sol/luna puede haber cambiado el tema).
func refresh(dark: bool, scale: float, reduce: bool) -> void:
	theme_option.select(0 if dark else 1)
	scale_option.select(SettingsFile.SCALES.find(SettingsFile.nearest_scale(scale)))
	reduce_box.set_pressed_no_signal(reduce)
	scale_warning.visible = scale > 1.0


## Paso SL.6: pone la luz como está ahora, sin emitir la señal.
func refresh_light(values: Dictionary) -> void:
	light_values = values.duplicate()
	for key: String in light_controls:
		var control: Control = light_controls[key]
		if control is HSlider:
			control.set_value_no_signal(values[key])
		else:
			control.color = values[key]
	var id := PreviewLight.match_preset(values)
	light_option.select(PreviewLight.NAMES.keys().find(id) if id != "" else light_option.item_count - 1)


## Paso OV.1: pone la mirada como está ahora, sin emitir la señal.
func refresh_gaze(mode: String) -> void:
	gaze_option.select(maxi(GAZE.keys().find(mode), 0))


## M34: pone la casilla de los ojos con vida como está ahora, sin emitir la señal.
func refresh_life(on: bool) -> void:
	life_box.set_pressed_no_signal(on)


## Paso IU.3: pone la rejilla y las zonas como están ahora, sin emitir señales.
func refresh_view(grid_on: bool, touch: bool) -> void:
	touch_box.set_pressed_no_signal(touch)
	touch_help.visible = touch
	grid_box.set_pressed_no_signal(grid_on)


## I3: cada pestaña lleva su scroll (solo vertical).
func _add_tab(container: TabContainer, name_: String, content: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = name_
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	container.add_child(scroll)


func _new_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	return grid


func _add_view_rows(grid: GridContainer, light_grid: GridContainer) -> void:
	grid_box = CheckBox.new()
	grid_box.text = "Rejilla en el suelo"
	grid_box.tooltip_text = "Líneas cada 50 cm para ver el tamaño y la postura"
	grid_box.toggled.connect(func(on: bool) -> void: grid_chosen.emit(on))
	_add_row(grid, "Vista 3D", grid_box)
	gaze_option = OptionButton.new()  # OV.1
	for mode: String in GAZE:
		gaze_option.add_item(GAZE[mode])
	gaze_option.tooltip_text = "A dónde miran los ojos en la vista (como mucho 25°). Solo para mirar: no se exporta"
	gaze_option.item_selected.connect(func(index: int) -> void: gaze_chosen.emit(GAZE.keys()[index]))
	_add_row(grid, "Mirada", gaze_option)
	life_box = CheckBox.new()  # M34
	life_box.text = "Parpadeo y ojos con vida"
	life_box.tooltip_text = "Parpadea solo y mueve un poco los ojos. Solo para mirar: no se exporta; se calla si pones una expresión"
	life_box.toggled.connect(func(on: bool) -> void: life_chosen.emit(on))
	_add_row(grid, "Ojos", life_box)
	_add_light_rows(light_grid)
	touch_box = CheckBox.new()
	touch_box.text = "Elegir zona tocando el cuerpo"
	touch_box.tooltip_text = "Apagado, las zonas se eligen solo en la silueta y en la lista"
	touch_box.toggled.connect(_on_touch_toggled)
	_add_row(grid, "Zonas", touch_box)
	touch_help = Label.new()
	touch_help.text = TOUCH_HELP
	touch_help.theme_type_variation = "Pista"
	touch_help.visible = false


func _on_touch_toggled(on: bool) -> void:
	touch_help.visible = on
	touch_zones_chosen.emit(on)


## Paso SL.6: estilo de luz con «Volver al de serie» y, por grupos, los controles de PreviewLight.
func _add_light_rows(grid: GridContainer) -> void:
	var row := HBoxContainer.new()
	light_option = OptionButton.new()
	for id: String in PreviewLight.NAMES:
		light_option.add_item(PreviewLight.NAMES[id])
	light_option.add_item("Personalizado")
	light_option.set_item_disabled(light_option.item_count - 1, true)
	light_option.tooltip_text = "Luces de serie para ver al personaje. " + LIGHT_HELP
	light_option.item_selected.connect(func(index: int) -> void: _choose_light(PreviewLight.preset(PreviewLight.NAMES.keys()[index])))
	row.add_child(light_option)
	var reset := Button.new()
	reset.text = "Volver al de serie"
	reset.tooltip_text = "La luz «Estudio», la de siempre"
	reset.pressed.connect(func() -> void: _choose_light(PreviewLight.preset("estudio")))
	row.add_child(reset)
	_add_row(grid, "Luz de vista previa", row)
	for group: Array in LIGHT_GROUPS:
		var title := Label.new()
		title.text = group[0]
		title.theme_type_variation = "Pista"
		grid.add_child(title)
		grid.add_child(Control.new())
		for key: String in group[1]:
			var control: Control = _light_color(key) if PreviewLight.COLORS.has(key) else _light_slider(key)
			light_controls[key] = control
			_add_row(grid, "Color" if PreviewLight.COLORS.has(key) else LIGHT_SLIDERS[key][0], control)


func _light_slider(key: String) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = PreviewLight.RANGES[key][0]
	slider.max_value = PreviewLight.RANGES[key][1]
	slider.step = LIGHT_SLIDERS[key][1]
	slider.custom_minimum_size.x = 160
	slider.tooltip_text = LIGHT_SLIDERS[key][2] + ". " + LIGHT_HELP
	slider.value_changed.connect(func(value: float) -> void: _set_light_value(key, value))
	return slider


func _light_color(key: String) -> CasillaColor:
	var button := CasillaColor.new()
	button.edit_alpha = false
	button.custom_minimum_size = Vector2(160, 0)
	button.tooltip_text = "Color de la luz. " + LIGHT_HELP
	button.color_changed.connect(func(color: Color) -> void: _set_light_value(key, color))
	return button


func _set_light_value(key: String, value: Variant) -> void:
	light_values[key] = value
	_choose_light(light_values)


func _choose_light(values: Dictionary) -> void:
	refresh_light(values)
	light_chosen.emit(light_values.duplicate())


func _on_scale_selected(index: int) -> void:
	var scale: float = SettingsFile.SCALES[index]
	scale_warning.visible = scale > 1.0
	scale_chosen.emit(scale)


func _add_row(grid: GridContainer, text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	grid.add_child(control)
