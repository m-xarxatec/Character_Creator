extends HBoxContainer
# TA.2b: selector de modo, visor orbital y propiedades del Taller.
# TA.3c: en Espada edita una receta de la sesión y enseña su malla real, su tamaño y sus triángulos.
# TA.4c: en Desde imagen carga un PNG, enseña su contorno y su pieza 3D y la ajusta.
# TA.5b: guarda la pieza en la biblioteca local y la reabre para seguir editándola.
# TA.5c: elimina piezas, exporta un .glb suelto y pide confirmación antes de perder cambios sin guardar.
# M57a: «Exportar» también escribe .obj (con .mtl y el dibujo en .png) si se elige ese tipo o extensión.
# D4: avisa (pieces_saved) al guardar, borrar o duplicar una pieza, para que Accesorios relea el apartado «Taller».
# Uso: la ventana principal monta la página una vez y alterna su visibilidad.

## Una regeneración correcta de la espada.
signal sword_generated
## Una regeneración correcta de la pieza de imagen.
signal image_generated
## Se ha recalculado el contorno de la imagen.
signal image_analyzed
## D4: la biblioteca del Taller cambió (guardar, borrar o duplicar).
signal pieces_saved

const OrbitCamera := preload("../orbit_camera.gd")
const Tokens := preload("../tema/tokens.gd")
const SettingsFile := preload("../settings_file.gd")
const Recipe := preload("../../addons/creador/taller_assets/asset_recipe.gd")
const ZoneMap := preload("../../addons/creador/taller_assets/zone_map.gd")
const SwordGenerator := preload("../../addons/creador/taller_assets/sword_generator.gd")
const ImageSource := preload("../../addons/creador/taller_assets/image_source.gd")
const ImageMask := preload("../../addons/creador/taller_assets/image_mask.gd")
const SilhouetteMesh := preload("../../addons/creador/taller_assets/silhouette_mesh.gd")
const AssetStore := preload("../../addons/creador/taller_assets/asset_store.gd")
const WorkshopAutosave := preload("../../addons/creador/taller_assets/workshop_autosave.gd")  # F47
const SwordPanel := preload("sword_panel.gd")
const Presets := preload("../../addons/creador/taller_assets/sword_presets.gd")
const ImagePanel := preload("image_panel.gd")
const LibraryPanel := preload("library_panel.gd")
const SaveAssetDialog := preload("save_asset_dialog.gd")
const AssetThumbnail := preload("asset_thumbnail.gd")
const ObjExport := preload("../../addons/creador/taller_assets/obj_export.gd")  # M57a
const Seccion := preload("../seccion_plegable.gd")  # IB.4
const Platform := preload("../platform.gd")  # M50: sin exportar_glb no hay «Exportar» ni su diálogo
const MODES := ["Espada", "Desde imagen"]
const SWORD := 0
const IMAGE := 1
const CONTOUR_DELAY := 0.15  # segundos desde el último cambio de un ajuste del contorno
const PROPERTIES := ["Largo, ancho y grosor de la hoja", "Imagen de origen y espesor de extrusión"]
const VIEWS := {"Frente": Vector2(0, 0), "Perfil": Vector2(90, 0), "¾": Vector2(45, 10)}  # giro e inclinación, en grados
const PENDING_SWORD := "Equipar llegará en un próximo paso."
const PENDING_IMAGE := "La pieza se actualiza sola. Equipar llegará en un próximo paso."
const AUTOSAVE_FAILED := "No se pudo escribir la copia automática de las piezas del Taller. Guarda las piezas a mano."
const RECOVER_FAILED := "No se pudo recuperar la copia automática del Taller: está dañada."
const PENDING_NO_SOURCE := "Para guardar esta pieza, elige otra vez su imagen."
const OVERLAY_ALPHA := 0.45  # M57b

var modes := ButtonGroup.new()
var title := Label.new()
var view_title := Label.new()
var properties := Label.new()
var pending := Label.new()
var info := Label.new()
var diagnosis := Label.new()
var actions := GridContainer.new()
var generate_button: Button
var view_buttons := {}  # nombre de la vista → Button
var view := SubViewportContainer.new()
var overlay_button := Button.new()  # M57b: imagen de origen encima del visor
var overlay := TextureRect.new()
var camera := OrbitCamera.new()
var sample := MeshInstance3D.new()
var placeholder := BoxMesh.new()
var sword_panel := SwordPanel.new()
var sword_recipe := {}
var sword_mesh: ArrayMesh  # la última malla válida
var sword_problem := ""
var image_panel := ImagePanel.new()
var image_dialog := FileDialog.new()
var contour_timer := Timer.new()
var image_values := {}  # parametros y colores de los controles
var image_options := {}  # ajustes del contorno (su guardado en la receta llega con TA.5)
var image_source := {}  # lo último cargado, aunque todavía no haya dado una pieza
var image_contour := PackedVector2Array()  # el de la última pieza válida
var image_origin := {}  # archivo y sha256 de la última pieza válida
var image_recipe := {}  # la receta de la última pieza válida
var image_mesh: ArrayMesh  # la última pieza válida
var image_problem := ""
var image_contour_options := {}  # los ajustes que dieron image_contour
var image_origin_path := ""  # dónde leer la imagen de la última pieza válida
var store := AssetStore.new()
var library_panel := LibraryPanel.new()
var save_dialog := SaveAssetDialog.new()
var save_button: Button
var export_button: Button
var export_dialog: FileDialog  # M50: solo donde se exporta
var discard_dialog := ConfirmationDialog.new()
var saved_states := {SWORD: {}, IMAGE: {}}  # modo → lo último guardado, abierto o el estado inicial
var library_modes := {}  # id → modo de la receta, para saber qué cambios perdería abrirla
var _discard_action := Callable()
var open_pieces := {SWORD: {}, IMAGE: {}}  # modo → la pieza de la biblioteca que se está editando
var last_author := ""
var library_loaded := false
var _saving := false
var current_mode := -1
var autosaved_text := ""  # F47: el texto de la última copia automática
var _autosaved_png_sha := ""  # F47: la imagen que ya está en la copia (se escribe solo cuando cambia)


