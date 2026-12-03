extends SceneTree
# Paso OV.0 (ruta/pasos/po_piel_y_ojos.md §B.0): hoja A/B de los ojos, en una copia (no cambia el programa: los shaders
# se hacen aquí reemplazando texto de eye_layers.gdshader). Sobre la cuenca c2 de AC.3, en estilo anime y piel media.
# Filas:
#   hoy — las capas de ahora (la mirada no existe: las columnas de mirada salen igual que el frente).
#   A   — capas con profundidad: el iris IRIS_DEPTH por detrás de una córnea (paralaje con la cámara), los brillos
#         fijos a la luz (reflejo en una córnea de radio CORNEA_R) y sombra suave del párpado. Mirada: el iris se desplaza.
#   B   — globo anime: casquete de esfera de radio GLOBE_R detrás de la abertura (la bolsa se oculta con hide_mask), con
#         el blanco y el iris en su superficie, y una córnea (CORNEA_R) que solo dibuja el reflejo de la luz. Mirada: gira.
# Columnas: frente, 3/4, perfil, mirada a la izquierda, a la derecha y arriba (GAZE), y luz girada (LIGHT_TURN).
# Parpadeo y expresiones: no hay formas (9.7 y 9.8 se cerraron sin datos); la hoja lo dice al final.
# Salida: pruebas/capturas/ov0/hoja_ojos.png y cada toma en pruebas/capturas/ov0/<fila>_<columna>.png.
# Uso: (ulimit -v 8000000; timeout 600 godot --path pruebas/godot -s hoja_ojos_ov0.gd 2>&1 | grep -E 'MEDIDA|FALLO|RESULTADO|ERROR')

const OUT := "pruebas/capturas/ov0"
const CELL := Vector2i(320, 260)
const SKIN := Color(0.72, 0.50, 0.36)
const IRIS_DEPTH := 0.0015  # PROVISIONAL: metros del iris por detrás de la córnea (A)
const CORNEA_R := 0.009  # PROVISIONAL: radio de la córnea del reflejo (A y B)
const GLOBE_R := 0.016  # PROVISIONAL: radio del globo (B); cubre la abertura (26 × 16 mm)
const GLOBE_GAP := 0.0003  # metros: el frente del globo, por detrás de la membrana
const GLOBE_ANGLE := 120.0  # grados del casquete desde el frente (de lado, 70 dejaba ver el hueco de la bolsa)
const GAZE := {"mirada_izq": Vector2(20, 0), "mirada_der": Vector2(-20, 0), "mirada_arriba": Vector2(0, 12)}  # grados
const LIGHT_TURN := -70.0
const CLOSE_FOV := 7.0  # grados: a 1 m, unos 12 cm de alto (los dos ojos y las cejas)
## [nombre, yaw, pitch]
const VIEWS := [["frente", 0.0, 0.0], ["tres_cuartos", 35.0, 0.0], ["perfil", 70.0, 0.0], ["mirada_izq", 0.0, 0.0],
	["mirada_der", 0.0, 0.0], ["mirada_arriba", 0.0, 0.0], ["luz_girada", 0.0, 0.0]]
const ROWS := ["hoy", "a", "b"]

