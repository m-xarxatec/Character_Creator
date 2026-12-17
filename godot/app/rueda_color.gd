extends PanelContainer
# IB.1 (ruta/pasos/IB.1_rueda_color.md): rueda de color de la casilla (casilla_color.gd), como diseno/maqueta_v3.md §3.3.
# Disco: tono = ángulo (rojo arriba, sentido horario), saturación = distancia al centro; brillo en una barra aparte.
# Antes/ahora, código hex, cuentagotas (toma un píxel de la ventana), colores rápidos + recientes, «Volver al anterior»
# y «Listo». Una sola abierta a la vez, encima de todo en la ventana de su casilla (la principal o el diálogo), nunca
# como popup. Se cierra con ✕, «Listo», Esc, un clic fuera o close_open() (al abrir Ajustes o Exportar).
# Uso: RuedaColor.new().open(casilla)   (lo hace la casilla al pulsarla)   ·   RuedaColor.close_open()

signal color_changed(color: Color)
signal closed

const Tokens := preload("tema/tokens.gd")
const ThemeBuilder := preload("tema/theme_builder.gd")
const LAYER := 100  # por encima de todo lo de la ventana
const GAP := 8  # separación de la casilla y del borde de la ventana
const MAX_RECENT := 8
const CLOSE_SVG := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#%s\" stroke-width=\"2.4\" stroke-linecap=\"round\"><path d=\"M6 6l12 12M18 6 6 18\"/></svg>"
const DROPPER_SVG := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#%s\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m14 7 3 3\"/><path d=\"M5 19l1-4 8.5-8.5a2.1 2.1 0 0 1 3 3L9 18z\"/><path d=\"m15 4 5 5\"/></svg>"
const DISC_SHADER := """
shader_type canvas_item;
uniform float value = 1.0;
vec3 hsv(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	float h = fract(atan(d.x, -d.y) / (2.0 * PI));
	COLOR = vec4(hsv(vec3(h, min(r, 1.0), value)), clamp((1.0 - r) * 95.0, 0.0, 1.0));
}
"""

static var current: Node = null  # la rueda abierta (una sola)
static var recent: Array[Color] = []  # los últimos elegidos (solo en memoria)

var casilla: Button
var layer: CanvasLayer
var catcher: Control  # recoge el clic fuera
var original := Color.WHITE
var hue := 0.0
var sat := 0.0
var val := 1.0
var picking := false  # el cuentagotas espera un clic
var is_closed := false
var c: Dictionary  # colores del tema
var dot: Control
var disc: ColorRect
var marker: Control
var value_slider: HSlider
var value_track: GradientTexture2D
var after: ColorRect
var hex_edit: LineEdit
var hex_typed := false  # el usuario ha escrito en el código: solo entonces se aplica al salir
var close_button: Button
var dropper_button: Button
var reset_button: Button
var done_button: Button
var swatches: HFlowContainer


## Cierra la rueda abierta, si la hay.
static func close_open() -> void:
	if current != null and is_instance_valid(current):
		current.close()
	current = null


## Color → (tono, saturación, brillo), cada uno de 0 a 1.
static func to_hsv(color: Color) -> Vector3:
	return Vector3(color.h, color.s, color.v)


static func from_hsv(hsv: Vector3) -> Color:
	return Color.from_hsv(hsv.x, hsv.y, hsv.z)


## (tono, saturación) del punto del disco (respecto a su centro, en px) con ese radio.
static func disc_hs(point: Vector2, radius: float) -> Vector2:
	var hue_turns := fposmod(atan2(point.x, -point.y) / TAU, 1.0)
	return Vector2(hue_turns, minf(point.length() / radius, 1.0))


## Punto del disco (respecto a su centro, en px) de ese tono y saturación.
static func disc_point(hue_turns: float, saturation: float, radius: float) -> Vector2:
	var angle := hue_turns * TAU
	return Vector2(sin(angle), -cos(angle)) * saturation * radius