func _ready() -> void:
	_build_selector()
	_build_viewer()
	_build_details()
	_build_image_tools()
	_build_library_tools()
	sword_panel.edited.connect(_on_sword_edited)
	sword_panel.reset_requested.connect(reset_sword)
	sword_panel.preset_chosen.connect(apply_preset)
	reset_sword()
	reset_image()
	_mark_saved(SWORD)
	_mark_saved(IMAGE)
	select_mode(SWORD)


## IB.4: [[clave, título, caja], …] de Taller de piezas (diseno/maqueta_v3.md §3.2): Crear (los modos), Espada y
## Desde imagen (sus paneles, partidos por sus subtítulos) y Biblioteca (la lista y las acciones). La página se queda
## con el visor, a toda la ventana.
func sections() -> Array:
	var found := []
	var selector: Control = library_panel.get_parent()
	var details: Control = sword_panel.get_parent()
	found.append(["taller/Crear/nueva", "", Seccion.gather(modes.get_buttons())])
	var sword := Seccion.split(sword_panel.get_child(0), "taller/Espada/modelo", {"Hoja": "taller/Espada/hoja",
		"Proporciones": "taller/Espada/proporcion", "Forma": "taller/Espada/forma", "Colores": "taller/Espada/colores"})
	var image := Seccion.split(image_panel.get_child(0), "taller/Desde imagen/imagen", {"Tamaño": "taller/Desde imagen/forma",
		"Contorno": "taller/Desde imagen/forma", "Color": "taller/Desde imagen/color"})
	for boxes: Dictionary in [sword, image]:
		for key: String in boxes:
			found.append([key, "", boxes[key]])
	found.append(["taller/Biblioteca/guardadas", "", Seccion.gather([library_panel])])
	found.append(["taller/Biblioteca/pieza", "", Seccion.gather([actions, pending, details.get_child(details.get_child_count() - 1)])])
	for column: Control in [selector, details]:
		column.get_parent().hide()
	view_title.hide()  # la pastilla de abajo hace de vistas y el panel dice dónde se está
	for button: Control in view_buttons.values():
		button.hide()
	sword_panel.show()
	image_panel.show()
	return found


func select_mode(index: int) -> void:
	modes.get_buttons()[index].button_pressed = true
	if index == current_mode:
		return
	current_mode = index
	var is_sword := index == SWORD
	var is_image := index == IMAGE
	title.text = MODES[index]
	properties.text = PROPERTIES[index]
	properties.visible = not is_sword
	sword_panel.visible = is_sword
	image_panel.visible = is_image
	_refresh_overlay()
	generate_button.disabled = not is_sword
	_refresh_piece()
	library_panel.select_piece(open_pieces.get(index, {}).get("id", ""))
	_fit_view()


## Genera la receta actual. Si falla, el visor conserva la última malla válida y se muestra el motivo.
func generate_sword() -> void:
	var result: Dictionary = SwordGenerator.generate(sword_recipe)
	sword_problem = "" if result.error == "" else "No se pudo generar: " + result.error
	if result.error == "":
		sword_mesh = result.malla
	_refresh_piece()
	if result.error == "":
		sword_generated.emit()


## Carga un PNG y saca su pieza. Si falla, se ve el motivo y sigue la última pieza válida.
func load_image_file(path: String) -> bool:
	var loaded: Dictionary = ImageSource.load_png(path)
	if loaded.error != "":
		_fail_image("No se pudo cargar la imagen: " + loaded.error)
		return false
	image_source = loaded
	image_source.ruta = path
	image_panel.show_source(loaded.imagen, path.get_file())
	image_panel.set_contour_enabled(true)
	_refresh_overlay()
	var done := analyze_image()
	if done and current_mode == IMAGE:
		_fit_view()
	return done


