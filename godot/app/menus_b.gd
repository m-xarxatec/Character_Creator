extends Control
# IB.3 (ruta/pasos/IB.3_ventana_y_menus.md): menús flotantes de la interfaz B (diseno/maqueta_v3.md §2 y §3.1):
# ☰, Azar, Simetría, Ver y «Medidas e informe». Uno abierto a la vez, junto a su botón y nunca fuera de la ventana;
# Esc o un clic fuera lo cierran. Lo de dentro es un Control que se guarda aquí oculto entre una vez y otra (así sus
# casillas y barras conservan su estado). Cada opción llama a la MISMA función que antes (la pasa main.gd).
# Ocupa toda la capa con mouse_filter IGNORE, salvo la capa de «clic fuera» mientras hay uno abierto.
# Uso: menus.add_menu("ver", contenido); menus.open("ver", botón.get_global_rect(), "derecha")

signal closed(id: String)

const Tokens := preload("tema/tokens.gd")
const ThemeBuilder := preload("tema/theme_builder.gd")
const GAP := 10.0

var menus := {}  # id → Control (contenido)
var card: PanelContainer
var catcher: Control
var current := ""
var shelf: Control  # donde esperan los contenidos cerrados
var _anchor := Rect2()
var _side := "abajo"


func _init() -> void:
	name = "Menus"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shelf = Control.new()
	shelf.name = "Guardados"
	shelf.hide()
	add_child(shelf)
	catcher = Control.new()
	catcher.name = "ClicFuera"
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close())
	catcher.hide()
	add_child(catcher)
	card = PanelContainer.new()
	card.name = "MenuAbierto"
	card.theme_type_variation = "MenuFlotante"
	card.hide()
	add_child(card)


func add_menu(id: String, content: Control) -> void:
	menus[id] = content
	content.name = id.capitalize()
	shelf.add_child(content)


## Abre un menú junto a un rectángulo de la ventana: "derecha" (barra), "abajo" (☰, Exportar) o "arriba" (medidas).
func open(id: String, anchor: Rect2, side := "abajo") -> void:
	var same := current == id
	close()
	if same or not menus.has(id):
		return
	current = id
	menus[id].reparent(card, false)
	catcher.show()
	card.show()
	_anchor = anchor
	_side = side
	_place()
	_place.call_deferred()  # el contenido recién movido mide su tamaño de verdad al fotograma siguiente


## Coloca el menú abierto junto a su botón, dentro de la ventana.
func _place() -> void:
	if current == "":
		return
	card.reset_size()
	card.size = card.get_combined_minimum_size()
	var view := size
	var at := _anchor.position + Vector2(0, _anchor.size.y + GAP)
	if _side == "derecha":
		at = Vector2(_anchor.end.x + GAP, _anchor.position.y)
	elif _side == "arriba":
		at = Vector2(_anchor.position.x, _anchor.position.y - GAP - card.size.y)
	elif _side == "abajo_derecha":
		at = Vector2(_anchor.end.x - card.size.x, _anchor.end.y + GAP)
	card.position = Vector2(clampf(at.x, Tokens.ESPACIO[1], maxf(Tokens.ESPACIO[1], view.x - card.size.x - Tokens.ESPACIO[1])),
		clampf(at.y, Tokens.ESPACIO[1], maxf(Tokens.ESPACIO[1], view.y - card.size.y - Tokens.ESPACIO[1])))


func close() -> void:
	if current == "":
		return
	var id := current
	current = ""
	if menus.has(id) and menus[id].get_parent() == card:
		menus[id].reparent(shelf, false)
	card.hide()
	catcher.hide()
	closed.emit(id)


func is_open(id := "") -> bool:
	return current != "" and (id == "" or current == id)


func _unhandled_key_input(event: InputEvent) -> void:
	if current != "" and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Una opción de menú: texto a la izquierda, atajo a la derecha, a lo ancho.
static func item(text: String, keys: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = text
	button.text = text
	button.theme_type_variation = "BotonFantasma"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(220, 30)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: action.call())
	if keys != "":
		var key := Label.new()
		key.text = keys
		key.theme_type_variation = "Pista"
		key.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(key)
	return button


static func separator() -> HSeparator:
	return HSeparator.new()


static func title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "Pista"
	label.add_theme_font_override("font", ThemeBuilder.font("titulo"))
	return label