## Abre la rueda de esta casilla (cierra antes la que hubiera abierta).
func open(target: Button) -> void:
	close_open()
	casilla = target
	original = target.color
	var hsv := to_hsv(original)
	hue = hsv.x
	sat = hsv.y
	val = hsv.z
	var dark := target.get_theme_color("font_color", "Label").get_luminance() > 0.5
	c = Tokens.palette(dark)
	layer = CanvasLayer.new()
	layer.layer = LAYER
	catcher = Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(_on_catcher_input)
	layer.add_child(catcher)
	theme = _theme_of(target)
	layer.add_child(self)
	target.get_viewport().add_child(layer)
	_build()
	_refresh(false)
	current = self
	target.set_open(true)
	place()
	place.call_deferred()  # con los tamaños ya calculados
	hex_edit.grab_focus.call_deferred()


## Junto a la casilla: a su izquierda si cabe, si no a su derecha; siempre dentro de la ventana.
func place() -> void:
	if is_closed or not is_instance_valid(casilla):
		return
	var view := get_viewport().get_visible_rect().size
	var height := get_combined_minimum_size().y
	size = Vector2(Tokens.RUEDA, height)
	var box := casilla.get_global_rect()
	var x := box.position.x - Tokens.RUEDA - GAP
	if x < GAP:
		x = box.end.x + GAP
	x = clampf(x, GAP, maxf(GAP, view.x - Tokens.RUEDA - GAP))
	var y := clampf(box.get_center().y - height / 2.0, GAP, maxf(GAP, view.y - height - GAP))
	position = Vector2(x, y)


func close() -> void:
	if is_closed:
		return
	is_closed = true
	if current == self:
		current = null
	var chosen := from_hsv(Vector3(hue, sat, val))
	if not chosen.is_equal_approx(original):
		recent.erase(chosen)
		recent.push_front(chosen)
		recent.resize(mini(recent.size(), MAX_RECENT))
	if is_instance_valid(casilla):
		casilla.set_open(false)
	closed.emit()
	layer.queue_free()


func _input(event: InputEvent) -> void:
	if not is_closed and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if picking:
			picking = false
		else:
			close()


func _on_catcher_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if picking:
		picking = false
		_pick_pixel()
	else:
		close()


## Cuentagotas: el píxel de la ventana bajo el ratón (la vista 3D, si está ahí).
func _pick_pixel() -> void:
	var root := get_tree().root
	var image := root.get_texture().get_image()
	var view := root.get_visible_rect().size
	var mouse := root.get_mouse_position()
	var pixel := Vector2i((mouse * Vector2(image.get_size()) / view).floor())
	if Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel):
		set_color(image.get_pixelv(pixel))


## Pone el color (deja el tono si es un gris) y avisa a la casilla.
func set_color(color: Color) -> void:
	var hsv := to_hsv(color)
	if hsv.y > 0.0 and hsv.z > 0.0:
		hue = hsv.x
	sat = hsv.y if hsv.z > 0.0 else sat
	val = hsv.z
	_refresh(true)


func _set_hsv(new_hue: float, new_sat: float, new_val: float) -> void:
	hue = new_hue
	sat = new_sat
	val = new_val
	_refresh(true)


func _refresh(notify: bool) -> void:
	var color := from_hsv(Vector3(hue, sat, val))
	(disc.material as ShaderMaterial).set_shader_parameter("value", val)
	marker.queue_redraw()
	dot.queue_redraw()
	after.color = color
	value_slider.set_value_no_signal(val * 100.0)
	value_track.gradient.set_color(1, from_hsv(Vector3(hue, sat, 1.0)))
	if not hex_typed:  # con el cursor en el código, este seguía viejo y al salir devolvía el color anterior
		hex_edit.text = color.to_html(false).to_upper()
	if notify:
		color_changed.emit(color)
		if is_instance_valid(casilla):
			casilla.take_color(color)


