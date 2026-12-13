extends Control
# Paso 4.1: ventana del editor con las pestañas de la maqueta de la pestaña Cuerpo (hoy diseno/maqueta-v2.html); solo Cuerpo está activa.
# Abrir: (ulimit -v 4000000; timeout 900 godot --path godot)
# Autoprueba (paso A2): (ulimit -v 4000000; timeout 120 godot --headless --path godot -- --autoprueba)
# Las pestañas se crean aquí (no en main.tscn) para que la prueba pueda cargar este script desde otro proyecto.
# Cuerpo: la vista 3D (body_view.gd) a la izquierda y el panel de deslizadores (slider_panel.gd) a la derecha; los dos
# siguen al editor (body_editor.gd). Bajo los deslizadores, el panel Acabado (finish_panel.gd, paso 4.7b). Debajo, la barra de body_actions.gd (paso 4.5; Guardar y Abrir preset, paso 7.0). Ctrl+Z deshace; Ctrl+Mayús+Z o Ctrl+Y rehacen (acciones ui_undo y ui_redo de Godot).
# Paso 5.4: con Probar huesos o una animación se calcula el informe (report_panel.gd); su botón de zona sale de la
# prueba y abre esa zona. Paso P.2: el informe va en un desplegable bajo la vista (report_section.gd), plegado al
# empezar; los deslizadores no se ocultan nunca.
# Paso P.4: al cerrar con cambios sin guardar, close_dialog pregunta: Guardar… / Salir sin guardar / Cancelar.
# Pasos IU.1b y IU.1c: el tema de tema/theme_builder.gd en la raíz (oscuro por defecto, D34) y un botón pequeño
# «Claro» / «Oscuro» en la barra de abajo que lo cambia y lo recuerda (settings_file.gd).
# Paso IU.2: iconos en las pestañas, en Licencias y en el botón de tema (sol o luna, sin texto).
# Paso P.8b: botón «Comandos» (junto al sol/luna) que abre la lista de atajos (commands_dialog.gd).
# Paso IU.4: barra superior (top_bar.gd) con la marca, el archivo (• si hay cambios), las pestañas (Exportar ya no es
# pestaña: D35; las que faltan dicen «Pronto») y Deshacer, Rehacer, Abrir, Guardar y Exportar (botón principal).
# Paso IU.5: a la izquierda de la vista, el panel de zonas (zone_picker.gd): silueta y lista; sigue al panel derecho.
# Paso IU.5c: un botón en su borde lo pliega («<») y lo despliega («>»).
# Paso IU.6c: [zonas] [<] [vista + informe] [panel derecho, 360 px]. Las pestañas solo cambian el panel derecho
# (Cuerpo = ajustes, Estilo = Acabado, el resto «Pronto»): la vista y las zonas se quedan.
# Paso IU.8: abajo del todo, la barra de estado (status_bar.gd): informe, altura y cabezas (measures.gd, en reposo) y
# presupuesto.
# Paso IU.9: botón «Ajustes» (delante de «Comandos») con el tema, el tamaño de la interfaz y «Reducir animaciones»
# (settings_dialog.gd); se aplican al momento y se recuerdan (settings_file.gd).
# M11: pestaña «Estudio» al final, tras el Taller (las de antes no cambian de sitio): la vista y las zonas de Cuerpo con
# el panel studio_panel.gd a la derecha; al entrar hornea y posa (studio_view.gd), al salir vuelve el vivo.
# Paso I1: la barra de abajo ya no ensancha la ventana: sus controles de pose flotan sobre la vista, abajo (y bajan de
# línea), y las acciones de la aplicación van arriba en «Más ▾» (Copiar/Pegar código, Exportar en lote, Materiales,
# Licencias, Ajustes), con «Comandos» y el sol/luna sueltos; siguen arriba también en el Taller.

const UiHelp := preload("ui_help.gd")
const BodyView := preload("body_view.gd")
const WorkshopPage := preload("taller_assets/workshop_page.gd")
const SliderPanel := preload("slider_panel.gd")
const BodyEditor := preload("body_editor.gd")
const BodyActions := preload("body_actions.gd")
const ExampleList := preload("example_list.gd")
const FinishPanel := preload("finish_panel.gd")
const EyesPanel := preload("eyes_panel.gd")  # OV.2
const ReportSection := preload("report_section.gd")
const LicensesDialog := preload("licenses_dialog.gd")
const ThemeBuilder := preload("tema/theme_builder.gd")
const CommandsDialog := preload("commands_dialog.gd")
const BatchDialog := preload("batch_dialog.gd")  # paso F11
const SettingsDialog := preload("settings_dialog.gd")
const SettingsFile := preload("settings_file.gd")
const MaterialEditor := preload("material_editor.gd")  # MZ.1
const MaterialLibrary := preload("../addons/creador/material_library.gd")
const StartScreen := preload("start_screen.gd")
const Autosave := preload("../addons/creador/autosave.gd")  # paso F7
const WorkshopAutosave := preload("../addons/creador/taller_assets/workshop_autosave.gd")  # F47
const Exaggerate := preload("../addons/creador/exaggerate.gd")  # M41
const RandomRoll := preload("../addons/creador/random_roll.gd")
const TextToCharacter := preload("../addons/creador/text_to_character.gd")  # paso F24
const BodyMaterial := preload("../addons/creador/body_material.gd")  # paso F24: color de piel
const TopBar := preload("top_bar.gd")
const StatusBar := preload("status_bar.gd")
const Measures := preload("measures.gd")
const Tokens := preload("tema/tokens.gd")
const ZonePicker := preload("zone_picker.gd")
const Motion := preload("motion.gd")
const PiecesPanel := preload("pieces_panel.gd")  # paso AB.13
const ProjectIO := preload("project_io.gd")  # M16: las piezas en Deshacer
const StudioPanel := preload("studio_panel.gd")  # M11
const Platform := preload("platform.gd")  # M11: el estudio, solo donde la plataforma lo tiene
const STUDIO := "Estudio"  # M11: la última pestaña de arriba
const PIECE_TABS := {"Pelo": "pelo", "Ropa": "ropa", "Accesorios": "accesorio"}  # pestaña → tipo de pieza
const TAB_NAMES := ["Cuerpo", "Cara y ojos", "Pelo", "Ropa", "Accesorios", "Estilo"]
const WORKSHOP := "Taller de Assets"
const TAB_ICONS := ["cuerpo", "cara", "pelo", "ropa", "accesorios", "estilo"]  # paso IU.2
## Paso IU.4: pestañas que aún no existen → qué llegará (dicen «Pronto», se pueden abrir y lo cuentan).
const SOON := {}  # OV.2: Cara y ojos ya existe
const FILE_REFRESH := 0.3  # s: cada cuánto se mira si hay cambios sin guardar (el • de la barra)
const ACTIVE_TAB := 0

