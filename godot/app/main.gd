extends Control
# Ventana del editor. IB.3 (ruta/pasos/IB.3_ventana_y_menus.md): interfaz B (diseno/maqueta_v3.md): la vista 3D ocupa
# toda la ventana y todo flota encima (capa_vista.gd): ☰ y el archivo, Deshacer/Rehacer/Exportar, la barra de
# herramientas (herramientas.gd), el panel de la herramienta con sus partes y secciones, la pastilla de vistas y
# animación y «Medidas e informe ▸». Los menús ☰, Azar, Simetría y Ver (menus_b.gd) llaman a las mismas funciones de
# antes. Los paneles de siempre (slider_panel, finish_panel, eyes_panel, pieces_panel, studio_panel…) se crean en un
# almacén oculto (store) y dan sus secciones con sections() (IB.4): cada control vive en un solo sitio.
# Abrir: (ulimit -v 8000000; timeout 900 godot --path godot)
# Autoprueba (paso A2): (ulimit -v 4000000; timeout 120 godot --headless --path godot -- --autoprueba)
# Todo se crea aquí (no en main.tscn) para que las pruebas puedan cargar este script desde otro proyecto.
# Se conservan: Ctrl+Z / Ctrl+Y, el aviso al cerrar con cambios (P.4), la copia automática y recuperar (F7, F47), el
# informe de deformación con «Ir a la parte» (5.4), las medidas (IU.8), los ajustes (IU.9), el tema, el estudio al entrar
# en Pose (M11: hornea; al salir vuelve el vivo) y el Taller (su pieza en la vista; el editor del personaje no cambia).
# Uso de las pruebas: main.select_tool("pose"); main.capa.menus.open("ver", …); main.menu_items["Licencias"].pressed.emit()

const RuedaColor := preload("rueda_color.gd")  # IB.1
const UiHelp := preload("ui_help.gd")
const BodyView := preload("body_view.gd")
const PreviewLight := preload("preview_light.gd")  # SH.15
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
const StatusBar := preload("status_bar.gd")
const Measures := preload("measures.gd")
const Tokens := preload("tema/tokens.gd")
const ZonePicker := preload("zone_picker.gd")
const PiecesPanel := preload("pieces_panel.gd")  # paso AB.13
const ProjectIO := preload("project_io.gd")  # M16: las piezas en Deshacer
const StudioPanel := preload("studio_panel.gd")  # M11
const Platform := preload("platform.gd")  # M11: el estudio, solo donde la plataforma lo tiene
const Tools := preload("herramientas.gd")  # IB.2
const Seccion := preload("seccion_plegable.gd")  # IB.4
const CapaVista := preload("capa_vista.gd")  # IB.3
const MenusB := preload("menus_b.gd")  # IB.3
const PIECE_TOOLS := {"pelo": "pelo", "ropa": "ropa", "extras": "accesorio"}  # herramienta → tipo de pieza
const FILE_REFRESH := 0.3  # s: cada cuánto se mira si hay cambios sin guardar (el • de arriba)
const FIRST_TOOL := "cuerpo"
const VIEWS := {"frente": "Frente", "tres_cuartos": "¾", "perfil": "Perfil", "espalda": "Espalda"}  # orbit_camera.gd
const VIEW_FACE := 4  # IB.6: ids de «Vista ▾» tras las cuatro vistas
const VIEW_MIRROR := 10
const VIEW_SPIN := 11
const BONES_SIZE := 26  # IB.6: el ▶ de Probar huesos, del alto de la pastilla
const THEME_ITEM := "Tema claro/oscuro"
const FACE_ZOOM := -12.0  # pasos de rueda de la vista «Cara» (más cerca)

var store: Control  # IB.3: almacén oculto (paneles y lo de dentro de las secciones)
var contents := {}  # IB.4: clave de sección (Tools.key) → Control
var capa: Control  # CapaVista
var tool := ""  # herramienta activa
var stage: Control  # la vista (o la del Taller)
var workshop_page: WorkshopPage
var body_view: SubViewportContainer
var slider_panel: ScrollContainer
var body_actions: HFlowContainer
var finish_panel: VBoxContainer
var eyes_panel: ScrollContainer  # OV.2
var piece_panels := {}  # herramienta → PiecesPanel
var studio_panel: StudioPanel  # M11 (null si la plataforma no tiene estudio)
var report_panel: ScrollContainer  # ReportPanel, dentro de report_section
var report_section: VBoxContainer
var editor  # BodyEditor (null si la especie no cargó)
var licenses: AcceptDialog  # paso 7.3b
var close_dialog: ConfirmationDialog  # paso P.4
var commands: AcceptDialog  # paso P.8b
var batch_dialog: BatchDialog  # paso F11: exportar en lote
var material_editor: AcceptDialog  # MZ.1: se crea al abrirlo por primera vez
var editing_zone := []  # MZ.4: [clave de la pieza, código] de la zona que abrió el editor, o []
var materials: MaterialLibrary  # MZ.1
var settings: AcceptDialog  # paso IU.9
var recover_dialog: ConfirmationDialog  # paso F7
var start_screen: AcceptDialog  # paso PL.4: «Nuevo personaje»
var _exaggerate_base := {}  # M41: valores al empezar a arrastrar «Exageración»
var roll := RandomRoll.new()  # paso F6: la última tirada (semilla, candados, atrevimiento)
var ui_scale := 1.0  # paso IU.9
var reduce_motion := false  # paso IU.9
var grid := false  # paso IU.3: rejilla en el suelo de la vista
var preview_light := {}  # SL.6: iluminación de vista previa (preview_light.gd); se recuerda
var dark := true  # paso IU.1c: tema en uso
var undo_button: Button
var redo_button: Button
var export_button: Button  # IB.3: «Exportar» de arriba (llama al diálogo de body_actions)
var zone_picker: TabContainer  # IB.3: en el almacén; sus controles van a Azar y a Cuerpo › Global
var status_bar: PanelContainer  # paso IU.8; IB.3: dentro de «Medidas e informe»
var measures  # paso IU.8: Measures (null si la especie no cargó)
var menu_items := {}  # IB.3: texto de cada opción de ☰ → Button
var view_checks := {}  # IB.3: opciones de Ver → CheckBox
var animation_button: Button  # IB.3: «Animación: … ▾»
var animation_menu: PopupMenu
var examples_menu: PopupMenu  # paso F39
var show_zones := false  # IB.3: Ver › Mostrar las zonas
var symmetry_notice: Label  # IB.3: «Los lados no son iguales…» en el menú Simetría
var view_bar: Node  # ViewBar (en el almacén): sus botones mueven la cámara
var view_button: Button  # IB.6: «Vista: … ▾»
var view_menu: PopupMenu
var view_name := "Frente"
var body_only: Array[Control] = []  # IB.4: lo de la pastilla que no vale en el Taller (animación y ▶)


