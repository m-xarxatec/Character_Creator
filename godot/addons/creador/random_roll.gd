extends RefCounted
# Paso F6: el azar del cuerpo, con candados por zona, atrevimiento y tirada repetible (núcleo: no conoce la interfaz).
# Cada deslizador Forma o Proporción del cuerpo (igual en los dos lados) se acerca a un valor entre LOW y HIGH según el
# atrevimiento (0 = se queda como está, 1 = llega al valor del azar). Las zonas con candado, la cara, Complexión, Cabeza ›
# Tamaño y los Por crear no cambian. El azar de cada deslizador sale siempre en el mismo orden, así un candado no mueve
# el resultado de los demás. Cada deslizador se queda siempre dentro de [MIN, MAX].
# Uso: var roll := RandomRoll.new(); editor.load_values(roll.throw(editor.values, sliders, ["Brazos"], 0.5))
#      editor.load_values(roll.repeat(sliders))  # la misma tirada desde los valores de antes

const LOW := 0.2
const HIGH := 0.8
const MIN := 0.0
const MAX := 1.0
const KEEP_ZONES := ["Cara", "Ojos", "Nariz", "Boca", "Mandíbula", "Orejas", "Base"]  # paso 9.2b: toda la cara
const KEEP := ["gender", "head_size"]

var seed_used := 0  # semilla de la última tirada
var before := {}  # valores desde los que se tiró
var locked: Array = []
var boldness := 1.0


## Zonas que el azar puede cambiar, en el orden de la tabla.
static func free_zones(sliders: Array) -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in sliders:
		if _rolls(row) and not found.has(row["zona"]):
			found.append(row["zona"])
	return found


## Calcula una tirada con el rng dado (sin guardar nada).
static func values(current: Dictionary, sliders: Array, rng: RandomNumberGenerator, locked_zones: Array = [],
		bold: float = 1.0) -> Dictionary:
	var result := current.duplicate()
	bold = clampf(bold, 0.0, 1.0)
	for row: Dictionary in sliders:
		if not _rolls(row):
			continue
		var target := rng.randf_range(LOW, HIGH)  # siempre se saca, haya candado o no
		if row["zona"] in locked_zones:
			continue
		for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
			var key: String = row["id"] + side
			if current.has(key):
				result[key] = clampf(float(current[key]) * (1.0 - bold) + target * bold, MIN, MAX)
	return result


## Tirada nueva con una semilla al azar; se guarda para repetirla.
func throw(current: Dictionary, sliders: Array, locked_zones: Array, bold: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return throw_seeded(current, sliders, locked_zones, bold, rng.seed)


func throw_seeded(current: Dictionary, sliders: Array, locked_zones: Array, bold: float, new_seed: int) -> Dictionary:
	seed_used = new_seed
	before = current.duplicate()
	locked = locked_zones.duplicate()
	boldness = bold
	return repeat(sliders)


## La última tirada otra vez (misma semilla, candados y atrevimiento, desde los mismos valores de antes).
func repeat(sliders: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_used
	return values(before, sliders, rng, locked, boldness)


func has_roll() -> bool:
	return not before.is_empty()


static func _rolls(row: Dictionary) -> bool:
	return row["tipo"] in ["Forma", "Proporción"] and not row["zona"] in KEEP_ZONES and not row["id"] in KEEP
