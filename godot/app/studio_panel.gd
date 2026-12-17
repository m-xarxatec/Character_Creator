extends VBoxContainer
# M11 (ficha ruta/pasos/M11_estudio_poses.md): el panel de la pestaña Estudio. Elegir un hueso (lista o toque en la
# vista), girarlo con tres deslizadores dentro de su rango, guardar y abrir la pose (PoseFile, user://poses/), volver a
# la pose de reposo y guardar un PNG con fondo transparente (user://imagenes/). Todo con botones y deslizadores: vale
# con el dedo (Android). El estudio en sí es studio_view.gd.
# Uso (main.gd):
#   var panel := StudioPanel.new(); panel.setup(body_view)
#   panel.open()     # al elegir la pestaña: hornea en un hilo (F46) y pone el personaje
#   panel.close()    # al irse: guarda la pose para la próxima vez y devuelve el vivo y «Tocar zonas»
# M12 (ficha ruta/pasos/M12_poses.md): biblioteca (de serie en res://datos/poses + las del usuario; un toque la pone),
# espejo, mezcla de dos poses, partes bloqueadas y gestos de mano. Los cálculos son del núcleo (pose_tools.gd); todo
# pasa por _put, que respeta las partes bloqueadas.
#   panel.apply_entry(i)    panel.mirror("Left" | "Right" | "all")    panel.blend_to(0.5)    panel.set_gesture("fist", "Left")
# M13 (ficha ruta/pasos/M13_foto_estudio.md): sección «Foto»: modo de dibujo, vista ortográfica, lente en mm, tamaño
# (1×, 2×, 4×), «Guardar imagen» y «Guardar hoja de giro» (studio_view.gd hace el trabajo).
#   panel.save_image()    panel.save_sheet()     (con el modo, la lente y el tamaño elegidos)
# M54a (ficha ruta/pasos/M54a_capas_png.md): «Guardar capas»: una carpeta con una capa por PNG.   panel.save_layers()
# M54d (ficha ruta/pasos/M54d_hoja_expresiones.md): «Guardar hoja de expresiones»: la cara con cada expresión, en PC y
#   Android (cambia las formas del horneado).   panel.save_expressions()
# M54g (ficha ruta/pasos/M54g_giro_animado.md): «Guardar giro animado»: secuencia PNG y APNG.   panel.save_turn()
# M52 (ficha ruta/pasos/M52_luces_estudio.md): sección «Luces»: hasta StudioLights.MAX_LIGHTS luces de color, con
# animación; con «Mover la luz arrastrando», arrastrar en la vista mueve la elegida (en vez de girar la vista).
#   panel.add_light()    panel.remove_light()    panel.set_light_color(Color.RED)    panel.set_light_mode("pulso")
#   panel.drag_light(Vector2(30, -10))    (píxeles; en el plano de la cámara)
# M53 (ficha ruta/pasos/M53_escena_estudio.md): sección «Escena»: otros personajes de un .gmolde (StudioCast), objetos
# de apoyo, fondo y efectos de foto (StudioScene). La lista «Elemento» tiene primero los personajes y luego los objetos.
#   await panel.add_character(ruta)    panel.add_prop("cubo")    panel.remove_item()    panel.place_item(x, z, giro)
#   panel.set_prop_size(0.8)    panel.set_prop_color(c)    panel.copy_pose()    panel.set_background("liso")
#   panel.set_effect("niebla", true)    (el desenfoque, solo donde Platform.can("desenfoque"))
# M54e (ficha ruta/pasos/M54e_referencia_fondo.md): imagen de referencia detrás del personaje (PNG o JPG).
#   panel.load_reference(ruta)  # "" o el error    panel.set_reference_opacity(0.4)    panel.set_reference_in_photo(true)
#   panel.clear_reference()
# M54f (ficha ruta/pasos/M54f_rejilla_perspectiva.md): rejilla de perspectiva (suelo a cuadros y horizonte).
#   panel.set_grid(true)    panel.set_grid_cell(0.5)    panel.set_grid_in_photo(true)
# D16 (ficha ruta/pasos/D16_niveles_poligonos.md): lista «Polígonos» en Foto: ver el personaje con la calidad de exportar.
#   panel.set_poly_level(2)    (índice de PolyLevels.LEVELS: Completo, Medio, Ligero, Low-poly)
# D10 (ficha ruta/pasos/D10_posar_arrastrando.md): un círculo en cada mano y cada pie; arrastrar desde uno mueve el
# miembro (studio_view.gd, LimbIK); desde otro sitio, la cámara gira. Casilla «Mantener el giro de manos y pies».
# Una parte bloqueada no se arrastra.
# D10c: el círculo tocado queda elegido (chosen_end) y lleva encima el gizmo de las piezas (TransformGizmo) con los
# ejes del personaje: botones «Mover» (flechas, por un eje) y «Girar» (anillos, solo la mano o el pie). Un toque fuera
# del personaje quita la elección.   panel.choose_end(hueso)   panel.set_gizmo_mode(TransformGizmo.Mode.TURN)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const StudioView := preload("studio_view.gd")
const BoneLabels := preload("bone_labels.gd")
const PoseFile := preload("../addons/creador/pose_file.gd")
const Tokens := preload("tema/tokens.gd")
const Seccion := preload("seccion_plegable.gd")  # IB.4
## IB.4: subtítulo (comienzo) → sección; los de SECTION_HEADINGS se ocultan (la sección ya se llama así).
const SECTION_STARTS := {"Biblioteca": "pose/Poses/biblioteca", "Espejo": "pose/Huesos/espejo",
	"Mezcla": "pose/Poses/mezcla", "Bloquear": "pose/Huesos/bloquear", "Foto": "pose/Foto/imagen", "Luces": "pose/Luces/luces",
	"Escena": "pose/Escena/elementos"}
const SECTION_HEADINGS := ["Foto", "Luces", "Escena"]
const PoseTools := preload("../addons/creador/pose_tools.gd")  # M12
const TransformGizmo := preload("transform_gizmo.gd")  # D10c
const WorldPose := preload("../addons/creador/world_pose.gd")  # M12

const AXES := ["x", "y", "z"]
const AXIS_NAMES := {"x": "Eje X (de lado)", "y": "Eje Y (vertical)", "z": "Eje Z (al frente)"}
const IMAGES := "user://imagenes"
const BUILTIN_POSES := "res://datos/poses"  # M12: las poses de serie
const MIRRORS := {"Left": "Izq. → der.", "Right": "Der. → izq.", "all": "Espejo completo"}
const DrawModes := preload("../addons/creador/draw_modes.gd")  # M13
const StudioPhoto := preload("../addons/creador/studio_photo.gd")  # M13
const SCALES := [1.0, 2.0, 4.0]  # M13: tamaño de la imagen × la vista
const LENS_START := 35.0  # M13: el campo de la cámara de la vista (OrbitCamera), para la posición inicial de la lente
const StudioLights := preload("../addons/creador/studio_lights.gd")  # M52
const StudioScene := preload("../addons/creador/studio_scene.gd")  # M53
const StudioCast := preload("studio_cast.gd")  # M53
const Platform := preload("platform.gd")  # M53
const ProjectIO := preload("project_io.gd")  # M53
const SettingsFile := preload("settings_file.gd")  # M53
const PolyLevels := preload("../addons/creador/poly_levels.gd")  # D16
const HANDLE_RADIUS := 9.0  # D10: px del círculo de una mano o un pie
const PLACE_RANGE := 4.0  # M53: metros a cada lado para colocar personajes y objetos

