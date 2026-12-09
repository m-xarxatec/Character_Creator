extends RefCounted
# Paso P.5c: ajustes del programa que sobreviven al cerrarlo, en user://ajustes.cfg (vale en Linux, Windows, Android y
# dentro del build, donde res:// es de solo lectura): la última carpeta de los diálogos (P.5c), el tema (IU.1c), el
# tamaño de la interfaz y «Reducir animaciones» (IU.9), si ya se vio la pista de la vista (IU.10a) la rejilla (IU.3) y
# «Elegir zona tocando el cuerpo» (IU.7a) y las piezas ocultas de la biblioteca (13.3g).
# Un archivo roto o que falta da los valores por defecto.
# Uso:
#   SettingsFile.set_folder(path.get_base_dir())
#   var folder := SettingsFile.get_folder()   # "" si no hay o ya no existe
#   var dark := SettingsFile.get_dark()       # true si no hay ajuste (D34: oscuro por defecto)
#   var scale := SettingsFile.get_ui_scale()  # uno de SCALES; sin ajuste, el más cercano al de la pantalla
#   var reduce := SettingsFile.get_reduce_motion()  # false si no hay ajuste
#   var seen := SettingsFile.get_hint_seen()  # false si no hay ajuste
#   var grid := SettingsFile.get_grid()       # false si no hay ajuste
#   var touch := SettingsFile.get_touch_zones()  # false si no hay ajuste (apagado por defecto)
#   var light := SettingsFile.get_preview_light()  # SL.6: «estudio» si no hay ajuste
#   var gaze := SettingsFile.get_gaze()  # OV.1: "camara" si no hay ajuste
#   SettingsFile.hide_piece("base/halo"); var keys := SettingsFile.get_hidden_pieces(); SettingsFile.restore_pieces()

const PreviewLight := preload("preview_light.gd")  # SL.6
const PATH := "user://ajustes.cfg"
const GLOW_START := 0.5  # SL.2: provisional, por revisar
const RECENT_MAX := 8  # paso PL.4: presets en «Recientes»
const SCALES := [0.9, 1.0, 1.1, 1.25, 1.5]  # paso IU.9: lista fija (con un deslizador la ventana cambiaría al arrastrar)


static func get_folder() -> String:
	var folder: String = str(_read("archivos", "carpeta", ""))
	return folder if folder != "" and DirAccess.dir_exists_absolute(folder) else ""


static func set_folder(folder: String) -> void:
	_write("archivos", "carpeta", folder)


static func get_dark() -> bool:
	return _read_bool("oscuro", true)


static func set_dark(dark: bool) -> void:
	_write("interfaz", "oscuro", dark)


## Paso IU.9: el tamaño de SCALES más cercano al guardado; si no hay o no es un número, al de la pantalla.
static func get_ui_scale() -> float:
	var value: Variant = _read("interfaz", "tamano", null)
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		value = DisplayServer.screen_get_scale()
	return nearest_scale(float(value))


static func set_ui_scale(scale: float) -> void:
	_write("interfaz", "tamano", nearest_scale(scale))


static func nearest_scale(scale: float) -> float:
	var best: float = SCALES[0]
	for candidate: float in SCALES:
		if absf(candidate - scale) < absf(best - scale):
			best = candidate
	return best


static func get_reduce_motion() -> bool:
	return _read_bool("reducir_animaciones", false)


static func set_reduce_motion(on: bool) -> void:
	_write("interfaz", "reducir_animaciones", on)


## Paso IU.10a: la pista sobre la vista solo sale hasta el primer giro.
static func get_hint_seen() -> bool:
	return _read_bool("pista_vista", false)


static func set_hint_seen(seen: bool) -> void:
	_write("interfaz", "pista_vista", seen)


## Paso SL.2: resplandor de la vista (0–1). Por defecto GLOW_START en PC y apagado con el renderizador Mobile (Android).
static func get_glow() -> float:
	var fallback := 0.0 if RenderingServer.get_current_rendering_method() == "mobile" else GLOW_START
	var value: Variant = _read("vista", "resplandor", fallback)
	return clampf(value, 0.0, 1.0) if typeof(value) in [TYPE_FLOAT, TYPE_INT] else fallback


