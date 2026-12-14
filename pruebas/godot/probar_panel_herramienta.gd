extends SceneTree
# IB.2 (ruta/pasos/IB.2_barra_y_panel.md): panel derecho de la interfaz B (godot/app/panel_herramienta.gd), con
# secciones plegables (seccion_plegable.gd) y la fila de deslizador compacta (slider_row.gd). Sin ventana.
# - IB.7: acordeón (abrir una cierra las demás); Ojos › Editar, fija arriba. Si no se cierran, falla «acordeón».
# - Abrir secciones y cambiar de parte → todas cerradas; volver → cerradas; plegar y desplegar → cerradas; cambiar
#   de herramienta → cerradas. Lo de dentro vuelve al almacén.
# - Fila de deslizador ≤ 32 px de alto; nombre ≤ 12 letras.
# - Buscar «tobillo» lleva a Cuerpo › Piernas › Pies y abre esa sección.
# - El panel mide 300 px, a 16 px del borde y 72 px de arriba, y no pasa de la vista − 144.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_panel_herramienta.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en panel_herramienta.gd set_folded, sin el show_part al desplegar → «plegar y desplegar».

const Tools := preload("res://../../godot/app/herramientas.gd")
const ToolPanel := preload("res://../../godot/app/panel_herramienta.gd")
const SliderRow := preload("res://../../godot/app/slider_row.gd")
const ThemeBuilder := preload("res://../../godot/app/tema/theme_builder.gd")
const Tokens := preload("res://../../godot/app/tema/tokens.gd")
const VIEW := Vector2i(1280, 720)

var failures := 0
var panel: Control
var store: Control
var contents := {}


class FakeEditor:
	var values := {"ankle": 0.5}
	var symmetry := false
	func set_value(_key: String, _value: float) -> void: pass
	func begin_change() -> void: pass
	func end_change() -> void: pass


func _initialize() -> void:
	var sub := SubViewport.new()
	sub.size = VIEW
	root.add_child(sub)
	var holder := Control.new()
	holder.size = Vector2(VIEW)
	holder.theme = ThemeBuilder.build(true)
	sub.add_child(holder)
	store = Control.new()
	store.hide()
	holder.add_child(store)
	for key: String in Tools.all_keys():
		var box := VBoxContainer.new()
		for i in 12:
			var label := Label.new()
			label.text = "Ajuste %d" % i
			box.add_child(label)
		if key == "cuerpo/Piernas/pies":
			var ankle := Label.new()
			ankle.text = "Tobillo"
			box.add_child(ankle)
		store.add_child(box)
		contents[key] = box
	panel = ToolPanel.new()
	holder.add_child(panel)
	panel.setup(contents, store)
	panel.show_tool("cuerpo")
	await process_frame
	await process_frame
	_check_closed()
	await _check_size()
	_check_search()
	_check_row(holder)
	sub.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(name: String, ok: bool) -> void:
	if not ok:
		failures += 1
		print("FALLO: ", name)


func _open_two() -> void:
	panel.sections[0].set_open(true)
	panel.sections[1].set_open(true)


func _check_closed() -> void:
	check("empieza en Global con todo cerrado", panel.part == "Global" and panel.open_keys().is_empty())
	panel.show_part("Piernas")
	_open_two()
	check("acordeón: abrir la segunda cierra la primera (IB.7)", panel.open_keys() == [panel.sections[1].key]
		and contents[panel.sections[0].key].get_parent() == store
		and contents[panel.sections[1].key].get_parent() != store)
	panel.show_part("Torso")
	check("cambiar de parte → cerradas", panel.open_keys().is_empty())
	check("y lo de dentro vuelve al almacén", contents["cuerpo/Piernas/pies"].get_parent() == store)
	panel.show_part("Piernas")
	check("volver → cerradas", panel.open_keys().is_empty())
	_open_two()
	panel.set_folded(true)
	check("plegado: la pastilla dice herramienta y parte", panel.pill.visible and not panel.card.visible
		and panel.pill.text == "Cuerpo · Piernas ▾")
	panel.set_folded(false)
	check("plegar y desplegar → cerradas", panel.open_keys().is_empty() and panel.card.visible)
	_open_two()
	panel.show_tool("cara")
	check("cambiar de herramienta → cerradas", panel.open_keys().is_empty() and panel.part == "Forma")
	panel.show_part("Ojos")  # IB.7: Editar (Ambos / Izq. / Der.) arriba, fija, y el acordeón no la cierra
	var fixed: Node = panel.sections[0]
	check("Ojos: Editar es la primera, abierta y sin cabecera", fixed.key == "cara/Ojos/editar" and fixed.is_open
		and not fixed.header.visible)
	panel.sections[1].set_open(true)
	panel.sections[2].set_open(true)
	check("Ojos: abrir otras no cierra Editar", fixed.is_open and panel.open_keys().size() == 2)
	panel.show_part("Forma")
	for chip: Button in panel.chips.get_children():
		check("chip «%s» ≤ 12 letras" % chip.text, chip.text.length() <= Tokens.NOMBRE_MAX)


func _check_size() -> void:
	panel.show_tool("cuerpo", "Piel")
	for sec: Node in panel.sections:
		sec.set_open(true)
	await process_frame
	await process_frame
	var card: Control = panel.card
	check("panel de 300 px a 16 px del borde y 72 de arriba: %s" % Rect2(card.position, card.size),
		is_equal_approx(card.size.x, Tokens.PANEL_HERRAMIENTA) and is_equal_approx(card.position.y, Tokens.PANEL_ARRIBA)
		and is_equal_approx(card.position.x + card.size.x, VIEW.x - Tokens.BORDE_VENTANA))
	check("todo abierto, no pasa de la vista − 144 (%.0f)" % card.size.y,
		card.size.y <= VIEW.y - Tokens.RESERVA_VERTICAL + 0.5)
	panel.show_part("Global")
	await process_frame
	await process_frame
	check("cerrado, alto según contenido (%.0f)" % card.size.y, card.size.y < VIEW.y - Tokens.RESERVA_VERTICAL - 100)


func _check_search() -> void:
	var found: Array = panel.find("tobillo")
	check("buscar «tobillo» da Piernas › Pies", not found.is_empty() and found[0][0] == "cuerpo/Piernas/pies")
	panel.show_tool("cara")
	var shown := []
	panel.tool_shown.connect(func(id: String) -> void: shown.append(id))
	panel.go_to("cuerpo/Piernas/pies")
	check("ir al resultado: herramienta, parte y sección abierta", panel.tool_id == "cuerpo" and panel.part == "Piernas"
		and panel.open_keys() == ["cuerpo/Piernas/pies"] and shown == ["cuerpo"])


func _check_row(holder: Control) -> void:
	var row: Control = SliderRow.new()
	row.setup(FakeEditor.new(), {"id": "ankle", "nombre": "Profundidad", "tipo": "Forma", "neutro": "0.5"}, "", {})
	holder.add_child(row)
	check("fila ≤ 32 px (%.0f)" % row.get_combined_minimum_size().y, row.get_combined_minimum_size().y <= 32.0)
	check("nombre corto ≤ 12 y el largo en la ayuda", row.name_label.text.length() <= Tokens.NOMBRE_MAX
		and row.tooltip_text.begins_with("Profundidad"))
	row.free()
