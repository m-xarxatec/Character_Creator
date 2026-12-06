extends SceneTree
# Paso IU.8: medidas en vivo (godot/app/measures.gd) y barra de estado (status_bar.gd) dentro de la ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_medidas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en main.refresh_measures, medir sin mirar la pose -> sentado, la altura cambia.

const HEIGHT_MM := 1.0  # diferencia con la medida exacta, en mm
const HEADS := 0.05  # diferencia con la medida exacta, en cabezas
const ROOT_SCALE := 1.15  # escala:Root=1.15 con Global › Altura a 1 (deslizadores.csv)
# Paso PL.1a: Measures.proportions().
const PROPORTION_HEADS := 0.01  # sus cabezas frente a la medida exacta
const SIDE_MM := 1.0  # mano y pie: izquierda frente a derecha en el neutro
const WAIST_AT := [0.2, 0.8]  # PROVISIONAL: la cintura va por el medio del tramo (0 cadera, 1 axila), no en la cadera
## Margen de cuerpo humano para el neutro (no es el estilo: eso son los rangos de GUIA_ESTILO.md §2, PL.1b).
const HUMAN := {"heads": [6.0, 8.5], "legs": [0.40, 0.55], "shoulders": [1.2, 2.4], "waist": [0.5, 0.95],
	"hand": [0.6, 1.0], "foot": [0.8, 1.3]}  # PROVISIONAL
## Deslizador → la medida que sube al pasarlo de 0 a 1 (head_size: la baja, la cabeza crece).
const FOLLOWS := {"leg_length": "legs", "shoulder_width": "shoulders", "waist_width": "waist", "hand_size_l": "hand",
	"foot_size_l": "foot", "head_size": "heads"}
## Paso PL.8: un niño de unos 5 años (D42) solo con deslizadores desde el cuerpo normal (sin deslizador Edad).
const CHILD := {"height": 0.0, "head_size": 0.6, "leg_length": 0.0, "arm_length": 0.0, "neck_length": 0.0,
	"torso_length": 0.0, "shoulder_width": 0.0}
const CHILD_MAX := {"height": 1.10, "heads": 5.5}  # PROVISIONAL: metros y cabezas de un niño de 5 años
# Paso F5: body_lengths.gd (envergadura, pierna, hombros).
const SPAN := [1.5, 2.1]  # metros de envergadura del neutro (mide casi como la altura)
const LEG := [0.7, 1.1]  # metros de la cadera al suelo del neutro
const SHOULDERS := [0.25, 0.5]  # metros entre articulaciones de hombro del neutro
const SPAN_CM := 3.0  # envergadura de los huesos frente a la de toda la malla horneada en pose T
const PRESETS := ["godot/datos/humana/presets/anime.json", "pruebas/fase_3/estilo/anime_femenino.json",
	"pruebas/fase_3/estilo/anime_masculino.json"]

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var MeshBaker: GDScript = load(godot_dir.path_join("addons/creador/mesh_baker.gd"))
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var mesh: MeshInstance3D = main.body_view.species.mesh
	var skeleton: Skeleton3D = main.body_view.species.skeleton
	var fast: Dictionary = main.measures.measure(mesh, skeleton)
	var exact := _exact(MeshBaker.bake(mesh, skeleton)["vertices"], main.measures.head_mask(mesh, skeleton))
	print("  MEDIDA neutro: rápida %.4f m, %.3f cabezas; exacta %.4f m, %.3f cabezas" % [fast["height"], fast["heads"],
		exact["height"], exact["heads"]])
	check("altura rápida = exacta (± %.0f mm)" % HEIGHT_MM, absf(fast["height"] - exact["height"]) * 1000.0 <= HEIGHT_MM)
	check("cabezas rápidas = exactas (± %.2f)" % HEADS, absf(fast["heads"] - exact["heads"]) <= HEADS)
	_check_proportions(main, exact)
	_check_lengths(main, fast)

	main.editor.set_value("height", 1.0)
	var tall: Dictionary = main.measures.measure(mesh, skeleton)
	check("Global › Altura a 1 multiplica la altura por %.2f (± %.0f mm)" % [ROOT_SCALE, HEIGHT_MM],
		absf(tall["height"] - fast["height"] * ROOT_SCALE) * 1000.0 <= HEIGHT_MM, "%.4f m" % tall["height"])
	main.refresh_measures()
	var text: String = main.status_bar.measures_label.text
	check("la barra dice la altura con coma y las cabezas", text.begins_with("%s m" % ("%.2f" % tall["height"]).replace(".", ","))
		and text.ends_with("cabezas"), text)
	var triangles: int = mesh.mesh.surface_get_array_index_len(0) / 3
	check("la barra dice el presupuesto: %d triángulos con punto de miles y los 56 huesos que se exportan" % triangles,
		main.status_bar.budget_label.text == "%s triángulos  ·  56 huesos" % main.status_bar.thousands(triangles),
		main.status_bar.budget_label.text)
	check("26756 se escribe «26.756»", main.status_bar.thousands(26756) == "26.756" and main.status_bar.thousands(53) == "53")

	check("sin probar, la pastilla invita a probar los huesos", main.status_bar.report_button.text == main.status_bar.IDLE)
	main.body_actions.set_pose_t(true)
	var button: Button = main.status_bar.report_button
	check("con Probar huesos, la pastilla dice el resumen con su icono", button.text.begins_with("Informe: ")
		and button.text != main.status_bar.IDLE and button.icon != null, button.text)
	check("y la altura no cambia mientras se prueba (se mide en reposo)", main.status_bar.measures_label.text == text,
		main.status_bar.measures_label.text)
	button.pressed.emit()
	check("pulsar la pastilla despliega el informe", main.report_panel.visible)
	main.body_actions.set_pose_t(false)
	var entries: Array = main.body_view.animations.entries().map(func(e: Dictionary) -> String: return e["id"])
	main.body_actions.set_animation(1 + entries.find("sentarse"))
	main.refresh_measures()
	check("sentado tampoco cambia: la altura es la de pie (en reposo)", main.status_bar.measures_label.text == text,
		main.status_bar.measures_label.text)
	main.body_actions.set_animation(0)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


