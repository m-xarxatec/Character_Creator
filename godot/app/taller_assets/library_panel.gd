extends VBoxContainer
# TA.5b: lista de la biblioteca del Taller, con miniatura y nombre. Un clic pide reabrir la pieza.
# No lee ni escribe archivos de piezas: la página le pasa las fichas de AssetStore.list().
# TA.5c: Eliminar borra la pieza seleccionada solo tras confirmarlo (delete_confirmed); la página la borra.
# Uso: panel.piece_chosen.connect(...); panel.delete_confirmed.connect(...); panel.show_pieces(fichas, avisos, id_seleccionado)

signal piece_chosen(id: String)
signal delete_confirmed(id: String)
signal duplicate_requested(id: String)

const ThemeBuilder := preload("../tema/theme_builder.gd")
const ICON_SIZE := 48

var list := ItemList.new()
var empty_label := Label.new()
var notes := Label.new()
var ids := PackedStringArray()
var names := PackedStringArray()
var delete_button := Button.new()
var duplicate_button := Button.new()
var delete_dialog := ConfirmationDialog.new()
var _to_delete := ""


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.text = "Biblioteca"
	heading.theme_type_variation = "TituloZona"
	add_child(heading)
	empty_label.text = "Aún no hay piezas guardadas."
	empty_label.theme_type_variation = "Pista"
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(empty_label)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(ICON_SIZE, ICON_SIZE)
	list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.item_clicked.connect(_on_clicked)
	list.item_activated.connect(_choose)
	list.item_selected.connect(func(_index: int) -> void: _refresh_delete())
	add_child(list)
	duplicate_button.text = "Duplicar"
	duplicate_button.tooltip_text = "Guardar una copia de la pieza seleccionada con otro nombre"
	duplicate_button.disabled = true
	duplicate_button.hide()
	duplicate_button.pressed.connect(_ask_duplicate)
	add_child(duplicate_button)
	delete_button.text = "Eliminar"
	delete_button.tooltip_text = "Borrar de la biblioteca la pieza seleccionada"
	delete_button.disabled = true
	delete_button.hide()
	delete_button.pressed.connect(_ask_delete)
	add_child(delete_button)
	delete_dialog.title = "Eliminar pieza"
	delete_dialog.ok_button_text = "Eliminar"
	delete_dialog.cancel_button_text = "Cancelar"
	delete_dialog.confirmed.connect(_on_delete_confirmed)
	delete_dialog.canceled.connect(func() -> void: _to_delete = "")
	add_child(delete_dialog)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.hide()
	add_child(notes)


func show_pieces(cards: Array, warnings: PackedStringArray, selected := "") -> void:
	list.clear()
	ids.clear()
	names.clear()
	for card: Dictionary in cards:
		var index := list.add_item(card.nombre, _icon(card.miniatura))
		list.set_item_tooltip(index, card.nombre)
		ids.append(card.id)
		names.append(card.nombre)
	empty_label.visible = cards.is_empty()
	list.visible = not cards.is_empty()
	delete_button.visible = not cards.is_empty()
	duplicate_button.visible = not cards.is_empty()
	show_notes(warnings)
	select_piece(selected)


func select_piece(id: String) -> void:
	var index := ids.find(id)
	if index >= 0:
		list.select(index)
	else:
		list.deselect_all()
	_refresh_delete()


func show_notes(warnings: PackedStringArray) -> void:
	notes.text = "\n".join(warnings)
	notes.visible = not warnings.is_empty()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		notes.add_theme_color_override("font_color", get_theme_color("font_color", "NivelAviso"))
		_paint_list()


## El tema de la app no define ItemList: usa los colores de sus etiquetas y botones, en claro y en oscuro.
func _paint_list() -> void:
	for state: String in ["panel", "cursor", "cursor_unfocused"]:
		list.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: String in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		list.add_theme_stylebox_override(state, get_theme_stylebox("pressed", "Button"))
	list.add_theme_stylebox_override("hovered", get_theme_stylebox("hover", "Button"))
	for key: String in ["font_color", "font_hovered_color"]:
		list.add_theme_color_override(key, get_theme_color("font_color", "Label"))
	for key: String in ["font_selected_color", "font_hovered_selected_color"]:
		list.add_theme_color_override(key, get_theme_color("font_pressed_color", "Button"))
	list.add_theme_color_override("guide_color", Color.TRANSPARENT)


func _on_clicked(index: int, _position: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT:
		_choose(index)


func _choose(index: int) -> void:
	piece_chosen.emit(ids[index])


func _refresh_delete() -> void:
	delete_button.disabled = list.get_selected_items().is_empty()
	duplicate_button.disabled = delete_button.disabled


func _ask_duplicate() -> void:
	var selected := list.get_selected_items()
	if not selected.is_empty():
		duplicate_requested.emit(ids[selected[0]])


func _ask_delete() -> void:
	var selected := list.get_selected_items()
	if selected.is_empty():
		return
	_to_delete = ids[selected[0]]
	delete_dialog.dialog_text = "¿Eliminar «%s» de la biblioteca?\nSe borra su carpeta y no se puede deshacer." % names[selected[0]]
	delete_dialog.popup_centered()


func _on_delete_confirmed() -> void:
	var id := _to_delete
	_to_delete = ""
	if id != "":
		delete_confirmed.emit(id)


func _icon(path: String) -> Texture2D:
	var image: Image = Image.load_from_file(path) if path != "" else null
	if image == null or image.is_empty():
		return ThemeBuilder.icon("prenda")
	return ImageTexture.create_from_image(image)
