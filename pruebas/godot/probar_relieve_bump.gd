extends SceneTree
# Paso D17c (ruta/pasos/D17_estilo_semirrealista.md §5.3 y §6): el relieve de M69 como relieve de verdad (relief_bump).
# Sin ventana: lo visual lo juzga el usuario.
# - Clave y uniform (0 de serie, 0–1); Semirrealista 1; anime y clásico 0; el bloque del relieve de fragment() con
#   relief_bump 0 hace lo de hoy (la normal no se toca y el oscurecido no baja).
# - relief_normal, leída del shader línea a línea y evaluada con Expression sobre un surco de prueba (una plancha que
#   mira a +Z con un surco gaussiano a lo largo de Y, en píxeles de 1 mm): sin altura, la normal no cambia; con el surco,
#   con la luz desde +X la pared de la izquierda (x < 0, mira a +X) queda más clara y la de la derecha más oscura que lo
#   plano, y al revés con la luz desde −X.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_relieve_bump.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en relief_normal de toon_soft, «abs(det) * n - grad» → «abs(det) * n + grad» → las paredes
# salen al revés y fallan las dos comprobaciones del surco.

const PIXEL := 0.001  # m por píxel de pantalla en la plancha de prueba
const GROOVE_DEPTH := 0.5  # hondura (relief_depth) en el centro del surco
const GROOVE_WIDTH := 0.006  # m
const MIN_DIFF := 0.02  # PROVISIONAL: diferencia mínima de N·L entre una pared y lo plano

var failures := 0
var steps: Array[Dictionary] = []  # relief_normal: [{"name", "expr"}] y el return al final


func _initialize() -> void:
	var addon := ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador").simplify_path()
	var code := FileAccess.get_file_as_string(addon.path_join("toon_soft.gdshader"))
	var material: GDScript = load(addon.path_join("body_material.gd"))
	var library: GDScript = load(addon.path_join("style_library.gd"))
	check("clave de BodyMaterial a 0", material.SOFT_DEFAULTS.get("relief_bump") == 0.0)
	check("uniform relief_bump 0–1, de serie 0", code.contains("uniform float relief_bump : hint_range(0.0, 1.0) = 0.0;"))
	var values := {}
	for name: String in ["anime", "clasico", "semirrealista"]:
		var style: Dictionary = library.read(name)
		values[name] = material.SOFT_DEFAULTS.merged(style["material"], true).get("relief_bump") if style["soft"] \
			else style["material"].get("relief_bump", 0.0)
	check("Semirrealista 1; anime y clásico 0", values == {"anime": 0.0, "clasico": 0.0, "semirrealista": 1.0}, str(values))
	check("con 0, la normal no se toca", code.contains("\tif (relief_bump > 0.0) {"))
	check("con 0, el oscurecido de hoy", code.contains("\t\tdepth *= 1.0 - relief_bump;"))
	var height := RegEx.create_from_string("const float RELIEF_HEIGHT = ([0-9.]+);").search(code)
	if _read_function(code) and height != null:
		_check_groove(float(height.get_string(1)))
	else:
		check("relief_normal y RELIEF_HEIGHT se leen del shader", false)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Cada línea de relief_normal, pasada a una Expression de Godot (Vector3: cross, dot, normalized).
func _read_function(code: String) -> bool:
	var found := RegEx.create_from_string("vec3 relief_normal\\(vec3 n, vec3 dpdx, vec3 dpdy, float dhx, float dhy\\) \\{\\n([\\s\\S]*?)\\n\\}").search(code)
	if found == null:
		return false
	var names := PackedStringArray(["n", "dpdx", "dpdy", "dhx", "dhy"])
	for line: String in found.get_string(1).split("\n"):
		line = line.strip_edges().trim_suffix(";")
		var parts := RegEx.create_from_string("^(?:(?:vec3|float) (\\w+) = |return )(.*)$").search(line)
		if parts == null:
			return false
		var text := _to_gd(parts.get_string(2))
		var expr := Expression.new()
		if expr.parse(text, names) != OK:
			print("ERROR: no se lee «%s» (%s)" % [text, expr.get_error_text()])
			return false
		steps.append({"name": parts.get_string(1), "expr": expr})
		if parts.get_string(1) != "":
			names.append(parts.get_string(1))
	return not steps.is_empty() and steps[-1]["name"] == ""


func _to_gd(glsl: String) -> String:
	var text := RegEx.create_from_string("cross\\((\\w+), (\\w+)\\)").sub(glsl, "$1.cross($2)", true)
	text = RegEx.create_from_string("dot\\((\\w+), (\\w+)\\)").sub(text, "$1.dot($2)", true)
	text = RegEx.create_from_string("^normalize\\((.*)\\)$").sub(text, "($1).normalized()")
	return text.replace("abs(", "absf(").replace("sign(", "signf(")


func relief_normal(n: Vector3, dpdx: Vector3, dpdy: Vector3, dhx: float, dhy: float) -> Vector3:
	var inputs := [n, dpdx, dpdy, dhx, dhy]
	var result: Variant
	for step: Dictionary in steps:
		result = step["expr"].execute(inputs, self)
		inputs.append(result)
	return result


## La altura del surco (m) en x: hacia dentro (negativa), gaussiana.
func _groove(x: float, height: float) -> float:
	return -height * GROOVE_DEPTH * exp(-x * x / (GROOVE_WIDTH * GROOVE_WIDTH))


func _check_groove(height: float) -> void:
	var n := Vector3(0, 0, 1)
	var dpdx := Vector3(PIXEL, 0, 0)
	var dpdy := Vector3(0, -PIXEL, 0)  # en pantalla, y hacia abajo
	check("sin altura, la normal no cambia", relief_normal(n, dpdx, dpdy, 0.0, 0.0).is_equal_approx(n))
	var x := -GROOVE_WIDTH / 2.0  # en la pared de la izquierda, y su espejo a la derecha
	var left := relief_normal(n, dpdx, dpdy, _groove(x + PIXEL, height) - _groove(x, height), 0.0)
	var right := relief_normal(n, dpdx, dpdy, _groove(-x + PIXEL, height) - _groove(-x, height), 0.0)
	for side: float in [1.0, -1.0]:
		var light := Vector3(side, 0, 1).normalized()
		var flat := n.dot(light)
		var near: float = (left if side > 0.0 else right).dot(light)
		var far: float = (right if side > 0.0 else left).dot(light)
		print("MEDIDA luz desde %sX: N·L plano %.4f, pared de cara %.4f, pared de espaldas %.4f" % ["+" if side > 0.0 else "−", flat, near, far])
		check("luz desde %sX: la pared que la mira, más clara; la otra, más oscura" % ["+" if side > 0.0 else "−"],
			near > flat + MIN_DIFF and far < flat - MIN_DIFF)