## Recalcula el contorno de la imagen cargada con los ajustes actuales y rehace la pieza.
func analyze_image() -> bool:
	contour_timer.stop()
	if image_source.is_empty():
		return false
	var analysis: Dictionary = ImageMask.analyze(image_source.imagen, image_options)
	image_panel.show_contour(analysis.get("contorno", PackedVector2Array()), analysis.get("tamano", Vector2i.ONE))
	image_panel.show_notes(analysis.get("avisos", PackedStringArray()))
	image_panel.show_background(analysis.get("fondo", ""))
	image_analyzed.emit()
	if analysis.error != "":
		_fail_image("No se pudo sacar el contorno: " + analysis.error)
		return false
	image_problem = ""
	if not _build_image_piece(analysis.contorno, {"archivo": image_source.archivo, "sha256": image_source.sha256}):
		return false
	image_contour_options = image_options.duplicate()
	image_origin_path = image_source.ruta
	_refresh_piece()
	return true


## Vuelve a las medidas, los ajustes y el color iniciales, sin perder la imagen.
func reset_image() -> void:
	contour_timer.stop()
	image_values = Recipe.DEFAULTS["extrusion_imagen"].duplicate(true)
	image_values.simetria = {"x": false, "y": false}
	image_values.dibujo = {"textura": false}
	image_values.pieza = {"pivote": "base"}  # M57c
	image_values.zonas = []  # M56b
	image_options = ImageMask.DEFAULTS.duplicate()
	image_panel.show_values(image_values, image_options)
	if not image_source.is_empty():
		analyze_image()
	elif not image_contour.is_empty():  # pieza reabierta sin su imagen: su contorno guardado sigue valiendo
		_build_image_piece(image_contour, image_origin)


func choose_image() -> void:
	var folder := SettingsFile.get_folder()
	if folder != "":
		image_dialog.current_dir = folder
	image_dialog.popup_centered_ratio(0.6)


## Relee la biblioteca. La primera vez se hace al entrar en el Taller, para no retrasar el arranque.
func refresh_library() -> void:
	library_loaded = true
	var listed: Dictionary = store.list()
	library_modes.clear()
	for card: Dictionary in listed.piezas:
		library_modes[card.id] = card.modo
	library_panel.show_pieces(listed.piezas, listed.avisos, open_pieces.get(current_mode, {}).get("id", ""))


## Abre el diálogo de guardar con los datos de la pieza actual.
func request_save() -> void:
	if not contour_timer.is_stopped():
		analyze_image()
	if not _can_save():
		return
	var opened: Dictionary = open_pieces[current_mode]
	var new_image: bool = current_mode == IMAGE and image_origin.sha256 != opened.get("sha256", "")
	save_dialog.open_for({"nombre": opened.get("nombre", ""), "autor": opened.get("autor", last_author),
		"licencia": opened.get("licencia", "propia"), "reabierta": not opened.is_empty(), "pide_derechos": new_image})


## Guarda la pieza del modo actual. Devuelve {error, id} o {error}.
func save_piece(piece_name: String, author: String, license: String, as_new := false) -> Dictionary:
	if _saving or not _can_save():
		return {"error": "Ahora no se puede guardar esta pieza."}
	var mode := current_mode
	var entry := _save_entry(mode, piece_name, author, license, as_new)
	var state := _state(mode).duplicate(true)  # lo que se guarda, aunque se edite mientras sale la miniatura
	_saving = true
	entry.miniatura = await AssetThumbnail.render(self, entry.malla)
	var result: Dictionary = store.save(entry)
	_saving = false
	if result.error == "":
		saved_states[mode] = state
		_after_save(mode, result.id, entry)
	return result


## TA.5c: un clic en la biblioteca. Si el modo de esa pieza tiene cambios sin guardar, pregunta antes de perderlos.
func request_open(id: String) -> void:
	var mode := SWORD if library_modes.get(id, "") == AssetStore.SWORD_MODE else IMAGE
	if _has_changes(mode):
		_ask_discard("Hay cambios sin guardar en %s. Si abres otra pieza, se pierden." % MODES[mode], "Abrir sin guardar",
			open_piece.bind(id))
	else:
		open_piece(id)


## TA.5c: hay algo editado en el Taller que no está en la biblioteca.
func has_changes() -> bool:
	return _has_changes(SWORD) or _has_changes(IMAGE)


## TA.5c: al cerrar el programa con cambios en el Taller; action sigue con el cierre si se confirma.
func confirm_close(action: Callable) -> void:
	_ask_discard("Hay piezas del Taller sin guardar. Si sales ahora, se pierden.", "Salir sin guardar", action)