func _ready() -> void:
	UiHelp.install(get_tree(), (get_script() as Script).resource_path.get_base_dir())  # I5: ayuda para cada control (la de su fila o la de textos/ayuda_interfaz.csv)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark = SettingsFile.get_dark()
	theme = ThemeBuilder.build(dark)
	var background := Panel.new()  # paso IU.6c: el fondo de la ventana
	background.theme_type_variation = "Fondo"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_build_stage()
	store = Control.new()
	store.name = "Almacen"
	store.hide()
	add_child(store)
	_build_panels()
	body_actions = BodyActions.new()
	body_actions.name = "Acciones"  # IB.3: sin nada a la vista (sus controles van a la capa); guarda sus diálogos
	body_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body_actions)
	status_bar = StatusBar.new()
	store.add_child(status_bar)
	capa = CapaVista.new()
	add_child(capa)
	capa.setup(contents, store)
	capa.bar.tool_chosen.connect(select_tool)
	capa.bar.menu_chosen.connect(_open_tool_menu)
	capa.panel.tool_shown.connect(select_tool)
	capa.panel.part_shown.connect(_on_part_shown)
	capa.panel.reset_requested.connect(reset_part)
	for i in workshop_page.modes.get_buttons().size():  # IB.4: Crear › Nueva lleva a la parte del modo
		workshop_page.modes.get_buttons()[i].pressed.connect(func() -> void:
			capa.panel.show_part.call_deferred(workshop_page.MODES[i]))
	capa.menu_button.pressed.connect(func() -> void: capa.menus.open("archivo", capa.menu_button.get_global_rect()))
	workshop_page.pieces_saved.connect(func() -> void:  # D4: el apartado «Taller» de Extras, al día
		if body_view.library != null and piece_panels.has("extras"):
			piece_panels["extras"].reload_packs())
	if body_view.error == "":  # la vista ya cargó la especie (su _ready va al entrar en el árbol)
		_setup_character()
	licenses = LicensesDialog.new()
	add_child(licenses)
	if body_view.library != null:  # paso AB.13b: autor y licencia de las piezas, solo aquí
		licenses.set_packs(body_view.library)
	if editor != null and Platform.can("exportar_glb"):  # paso F11; M50
		batch_dialog = BatchDialog.new()
		add_child(batch_dialog)
		batch_dialog.setup(body_view, body_actions, zone_picker)
	commands = CommandsDialog.new()
	add_child(commands)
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
	_build_menus()
	_fill_view_pill()
	_build_info()
	_collect_sections()
	ui_scale = SettingsFile.get_ui_scale()  # paso IU.9: se aplican sin volver a guardarlos
	get_window().content_scale_factor = ui_scale
	reduce_motion = SettingsFile.get_reduce_motion()
	if body_view.camera:
		body_view.camera.instant = reduce_motion
	body_view.set_touch_zones(SettingsFile.get_touch_zones())  # paso IU.7a
	grid = SettingsFile.get_grid()  # paso IU.3
	preview_light = SettingsFile.get_preview_light()  # SL.6 (con el resplandor de SL.2)
	body_view.set_preview_light(preview_light)
	body_view.style_changed.connect(_follow_style_light)  # SH.15
	body_view.gaze_mode = SettingsFile.get_gaze()  # OV.1
	body_view.life_on = SettingsFile.get_life()  # M34
	if body_view.floor_shadow:
		body_view.floor_shadow.set_grid(grid)
	_refresh_view_checks()
	select_tool(FIRST_TOOL)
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