var studio := StudioView.new()
var view: SubViewportContainer  # BodyView
var bone := -1  # el elegido, en el esqueleto del horneado
var keep_box: CheckBox  # D10: «Mantener el giro de manos y pies»
var dragging := -1  # D10: el extremo que se arrastra, o -1
var chosen_end := -1  # D10c: el extremo con el gizmo, o -1
var gizmo: TransformGizmo  # D10c: en view.viewport mientras el Estudio está abierto (si no, null)
var gizmo_modes: Array[Button] = []  # D10c: Mover, Girar
var status: Label
var bone_list: OptionButton
var sliders: Array[HSlider] = []
var axis_labels: Array[Label] = []
var value_labels: Array[Label] = []
var name_edit: LineEdit
var library: Array[Dictionary] = []  # M12: PoseFile.library, lo que muestra library_list
var library_list: ItemList
var blend_lists: Array[OptionButton] = []  # A y B
var blend_slider: HSlider
var lock_boxes := {}  # parte → CheckBox
var buttons: Array[Button] = []  # los que necesitan el personaje puesto
var _syncing := false  # al poner los deslizadores desde la pose, no se gira
var _touch_was := false  # «Tocar zonas» antes de entrar
var _opened := false  # open() sin su close()
var _press_at := Vector2.INF
var mode_list: OptionButton  # M13
var poly_list: OptionButton  # D16
var ortho_box: CheckBox
var lens_slider: HSlider
var lens_label: Label
var scale_list: OptionButton
var format_list: OptionButton  # M54c: forma de la foto (StudioPhoto.FORMATS)
var frame: Control  # M54c: el marco sobre la vista (null hasta setup)
var light_list: OptionButton  # M52: la luz elegida
var light_color: CasillaColor
var light_mode: OptionButton
var drag_box: CheckBox
var light_clock := 0.0  # M52: segundos de la animación de las luces
var item_list: OptionButton  # M53: personaje u objeto elegido; metadato ["personaje" | "objeto", índice]
var shape_list: OptionButton
var place_sliders: Array[HSlider] = []  # izq./der., delante/detrás, giro
var size_slider: HSlider
var prop_color: CasillaColor
var background_list: OptionButton
var background_colors: Array[CasillaColor] = []  # arriba, abajo
var effect_boxes := {}  # efecto → CheckBox (sin «desenfoque» donde Platform no lo tiene)
var character_dialog: FileDialog
var reference_dialog: FileDialog  # M54e
var reference_opacity: HSlider
var reference_box: CheckBox  # «Sale en la foto»
var grid_box: CheckBox  # M54f: «Rejilla de perspectiva»
var grid_cell: HSlider
var grid_photo_box: CheckBox  # M54f: «Sale en la foto»


func _ready() -> void:
	add_theme_constant_override("separation", Tokens.ESPACIO[2])
	var title := Label.new()
	title.text = "Estudio de poses"
	title.theme_type_variation = "TituloZona"
	add_child(title)
	status = _hint("Elige un hueso en la lista o tócalo en el personaje. Arrastra los círculos de manos y pies.")
	bone_list = OptionButton.new()
	for name: String in BoneLabels.BONES:
		bone_list.add_item(BoneLabels.label(name))
		bone_list.set_item_metadata(bone_list.item_count - 1, name)
	bone_list.item_selected.connect(func(index: int) -> void: select_bone(studio.skeleton.find_bone(bone_list.get_item_metadata(index))))
	bone_list.tooltip_text = "Elige qué hueso del personaje quieres girar"
	add_child(bone_list)
	buttons.append(bone_list)
	keep_box = CheckBox.new()  # D10
	keep_box.text = "Mantener el giro de manos y pies"
	keep_box.button_pressed = true
	keep_box.tooltip_text = "Al arrastrar una mano o un pie, conserva su orientación; apagada, gira con el brazo o la pierna"
	keep_box.custom_minimum_size.y = Tokens.ALTO_MINIMO
	add_child(keep_box)
	buttons.append(keep_box)
	var gizmo_row := _row()  # D10c
	var group := ButtonGroup.new()
	for mode: int in [TransformGizmo.Mode.MOVE, TransformGizmo.Mode.TURN]:
		var button := Button.new()
		button.text = "Mover" if mode == TransformGizmo.Mode.MOVE else "Girar"
		button.tooltip_text = "Mano o pie elegido: flechas para moverlo por un eje" if mode == TransformGizmo.Mode.MOVE \
				else "Mano o pie elegido: anillos para girarlo"
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = mode == TransformGizmo.Mode.MOVE
		button.custom_minimum_size.y = Tokens.ALTO_MINIMO
		button.toggled.connect(func(on: bool) -> void:
			if on:
				set_gizmo_mode(mode))
		gizmo_row.add_child(button)
		gizmo_modes.append(button)
		buttons.append(button)
	for axis: String in AXES:
		_slider_row()
	var row := _row()
	_button(row, "Restablecer hueso", func() -> void:
		if bone >= 0:
			studio.reset_bone(bone)
			_sync())
	_button(row, "Pose de reposo", reset_pose)
	add_child(HSeparator.new())
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Nombre de la pose"
	name_edit.tooltip_text = "Nombre con el que se guardará la pose"
	add_child(name_edit)
	_button(_row(), "Guardar pose", func() -> void: save_pose(name_edit.text))
	add_child(HSeparator.new())
	_build_m12()
	add_child(HSeparator.new())
	_build_photo()
	add_child(HSeparator.new())
	_build_lights()  # M52
	add_child(HSeparator.new())
	_build_scene()  # M53
	_set_ready(false)