static func set_glow(strength: float) -> void:
	_write("vista", "resplandor", clampf(strength, 0.0, 1.0))


## Paso OV.1: a dónde miran los ojos en la vista: "camara" (por defecto), "raton" o "frente".
static func get_gaze() -> String:
	var value: Variant = _read("vista", "mirada", "camara")
	return value if value in ["camara", "raton", "frente"] else "camara"


static func set_gaze(mode: String) -> void:
	_write("vista", "mirada", mode)


## M34: parpadeo y micro-movimientos de ojos en la vista (encendido por defecto).
static func get_life() -> bool:
	return _read("vista", "ojos_con_vida", true) != false


static func set_life(on: bool) -> void:
	_write("vista", "ojos_con_vida", on)


## Paso SL.6: la iluminación de vista previa (PreviewLight.clean): sin guardar, «estudio» con el resplandor de get_glow.
static func get_preview_light() -> Dictionary:
	return PreviewLight.clean(_read("vista", "luz", null), get_glow())


static func set_preview_light(values: Dictionary) -> void:
	_write("vista", "luz", PreviewLight.clean(values))
	set_glow(values["resplandor"])


static func get_grid() -> bool:
	return _read_bool("rejilla", false)


static func set_grid(on: bool) -> void:
	_write("interfaz", "rejilla", on)


static func get_touch_zones() -> bool:
	return _read_bool("tocar_zonas", false)


static func set_touch_zones(on: bool) -> void:
	_write("interfaz", "tocar_zonas", on)


## Paso PL.4: abrir «Nuevo personaje» al arrancar (por defecto, sí).
static func get_start_screen() -> bool:
	return _read_bool("pantalla_inicio", true)


static func set_start_screen(on: bool) -> void:
	_write("interfaz", "pantalla_inicio", on)


## Paso PL.4: los últimos presets abiertos o guardados, el más nuevo primero; solo los que aún existen (RECENT_MAX).
static func get_recent() -> PackedStringArray:
	var value: Variant = _read("archivos", "recientes", PackedStringArray())
	var found := PackedStringArray()
	if typeof(value) in [TYPE_PACKED_STRING_ARRAY, TYPE_ARRAY]:
		for path: Variant in value:
			if typeof(path) == TYPE_STRING and FileAccess.file_exists(path) and not found.has(path):
				found.append(path)
	return found.slice(0, RECENT_MAX)


static func add_recent(path: String) -> void:
	var recent := PackedStringArray([path])
	for old: String in get_recent():
		if old != path:
			recent.append(old)
	_write("archivos", "recientes", recent.slice(0, RECENT_MAX))


## Paso 13.3g: las piezas ocultas, como "pack/pieza"; lo que no sea texto se ignora.
static func get_hidden_pieces() -> PackedStringArray:
	var value: Variant = _read("piezas", "ocultas", PackedStringArray())
	var found := PackedStringArray()
	if typeof(value) in [TYPE_PACKED_STRING_ARRAY, TYPE_ARRAY]:
		for key: Variant in value:
			if typeof(key) == TYPE_STRING and not found.has(key):
				found.append(key)
	return found


static func hide_piece(key: String) -> void:
	var keys := get_hidden_pieces()
	if not keys.has(key):
		keys.append(key)
		_write("piezas", "ocultas", keys)


static func restore_pieces() -> void:
	_write("piezas", "ocultas", PackedStringArray())


## Un ajuste de [interfaz] que debe ser bool; si no lo es (archivo roto o a mano), el valor por defecto.
static func _read_bool(key: String, fallback: bool) -> bool:
	var value: Variant = _read("interfaz", key, fallback)
	return value if typeof(value) == TYPE_BOOL else fallback


static func _read(section: String, key: String, fallback: Variant) -> Variant:
	var config := ConfigFile.new()
	if config.load(PATH) != OK or not config.has_section_key(section, key):  # get_value con null por defecto da error
		return fallback
	return config.get_value(section, key, fallback)


static func _write(section: String, key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(PATH)  # si no existe, se empieza vacío
	config.set_value(section, key, value)
	config.save(PATH)