func _build() -> void:
	theme_type_variation = "Rueda"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", Tokens.ESPACIO[2])
	add_child(column)
	column.add_child(_header())
	column.add_child(_disc())
	column.add_child(_value_row())
	column.add_child(_hex_row())
	swatches = HFlowContainer.new()
	swatches.add_theme_constant_override("h_separation", Tokens.ESPACIO[1])
	swatches.add_theme_constant_override("v_separation", Tokens.ESPACIO[1])
	for color: Color in Tokens.RUEDA_RAPIDOS + recent:
		swatches.add_child(_swatch(color))
	column.add_child(swatches)
	column.add_child(_buttons_row())
	var hint := Label.new()
	hint.text = "Esc o un clic fuera también la cierran"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.theme_type_variation = "PistaPequena"
	column.add_child(hint)


func _header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Tokens.ESPACIO[1])
	dot = Control.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.draw.connect(func() -> void:
		dot.draw_circle(dot.size / 2.0, 5.5, c["borde_fuerte"], true, -1.0, true)
		dot.draw_circle(dot.size / 2.0, 4.5, from_hsv(Vector3(hue, sat, val)), true, -1.0, true))
	row.add_child(dot)
	var title := Label.new()
	var help := casilla.tooltip_text.get_slice(". ", 0)  # la ayuda de la casilla dice de qué es el color
	title.text = help if help.begins_with("Color") else "Color · " + (help if help != "" else "elegido")
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", ThemeBuilder.font("titulo"))
	row.add_child(title)
	close_button = _icon_button(CLOSE_SVG, "Cerrar (Esc)")
	close_button.pressed.connect(close)
	row.add_child(close_button)
	return row


func _disc() -> CenterContainer:
	var center := CenterContainer.new()
	disc = ColorRect.new()
	disc.custom_minimum_size = Vector2(Tokens.RUEDA_DISCO, Tokens.RUEDA_DISCO)
	disc.tooltip_text = "Tono y saturación"
	var shader := Shader.new()
	shader.code = DISC_SHADER
	disc.material = ShaderMaterial.new()
	disc.material.shader = shader
	disc.mouse_default_cursor_shape = Control.CURSOR_CROSS
	disc.gui_input.connect(_on_disc_input)
	marker = Control.new()
	marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.draw.connect(func() -> void:
		var radius := Tokens.RUEDA_DISCO / 2.0
		var at := Vector2(radius, radius) + disc_point(hue, sat, radius)
		marker.draw_circle(at, 10.0, get_theme_color("marcador", "Rueda"), true, -1.0, true)
		marker.draw_circle(at, 9.0, Color.WHITE, true, -1.0, true)
		marker.draw_circle(at, 7.0, from_hsv(Vector3(hue, sat, val)), true, -1.0, true))
	disc.add_child(marker)
	center.add_child(disc)
	return center


func _on_disc_input(event: InputEvent) -> void:
	var held: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if not held:
		return
	var radius := Tokens.RUEDA_DISCO / 2.0
	var hs := disc_hs(event.position - Vector2(radius, radius), radius)
	_set_hsv(hs.x, hs.y, val)
	disc.accept_event()


func _value_row() -> VBoxContainer:
	var box := VBoxContainer.new()
	var label := Label.new()
	label.text = "Brillo"
	label.theme_type_variation = "TextoPequeno"
	box.add_child(label)
	value_slider = HSlider.new()
	value_slider.max_value = 100.0
	value_slider.step = 0.1
	value_slider.tooltip_text = "Brillo del color"
	value_track = GradientTexture2D.new()
	value_track.width = 256
	value_track.height = 1
	value_track.gradient = Gradient.new()
	value_track.gradient.set_color(0, Color.BLACK)
	value_slider.theme_type_variation = "BrilloRueda"
	var track := TextureRect.new()  # el degradado, detrás del agarrador
	track.texture = value_track
	track.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	track.stretch_mode = TextureRect.STRETCH_SCALE
	track.show_behind_parent = true
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	track.offset_top = -4
	track.offset_bottom = 4
	value_slider.add_child(track)
	value_slider.value_changed.connect(func(value: float) -> void: _set_hsv(hue, sat, value / 100.0))
	box.add_child(value_slider)
	return box


