extends SceneTree
# Paso F6: aleatorio con candados (random_roll.gd, núcleo). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_aleatorio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Detecta el fallo: en RandomRoll.values, quitar el `continue` del candado -> la zona fijada cambia.

const SEEDS := 20  # tiradas por comprobación
const BOLD_MIN := 0.001  # cambio medio mínimo (en la escala 0–1) a atrevimiento 1

var failures := 0
var roll_class: GDScript
var sliders: Array


func check(label: String, ok: bool, extra := "") -> void:
	print(("ok    " if ok else "FALLO ") + label + ("" if ok or extra == "" else " -> " + extra))
	if not ok:
		failures += 1


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	roll_class = load(root_dir.path_join("godot/addons/creador/random_roll.gd"))
	var species = load(root_dir.path_join("godot/addons/creador/species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	sliders = species.sliders
	var start := _neutral()
	_check_locks(start)
	_check_seed(start)
	_check_boldness(start)
	_check_limits()
	_check_repeat(start)
	species.scene.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _neutral() -> Dictionary:
	var values := {}
	for row: Dictionary in sliders:
		for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
			values[row["id"] + side] = float(row["neutro"])
	return values


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## Claves cambiadas entre dos diccionarios.
func _changed(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(k: String) -> bool: return a[k] != b[k])


func _zone_of(key: String) -> String:
	for row: Dictionary in sliders:
		if key == row["id"] or key == row["id"] + "_l" or key == row["id"] + "_r":
			return row["zona"]
	return ""


func _check_locks(start: Dictionary) -> void:
	var free: Array = roll_class.free_zones(sliders)
	check("hay zonas libres para el azar (más de una) y la cara no está", free.size() > 1 and not "Cara" in free, str(free))
	var locked := [free[0], free[1]]
	var leaked := []
	var moved_other := 0
	for i in SEEDS:
		var out: Dictionary = roll_class.values(start, sliders, _rng(i), locked, 1.0)
		for key: String in _changed(start, out):
			if _zone_of(key) in locked:
				leaked.append(key)
			else:
				moved_other += 1
	check("zonas con candado (%s) no cambian en %d tiradas" % [locked, SEEDS], leaked.is_empty(), str(leaked.slice(0, 5)))
	check("las demás zonas sí cambian", moved_other > 0)
	var all_locked: Dictionary = roll_class.values(start, sliders, _rng(1), free, 1.0)
	check("con todo fijado no cambia nada", all_locked == start)
	var free_roll: Dictionary = roll_class.values(start, sliders, _rng(3), [], 1.0)
	var part: Dictionary = roll_class.values(start, sliders, _rng(3), [free[0]], 1.0)
	var same_rest := true
	for key: String in free_roll:
		if _zone_of(key) != free[0] and free_roll[key] != part[key]:
			same_rest = false
	check("fijar una zona no mueve el resultado de las otras", same_rest)


func _check_seed(start: Dictionary) -> void:
	var a: Dictionary = roll_class.values(start, sliders, _rng(7), ["Brazos"], 0.6)
	var b: Dictionary = roll_class.values(start, sliders, _rng(7), ["Brazos"], 0.6)
	var c: Dictionary = roll_class.values(start, sliders, _rng(8), ["Brazos"], 0.6)
	check("misma semilla, candados y atrevimiento dan lo mismo", a == b)
	check("otra semilla da otro resultado", a != c)


func _mean_change(start: Dictionary, bold: float) -> float:
	var total := 0.0
	var count := 0
	for i in SEEDS:
		var out: Dictionary = roll_class.values(start, sliders, _rng(i), [], bold)
		for key: String in start:
			total += absf(out[key] - start[key])
			count += 1
	return total / count


func _check_boldness(start: Dictionary) -> void:
	var zero: Dictionary = roll_class.values(start, sliders, _rng(2), [], 0.0)
	check("atrevimiento 0 no cambia nada", zero == start)
	var low := _mean_change(start, 0.3)
	var high := _mean_change(start, 1.0)
	print("MEDIDA cambio medio por deslizador: atrevimiento 0,3 = %.4f; 1,0 = %.4f" % [low, high])
	check("atrevimiento alto cambia más que bajo", high > low and low > 0.0)
	check("a atrevimiento 1 el cambio medio supera el mínimo", high > BOLD_MIN)


func _check_limits() -> void:
	var worst := {"0": 0.0, "1": 1.0}  # partir de los extremos: la mezcla no se sale de [MIN, MAX]
	var out_of_range := []
	for edge: String in worst:
		var start := _neutral()
		for key: String in start:
			start[key] = worst[edge]
		for i in SEEDS:
			for bold: float in [0.0, 0.5, 1.0, 5.0, -2.0]:
				var out: Dictionary = roll_class.values(start, sliders, _rng(i), [], bold)
				for key: String in out:
					if out[key] < roll_class.MIN or out[key] > roll_class.MAX:
						out_of_range.append(key)
	check("ningún deslizador sale de [0, 1] (ni con atrevimiento fuera de rango)", out_of_range.is_empty(), str(out_of_range.slice(0, 5)))


func _check_repeat(start: Dictionary) -> void:
	var roll = roll_class.new()
	check("sin tirada no hay nada que repetir", not roll.has_roll())
	var first: Dictionary = roll.throw(start, sliders, ["Piernas"], 0.7)
	var again: Dictionary = roll.repeat(sliders)
	check("repetir da la misma tirada", roll.has_roll() and first == again and first != start)
	var forced = roll_class.new()
	var x: Dictionary = forced.throw_seeded(start, sliders, ["Piernas"], 0.7, 99)
	var y: Dictionary = roll_class.new().throw_seeded(start, sliders, ["Piernas"], 0.7, 99)
	check("la semilla guardada reproduce la tirada en otra instancia", x == y and forced.seed_used == 99)
