extends HFlowContainer
# Paso 4.5: barra inferior de la pestaña Cuerpo (la maqueta v2, ya borrada; hoy, la pastilla de diseno/maqueta_v3.md).
# Paso I1: es la barra de poses, flotante sobre la vista (main.gd); baja de línea si la vista es estrecha.
# - Probar huesos: alterna el maniquí entre el reposo (pose A) y la pose T, la que se exporta. El banco es la Fase 5.
# - Animación (paso 5.1): lista con «Sin animación», los clips de datos/animaciones (en bucle), las poses fijas (5.2) y,
#   al final, «Rango de movimiento» (5.9). Paso F22: casilla «Límites» (view.set_limits), encendida al empezar.
# - Exportar .glb: elige dónde guardar y exporta en pose T (GlbExporter); el .tres va al lado. Avisa con la ruta o el error.
#   Paso F41 (D64): casilla «Para Blender» en el diálogo: huesos sin los ejes del perfil y solo el .glb.
#   M14: casilla «Borrar la piel tapada» (apagada): sin la piel que tapa la ropa opaca con máscara; para ropa fija que no se quita.
# - Prenda base: muestra u oculta la prenda (BodyMaterial); el .glb sale como se ve. No entra en Deshacer.
# Paso 9.7.4: Expresión: lista con «Sin expresión» y las de VRM que tenga la especie (encima de la cara; no se guarda
#   ni se hornea: el .glb las lleva como formas a 0). Va aquí, con las otras pruebas: la pestaña Cara y ojos aún no existe.
#   M5: a su lado, «Intensidad» (0–100 %, de lo normal a lo extremo), visible solo con una expresión elegida.
# Paso 5.4: test_changed avisa al cambiar Probar huesos o la lista Animación (main.gd enseña el informe).
# Paso 7.0: Guardar preset… y Abrir preset… (preset_file.gd). Abrir se deshace con Ctrl+Z (solo los valores);
#   look_changed avisa de que cambiaron colores y acabado (main.gd refresca el panel Acabado).
# Paso P.1: exportar no congela la ventana: lo pesado (GlbExporter.compute) va en un hilo.
# Paso OPT.3b: también el horneado (GlbExporter.compute_bake), en otro hilo antes de ese.
# Paso P.4: atajos Ctrl+S, Ctrl+O y Ctrl+E (Cmd en Mac) en los botones; has_changes() dice si lo que entraría en el
#   preset es distinto de lo último guardado o abierto (exportar no cuenta). save_and_quit() guarda y cierra (main.gd).
# Paso 13.1b: también cuenta colocar un accesorio; solo un .gmolde lo guarda (guardar un .json no lo da por guardado).
# Paso P.5c: los tres diálogos de archivo se abren en la última carpeta usada (settings_file.gd).
# Paso 10.2: Guardar y Abrir valen para proyectos .gmolde (project_io.gd, por defecto) y presets .json, según la
#   extensión; el proyecto abierto se guarda entero (piezas, pose, escena). Sin carpeta usada: user://proyectos.
# Uso: var bar := BodyActions.new(); bar.setup(body_view, editor)

signal test_changed
signal look_changed

const RuedaColor := preload("rueda_color.gd")  # IB.1
const BodyMaterial := preload("../addons/creador/body_material.gd")
const PresetFile := preload("preset_file.gd")
const ProjectIO := preload("project_io.gd")  # paso 10.2
const ProjectFile := preload("../addons/creador/project_file.gd")  # paso F7
const GlbExporter := preload("../addons/creador/glb_exporter.gd")
const PolyLevels := preload("../addons/creador/poly_levels.gd")  # D16
const BLENDER_OPTION := "Para Blender"  # F41: casilla del diálogo de exportar
const CULL_OPTION := "Borrar la piel tapada"  # M14: casilla del diálogo de exportar (apagada por defecto: ropa que no se quita)
const DAMAGE_OPTION := "Zonas de daño"  # M36: casilla del diálogo de exportar (apagada: una forma de choque por zona)
const POLY_OPTION := "Polígonos"  # D16: lista del diálogo de exportar (Completo por defecto; PolyLevels.LEVELS)
const GAME_OPTION := "Optimizado para juego"  # M40: casilla del diálogo de exportar (apagada: una malla, un material y un atlas)
const SettingsFile := preload("settings_file.gd")
const CharacterCode := preload("../addons/creador/character_code.gd")  # paso F8
const Autosave := preload("../addons/creador/autosave.gd")  # paso F7
const WorkshopAutosave := preload("../addons/creador/taller_assets/workshop_autosave.gd")  # F47
const ThemeBuilder := preload("tema/theme_builder.gd")  # paso IU.2: iconos
const Tokens := preload("tema/tokens.gd")  # I1: alto de las casillas, aunque queden solas en su línea
const Platform := preload("platform.gd")  # M50: lo que no hay en la plataforma no se crea

