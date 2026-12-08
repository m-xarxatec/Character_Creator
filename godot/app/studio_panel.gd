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

const StudioView := preload("studio_view.gd")
const BoneLabels := preload("bone_labels.gd")
const PoseFile := preload("../addons/creador/pose_file.gd")
const Tokens := preload("tema/tokens.gd")
const PoseTools := preload("../addons/creador/pose_tools.gd")  # M12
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

var studio := StudioView.new()
var view: SubViewportContainer  # BodyView
var bone := -1  # el elegido, en el esqueleto del horneado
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
var ortho_box: CheckBox
var lens_slider: HSlider
var lens_label: Label
var scale_list: OptionButton


func _ready() -> void:
	add_theme_constant_override("separation", Tokens.ESPACIO[2])
	var title := Label.new()
	title.text = "Estudio de poses"
	title.theme_type_variation = "TituloZona"
	add_child(title)
	status = _hint("Elige un hueso en la lista o tócalo en el personaje.")
	bone_list = OptionButton.new()
	for name: String in BoneLabels.BONES:
		bone_list.add_item(BoneLabels.label(name))
		bone_list.set_item_metadata(bone_list.item_count - 1, name)
	bone_list.item_selected.connect(func(index: int) -> void: select_bone(studio.skeleton.find_bone(bone_list.get_item_metadata(index))))
	add_child(bone_list)
	buttons.append(bone_list)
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
	add_child(name_edit)
	_button(_row(), "Guardar pose", func() -> void: save_pose(name_edit.text))
	add_child(HSeparator.new())
	_build_m12()
	add_child(HSeparator.new())
	_build_photo()
	_set_ready(false)


func setup(body_view: SubViewportContainer) -> void:
	view = body_view
	studio.entered.connect(_on_entered)
	view.gui_input.connect(_on_view_input)


func open() -> void:
	if not _opened:
		_touch_was = view.touch_zones
	_opened = true
	view.set_touch_zones(false)  # un toque elige hueso, no zona (si no, saltaría a Cuerpo)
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
	studio.leave()
	_set_ready(false)
	view.set_touch_zones(_touch_was)


func is_open() -> bool:
	return studio.character != null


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


func _on_entered(error: Error) -> void:
	if error != OK:
		status.text = "No se pudo preparar el estudio."
		return
	_set_ready(true)
	if bone < 0 or bone >= studio.skeleton.get_bone_count():
		bone = studio.skeleton.find_bone(BoneLabels.BONES[bone_list.selected if bone_list.selected >= 0 else 0])
	select_bone(bone)


## Toque sin arrastrar en la vista (como body_view con las zonas): elige el hueso más cercano.
func _on_view_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or studio.character == null or not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or event.ctrl_pressed:
		return
	if event.pressed:
		_press_at = event.position
	elif _press_at.distance_to(event.position) < view.CLICK_SLOP:
		var picked: int = studio.pick_bone(event.position)
		if picked >= 0:
			select_bone(picked)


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
	var grid := GridContainer.new()
	grid.columns = 2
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
	var flow := _flow()
	_button(flow, "Guardar imagen (PNG)", save_image)
	_button(flow, "Guardar hoja de giro (PNG)", save_sheet)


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