## F47: copia automática de las piezas con cambios sin guardar. Devuelve true si escribió.
## Sin cambios no escribe; si ya había escrito antes y ahora no hay cambios (se guardó o se descartó), borra la copia.
func autosave(folder: String) -> bool:
	if not has_changes():
		if autosaved_text != "":
			WorkshopAutosave.clear(folder)
			autosaved_text = ""
			_autosaved_png_sha = ""
		return false
	var sword: Dictionary = sword_recipe.duplicate(true) if _has_changes(SWORD) else {}
	var image := {}
	if _has_changes(IMAGE) and not image_contour.is_empty():
		image = {"valores": image_values.duplicate(true), "ajustes": image_options.duplicate(), "contorno": image_contour,
			"origen": image_origin.duplicate()}
	var text: String = WorkshopAutosave.encode(sword, image)
	if text == autosaved_text or (sword.is_empty() and image.is_empty()):
		return false
	var png := PackedByteArray()
	if not image.is_empty() and image_origin.get("sha256", "") != _autosaved_png_sha and FileAccess.file_exists(image_origin_path):
		png = FileAccess.get_file_as_bytes(image_origin_path)
	if WorkshopAutosave.save(folder, text, png) != OK:
		pending.text = AUTOSAVE_FAILED
		return false
	autosaved_text = text
	if not image.is_empty() and (not png.is_empty() or image_origin.get("sha256", "") == _autosaved_png_sha):
		_autosaved_png_sha = image_origin.sha256
	return true


## F47: deja en el Taller lo de la copia como piezas sin guardar y sin ruta (no toca la biblioteca). Devuelve true si recuperó algo.
func recover_autosave(folder: String) -> bool:
	var found: Dictionary = WorkshopAutosave.pending(folder)
	var mode := -1
	if found.has("espada"):
		var normalized: Dictionary = Recipe.normalize(found.espada)
		if normalized.error == "":
			sword_recipe = normalized.receta
			sword_panel.show_recipe(sword_recipe)
			generate_sword()
			open_pieces[SWORD] = {}
			mode = SWORD
	if found.has("imagen"):
		_restore_image(found.imagen, found.ruta_png)
		open_pieces[IMAGE] = {}
		mode = IMAGE
	if mode >= 0:
		library_panel.select_piece("")
		select_mode(mode)
		_refresh_piece()
		_fit_view()
	elif not found.is_empty():
		pending.text = RECOVER_FAILED
	return mode >= 0


func _restore_image(data: Dictionary, png_path: String) -> void:
	contour_timer.stop()
	image_values = {"parametros": data.valores.parametros.duplicate(), "colores": data.valores.colores.duplicate(),
		"simetria": data.valores.get("simetria", {"x": false, "y": false}).duplicate(),
		"dibujo": data.valores.get("dibujo", {"textura": false}).duplicate(),
		"pieza": data.valores.get("pieza", {"pivote": "base"}).duplicate(), "zonas": data.valores.get("zonas", []).duplicate(true)}
	image_options = ImageMask.DEFAULTS.duplicate().merged(data.ajustes, true)
	image_contour_options = image_options.duplicate()
	image_problem = ""
	image_panel.show_values(image_values, image_options)
	image_source = {}
	image_origin_path = ""
	var loaded: Dictionary = ImageSource.load_png(png_path) if png_path != "" else {"error": "sin imagen"}
	if loaded.error == "" and loaded.sha256 == data.origen.sha256:
		image_source = loaded
		image_source.archivo = data.origen.archivo
		image_source.ruta = png_path
		image_origin_path = png_path
		image_panel.show_source(loaded.imagen, data.origen.archivo.get_file())
		image_panel.show_contour(data.contorno, loaded.imagen.get_size())
	else:
		image_panel.show_missing_source(data.origen.archivo.get_file())
	image_panel.set_contour_enabled(not image_source.is_empty())
	_refresh_overlay()
	_autosaved_png_sha = data.origen.sha256 if not image_source.is_empty() else ""
	_build_image_piece(data.contorno, data.origen)


## TA.5c: borra una pieza ya confirmada. Lo que hay en pantalla se queda; Guardar la crearía de nuevo.
func delete_piece(id: String) -> String:
	var problem: String = store.remove(id)
	if problem != "":
		library_panel.show_notes(PackedStringArray([problem]))
		return problem
	for mode: int in open_pieces:
		if open_pieces[mode].get("id", "") == id:
			open_pieces[mode] = {}
	refresh_library()
	_refresh_piece()
	pieces_saved.emit()
	return ""


## F42: guarda una copia de una pieza de la biblioteca. No cambia lo que hay en pantalla. Devuelve {error, id} o {error}.
func duplicate_piece(id: String) -> Dictionary:
	var result: Dictionary = store.duplicate_piece(id)
	if result.error != "":
		library_panel.show_notes(PackedStringArray([result.error]))
		return result
	refresh_library()
	pieces_saved.emit()
	library_panel.select_piece(result.id)
	library_panel.show_notes(PackedStringArray(["Copia guardada: «%s»." % result.nombre]))
	return result


## TA.5c: abre el diálogo para exportar la pieza actual como .glb (o .obj, M57a).
func request_export() -> void:
	if export_dialog == null or _export_mesh() == null:  # M50: sin exportar_glb no hay diálogo
		return
	var folder := SettingsFile.get_folder()
	if folder != "":
		export_dialog.current_dir = folder
	var piece_name: String = open_pieces.get(current_mode, {}).get("nombre", MODES[current_mode])
	export_dialog.current_file = piece_name.validate_filename() + ".glb"
	export_dialog.popup_centered_ratio(0.6)