var view: SubViewportContainer  # BodyView
var bones_button: Button
var animation_list: OptionButton
var clips_button: Button  # M31
var limits_check: CheckBox  # paso F22: límites al posar
var expression_list: OptionButton  # paso 9.7.4
var expression_weight: HSlider  # M5: intensidad de la expresión (0–100 %)
var export_button: Button
var garment_check: CheckBox
var file_dialog: FileDialog
var save_dialog: FileDialog
var open_dialog: FileDialog
var message: AcceptDialog
var editor  # BodyEditor
var quit_after_export := false  # M43: se pidió cerrar con una exportación en marcha
var export_thread: Thread  # paso P.1: el hilo de exportar mientras trabaja
var save_button: Button
var open_button: Button
var copy_code_button: Button  # paso F8
var paste_dialog: ConfirmationDialog
var pending_paste := {}  # lo ya validado que espera el «Sustituir»
var paste_code_button: Button
var saved_text := ""  # paso P.4: el preset de lo último guardado o abierto (sin nombre)
var saved_places := ""  # paso 13.1b: las colocaciones del último .gmolde guardado o abierto
var quit_after_save := false  # paso P.4: «Guardar…» del aviso al cerrar
var current_path := ""  # paso IU.4: el preset guardado o abierto ("" = personaje nuevo)
var autosave_folder := Autosave.FOLDER  # paso F7 (las pruebas ponen otra)
var autosaved_text := ""  # paso F7: el texto de la última copia automática
var project := {}  # paso 10.2: el último proyecto abierto o guardado ({} si fue un preset)


func setup(body_view: SubViewportContainer, body_editor = null) -> void:
	view = body_view
	editor = body_editor
	if Platform.can("banco_de_pruebas"):  # M50
		bones_button = _button("Probar huesos", func() -> void: set_pose_t(not view.pose_t))
		bones_button.name = "ProbarHuesos"
		bones_button.icon = ThemeBuilder.icon("vistas")
		bones_button.toggle_mode = true
		_add_animation_list()
	_add_limits_check()
	if Platform.can("banco_de_pruebas"):
		_add_expression_list()
	if Platform.can("exportar_glb"):  # M50
		export_button = _button("Exportar .glb", func() -> void: popup_file_dialog(file_dialog))
		export_button.name = "Exportar"
		export_button.shortcut = _shortcut(KEY_E)
		export_button.icon = ThemeBuilder.icon("exportar")
	garment_check = CheckBox.new()
	garment_check.text = "Prenda base"
	garment_check.custom_minimum_size.y = Tokens.ALTO_MINIMO
	garment_check.button_pressed = BodyMaterial.is_garment_visible(view.species.mesh)
	garment_check.toggled.connect(func(on: bool) -> void: BodyMaterial.set_garment_visible(view.species.mesh, on))
	add_child(garment_check)
	_add_dialogs()
	if editor != null:
		save_dialog = _preset_dialog(FileDialog.FILE_MODE_SAVE_FILE, save_preset)
		open_dialog = _preset_dialog(FileDialog.FILE_MODE_OPEN_FILE, open_preset)
		save_dialog.canceled.connect(func() -> void: quit_after_save = false)
		save_button = _button("Guardar…", func() -> void: popup_file_dialog(save_dialog))
		save_button.tooltip_text = "Guardar el personaje como proyecto (.gmolde) o como preset (.json)"
		save_button.shortcut = _shortcut(KEY_S)
		save_button.icon = ThemeBuilder.icon("guardar")
		open_button = _button("Abrir…", func() -> void: popup_file_dialog(open_dialog))
		open_button.tooltip_text = "Abrir un proyecto (.gmolde) o un preset (.json)"
		open_button.shortcut = _shortcut(KEY_O)
		open_button.icon = ThemeBuilder.icon("abrir")
		copy_code_button = _button("Copiar código", copy_code)
		copy_code_button.tooltip_text = "Copiar un texto corto que describe el personaje, para compartirlo sin archivos"
		paste_code_button = _button("Pegar código", func() -> void: paste_code(DisplayServer.clipboard_get()))
		paste_code_button.tooltip_text = "Poner el personaje de un código copiado (sustituye al de ahora)"
		saved_text = _current_text()
		saved_places = ProjectIO.moved_places(view)


