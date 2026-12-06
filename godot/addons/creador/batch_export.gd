extends RefCounted
# Paso F11: exportar en lote (núcleo: no conoce la interfaz). Ficha: ruta/pasos/F11_exportar_lote.md.
# El personaje i (1 a N) usa la semilla «inicial + i» con el azar de F6 (RandomRoll), partiendo siempre del personaje de
# ahora, con sus candados y su atrevimiento. Mismo lote = mismos personajes. No sobrescribe: salta lo que ya existe.
# Uso: var batch := BatchExport.new()
#      var items := BatchExport.plan(base, sliders, 10, 500, ["Brazos"], 0.6, "/ruta/carpeta")
#      var result: Dictionary = await batch.run(items, apply, export, restore)
#   apply(values: Dictionary): pone el personaje en la vista; export(path: String) -> Error (puede ser una corrutina);
#   restore(): deja la vista como estaba (se llama siempre al final, también al cancelar o fallar).
#   result: {"hechos": [rutas], "saltados": [rutas], "fallos": [{"ruta", "error"}], "cancelado": bool, "error": String}

signal progress(done: int, total: int)  ## tras cada personaje (también los saltados)

const RandomRoll := preload("random_roll.gd")
const MIN_COUNT := 1
const MAX_COUNT := 100

var running := false
var _cancel := false


## Nombre de archivo del personaje `index` (desde 1) de un lote que empezó en `first_seed`.
static func file_name(first_seed: int, index: int) -> String:
	return "lote_%d_%03d.glb" % [first_seed, index]


## Los personajes del lote: [{"semilla", "ruta", "valores"}]. Calcula todo antes de exportar nada.
static func plan(base: Dictionary, sliders: Array, count: int, first_seed: int, locked: Array, boldness: float,
		folder: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for index in range(1, clampi(count, MIN_COUNT, MAX_COUNT) + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = first_seed + index
		items.append({"semilla": first_seed + index, "ruta": folder.path_join(file_name(first_seed, index)),
			"valores": RandomRoll.values(base, sliders, rng, locked, boldness)})
	return items


func cancel() -> void:
	_cancel = true


func run(items: Array[Dictionary], apply: Callable, export: Callable, restore: Callable) -> Dictionary:
	var result := {"hechos": [], "saltados": [], "fallos": [], "cancelado": false, "error": ""}
	if running:
		result["error"] = "Ya hay un lote en marcha"
		return result
	running = true
	_cancel = false
	if not items.is_empty():
		var folder: String = items[0]["ruta"].get_base_dir()
		if DirAccess.make_dir_recursive_absolute(folder) != OK and not DirAccess.dir_exists_absolute(folder):
			result["error"] = "No se pudo crear la carpeta %s" % folder
			items = []
	var done := 0
	for item: Dictionary in items:
		if _cancel:
			result["cancelado"] = true
			break
		var path: String = item["ruta"]
		if FileAccess.file_exists(path):
			result["saltados"].append(path)
		else:
			apply.call(item["valores"].duplicate())  # copia: la vista guarda la referencia
			var error: Error = await export.call(path)
			if error == OK:
				result["hechos"].append(path)
			else:
				result["fallos"].append({"ruta": path, "error": error})
		done += 1
		progress.emit(done, items.size())
	restore.call()
	running = false
	return result