## IB.4: [[clave, título, caja], …]: los controles de siempre repartidos en Pose › Poses, Huesos, Manos, Escena, Luces y
## Foto (diseno/maqueta_v3.md §3.2). Se recorren en orden: cada subtítulo abre su sección; unos pocos van a otra
## (nombre y «Guardar pose», «Pose de reposo» y «Copiar la pose» a Poses › Pose; vista ortográfica, lente y rejilla
## a Escena › Cámara; el mensaje de estado, a Foto › Guardar). Llamar tras setup().
func sections() -> Array:
	var groups := {}
	var order: Array[String] = []
	var put := func(key: String, node: Control) -> void:
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(node)
	var current := "pose/Huesos/hueso"
	put.call("pose/Foto/guardar", status)
	for child: Node in get_children():
		if not child is Control or child == status:
			continue
		var node: Control = child
		if node is HSeparator or (node is Label and node.theme_type_variation == "TituloZona"):
			node.hide()
			continue
		if node is Label and node.theme_type_variation == "" and not node in axis_labels:
			var heading := _section_of(node.text)
			if heading != "":
				current = heading
			if node.text in SECTION_HEADINGS:
				node.hide()
				continue
			node.theme_type_variation = "Pista"
		var key := current
		if node == name_edit or _holds(node, "Guardar pose") or _holds(node, "Copiar la pose"):
			key = "pose/Poses/pose"
		elif node == ortho_box or node == lens_slider.get_parent() or node == grid_cell.get_parent() \
				or node.is_ancestor_of(grid_box) or node.is_ancestor_of(grid_photo_box):
			key = "pose/Escena/camara"
		elif node == background_list.get_parent():
			current = "pose/Escena/fondo"
			key = current
		elif _holds(node, "Guardar imagen (PNG)"):
			key = "pose/Foto/guardar"
		put.call(key, node)
	var rest: Button = _find_button(self, "Pose de reposo")
	if rest != null:
		var row := HBoxContainer.new()
		rest.reparent(row, false)
		put.call("pose/Poses/pose", row)
	var found := []
	for key: String in order:
		found.append([key, "", Seccion.gather(groups[key])])
	return found


## IB.4: subtítulo → su sección ("" si no abre ninguna).
func _section_of(text: String) -> String:
	for start: String in SECTION_STARTS:
		if text.begins_with(start):
			return SECTION_STARTS[start]
	if text.begins_with("Gestos"):
		return "pose/Manos/izquierda" if "izq" in text else "pose/Manos/derecha"
	return ""


func _holds(node: Node, text: String) -> bool:
	return _find_button(node, text) != null


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text:
		return node
	for child: Node in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func setup(body_view: SubViewportContainer) -> void:
	view = body_view
	studio.entered.connect(_on_entered)
	view.gui_input.connect(_on_view_input)
	frame = Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(_draw_frame)
	view.resized.connect(frame.queue_redraw)
	view.add_child(frame)


func open() -> void:
	if not _opened:
		_touch_was = view.touch_zones
	_opened = true
	view.set_touch_zones(false)  # un toque elige hueso, no zona (si no, saltaría a Cuerpo)
	if gizmo == null:  # D10c
		gizmo = TransformGizmo.new()
		gizmo.visible = false
		gizmo.mode = TransformGizmo.Mode.MOVE if gizmo_modes[0].button_pressed else TransformGizmo.Mode.TURN
		gizmo.moved_by.connect(_on_gizmo_moved)
		gizmo.turned_by.connect(_on_gizmo_turned)
		gizmo.released.connect(_sync)
		view.viewport.add_child(gizmo)  # después de la cámara: recibe la entrada antes
	_fill_poses()
	if studio.character != null:
		_on_entered(OK)
		return
	_set_ready(false)
	status.text = "Preparando el estudio…"
	studio.enter_async(view)


func close() -> void:
	if not _opened:
		return
	_opened = false
	choose_end(-1)  # D10c
	if gizmo != null:
		gizmo.free()
		gizmo = null
	studio.leave()
	_set_ready(false)
	frame.queue_redraw()
	view.set_touch_zones(_touch_was)


func is_open() -> bool:
	return studio.character != null


## Si el Estudio está abierto (herramienta «Pose»). No vale is_visible_in_tree(): con la interfaz B (IB.3) el panel
## vive en el almacén oculto y solo sus controles salen en la herramienta (D10 dejaba sin círculos, toques ni gizmo).
func _active() -> bool:
	return _opened and is_open()


func select_bone(index: int) -> void:
	bone = index
	if bone < 0:
		return
	var name := studio.skeleton.get_bone_name(bone)
	bone_list.select(BoneLabels.BONES.find(name))
	var limit: Dictionary = studio.bone_limit(bone)
	for i in 3:
		var bounds: Array = limit[AXES[i]]
		sliders[i].min_value = bounds[0]
		sliders[i].max_value = bounds[1]
		axis_labels[i].text = AXIS_NAMES[AXES[i]] + ("  · sobre sí mismo" if limit["giro"] == AXES[i] else "")
	status.text = BoneLabels.label(name)
	_sync()


## Gira el hueso elegido a los grados de los deslizadores (el estudio los recorta a su rango).
func turn_to(angles: Vector3) -> Vector3:
	var result: Vector3 = studio.set_own_degrees(bone, angles)
	_sync()
	return result


func reset_pose() -> void:
	studio.reset_pose()
	_sync()
	status.text = "Pose de reposo"


func save_pose(text: String) -> Error:
	var name := PoseFile.safe_name(text)
	var error := PoseFile.save(PoseFile.build(studio.skeleton, view.species.manifest["species"]), name) \
		if name != "" and studio.skeleton != null else ERR_INVALID_PARAMETER
	status.text = ("Pose guardada: %s" % ProjectSettings.globalize_path(PoseFile.path_for(name))) if error == OK \
		else "Escribe un nombre para la pose (letras y números)." if name == "" else "No se pudo guardar la pose."
	_fill_poses()
	return error


func open_pose(name: String) -> Error:
	return _open_file(PoseFile.path_for(name), name)


## M12: pone la pose i de la biblioteca (respeta las partes bloqueadas).
func apply_entry(index: int) -> Error:
	if index < 0 or index >= library.size():
		return ERR_INVALID_PARAMETER
	return _open_file(library[index]["path"], library[index]["name"])


## M12: "Left" = la izquierda del personaje reflejada sobre la derecha; "Right", al revés; "all", espejo completo.
func mirror(mode: String) -> void:
	if studio.skeleton == null:
		return
	var now := _own_now()
	_put(PoseTools.mirror_all(now) if mode == "all" else PoseTools.mirror_side(now, mode))
	status.text = MIRRORS[mode]


## M12: mezcla de las poses elegidas en A y B (0 = A, 1 = B), dentro de los límites si están encendidos.
func blend_to(weight: float) -> Error:
	var poses: Array[Dictionary] = []
	for list: OptionButton in blend_lists:
		var pose := PoseFile.load_file(library[list.selected]["path"]) if list.selected >= 0 else {}
		if pose.is_empty() or studio.skeleton == null:
			return ERR_INVALID_DATA
		poses.append(PoseTools.own_turns(studio.skeleton, WorldPose.from_data(pose["huesos"])))
	var limits: Dictionary = view.joint_limits if view.limits_on else {}
	_put(PoseTools.blend(poses[0], poses[1], weight, limits))
	status.text = "Mezcla: %d %% de B" % roundi(weight * 100.0)
	return OK