## TA.5c: escribe la pieza actual en un .glb (o .obj, M57a) independiente. No cambia la biblioteca. Devuelve "" o el motivo.
func export_piece(path: String) -> String:
	var mesh := _export_mesh()
	var problem := "No hay pieza que exportar."
	if mesh != null and path.get_extension().to_lower() == "obj":
		problem = ObjExport.write(mesh, path, PackedStringArray([store.packs_folder, store.temp_folder]))
	elif mesh != null:
		problem = store.export_glb(mesh, path)
	pending.text = "Exportada: " + path.get_file() if problem == "" else "No se pudo exportar: " + problem
	return problem


## Reabre una pieza de la biblioteca en su modo. Si no se puede, avisa y no cambia lo que hay en pantalla.
func open_piece(id: String) -> bool:
	var opened: Dictionary = store.open(id)
	if opened.error != "":
		library_panel.show_notes(PackedStringArray([opened.error]))
		return false
	var mode := SWORD if opened.receta.modo == AssetStore.SWORD_MODE else IMAGE
	if mode == SWORD:
		_show_opened_sword(opened)
	else:
		_show_opened_image(opened)
	open_pieces[mode] = {"id": id, "nombre": opened.nombre, "autor": opened.receta.autor, "licencia": opened.receta.licencia,
		"sha256": opened.receta.fuente.sha256 if mode == IMAGE else ""}
	_mark_saved(mode)
	select_mode(mode)
	_refresh_piece()
	_fit_view()
	library_panel.select_piece(id)
	library_panel.show_notes(opened.avisos)
	return true


## Vuelve a las medidas y los colores iniciales con una sola regeneración.
func reset_sword() -> void:
	sword_recipe = _new_sword_recipe()
	sword_panel.show_recipe(sword_recipe)
	generate_sword()


## F14: carga las medidas de una espada tipo (los colores se conservan) y se puede seguir editando.
func apply_preset(id: String) -> void:
	sword_recipe.parametros = Recipe.normalize(_new_sword_recipe().merged({"parametros": Presets.params(id)}, true)).receta.parametros
	sword_panel.show_recipe(sword_recipe)
	generate_sword()


## Vista rápida: orienta la cámara y vuelve a encuadrar la pieza entera.
func show_view(view_name: String) -> void:
	camera.yaw = VIEWS[view_name].x
	camera.pitch = VIEWS[view_name].y
	_fit_view()


func _on_sword_edited(group: String, key: String, value: Variant) -> void:
	if group == "receta":  # M57c y M57d: el valor de siempre no se escribe y la versión es la más baja que vale
		if value == {"lados": Recipe.DEFAULT_SIDES, "pivote": "mango"}[key]:
			sword_recipe.erase(key)
		else:
			sword_recipe[key] = value
		sword_recipe.version = Recipe.lowest_version(sword_recipe)
	else:
		sword_recipe[group][key] = value
	generate_sword()


## Medidas y color rehacen la pieza al momento; los ajustes del contorno esperan a que dejes de moverlos.
func _on_image_edited(group: String, key: String, value: Variant) -> void:
	if group == "contorno":
		image_options[key] = value
		contour_timer.start(CONTOUR_DELAY)
		return
	if group == "zonas":
		_edit_zones(key, value)
	else:
		image_values[group][key] = value
	if group == "dibujo" and value and not image_values.zonas.is_empty():  # M56b: textura y zonas no van juntas
		image_values.zonas = []
		image_panel.show_values(image_values, image_options)
	if not image_contour.is_empty():
		_build_image_piece(image_contour, image_origin)


## M56b: «cantidad» propone como muestras los colores dominantes del dibujo; un número de zona cambia su color.
func _edit_zones(key: Variant, value: Variant) -> void:
	if key is int:
		image_values.zonas[key].color = value
		return
	var zones := []
	if value >= 2 and image_source.has("imagen") and not image_contour.is_empty():
		for sample in ZoneMap.suggest(image_source.imagen, image_contour, value):
			zones.append({"muestra": sample, "color": sample})
	image_values.zonas = zones if zones.size() >= 2 else []
	if not image_values.zonas.is_empty():
		image_values.dibujo.textura = false
	image_panel.show_values(image_values, image_options)


