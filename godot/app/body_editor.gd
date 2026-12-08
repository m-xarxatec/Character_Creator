extends RefCounted
# Paso 4.4: estado de edición de la pestaña Cuerpo (valores, simetría e historial para deshacer y rehacer). Sin interfaz.
# Uso:
#   var editor := BodyEditor.new(species.sliders, values)        # values: los del preset (se copian)
#   editor.changed.connect(func() -> void: body_view.set_values(editor.values))
#   editor.set_value("height", 0.7)                              # suelto: cada llamada es un cambio para Deshacer
#   editor.begin_change(); editor.set_value(…); …; editor.end_change()   # un arrastre entero = un solo cambio
#   editor.undo(); editor.redo()
# Con simetría, mover un lado pone el mismo valor en el otro (ShapeWeights.set_value del núcleo).
# Con relative (F10, y simetría), el otro lado suma lo que se movió este y conserva la diferencia.
# Deshacer deshace valores y `extra` (no la simetría) y guarda hasta MAX_HISTORY cambios.
# F63b: `extra` es más estado que entra en Deshacer sin ser un deslizador (el estilo de los ojos, eyes_panel.gd):
#   editor.set_extra(estado)   # quien lo cambia ya lo ha puesto; suelto = un cambio; entre begin/end_change, uno solo
#   editor.extra_changed.connect(…)   # deshacer o rehacer lo cambió: quien lo usa lo vuelve a poner
# M16: `watch` añade estado «vivo» (las piezas): cada foto lo lee al momento y deshacer lo vuelve a poner con `put`.
#   editor.watch("piezas", func() -> Variant: return estado, func(estado: Variant) -> void: …)

signal changed  ## los valores han cambiado: deslizador, deshacer, rehacer, igualar o restablecer
signal extra_changed  ## F63b: deshacer o rehacer cambiaron `extra`

const ShapeWeights := preload("../addons/creador/shape_weights.gd")
const MAX_HISTORY := 200
const SIDES := ["_l", "_r"]

var values: Dictionary
var symmetry := true
var relative := false  ## F10: con simetría, el otro lado conserva su diferencia en vez de copiar
var rows: Array  ## filas de deslizadores.csv
var extra := {}  ## F63b: estado que no es de deslizadores y entra en Deshacer ({} si nadie lo usa)
var live := {}  ## M16: parte → [read: Callable, put: Callable]
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _before := {}  ## estado (_snapshot) al empezar el cambio en curso ({} si no hay ninguno)


func _init(slider_rows: Array, start_values: Dictionary) -> void:
	rows = slider_rows
	values = start_values.duplicate()


func begin_change() -> void:
	if _before.is_empty():
		_before = _snapshot()


## M72: hay un cambio abierto (begin_change sin su end_change).
func is_changing() -> bool:
	return not _before.is_empty()


func end_change() -> void:
	if not _before.is_empty() and _before != _snapshot():
		_push(_before)
	_before = {}


## F63b: pone `extra` (sin avisar: quien lo cambia ya lo ha aplicado). Suelto, es un cambio para Deshacer.
func set_extra(new_extra: Dictionary) -> void:
	if new_extra == extra:
		return
	var alone := _before.is_empty()
	begin_change()
	extra = new_extra.duplicate(true)
	if alone:
		end_change()


## M16: estado que entra en Deshacer leído al momento (read) y devuelto al deshacer o rehacer (put, solo si cambió).
func watch(part: String, read: Callable, put: Callable) -> void:
	live[part] = [read, put]


## Recorta a [0, 1]. false (y nada cambia) si la clave no existe o el valor no es un número válido.
func set_value(key: String, value: float) -> bool:
	var alone := _before.is_empty()
	begin_change()
	var ok := ShapeWeights.set_value(values, key, value, symmetry, relative)
	if alone:
		end_change()
	if ok:
		changed.emit()
	return ok


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> bool:
	if _undo.is_empty():
		return false
	_redo.append(_snapshot())
	_restore(_undo.pop_back())
	return true


func redo() -> bool:
	if _redo.is_empty():
		return false
	_undo.append(_snapshot())
	_restore(_redo.pop_back())
	return true


## Pone todos los valores de golpe (abrir un preset, paso 7.0). Un solo cambio para Deshacer.
func load_values(new_values: Dictionary) -> void:
	_replace(new_values.duplicate())


## Todos los deslizadores de la zona a su neutro (columna neutro de la tabla). Un solo cambio.
func reset_zone(zone: String) -> void:
	var edited := values.duplicate()
	for row: Dictionary in rows:
		if row["zona"] == zone:
			for key: String in _keys(row):
				edited[key] = float(row["neutro"])
	_replace(edited)


## Deslizadores de dos lados con valores distintos, en el orden de la tabla: [{zona, nombre, _l, _r}].
func differing_sides() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for row: Dictionary in rows:
		var keys := _keys(row)
		if keys.size() == 2 and values[keys[0]] != values[keys[1]]:
			found.append({"zona": row["zona"], "nombre": row["nombre"], "_l": values[keys[0]], "_r": values[keys[1]]})
	return found


## Copia el lado side ("_l" o "_r") al otro en todos los deslizadores de dos lados. Un solo cambio.
func match_side(side: String) -> void:
	var other: String = SIDES[1 - SIDES.find(side)]
	var edited := values.duplicate()
	for row: Dictionary in rows:
		if _keys(row).size() == 2:
			edited[row["id"] + other] = values[row["id"] + side]
	_replace(edited)


## Claves de la fila que existen en values ([] en Por crear).
func _keys(row: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for side: String in (SIDES if row["lados"] == "2" else [""]):
		if values.has(row["id"] + side):
			keys.append(row["id"] + side)
	return keys


func _replace(edited: Dictionary) -> void:
	if edited == values:
		return
	var alone := _before.is_empty()
	begin_change()
	values = edited
	if alone:
		end_change()
	changed.emit()


func _snapshot() -> Dictionary:
	var now := {}
	for part: String in live:
		now[part] = live[part][0].call()
	return {"valores": values.duplicate(), "extra": extra.duplicate(true), "vivo": now}


func _restore(snapshot: Dictionary) -> void:
	var old_values := values
	var old_extra := extra
	values = snapshot["valores"]
	extra = snapshot["extra"]
	if values != old_values:
		changed.emit()
	if extra != old_extra:
		extra_changed.emit()
	for part: String in snapshot["vivo"]:
		if live.has(part) and snapshot["vivo"][part] != live[part][0].call():
			live[part][1].call(snapshot["vivo"][part])


func _push(snapshot: Dictionary) -> void:
	_undo.append(snapshot)
	if _undo.size() > MAX_HISTORY:
		_undo.pop_front()
	_redo.clear()
