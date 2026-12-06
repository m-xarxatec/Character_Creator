class_name TextToCharacter
extends RefCounted
## Paso F24: texto a personaje sin IA (núcleo: no conoce la interfaz). Las palabras de palabras.json eligen plantillas,
## deslizadores, piezas y colores. Acciones de cada entrada: {"preset": id}, {"fijar": {id: 0–1}}, {"sumar": {id: delta}},
## {"pieza": "pack/id"}, {"color": "pelo"|"piel", "rgb": [r, g, b]}. Un intensificador («muy», «algo»…) multiplica el
## efecto de la palabra siguiente; en «fijar» aleja o acerca el valor del neutro. Las plantillas van primero (sustituyen el
## cuerpo) y luego el resto en el orden del texto. Las zonas con candado (F6) no cambian.
## Uso: var dict := TextToCharacter.load_dictionary("res://addons/creador/palabras.json", "humana")
##      var plan := TextToCharacter.interpret("Mujer muy alta con cuernos", dict)   # plan["desconocidas"]
##      var out := TextToCharacter.apply(plan, editor.values, sliders, presets, ["Brazos"])
##      editor.load_values(out["values"])   # un solo cambio de Deshacer; out["piezas"] y out["colores"] los pone quien llama

const MAX_WORDS := 3
const ACCENTS := {"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u", "ñ": "n"}


## Minúsculas, sin tildes y sin signos: solo letras, cifras y espacios sueltos.
static func normalize(text: String) -> String:
	var out := ""
	for ch: String in text.to_lower():
		ch = ACCENTS.get(ch, ch)
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else " "
	return " ".join(out.split(" ", false))


## El diccionario de una especie: {"index": frase → acciones, "intensifiers": palabra → factor, "fillers": [palabras],
## "entries": las entradas}. {} si el archivo o la especie no existen.
static func load_dictionary(path: String, species_id: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.get("especies", {}).has(species_id):
		return {}
	var index := {}
	var entries: Array = data["especies"][species_id]
	for entry: Dictionary in entries:
		for word: String in entry["palabras"]:
			index[normalize(word)] = entry["acciones"]
	return {"index": index, "intensifiers": data["intensificadores"], "fillers": data["relleno"], "entries": entries}


## Texto → {"acciones": [{"acciones": [...], "factor": f}], "desconocidas": [palabras]}. Prueba primero la frase más larga.
static func interpret(text: String, dict: Dictionary) -> Dictionary:
	var words := normalize(text).split(" ", false)
	var found: Array[Dictionary] = []
	var unknown: Array[String] = []
	var factor := 1.0
	var i := 0
	while i < words.size():
		var matched := 0
		for length: int in range(mini(MAX_WORDS, words.size() - i), 0, -1):
			if dict["index"].has(" ".join(words.slice(i, i + length))):
				matched = length
				break
		if matched > 0:
			found.append({"acciones": dict["index"][" ".join(words.slice(i, i + matched))], "factor": factor})
			factor = 1.0
			i += matched
			continue
		if dict["intensifiers"].has(words[i]):
			factor = float(dict["intensifiers"][words[i]])
		elif not words[i] in dict["fillers"] and not unknown.has(words[i]):
			unknown.append(words[i])
		i += 1
	return {"acciones": found, "desconocidas": unknown}


## Aplica el plan a los valores. presets: id → valores (la galería). locked: zonas con candado.
## Devuelve {"values", "piezas": [{"pack", "pieza"}], "colores": [{"destino", "rgb"}], "bloqueadas": [zonas]}.
static func apply(plan: Dictionary, values: Dictionary, sliders: Array, presets: Dictionary, locked: Array = []) -> Dictionary:
	var result := values.duplicate()
	var pieces: Array[Dictionary] = []
	var colors: Array[Dictionary] = []
	var steps: Array[Dictionary] = []
	for item: Dictionary in plan["acciones"]:  # primero las plantillas
		for action: Dictionary in item["acciones"]:
			if action.has("preset") and presets.has(action["preset"]):
				for key: String in presets[action["preset"]]:
					if result.has(key):
						result[key] = presets[action["preset"]][key]
			else:
				steps.append({"accion": action, "factor": item["factor"]})
	for step: Dictionary in steps:
		var action: Dictionary = step["accion"]
		var factor: float = step["factor"]
		if action.has("fijar"):
			for id: String in action["fijar"]:
				_put(result, sliders, id, float(action["fijar"][id]), factor, false)
		elif action.has("sumar"):
			for id: String in action["sumar"]:
				_put(result, sliders, id, float(action["sumar"][id]), factor, true)
		elif action.has("pieza"):
			pieces.append({"pack": action["pieza"].get_base_dir(), "pieza": action["pieza"].get_file()})
		elif action.has("color"):
			colors.append({"destino": action["color"], "rgb": action["rgb"]})
	var blocked: Array[String] = []
	for row: Dictionary in sliders:  # los candados mandan sobre todo lo anterior
		if row["zona"] in locked:
			for key: String in _keys(row):
				if result.has(key) and not is_equal_approx(float(result[key]), float(values[key])):
					result[key] = values[key]
					if not blocked.has(row["zona"]):
						blocked.append(row["zona"])
	return {"values": result, "piezas": pieces, "colores": colors, "bloqueadas": blocked}


## Errores del diccionario (vacío = todo bien): presets, deslizadores y piezas que no existen.
## piece_exists: Callable(pack, pieza) -> bool.
static func validate(dict: Dictionary, sliders: Array, preset_ids: Array, piece_exists: Callable) -> Array[String]:
	var errors: Array[String] = []
	var ids: Array[String] = []
	for row: Dictionary in sliders:
		ids.append(row["id"])
	for entry: Dictionary in dict["entries"]:
		var name: String = entry["palabras"][0]
		for action: Dictionary in entry["acciones"]:
			if action.has("preset") and not action["preset"] in preset_ids:
				errors.append("%s: plantilla «%s» no existe" % [name, action["preset"]])
			for kind: String in ["fijar", "sumar"]:
				for id: String in action.get(kind, {}):
					if not id in ids:
						errors.append("%s: deslizador «%s» no existe" % [name, id])
			if action.has("pieza") and not piece_exists.call(action["pieza"].get_base_dir(), action["pieza"].get_file()):
				errors.append("%s: pieza «%s» no existe" % [name, action["pieza"]])
			if action.has("color") and (not action["color"] in ["pelo", "piel"] or action["rgb"].size() != 3):
				errors.append("%s: color no válido" % name)
	return errors


static func _put(values: Dictionary, sliders: Array, id: String, amount: float, factor: float, relative: bool) -> void:
	for row: Dictionary in sliders:
		if row["id"] != id:
			continue
		for key: String in _keys(row):
			if not values.has(key):
				continue
			var neutral := float(row["neutro"]) if row.has("neutro") else 0.5
			var target := float(values[key]) + amount * factor if relative else neutral + (amount - neutral) * factor
			values[key] = clampf(target, 0.0, 1.0)


static func _keys(row: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
		keys.append(row["id"] + side)
	return keys