var tabs: TabContainer
var character_page: Control
var workshop_page: WorkshopPage
var body_view: SubViewportContainer
var slider_panel: ScrollContainer
var body_actions: HFlowContainer
var more_button: Button  # paso I1: «Más ▾»
var more_popup: PopupPanel  # paso I1: su lista de acciones
var more_box: VBoxContainer  # paso I1
var app_actions: HBoxContainer  # paso I1: «Más ▾», «Comandos» y el sol/luna, arriba
var finish_panel: VBoxContainer
var eyes_panel: ScrollContainer  # OV.2: pestaña Cara y ojos
var piece_panels := {}  # paso AB.13: pestaña → PiecesPanel
var studio_panel: StudioPanel  # M11 (null si la plataforma no tiene estudio)
var report_panel: ScrollContainer  # ReportPanel, dentro de report_section
var report_section: VBoxContainer
var editor  # BodyEditor (null si la especie no cargó)
var licenses: AcceptDialog  # paso 7.3b
var close_dialog: ConfirmationDialog  # paso P.4
var theme_button: Button  # paso IU.1c
var commands_button: Button  # paso P.8b
var commands: AcceptDialog  # paso P.8b
var settings_button: Button  # paso IU.9
var materials_button: Button  # MZ.1: abre el editor de materiales
var batch_dialog: BatchDialog  # paso F11: exportar en lote
var material_editor: AcceptDialog  # MZ.1: se crea al abrirlo por primera vez
var editing_zone := []  # MZ.4: [clave de la pieza, código] de la zona que abrió el editor, o []
var materials: MaterialLibrary  # MZ.1
var settings: AcceptDialog  # paso IU.9
var recover_dialog: ConfirmationDialog  # paso F7
var start_screen: AcceptDialog  # paso PL.4: «Nuevo personaje»
var new_button: Button
var _exaggerate_base := {}  # M41: valores al empezar a arrastrar «Exageración»
var roll := RandomRoll.new()  # paso F6: la última tirada (semilla, candados, atrevimiento)
var ui_scale := 1.0  # paso IU.9
var reduce_motion := false  # paso IU.9
var grid := false  # paso IU.3: rejilla en el suelo de la vista
var preview_light := {}  # SL.6: iluminación de vista previa (preview_light.gd); se recuerda
var dark := true  # paso IU.1c: tema en uso
var top_bar: PanelContainer  # paso IU.4
var undo_button: Button  # paso IU.4
var redo_button: Button  # paso IU.4
var zone_picker: TabContainer  # paso IU.5
var fold_button: Button  # paso IU.5c
var status_bar: PanelContainer  # paso IU.8
var measures  # paso IU.8: Measures (null si la especie no cargó)


