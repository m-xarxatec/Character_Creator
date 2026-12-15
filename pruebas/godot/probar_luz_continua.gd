extends SceneTree
# Paso D17a (ruta/pasos/D17_estilo_semirrealista.md §5.1 y §6): luz continua (smooth_light) en toon_soft. Sin ventana:
# lo visual lo juzga el usuario abriendo el editor.
# - Claves de BodyMaterial (SOFT_DEFAULTS, SKIN, SKIN_START a 0) y uniform 0–1 en toon_soft y en el ojo; los dos compilan;
#   el bloque común sigue idéntico; los reemplazos de las piezas encuentran su texto.
# - La luz de light() (lit y lit_high), leída del shader y evaluada con Expression en 200 ángulos (N·L = cos θ):
#   smooth_light 0 → igual que el corte de hoy; 1 → sin escalones (paso máximo ≤ MAX_STEP) y siempre a más luz cuanto
#   más mira a la luz. Control negativo dentro de la prueba: el corte del anime da escalones (supera MAX_STEP).
# - Estilo: el campo opcional "piel" (StyleLibrary); Semirrealista con luz continua, sin banda, sin tono medio y sin
#   contorno (0 px, y el contorno no se dibuja con 0); al ponerlo en una malla, su piel; el anime sigue con 0.
# - D17a (piezas, pelo y ojos): en la vista, con el Semirrealista, las piezas puestas (y su contorno a 0 px), el pelo y
#   el blanco y el iris de los ojos llevan la luz continua del cuerpo; el deslizador «Continua» la cambia en todos; al
#   volver al anime, 0.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_luz_continua.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo (piezas): sin «_copy_light(mesh)» en _copy_line de body_view → falla «la ropa con luz continua».
# Que detecta el fallo: en smooth_lit de toon_soft y del ojo, «return mix(cut, …» → «return cut;» → «sin escalones» falla.

const ANGLES := 200
const MAX_STEP := 0.02  # PROVISIONAL: con luz continua, mayor cambio de luz entre dos ángulos seguidos (de 0 a 180°)
const CASES := [[0.05, 0.09, 0.3], [0.0, 0.5, 0.3], [-0.2, 0.02, 0.1]]  # [edge_from, softness, mid_gap]

var failures := 0
var addon: String
var body_material: GDScript
var style_library: GDScript
var smooth_light := 0.0
var lambert_expr := Expression.new()
var return_expr := Expression.new()


func _initialize() -> void:
	addon = ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador").simplify_path()
	body_material = load(addon.path_join("body_material.gd"))
	style_library = load(addon.path_join("style_library.gd"))
	var code := FileAccess.get_file_as_string(addon.path_join("toon_soft.gdshader"))
	_check_keys()
	for file: String in ["toon_soft.gdshader", "eye_layers.gdshader"]:
		_check_compiles(file)
	var eye := FileAccess.get_file_as_string(addon.path_join("eye_layers.gdshader"))
	check("el bloque común del ojo, idéntico", _common(code) != "" and _common(code) == _common(eye))
	check("las piezas encuentran su texto en light()", code.contains("smoothstep(edge_from - softness, edge_from + softness,"))
	_check_light(code)
	_check_style()
	await _check_view()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	var ok: bool = body_material.SOFT_DEFAULTS.get("smooth_light") == 0.0 and body_material.SKIN.get("smooth_light") == [0.0, 1.0]
	check("claves de BodyMaterial (de serie 0, rango 0–1)", ok and body_material.SKIN_START.get("smooth_light") == 0.0)


func _check_compiles(file: String) -> void:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(addon.path_join(file))
	var hint := ""
	for uniform: Dictionary in shader.get_shader_uniform_list():
		if uniform["name"] == "smooth_light":
			hint = uniform["hint_string"]
	check("%s: uniform smooth_light 0–1" % file, hint.begins_with("0,1") or hint.begins_with("0.0,1.0"), hint)


func _common(code: String) -> String:
	var start := code.find("// ==== Común")
	var end := code.find("// ==== Fin del común")
	return code.substr(start, end - start) if start >= 0 and end > start else ""