func _build_image_piece(contour: PackedVector2Array, origin: Dictionary) -> bool:
	# El autor y la licencia definitivos llegan al guardar en la biblioteca (TA.5).
	var data := {"formato": Recipe.FORMAT, "version": 1, "id": "imagen", "modo": "extrusion_imagen", "autor": "Taller",
		"licencia": "propia", "fuente": origin, "parametros": image_values.parametros, "colores": image_values.colores}
	if image_values.get("simetria", {}).values().has(true):  # sin reflejo, la receta queda como antes
		data.simetria = image_values.simetria.duplicate()
	if image_values.get("dibujo", {}).get("textura", false):  # M56a: sin textura, la receta sigue en la versión 1
		data.version = 2
		data.textura = true
	if image_values.get("pieza", {}).get("pivote", "base") != "base":  # M57c
		data.pivote = image_values.pieza.pivote
	if not image_values.get("zonas", []).is_empty():  # M56b
		data.zonas = image_values.zonas.duplicate(true)
	data.version = Recipe.lowest_version(data)
	var result: Dictionary = SilhouetteMesh.generate(data, contour, image_source.get("imagen"))
	if result.error != "":
		_fail_image("No se pudo crear la pieza: " + result.error)
		return false
	image_recipe = Recipe.normalize(data).receta
	image_contour = contour
	image_origin = origin.duplicate()
	image_mesh = result.malla
	_refresh_piece()
	image_generated.emit()
	return true


func _fail_image(message: String) -> void:
	image_problem = message
	_refresh_piece()


func _on_image_chosen(path: String) -> void:
	SettingsFile.set_folder(path.get_base_dir())
	load_image_file(path)


## Lo que cuenta como cambio: medidas, colores, ajustes del contorno, contorno e imagen.
func _state(mode: int) -> Dictionary:
	if mode == SWORD:
		return {"parametros": sword_recipe.parametros, "colores": sword_recipe.colores,
			"pivote": sword_recipe.get("pivote", "mango"), "lados": sword_recipe.get("lados", Recipe.DEFAULT_SIDES)}
	return {"valores": image_values, "ajustes": image_options, "contorno": image_contour, "imagen": image_origin.get("sha256", "")}


func _mark_saved(mode: int) -> void:
	saved_states[mode] = _state(mode).duplicate(true)


func _has_changes(mode: int) -> bool:
	return _state(mode) != saved_states[mode]


func _ask_discard(text: String, button: String, action: Callable) -> void:
	discard_dialog.dialog_text = text
	discard_dialog.ok_button_text = button
	_discard_action = action
	discard_dialog.popup_centered()


func _on_discard_confirmed() -> void:
	var action := _discard_action
	_discard_action = Callable()
	if action.is_valid():
		action.call()


## Cancelar deja la lista marcando la pieza que se edita, no la del clic.
func _on_discard_canceled() -> void:
	_discard_action = Callable()
	library_panel.select_piece(open_pieces.get(current_mode, {}).get("id", ""))


## Se exporta lo que se ve: la espada sin errores o la última pieza válida de la imagen.
func _export_mesh() -> ArrayMesh:
	if current_mode == SWORD:
		return sword_mesh if sword_problem == "" else null
	return image_mesh if current_mode == IMAGE else null


func _on_export_chosen(path: String) -> void:
	SettingsFile.set_folder(path.get_base_dir())
	export_piece(path)


func _can_save() -> bool:
	if current_mode == SWORD:
		return sword_mesh != null and sword_problem == ""
	return current_mode == IMAGE and image_mesh != null and image_origin_path != "" and FileAccess.file_exists(image_origin_path)


## Una foto de la pieza válida: lo que se edite después no entra en este guardado.
func _save_entry(mode: int, piece_name: String, author: String, license: String, as_new: bool) -> Dictionary:
	var recipe: Dictionary = (sword_recipe if mode == SWORD else image_recipe).duplicate(true)
	recipe.autor = author
	recipe.licencia = license
	var entry := {"nombre": piece_name, "receta": recipe, "malla": sword_mesh if mode == SWORD else image_mesh, "miniatura": null}
	if not as_new and not open_pieces[mode].is_empty():
		entry.reemplaza = open_pieces[mode].id
	if mode == IMAGE:
		entry.contorno = image_contour
		entry.ajustes = image_contour_options.duplicate()
		entry.fuente_bytes = FileAccess.get_file_as_bytes(image_origin_path)
	return entry


func _after_save(mode: int, id: String, entry: Dictionary) -> void:
	last_author = entry.receta.autor
	open_pieces[mode] = {"id": id, "nombre": entry.nombre, "autor": entry.receta.autor, "licencia": entry.receta.licencia,
		"sha256": entry.receta.fuente.sha256 if mode == IMAGE else ""}
	if mode == IMAGE:  # desde ahora la copia de la biblioteca vale aunque se borre el PNG original
		image_origin_path = store.packs_folder.path_join(id).path_join(entry.receta.fuente.archivo)
		if image_source.get("sha256", "") == entry.receta.fuente.sha256:
			image_source.ruta = image_origin_path
	refresh_library()
	_refresh_piece()
	pieces_saved.emit()


func _on_save_requested(piece_name: String, author: String, license: String, as_new: bool) -> void:
	var result: Dictionary = await save_piece(piece_name, author, license, as_new)
	if result.error == "":
		save_dialog.hide()
	else:
		save_dialog.show_error(result.error)


func _show_opened_sword(opened: Dictionary) -> void:
	sword_recipe = opened.receta.duplicate(true)
	sword_panel.show_recipe(sword_recipe)
	generate_sword()