const CORNEA_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec3 light_world = vec3(0.0, 0.0, 1.0);
void fragment() {
	vec3 l = normalize((VIEW_MATRIX * vec4(light_world, 0.0)).xyz);
	float s = dot(normalize(NORMAL), normalize(l + VIEW));
	ALBEDO = vec3(0.98, 0.99, 1.0);
	ALPHA = smoothstep(0.9955, 0.9975, s);
}
"""

var repo: String
var view
var body_material
var failures := 0
var eye_nodes: Array[MeshInstance3D] = []
var saved := {}  # ojo → [material, next_pass]
var a_materials := {}  # ojo → [blanco, iris]
var globes: Array[Node3D] = []  # B: el pivote de cada globo (gira con la mirada)
var globe_bases: Array[Basis] = []
var mask: ImageTexture
var light_rest: Vector3


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DirAccess.make_dir_recursive_absolute(repo.path_join(OUT))
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	view.set_anime_style(true)
	body_material.set_color(view.species.mesh, "skin_color", SKIN)
	light_rest = view.light.rotation_degrees
	for node: MeshInstance3D in view.eyes:
		if node.name.begins_with("ojo_"):
			eye_nodes.append(node)
			saved[node] = [node.material_override, node.material_override.next_pass]
	_report_shapes()
	_make_a()
	_make_b()
	await _wait(30)  # la primera toma, con todo cargado y encuadrado
	var shots := {}
	for row: String in ROWS:
		_use(row)
		for v: Array in VIEWS:
			shots["%s_%s" % [row, v[0]]] = await _shot(row, v)
	_save_sheet(shots)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _report_shapes() -> void:
	var mesh: ArrayMesh = view.species.mesh.mesh
	var names := []
	for s in mesh.get_blend_shape_count():
		var name := String(mesh.get_blend_shape_name(s))
		if name.containsn("blink") or name.begins_with("expr_"):
			names.append(name)
	print("MEDIDA formas de parpadeo y expresión en el cuerpo: %d %s" % [names.size(), names])


# --- A: capas con profundidad ---

func _make_a() -> void:
	var code: String = load(repo.path_join("godot/addons/creador/eye_layers.gdshader")).code
	code = _replace(code, "uniform vec3 shine_color : source_color = vec3(0.98, 0.99, 1.0);",
		"""uniform vec3 shine_color : source_color = vec3(0.98, 0.99, 1.0);
