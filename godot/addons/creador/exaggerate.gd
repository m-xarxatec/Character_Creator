extends RefCounted
# M41: «Exageración»: aleja (factor > 1) o acerca (factor < 1) del neutro todos los deslizadores de cuerpo a la vez
# (núcleo: no conoce la interfaz). nuevo = neutro + (base - neutro) × factor, recortado a [MIN, MAX]; con factor 1 no cambia
# nada. Siempre se calcula desde los valores `base` (los de antes de empezar a arrastrar), así que arrastrar no acumula.
# No cambian: Altura (height) y Complexión (gender), que no son «más o menos» de una forma; la zona Base (Alisado); los
# Por crear; y las zonas con candado. Cada lado se calcula solo: una pareja igual sigue igual.
# Uso: editor.load_values(Exaggerate.values(base, editor.rows, 1.5, ["Brazos"]))  # dentro de begin/end_change si arrastra

const MIN := 0.0
const MAX := 1.0
const FACTOR_MAX := 2.0
const KEEP := ["height", "gender"]
const KEEP_ZONES := ["Base"]


static func values(base: Dictionary, sliders: Array, factor: float, locked_zones: Array = []) -> Dictionary:
	var result := base.duplicate()
	factor = clampf(factor, 0.0, FACTOR_MAX)
	for row: Dictionary in sliders:
		if not moves(row) or row["zona"] in locked_zones:
			continue
		var neutral := float(row["neutro"])
		for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
			var key: String = row["id"] + side
			if base.has(key):
				result[key] = clampf(neutral + (float(base[key]) - neutral) * factor, MIN, MAX)
	return result


static func moves(row: Dictionary) -> bool:
	return row["tipo"] in ["Forma", "Proporción"] and not row["id"] in KEEP and not row["zona"] in KEEP_ZONES