## Enseña la pieza guardada tal cual: su contorno es el guardado, aunque la imagen ya no esté.
func _show_opened_image(opened: Dictionary) -> void:
	contour_timer.stop()
	var recipe: Dictionary = opened.receta.duplicate(true)
	image_values = {"parametros": recipe.parametros.duplicate(), "colores": recipe.colores.duplicate(),
		"simetria": recipe.get("simetria", {"x": false, "y": false}).duplicate(),
		"dibujo": {"textura": recipe.get("textura", false)}, "pieza": {"pivote": recipe.get("pivote", "base")},
		"zonas": recipe.get("zonas", []).duplicate(true)}
	image_options = opened.ajustes.duplicate()
	image_contour_options = opened.ajustes.duplicate()
	image_contour = opened.contorno
	image_origin = recipe.fuente.duplicate()
	image_recipe = recipe
	image_mesh = opened.malla
	image_problem = ""
	image_panel.show_values(image_values, image_options)
	var file_name: String = image_origin.archivo.get_file()
	if opened.imagen == null:
		image_source = {}
		image_origin_path = ""
		image_panel.show_missing_source(file_name)
		image_panel.show_notes(PackedStringArray())
	else:
		image_origin_path = store.packs_folder.path_join(opened.id).path_join(image_origin.archivo)
		image_source = {"error": "", "imagen": opened.imagen, "archivo": image_origin.archivo, "sha256": image_origin.sha256,
			"ruta": image_origin_path}
		image_panel.show_source(opened.imagen, file_name)
		var analysis: Dictionary = ImageMask.analyze(opened.imagen, image_options)
		image_panel.show_contour(opened.contorno, analysis.get("tamano", Vector2i.ONE))
		image_panel.show_notes(analysis.get("avisos", PackedStringArray()))
		image_panel.show_background(analysis.get("fondo", ""))
	image_panel.set_contour_enabled(opened.imagen != null)
	_refresh_overlay()


## Enseña la pieza y el estado del modo actual; cada modo guarda los suyos.
func _refresh_piece() -> void:
	var mesh: ArrayMesh = sword_mesh if current_mode == SWORD else (image_mesh if current_mode == IMAGE else null)
	var problem: String = sword_problem if current_mode == SWORD else (image_problem if current_mode == IMAGE else "")
	sample.mesh = mesh if mesh != null else placeholder
	info.text = _describe(mesh) if mesh != null else ""
	info.visible = mesh != null
	diagnosis.text = problem
	diagnosis.visible = problem != ""
	_paint_diagnosis()
	save_button.disabled = not _can_save()
	if export_button != null:  # M50
		export_button.disabled = _export_mesh() == null
	pending.text = _pending_text()
	view_title.text = "Vista de muestra" if mesh == null else ("Vista de la espada" if current_mode == SWORD else "Vista de la pieza")


func _pending_text() -> String:
	if current_mode == SWORD:
		return PENDING_SWORD
	return PENDING_NO_SOURCE if image_mesh != null and not _can_save() else PENDING_IMAGE


## En Desde imagen el motivo sale con el color de aviso del tema (claro u oscuro).
func _paint_diagnosis() -> void:
	if current_mode == IMAGE:
		diagnosis.add_theme_color_override("font_color", get_theme_color("font_color", "NivelAviso"))
	else:
		diagnosis.remove_theme_color_override("font_color")


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_paint_diagnosis()


func _new_sword_recipe() -> Dictionary:
	# El autor y la licencia definitivos llegan al guardar en la biblioteca (TA.5).
	return Recipe.normalize({"formato": Recipe.FORMAT, "version": 1, "id": "espada", "modo": "espada_parametrica",
		"autor": "Taller", "licencia": "propia"}).receta


func _describe(mesh: ArrayMesh) -> String:
	var size := mesh.get_aabb().size
	return "%d triángulos · Tamaño real: %s × %s × %s m (ancho × alto × fondo)" % [mesh.get_faces().size() / 3,
		_meters(size.x), _meters(size.y), _meters(size.z)]


func _meters(value: float) -> String:
	return ("%.3f" % value).replace(".", ",")


func _build_selector() -> void:
	var selector := _column(Tokens.PANEL_IZQUIERDO)
	_label(selector, "Crear un asset", "TituloZona")
	for i in MODES.size():
		var button := Button.new()
		button.text = MODES[i]
		button.toggle_mode = true
		button.button_group = modes
		button.pressed.connect(select_mode.bind(i))
		selector.add_child(button)
	selector.add_child(HSeparator.new())
	selector.add_child(library_panel)


## M57b: el botón solo sale en «Desde imagen» con imagen; la imagen se ve si está pulsado.
func _refresh_overlay() -> void:
	var image: Image = image_source.get("imagen")
	overlay_button.visible = current_mode == IMAGE and image != null
	overlay.visible = overlay_button.visible and overlay_button.button_pressed
	if overlay.visible and (overlay.texture == null or overlay.get_meta("origen", "") != image_source.get("sha256", "")):
		overlay.texture = ImageTexture.create_from_image(image)
		overlay.set_meta("origen", image_source.get("sha256", ""))