uniform vec2 gaze = vec2(0.0);  // OV.0 A: desplazamiento del iris (m)
uniform vec3 light_world = vec3(0.0, 0.0, 1.0);  // OV.0 A: hacia la luz, en el mundo
const float IRIS_DEPTH = %f;
const float CORNEA_R = %f;""" % [IRIS_DEPTH, CORNEA_R])
	code = _replace(code, """	vec4 iris = iris_layer(UV);
	vec3 color = mix(iris.rgb, shine_color, shine_layer(UV));""", """	vec3 n = normalize(NORMAL);
	vec3 tx = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0));
	tx = normalize(tx - n * dot(tx, n));
	vec3 ty = cross(n, tx);
	vec2 vt = vec2(dot(VIEW, tx), dot(VIEW, ty));
	vec2 p = UV - IRIS_DEPTH * vt / max(dot(VIEW, n), 0.2) - gaze;
	vec4 iris = iris_layer(p);
	vec3 l = normalize((VIEW_MATRIX * vec4(light_world, 0.0)).xyz);
	vec3 h = normalize(l + VIEW);
	vec2 at = iris_center + gaze + CORNEA_R * vec2(dot(h, tx), dot(h, ty));
	float a = iris_axes.x * iris_size;
	vec2 dot_at = iris_center + gaze - 0.8 * (at - iris_center - gaze) - vec2(0.0, 0.25 * a);
	float shine = max(disc(UV, at, 0.12 * a), disc(UV, dot_at, 0.06 * a));
	vec3 color = mix(iris.rgb, shine_color, shine);""")
	code = _replace(code, "	ROUGHNESS = 1.0;", "	color *= mix(1.0, 0.72, smoothstep(0.5, 1.0, UV2.x));  // OV.0 A: sombra del párpado\n\tROUGHNESS = 1.0;")
	var white := Shader.new()
	white.code = code
	var iris := Shader.new()
	iris.code = code.replace("shader_type spatial;", "shader_type spatial;\n#define EYE_IRIS")
	for node: MeshInstance3D in eye_nodes:
		var w: ShaderMaterial = saved[node][0].duplicate()
		var i: ShaderMaterial = saved[node][1].duplicate()
		w.shader = white
		i.shader = iris
		w.next_pass = i
		a_materials[node] = [w, i]


# --- B: globo anime ---

func _make_b() -> void:
	var eyes: Dictionary = view.species.eyes
	var skeleton: Skeleton3D = view.species.skeleton
	var head := skeleton.find_bone("Head")
	var head_rest := skeleton.get_bone_global_rest(head)
	var iris_code: String = load(repo.path_join("godot/addons/creador/eye_layers.gdshader")).code
	var iris_shader := Shader.new()
	iris_shader.code = _replace(iris_code.replace("shader_type spatial;", "shader_type spatial;\n#define EYE_IRIS"),
		"vec3 color = mix(iris.rgb, shine_color, shine_layer(UV));", "vec3 color = iris.rgb;  // OV.0 B: el reflejo es de la córnea")
	var cornea := Shader.new()
	cornea.code = CORNEA_SHADER
	for side: String in ["l", "r"]:
		var eye: Dictionary = eyes[side]
		var n := Vector3(eye["normal"][0], eye["normal"][1], eye["normal"][2]).normalized()
		var tx := (Vector3.RIGHT - n * n.dot(Vector3.RIGHT)).normalized()
		var basis := Basis(tx, n.cross(tx), n)
		var center := Vector3(eye["centro"][0], eye["centro"][1], eye["centro"][2]) - n * (GLOBE_R + GLOBE_GAP)
		var attach := BoneAttachment3D.new()
		attach.bone_name = "Head"
		skeleton.add_child(attach)
		var pivot := Node3D.new()
		pivot.transform = head_rest.affine_inverse() * Transform3D(basis, center)
		attach.add_child(pivot)
		var values: Dictionary = load(repo.path_join("godot/addons/creador/eye_mesh.gd")).iris_values(eye)
		var globe := MeshInstance3D.new()
		globe.mesh = _cap(GLOBE_R, values, Vector3.ZERO)
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var white: ShaderMaterial = saved[eye_nodes[0 if side == "l" else 1]][0].duplicate()
		var iris := ShaderMaterial.new()
		iris.shader = iris_shader
		iris.render_priority = 1
		for key: String in values:
			iris.set_shader_parameter(key, values[key])
		white.next_pass = iris
		globe.material_override = white
		pivot.add_child(globe)
		var shell := MeshInstance3D.new()
		shell.mesh = _cap(CORNEA_R, values, Vector3(0, 0, GLOBE_R + 0.00005 - CORNEA_R), 35.0)
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var glass := ShaderMaterial.new()
		glass.shader = cornea
		glass.render_priority = 2
		shell.material_override = glass
		pivot.add_child(shell)
		pivot.visible = false
		globes.append(pivot)
		globe_bases.append(pivot.basis)
	mask = _bag_mask(eyes)


## Casquete de esfera (centro offset, frente +Z) hasta angle grados. UV = coordenadas del plano del ojo (m) de cada
## punto en reposo, como las capas; UV2.x = altura entre párpados.
func _cap(radius: float, values: Dictionary, offset: Vector3, angle := GLOBE_ANGLE) -> ArrayMesh:
	var rings := 24
	var segments := 64
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var span: float = values["y_line"] - values["y_bottom"]
	for r in rings + 1:
		var theta := deg_to_rad(angle) * r / rings
		for s in segments + 1:
			var phi := TAU * s / segments
			var d := Vector3(sin(theta) * cos(phi), sin(theta) * sin(phi), cos(theta))
			var p := offset + d * radius
			vertices.append(p)
			normals.append(d)
			uvs.append(Vector2(p.x, p.y))
			uv2s.append(Vector2(clampf((p.y - values["y_bottom"]) / span, 0.0, 1.0), 0.0))
	var indices := PackedInt32Array()
	for r in rings:
		for s in segments:
			var a := r * (segments + 1) + s
			var b := a + segments + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Máscara (hide_mask) con los triángulos de las dos bolsas pintados en el UV del cuerpo: B oculta la bolsa.
func _bag_mask(eyes: Dictionary) -> ImageTexture:
	var size := 2048
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var arrays: Array = view.species.mesh.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var painted := 0
	for side: String in ["l", "r"]:
		var bag := {}
		for v: float in eyes[side]["bolsa"]:
			bag[int(v)] = true
		for t in range(0, indices.size(), 3):
			if bag.has(indices[t]) and bag.has(indices[t + 1]) and bag.has(indices[t + 2]):
				painted += _fill(image, uv[indices[t]] * size, uv[indices[t + 1]] * size, uv[indices[t + 2]] * size)
	print("MEDIDA píxeles de la máscara de las bolsas: %d" % painted)
	return ImageTexture.create_from_image(image)


func _fill(image: Image, a: Vector2, b: Vector2, c: Vector2) -> int:
	var low := a.min(b).min(c).floor()
	var high := a.max(b).max(c).ceil()
	var count := 0
	var area := (b - a).cross(c - a)
	if absf(area) < 1e-9:
		return 0
	for y in range(int(low.y), int(high.y) + 1):
		for x in range(int(low.x), int(high.x) + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var w0 := (b - p).cross(c - p) / area
			var w1 := (c - p).cross(a - p) / area
			if w0 >= 0.0 and w1 >= 0.0 and w0 + w1 <= 1.0 and x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
				image.set_pixel(x, y, Color(1, 1, 1, 1))
				count += 1
	return count


# --- Tomas ---

func _use(row: String) -> void:
	for node: MeshInstance3D in eye_nodes:
		node.visible = row != "b"
		if row == "a":
			node.material_override = a_materials[node][0]
		else:
			node.material_override = saved[node][0]
			node.material_override.next_pass = saved[node][1]
	for pivot in globes:
		pivot.visible = row == "b"
	body_material.set_hide_mask(view.species.mesh, mask if row == "b" else null)


func _shot(row: String, v: Array) -> Image:
	var gaze: Vector2 = GAZE.get(v[0], Vector2.ZERO)
	view.light.rotation_degrees = light_rest + (Vector3(0, LIGHT_TURN, 0) if v[0] == "luz_girada" else Vector3.ZERO)
	await _wait(1)
	var toward: Vector3 = view.light.global_transform.basis.z
	for node: MeshInstance3D in a_materials:
		var iris: ShaderMaterial = a_materials[node][1]
		iris.set_shader_parameter("gaze", Vector2(sin(deg_to_rad(gaze.x)), sin(deg_to_rad(gaze.y))) * GLOBE_R)
		iris.set_shader_parameter("light_world", toward)
	for k in globes.size():
		globes[k].basis = globe_bases[k] * Basis.from_euler(Vector3(-deg_to_rad(gaze.y), deg_to_rad(gaze.x), 0.0))
		var shell: MeshInstance3D = globes[k].get_child(1)
		(shell.material_override as ShaderMaterial).set_shader_parameter("light_world", toward)
	var camera = view.camera
	var target := _eyes_center()
	camera.yaw = v[1]
	camera.pitch = v[2]
	camera.zoom = 1.0
	camera.goal_target = target
	camera.target = target
	camera.fov = CLOSE_FOV  # la cámara no baja de 1 m (OrbitCamera.MIN_DISTANCE): primer plano estrechando el campo
	camera.goal_distance = 1.0
	camera.fit_distance = 1.0
	camera.distance = 1.0
	camera.snap()
	await _wait(12)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.save_png(repo.path_join(OUT).path_join("%s_%s.png" % [row, v[0]]))
	return image


func _eyes_center() -> Vector3:
	var eyes: Dictionary = view.species.eyes
	var mesh: MeshInstance3D = view.species.mesh
	var sum := Vector3.ZERO
	for side: String in ["l", "r"]:
		sum += Vector3(eyes[side]["centro"][0], eyes[side]["centro"][1], eyes[side]["centro"][2])
	return mesh.global_transform * (sum / 2.0)


func _save_sheet(shots: Dictionary) -> void:
	var sheet := Image.create(CELL.x * VIEWS.size(), CELL.y * ROWS.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.78, 0.79, 0.81))
	for r in ROWS.size():
		for c in VIEWS.size():
			var image: Image = shots["%s_%s" % [ROWS[r], VIEWS[c][0]]]
			sheet.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i(c * CELL.x, r * CELL.y))
	sheet.save_png(repo.path_join(OUT).path_join("hoja_ojos.png"))
	print("MEDIDA hoja: %s (filas %s; columnas %s)" % [OUT.path_join("hoja_ojos.png"), ROWS, VIEWS.map(func(v: Array) -> String: return v[0])])


func _replace(code: String, old: String, new: String) -> String:
	if code.count(old) != 1:
		failures += 1
		print("  FALLO no se encuentra en el shader: ", old.substr(0, 60))
		return code
	return code.replace(old, new)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