## La fórmula del shader: smooth_lit (sus dos líneas) y las líneas de lit y lit_high de light(), con N·L = ndl.
func _check_light(code: String) -> void:
	var body := RegEx.create_from_string("float smooth_lit\\(float cut, float x\\) \\{\\s*float half_lambert = (.*?);\\s*return (.*?);\\s*\\}").search(code)
	var lit := RegEx.create_from_string("\tfloat lit = (smooth_lit\\(.*?\\));\n").search(code)
	var high := RegEx.create_from_string("float lit_high = face_lit\\((smooth_lit\\([\\s\\S]*?mid_gap\\)), light_in_world\\)").search(code)
	if not check_found(body != null and lit != null and high != null):
		return
	lambert_expr.parse(_to_gd(body.get_string(1)), ["x"])
	return_expr.parse(_to_gd(body.get_string(2)), ["cut", "x", "half_lambert", "smooth_light"])
	var vars := PackedStringArray(["ndl", "edge_from", "softness", "mid_gap"])
	var lit_expr := Expression.new()
	var high_expr := Expression.new()
	check("lit y lit_high se leen como expresiones", lit_expr.parse(_to_gd(lit.get_string(1)), vars) == OK
		and high_expr.parse(_to_gd(high.get_string(1)), vars) == OK)
	for case: Array in CASES:
		var label := "umbral %.2f, suavidad %.2f" % [case[0], case[1]]
		smooth_light = 0.0
		var same := true
		for i in ANGLES:
			var ndl := cos(PI * i / (ANGLES - 1))
			var args := [ndl, case[0], case[1], case[2]]
			same = same and is_equal_approx(lit_expr.execute(args, self), smoothstep(case[0] - case[1], case[0] + case[1], ndl)) \
				and is_equal_approx(high_expr.execute(args, self), smoothstep(case[0] + case[2] - case[1], case[0] + case[2] + case[1], ndl))
		check("%s: con 0, el corte de hoy" % label, same)
		var anime := _steps(lit_expr, case)
		smooth_light = 1.0
		var soft := _steps(lit_expr, case)
		var soft_high := _steps(high_expr, case)
		print("MEDIDA %s: paso máximo anime %.4f, continua %.4f (alta %.4f)" % [label, anime[0], soft[0], soft_high[0]])
		check("%s: con 1, sin escalones y siempre a más luz" % label, soft[0] <= MAX_STEP and soft_high[0] <= MAX_STEP
			and soft[1] and soft_high[1])
		if case[1] < 0.2:  # control negativo: el corte del anime (suavidad pequeña) sí da escalones
			check("%s: control negativo, el corte del anime da escalones" % label, anime[0] > MAX_STEP)


func check_found(ok: bool) -> bool:
	check("smooth_lit, lit y lit_high se encuentran en el shader", ok)
	return ok


## [mayor paso entre ángulos seguidos, la luz nunca baja cuando N·L sube] de 180° (de espaldas) a 0° (de frente).
func _steps(expr: Expression, case: Array) -> Array:
	var biggest := 0.0
	var rising := true
	var previous := -1.0
	for i in ANGLES:
		var value: float = expr.execute([cos(PI * (ANGLES - 1 - i) / (ANGLES - 1)), case[0], case[1], case[2]], self)
		if previous >= 0.0:
			biggest = maxf(biggest, absf(value - previous))
			rising = rising and value >= previous - 1e-9
		previous = value
	return [biggest, rising]


## Lo llama Expression: el smooth_lit del shader, con su texto.
func smooth_lit(cut: float, x: float) -> float:
	var half_lambert: float = lambert_expr.execute([x], self)
	return return_expr.execute([cut, x, half_lambert, smooth_light], self)


func _to_gd(glsl: String) -> String:
	return glsl.replace("dot(NORMAL, LIGHT)", "ndl").replace("mix(", "lerp(").replace("\n", " ").replace("\t", "")


