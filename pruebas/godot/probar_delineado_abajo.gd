extends SceneTree
# M42 (ruta/pasos/M42_delineado_abajo_rabillo.md): delineado de abajo y rabillo, en las tiras del ojo (EyeMesh) y en su
# dibujo (eye_line.gdshader y su copia de CPU, EyeTexture._line_column, la del .glb).
# - De serie, la tira de abajo y la de arriba conservan sus vértices de antes (con filas nuevas por fuera) y el dibujo
#   es el de antes: mismas columnas que la fórmula de antes y nada en las filas nuevas.
# - «Delineado de abajo» engorda la línea de abajo (y cabe en sus filas); el rabillo más largo cabe en las filas de arriba.
# - El rabillo, en la malla: su punta sale hacia fuera de la cara, se aleja con el largo y sube con la subida; los dos
#   ojos, simétricos; las barras llegan a las 4 líneas y
#   Deshacer las devuelve; el .glb exportado con rabillo lleva más línea que sin él.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_delineado_abajo.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en la columna de la línea de abajo de EyeTexture, sin `* v["liner_lower"]` -> «engorda»; en
# wing() y _wing_column, `+ liner_wing_lift` (punta hacia la esquina) -> «sube la punta»; quitar las 4 filas nuevas de
# EyeMesh.LINER_ROWS -> «cabe en las filas de arriba». El shader no lo ve esta prueba (sin ventana): es la misma cuenta
# que la copia de CPU del .glb.
const OLD_LINER_ROWS := 4  # las filas de más que tenía la línea de arriba antes de M42 (PO.2)
const SYMMETRY_MM := 0.05  # PROVISIONAL (M42): ojo izquierdo frente al derecho reflejado (medido: ver MEDIDA)
const OUT_A := "user://prueba_delineado_a.glb"
const OUT_B := "user://prueba_delineado_b.glb"
const D_STEP := 0.00001  # m: paso al recorrer una columna

var failures := 0
var repo: String
var eye_mesh
var eye_texture


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	eye_mesh = load(repo.path_join("godot/addons/creador/eye_mesh.gd"))
	eye_texture = load(repo.path_join("godot/addons/creador/eye_texture.gd"))
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("carga la especie", main.body_view.error == "", main.body_view.error)
	if failures == 0:
		main.body_view.life_on = false  # M34: sin parpadeo
		_check_mesh(main.body_view)
		_check_wing_mesh(main.body_view)
		_check_drawing()
		_check_panel(main)
		await _check_glb(main)
	main.free()
	for path: String in [OUT_A, OUT_B]:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _line(view, name: String) -> MeshInstance3D:
	return view.eyes.filter(func(n: Node) -> bool: return n.name == name)[0]