func _ready() -> void:
	UiHelp.install(get_tree(), (get_script() as Script).resource_path.get_base_dir())  # I5: ayuda para cada control (la de su fila o la de textos/ayuda_interfaz.csv)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark = SettingsFile.get_dark()
	theme = ThemeBuilder.build(dark)
	var background := Panel.new()  # paso IU.6c: el fondo de la ventana (antes lo pintaba la página de la pestaña)
	background.theme_type_variation = "Fondo"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	top_bar = TopBar.new()
	var studio_tab := [STUDIO] if Platform.can("estudio") else []  # M11
	top_bar.setup(TAB_NAMES + [WORKSHOP] + studio_tab, TAB_ICONS + ["prenda"] + (["vistas"] if not studio_tab.is_empty() else []), SOON)
	column.add_child(top_bar)
	character_page = _body()
	column.add_child(character_page)
	workshop_page = WorkshopPage.new()
	workshop_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workshop_page.hide()
	column.add_child(workshop_page)
	workshop_page.pieces_saved.connect(func() -> void:  # D4: el apartado «Taller» de Accesorios, al día
		if body_view.library != null and piece_panels.has("Accesorios"):
			piece_panels["Accesorios"].reload_packs())
	body_actions = BodyActions.new()
	body_actions.name = "Acciones"
	_add_pose_bar()
	_add_more_menu()
	status_bar = StatusBar.new()
	if report_section != null:  # M50: sin banco de pruebas no hay informe
		status_bar.report_pressed.connect(func() -> void: report_section.set_open(true))
	status_bar.report_button.visible = report_section != null
	column.add_child(status_bar)
	tabs.current_tab = ACTIVE_TAB
	top_bar.tab_bar.current_tab = ACTIVE_TAB
	top_bar.tab_bar.tab_changed.connect(_select_page)
	if body_view.error == "":  # la vista ya cargó la especie (su _ready va al entrar en el árbol)
		editor = BodyEditor.new(body_view.species.sliders, body_view.values)
		editor.changed.connect(func() -> void: body_view.set_values(editor.values))
		slider_panel.zone_opened.connect(zone_picker.select)
		slider_panel.setup(editor)
		zone_picker.setup(slider_panel.zones, _zone_counts(), RandomRoll.free_zones(body_view.species.sliders))
		zone_picker.select(slider_panel.open_zone)
		zone_picker.zone_chosen.connect(slider_panel.open)
		var species = body_view.species  # paso PL.3: galería de plantillas
		zone_picker.gallery.setup(species.folder.path_join("presets"), species.manifest["species"], species.sliders)
		zone_picker.gallery.template_chosen.connect(editor.load_values)
		start_screen = StartScreen.new()  # paso PL.4
		add_child(start_screen)
		start_screen.setup(zone_picker.gallery)
		start_screen.template_chosen.connect(editor.load_values)
		start_screen.recent_chosen.connect(body_actions.open_preset)
		zone_picker.gallery.random_requested.connect(randomize_body)  # paso PL.5
		zone_picker.repeat_requested.connect(repeat_roll)  # paso F6
		zone_picker.describe_requested.connect(apply_description)  # paso F24
		zone_picker.exaggerate_started.connect(_exaggerate_start)  # M41
		zone_picker.exaggerate_changed.connect(exaggerate_body)
		zone_picker.exaggerate_ended.connect(editor.end_change)
		start_screen.random_requested.connect(randomize_body)
		start_screen.open_requested.connect(func() -> void: body_actions.popup_file_dialog(body_actions.open_dialog))
		zone_picker.zone_chosen.connect(func(_zone: String) -> void: top_bar.tab_bar.current_tab = ACTIVE_TAB)
		body_view.zone_touched.connect(_on_zone_touched)  # paso IU.7a: igual que elegirla en la silueta
		body_actions.setup(body_view, editor)
		finish_panel.setup(body_view, editor)  # PO.3b: los tatuajes, con Deshacer
		eyes_panel.setup(body_view, editor)  # OV.2; F63b: con Deshacer
		if studio_panel != null:  # M11
			studio_panel.setup(body_view)
		for tab_name: String in piece_panels:  # paso AB.13; M16: con Deshacer
			piece_panels[tab_name].setup(body_view, PIECE_TABS[tab_name], editor)
		editor.watch("piezas", func() -> Variant: return ProjectIO.undo_state(body_view), func(state: Variant) -> void:  # M16
			ProjectIO.wear_state(body_view, state)
			for panel: Node in piece_panels.values():
				panel.refresh()
			refresh_top_bar())
		body_actions.test_changed.connect(update_report)
		body_actions.look_changed.connect(finish_panel.refresh)
		body_actions.look_changed.connect(eyes_panel.reload)  # F63
		if report_panel != null:  # M50
			report_panel.zone_chosen.connect(_on_zone_chosen)
		_fill_top_bar()
		_start_measures()
	licenses = LicensesDialog.new()
	add_child(licenses)
	if body_view.library != null:  # paso AB.13b: autor y licencia de las piezas, solo aquí
		licenses.set_packs(body_view.library)
	var licenses_button := Button.new()
	licenses_button.text = "Licencias"
	licenses_button.icon = ThemeBuilder.icon("licencias")
	licenses_button.pressed.connect(func() -> void: licenses.popup_centered_ratio(0.7))
	more_box.add_child(licenses_button)
	if editor != null and Platform.can("exportar_glb"):  # paso F11; M50
		batch_dialog = BatchDialog.new()
		add_child(batch_dialog)
		batch_dialog.setup(body_view, body_actions, zone_picker)
		var batch_button := Button.new()
		batch_button.text = "Exportar en lote…"
		batch_button.name = "ExportarLote"
		batch_button.tooltip_text = "Sacar varios personajes al azar de una vez, en una carpeta"
		batch_button.pressed.connect(func() -> void: batch_dialog.popup_centered())
		more_box.add_child(batch_button)
		more_box.move_child(batch_button, licenses_button.get_index())
	commands = CommandsDialog.new()
	add_child(commands)
	commands_button = Button.new()
	commands_button.text = "Comandos"
	commands_button.icon = ThemeBuilder.icon("teclado")
	commands_button.theme_type_variation = "BotonFantasma"
	commands_button.tooltip_text = "Atajos de teclado y ratón"
	commands_button.pressed.connect(func() -> void: commands.popup_centered())
	commands_button.shortcut = _f1_shortcut()  # paso IU.10b: el atajo del botón vale esté donde esté el foco
	app_actions.add_child(commands_button)
	settings = SettingsDialog.new()
	add_child(settings)
	settings.dark_chosen.connect(set_dark)
	settings.scale_chosen.connect(set_ui_scale)
	settings.reduce_motion_chosen.connect(set_reduce_motion)
	settings.grid_chosen.connect(set_grid)  # paso IU.3
	settings.light_chosen.connect(set_light)  # SL.6
	settings.gaze_chosen.connect(set_gaze)  # OV.1
	settings.life_chosen.connect(set_life)  # M34
	settings.touch_zones_chosen.connect(set_touch_zones)  # paso IU.7a
	settings_button = Button.new()
	settings_button.text = "Ajustes"
	settings_button.icon = ThemeBuilder.icon("ajustes")
	settings_button.theme_type_variation = "BotonFantasma"
	settings_button.tooltip_text = "Tema, tamaño de la interfaz y animaciones"
	settings_button.pressed.connect(open_settings)
	more_box.add_child(settings_button)
	materials_button = Button.new()  # MZ.1
	materials_button.text = "Materiales"
	materials_button.theme_type_variation = "BotonFantasma"
	materials_button.tooltip_text = "Editor de materiales para las piezas: tela, metal, cristal…"
	materials_button.pressed.connect(func() -> void: open_materials())
	more_box.add_child(materials_button)
	more_box.move_child(materials_button, settings_button.get_index())
	theme_button = Button.new()
	theme_button.theme_type_variation = "BotonFantasma"
	theme_button.pressed.connect(func() -> void: set_dark(not dark))
	app_actions.add_child(theme_button)
	for button: Button in more_box.get_children():  # I1: filas del menú, a lo ancho y con el texto a la izquierda
		button.theme_type_variation = "BotonFantasma"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(more_popup.hide)
	_name_theme_button()
	ui_scale = SettingsFile.get_ui_scale()  # paso IU.9: se aplican sin volver a guardarlos
	get_window().content_scale_factor = ui_scale
	reduce_motion = SettingsFile.get_reduce_motion()
	if body_view.camera:
		body_view.camera.instant = reduce_motion
	body_view.set_touch_zones(SettingsFile.get_touch_zones())  # paso IU.7a
	grid = SettingsFile.get_grid()  # paso IU.3
	preview_light = SettingsFile.get_preview_light()  # SL.6 (con el resplandor de SL.2)
	body_view.set_preview_light(preview_light)
	body_view.gaze_mode = SettingsFile.get_gaze()  # OV.1
	body_view.life_on = SettingsFile.get_life()  # M34
	if body_view.floor_shadow:
		body_view.floor_shadow.set_grid(grid)
	if "--autoprueba" in OS.get_cmdline_user_args():
		_self_test()
	elif editor != null:
		_add_close_dialog()
		get_tree().auto_accept_quit = false
		_add_autosave()
		if get_tree().current_scene == self and _has_pending_copy():
			recover_dialog.dialog_text = _recover_text()
			recover_dialog.popup_centered.call_deferred()  # paso F7: antes que la pantalla de inicio
		elif SettingsFile.get_start_screen() and get_tree().current_scene == self:  # paso PL.4: no en las pruebas
			start_screen.show_screen.call_deferred()