func _build_viewer() -> void:
	var center := _column(0)
	var head := HBoxContainer.new()
	center.add_child(head)
	view_title.theme_type_variation = "TituloZona"
	view_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(view_title)
	overlay_button.text = "Imagen"
	overlay_button.theme_type_variation = "Chip"
	overlay_button.toggle_mode = true
	overlay_button.tooltip_text = "Poner la imagen de origen, semitransparente, encima del visor para compararla con la pieza"
	overlay_button.toggled.connect(func(_on: bool) -> void: _refresh_overlay())
	overlay_button.hide()
	head.add_child(overlay_button)
	for view_name: String in VIEWS:
		var button := Button.new()
		button.text = view_name
		button.theme_type_variation = "Chip"
		button.tooltip_text = "Ver de " + view_name.to_lower() if view_name != "¾" else "Ver en tres cuartos"
		button.pressed.connect(show_view.bind(view_name))
		head.add_child(button)
		view_buttons[view_name] = button
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(view)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	view.add_child(viewport)
	placeholder.size = Vector3(0.45, 1.0, 0.28)
	viewport.add_child(sample)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	viewport.add_child(light)
	camera.yaw = 25.0
	camera.instant = true
	viewport.add_child(camera)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.modulate.a = OVERLAY_ALPHA
	overlay.hide()
	view.add_child(overlay)
	view.resized.connect(_frame)
	info.theme_type_variation = "Pista"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.add_child(info)
	diagnosis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diagnosis.hide()
	center.add_child(diagnosis)
	_label(center, "Arrastra para girar · Rueda para acercar o alejar", "Pista")


func _build_details() -> void:
	var details := _column(Tokens.PANEL_DERECHO)
	title.theme_type_variation = "TituloZona"
	details.add_child(title)
	properties.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(properties)
	details.add_child(sword_panel)
	details.add_child(image_panel)
	details.add_child(HSeparator.new())
	actions.columns = 2  # en dos columnas: a 1280 × 720 deja más alto a los controles
	details.add_child(actions)
	var captions := ["Generar", "Guardar", "Equipar"] + (["Exportar"] if Platform.can("exportar_glb") else [])  # M50
	for caption in captions:
		var button := Button.new()
		button.text = caption
		button.disabled = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
	generate_button = actions.get_child(0)
	generate_button.pressed.connect(generate_sword)
	save_button = actions.get_child(1)
	if actions.get_child_count() > 3:
		export_button = actions.get_child(3)
		export_button.name = "ExportarPieza"
	pending.theme_type_variation = "Pista"
	pending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(pending)
	_label(details, "Las piezas creadas se equipan desde Ropa o Accesorios.", "Pista")


func _build_image_tools() -> void:
	image_panel.edited.connect(_on_image_edited)
	image_panel.choose_requested.connect(choose_image)
	image_panel.reset_requested.connect(reset_image)
	contour_timer.one_shot = true
	contour_timer.timeout.connect(analyze_image)
	add_child(contour_timer)
	image_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	image_dialog.access = FileDialog.ACCESS_FILESYSTEM
	image_dialog.filters = PackedStringArray(["*.png ; Imagen PNG"])
	image_dialog.file_selected.connect(_on_image_chosen)
	add_child(image_dialog)


func _build_library_tools() -> void:
	library_panel.piece_chosen.connect(request_open)
	library_panel.delete_confirmed.connect(delete_piece)
	library_panel.duplicate_requested.connect(duplicate_piece)
	save_button.pressed.connect(request_save)
	save_dialog.save_requested.connect(_on_save_requested)
	add_child(save_dialog)
	if export_button != null:  # M50
		_add_export_dialog()
	discard_dialog.title = "Cambios sin guardar"
	discard_dialog.cancel_button_text = "Cancelar"
	discard_dialog.confirmed.connect(_on_discard_confirmed)
	discard_dialog.canceled.connect(_on_discard_canceled)
	add_child(discard_dialog)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _add_export_dialog() -> void:
	export_dialog = FileDialog.new()
	export_button.pressed.connect(request_export)
	export_dialog.title = "Exportar la pieza"
	export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	export_dialog.filters = PackedStringArray(["*.glb ; Modelo glTF binario", "*.obj ; Modelo OBJ"])
	export_dialog.file_selected.connect(_on_export_chosen)
	add_child(export_dialog)


func _on_visibility_changed() -> void:
	if is_visible_in_tree() and not library_loaded:
		refresh_library()


## Encuadre completo: al entrar en un modo y con las vistas rápidas. Editar no lo llama: conserva giro y zoom.
func _fit_view() -> void:
	camera.zoom = 1.0
	camera.recenter()
	_frame()


func _frame() -> void:
	if view.size.x > 0 and view.size.y > 0:
		camera.frame(sample.get_aabb(), view.size.aspect())


func _column(width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Tarjeta"
	panel.custom_minimum_size.x = width
	if width == 0:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column


func _label(column: VBoxContainer, caption: String, variation: String) -> void:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