## Paso P.4: ¿hay cambios sin guardar? (valores, colores, prenda, acabado o colocación; el nombre no cuenta)
func has_changes() -> bool:
	return editor != null and (_current_text() != saved_text or ProjectIO.moved_places(view) != saved_places)


## Paso F7: el proyecto de ahora como texto .gmolde (para la copia automática; no toca nada guardado).
func autosave_text() -> String:
	var title := current_path.get_file() if current_path != "" else "autoguardado.gmolde"
	return ProjectFile.to_text(ProjectIO.build(title, view, editor.values, project))


## Paso F7: guarda una copia si hay cambios nuevos. Devuelve true si escribió.
func autosave() -> bool:
	if editor == null or not has_changes():
		return false
	var text := autosave_text()
	if not Autosave.needs_save(true, text, autosaved_text):
		return false
	if Autosave.save(autosave_folder, text) != OK:
		return false
	autosaved_text = text
	return true


## Paso F7: cierre normal: la copia ya no hace falta.
func quit() -> void:
	if export_running():  # M43: el hilo del .glb necesita el principal libre: se espera con fotogramas y se sale al acabar
		quit_after_export = true
		return
	discard_autosave()
	get_tree().quit()


func discard_autosave() -> void:
	Autosave.clear(autosave_folder)
	WorkshopAutosave.clear(autosave_folder)  # F47: la copia del Taller también (es otro archivo de la misma carpeta)
	autosaved_text = ""


## Paso F7: abre la copia y la deja como «sin guardar» y sin nombre (Guardar pide dónde).
func recover(path: String) -> String:
	var error := open_preset(path, false)
	if error == "":
		current_path = ""
		saved_text = ""
	return error


## Paso IU.4: nombre del archivo para la barra de arriba.
func file_name() -> String:
	return current_path.get_file() if current_path != "" else "Personaje nuevo"


## Paso P.4: abre Guardar preset y, si se guarda bien, cierra el programa.
func save_and_quit() -> void:
	quit_after_save = true
	popup_file_dialog(save_dialog)


## Paso P.5c: abre un diálogo de archivo en la última carpeta usada (si sigue existiendo).
func popup_file_dialog(dialog: FileDialog) -> void:
	RuedaColor.close_open()  # IB.1: al exportar, abrir o guardar
	var folder := SettingsFile.get_folder()
	if folder == "" and dialog != file_dialog:
		folder = ProjectIO.default_folder()  # paso 10.2
	if folder != "":
		dialog.current_dir = folder
	dialog.popup_centered_ratio(0.6)


func _remember_folder(path: String) -> void:
	SettingsFile.set_folder(path.get_base_dir())


func _current_text() -> String:
	return PresetFile.to_text("", view, editor.values)


## Atajo con Ctrl (Cmd en Mac). En el botón: sale en su ayuda y no funciona si el botón está desactivado.
func _shortcut(key: Key) -> Shortcut:
	var event := InputEventKey.new()
	event.keycode = key
	event.command_or_control_autoremap = true
	var shortcut := Shortcut.new()
	shortcut.events = [event]
	return shortcut


## Guarda el personaje como proyecto (.gmolde) o como preset (.json), según la extensión, y avisa. Devuelve el error.
func save_preset(path: String) -> Error:
	var error: Error
	if ProjectIO.is_project(path):  # paso 10.2
		var built := ProjectIO.build(path, view, editor.values, project)
		error = ProjectIO.write(path, built)
		if error == OK:
			project = built
			saved_places = ProjectIO.moved_places(view)
	else:
		error = PresetFile.save(path, view, editor.values)
	if error == OK:
		saved_text = _current_text()
		current_path = path
		SettingsFile.add_recent(path)  # paso PL.4
		if quit_after_save:
			quit()
			return error
	quit_after_save = false
	_tell("Guardar", "Guardado:\n%s" % path if error == OK else "No se pudo guardar\n%s\n(%s)" % [path, error_string(error)])
	return error


