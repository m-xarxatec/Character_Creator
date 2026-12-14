extends SceneTree
# Revisión de la interfaz (agente revisor-interfaz): mide problemas de maquetación de la ventana. Solo mide: sin límites
# ni veredicto (como medir_memoria.gd). Con ventana (las capturas necesitan tarjeta).
# Uso: (export DISPLAY=:1; ulimit -v 8000000; timeout 900 godot --path pruebas/godot -s revisar_interfaz.gd \
#        -- --salida=<carpeta> [--control] [--tamanos=1280x720,1920x1080] 2>&1 | grep -E 'MEDIDA|ERROR')
#   --salida=<carpeta>: obligatorio; ahí van informe.txt y las capturas <ancho>x<alto>_<nn>_<pantalla>.png.
#   --control: añade en memoria un botón de 10 px y dos botones solapados (control negativo: el informe debe verlos).
#   --tamanos: solo esos tamaños (por defecto 1280×720, 1440×900, 1920×1080 y 2560×1440).
# main.gd se abre dentro de un SubViewport del tamaño pedido (el monitor puede ser más pequeño que 2560×1440); los
# diálogos se incrustan en él. Escala de la interfaz: 1 (la del SubViewport). Recorre las pestañas de arriba, las
# pestañas internas, las zonas de Cuerpo, los modos del Taller, el Estudio, las secciones «▸», los menús desplegables
# y todos los diálogos (Window) que cuelgan de main. Tipos de problema (color del recuadro):
#   solape (rojo)       dos controles visibles que se pisan ≥ 2×2 px, sin ser padre/hijo ni estar apilados a propósito
#                       (PanelContainer, MarginContainer, CenterContainer, AspectRatioContainer); fondos, contenedores y
#                       el visor 3D no cuentan.
#   fuera (naranja)     se sale de la ventana (o del diálogo), o del rectángulo de un padre con recorte que no es un
#                       ScrollContainer; solo el más externo.
#   texto (amarillo)    tamaño < mínimo, o el texto (Label/Button con recorte o «…» automático) necesita más ancho, o
#                       una Label con varias líneas muestra menos. Un «…» escrito en el texto («Nuevo…») no cuenta.
#   pequeño (magenta)   pulsable de menos de 32 px de alto (36 BotonPrincipal, 28 Chip, como dice la guía), y
#                       pestañas de menos de 32 px. Los deslizadores no cuentan (su fila es la zona que se pulsa).
#   pestañas (cian)     TabBar con flechas de desplazamiento o con una pestaña más estrecha que su texto.
#   desborde (azul)     contenedor (sin scroll vertical) cuyo contenido mínimo es más alto que él.
#   diálogo (blanco)    ventana o menú más grande que la ventana, o que se sale de ella.
#   sin ayuda (verde)   pulsable sin tooltip (se busca como Godot: sube por los padres hasta un MOUSE_FILTER_STOP).
# Cada línea del informe: tamaño | pantalla | ruta del nodo (desde main) | tipo | medida. Al final, recuento por tipo y
# tamaño (líneas y nodos únicos).

const SIZES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const TYPES := {"solape": Color.RED, "fuera": Color.ORANGE, "texto": Color.YELLOW, "pequeño": Color.MAGENTA,
	"pestañas": Color.CYAN, "desborde": Color.DODGER_BLUE, "diálogo": Color.WHITE, "sin ayuda": Color.LIME_GREEN}
const MIN_HEIGHT := 32.0
const HEIGHTS := {"BotonPrincipal": 36.0, "Chip": 28.0}
const STACKS := ["PanelContainer", "MarginContainer", "CenterContainer", "AspectRatioContainer"]
const SETTLE := 6  # fotogramas tras cada cambio
const STUDIO_FRAMES := 1200
const TOLERANCE := 1.0  # px: bordes que se tocan no cuentan

var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var out := ""
var host: SubViewport
var main: Control
var size_name := ""
var shot := 0
var problems := {}  # «tamaño|nodo|tipo|medida» → [pantalla primera, veces]
var order: Array = []  # sus claves, en orden de aparición