## Paso PL.5: un cuerpo al azar desde el de ahora; un cambio de Deshacer. Paso F6: sin las zonas con candado y con el
## atrevimiento del panel de zonas (RandomRoll); la tirada queda guardada para repetirla.
func randomize_body() -> void:
	editor.load_values(roll.throw(editor.values, body_view.species.sliders, zone_picker.locked_zones(),
		zone_picker.boldness()))
	zone_picker.repeat_button.disabled = false


## Paso F24: texto a personaje. Los valores van en un cambio de Deshacer; las piezas y los colores se ponen como a mano.
## Devuelve el aviso que se enseña (palabras desconocidas, zonas fijas); "" si todo se entendió.
func apply_description(text: String) -> String:
	var species = body_view.species
	var dict := TextToCharacter.load_dictionary(
		(get_script() as Script).resource_path.get_base_dir().path_join("../addons/creador/palabras.json").simplify_path(), species.manifest["species"])
	var notice := ""
	if not dict.is_empty():
		var plan := TextToCharacter.interpret(text, dict)
		var out := TextToCharacter.apply(plan, editor.values, species.sliders, zone_picker.gallery.templates,
			zone_picker.locked_zones())
		editor.load_values(out["values"])
		for item: Dictionary in out["piezas"]:
			body_view.set_piece(item["pack"], item["pieza"], true)
		for item: Dictionary in out["colores"]:
			_paint_description(item["destino"], Color(item["rgb"][0], item["rgb"][1], item["rgb"][2]))  # dato 3D: color de pintura del dato
		if not plan["desconocidas"].is_empty():
			notice = "No entiendo: " + ", ".join(plan["desconocidas"]) + ". "
		if not out["bloqueadas"].is_empty():
			notice += "Fijadas, sin cambios: " + ", ".join(out["bloqueadas"]) + "."
	zone_picker.describe_notice.text = notice
	zone_picker.describe_notice.visible = notice != ""
	return notice


func _paint_description(target: String, color: Color) -> void:
	if target == "piel":
		BodyMaterial.set_color(body_view.species.mesh, "skin_color", color)
		return
	for key: String in body_view.hair:
		body_view.set_piece_color(key, color)