## Abre un proyecto (.gmolde) o un preset (.json); si falla, avisa y no cambia nada. Devuelve el error ("" si fue bien).
func open_preset(path: String, remember := true) -> String:
	var is_project := ProjectIO.is_project(path)  # paso 10.2
	var loaded := ProjectIO.read(path, view) if is_project else PresetFile.read(path, view)
	if loaded["error"] != "":
		_tell("Abrir", "No se pudo abrir\n%s\n%s" % [path, loaded["error"]])
		return loaded["error"]
	_apply(loaded, is_project, path, remember)
	return ""


## Paso F39: abre un ejemplo como proyecto nuevo: sin ruta y «con cambios», así Guardar pide dónde y no pisa el ejemplo.
## Devuelve el error ("" si fue bien).
func open_example(path: String) -> String:
	var error := open_preset(path, false)
	if error == "":
		current_path = ""
		saved_text = ""
	return error


## Pone el personaje leído (de un archivo o de un código) en la vista y avisa de lo que falte.
func _apply(loaded: Dictionary, is_project: bool, path: String, remember := true) -> void:
	editor.begin_change()  # F63b: valores y ojos (eyes_panel.reload, por look_changed), un solo cambio para Deshacer
	PresetFile.apply(loaded["preset"] if is_project else loaded, view, editor)
	project = loaded["proyecto"] if is_project else {}
	if is_project:  # paso AB.13: sus piezas, en lugar de las puestas
		loaded["avisos"].append_array(ProjectIO.wear_pieces(view, project["personajes"][0]["piezas"],
				project.get("materiales", []), loaded["preset"].get("material_piel", "")))  # M75
		saved_places = ProjectIO.moved_places(view)
	saved_text = _current_text()
	current_path = path
	if remember:
		SettingsFile.add_recent(path)  # paso PL.4
	garment_check.set_pressed_no_signal(BodyMaterial.is_garment_visible(view.species.mesh))
	look_changed.emit()
	editor.end_change()
	if is_project and not loaded["avisos"].is_empty():
		_tell("Abrir", "Abierto, con estos avisos:\n%s" % "\n".join(loaded["avisos"]))
	elif not is_project and not loaded["desconocidas"].is_empty():
		_tell("Abrir", "Abierto. Se ignoraron estas claves desconocidas:\n%s" % ", ".join(loaded["desconocidas"]))


## Paso F8: el código del personaje de ahora (no cambia nada).
func character_code() -> String:
	return CharacterCode.encode(ProjectIO.build("codigo", view, editor.values, project))


## Paso F8: «Copiar código»: lo deja en el portapapeles y avisa.
func copy_code() -> void:
	var code := character_code()
	DisplayServer.clipboard_set(code)
	_tell("Copiar código", "Código copiado (%d caracteres). Pégalo donde quieras compartirlo." % code.length())


## Paso F8: «Pegar código»: valida el código y, solo si sirve, pregunta si se sustituye el personaje de ahora.
## Texto no válido: avisa y no pregunta ni cambia nada. Devuelve el error ("" si se preguntó).
func paste_code(code: String) -> String:
	var loaded := ProjectIO.prepare(CharacterCode.decode(code), view)
	if loaded["error"] != "":
		_tell("Pegar código", "No se pudo usar el código\n%s" % loaded["error"])
		return loaded["error"]
	pending_paste = loaded
	paste_dialog.popup_centered()
	return ""


## Paso F8: el usuario dijo «Sustituir». Lo pegado queda sin nombre y «con cambios» (Guardar pide dónde);
## las piezas que falten se avisan.
func confirm_paste() -> void:
	if pending_paste.is_empty():
		return
	_apply(pending_paste, true, "", false)
	pending_paste = {}
	current_path = ""
	saved_text = ""


func _tell(title: String, text: String) -> void:
	message.title = title
	message.dialog_text = text
	message.popup_centered()


