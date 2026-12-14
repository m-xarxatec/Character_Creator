extends RefCounted
# Ayudas (tooltip) de la interfaz, en un solo sitio. Godot no deja que una barra, un número o un botón usen la ayuda de
# su fila (paran el ratón), así que main.gd llama a install() y cada control nuevo sin ayuda recibe una:
#   1. la de su fila (un padre cercano que la tenga: la de ayuda_deslizadores.csv);
#   2. si no, la de textos/ayuda_interfaz.csv, por el texto del botón (sin el número final de las zonas) o, en las casillas,
#      por «casilla:<texto>»; las pestañas, por su título.
# Uso: UiHelp.install(get_tree(), get_script().resource_path.get_base_dir())   (carpeta de app/; lee el CSV una sola vez)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const MAX_DEPTH := 3
static var texts := {}


static func install(tree: SceneTree, app_dir: String) -> void:
	if texts.is_empty():
		texts = _load(app_dir.path_join("textos/ayuda_interfaz.csv"))
	if not tree.node_added.is_connected(_on_added):
		tree.node_added.connect(_on_added)


static func _load(path: String) -> Dictionary:
	var map := {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return map
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() >= 2 and line[0] != "":
			map[line[0]] = line[1]
	return map


static func _on_added(node: Node) -> void:
	if node is Control:
		_apply.call_deferred(node)  # a la espera de que su fila le ponga la ayuda y el texto


static func _apply(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var control: Control = node
	if control is TabBar:
		_tabs(control)
	elif control is TabContainer:
		for i in control.get_tab_count():
			if control.get_tab_tooltip(i) == "":
				control.set_tab_tooltip(i, texts.get(control.get_tab_title(i), ""))
	elif _pressable(control) and control.tooltip_text == "":
		control.tooltip_text = inherited(control)
		if control.tooltip_text == "":
			control.tooltip_text = by_text(control)


static func _pressable(control: Control) -> bool:
	return control is BaseButton or control is LineEdit or control is TextEdit or control is ItemList \
		or (control is Range and not (control is ProgressBar) and not (control is ScrollBar))


static func _tabs(bar: TabBar) -> void:
	for i in bar.get_tab_count():
		if bar.get_tab_tooltip(i) == "":
			var title := bar.get_tab_title(i).split("  ·")[0]
			bar.set_tab_tooltip(i, texts.get(title, ""))


## La ayuda del padre más cercano que la tenga (hasta MAX_DEPTH niveles, sin salir de la ventana).
static func inherited(control: Control) -> String:
	var node := control.get_parent_control()
	for i in MAX_DEPTH:
		if node == null or node.top_level:
			break
		if node.tooltip_text != "":
			return node.tooltip_text
		node = node.get_parent_control()
	return ""


static func by_text(control: Control) -> String:
	if not (control is Button) or control is CasillaColor or control is OptionButton:
		return ""
	var key: String = control.text.strip_edges()
	if control is CheckBox:
		key = "casilla:" + key
	else:
		var parts := key.rsplit("   ", true, 1)  # «Cabeza   3»: las zonas llevan su número
		key = parts[0] if parts.size() == 2 and parts[1].is_valid_int() else key
	return texts.get(key, "")