func _check_style() -> void:
	var semi: Dictionary = style_library.read("semirrealista")
	check("Semirrealista se lee", semi["error"] == "", semi["error"])
	if semi["error"] != "":
		return
	var skin: Dictionary = style_library.start_skin("semirrealista")
	check("Semirrealista: luz continua, sin banda ni tono medio", skin["smooth_light"] == 1.0 and skin["edge_strength"] == 0.0
		and skin["mid_strength"] == 0.0)
	check("Semirrealista: sin contorno (0 px)", semi["acabado"]["width_px"] == 0.0)
	check("anime: sin luz continua", style_library.start_skin("anime")["smooth_light"] == 0.0)
	check("'piel' rota: error", style_library._load_skin({"nada": 1}, true).has("error")
		and style_library._load_skin({"smooth_light": 2}, true).has("error") and style_library._load_skin({"smooth_light": 1}, false).has("error"))
	var outline := FileAccess.get_file_as_string(addon.path_join("outline.gdshader"))
	check("el contorno no se dibuja con 0 px", outline.contains("if (width_px <= 0.0) { discard; }"))
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	root.add_child(mesh)
	body_material.set_style(mesh, true, false, semi)
	var material := mesh.material_override as ShaderMaterial
	check("en la malla: su piel y su contorno", material.get_shader_parameter("smooth_light") == 1.0
		and material.get_shader_parameter("edge_strength") == 0.0 and body_material.get_outline_width(mesh) == 0.0)
	body_material.set_style(mesh, true, false, style_library.read("anime"))
	check("de vuelta al anime: sin luz continua", material.get_shader_parameter("smooth_light") == 0.0)


## D17a: piezas, pelo y ojos con la luz continua del cuerpo, en la vista del editor.
func _check_view() -> void:
	var main: Control = load(addon.path_join("../../app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("la vista carga sin error", view.error == "", view.error)
	if view.error != "":
		main.free()
		return
	view.set_piece("makehuman", "bob01", true)  # pelo
	view.set_piece("overscore", "os_vneck_top", true)  # ropa
	view.set_style_name("semirrealista")
	var meshes: Array = view.pieces.values()
	var clothes: Array = meshes.filter(func(m: MeshInstance3D) -> bool: return not m in view.hair.values())
	var eyes: Array = view.eyes.filter(func(m: MeshInstance3D) -> bool: return String(m.name).begins_with("ojo_"))
	check("hay piezas, pelo y ojos para la prueba", not clothes.is_empty() and not view.hair.is_empty() and eyes.size() == 2,
		"%d prendas, %d pelo, %d ojos" % [clothes.size(), view.hair.size(), eyes.size()])
	check("Semirrealista: la ropa con luz continua", _all_light(clothes, 1.0))
	check("Semirrealista: el pelo con luz continua", _all_light(view.hair.values(), 1.0))
	check("Semirrealista: el blanco y el iris de los ojos, también", _all_light(eyes, 1.0))
	check("Semirrealista: las piezas sin contorno", meshes.all(func(m: MeshInstance3D) -> bool:
		return m.material_override.get_meta("outline").get_shader_parameter("width_px") == 0.0))  # get_outline_width: solo el cuerpo
	main.finish_panel.skin_sliders["smooth_light"].value = 0.4
	check("el deslizador la cambia en piezas, pelo y ojos", _all_light(meshes + eyes, 0.4))
	view.set_style_name("anime")
	check("de vuelta al anime: 0 en todos", _all_light(meshes + eyes, 0.0))
	main.free()


## Todas las mallas y sus pasadas con shader de luz (las que tienen el uniform) llevan ese valor.
func _all_light(meshes: Array, value: float) -> bool:
	var seen := 0
	for mesh: MeshInstance3D in meshes:
		var material := mesh.material_override
		while material is ShaderMaterial:
			var shader := (material as ShaderMaterial).shader
			if shader != null and shader.code.contains("uniform float smooth_light"):
				seen += 1
				if not is_equal_approx(float((material as ShaderMaterial).get_shader_parameter("smooth_light")), value):
					return false
			material = material.next_pass
	return seen >= meshes.size()