func _initialize() -> void:
	var sizes: Array = SIZES
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--salida="):
			out = argument.trim_prefix("--salida=")
		elif argument.begins_with("--tamanos="):
			sizes = []
			for text in argument.trim_prefix("--tamanos=").split(","):
				sizes.append(Vector2i(int(text.get_slice("x", 0)), int(text.get_slice("x", 1))))
	if out == "" or DisplayServer.get_name() == "headless":
		print("ERROR: hace falta ventana y --salida=<carpeta>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(320, 180)
	for window_size: Vector2i in sizes:
		await _review(window_size)
	_write_report()
	quit(0)


func _review(window_size: Vector2i) -> void:
	size_name = "%dx%d" % [window_size.x, window_size.y]
	shot = 0
	var started := Time.get_ticks_msec()
	host = SubViewport.new()
	host.size = window_size
	host.gui_embed_subwindows = true
	host.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(host)
	main = load(godot_dir.path_join("app/main.gd")).new()
	host.add_child(main)
	await _frames(3)
	root.content_scale_factor = 1.0
	main.body_view.life_on = false  # sin parpadeo
	if "--control" in OS.get_cmdline_user_args():
		_add_control_fixture()
	for tool: Dictionary in main.Tools.for_platform(main.Platform.current()):  # IB.3: herramientas de la barra
		if tool["tipo"] == "panel":
			await _page(tool["id"], tool["nombre"])
		else:
			main._open_tool_menu(tool["id"], main.capa.bar.buttons[tool["id"]])
			await _screen("Menú " + tool["nombre"])
			main.capa.menus.close()
	main.select_tool("cuerpo")
	await _dialogs()
	print("MEDIDA %s: %d capturas, %d s" % [size_name, shot, (Time.get_ticks_msec() - started) / 1000])
	host.queue_free()
	await _frames(3)


## Una herramienta con cada parte y sus secciones abiertas (IB.3; antes, una pestaña de arriba).
func _page(id: String, title: String) -> void:
	main.select_tool(id)
	if main.studio_panel != null and id == "pose":
		for f in STUDIO_FRAMES:
			if main.studio_panel.is_open():
				break
			await process_frame
	await _screen(title)
	for part: String in main.Tools.parts(id):
		main.capa.panel.show_part(part)
		for section: Node in main.capa.panel.sections:
			section.set_open(true)
		await _screen("%s · %s" % [title, part])
	main.capa.panel.show_part(main.Tools.parts(id)[0])
	await _inner_tabs(title)
	if main.workshop_page.visible:
		for i in main.workshop_page.MODES.size():
			main.workshop_page.select_mode(i)
			await _screen(title + " · " + main.workshop_page.MODES[i])
		main.workshop_page.select_mode(0)
	var worn: Button = null
	if main.piece_panels.has(id):
		worn = _wear_first(main.piece_panels[id])
		if worn != null:
			await _screen(title + " · con pieza")
	await _folds(title)
	await _menus(title)
	if worn != null:
		worn.button_pressed = false
		await _frames(SETTLE)


func _inner_tabs(title: String) -> void:
	for container: TabContainer in _visible_of(main, "TabContainer"):
		if not container.tabs_visible:
			continue
		var was := container.current_tab
		for i in container.get_tab_count():
			if i != was and not container.is_tab_hidden(i):
				container.current_tab = i
				await _screen("%s · %s" % [title, container.get_tab_title(i)])
		container.current_tab = was


## Pelo, Ropa, Accesorios: sin pieza puesta no se ven sus secciones; se pone la primera (en memoria).
func _wear_first(panel: Node) -> Button:
	var cards: Array = []
	for button: Button in _visible_of(panel, "Button"):
		if button.toggle_mode and button.tooltip_text == "Poner o quitar":
			if button.button_pressed:
				return null
			cards.append(button)
	if cards.is_empty():
		return null
	cards[0].button_pressed = true
	return cards[0]


## Las secciones plegables (botón «▸» sin grupo y la cabecera del informe), una a una.
func _folds(title: String) -> void:
	var list: Array = []
	var seen := {}  # una de cada texto (Pelo tiene un «Colores ▸» por peinado)
	for button: Button in _visible_of(main, "Button"):
		if button.toggle_mode and button.button_group == null and not button.button_pressed and "▸" in button.text \
				and not seen.has(button.text):
			seen[button.text] = true
			list.append(button)
	if main.report_section != null and main.report_section.is_visible_in_tree() and not main.report_section.header in list:
		list.append(main.report_section.header)
	for button: Button in list:
		if not is_instance_valid(button) or not button.is_visible_in_tree():
			continue
		var label := button.text.replace("▸", "").strip_edges()
		button.button_pressed = true
		await _screen("%s · %s abierto" % [title, label])
		if is_instance_valid(button):
			button.button_pressed = false
		await _frames(2)


func _menus(title: String) -> void:
	for button: Button in _visible_of(main, "Button"):
		if not (button is MenuButton or button is OptionButton) or button.disabled:
			continue
		var popup: PopupMenu = button.get_popup()
		button.show_popup()
		await _frames(SETTLE)
		if popup.visible:
			await _screen("%s · menú %s" % [title, _label(button)], popup)
		popup.hide()
		await _frames(2)


## Todos los diálogos que cuelgan de main (los menús ya se abrieron desde su botón).
func _dialogs() -> void:
	if main.editor != null:
		main.open_materials()
		main.material_editor.hide()
	var windows: Array = []
	_collect_windows(main, windows)
	for window: Window in windows:
		if window == main.start_screen:
			main.start_screen.show_screen()
		elif window == main.settings:
			main.open_settings()
		elif window == main.licenses:
			window.popup_centered_ratio(0.7)
		elif window is FileDialog:
			window.popup_centered_ratio(0.6)
		else:
			window.popup_centered()
		await _frames(SETTLE)
		if window.visible:
			await _screen("diálogo " + (window.title if window.title != "" else String(window.name)), window)
		window.hide()
		await _frames(2)


func _collect_windows(node: Node, list: Array) -> void:
	for child in node.get_children():
		if child is Window:
			if not (child is PopupMenu) and not (child is FileDialog and child.use_native_dialog):
				list.append(child)
		elif not (child is SubViewport):
			_collect_windows(child, list)


# --- Una pantalla: esperar, medir, capturar ---

func _screen(screen: String, window: Window = null) -> void:
	await _frames(SETTLE)
	if not main.body_view.frame_timer.is_stopped():
		await main.body_view.frame_timer.timeout
		await _frames(2)
	var marks: Array = []  # [tipo, rectángulo en la captura]
	var offset := Vector2.ZERO
	var bounds := Rect2(Vector2.ZERO, Vector2(host.size))
	var target: Node = main
	if window != null:
		offset = Vector2(window.position)
		var outer := Rect2(offset, Vector2(window.size))
		var outside := _outside(outer, bounds)
		if outside > TOLERANCE:
			_add(marks, screen, window, "diálogo", "%dx%d en %s: sale %d px de la ventana" % [window.size.x,
				window.size.y, str(window.position), outside], outer)
		if window is PopupMenu:
			target = null
		else:
			target = window
			bounds = Rect2(Vector2.ZERO, Vector2(window.size))
	if target != null:
		_measure(screen, target, bounds, offset, marks)
	await RenderingServer.frame_post_draw
	var image := host.get_texture().get_image()
	for mark: Array in marks:
		_box(image, mark[1], TYPES[mark[0]])
	shot += 1
	var file := "%s_%02d_%s.png" % [size_name, shot, _slug(screen)]
	image.save_png(out.path_join(file))
	print("MEDIDA %s %s: %d problemas → %s" % [size_name, screen, marks.size(), file])


func _measure(screen: String, target: Node, bounds: Rect2, offset: Vector2, marks: Array) -> void:
	var items: Array = []  # [control, rectángulo visible]
	_walk(target, bounds, [], false, false, items, screen, offset, marks)
	var widgets: Array = []
	for item: Array in items:
		var control: Control = item[0]
		_check_text(screen, control, item[1], offset, marks)
		_check_height(screen, control, item[1], offset, marks)
		_check_tabs(screen, control, item[1], offset, marks)
		_check_tooltip(screen, control, item[1], offset, marks)
		var scrolls: bool = control is ScrollContainer and control.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
		if control is Container and not scrolls:
			var need: float = control.get_combined_minimum_size().y
			if need > control.size.y + TOLERANCE:
				_add(marks, screen, control, "desborde", "contenido %d px en %d px de alto" % [need, control.size.y],
					item[1], offset)
		if _is_widget(control):
			widgets.append([control, _text_rect(control).intersection(item[1]) if control is Label else item[1]])
	for a in widgets.size():
		for b in range(a + 1, widgets.size()):
			_check_overlap(screen, widgets[a], widgets[b], offset, marks)


## Recorre los Control visibles (sin nodos internos de Godot, sin entrar en ventanas ni en el visor 3D).
## clips: rectángulos de los padres con recorte; out_window / out_clip: un padre ya se sale (solo cuenta el externo).
func _walk(node: Node, bounds: Rect2, clips: Array, out_window: bool, out_clip: bool, items: Array, screen: String,
		offset: Vector2, marks: Array, scroll_clip := false) -> void:
	for child in node.get_children():
		if child is Window or child is SubViewport or not (child is Control):
			continue
		var control: Control = child
		if not control.visible:
			continue
		var rect := control.get_global_rect()
		var shown := rect
		for clip: Rect2 in clips:
			shown = shown.intersection(clip)
		if shown.get_area() < 1.0:
			continue
		items.append([control, shown])
		var outside := _outside(shown, bounds)
		var now_out := out_window or outside > TOLERANCE
		if outside > TOLERANCE and not out_window:
			_add(marks, screen, control, "fuera", "sale %d px de la ventana" % outside, shown.intersection(bounds), offset)
		var clipped := out_clip
		if not clips.is_empty() and not scroll_clip and not out_clip:
			var cut := _outside(rect, clips[-1])
			if cut > TOLERANCE:
				_add(marks, screen, control, "fuera", "el padre con recorte le corta %d px" % cut, shown, offset)
				clipped = true
		var child_clips := clips
		if control.clip_contents:
			child_clips = clips + [rect]
		_walk(control, bounds, child_clips, now_out, clipped, items, screen, offset, marks,
			control is ScrollContainer if control.clip_contents else scroll_clip)


func _check_text(screen: String, control: Control, shown: Rect2, offset: Vector2, marks: Array) -> void:
	if not _is_widget(control):
		return
	var minimum := control.get_combined_minimum_size()
	if minimum.x > control.size.x + TOLERANCE or minimum.y > control.size.y + TOLERANCE:
		_add(marks, screen, control, "texto", "mínimo %dx%d > tamaño %dx%d" % [minimum.x, minimum.y, control.size.x,
			control.size.y], shown, offset)
		return
	if control is Label and control.text != "":
		var label: Label = control
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var need := _text_width(label.text, label.get_theme_font("font"), label.get_theme_font_size("font_size"))
			need += label.get_theme_stylebox("normal").get_minimum_size().x
			if need > label.size.x + TOLERANCE:
				_add(marks, screen, control, "texto", "texto %d px en %d px" % [need, label.size.x], shown, offset)
		elif label.get_visible_line_count() < label.get_line_count():
			_add(marks, screen, control, "texto", "%d de %d líneas a la vista" % [label.get_visible_line_count(),
				label.get_line_count()], shown, offset)
	elif control is Button and control.text != "" and not (control is OptionButton):
		var button: Button = control
		if not button.clip_text and button.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			return
		var need := _text_width(button.text, button.get_theme_font("font"), button.get_theme_font_size("font_size"))
		need += button.get_theme_stylebox("normal").get_minimum_size().x
		if button.icon != null and not button.expand_icon:
			var max_width := button.get_theme_constant("icon_max_width")
			var width := float(button.icon.get_width())
			need += (minf(width, max_width) if max_width > 0 else width) + button.get_theme_constant("h_separation")
		if need > button.size.x + TOLERANCE:
			_add(marks, screen, control, "texto", "texto recortado: necesita %d px, tiene %d" % [need, button.size.x],
				shown, offset)


func _check_height(screen: String, control: Control, shown: Rect2, offset: Vector2, marks: Array) -> void:
	if not (control is BaseButton or control is LineEdit or control is SpinBox):
		return
	var limit: float = HEIGHTS.get(String(control.theme_type_variation), MIN_HEIGHT)
	if control.size.y + 0.5 < limit:
		_add(marks, screen, control, "pequeño", "alto %d px (mínimo %d)" % [control.size.y, limit], shown, offset)


func _check_tabs(screen: String, control: Control, shown: Rect2, offset: Vector2, marks: Array) -> void:
	var bar: TabBar = null
	if control is TabBar:
		bar = control
	elif control is TabContainer and control.tabs_visible:
		bar = control.get_tab_bar()
	if bar == null or not bar.is_visible_in_tree():
		return
	var at := bar.get_global_rect().position
	if bar.get_offset_buttons_visible():
		_add(marks, screen, control, "pestañas", "no caben las %d pestañas (salen flechas)" % bar.get_tab_count(),
			bar.get_global_rect(), offset)
	var font := bar.get_theme_font("font")
	var font_size := bar.get_theme_font_size("font_size")
	var margins := bar.get_theme_stylebox("tab_unselected").get_minimum_size().x
	for i in bar.get_tab_count():
		if bar.is_tab_hidden(i):
			continue
		var tab := bar.get_tab_rect(i)
		var need := _text_width(bar.get_tab_title(i), font, font_size) + margins
		var icon := bar.get_tab_icon(i)
		if icon != null:
			need += icon.get_width() + bar.get_theme_constant("h_separation")
		var where := Rect2(at + tab.position, tab.size)
		if need > tab.size.x + TOLERANCE:
			_add(marks, screen, control, "pestañas", "pestaña «%s»: necesita %d px, tiene %d" % [bar.get_tab_title(i),
				need, tab.size.x], where, offset)
		if tab.size.y + 0.5 < MIN_HEIGHT:
			_add(marks, screen, control, "pequeño", "pestaña «%s»: alto %d px (mínimo %d)" % [bar.get_tab_title(i),
				tab.size.y, MIN_HEIGHT], where, offset)
		if bar.get_tab_tooltip(i) == "" and bar.get_tab_count() > 1:
			_add(marks, screen, control, "sin ayuda", "pestaña «%s» sin ayuda" % bar.get_tab_title(i), where, offset)


## Godot busca la ayuda subiendo por los padres hasta un control que pare el ratón (MOUSE_FILTER_STOP).
func _check_tooltip(screen: String, control: Control, shown: Rect2, offset: Vector2, marks: Array) -> void:
	var clickable := control is BaseButton or control is LineEdit or control is TextEdit or control is ItemList \
		or (control is Range and not (control is ProgressBar) and not (control is ScrollBar))
	if not clickable:
		return
	var node: Control = control
	while node != null:
		if node.get_tooltip(node.size / 2.0) != "":
			return
		if node.mouse_filter == Control.MOUSE_FILTER_STOP or node.top_level:
			break
		node = node.get_parent_control()
	_add(marks, screen, control, "sin ayuda", "sin tooltip", shown, offset)


func _check_overlap(screen: String, a: Array, b: Array, offset: Vector2, marks: Array) -> void:
	var first: Control = a[0]
	var second: Control = b[0]
	var shared: Rect2 = a[1].intersection(b[1])
	if shared.size.x < 2.0 or shared.size.y < 2.0:
		return
	if first.is_ancestor_of(second) or second.is_ancestor_of(first):
		return
	var common: Node = first.get_parent()
	while common != null and not common.is_ancestor_of(second):
		common = common.get_parent()
	if common != null and common.get_class() in STACKS:
		return
	_add(marks, screen, first, "solape", "%dx%d px con %s" % [shared.size.x, shared.size.y, _name(second)], shared,
		offset)


# --- Utilidades ---

## Controles que cuentan para solapes y textos: lo que se lee o se pulsa (no fondos, contenedores ni el visor).
static func _is_widget(control: Control) -> bool:
	if control is Label:
		return control.text != ""
	return control is BaseButton or control is LineEdit or control is TextEdit or control is RichTextLabel \
		or control is ItemList or control is Tree or control is TabBar or (control is Range and not (control is ScrollBar))


func _visible_of(node: Node, type: String) -> Array:
	var list: Array = []
	for child in node.get_children():
		if child is Window or child is SubViewport:
			continue
		if child is CanvasItem and not child.visible:
			continue
		if child.is_class(type) and child.is_visible_in_tree():
			list.append(child)
		list.append_array(_visible_of(child, type))
	return list


## Donde se dibuja el texto de una Label (no su rectángulo entero: la pista de la vista ocupa toda la vista).
static func _text_rect(label: Label) -> Rect2:
	var rect := label.get_global_rect()
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var width := rect.size.x
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		width = minf(_text_width(label.text, font, font_size), rect.size.x)
	var line := font.get_height(font_size) + label.get_theme_constant("line_spacing")
	var height := minf(line * maxi(label.get_visible_line_count(), 1), rect.size.y)
	var x: float = rect.position.x + (rect.size.x - width) * {HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}.get(label.horizontal_alignment, 0.0)
	var y: float = rect.position.y + (rect.size.y - height) * {VERTICAL_ALIGNMENT_CENTER: 0.5, VERTICAL_ALIGNMENT_BOTTOM: 1.0}.get(label.vertical_alignment, 0.0)
	return Rect2(x, y, width, height)


static func _text_width(text: String, font: Font, font_size: int) -> float:
	var width := 0.0
	for line in text.split("\n"):
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return width


## Cuántos px sobresale inner de outer (el máximo de los cuatro lados).
static func _outside(inner: Rect2, outer: Rect2) -> float:
	return maxf(maxf(outer.position.x - inner.position.x, outer.position.y - inner.position.y),
		maxf(inner.end.x - outer.end.x, inner.end.y - outer.end.y))


func _add(marks: Array, screen: String, node: Node, type: String, measure: String, rect: Rect2,
		offset := Vector2.ZERO) -> void:
	marks.append([type, Rect2(rect.position + offset, rect.size)])
	var key := "%s|%s|%s|%s" % [size_name, _name(node), type, measure]
	if problems.has(key):
		problems[key][1] += 1
	else:
		problems[key] = [screen, 1]
		order.append(key)


func _name(node: Node) -> String:
	var path := str(main.get_path_to(node))
	var text := _label(node)
	return "%s (%s%s)" % [path, node.get_class(), " «%s»" % text if text != "" else ""]


static func _label(node: Node) -> String:
	var text := ""
	if node is Button or node is Label:
		text = node.text
	elif node is Window:
		text = node.title
	return text.replace("\n", " ").left(30)


static func _slug(text: String) -> String:
	var slug := ""
	for c in text.to_lower():
		slug += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c in "áéíóúñü" else "_"
	while "__" in slug:
		slug = slug.replace("__", "_")
	return slug.trim_prefix("_").trim_suffix("_").left(60)


static func _box(image: Image, rect: Rect2, color: Color) -> void:
	var area := Rect2i(rect).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if area.size.x <= 0 or area.size.y <= 0:
		return
	var w := 2
	image.fill_rect(Rect2i(area.position, Vector2i(area.size.x, mini(w, area.size.y))), color)
	image.fill_rect(Rect2i(area.position.x, area.end.y - mini(w, area.size.y), area.size.x, mini(w, area.size.y)), color)
	image.fill_rect(Rect2i(area.position, Vector2i(mini(w, area.size.x), area.size.y)), color)
	image.fill_rect(Rect2i(area.end.x - mini(w, area.size.x), area.position.y, mini(w, area.size.x), area.size.y), color)


## Control negativo (--control): en memoria, un botón de 10 px de alto y dos botones que se pisan.
func _add_control_fixture() -> void:
	var layer := Control.new()
	layer.name = "ControlNegativo"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(layer)
	var specs := [["BotonDiezPx", Vector2(300, 300), Vector2(80, 10)], ["SolapeA", Vector2(400, 300), Vector2(120, 40)],
		["SolapeB", Vector2(440, 310), Vector2(120, 40)]]
	for spec: Array in specs:
		var button: BaseButton = TextureButton.new() if spec[0] == "BotonDiezPx" else Button.new()  # Button no baja de su mínimo
		button.name = spec[0]
		if button is Button:
			button.text = spec[0]
		button.position = spec[1]
		button.size = spec[2]
		button.tooltip_text = "Control negativo"
		layer.add_child(button)
		button.size = spec[2]


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _write_report() -> void:
	var text := PackedStringArray(["REVISIÓN DE LA INTERFAZ — tamaño | pantalla (primera donde sale; «+N» = en N pantallas más)"
		+ " | nodo | tipo | medida", ""])
	var counts := {}  # tamaño → tipo → problemas
	for key: String in order:
		var parts := key.split("|")
		var seen: Array = problems[key]
		var screen: String = seen[0] + (" (+%d)" % (seen[1] - 1) if seen[1] > 1 else "")
		text.append("%s | %s | %s | %s | %s" % [parts[0], screen, parts[1], parts[2], parts[3]])
		if not counts.has(parts[0]):
			counts[parts[0]] = {}
		counts[parts[0]][parts[2]] = counts[parts[0]].get(parts[2], 0) + 1
	text.append("")
	text.append("RECUENTO de problemas distintos por tamaño y tipo")
	for size_key: String in counts:
		var line := PackedStringArray()
		for type: String in TYPES:
			if counts[size_key].has(type):
				line.append("%s %d" % [type, counts[size_key][type]])
		text.append("%s: %s" % [size_key, ", ".join(line)])
		print("MEDIDA recuento %s: %s" % [size_key, ", ".join(line)])
	text.append("")
	text.append("Colores: " + ", ".join(TYPES.keys().map(func(t: String) -> String: return "%s = %s" % [t, TYPES[t].to_html(false)])))
	var file := FileAccess.open(out.path_join("informe.txt"), FileAccess.WRITE)
	file.store_string("\n".join(text) + "\n")
	file.close()
	print("MEDIDA informe: ", out.path_join("informe.txt"), " (%d problemas distintos)" % order.size())