## El editor del personaje y todo lo que lo usa (solo si la especie cargó).
func _setup_character() -> void:
	editor = BodyEditor.new(body_view.species.sliders, body_view.values)
	editor.changed.connect(func() -> void: body_view.set_values(editor.values))
	slider_panel.zone_opened.connect(zone_picker.select)
	slider_panel.ask_sides = _on_sides_differ  # IB.3: el aviso de simetría va en el menú Simetría
	slider_panel.setup(editor)
	zone_picker.setup(slider_panel.zones, _zone_counts(), RandomRoll.free_zones(body_view.species.sliders))
	zone_picker.select(slider_panel.open_zone)
	zone_picker.zone_chosen.connect(slider_panel.open)
	var species = body_view.species  # paso PL.3: galería de plantillas
	zone_picker.gallery.setup(species.folder.path_join("presets"), species.manifest["species"], species.sliders)
	zone_picker.gallery.template_chosen.connect(editor.load_values)
	start_screen = StartScreen.new()  # paso PL.4
	add_child(start_screen)
	start_screen.setup(zone_picker.gallery, species.folder.path_join("presets/especies"))  # paso D15: especies
	start_screen.template_chosen.connect(editor.load_values)
	start_screen.recent_chosen.connect(body_actions.open_preset)
	zone_picker.gallery.random_requested.connect(randomize_body)  # paso PL.5
	zone_picker.repeat_requested.connect(repeat_roll)  # paso F6
	zone_picker.describe_requested.connect(apply_description)  # paso F24
	zone_picker.exaggerate_started.connect(_exaggerate_start)  # M41
	zone_picker.exaggerate_changed.connect(exaggerate_body)
	zone_picker.exaggerate_ended.connect(editor.end_change)
	start_screen.random_requested.connect(randomize_body)
	start_screen.species_chosen.connect(func(path: String) -> void: body_actions.open_example(path))  # paso D15
	start_screen.open_requested.connect(func() -> void: body_actions.popup_file_dialog(body_actions.open_dialog))
	body_view.zone_touched.connect(_on_zone_touched)  # paso IU.7a: va a su parte
	body_actions.setup(body_view, editor)
	finish_panel.setup(body_view, editor)  # PO.3b: los tatuajes, con Deshacer
	eyes_panel.setup(body_view, editor)  # OV.2; F63b: con Deshacer
	if studio_panel != null:  # M11
		studio_panel.setup(body_view)
	for tool_id: String in piece_panels:  # paso AB.13; M16: con Deshacer
		piece_panels[tool_id].setup(body_view, PIECE_TOOLS[tool_id], editor)
	editor.watch("piezas", func() -> Variant: return ProjectIO.undo_state(body_view), func(state: Variant) -> void:  # M16
		ProjectIO.wear_state(body_view, state)
		for panel: Node in piece_panels.values():
			panel.refresh()
		refresh_top_bar())
	body_actions.test_changed.connect(update_report)
	body_actions.test_changed.connect(_name_animation)
	body_actions.look_changed.connect(finish_panel.refresh)
	body_actions.look_changed.connect(eyes_panel.reload)  # F63
	if report_panel != null:  # M50
		report_panel.zone_chosen.connect(_on_zone_chosen)
	_fill_top()
	_start_measures()


## IB.3: elige una herramienta de panel: la barra la marca, el panel enseña sus partes (cerradas) y la vista cambia
## si hace falta (Taller: su pieza; Pose: el estudio, horneado).
func select_tool(id: String) -> void:
	var entry := Tools.by_id(id)
	if entry.is_empty() or entry["tipo"] != "panel" or not Platform.current() in entry["plataformas"]:
		return
	capa.menus.close()
	RuedaColor.close_open()
	if id != "materiales":
		editing_zone = []  # MZ.4: lo que se guarde ya no es de esa zona
	tool = id
	for panel: Node in piece_panels.values():  # IB.4: sin gizmo de «Colocar» fuera de Extras
		panel.close_place()
		panel.stop_painting()  # M61c: sin pincel de zonas en otra herramienta
	if finish_panel != null and finish_panel.tattoos != null:
		finish_panel.tattoos.stop_placing()  # D1c: sin «Colocar con clic» en otra herramienta
	capa.bar.set_active(id)
	if capa.panel.tool_id != id:
		capa.panel.show_tool(id)
		if id == "taller" and workshop_page.current_mode >= 0:  # IB.4: vuelve al modo en el que estaba
			capa.panel.show_part(workshop_page.MODES[workshop_page.current_mode])
	var taller := id == "taller"
	var studio := id == "pose" and studio_panel != null
	body_view.visible = not taller
	workshop_page.visible = taller
	for control: Control in body_only:
		control.visible = not taller
	if view_button != null:
		_name_view()
	capa.info_button.visible = not taller
	capa.file_label.visible = not taller
	capa.top_right.get_parent().visible = not taller
	if editor != null:
		for control: Control in [body_actions.bones_button, animation_button]:
			if control != null:  # M50: sin banco de pruebas
				control.visible = not taller and not studio  # M11: mueven el vivo, que en el estudio está oculto
		refresh_top_bar()
	if studio_panel != null and editor != null:  # M11: entrar hornea y posa; salir devuelve el vivo
		if studio:
			studio_panel.open()
		else:
			studio_panel.close()


## IB.3: Azar, Simetría y Ver: menús junto a su botón (no cambian la herramienta activa).
func _open_tool_menu(id: String, button: Button) -> void:
	RuedaColor.close_open()
	if id == "sim" and symmetry_notice != null:
		symmetry_notice.visible = false
	capa.menus.open(id, button.get_global_rect(), "derecha")


## IB.3: ↺ del panel: la parte vuelve a como empieza (deslizadores al neutro; ojos y acabado, a lo de serie).
func reset_part(tool_id: String, part: String) -> void:
	if editor == null:
		return
	var zones: Array = []
	for zone: String in Tools.ZONE_SECTIONS:
		if Tools.zone_part(zone) == [tool_id, part]:
			zones.append(zone)
	if not zones.is_empty():
		editor.begin_change()
		for zone: String in zones:
			if zone in slider_panel.zones:
				editor.reset_zone(zone)
		editor.end_change()
	if tool_id == "cara" and part == "Ojos":
		eyes_panel.reset()
	elif tool_id == "estilo" or (tool_id == "cuerpo" and part == "Piel"):
		finish_panel.reset()
	elif tool_id == "taller" and part == "Espada":  # IB.4: los «Restablecer» de cada modo
		workshop_page.reset_sword()
	elif tool_id == "taller" and part == "Desde imagen":
		workshop_page.reset_image()
	elif tool_id == "materiales" and part == "Editar":
		material_editor.restore()


## IB.3: la parte de una zona del cuerpo (clic en el cuerpo o «Ir a la parte» del informe).
func go_to_zone(zone: String) -> void:
	if not Tools.ZONE_SECTIONS.has(zone):
		return
	select_tool(Tools.zone_part(zone)[0])
	slider_panel.open(zone)
	capa.panel.go_to(Tools.ZONE_SECTIONS[zone])  # IB.4: la parte, con la sección de la zona abierta


func _on_zone_touched(zone: String) -> void:
	go_to_zone(zone)


func _on_zone_chosen(zone: String) -> void:
	body_actions.set_animation(0)
	body_actions.set_pose_t(false)
	go_to_zone(zone)