## M41: «Exageración». Empieza el arrastre (un solo cambio de Deshacer, hasta end_change) y guarda los valores de partida.
func _exaggerate_start() -> void:
	editor.begin_change()
	_exaggerate_base = editor.values.duplicate()


## M41: todos los deslizadores a `factor` veces su distancia al neutro, desde los valores de partida del arrastre.
func exaggerate_body(factor: float) -> void:
	if not editor.is_changing():
		_exaggerate_start()
	editor.load_values(Exaggerate.values(_exaggerate_base, editor.rows, factor, zone_picker.locked_zones()))


## Paso F6: la última tirada otra vez, desde los valores de antes de ella.
func repeat_roll() -> void:
	if roll.has_roll():
		editor.load_values(roll.repeat(body_view.species.sliders))


## Paso P.4: cerrar la ventana pasa por aquí (auto_accept_quit = false).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree() and not get_tree().auto_accept_quit:
		_on_close_requested()


## TA.5c: primero las piezas del Taller sin guardar; si se confirma, sigue con el personaje.
func _on_close_requested() -> void:
	if workshop_page.has_changes():
		workshop_page.confirm_close(_close_body)
	else:
		_close_body()


func _close_body() -> void:
	if body_actions.has_changes():
		close_dialog.popup_centered()
	else:
		body_actions.quit()


## Paso F7: copia automática cada Autosave.INTERVAL s y, si el programa se cerró de golpe, la pregunta de recuperar.
func _add_autosave() -> void:
	var timer := Timer.new()
	timer.wait_time = Autosave.INTERVAL
	timer.timeout.connect(_on_autosave_tick)
	add_child(timer)
	timer.start()
	recover_dialog = ConfirmationDialog.new()
	recover_dialog.title = "Recuperar"
	recover_dialog.dialog_text = "¿Recuperar el personaje sin guardar?"
	recover_dialog.ok_button_text = "Recuperar"
	recover_dialog.cancel_button_text = "Descartar"
	recover_dialog.confirmed.connect(_on_recover)
	recover_dialog.canceled.connect(body_actions.discard_autosave)
	add_child(recover_dialog)


func _on_recover() -> void:
	var folder: String = body_actions.autosave_folder
	var path := Autosave.pending(folder)
	if path != "" and body_actions.recover(path) == "":
		Autosave.clear(folder)
	if not WorkshopAutosave.pending(folder).is_empty():
		workshop_page.recover_autosave(folder)  # F47: la copia del Taller se queda hasta guardar o descartar la pieza


## F47: cada tic copia el personaje (F7) y, aparte, las piezas del Taller con cambios.
func _on_autosave_tick() -> void:
	body_actions.autosave()
	workshop_page.autosave(body_actions.autosave_folder)


func _has_pending_copy() -> bool:
	return Autosave.pending(body_actions.autosave_folder) != "" or not WorkshopAutosave.pending(body_actions.autosave_folder).is_empty()


func _recover_text() -> String:
	var lines := PackedStringArray()
	if Autosave.pending(body_actions.autosave_folder) != "":
		lines.append("el personaje")
	if not WorkshopAutosave.pending(body_actions.autosave_folder).is_empty():
		lines.append("una pieza del Taller (se abre sin guardar)")
	return "¿Recuperar lo que había sin guardar?\n- " + "\n- ".join(lines)


func _add_close_dialog() -> void:
	close_dialog = ConfirmationDialog.new()
	close_dialog.title = "Cerrar GameMolde"
	close_dialog.dialog_text = "Hay cambios sin guardar."
	close_dialog.ok_button_text = "Guardar…"
	close_dialog.cancel_button_text = "Cancelar"
	close_dialog.add_button("Salir sin guardar", true, "salir")
	close_dialog.confirmed.connect(body_actions.save_and_quit)
	close_dialog.custom_action.connect(_on_close_action)
	add_child(close_dialog)


func _on_close_action(action: StringName) -> void:
	if action == &"salir":
		body_actions.quit()


## Paso IU.4: Deshacer, Rehacer, Abrir, Guardar y Exportar (principal) arriba; el nombre del archivo, al día.
func _fill_top_bar() -> void:
	undo_button = _icon_button("deshacer", "Deshacer (Ctrl+Z)", editor.undo)
	redo_button = _icon_button("rehacer", "Rehacer (Ctrl+Y)", editor.redo)
	new_button = Button.new()  # paso PL.4
	new_button.text = "Nuevo…"
	new_button.icon = ThemeBuilder.icon("cuerpo")
	new_button.tooltip_text = "Empezar con Femenino, Masculino, Neutro, al azar o desde un archivo reciente"
	new_button.pressed.connect(start_screen.show_screen)
	top_bar.add_action(new_button)
	var examples := MenuButton.new()  # paso F39
	examples.text = "Ejemplos"
	examples.tooltip_text = "Abrir un personaje de ejemplo (como personaje nuevo)"
	examples.about_to_popup.connect(_fill_examples.bind(examples))
	examples.get_popup().index_pressed.connect(func(index: int) -> void:
		body_actions.open_example(examples.get_popup().get_item_metadata(index)))
	top_bar.add_action(examples)
	for button: Button in [body_actions.open_button, body_actions.save_button, body_actions.export_button]:
		if button != null:  # M50: Exportar, solo donde se exporta
			top_bar.add_action(button)
	for button: Button in [body_actions.copy_code_button, body_actions.paste_code_button]:  # I1: en «Más ▾»
		body_actions.remove_child(button)
		more_box.add_child(button)
	if body_actions.export_button != null:
		body_actions.export_button.theme_type_variation = "BotonPrincipal"
	var timer := Timer.new()
	timer.wait_time = FILE_REFRESH
	timer.timeout.connect(refresh_top_bar)
	add_child(timer)
	timer.start()
	editor.changed.connect(refresh_top_bar)  # paso IU.6b: Deshacer/Rehacer al momento, sin esperar al temporizador
	editor.extra_changed.connect(refresh_top_bar)  # F63b
	refresh_top_bar()