## Paso PL.1a: proportions() en el neutro, cada deslizador mueve su medida y MEDIDA de los presets. Vuelve al neutro.
func _check_proportions(main: Control, exact: Dictionary) -> void:
	var Measures: GDScript = main.measures.get_script()
	var mesh: MeshInstance3D = main.body_view.species.mesh
	var skeleton: Skeleton3D = main.body_view.species.skeleton
	var neutral: Dictionary = main.editor.values.duplicate()
	var p: Dictionary = Measures.proportions(mesh, skeleton)
	_print_proportions("neutro", p)
	check("proportions: cabezas = la medida exacta (± %.2f)" % PROPORTION_HEADS,
		absf(p["heads"] - exact["heads"]) <= PROPORTION_HEADS, "%.3f" % p["heads"])
	check("mano y pie simétricos en el neutro (± %.0f mm)" % SIDE_MM, absf(p["hand_l"] - p["hand_r"]) * 1000.0 <= SIDE_MM
		and absf(p["foot_l"] - p["foot_r"]) * 1000.0 <= SIDE_MM)
	for key: String in HUMAN:
		check("%s del neutro dentro de un cuerpo humano (%.2f–%.2f)" % [key, HUMAN[key][0], HUMAN[key][1]],
			p[key] >= HUMAN[key][0] and p[key] <= HUMAN[key][1], "%.3f" % p[key])
	check("la cintura va por el medio del torso, no en la cadera ni en la axila", p["waist_at"] > WAIST_AT[0]
		and p["waist_at"] < WAIST_AT[1], "%.2f" % p["waist_at"])
	for slider: String in FOLLOWS:
		var measure: String = FOLLOWS[slider]
		main.editor.load_values(neutral)
		main.editor.set_value(slider, 0.0)
		var low: float = Measures.proportions(mesh, skeleton)[measure]
		main.editor.set_value(slider, 1.0)
		var high: float = Measures.proportions(mesh, skeleton)[measure]
		var up := slider != "head_size"
		check("%s de 0 a 1 %s %s" % [slider, "sube" if up else "baja", measure], high > low if up else high < low,
			"%.3f -> %.3f" % [low, high])
	var child := neutral.duplicate()
	child.merge(CHILD, true)
	main.editor.load_values(child)
	var kid: Dictionary = Measures.proportions(mesh, skeleton)
	print("  MEDIDA niño solo con deslizadores: %.2f m, %.2f cabezas" % [kid["height"], kid["heads"]])
	check("se puede hacer un niño de 5 años con los deslizadores (≤ %.2f m y ≤ %.1f cabezas)" % [CHILD_MAX["height"],
		CHILD_MAX["heads"]], kid["height"] <= CHILD_MAX["height"] and kid["heads"] <= CHILD_MAX["heads"])
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	for path: String in PRESETS:
		var values := neutral.duplicate()
		values.merge(JSON.parse_string(FileAccess.get_file_as_string(root_dir.path_join(path)))["valores"], true)
		main.editor.load_values(values)
		_print_proportions(path.get_file(), Measures.proportions(mesh, skeleton))
	main.editor.load_values(neutral)