## M12: un gesto (clave de PoseTools.GESTURE_NAMES) en una mano ("Left" o "Right"); solo cambia sus dedos.
func set_gesture(gesture: String, side: String) -> void:
	if studio.skeleton == null:
		return
	var target := _own_now()
	target.merge(PoseTools.gesture(gesture, side), true)
	_put(target)
	status.text = "%s: %s" % [PoseTools.ZONES[side.to_lower() + "_hand"], PoseTools.GESTURE_NAMES[gesture]]


## M12: las partes con su casilla marcada.
func locked() -> Array:
	return lock_boxes.keys().filter(func(zone: String) -> bool: return lock_boxes[zone].button_pressed)


func _open_file(path: String, name: String) -> Error:
	var pose := PoseFile.load_file(path)
	if pose.is_empty() or studio.skeleton == null:
		status.text = "No se pudo abrir la pose «%s»." % name
		return ERR_INVALID_DATA
	_put(PoseTools.own_turns(studio.skeleton, WorldPose.from_data(pose["huesos"])))
	status.text = "Pose abierta: %s" % name
	return OK


## M12: la pose actual en giros propios.
func _own_now() -> Dictionary:
	return PoseTools.own_turns(studio.skeleton, WorldPose.all_deltas(studio.skeleton))


## M12: pone una pose (giros propios) salvo en las partes bloqueadas; con los límites del estudio (load_pose).
func _put(own: Dictionary) -> void:
	var result := PoseTools.merge(_own_now(), own, locked())
	studio.load_pose(WorldPose.to_data(PoseTools.world_deltas(studio.skeleton, result)))
	_sync()


func save_image() -> Error:
	var path := _image_path("estudio")
	status.text = "Guardando la imagen…"
	var error: Error = await studio.save_png(path, chosen_scale())
	_say_saved(error, path, "Imagen guardada")
	return error


## M13: frente, ¾, lado y espalda en un PNG.
func save_sheet() -> Error:
	var path := _image_path("hoja_de_giro")
	status.text = "Guardando la hoja de giro…"
	var error: Error = await studio.save_sheet(path, chosen_scale())
	_say_saved(error, path, "Hoja de giro guardada")
	return error


## M54g: una vuelta del personaje: secuencia en giro_<fecha>/ y APNG en giro_<fecha>.png.
func save_turn() -> Error:
	var folder := _image_path("giro").get_basename()
	status.text = "Guardando el giro animado…"
	var error: Error = await studio.save_turn(folder, chosen_scale())
	_say_saved(error, folder + ".png", "Giro animado guardado")
	return error


## M54d: la cara con cada expresión VRM en un PNG.
func save_expressions() -> Error:
	var path := _image_path("hoja_de_expresiones")
	status.text = "Guardando la hoja de expresiones…"
	var error: Error = await studio.save_expressions(path, chosen_scale())
	_say_saved(error, path, "Hoja de expresiones guardada")
	return error


## M54a: el mismo encuadre en capas (StudioPhoto.LAYERS), en la carpeta capas_<fecha>.
func save_layers() -> Error:
	var folder := _image_path("capas").get_basename()
	status.text = "Guardando las capas…"
	var error: Error = await studio.save_layers(folder, chosen_scale())
	_say_saved(error, folder, "Capas guardadas")
	return error


## M54b: las mismas capas en un solo archivo OpenRaster (.ora) para Krita o GIMP.
func save_layers_ora() -> Error:
	var path := _image_path("capas").get_basename() + ".ora"
	status.text = "Guardando las capas (.ora)…"
	var error: Error = await studio.save_layers_ora(path, chosen_scale())
	_say_saved(error, path, "Capas (.ora) guardadas")
	return error


## M54c: la forma de la foto (índice de StudioPhoto.FORMATS) y su marco en la vista.
func set_format(index: int) -> void:
	studio.ratio = StudioPhoto.FORMATS[index][1]
	format_list.select(index)
	status.text = "Formato: " + StudioPhoto.FORMATS[index][0]
	if frame != null:
		frame.queue_redraw()


func _draw_frame() -> void:
	if not is_open():
		return
	if studio.ratio > 0.0:
		var rect := StudioPhoto.frame_rect(Vector2i(frame.size), studio.ratio)
		frame.draw_rect(Rect2(rect), Tokens.MARCO_FOTO, false, 2.0)
	if not _active():
		return
	var all: Dictionary = studio.handles()  # D10: los círculos de manos y pies
	for end: int in all:
		frame.draw_circle(all[end], HANDLE_RADIUS, Tokens.MARCO_FOTO, end == dragging, 2.0)


func chosen_scale() -> float:
	return SCALES[maxi(scale_list.selected, 0)]


