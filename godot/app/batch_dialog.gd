extends ConfirmationDialog
# Paso F11: diálogo «Exportar en lote…» (el trabajo está en addons/creador/batch_export.gd).
# Cantidad (1 a 100), carpeta y semilla inicial; usa los candados y el atrevimiento de la pestaña Zonas, partiendo del
# personaje de ahora. Exporta uno tras otro con la ventana viva (BodyActions.export_in_thread), con progreso y «Cancelar
# lote». Al acabar el personaje queda como estaba (ni Deshacer ni «cambios sin guardar» se enteran).
# Uso: dialog.setup(body_view, body_actions, zone_picker); dialog.popup_centered()  (o await dialog.start_batch())

const BatchExport := preload("../addons/creador/batch_export.gd")
const SettingsFile := preload("settings_file.gd")
const DEFAULT_FOLDER := "user://exportados"  # propia: separada de user://proyectos y del autoguardado

var count_box: SpinBox
var seed_box: SpinBox
var folder_edit: LineEdit
var folder_dialog: FileDialog
var progress_bar: ProgressBar
var status: Label
var stop_button: Button
var summary := ""  # lo último que se contó (para las pruebas)
var batch: BatchExport
var view: SubViewportContainer
var actions  # BodyActions
var picker  # ZonePicker


func _init() -> void:
	title = "Exportar en lote"
	ok_button_text = "Empezar"
	get_cancel_button().text = "Cerrar"
	dialog_hide_on_ok = false
	var box := VBoxContainer.new()
	add_child(box)
	var info := Label.new()
	info.text = "Saca varios personajes al azar desde el de ahora, con los candados y el atrevimiento de Zonas.\n" \
		+ "Cada uno sale como lote_<semilla>_001.glb, 002… (no se sobrescribe nada)."
	box.add_child(info)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	count_box = _spin(grid, "Cuántos", BatchExport.MIN_COUNT, BatchExport.MAX_COUNT, 10,
		"De 1 a 100 personajes")
	seed_box = _spin(grid, "Semilla inicial", 0, 999999999, randi() % 100000,
		"El mismo lote (semilla, cantidad, candados, atrevimiento y personaje de partida) da siempre los mismos personajes")
	grid.add_child(_label("Carpeta"))
	var row := HBoxContainer.new()
	folder_edit = LineEdit.new()
	folder_edit.custom_minimum_size.x = 320
	folder_edit.tooltip_text = "Se crea si no existe"
	row.add_child(folder_edit)
	var pick := Button.new()
	pick.text = "Elegir…"
	pick.pressed.connect(func() -> void: folder_dialog.popup_centered_ratio(0.6))
	row.add_child(pick)
	grid.add_child(row)
	progress_bar = ProgressBar.new()
	progress_bar.show_percentage = false
	box.add_child(progress_bar)
	status = Label.new()
	box.add_child(status)
	stop_button = add_button("Cancelar lote", false, "stop")
	stop_button.visible = false
	custom_action.connect(func(action: StringName) -> void: if action == &"stop": batch.cancel())
	confirmed.connect(func() -> void: start_batch())
	canceled.connect(func() -> void: if batch != null: batch.cancel())  # la X con el lote en marcha


func setup(body_view: SubViewportContainer, body_actions, zone_picker) -> void:
	view = body_view
	actions = body_actions
	picker = zone_picker
	folder_dialog = FileDialog.new()
	folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	folder_dialog.dir_selected.connect(func(dir: String) -> void: folder_edit.text = dir)
	add_child(folder_dialog)
	about_to_popup.connect(_prepare)


func _prepare() -> void:
	if folder_edit.text == "":
		folder_edit.text = SettingsFile.get_folder() if SettingsFile.get_folder() != "" else default_folder()
	status.text = ""
	progress_bar.value = 0


## La carpeta de serie (user://exportados), creada si no existe, como ruta del sistema.
static func default_folder() -> String:
	DirAccess.make_dir_recursive_absolute(DEFAULT_FOLDER)
	return ProjectSettings.globalize_path(DEFAULT_FOLDER)


## Empieza el lote con lo que dice el diálogo. Devuelve el resumen de BatchExport.run.
func start_batch() -> Dictionary:
	if batch != null and batch.running or actions.export_running():
		return {}
	var base: Dictionary = view.values
	var items := BatchExport.plan(base, view.species.sliders, int(count_box.value), int(seed_box.value),
		picker.locked_zones(), picker.boldness(), folder_edit.text.strip_edges())
	progress_bar.max_value = items.size()
	progress_bar.value = 0
	get_ok_button().disabled = true
	get_cancel_button().visible = false
	stop_button.visible = true
	batch = BatchExport.new()
	batch.progress.connect(func(done: int, total: int) -> void:
		progress_bar.value = done
		status.text = "Exportando %d de %d…" % [done, total])
	var result: Dictionary = await batch.run(items, func(values: Dictionary) -> void: view.set_values(values),
		actions.export_in_thread, func() -> void: view.set_values(base))  # base: la misma referencia de antes
	get_ok_button().disabled = false
	get_cancel_button().visible = true
	stop_button.visible = false
	summary = describe(result)
	status.text = summary
	return result


## El resumen en español de un resultado de BatchExport.run.
static func describe(result: Dictionary) -> String:
	if result["error"] != "":
		return result["error"]
	var text := "Hechos: %d." % result["hechos"].size()
	if not result["saltados"].is_empty():
		text += " Saltados porque ya existían: %d." % result["saltados"].size()
	if not result["fallos"].is_empty():
		text += " Con error: %d (%s)." % [result["fallos"].size(), error_string(result["fallos"][0]["error"])]
	if result["cancelado"]:
		text += " Cancelado: los ya exportados se quedan."
	return text


func _spin(grid: GridContainer, text: String, low: int, high: int, value: int, tip: String) -> SpinBox:
	grid.add_child(_label(text))
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.value = value
	spin.rounded = true
	spin.tooltip_text = tip
	grid.add_child(spin)
	return spin


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