## IB.3: Ver › Mostrar las zonas tiñe las de la parte que se edita.
func _on_part_shown(tool_id: String, part: String) -> void:
	if tool_id == "taller" and part in workshop_page.MODES:  # IB.4: Espada o Desde imagen = su modo
		workshop_page.select_mode(workshop_page.MODES.find(part))
	if not show_zones or body_view.species == null:
		return
	var zones: Array = []
	for zone: String in Tools.ZONE_SECTIONS:
		if Tools.zone_part(zone) == [tool_id, part]:
			zones.append(zone)
	body_view.highlight_zones(zones)


func set_show_zones(on: bool) -> void:
	show_zones = on
	if on:
		_on_part_shown(capa.panel.tool_id, capa.panel.part)
	elif body_view.species != null:
		body_view.highlight_zones([])


## IB.3: arriba a la derecha, Deshacer, Rehacer y Exportar (el botón de body_actions, principal); el archivo, al día.
func _fill_top() -> void:
	undo_button = _icon_button("deshacer", "Deshacer (Ctrl+Z)", editor.undo)
	redo_button = _icon_button("rehacer", "Rehacer (Ctrl+Y)", editor.redo)
	export_button = body_actions.export_button
	if export_button != null:  # M50: Exportar, solo donde se exporta
		export_button.reparent(capa.top_right, false)
		export_button.text = "Exportar"
		export_button.icon = null
		export_button.tooltip_text = "Exportar .glb (Ctrl+E)"
		export_button.theme_type_variation = "BotonPrincipal"
	for button: Button in [body_actions.save_button, body_actions.open_button, body_actions.copy_code_button,
			body_actions.paste_code_button]:
		button.reparent(store, false)  # IB.3: sus funciones están en ☰ (los atajos, en _unhandled_key_input)
	var timer := Timer.new()
	timer.wait_time = FILE_REFRESH
	timer.timeout.connect(refresh_top_bar)
	add_child(timer)
	timer.start()
	editor.changed.connect(refresh_top_bar)  # paso IU.6b: Deshacer/Rehacer al momento, sin esperar al temporizador
	editor.extra_changed.connect(refresh_top_bar)  # F63b
	refresh_top_bar()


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




## Nombre del archivo con • si hay cambios, y Deshacer/Rehacer activos solo si se puede.
func refresh_top_bar() -> void:
	if workshop_page.visible or editor == null:
		return
	capa.set_file(body_actions.file_name(), body_actions.has_changes())
	undo_button.disabled = not editor.can_undo()
	redo_button.disabled = not editor.can_redo()


func _icon_button(icon_name: String, help: String, action: Callable) -> Button:
	var button := Button.new()
	button.icon = ThemeBuilder.icon(icon_name)
	button.theme_type_variation = "BotonFantasma"
	button.custom_minimum_size = Vector2(34, 34)
	button.tooltip_text = help
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: action.call())
	capa.top_right.add_child(button)
	return button


## IB.3: la vista ocupa toda la ventana; el Taller, en el mismo sitio (se ve uno u otro).
func _build_stage() -> void:
	stage = Control.new()
	stage.name = "Escenario"
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	body_view = BodyView.new()
	body_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(body_view)
	workshop_page = WorkshopPage.new()
	workshop_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	workshop_page.offset_left = Tokens.BORDE_VENTANA * 2 + Tokens.BARRA_ANCHO  # IB.4: entre la barra y el panel
	workshop_page.offset_top = Tokens.PANEL_ARRIBA
	workshop_page.offset_right = -(Tokens.BORDE_VENTANA * 2 + Tokens.PANEL_HERRAMIENTA)
	workshop_page.offset_bottom = -Tokens.PANEL_ARRIBA
	workshop_page.hide()
	stage.add_child(workshop_page)


## IB.3: los paneles de siempre, en el almacén; sus secciones las recoge _collect_sections.
func _build_panels() -> void:
	zone_picker = ZonePicker.new()
	zone_picker.name = "Zonas"
	store.add_child(zone_picker)
	slider_panel = SliderPanel.new()
	finish_panel = FinishPanel.new()
	eyes_panel = EyesPanel.new()  # OV.2
	for panel: Control in [slider_panel, finish_panel, eyes_panel]:
		store.add_child(panel)
	for tool_id: String in PIECE_TOOLS:
		piece_panels[tool_id] = PiecesPanel.new()
		piece_panels[tool_id].name = tool_id.capitalize()
		piece_panels[tool_id].edit_material.connect(edit_zone_material)  # MZ.4
		store.add_child(piece_panels[tool_id])
	if Platform.can("estudio"):  # M11
		studio_panel = StudioPanel.new()
		store.add_child(studio_panel)
	if Platform.can("banco_de_pruebas"):  # M50
		report_section = ReportSection.new()
		report_section.name = "InformeDeformacion"
		report_panel = report_section.panel
		store.add_child(report_section)


## IB.4: lo de dentro de cada sección (cada panel con sections() da [[clave, título, Control], …]).
func _collect_sections() -> void:
	if editor != null:
		_make_material_editor()
	var panels: Array = [slider_panel, finish_panel, eyes_panel, workshop_page, material_editor] + piece_panels.values()
	if studio_panel != null:
		panels.append(studio_panel)
	for panel: Node in panels:
		if editor != null and panel.has_method("sections"):
			for entry: Array in panel.sections():
				_add_content(entry[0], entry[2])
	if editor != null:
		for entry: Array in _main_sections():
			_add_content(entry[0], entry[2])


func _add_content(key: String, control: Control) -> void:
	if contents.has(key):
		push_error("La sección %s ya tiene contenido: cada control, en un solo sitio" % key)
		return
	contents[key] = control
	if control.get_parent() == null:
		store.add_child(control)
	elif control.get_parent() != store:
		control.reparent(store, false)