func _image_path(prefix: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	return IMAGES.path_join("%s_%s.png" % [prefix, stamp])


func _say_saved(error: Error, path: String, done: String) -> void:
	if error != OK:
		status.text = "No se pudo guardar la imagen."
		return
	var size: Vector2i = studio.last_size
	var capped := done == "Imagen guardada" and size.y < floori(view.viewport.size.y * chosen_scale())
	status.text = "%s (%d × %d px%s): %s" % [done, size.x, size.y, ", reducida al tope de memoria" if capped else "",
		ProjectSettings.globalize_path(path)]


## D16: el personaje con otra calidad (índice de PolyLevels.LEVELS); se vuelve a hornear con la misma pose.
func set_poly_level(index: int) -> void:
	poly_list.select(index)
	if studio.character != null or studio.busy():
		_set_ready(false)
		status.text = "Preparando el personaje en «%s»…" % poly_list.get_item_text(index)
	studio.set_poly_ratio(PolyLevels.LEVELS.values()[index])


func _on_entered(error: Error) -> void:
	if error != OK:
		status.text = "No se pudo preparar el estudio."
		return
	_set_ready(true)
	frame.queue_redraw()
	_fill_items([])  # M53: los objetos siguen; los personajes extra se fueron al salir
	if bone < 0 or bone >= studio.skeleton.get_bone_count():
		bone = studio.skeleton.find_bone(BoneLabels.BONES[bone_list.selected if bone_list.selected >= 0 else 0])
	select_bone(bone)
	if poly_list.selected > 0:  # D16: con menos polígonos, cuántos quedan
		status.text = "%s: %d triángulos" % [poly_list.get_item_text(poly_list.selected), studio.triangles]


## Toque sin arrastrar en la vista (como body_view con las zonas): elige el hueso más cercano.
## M52: con «Mover la luz arrastrando», arrastrar mueve la luz elegida y la vista no gira (el evento se acepta aquí).
func _on_view_input(event: InputEvent) -> void:
	if not _active():
		return
	if _drag_handle(event):  # D10
		view.accept_event()
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and not event.ctrl_pressed \
			and drag_box.button_pressed and light_list.selected >= 0:
		drag_light(event.relative)
		view.accept_event()
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or event.ctrl_pressed:
		return
	if event.pressed:
		_press_at = event.position if gizmo == null or gizmo.handle_at(event.position) < 0 else Vector2.INF  # D10c: el gizmo no es un toque
	elif _press_at.distance_to(event.position) < view.CLICK_SLOP:
		var picked: int = studio.pick_bone(event.position)
		if picked >= 0:
			select_bone(picked)
		else:
			choose_end(-1)  # D10c: un toque fuera del personaje quita el gizmo


## D10: pulsar en un círculo empieza a arrastrar ese extremo, mover lo lleva, soltar acaba. true = el evento es suyo
## (la cámara no gira). Con «Mover la luz arrastrando» puesta, manda la luz.
func _drag_handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		if dragging < 0 or not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			return false
		studio.drag_end(dragging, event.position, keep_box.button_pressed)
		return true
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not event.pressed:
		if dragging < 0:
			return false
		dragging = -1
		_sync()
		return true
	if event.ctrl_pressed or drag_box.button_pressed:
		return false
	var end: int = studio.pick_handle(event.position)
	if end < 0:
		return false
	var name: String = studio.skeleton.get_bone_name(end)
	if PoseTools.zone_of(name) in locked():
		status.text = "%s está bloqueado." % PoseTools.ZONES[PoseTools.zone_of(name)]
		_press_at = event.position  # al soltar sin mover, el toque elige el hueso como siempre
		return true
	dragging = end
	choose_end(end)  # D10c
	studio.begin_drag(end)
	status.text = BoneLabels.label(name)
	return true


## D10c: el extremo que lleva el gizmo (-1: ninguno).
func choose_end(end: int) -> void:
	chosen_end = end
	_place_gizmo()


func set_gizmo_mode(mode: int) -> void:
	if gizmo != null:
		gizmo.mode = mode
	gizmo_modes[0 if mode == TransformGizmo.Mode.MOVE else 1].set_pressed_no_signal(true)


func _place_gizmo() -> void:
	if gizmo == null:
		return
	gizmo.visible = chosen_end >= 0 and _active()
	if gizmo.visible:
		gizmo.target = studio.end_frame(chosen_end)


func _on_gizmo_moved(axis: Vector3, meters: float) -> void:
	if _end_free():
		studio.move_end(chosen_end, axis, meters, keep_box.button_pressed)
		_place_gizmo()


func _on_gizmo_turned(axis: Vector3, radians: float) -> void:
	if _end_free():
		studio.turn_end(chosen_end, axis, radians)


## D10c: hay extremo elegido y su parte no está bloqueada (si lo está, lo dice).
func _end_free() -> bool:
	if chosen_end < 0 or not is_open():
		return false
	var zone := PoseTools.zone_of(studio.skeleton.get_bone_name(chosen_end))
	if zone in locked():
		status.text = "%s está bloqueado." % PoseTools.ZONES[zone]
		return false
	return true


## Los deslizadores y sus valores, desde la pose de ahora (sin girar nada).
func _sync() -> void:
	if bone < 0 or studio.skeleton == null:
		return
	var angles: Vector3 = studio.own_degrees(bone)
	_syncing = true
	for i in 3:
		sliders[i].value = angles[i]
		value_labels[i].text = "%d°" % roundi(angles[i])
	_syncing = false


func _on_slider(_value: float) -> void:
	if _syncing or bone < 0 or studio.skeleton == null:
		return
	turn_to(Vector3(sliders[0].value, sliders[1].value, sliders[2].value))


func _fill_poses() -> void:
	library = PoseFile.library(BUILTIN_POSES)
	library_list.clear()
	for list: OptionButton in blend_lists:
		list.clear()
	for entry: Dictionary in library:
		var label: String = entry["name"].replace("_", " ") + ("  (mía)" if entry["mine"] else "")
		library_list.add_item(label)
		for list: OptionButton in blend_lists:
			list.add_item(label)
	for i in blend_lists.size():
		blend_lists[i].select(mini(i, library.size() - 1))


## M12: biblioteca, espejo, mezcla, partes bloqueadas y gestos. Con el dedo: toques, casillas y un deslizador.
func _build_m12() -> void:
	_subtitle("Biblioteca: un toque pone la pose")
	library_list = ItemList.new()
	library_list.auto_height = true
	library_list.add_theme_constant_override("v_separation", Tokens.ESPACIO[2])
	library_list.item_clicked.connect(func(index: int, _at: Vector2, _button: int) -> void: apply_entry(index))
	add_child(library_list)
	_subtitle("Espejo (lado = el del personaje)")
	var flow := _flow()
	for mode: String in MIRRORS:
		_button(flow, MIRRORS[mode], func() -> void: mirror(mode))
	_subtitle("Mezcla de dos poses")
	for title: String in ["A", "B"]:
		var row := _row()
		var label := Label.new()
		label.text = title
		row.add_child(label)
		var list := OptionButton.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.custom_minimum_size.y = Tokens.ALTO_MINIMO
		row.add_child(list)
		blend_lists.append(list)
		buttons.append(list)
	blend_slider = HSlider.new()
	blend_slider.max_value = 1.0
	blend_slider.step = 0.05
	blend_slider.custom_minimum_size.y = Tokens.ALTO_MINIMO
	blend_slider.value_changed.connect(func(value: float) -> void:
		if not _syncing and studio.skeleton != null:
			blend_to(value))
	add_child(blend_slider)
	sliders.append(blend_slider)
	_subtitle("Bloquear partes (no cambian al poner, espejar, mezclar ni con gestos)")
	var grid := HFlowContainer.new()  # 2 columnas fijas no cabían en el panel
	add_child(grid)
	for zone: String in PoseTools.ZONES:
		var box := CheckBox.new()
		box.text = PoseTools.ZONES[zone]
		box.custom_minimum_size.y = Tokens.ALTO_MINIMO
		grid.add_child(box)
		lock_boxes[zone] = box
	for side: String in ["Left", "Right"]:
		_subtitle("Gestos: " + PoseTools.ZONES[side.to_lower() + "_hand"].to_lower())
		flow = _flow()
		for gesture: String in PoseTools.GESTURE_NAMES:
			_button(flow, PoseTools.GESTURE_NAMES[gesture], func() -> void: set_gesture(gesture, side))


## M13: la sección «Foto». Listas, casilla y deslizador: valen con el dedo.
func _build_photo() -> void:
	_subtitle("Foto")
	mode_list = _option("Dibujo")
	for key: String in DrawModes.MODES:
		mode_list.add_item(DrawModes.MODES[key])
		mode_list.set_item_metadata(mode_list.item_count - 1, key)
	mode_list.item_selected.connect(func(index: int) -> void:
		studio.set_draw_mode(mode_list.get_item_metadata(index))
		status.text = "Dibujo: " + mode_list.get_item_text(index))
	poly_list = _option("Polígonos")  # D16: la calidad con la que se exportaría, para verla antes
	for level: String in PolyLevels.LEVELS:
		poly_list.add_item(level)
	poly_list.tooltip_text = "Ver el personaje con menos polígonos, como saldría al exportar\ncon esa calidad (Completo, Medio, Ligero o Low-poly)"
	poly_list.item_selected.connect(set_poly_level)
	ortho_box = CheckBox.new()
	ortho_box.text = "Vista ortográfica (sin perspectiva)"
	ortho_box.custom_minimum_size.y = Tokens.ALTO_MINIMO
	ortho_box.toggled.connect(func(_on: bool) -> void: _set_lens())
	add_child(ortho_box)
	buttons.append(ortho_box)
	var row := _row()
	var label := Label.new()
	label.text = "Lente"
	row.add_child(label)
	lens_slider = HSlider.new()
	lens_slider.min_value = StudioView.MIN_FOCAL
	lens_slider.max_value = StudioView.MAX_FOCAL
	lens_slider.step = 1.0
	lens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lens_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lens_slider.custom_minimum_size.y = Tokens.ALTO_MINIMO
	lens_slider.set_value_no_signal(roundf(StudioPhoto.focal_for(LENS_START)))
	lens_slider.value_changed.connect(func(_value: float) -> void: _set_lens())
	row.add_child(lens_slider)
	sliders.append(lens_slider)
	lens_label = Label.new()
	lens_label.custom_minimum_size.x = 64
	lens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lens_label.text = "%d mm" % lens_slider.value
	row.add_child(lens_label)
	scale_list = _option("Tamaño")
	for scale: float in SCALES:
		scale_list.add_item("%d× la vista" % scale)
	format_list = _option("Formato")
	for entry: Array in StudioPhoto.FORMATS:
		format_list.add_item(entry[0])
	format_list.item_selected.connect(set_format)
	var flow := _flow()
	_button(flow, "Guardar imagen (PNG)", save_image)
	_button(flow, "Guardar hoja de giro (PNG)", save_sheet)
	_button(flow, "Guardar giro animado", save_turn).tooltip_text = "Una vuelta en %d vistas: una carpeta con un PNG por vista\ny un PNG animado (APNG) que gira sin parar" % StudioPhoto.GIRO_FRAMES
	_button(flow, "Guardar hoja de expresiones (PNG)", save_expressions).tooltip_text = "La cara de frente con cada expresión: neutra, alegre, enfadada, triste,\nsorpresa, ojos cerrados y las bocas aa, ih, ou, ee, oh"
	_button(flow, "Guardar capas (PNG)", save_layers).tooltip_text = "Color, color plano, líneas, silueta, profundidad y normales,\nun PNG por capa en una carpeta, sin fondo ni objetos"
	_button(flow, "Guardar capas (.ora)", save_layers_ora).tooltip_text = "Las mismas capas en un archivo OpenRaster, para Krita o GIMP"


## M52: las luces del estudio.
func _build_lights() -> void:
	_subtitle("Luces")
	light_list = _option("Luz")
	var row := _row()
	_button(row, "Añadir luz", add_light)
	_button(row, "Quitar luz", remove_light)
	row = _row()
	var label := Label.new()
	label.text = "Color"
	row.add_child(label)
	light_color = CasillaColor.new()
	light_color.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	light_color.custom_minimum_size.y = Tokens.ALTO_MINIMO
	light_color.edit_alpha = false
	light_color.color_changed.connect(set_light_color)
	row.add_child(light_color)
	buttons.append(light_color)
	light_mode = _option("Animación")
	for key: String in StudioLights.MODES:
		light_mode.add_item(StudioLights.MODES[key])
		light_mode.set_item_metadata(light_mode.item_count - 1, key)
	light_mode.item_selected.connect(func(index: int) -> void: set_light_mode(light_mode.get_item_metadata(index)))
	drag_box = CheckBox.new()
	drag_box.text = "Mover la luz arrastrando"
	drag_box.custom_minimum_size.y = Tokens.ALTO_MINIMO
	add_child(drag_box)
	buttons.append(drag_box)
	light_list.item_selected.connect(func(_index: int) -> void: _show_light())


func _process(delta: float) -> void:
	if _active():  # D10: los círculos siguen a la cámara
		frame.queue_redraw()
	_place_gizmo()  # D10c
	if studio.character != null and not studio.lights.entries.is_empty():
		light_clock += delta
		studio.lights.step(light_clock)
	if studio.character != null and studio.scene.effects["desenfoque"]:  # M53: enfoca la cadera del principal
		var hips: int = studio.skeleton.find_bone("Hips")
		var at: Vector3 = studio.skeleton.global_transform * studio.skeleton.get_bone_global_pose(maxi(hips, 0)).origin
		studio.scene.set_focus(view.viewport.get_camera_3d().global_position.distance_to(at))


func add_light() -> int:
	var i := studio.lights.add()
	if i < 0:
		status.text = "Como mucho %d luces." % StudioLights.MAX_LIGHTS
		return i
	_fill_lights(i)
	status.text = "Luz %d añadida." % (i + 1)
	return i


func remove_light() -> void:
	if light_list.selected < 0:
		return
	studio.lights.remove(light_list.selected)
	_fill_lights(mini(light_list.selected, studio.lights.entries.size() - 1))
	status.text = "Luz quitada."


func set_light_color(color: Color) -> void:
	if light_list.selected >= 0:
		studio.lights.set_color(light_list.selected, color)


func set_light_mode(mode: String) -> void:
	if light_list.selected >= 0:
		studio.lights.set_mode(light_list.selected, mode)


## Píxeles arrastrados → metros a la distancia de la luz, en el plano de la cámara (como el desplazamiento con Ctrl).
func drag_light(pixels: Vector2) -> void:
	var i := light_list.selected
	var camera: Camera3D = view.viewport.get_camera_3d()
	if i < 0 or camera == null:
		return
	var height := maxf(float(view.viewport.size.y), 1.0)
	var depth: float = camera.global_position.distance_to(studio.lights.entries[i]["position"])
	var meters: float = camera.size / height if camera.projection == Camera3D.PROJECTION_ORTHOGONAL \
		else 2.0 * depth * tan(deg_to_rad(camera.fov) / 2.0) / height
	if view.camera.mirrored:
		pixels.x = -pixels.x
	studio.lights.drag(i, camera.global_basis.x, camera.global_basis.y, pixels, meters)


## La lista de luces, con la elegida (-1: ninguna).
func _fill_lights(selected: int) -> void:
	light_list.clear()
	for i in studio.lights.entries.size():
		light_list.add_item("Luz %d" % (i + 1))
	light_list.select(selected)
	_show_light()


func _show_light() -> void:
	var i := light_list.selected
	if i < 0:
		return
	light_color.color = studio.lights.entries[i]["color"]
	light_mode.select(StudioLights.MODES.keys().find(studio.lights.entries[i]["mode"]))


## M53: la escena del estudio.
func _build_scene() -> void:
	_subtitle("Escena")
	item_list = _option("Elemento")
	item_list.item_selected.connect(func(_index: int) -> void: _show_item())
	var row := _row()
	_button(row, "Añadir personaje…", _pick_character)
	_button(row, "Quitar", remove_item)
	shape_list = _option("Objeto")
	for key: String in StudioScene.SHAPES:
		shape_list.add_item(StudioScene.SHAPES[key])
		shape_list.set_item_metadata(shape_list.item_count - 1, key)
	_button(_row(), "Añadir objeto", func() -> void: add_prop(shape_list.get_item_metadata(maxi(shape_list.selected, 0))))
	for text: String in ["Izq. / der.", "Delante / detrás", "Giro"]:
		var limit := 180.0 if text == "Giro" else PLACE_RANGE
		place_sliders.append(_scene_slider(text, -limit, limit, 1.0 if text == "Giro" else 0.05))
	size_slider = _scene_slider("Tamaño", 0.1, 6.0, 0.05)
	for slider: HSlider in place_sliders:
		slider.value_changed.connect(func(_value: float) -> void:
			if not _syncing:
				place_item(place_sliders[0].value, place_sliders[1].value, place_sliders[2].value))
	size_slider.value_changed.connect(func(value: float) -> void: if not _syncing: set_prop_size(value))
	prop_color = _color_button(_row(), "Color", set_prop_color)
	_button(_row(), "Copiar la pose", copy_pose)
	background_list = _option("Fondo")
	for key: String in StudioScene.BACKGROUNDS:
		background_list.add_item(StudioScene.BACKGROUNDS[key])
		background_list.set_item_metadata(background_list.item_count - 1, key)
	background_list.item_selected.connect(func(index: int) -> void: set_background(background_list.get_item_metadata(index)))
	row = _row()
	for i in 2:
		var color := _color_button(row, "Arriba" if i == 0 else "Abajo",
			func(_color: Color) -> void: set_background(studio.scene.background["mode"]))
		color.color = studio.scene.background["top" if i == 0 else "bottom"]
		background_colors.append(color)
	_build_reference()
	_build_grid()
	var flow := _flow()
	for key: String in StudioScene.EFFECTS:
		if key == "desenfoque" and not Platform.can("desenfoque"):  # caro en Mobile
			continue
		var box := CheckBox.new()
		box.text = StudioScene.EFFECTS[key]
		box.custom_minimum_size.y = Tokens.ALTO_MINIMO
		box.toggled.connect(func(on: bool) -> void: set_effect(key, on))
		flow.add_child(box)
		buttons.append(box)
		effect_boxes[key] = box


## M54e: imagen de referencia, opacidad, «Sale en la foto» y «Quitar».
func _build_reference() -> void:
	var row := _row()
	_button(row, "Imagen de referencia…", _pick_reference).tooltip_text = "Un PNG o JPG detrás del personaje, para calcar o comparar"
	_button(row, "Quitar", clear_reference)
	reference_opacity = _scene_slider("Opacidad", 0.0, 1.0, 0.05)
	reference_opacity.value = studio.scene.reference["opacity"]
	reference_opacity.value_changed.connect(set_reference_opacity)
	reference_box = CheckBox.new()
	reference_box.text = "Sale en la foto"
	reference_box.tooltip_text = "Si no, la referencia solo se ve aquí: ni en la foto ni en las capas"
	reference_box.custom_minimum_size.y = Tokens.ALTO_MINIMO
	reference_box.toggled.connect(set_reference_in_photo)
	_row().add_child(reference_box)
	buttons.append(reference_box)


## M54f: rejilla de perspectiva, tamaño del cuadro y «Sale en la foto».
func _build_grid() -> void:
	grid_box = CheckBox.new()
	grid_box.text = "Rejilla de perspectiva"
	grid_box.tooltip_text = "Suelo a cuadros y línea del horizonte según la cámara; en las capas va como «rejilla»"
	grid_box.custom_minimum_size.y = Tokens.ALTO_MINIMO
	grid_box.toggled.connect(set_grid)
	_row().add_child(grid_box)
	buttons.append(grid_box)
	grid_cell = _scene_slider("Cuadro (m)", StudioScene.MIN_CELL, StudioScene.MAX_CELL, 0.05)
	grid_cell.value = studio.scene.grid["cell"]
	grid_cell.value_changed.connect(set_grid_cell)
	grid_photo_box = CheckBox.new()
	grid_photo_box.text = "Sale en la foto"
	grid_photo_box.tooltip_text = "Si no, la rejilla solo se ve aquí (en las capas va aparte)"
	grid_photo_box.custom_minimum_size.y = Tokens.ALTO_MINIMO
	grid_photo_box.toggled.connect(set_grid_in_photo)
	_row().add_child(grid_photo_box)
	buttons.append(grid_photo_box)


func set_grid(on: bool) -> void:
	studio.scene.set_grid(on)
	grid_box.set_pressed_no_signal(on)


func set_grid_cell(meters: float) -> void:
	studio.scene.set_grid_cell(meters)
	grid_cell.set_value_no_signal(studio.scene.grid["cell"])


func set_grid_in_photo(on: bool) -> void:
	studio.scene.set_grid_in_photo(on)
	grid_photo_box.set_pressed_no_signal(on)


func _pick_reference() -> void:
	if reference_dialog == null:
		reference_dialog = FileDialog.new()
		reference_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		reference_dialog.access = FileDialog.ACCESS_FILESYSTEM
		reference_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg ; Imagen PNG o JPG"])
		reference_dialog.file_selected.connect(func(path: String) -> void: load_reference(path))
		add_child(reference_dialog)
	reference_dialog.popup_centered_ratio(0.6)


## M54e: pone la imagen de referencia. Devuelve el error ("" si fue bien); también va a la línea de estado.
func load_reference(path: String) -> String:
	var error: String = studio.scene.load_reference(path)
	status.text = "Imagen de referencia puesta." if error == "" else "No se pudo poner la imagen: " + error
	return error


func set_reference_opacity(value: float) -> void:
	studio.scene.set_reference_opacity(value)
	reference_opacity.set_value_no_signal(studio.scene.reference["opacity"])


func set_reference_in_photo(on: bool) -> void:
	studio.scene.set_reference_in_photo(on)
	reference_box.set_pressed_no_signal(on)


func clear_reference() -> void:
	studio.scene.clear_reference()
	status.text = "Imagen de referencia quitada."


func _pick_character() -> void:
	if character_dialog == null:
		character_dialog = FileDialog.new()
		character_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		character_dialog.access = FileDialog.ACCESS_FILESYSTEM
		character_dialog.filters = PackedStringArray(["*.gmolde ; Proyecto de GameMolde"])
		character_dialog.file_selected.connect(func(path: String) -> void: add_character(path))
		add_child(character_dialog)
	var folder: String = SettingsFile.get_folder()
	character_dialog.current_dir = folder if folder != "" else ProjectIO.default_folder()
	character_dialog.popup_centered_ratio(0.6)


## Trae el personaje de un proyecto. Congela la ventana mientras se hornea (~1 s). Devuelve el error ("" si fue bien).
func add_character(path: String) -> String:
	if studio.character == null:
		return "el estudio no está listo"
	status.text = "Trayendo el personaje…"
	await get_tree().process_frame
	var result: Dictionary = studio.cast.add(path, view, studio.skeleton)
	if result["error"] != "":
		status.text = "No se pudo traer: %s." % result["error"]
		return result["error"]
	_fill_items(["personaje", studio.cast.entries.size() - 1])
	status.text = "Personaje traído." + ("" if result["avisos"].is_empty() else " Avisos: " + "; ".join(result["avisos"]))
	return ""


func add_prop(shape: String) -> int:
	var i: int = studio.scene.add_prop(shape)
	if i < 0:
		status.text = "Como mucho %d objetos." % StudioScene.MAX_PROPS
		return i
	_fill_items(["objeto", i])
	status.text = "Objeto añadido."
	return i


func remove_item() -> void:
	var item := _item()
	if item.is_empty():
		return
	if item[0] == "personaje":
		studio.cast.remove(item[1])
	else:
		studio.scene.remove_prop(item[1])
	_fill_items([])
	status.text = "Quitado."


## Coloca el elegido: x y z en metros, giro en grados.
func place_item(x: float, z: float, degrees: float) -> void:
	var item := _item()
	if item.is_empty():
		return
	if item[0] == "personaje":
		studio.cast.move(item[1], x, z)
		studio.cast.turn(item[1], degrees)
	else:
		studio.scene.set_prop(item[1], "position", Vector3(x, 0.0, z))
		studio.scene.set_prop(item[1], "turn", degrees)


func set_prop_size(size: float) -> void:
	var item := _item()
	if not item.is_empty() and item[0] == "objeto":
		studio.scene.set_prop(item[1], "size", size)


func set_prop_color(color: Color) -> void:
	var item := _item()
	if not item.is_empty() and item[0] == "objeto":
		studio.scene.set_prop(item[1], "color", color)


## Al personaje elegido, la pose del principal.
func copy_pose() -> void:
	var item := _item()
	if not item.is_empty() and item[0] == "personaje":
		studio.cast.copy_pose(item[1], studio.skeleton)


func set_background(mode: String) -> void:
	studio.scene.set_background(mode, background_colors[0].color, background_colors[1].color)
	background_list.select(StudioScene.BACKGROUNDS.keys().find(mode))


func set_effect(effect: String, on: bool) -> void:
	if effect == "desenfoque" and not Platform.can("desenfoque"):
		return
	studio.scene.set_effect(effect, on)
	if effect_boxes.has(effect):
		effect_boxes[effect].set_pressed_no_signal(on)


## [tipo, índice] del elegido, o [] si no hay.
func _item() -> Array:
	return [] if item_list.selected < 0 else item_list.get_item_metadata(item_list.selected)


## La lista de personajes y objetos, con ese elegido ([]: el primero, si hay).
func _fill_items(selected: Array) -> void:
	item_list.clear()
	for i in studio.cast.entries.size():
		item_list.add_item("Personaje: " + studio.cast.entries[i]["name"])
		item_list.set_item_metadata(item_list.item_count - 1, ["personaje", i])
	for i in studio.scene.props.size():
		item_list.add_item("%s %d" % [StudioScene.SHAPES[studio.scene.props[i]["shape"]], i + 1])
		item_list.set_item_metadata(item_list.item_count - 1, ["objeto", i])
	var at := 0
	for i in item_list.item_count:
		if item_list.get_item_metadata(i) == selected:
			at = i
	item_list.select(at if item_list.item_count > 0 else -1)
	_show_item()


## Los deslizadores, desde el elegido (sin moverlo).
func _show_item() -> void:
	var item := _item()
	if item.is_empty():
		return
	var values: Array
	if item[0] == "personaje":
		var entry: Dictionary = studio.cast.entries[item[1]]
		values = [entry["x"], entry["z"], entry["turn"], size_slider.value]
	else:
		var prop: Dictionary = studio.scene.props[item[1]]
		values = [prop["position"].x, prop["position"].z, prop["turn"], prop["size"]]
		prop_color.color = prop["color"]
	_syncing = true
	for i in 3:
		place_sliders[i].value = values[i]
	size_slider.value = values[3]
	_syncing = false


func _scene_slider(text: String, low: float, high: float, step: float) -> HSlider:
	var row := _row()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 120
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = Tokens.ALTO_MINIMO
	row.add_child(slider)
	sliders.append(slider)
	return slider


func _color_button(row: Container, text: String, action: Callable) -> CasillaColor:
	var label := Label.new()
	label.text = text
	row.add_child(label)
	var button := CasillaColor.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Tokens.ALTO_MINIMO
	button.edit_alpha = false
	button.color_changed.connect(action)
	row.add_child(button)
	buttons.append(button)
	return button


func _set_lens() -> void:
	lens_label.text = "%d mm" % lens_slider.value
	studio.set_lens(lens_slider.value, ortho_box.button_pressed)
	status.text = "Vista ortográfica" if ortho_box.button_pressed else "Lente: %d mm" % lens_slider.value


## Una fila «nombre + lista» que se toca bien con el dedo.
func _option(text: String) -> OptionButton:
	var row := _row()
	var label := Label.new()
	label.text = text
	row.add_child(label)
	var list := OptionButton.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.custom_minimum_size.y = Tokens.ALTO_MINIMO
	row.add_child(list)
	buttons.append(list)
	return list


func _set_ready(on: bool) -> void:
	for control: Control in buttons + sliders:
		if control is BaseButton:
			control.disabled = not on
		else:
			control.editable = on


func _slider_row() -> void:
	var label := Label.new()
	add_child(label)
	axis_labels.append(label)
	var row := _row()
	var slider := HSlider.new()
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = Tokens.ALTO_MINIMO  # se coge bien con el dedo
	slider.tooltip_text = "Arrastra para girar el hueso elegido en este eje"
	slider.value_changed.connect(_on_slider)
	row.add_child(slider)
	sliders.append(slider)
	var value := Label.new()
	value.custom_minimum_size.x = 48
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	value_labels.append(value)


func _subtitle(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)


func _flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	add_child(flow)
	return flow


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	add_child(row)
	return row


func _button(row: Container, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = Tokens.ALTO_MINIMO
	button.pressed.connect(func() -> void: action.call())
	row.add_child(button)
	buttons.append(button)
	return button


func _hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "Pista"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label