func _hex_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Tokens.ESPACIO[2])
	var compare := HBoxContainer.new()
	compare.tooltip_text = "Antes / ahora"
	compare.add_theme_constant_override("separation", 0)
	var before := ColorRect.new()
	before.color = original
	before.custom_minimum_size = Vector2(28, 30)
	before.mouse_filter = Control.MOUSE_FILTER_PASS
	after = ColorRect.new()
	after.custom_minimum_size = Vector2(28, 30)
	after.mouse_filter = Control.MOUSE_FILTER_PASS
	compare.add_child(before)
	compare.add_child(after)
	row.add_child(compare)
	var sharp := Label.new()
	sharp.text = "#"
	sharp.theme_type_variation = "Pista"
	row.add_child(sharp)
	hex_edit = LineEdit.new()
	hex_edit.max_length = 7
	hex_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex_edit.tooltip_text = "Código del color"
	hex_edit.add_theme_font_override("font", ThemeBuilder.font("valor"))
	hex_edit.text_changed.connect(func(_text: String) -> void: hex_typed = true)
	hex_edit.text_submitted.connect(func(_text: String) -> void: _apply_hex())
	hex_edit.focus_exited.connect(_apply_hex)
	row.add_child(hex_edit)
	dropper_button = _icon_button(DROPPER_SVG, "Cuentagotas: toma un color de la vista")
	dropper_button.pressed.connect(func() -> void: picking = true)
	row.add_child(dropper_button)
	return row


func _apply_hex() -> void:
	if not hex_typed:
		return
	hex_typed = false
	var text := hex_edit.text.strip_edges().trim_prefix("#")
	if text.length() == 6 and Color.html_is_valid(text):
		set_color(Color.html(text))
	hex_edit.text = from_hsv(Vector3(hue, sat, val)).to_html(false).to_upper()


func _swatch(color: Color) -> Button:
	var button := Button.new()
	button.theme_type_variation = "BotonDesnudo"
	button.custom_minimum_size = Vector2(Tokens.RUEDA_MUESTRA, Tokens.RUEDA_MUESTRA)
	button.tooltip_text = "#" + color.to_html(false).to_upper()
	button.draw.connect(func() -> void:
		var radius := Tokens.RUEDA_MUESTRA / 2.0
		button.draw_circle(button.size / 2.0, radius, c["borde_fuerte"], true, -1.0, true)
		button.draw_circle(button.size / 2.0, radius - 1.0, c["panel"], true, -1.0, true)
		button.draw_circle(button.size / 2.0, radius - 3.0, color, true, -1.0, true))
	button.pressed.connect(func() -> void: set_color(color))
	return button


func _buttons_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	reset_button = Button.new()
	reset_button.text = "Volver al anterior"
	reset_button.pressed.connect(func() -> void: set_color(original))
	row.add_child(reset_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	done_button = Button.new()
	done_button.text = "Listo"
	done_button.theme_type_variation = "BotonPrincipal"
	done_button.pressed.connect(close)
	row.add_child(done_button)
	return row


func _icon_button(svg: String, help: String) -> Button:
	var image := Image.new()
	image.load_svg_from_string(svg % c["texto_2"].to_html(false), 1.0)
	var button := Button.new()
	button.icon = ImageTexture.create_from_image(image)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(Tokens.ALTO_MINIMO, Tokens.ALTO_MINIMO)
	button.tooltip_text = help
	return button


## El tema de la casilla: el del primer antecesor que tenga uno (la capa no lo hereda).
static func _theme_of(node: Node) -> Theme:
	while node != null:
		if (node is Control or node is Window) and node.theme != null:
			return node.theme
		node = node.get_parent()
	return null