## IB.4: las secciones que salen de main.gd: la Plantilla (galería de la pestaña Género) y los Gestos (expresiones y
## vocales de body_actions.gd, en una sola lista: Gestos › Boca no tiene sección propia).
func _main_sections() -> Array:
	var found := []
	var gallery: ScrollContainer = zone_picker.gallery
	gallery.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED  # dentro del panel, que ya se desplaza
	gallery.show()  # era una página de pestañas (oculta si no era la elegida)
	found.append(["cuerpo/Global/plantilla", "Plantilla", Seccion.gather([gallery])])
	var expressions: OptionButton = body_actions.expression_list
	if expressions != null and not expressions.disabled:
		expressions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_actions.expression_weight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		found.append(["cara/Gestos/cara", "Cara", Seccion.gather([_row("Gesto", expressions),
			_row("Intensidad", body_actions.expression_weight)])])
	return found


## Una fila «nombre + control» como las de los paneles (para Seccion.gather).
func _row(text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	row.add_child(label)
	if control.get_parent() != null:
		control.reparent(row, false)
	else:
		row.add_child(control)
	return row


## IB.3: ☰, Azar, Simetría y Ver.
func _build_menus() -> void:
	capa.menus.add_menu("archivo", _archivo_menu())
	if editor == null:
		return
	capa.menus.add_menu("azar", _random_menu())
	capa.menus.add_menu("sim", _symmetry_menu())
	capa.menus.add_menu("ver", _view_menu())


func _archivo_menu() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var rows: Array = [["Nuevo…", "Ctrl+N", func() -> void: start_screen.show_screen()],
		["Abrir…", "Ctrl+O", func() -> void: body_actions.popup_file_dialog(body_actions.open_dialog)],
		["Guardar", "Ctrl+S", save],
		["Guardar como…", "", func() -> void: body_actions.popup_file_dialog(body_actions.save_dialog)],
		["Ejemplos ▸", "", _show_examples], [],
		["Copiar código", "", func() -> void: body_actions.copy_code()],
		["Pegar código", "", func() -> void: body_actions.paste_code(DisplayServer.clipboard_get())]]
	if Platform.can("exportar_glb"):  # M50
		rows.append(["Exportar en lote…", "", func() -> void: batch_dialog.popup_centered()])
	rows.append_array([[], ["Ajustes…", "", func() -> void: open_settings()],
		[THEME_ITEM, "", func() -> void: set_dark(not dark)],
		["Atajos", "F1", func() -> void: commands.popup_centered()],
		["Licencias", "", func() -> void: licenses.popup_centered_ratio(0.7)]])
	for row: Array in rows:
		if row.is_empty():
			box.add_child(MenusB.separator())
			continue
		if editor == null and row[0] in ["Nuevo…", "Abrir…", "Guardar", "Guardar como…", "Ejemplos ▸", "Copiar código",
				"Pegar código", "Exportar en lote…"]:
			continue
		var action: Callable = row[2]
		var item := MenusB.item(row[0], row[1], func() -> void:
			if row[0] != "Ejemplos ▸":
				capa.menus.close()
			action.call())
		menu_items[row[0]] = item
		if row[0] == "Exportar en lote…":
			item.name = "ExportarLote"  # M50: el nombre que busca probar_plataforma
		box.add_child(item)
	_name_theme_item()
	examples_menu = PopupMenu.new()  # paso F39
	examples_menu.index_pressed.connect(func(index: int) -> void:
		capa.menus.close()
		body_actions.open_example(examples_menu.get_item_metadata(index)))
	add_child(examples_menu)
	return box


## IB.3: «Guardar»: en su archivo si ya tiene uno; si no, pregunta dónde (como «Guardar como…»).
func save() -> void:
	if body_actions.current_path != "" and body_actions.current_path.get_extension() == "gmolde":
		body_actions.save_preset(body_actions.current_path)
	else:
		body_actions.popup_file_dialog(body_actions.save_dialog)


func _show_examples() -> void:
	_fill_examples(examples_menu)
	var item: Button = menu_items["Ejemplos ▸"]
	var rect := Rect2(item.get_screen_position(), item.size)
	examples_menu.reset_size()
	examples_menu.position = Vector2i(int(rect.end.x) + 4, int(rect.position.y))
	examples_menu.popup()


## IB.3: Azar: nueva tirada, repetir, atrevimiento, exageración, describir y fijar (los controles de zone_picker.gd).
func _random_menu() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 280
	box.add_theme_constant_override("separation", Tokens.ESPACIO[2])
	var roll_button := Button.new()
	roll_button.name = "NuevaTirada"
	roll_button.text = "Nueva tirada"
	roll_button.theme_type_variation = "BotonPrincipal"
	roll_button.tooltip_text = "Un personaje al azar desde el de ahora (sin cambiar lo fijado)"
	roll_button.pressed.connect(randomize_body)
	box.add_child(roll_button)
	zone_picker.repeat_button.reparent(box, false)
	zone_picker.boldness_slider.get_parent().reparent(box, false)
	zone_picker.exaggerate_slider.get_parent().reparent(box, false)
	var describe: Control = zone_picker.describe_edit.get_parent()
	describe.reparent(box, false)
	for button: Button in describe.find_children("*", "Button", false, false):
		button.text = "Crear"
	zone_picker.describe_notice.reparent(box, false)
	box.add_child(MenusB.title("Fijar (la tirada no las cambia)"))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", Tokens.ESPACIO[0])
	chips.add_theme_constant_override("v_separation", Tokens.ESPACIO[0])
	for part: Array in Tools.LOCK_PARTS:
		var zones: Array = part[1].filter(func(zone: String) -> bool: return zone_picker.locks.has(zone))
		if zones.is_empty():
			continue
		var chip := Button.new()
		chip.name = "Fijar" + part[0]
		chip.text = part[0]
		chip.toggle_mode = true
		chip.theme_type_variation = "Chip"
		chip.tooltip_text = "Fijar %s: la tirada no la cambia" % part[0].to_lower()
		chip.toggled.connect(func(on: bool) -> void:
			for zone: String in zones:
				zone_picker.locks[zone].button_pressed = on)
		chips.add_child(chip)
	box.add_child(chips)
	return box


## IB.3: Simetría: los interruptores de slider_panel.gd e «Igualar» (lo que preguntaba symmetry_dialog.gd).
func _symmetry_menu() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 250
	slider_panel.symmetry_box.reparent(box, false)
	slider_panel.relative_box.reparent(box, false)
	box.add_child(MenusB.separator())
	symmetry_notice = Label.new()
	symmetry_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	symmetry_notice.theme_type_variation = "Pista"
	symmetry_notice.custom_minimum_size.x = 230
	symmetry_notice.hide()
	box.add_child(symmetry_notice)
	box.add_child(MenusB.title("Si los lados no son iguales:"))
	var row := HBoxContainer.new()
	for side: Array in [["Igualar a izq.", "_l", "IgualarIzq"], ["Igualar a der.", "_r", "IgualarDer"]]:
		var button := Button.new()
		button.name = side[2]
		button.text = side[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "Copia el lado %s en el otro y activa Simetría" % ("izquierdo" if side[1] == "_l" else "derecho")
		button.pressed.connect(func() -> void:
			slider_panel.symmetry_box.set_pressed_no_signal(true)
			slider_panel._on_symmetry_chosen(side[1])
			symmetry_notice.hide())
		row.add_child(button)
	box.add_child(row)
	return box


## IB.3: al activar Simetría con los lados distintos se queda activa sin igualar (lo que hacía «Mantener» en el
## aviso) y el menú dice en qué difieren, con «Igualar a izq./der.» a mano.
func _on_sides_differ(differences: Array[Dictionary]) -> void:
	var names := PackedStringArray()
	for difference: Dictionary in differences:
		names.append(difference.get("nombre", difference.get("id", "")))
	slider_panel._on_symmetry_chosen("")
	symmetry_notice.text = "Los lados no son iguales en: %s." % ", ".join(names)
	symmetry_notice.show()


## IB.3: Ver: prenda base, límites, zonas, rejilla, elegir tocando y luz.
func _view_menu() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 220
	box.add_theme_constant_override("separation", 2)
	box.add_child(MenusB.title("Ver en la vista"))
	body_actions.garment_check.reparent(box, false)
	view_checks["Prenda base"] = body_actions.garment_check
	body_actions.limits_check.reparent(box, false)
	body_actions.limits_check.text = "Límites de giro"
	view_checks["Límites de giro"] = body_actions.limits_check
	for row: Array in [["Mostrar las zonas", "Tiñe en el cuerpo las zonas de la parte que editas", set_show_zones],
			["Rejilla en el suelo", "Cuadrícula de 1 m bajo el personaje", set_grid],
			["Elegir parte tocando el cuerpo", "Un clic en el cuerpo abre su parte; quieto, la tiñe", set_touch_zones]]:
		var check := CheckBox.new()
		check.text = row[0]
		check.tooltip_text = row[1]
		check.toggled.connect(row[2])
		box.add_child(check)
		view_checks[row[0]] = check
	box.add_child(MenusB.separator())
	var light := MenusB.item("Luz de vista previa…", "", func() -> void:
		capa.menus.close()
		open_settings("Luz"))
	box.add_child(light)
	return box


func _refresh_view_checks() -> void:
	if view_checks.is_empty():
		return
	view_checks["Rejilla en el suelo"].set_pressed_no_signal(grid)
	view_checks["Elegir parte tocando el cuerpo"].set_pressed_no_signal(body_view.touch_zones)
	view_checks["Mostrar las zonas"].set_pressed_no_signal(show_zones)


## IB.3: la pastilla de abajo: vistas (+ Cara), Espejo y Girar (la barra de vistas de body_view.gd), Animación ▾ y ▶.
func _fill_view_pill() -> void:
	var pill: HBoxContainer = capa.view_pill_box
	view_bar = body_view.find_child("BarraDeVistas", false, false)
	if view_bar == null:
		capa.view_pill.hide()
		return
	view_bar.reparent(store, false)  # IB.6: sus botones siguen (cámara, teclas); se eligen desde «Vista: … ▾»
	view_button = _pill_button("Vista", "Frente, ¾, Perfil, Espalda, Cara, Espejo y Girar (teclas 1-4, M y P)")
	view_button.pressed.connect(_show_views)
	pill.add_child(view_button)
	view_menu = PopupMenu.new()
	view_menu.hide_on_checkable_item_selection = false
	view_menu.id_pressed.connect(_on_view_chosen)
	add_child(view_menu)
	_name_view()
	if editor == null or body_actions.animation_list == null:  # M50: sin banco de pruebas
		return
	var before_animation := CapaVista.pill_separator()
	body_only.append(before_animation)
	pill.add_child(before_animation)
	animation_button = _pill_button("Animacion", "Sin animación, clips, Rango de movimiento o Más clips…")
	body_only.append(animation_button)
	animation_button.pressed.connect(_show_animations)
	pill.add_child(animation_button)
	animation_menu = PopupMenu.new()
	animation_menu.id_pressed.connect(_on_animation_chosen)
	add_child(animation_menu)
	var bones: Button = body_actions.bones_button
	bones.reparent(pill, false)
	body_only.append(bones)
	bones.text = ""
	bones.icon = ThemeBuilder.icon("reproducir")
	bones.expand_icon = true
	bones.custom_minimum_size = Vector2(BONES_SIZE, BONES_SIZE)  # IB.6: redondo y dentro de la pastilla
	bones.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bones.theme_type_variation = "BotonPastilla"
	bones.tooltip_text = "Probar huesos: pose T y la prueba de deformación"
	_name_animation()
	for control: Node in body_actions.get_children():  # lo que queda (lista de animaciones, Más clips…): al almacén
		if control is Control:
			control.reparent(store, false)
	var hint: Label = body_view.hint  # la pista de la primera vez, encima de la pastilla
	if hint != null:
		hint.offset_bottom = -Tokens.BORDE_VENTANA * 2 - 44


## IB.6: un botón de la pastilla que abre un desplegable («Vista: … ▾», «Animación: … ▾»).
func _pill_button(node_name: String, tip: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.theme_type_variation = "Pastilla"
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tip
	return button


## IB.6: Vista ▾: las vistas (en el Taller, Frente, ¾ y Perfil), Cara, y al final Espejo y Girar (casillas).
func _show_views() -> void:
	view_menu.clear()
	var taller := tool == "taller"
	for i in VIEWS.size():
		if not taller or VIEWS.values()[i] in workshop_page.VIEWS:
			view_menu.add_item(VIEWS.values()[i], i)
	if not taller:
		view_menu.add_item("Cara", VIEW_FACE)
		view_menu.add_separator()
		view_menu.add_check_item("Espejo", VIEW_MIRROR)
		view_menu.set_item_checked(-1, view_bar.mirror_button.button_pressed)
		view_menu.add_check_item("Girar", VIEW_SPIN)
		view_menu.set_item_checked(-1, view_bar.spin_button.button_pressed)
	_pop_above(view_menu, view_button)


func _on_view_chosen(id: int) -> void:
	if id < VIEWS.size():
		view_name = VIEWS.values()[id]
		if tool == "taller":
			workshop_page.show_view(view_name)
		else:
			view_bar.get_child(id).pressed.emit()
	elif id == VIEW_FACE:
		view_name = "Cara"
		body_view.look_face(FACE_ZOOM)
	elif id == VIEW_MIRROR:
		view_bar.mirror_button.button_pressed = not view_bar.mirror_button.button_pressed
		view_menu.set_item_checked(view_menu.get_item_index(id), view_bar.mirror_button.button_pressed)
	elif id == VIEW_SPIN:
		view_bar.spin_button.button_pressed = not view_bar.spin_button.button_pressed
		view_menu.set_item_checked(view_menu.get_item_index(id), view_bar.spin_button.button_pressed)
	if id < VIEW_MIRROR:
		view_menu.hide()
	_name_view()


func _name_view() -> void:
	var extras := PackedStringArray()
	if tool != "taller" and view_bar.mirror_button.button_pressed:
		extras.append("espejo")
	if tool != "taller" and view_bar.spin_button.button_pressed:
		extras.append("girando")
	view_button.text = "Vista: %s%s ▾" % [view_name, "" if extras.is_empty() else " · " + ", ".join(extras)]


## IB.3: un desplegable justo encima de su botón de la pastilla.
func _pop_above(menu: PopupMenu, button: Control) -> void:
	var rect := Rect2(button.get_screen_position(), button.size)
	menu.reset_size()
	menu.position = Vector2i(int(rect.position.x), int(rect.position.y) - menu.size.y - 6)
	menu.popup()


func _show_animations() -> void:
	var list: OptionButton = body_actions.animation_list
	animation_menu.clear()
	for i in list.item_count:
		animation_menu.add_radio_check_item(list.get_item_text(i), i)
		animation_menu.set_item_checked(i, i == list.selected)
	animation_menu.add_separator()
	animation_menu.add_item("Más clips…", list.item_count + 1)
	_pop_above(animation_menu, animation_button)


func _on_animation_chosen(id: int) -> void:
	if id < body_actions.animation_list.item_count:
		body_actions.set_animation(id)
	else:
		body_actions.clips_button.pressed.emit()
	_name_animation()


func _name_animation() -> void:
	if animation_button == null:
		return
	var list: OptionButton = body_actions.animation_list
	var current := list.get_item_text(list.selected) if list.selected > 0 else "ninguna"
	animation_button.text = "Animación: %s ▾" % current


## IB.3: abajo a la izquierda, «1,75 m · 7,2 cabezas · N triángulos · Medidas e informe ▸»; abre las medidas y el informe.
func _build_info() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 300
	box.add_theme_constant_override("separation", Tokens.ESPACIO[1])
	box.add_child(MenusB.title("Medidas"))
	status_bar.reparent(box, false)
	if report_section != null:
		box.add_child(MenusB.separator())
		box.add_child(MenusB.title("Informe de deformación"))
		var hint := Label.new()
		hint.text = "Pulsa ▶ (Probar huesos) o elige una animación. Cada aviso trae un botón «Ir a la parte»."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.theme_type_variation = "Pista"
		box.add_child(hint)
		report_section.reparent(box, false)
		status_bar.report_pressed.connect(func() -> void: report_section.set_open(true))
	status_bar.report_button.visible = report_section != null
	capa.menus.add_menu("info", box)
	capa.info_button.pressed.connect(func() -> void:
		capa.menus.open("info", capa.info_button.get_global_rect(), "arriba"))
	_name_info()


func _name_info() -> void:
	capa.set_info(status_bar.summary() + "  ·  Medidas e informe ▸")
## Paso F39: la lista del menú «Ejemplos»; sin ejemplos, una entrada desactivada.
func _fill_examples(popup: PopupMenu) -> void:
	popup.clear()
	var paths := ExampleList.list()
	for i in paths.size():
		popup.add_item(ExampleList.title(paths[i]), i)
		popup.set_item_metadata(i, paths[i])
	if paths.is_empty():
		popup.add_item("No hay ejemplos")
		popup.set_item_disabled(0, true)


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
	finish_panel.refresh_materials()  # M75: también el material propio de la piel


func _on_material_deleted(id: String, replacement: String) -> void:
	body_view.replace_material(id, replacement)
	_refresh_piece_panels()
	finish_panel.refresh_materials()  # M75: si lo llevaba la piel, piel normal


func _refresh_piece_panels() -> void:
	for panel: Control in piece_panels.values():
		panel.refresh()


## MZ.1: abre el editor de materiales. Con --editar-serie (modo responsable), guarda en materiales.json.
## IB.4: es la herramienta Materiales: va a Editar › Principal con ese material elegido.
func open_materials(id := "") -> void:
	var zone: Array = editing_zone
	material_editor.open(id)
	select_tool("materiales")
	editing_zone = zone  # select_tool lo vacía al cambiar de herramienta
	capa.panel.go_to("materiales/Editar/principal")


## IB.4: el editor de materiales, una vez (sus secciones van en la herramienta Materiales; su diálogo no se abre).
func _make_material_editor() -> void:
	materials = get_materials()
	material_editor = MaterialEditor.new()
	add_child(material_editor)
	material_editor.setup(materials, body_view.library)
	material_editor.saved.connect(_on_material_saved)  # MZ.4
	material_editor.deleted.connect(_on_material_deleted)


## MZ.1: la biblioteca de materiales: la de la vista (MZ.2: la que usan las piezas puestas).
func get_materials() -> MaterialLibrary:
	if materials == null:
		materials = body_view.materials if body_view.materials != null else MaterialLibrary.new()
		if body_view.materials == null:
			for warning: String in materials.load_all():
				push_warning(warning)
		materials.edit_builtin = "--editar-serie" in OS.get_cmdline_user_args()
	return materials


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
	_refresh_view_checks()



## Paso IU.3: rejilla en el suelo de la vista; la recuerda.
func set_grid(on: bool) -> void:
	grid = on
	SettingsFile.set_grid(on)
	if body_view.floor_shadow:
		body_view.floor_shadow.set_grid(on)
	_refresh_view_checks()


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


## SH.15: cada estilo trae la luz que le va (en su archivo: «luz.vista»). Al cambiar de estilo, si la vista llevaba la
## del de antes pasa a la del nuevo; si el usuario había elegido otra, no se toca. No se guarda: en los ajustes solo queda
## la que él elige.
func _follow_style_light(before: String, now: String) -> void:
	if PreviewLight.match_preset(preview_light) != BodyView.style_preview_light(before):
		return
	preview_light = PreviewLight.preset(BodyView.style_preview_light(now))
	body_view.set_preview_light(preview_light)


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
	_name_info()


## Paso IU.8: medidas en reposo (si se prueban los huesos o se anima, se queda la última) y presupuesto.
func refresh_measures() -> void:
	if measures != null and not body_view.pose_t and body_view.clip == "":
		var m: Dictionary = measures.measure(body_view.species.mesh, body_view.species.skeleton)
		m.merge(measures.girth(body_view.species.mesh, body_view.species.skeleton))  # paso F18: cintura y volumen
		status_bar.set_measures(m)
		_name_info()


func _start_measures() -> void:
	var mesh: MeshInstance3D = body_view.species.mesh
	measures = Measures.new(mesh, body_view.species.skeleton)
	# Los huesos que se exportan (los de deformación del manifiesto), no los de ayuda del maniquí.
	status_bar.set_budget(mesh.mesh.surface_get_array_index_len(0) / 3, body_view.species.manifest["bones"]["deform"].size())
	body_view.frame_timer.timeout.connect(refresh_measures)  # como el encuadre: al dejar quietos los deslizadores
	refresh_measures()


## Paso IU.5: zona → número de ajustes visibles (filas de la tabla; las de dos lados cuentan una).
func _zone_counts() -> Dictionary:
	var counts := {}
	for row: Dictionary in editor.rows:
		counts[row["zona"]] = counts.get(row["zona"], 0) + 1
	return counts


## Paso IU.9: abre «Ajustes» con los valores de ahora (IB.3: en una de sus páginas, si se dice).
func open_settings(page := "") -> void:
	RuedaColor.close_open()  # IB.1
	settings.refresh(dark, ui_scale, reduce_motion)
	settings.refresh_view(grid, body_view.touch_zones)
	settings.refresh_light(preview_light)
	settings.refresh_gaze(body_view.gaze_mode)
	settings.refresh_life(body_view.life_on)
	if page != "":
		settings.show_page(page)
	settings.popup_centered()


## Paso IU.1c: cambia el tema de toda la ventana y lo recuerda para la próxima vez.
func set_dark(on: bool) -> void:
	dark = on
	SettingsFile.set_dark(on)
	theme = ThemeBuilder.build(on)
	body_view.set_dark(on)  # paso IU.3: el degradado de la vista
	_name_theme_item()


## IB.3: ☰ › Tema claro/oscuro dice en su ayuda a cuál pasa.
func _name_theme_item() -> void:
	if menu_items.has(THEME_ITEM):
		menu_items[THEME_ITEM].tooltip_text = "Pasar al tema %s" % ("claro" if dark else "oscuro")


## IB.3: atajos de §4.4. Los de botones que no se ven (Guardar, Abrir, Comandos) van aquí; Ctrl+E es el de Exportar.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F1:
		commands.popup_centered()
	elif key.alt_pressed and _alt_shortcut(key):
		pass
	elif editor == null or workshop_page.visible:
		return
	elif key.is_command_or_control_pressed() and key.keycode in [KEY_N, KEY_O, KEY_S]:
		match key.keycode:
			KEY_N:
				start_screen.show_screen()
			KEY_O:
				body_actions.popup_file_dialog(body_actions.open_dialog)
			KEY_S:
				if not body_actions.save_button.disabled:
					save()
	elif event.is_action_pressed("ui_redo"):
		editor.redo()
	elif event.is_action_pressed("ui_undo"):
		editor.undo()
	else:
		return
	get_viewport().set_input_as_handled()


## IB.3: Tab pliega o despliega el panel (aquí: si no, Godot lo usa antes para pasar el foco), salvo escribiendo.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_TAB or key.ctrl_pressed or key.alt_pressed \
			or key.shift_pressed or capa == null or capa.panel.tool_id == "":
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	capa.panel.set_folded(not capa.panel.folded)
	get_viewport().set_input_as_handled()


## Alt+1…9: herramientas en su orden; Alt+R, Alt+X, Alt+V: menús. true si era uno.
func _alt_shortcut(key: InputEventKey) -> bool:
	var text := "Alt+" + OS.get_keycode_string(key.keycode)
	for entry: Dictionary in Tools.for_platform(Platform.current()):
		if entry["atajo"] == text:
			if entry["tipo"] == "panel":
				select_tool(entry["id"])
			else:
				_open_tool_menu(entry["id"], capa.bar.buttons[entry["id"]])
			return true
	return false