func _preset_dialog(mode: FileDialog.FileMode, action: Callable) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.gmolde ; Proyecto de GameMolde", "*.json ; Preset de personaje"])  # paso 10.2
	if mode == FileDialog.FILE_MODE_OPEN_FILE:
		dialog.filters = PackedStringArray(["*.gmolde, *.json ; Proyecto o preset"]) + dialog.filters
	dialog.current_file = "personaje.gmolde"
	dialog.file_selected.connect(_remember_folder)
	dialog.file_selected.connect(action)
	add_child(dialog)
	return dialog


func _fill_animation_list() -> void:
	animation_list.clear()
	animation_list.add_item("Sin animación")
	if view.animations != null:
		for entry: Dictionary in view.animations.entries():
			animation_list.add_item(entry["nombre"])
		if view.rom != null:
			animation_list.add_item("Rango de movimiento")


## M31: añade a la lista los clips de un .glb/.gltf humanoide. Un archivo malo no cambia nada y avisa con el motivo.
func load_clips(path: String) -> String:
	var error: String = view.animations.add_clips(path) if view.animations != null else "No hay animaciones cargadas"
	if error != "":
		_tell("No se pudieron cargar los clips", error)
		return error
	var selected := animation_list.selected
	var old_size := animation_list.item_count
	_fill_animation_list()
	# las poses y el rango se desplazan: se vuelve a elegir lo mismo, sin repetir la señal
	var shift := animation_list.item_count - old_size
	animation_list.select(selected if selected < view.animations.clips.size() - view.animations.added + 1 else selected + shift)
	var text := "Se añadieron %d clips a la lista." % view.animations.added
	if view.animations.warning != "":  # M31b
		text += "\n\nAviso: " + view.animations.warning
	_tell("Clips cargados", text)
	return ""


func _clips_dialog() -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.glb, *.gltf ; Animaciones glTF"])
	dialog.file_selected.connect(load_clips)
	dialog.visibility_changed.connect(func() -> void: if not dialog.visible: dialog.queue_free())
	add_child(dialog)
	return dialog


func set_pose_t(on: bool) -> void:
	if bones_button == null:  # M50: sin banco de pruebas
		return
	bones_button.set_pressed_no_signal(on)
	view.set_pose_t(on)
	test_changed.emit()


## Elige una fila de la lista: 0 = sin animación; las demás, los clips y las poses en su orden.
func set_animation(index: int) -> void:
	if animation_list == null:  # M50: sin banco de pruebas
		return
	animation_list.select(index)
	var entries: Array = view.animations.entries() if view.animations != null else []
	view.set_animation("" if index == 0 else (view.ROM_ID if index > entries.size() else entries[index - 1]["id"]))
	test_changed.emit()


## Paso 9.7.4: las expresiones que se pueden probar, en este orden (nombre VRM → texto de la lista).
const EXPRESSION_NAMES := {"happy": "Alegría", "angry": "Enfado", "sad": "Tristeza", "surprised": "Sorpresa",
	"blink": "Parpadeo", "blinkLeft": "Guiño izquierdo", "blinkRight": "Guiño derecho",
	"aa": "Vocal A", "ih": "Vocal I", "ou": "Vocal U", "ee": "Vocal E", "oh": "Vocal O"}  # paso 9.8: visemas


## Paso 9.7.4: elige una fila: 0 = sin expresión; las demás, las de EXPRESSION_NAMES que tenga la especie.
func set_expression(index: int) -> void:
	expression_list.select(index)
	view.set_expression("" if index == 0 else expression_list.get_item_metadata(index), expression_weight.value / 100.0)
	expression_weight.visible = index != 0


## M5: la intensidad de la expresión elegida, de 0 a 100.
func set_expression_weight(percent: float) -> void:
	expression_weight.set_value_no_signal(percent)
	set_expression(expression_list.selected)