## Paso F5: las tres longitudes del neutro en un rango humano, la envergadura = la de la malla entera, y cada una sigue a
## su deslizador (Altura, Brazo, Pierna, Hombros). Vuelve al neutro.
func _check_lengths(main: Control, fast: Dictionary) -> void:
	var mesh: MeshInstance3D = main.body_view.species.mesh
	var skeleton: Skeleton3D = main.body_view.species.skeleton
	var neutral: Dictionary = main.editor.values.duplicate()
	var MeshBaker: GDScript = load(ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador/mesh_baker.gd").simplify_path())
	main.body_actions.set_pose_t(true)  # el reposo del editor no es la T: se mide la malla entera con los brazos en T
	var vertices: PackedVector3Array = MeshBaker.bake(mesh, skeleton)["vertices"]
	main.body_actions.set_pose_t(false)
	var low := INF
	var high := -INF
	for v in vertices:
		low = minf(low, v.x)
		high = maxf(high, v.x)
	print("  MEDIDA neutro: envergadura %.4f m (malla entera en T %.4f), pierna %.4f m, hombros %.4f m" % [fast["span"],
		high - low, fast["leg"], fast["shoulders"]])
	check("envergadura = la de la malla entera en T (± %.0f cm)" % SPAN_CM, absf(fast["span"] - (high - low)) * 100.0 <= SPAN_CM)
	check("envergadura del neutro entre %.1f y %.1f m" % SPAN, fast["span"] >= SPAN[0] and fast["span"] <= SPAN[1])
	check("pierna del neutro entre %.1f y %.1f m" % LEG, fast["leg"] >= LEG[0] and fast["leg"] <= LEG[1])
	check("hombros del neutro entre %.2f y %.2f m" % SHOULDERS, fast["shoulders"] >= SHOULDERS[0] and fast["shoulders"] <= SHOULDERS[1])
	for pair: Array in [["height", "span"], ["arm_length", "span"], ["leg_length", "leg"], ["shoulder_width", "shoulders"]]:
		main.editor.load_values(neutral)
		main.editor.set_value(pair[0], 0.0)
		var a: float = main.measures.measure(mesh, skeleton)[pair[1]]
		main.editor.set_value(pair[0], 1.0)
		var b: float = main.measures.measure(mesh, skeleton)[pair[1]]
		check("%s de 0 a 1 sube %s" % [pair[0], pair[1]], b > a, "%.4f -> %.4f" % [a, b])
	main.editor.load_values(neutral)
	main.refresh_measures()
	var text: String = main.status_bar.lengths_label.text
	check("la barra dice envergadura, pierna y hombros en cm", text.contains("envergadura %d cm" % roundi(fast["span"] * 100.0))
		and text.contains("pierna") and text.ends_with(" cm"), text)


func _print_proportions(label: String, p: Dictionary) -> void:
	print("  MEDIDA %s: %.2f cabezas, piernas %.3f, hombros %.2f, cintura %.3f, mano %.3f, pie %.3f" % [label, p["heads"],
		p["legs"], p["shoulders"], p["waist"], p["hand"], p["foot"]])


## La medida exacta del 3.12: toda la malla horneada; barbilla = el más bajo del centro y delante de la cabeza.
func _exact(vertices: PackedVector3Array, mask: PackedByteArray) -> Dictionary:
	var top := -INF
	var bottom := INF
	var head_box := AABB()
	var first := true
	for i in vertices.size():
		top = maxf(top, vertices[i].y)
		bottom = minf(bottom, vertices[i].y)
		if mask[i]:
			head_box = AABB(vertices[i], Vector3.ZERO) if first else head_box.expand(vertices[i])
			first = false
	var chin := INF
	for i in vertices.size():
		if mask[i] and absf(vertices[i].x) < 0.1 * head_box.size.x and vertices[i].z > head_box.get_center().z:
			chin = minf(chin, vertices[i].y)
	return {"height": top - bottom, "heads": (top - bottom) / (top - chin)}


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