## Vértices y UV de las tiras: los de antes, en su sitio; las columnas del rabillo, hacia fuera; simetría.
func _check_mesh(view) -> void:
	var species = view.species
	var arrays: Array = species.mesh.mesh.surface_get_arrays(0)
	var shapes: Array = load(repo.path_join("godot/addons/creador/mesh_baker.gd")).shape_arrays(species.mesh.mesh)
	var eye: Dictionary = species.eyes["l"]
	var lower: Dictionary = eye["tira_inferior"]
	var old_lower: ArrayMesh = eye_mesh._strip_mesh(species.mesh, arrays, shapes, eye, lower)
	var new_lower := _line(view, "linea_inferior_l").mesh as ArrayMesh
	var old_upper: ArrayMesh = eye_mesh._strip_mesh(species.mesh, arrays, shapes, eye,
		eye_mesh._with_liner_rows(eye["tira_superior"], arrays, eye, eye_mesh.LINER_ROWS.slice(0, OLD_LINER_ROWS)))
	var new_upper := _line(view, "linea_l").mesh as ArrayMesh
	var rows := int(lower["filas"])
	var extra: int = eye_mesh.LOWER_ROWS.size()
	var same := true
	var a: PackedVector3Array = old_lower.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = new_lower.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ua: PackedVector2Array = old_lower.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var ub: PackedVector2Array = new_lower.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for n in a.size():
		var m := (n / rows) * (rows + extra) + n % rows
		same = same and a[n] == b[m] and ua[n] == ub[m]
	check("línea de abajo: sus vértices de antes, iguales, con %d filas de más" % extra,
		same and b.size() == a.size() / rows * (rows + extra), "%d -> %d" % [a.size(), b.size()])
	var pa: PackedVector3Array = old_upper.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var pb: PackedVector3Array = new_upper.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var old_rows: int = int(eye["tira_superior"]["filas"]) + OLD_LINER_ROWS
	var new_rows: int = int(eye["tira_superior"]["filas"]) + eye_mesh.LINER_ROWS.size()
	same = true
	for n in pa.size():
		same = same and pa[n] == pb[(n / old_rows) * new_rows + n % old_rows]
	check("línea de arriba: sus vértices de antes, iguales, con %d filas de más" % (new_rows - old_rows),
		same and pb.size() == pa.size() / old_rows * new_rows, "%d -> %d" % [pa.size(), pb.size()])
	var worst := 0.0
	for side_name: String in ["linea_", "linea_inferior_"]:
		var left: PackedVector3Array = (_line(view, side_name + "l").mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var right: PackedVector3Array = (_line(view, side_name + "r").mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for n in mini(left.size(), right.size()):
			worst = maxf(worst, left[n].distance_to(right[n] * Vector3(-1.0, 1.0, 1.0)))
		worst = maxf(worst, 1000.0 * absf(left.size() - right.size()))
	print("MEDIDA simetría de las tiras (mm): %.4f" % (worst * 1000.0))
	check("los dos ojos, simétricos", worst * 1000.0 < SYMMETRY_MM, "%.4f mm" % (worst * 1000.0))


## El vértice de la línea de arriba (en reposo) más cerca de la UV dada (u por el largo del arco, en metros).
func _at(line: MeshInstance3D, uv: Vector2) -> Vector3:
	var surface: Array = (line.mesh as ArrayMesh).surface_get_arrays(0)
	var uvs: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
	var arc: float = (line.material_override as ShaderMaterial).get_shader_parameter("arc_length")
	var best := 0
	for n in uvs.size():
		if Vector2((uvs[n].x - uv.x) * arc, uvs[n].y - uv.y).length() < Vector2((uvs[best].x - uv.x) * arc, uvs[best].y - uv.y).length():
			best = n
	return surface[Mesh.ARRAY_VERTEX][best]


## Punta del rabillo respecto a la esquina (u 1, fila 0), en la malla: en la fila al 90 % del largo, la u media con
## alfa > 0,5 según la copia de CPU del dibujo (EyeTexture._line_column y _line_alpha).
func _tip(line: MeshInstance3D, wing: float, lift: float) -> Vector3:
	var values: Dictionary = eye_texture.LINE_DEFAULTS.duplicate()
	values["arc_length"] = (line.material_override as ShaderMaterial).get_shader_parameter("arc_length")
	values["liner_wing"] = wing
	values["liner_wing_lift"] = lift
	var d := 0.9 * wing
	var total := 0.0
	var count := 0
	for i in 400:
		var u := 0.8 + i * 0.001
		if eye_texture._line_alpha(d, D_STEP, eye_texture._line_column(u, Vector2(0.001, D_STEP), values)) > 0.5:
			total += u
			count += 1
	if count == 0:
		return Vector3.ZERO
	return _at(line, Vector2(total / count, d)) - _at(line, Vector2(1.0, 0.0))


## El rabillo en 3D: sale hacia fuera de la cara (x, alejándose del centro), se alarga y sube; igual en los dos ojos.
func _check_wing_mesh(view) -> void:
	var left := _line(view, "linea_l")
	var right := _line(view, "linea_r")
	var out_sign := signf(_at(left, Vector2(1.0, 0.0)).x - _at(left, Vector2(0.0, 0.0)).x)  # de la esquina de dentro a la de fuera
	var short := _tip(left, 0.002, 0.0)
	var long := _tip(left, 0.005, 0.0)
	var up := _tip(left, 0.005, 0.8)
	var flat := _tip(left, 0.005, -0.4)
	print("MEDIDA punta del rabillo respecto a la esquina (mm, x hacia fuera, y): 2 mm (%.2f, %.2f); 5 mm (%.2f, %.2f); subida 0,8 (%.2f, %.2f); -0,4 (%.2f, %.2f)"
		% [short.x * out_sign * 1000, short.y * 1000, long.x * out_sign * 1000, long.y * 1000, up.x * out_sign * 1000, up.y * 1000,
		flat.x * out_sign * 1000, flat.y * 1000])
	check("el rabillo sale hacia fuera de la cara", long.x * out_sign > 0.001)
	check("y se alarga con la barra", long.length() > short.length() + 0.001)
	check("«Subida del rabillo» sube la punta (y menos, la baja)", up.y > long.y + 0.0005 and flat.y < long.y)
	var mirror := _tip(right, 0.005, 0.3) * Vector3(-1.0, 1.0, 1.0)
	check("el rabillo, igual en los dos ojos", mirror.distance_to(_tip(left, 0.005, 0.3)) * 1000.0 < SYMMETRY_MM)


## Grosor (m) con alfa > 0,5 en la columna u, y la fila más alta con alfa > 0.
func _thickness(values: Dictionary, u: float) -> Vector2:
	var step := Vector2(0.001, D_STEP)
	var column: PackedFloat32Array = eye_texture._line_column(u, step, values)
	var covered := 0.0
	var top := -INF
	for i in 1000:  # de -4 a 6 mm
		var d := -0.004 + i * D_STEP
		var alpha: float = eye_texture._line_alpha(d, D_STEP, column)
		if alpha > 0.5:
			covered += D_STEP
		if alpha > 0.0:
			top = d
	return Vector2(covered, top)


func _check_drawing() -> void:
	var lower: Dictionary = eye_texture.LINE_DEFAULTS.duplicate()
	lower["mode"] = 2
	var step := Vector2(0.001, D_STEP)
	var same := true
	for i in 101:
		var u := i * 0.01
		var w: float = eye_texture._lower_width(u, lower)
		var old := PackedFloat32Array([-0.5 * w, 0.5 * w, eye_texture.Iris.smooth(lower["lower_start"], lower["lower_start"] + 0.08, u)])
		same = same and eye_texture._line_column(u, step, lower) == old
	check("de serie, la línea de abajo se dibuja como antes", same)
	var upper: Dictionary = eye_texture.LINE_DEFAULTS.duplicate()
	var plain := true
	for i in 121:
		plain = plain and eye_texture._line_column(i * 0.01, step, upper).size() == 19  # la de antes: 3 + 3 pestañas × 5 + 1
	check("de serie, sin rabillo (la línea de arriba, como antes)", plain)
	var top_lower := 0.0
	var thick := []
	for value: float in [1.0, 3.0, 5.5]:
		lower["liner_lower"] = value
		var t := _thickness(lower, 0.76)
		thick.append(t.x)
		top_lower = t.y
	print("MEDIDA grosor de la línea de abajo a ×1, ×3 y ×5,5 (mm): %.3f, %.3f, %.3f" % [thick[0] * 1000, thick[1] * 1000, thick[2] * 1000])
	check("«Delineado de abajo» engorda la línea de abajo", thick[1] > thick[0] * 1.8 and thick[2] > thick[1])
	check("y a ×5,5 cabe en sus filas (EyeMesh.LOWER_ROWS)", top_lower < eye_mesh.LOWER_ROWS.back(), "%.2f mm" % (top_lower * 1000))
	upper["liner_wing"] = 0.005
	upper["liner_wing_lift"] = 0.8
	var top_wing := 0.0
	for i in 200:
		top_wing = maxf(top_wing, _thickness(upper, 0.8 + i * 0.001).y)
	check("el rabillo más largo cabe en las filas de arriba (EyeMesh.LINER_ROWS)", top_wing > 0.0045
		and top_wing < eye_mesh.LINER_ROWS.back(), "%.2f mm" % (top_wing * 1000))
	upper["liner_wing"] = 0.0
	check("sin rabillo, nada por encima del delineado más grueso", _reach_top(upper) < 0.0025)


## La fila más alta con algo de línea, en todas las columnas de 0 a 1,1.
func _reach_top(values: Dictionary) -> float:
	var top := 0.0
	for i in 111:
		top = maxf(top, _thickness(values, i * 0.01).y)
	return top


## Las barras llegan a las 4 líneas (arriba y abajo, los dos ojos) y Deshacer las devuelve.
func _check_panel(main) -> void:
	var panel = main.finish_panel
	var view = main.body_view
	var lines: Array = view.eyes.filter(func(n: Node) -> bool: return String(n.name).begins_with("linea_"))
	main.editor.begin_change()
	panel.skin_sliders["liner_lower"].value = 3.0
	panel.skin_sliders["liner_wing"].value = 0.004
	main.editor.end_change()
	var reached := lines.size() == 4 and lines.all(func(n: MeshInstance3D) -> bool:
		var m := n.material_override as ShaderMaterial
		return is_equal_approx(m.get_shader_parameter("liner_lower"), 3.0) and is_equal_approx(m.get_shader_parameter("liner_wing"), 0.004))
	check("las barras llegan a las 4 líneas del ojo", reached)
	main.editor.undo()
	check("Deshacer las devuelve a su valor de serie", is_equal_approx(panel.skin_sliders["liner_lower"].value, 1.0)
		and is_zero_approx(panel.skin_sliders["liner_wing"].value) and lines.all(func(n: MeshInstance3D) -> bool:
			return is_zero_approx((n.material_override as ShaderMaterial).get_shader_parameter("liner_wing"))))


## El .glb: con rabillo y delineado de abajo, las texturas de las líneas llevan más píxeles pintados.
func _check_glb(main) -> void:
	check("exporta de serie", main.body_view.export_glb(OUT_A) == OK)
	main.finish_panel.skin_sliders["liner_wing"].value = 0.005
	main.finish_panel.skin_sliders["liner_lower"].value = 4.0
	await process_frame
	check("exporta con rabillo", main.body_view.export_glb(OUT_B) == OK)
	var a := _painted(OUT_A)
	var b := _painted(OUT_B)
	print("MEDIDA píxeles pintados en el .glb (arriba, abajo), de serie y con rabillo: %s / %s" % [a, b])
	check("el .glb lleva el rabillo (línea arriba a más de 2,5 mm del lazo, que de serie está vacía)", a.z == 0 and b.z > 100 and b.x > a.x)
	check("y el delineado de abajo (más línea abajo)", a.y > 0 and b.y > a.y * 1.5)


## Píxeles con alfa > 0,5 en las texturas de linea_l y linea_inferior_l del .glb, y los de linea_l a más de 2,5 mm del
## lazo (la textura va de arriba, la última fila de EyeMesh.LINER_ROWS, a la fila de más abajo de ojos.json).
func _painted(path: String) -> Vector3i:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return Vector3i.ZERO
	var scene := document.generate_scene(state)
	var out := Vector3i.ZERO
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var index := ["linea_l", "linea_inferior_l"].find(String(node.name))
		if index < 0:
			continue
		var material := (node as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
		if material == null or material.albedo_texture == null:
			continue
		var image := material.albedo_texture.get_image()
		if image.is_compressed():
			image.decompress()
		var count := 0
		for y in image.get_height():
			for x in image.get_width():
				var painted := int(image.get_pixel(x, y).a > 0.5)
				count += painted
				if index == 0 and y < image.get_height() * (eye_mesh.LINER_ROWS.back() - 0.0025) / (eye_mesh.LINER_ROWS.back() + 0.0028):
					out.z += painted
		out[index] = count
	scene.free()
	return out