func _add_expression_list() -> void:
	expression_list = OptionButton.new()
	expression_list.name = "Expresion"
	expression_list.add_item("Sin expresión")
	for name: String in EXPRESSION_NAMES:
		if view.has_expression(name):  # solo las que tiene la especie
			expression_list.add_item(EXPRESSION_NAMES[name])
			expression_list.set_item_metadata(expression_list.item_count - 1, name)
	expression_list.disabled = expression_list.item_count == 1
	expression_list.visible = not expression_list.disabled  # sin expresiones, fuera de la barra
	expression_list.tooltip_text = "Prueba una expresión en la cara (no se guarda; el .glb las lleva todas, a 0)" \
		if not expression_list.disabled else "Esta especie no tiene expresiones"
	expression_list.item_selected.connect(set_expression)
	add_child(expression_list)
	expression_weight = HSlider.new()
	expression_weight.value = 100.0
	expression_weight.custom_minimum_size.x = 90.0
	expression_weight.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	expression_weight.tooltip_text = "Intensidad de la expresión: de lo normal (izquierda) a lo extremo (derecha)"
	expression_weight.visible = false
	expression_weight.value_changed.connect(set_expression_weight)
	add_child(expression_weight)


func _add_animation_list() -> void:
	animation_list = OptionButton.new()
	animation_list.name = "Animacion"
	_fill_animation_list()
	animation_list.disabled = view.animations == null
	animation_list.tooltip_text = view.animation_error if view.animation_error != "" else "Elige un movimiento para ver cómo se mueve el personaje"
	animation_list.item_selected.connect(set_animation)
	add_child(animation_list)
	clips_button = _button("Más clips…", func() -> void: popup_file_dialog(_clips_dialog()))  # M31
	clips_button.tooltip_text = "Añade a la lista los clips de un .glb o .gltf con un esqueleto humanoide (en pose T)."
	clips_button.disabled = view.animations == null
	clips_button.name = "MasClips"


## F22; M50: va aparte porque sirve también al posar en el Estudio (no es del banco de pruebas).
func _add_limits_check() -> void:
	limits_check = CheckBox.new()  # F22
	limits_check.text = "Límites"
	limits_check.custom_minimum_size.y = Tokens.ALTO_MINIMO
	limits_check.tooltip_text = "Que ninguna articulación se doble más de lo que puede (animaciones, poses y estudio)"
	limits_check.button_pressed = view.limits_on
	limits_check.disabled = view.joint_limits.is_empty()
	limits_check.toggled.connect(func(on: bool) -> void:
		view.set_limits(on)
		test_changed.emit())
	add_child(limits_check)


## Exporta y avisa. Devuelve el error de GlbExporter.
func export_to(path: String) -> Error:
	var error: Error = view.export_glb(path)
	_export_done(path, error)
	return error


## Exporta con lo pesado en un hilo: la ventana sigue viva y el botón dice «Exportando…».
func _on_file_selected(path: String) -> void:
	if export_running():
		return
	export_button.text = "Exportando…"
	export_button.disabled = true
	var for_blender: bool = file_dialog.get_selected_options().get(BLENDER_OPTION, false)
	var cull: bool = file_dialog.get_selected_options().get(CULL_OPTION, false)
	var damage: bool = file_dialog.get_selected_options().get(DAMAGE_OPTION, false)
	var game: bool = file_dialog.get_selected_options().get(GAME_OPTION, false)
	var poly_index: int = file_dialog.get_selected_options().get(POLY_OPTION, 0)  # D16
	var poly_ratio: float = PolyLevels.LEVELS.values()[poly_index]
	var job: Dictionary = view.start_export(true, for_blender, cull, damage, game, poly_ratio)
	if not await _in_thread(GlbExporter.compute_bake.bind(job)):  # OPT.3b: formas y huesos
		return
	GlbExporter.after_bake(job)
	if not await _in_thread(GlbExporter.compute.bind(job)):
		return
	_export_done(path, await _finish_in_thread(job, path), for_blender, game, job.get("poly_triangles", -1))


## Paso F11: lo mismo que _on_file_selected, sin botón ni aviso (el lote exporta muchos). Devuelve el error; si se
## cerró la ventana a mitad, ERR_UNAVAILABLE.
func export_in_thread(path: String) -> Error:
	var job: Dictionary = view.start_export()
	if not await _in_thread(GlbExporter.compute_bake.bind(job)):
		return ERR_UNAVAILABLE
	GlbExporter.after_bake(job)
	if not await _in_thread(GlbExporter.compute.bind(job)):
		return ERR_UNAVAILABLE
	return await _finish_in_thread(job, path)