## Paso F39: la lista del menú «Ejemplos»; sin ejemplos, una entrada desactivada.
func _fill_examples(menu: MenuButton) -> void:
	var popup := menu.get_popup()
	popup.clear()
	var paths := ExampleList.list()
	for i in paths.size():
		popup.add_item(ExampleList.title(paths[i]), i)
		popup.set_item_metadata(i, paths[i])
	if paths.is_empty():
		popup.add_item("No hay ejemplos")
		popup.set_item_disabled(0, true)


## Nombre del archivo con • si hay cambios, y Deshacer/Rehacer activos solo si se puede.
func refresh_top_bar() -> void:
	if workshop_page.visible:
		return
	top_bar.set_file(body_actions.file_name(), body_actions.has_changes())
	undo_button.disabled = not editor.can_undo()
	redo_button.disabled = not editor.can_redo()


func _select_page(index: int) -> void:
	var studio := studio_panel != null and index == TAB_NAMES.size() + 1  # M11: tras el Taller
	var character := index < TAB_NAMES.size() or studio
	character_page.visible = character
	workshop_page.visible = not character
	status_bar.visible = character
	top_bar.actions.visible = character
	top_bar.file_label.visible = character
	if editor != null:
		for control: Control in [body_actions.bones_button, body_actions.animation_list, body_actions.garment_check]:
			if control != null:  # M50: sin banco de pruebas
				control.visible = character and not studio  # M11: mueven el vivo, que en el estudio está oculto
	if character:
		tabs.current_tab = tabs.get_tab_count() - 1 if studio else index
		if editor != null:
			refresh_top_bar()
	if studio_panel != null and editor != null:  # M11: entrar hornea y posa; salir devuelve el vivo
		if studio:
			studio_panel.open()
		else:
			studio_panel.close()


func _icon_button(icon_name: String, help: String, action: Callable) -> Button:
	var button := Button.new()
	button.icon = ThemeBuilder.icon(icon_name)
	button.theme_type_variation = "BotonFantasma"
	button.tooltip_text = help
	button.pressed.connect(func() -> void: action.call())
	top_bar.add_action(button)
	return button


## Paso IU.5c: pliega o despliega el panel de zonas (la vista se agranda y vuelve a encuadrar sola).
## Paso IU.10b: F1 abre «Comandos».
func _f1_shortcut() -> Shortcut:
	var event := InputEventKey.new()
	event.keycode = KEY_F1
	var shortcut := Shortcut.new()
	shortcut.events = [event]
	return shortcut


func set_zones_visible(on: bool) -> void:
	if on:
		Motion.fade_in(zone_picker)  # paso IU.10c
	else:
		zone_picker.visible = false
	_name_fold_button()


func _name_fold_button() -> void:
	fold_button.icon = ThemeBuilder.icon("plegar" if zone_picker.visible else "desplegar")
	fold_button.tooltip_text = "Ocultar las zonas" if zone_picker.visible else "Mostrar las zonas"


## Paso IU.5: zona → número de ajustes visibles (filas de la tabla; las de dos lados cuentan una).
func _zone_counts() -> Dictionary:
	var counts := {}
	for row: Dictionary in editor.rows:
		counts[row["zona"]] = counts.get(row["zona"], 0) + 1
	return counts


func _piece_panel(tab_name: String) -> Control:
	piece_panels[tab_name] = PiecesPanel.new()
	piece_panels[tab_name].edit_material.connect(edit_zone_material)  # MZ.4
	return piece_panels[tab_name]


## MZ.4: «Editar» de una zona: el editor de materiales con el suyo; al guardar, la zona pasa al guardado.
func edit_zone_material(key: String, code: int) -> void:
	editing_zone = [key, code]
	open_materials(body_view.get_zone_material(key, code))


## MZ.4: tras guardar un material, las zonas que lo usan se pintan de nuevo (y la que abrió el editor pasa a él).
func _on_material_saved(id: String) -> void:
	if not editing_zone.is_empty():
		body_view.set_zone_material(editing_zone[0], editing_zone[1], id)
	body_view.refresh_material(id)
	_refresh_piece_panels()


func _on_material_deleted(id: String, replacement: String) -> void:
	body_view.replace_material(id, replacement)
	_refresh_piece_panels()


func _refresh_piece_panels() -> void:
	for panel: Control in piece_panels.values():
		panel.refresh()


func _soon_page(text: String) -> Control:
	var page := CenterContainer.new()
	var label := Label.new()
	label.text = "Pronto: " + text
	label.theme_type_variation = "Pista"
	page.add_child(label)
	return page


## MZ.1: abre el editor de materiales. Con --editar-serie (modo responsable), guarda en materiales.json.
func open_materials(id := "") -> void:
	if material_editor == null:
		materials = get_materials()
		material_editor = MaterialEditor.new()
		add_child(material_editor)
		material_editor.setup(materials, body_view.library)
		material_editor.saved.connect(_on_material_saved)  # MZ.4
		material_editor.deleted.connect(_on_material_deleted)
		material_editor.visibility_changed.connect(func() -> void:
			if not material_editor.visible:
				editing_zone = [])
	material_editor.open(id)


