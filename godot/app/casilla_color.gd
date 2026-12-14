extends Button
# IB.1 (ruta/pasos/IB.1_rueda_color.md): casilla redonda de color. Sustituye a ColorPickerButton con la misma API que
# usa el programa (color, edit_alpha, color_changed, popup_closed y pressed): al pulsarla abre la rueda de color
# (rueda_color.gd); mientras está abierta lleva un anillo del acento. Siempre mide Tokens.CASILLA_COLOR; el círculo
# es lo que queda dentro del margen del tema (variación «CasillaColor»).
# Uso: var button := CasillaColor.new()   # y luego igual que un ColorPickerButton

signal color_changed(color: Color)
signal popup_closed

const Tokens := preload("tema/tokens.gd")
const RuedaColor := preload("rueda_color.gd")

var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
var edit_alpha := false  # se acepta por compatibilidad; la rueda no edita la transparencia
var is_open := false  # la rueda de esta casilla está abierta


func _init() -> void:
	theme_type_variation = "CasillaColor"
	focus_mode = Control.FOCUS_ALL
	pressed.connect(open_wheel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:  # después de lo que pongan los paneles: siempre del mismo tamaño
		custom_minimum_size = Vector2(Tokens.CASILLA_COLOR, Tokens.CASILLA_COLOR)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Diámetro del círculo de color: el lado menor de lo que queda dentro del margen del tema.
func swatch_size() -> float:
	var inner := size - get_theme_stylebox("normal").get_minimum_size()
	return maxf(0.0, minf(inner.x, inner.y))


func open_wheel() -> void:
	RuedaColor.new().open(self)


## La rueda la llama al cambiar el color (en vivo).
func take_color(value: Color) -> void:
	color = value
	color_changed.emit(value)


## La rueda la llama al abrirse y al cerrarse.
func set_open(on: bool) -> void:
	is_open = on
	queue_redraw()
	if not on:
		popup_closed.emit()


func _draw() -> void:
	var radius := swatch_size() / 2.0
	if radius <= 0.0:
		return
	var center := size / 2.0
	var dark := get_theme_color("font_color", "Label").get_luminance() > 0.5
	var c: Dictionary = Tokens.palette(dark)
	if is_open:
		draw_arc(center, radius + 1.5, 0.0, TAU, 48, c["acento_linea"], 2.0, true)
	draw_circle(center, radius, c["borde_fuerte"], true, -1.0, true)
	draw_circle(center, radius - 1.0, c["panel"], true, -1.0, true)
	var opaque := color
	opaque.a = 1.0
	draw_circle(center, radius - 3.0, opaque, true, -1.0, true)