## M43: finish en el principal, la escritura del .glb en un hilo (a un temporal que se renombra al final) y el resto
## en el principal. Si se cerró la ventana a mitad, ERR_UNAVAILABLE (quit() espera a que acabe, así que no pasa).
func _finish_in_thread(job: Dictionary, path: String) -> Error:
	var ctx: Dictionary = view.finish_export_begin(job)
	var prepared := {"error": ERR_INVALID_DATA}
	if ctx["character"] != null:
		prepared = GlbExporter.write_prepare(ctx["character"])
		if not await _in_thread(GlbExporter.write_part.bind(prepared, path)):
			return ERR_UNAVAILABLE
	var error: Error = view.finish_export_end(ctx, job, path, prepared["error"])
	if quit_after_export:  # M43: ya está guardado: ahora sí se cierra
		quit()
	return error


## Paso OPT.3b: una parte de la exportación en el hilo, dibujando mientras tanto. false si se cerró la ventana a mitad
## (_exit_tree ya esperó al hilo). Entre dos partes no pasa ningún fotograma: export_running() no deja de ser true.
func _in_thread(work: Callable) -> bool:
	var tree := get_tree()
	export_thread = Thread.new()
	export_thread.start(work)
	while export_thread != null and export_thread.is_alive():
		await tree.process_frame
	if export_thread == null:
		return false
	export_thread.wait_to_finish()
	export_thread = null
	return true


func export_running() -> bool:
	return export_thread != null


func _exit_tree() -> void:
	if export_thread != null:
		export_thread.wait_to_finish()
		export_thread = null


## D16: triangles ≥ 0 = se exportó con menos polígonos (los que quedaron).
func _export_done(path: String, error: Error, for_blender := false, game := false, triangles := -1) -> void:
	export_button.text = "Exportar .glb"
	export_button.disabled = false
	if error == OK and game:  # M40
		_tell("Exportar .glb", "Guardado optimizado para juego (una malla y un material):\n%s\n%s\n%s" % [path,
			path.get_basename() + ".tres", path.get_basename() + ".tscn"])  # M40b2: con su toon y su escena
	elif error == OK and for_blender:
		_tell("Exportar .glb", "Guardado para Blender:\n%s" % path)
	elif error == OK:
		_tell("Exportar .glb", "Guardado:\n%s\n%s\n%s" % [path, path.get_basename() + ".tres",  # F40: siempre la escena
			path.get_basename() + ".tscn"])
	else:
		_tell("Exportar .glb", "No se pudo exportar a\n%s\n(error %d: %s)" % [path, error, error_string(error)])
	if error == OK and triangles >= 0:  # D16
		message.dialog_text += "\nCon %d triángulos." % triangles


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	add_child(button)
	return button


func _add_dialogs() -> void:
	if Platform.can("exportar_glb"):  # M50
		_add_export_dialog()
	message = AcceptDialog.new()
	message.title = "Exportar .glb"
	add_child(message)
	paste_dialog = ConfirmationDialog.new()  # paso F8
	paste_dialog.title = "Pegar código"
	paste_dialog.dialog_text = "¿Sustituir el personaje actual por el del código?"
	paste_dialog.ok_button_text = "Sustituir"
	paste_dialog.cancel_button_text = "Cancelar"
	paste_dialog.confirmed.connect(confirm_paste)
	paste_dialog.canceled.connect(func() -> void: pending_paste = {})
	add_child(paste_dialog)


func _add_export_dialog() -> void:
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray(["*.glb ; Personaje glTF"])
	file_dialog.current_file = "personaje.glb"
	file_dialog.add_option(BLENDER_OPTION, PackedStringArray(), 0)  # F41: apagada; huesos para Blender, solo el .glb
	file_dialog.add_option(CULL_OPTION, PackedStringArray(), 0)  # M14: apagada; se enciende con ropa fija y opaca
	file_dialog.add_option(DAMAGE_OPTION, PackedStringArray(), 0)  # M36: apagada; formas de choque para el juego
	file_dialog.add_option(POLY_OPTION, PackedStringArray(PolyLevels.LEVELS.keys()), 0)  # D16: Completo
	file_dialog.add_option(GAME_OPTION, PackedStringArray(), 0)  # M40: apagada; una malla, un material y un atlas
	file_dialog.file_selected.connect(_remember_folder)
	file_dialog.file_selected.connect(_on_file_selected)
	add_child(file_dialog)