## MZ.1: la biblioteca de materiales: la de la vista (MZ.2: la que usan las piezas puestas).
func get_materials() -> MaterialLibrary:
	if materials == null:
		materials = body_view.materials if body_view.materials != null else MaterialLibrary.new()
		if body_view.materials == null:
			for warning: String in materials.load_all():
				push_warning(warning)
		materials.edit_builtin = "--editar-serie" in OS.get_cmdline_user_args()
	return materials


## Paso IU.9: abre «Ajustes» con los valores de ahora.
func open_settings() -> void:
	settings.refresh(dark, ui_scale, reduce_motion)
	settings.refresh_view(grid, body_view.touch_zones)
	settings.refresh_light(preview_light)
	settings.refresh_gaze(body_view.gaze_mode)
	settings.refresh_life(body_view.life_on)
	settings.popup_centered()


## Paso IU.9: tamaño de toda la interfaz (uno de SettingsFile.SCALES); lo recuerda.
func set_ui_scale(scale: float) -> void:
	ui_scale = SettingsFile.nearest_scale(scale)
	SettingsFile.set_ui_scale(ui_scale)
	get_window().content_scale_factor = ui_scale


## Paso IU.9: «Reducir animaciones»: la cámara llega de golpe al encuadre; lo recuerda.
func set_reduce_motion(on: bool) -> void:
	reduce_motion = on
	SettingsFile.set_reduce_motion(on)
	if body_view.camera:
		body_view.camera.instant = on


## Paso IU.7a: «Elegir zona tocando el cuerpo»; lo recuerda.
func set_touch_zones(on: bool) -> void:
	body_view.set_touch_zones(on)
	SettingsFile.set_touch_zones(on)


func _on_zone_touched(zone: String) -> void:
	if zone in slider_panel.zones:
		zone_picker.zone_chosen.emit(zone)


## Paso IU.3: rejilla en el suelo de la vista; la recuerda.
func set_grid(on: bool) -> void:
	grid = on
	SettingsFile.set_grid(on)
	if body_view.floor_shadow:
		body_view.floor_shadow.set_grid(on)


## Paso OV.1: a dónde miran los ojos; lo recuerda (preferencia del editor: no va al personaje ni se exporta).
func set_gaze(mode: String) -> void:
	body_view.gaze_mode = mode
	SettingsFile.set_gaze(mode)


## M34: parpadeo y ojos con vida; lo recuerda (preferencia del editor: no va al personaje ni se exporta).
func set_life(on: bool) -> void:
	body_view.life_on = on
	SettingsFile.set_life(on)


## Paso SL.6: iluminación de vista previa; la recuerda (preferencia del editor: no va al personaje ni se exporta).
func set_light(values: Dictionary) -> void:
	preview_light = values.duplicate()
	body_view.set_preview_light(preview_light)
	SettingsFile.set_preview_light(preview_light)


## Paso IU.1c: cambia el tema de toda la ventana y lo recuerda para la próxima vez.
func set_dark(on: bool) -> void:
	dark = on
	SettingsFile.set_dark(on)
	theme = ThemeBuilder.build(on)
	body_view.set_dark(on)  # paso IU.3: el degradado de la vista
	_name_theme_button()


func _name_theme_button() -> void:
	theme_button.icon = ThemeBuilder.icon("claro" if dark else "oscuro")  # dice a qué tema pasa
	theme_button.tooltip_text = "Pasar al tema claro" if dark else "Pasar al tema oscuro"


## Paso A2: autoprueba para builds (`programa -- --autoprueba`): carga, exporta a user:// y sale con 0 o 1.
## Es lo único que se puede lanzar dentro del programa ya exportado (un build no lleva pruebas/).
func _self_test() -> void:
	var problem: String = body_view.error
	if problem == "" and body_view.animation_error != "":
		problem = body_view.animation_error
	if problem == "" and Platform.can("exportar_glb"):  # M50
		var path := "user://autoprueba.glb"
		var err: Error = body_view.export_glb(path)
		if err != OK:
			problem = "exportar dio %s" % error_string(err)
		elif not FileAccess.file_exists(path) or not FileAccess.file_exists(path.get_basename() + ".tres"):
			problem = "no se escribieron autoprueba.glb y autoprueba.tres"
	if problem == "" and (not FileAccess.file_exists(LicensesDialog.CREDITS)
			or not FileAccess.file_exists(LicensesDialog.PROGRAM_LICENSE)):
		problem = "faltan las licencias (paso 7.3b)"
	print("AUTOPRUEBA: ", "TODO BIEN" if problem == "" else "FALLO " + problem)
	get_tree().quit(0 if problem == "" else 1)


## Calcula el informe mientras se prueban los huesos (Probar huesos o una animación); si no, lo vacía.
func update_report() -> void:
	if report_section != null and (body_view.pose_t or body_view.clip != ""):  # M50: sin informe, solo medidas
		report_section.show_results(body_view.check_report())
	elif report_section != null:
		report_section.clear()
	if report_panel != null:
		status_bar.set_report(report_panel.rows)
	refresh_measures()


## Paso IU.8: medidas en reposo (si se prueban los huesos o se anima, se queda la última) y presupuesto.
func refresh_measures() -> void:
	if measures != null and not body_view.pose_t and body_view.clip == "":
		var m: Dictionary = measures.measure(body_view.species.mesh, body_view.species.skeleton)
		m.merge(measures.girth(body_view.species.mesh, body_view.species.skeleton))  # paso F18: cintura y volumen
		status_bar.set_measures(m)


func _start_measures() -> void:
	var mesh: MeshInstance3D = body_view.species.mesh
	measures = Measures.new(mesh, body_view.species.skeleton)
	# Los huesos que se exportan (los de deformación del manifiesto), no los de ayuda del maniquí.
	status_bar.set_budget(mesh.mesh.surface_get_array_index_len(0) / 3, body_view.species.manifest["bones"]["deform"].size())
	body_view.frame_timer.timeout.connect(refresh_measures)  # como el encuadre: al dejar quietos los deslizadores
	refresh_measures()


func _on_zone_chosen(zone: String) -> void:
	body_actions.set_animation(0)
	body_actions.set_pose_t(false)
	slider_panel.open(zone)


func _unhandled_key_input(event: InputEvent) -> void:
	if editor == null or workshop_page.visible:
		return
	if event.is_action_pressed("ui_redo"):
		editor.redo()
	elif event.is_action_pressed("ui_undo"):
		editor.undo()


## Paso IU.6c: zonas | vista + informe | panel derecho (las páginas de las pestañas).
func _body() -> Control:
	var page := HBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zone_picker = ZonePicker.new()
	zone_picker.name = "Zonas"
	page.add_child(zone_picker)
	fold_button = Button.new()
	fold_button.theme_type_variation = "BotonFantasma"
	fold_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fold_button.pressed.connect(func() -> void: set_zones_visible(not zone_picker.visible))
	page.add_child(fold_button)
	_name_fold_button()
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(left)
	var stage := Control.new()  # I1: la vista, con la barra de poses flotando encima
	stage.name = "Escenario"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(stage)
	body_view = BodyView.new()
	body_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(body_view)
	if Platform.can("banco_de_pruebas"):  # M50
		report_section = ReportSection.new()
		report_section.name = "InformeDeformacion"
		report_panel = report_section.panel
		left.add_child(report_section)
	tabs = TabContainer.new()
	tabs.tabs_visible = false  # paso IU.4: las pestañas están en la barra de arriba
	tabs.custom_minimum_size.x = Tokens.PANEL_DERECHO
	page.add_child(tabs)
	slider_panel = SliderPanel.new()
	finish_panel = FinishPanel.new()
	eyes_panel = EyesPanel.new()  # OV.2
	for tab_name: String in TAB_NAMES:
		var panel: Control = slider_panel if tab_name == "Cuerpo" else eyes_panel if tab_name == "Cara y ojos" else (_scroll(finish_panel) if tab_name == "Estilo"
			else (_piece_panel(tab_name) if PIECE_TABS.has(tab_name) else _soon_page(SOON[tab_name])))
		panel.name = tab_name  # el nombre de la página es el de la pestaña
		tabs.add_child(panel)
	if Platform.can("estudio"):  # M11: la última página, para la última pestaña de arriba
		studio_panel = StudioPanel.new()
		var studio_page := _scroll(studio_panel)
		studio_page.name = STUDIO
		tabs.add_child(studio_page)
	return page


## Paso I1: la barra de poses (body_actions) flota abajo sobre la vista, en una tarjeta; deja pasar el ratón a la vista
## donde no hay controles.
func _add_pose_bar() -> void:
	var card := PanelContainer.new()
	card.name = "BarraPoses"
	card.theme_type_variation = "Tarjeta"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, Tokens.ESPACIO[1])
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	body_actions.alignment = FlowContainer.ALIGNMENT_CENTER
	body_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body_actions)
	body_view.get_parent().add_child(card)
	var hint: Label = body_view.hint  # la pista de la primera vez, encima de la barra
	if hint != null:
		card.resized.connect(func() -> void: hint.offset_bottom = -card.size.y - Tokens.ESPACIO[3])


## Paso I1: «Más ▾» abre una lista con las acciones de la aplicación; va arriba, junto a «Comandos» y el sol/luna.
func _add_more_menu() -> void:
	app_actions = HBoxContainer.new()
	var row: Node = top_bar.actions.get_parent()
	row.add_child(app_actions)
	row.move_child(app_actions, top_bar.actions.get_index())  # Exportar sigue siendo el último
	more_button = Button.new()
	more_button.name = "Mas"
	more_button.text = "Más ▾"
	more_button.theme_type_variation = "BotonFantasma"
	more_button.tooltip_text = "Copiar o pegar código, exportar en lote, materiales, licencias y ajustes"
	more_button.pressed.connect(_show_more)
	app_actions.add_child(more_button)
	more_popup = PopupPanel.new()
	more_box = VBoxContainer.new()
	more_popup.add_child(more_box)
	add_child(more_popup)


func _show_more() -> void:
	more_popup.reset_size()
	var rect: Rect2 = more_button.get_screen_rect()
	more_popup.position = Vector2i(int(rect.end.x) - more_popup.size.x, int(rect.end.y))
	more_popup.popup()


## El panel dentro de un scroll vertical, como los de las otras pestañas: si no cabe, no estira la ventana.
func _scroll(panel: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel)
	return scroll
