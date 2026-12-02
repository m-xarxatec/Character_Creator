extends SceneTree
# Paso MZ.0: medir las zonas pintadas de las piezas, sin cambiar nada del programa (ruta/pasos/mz_material_por_zona.md).
# 1) Por cada pieza de godot/packs: los códigos de COLOR_0 (r, g, b redondeados), sus vértices y si todo es 0 o 1; y qué
#    hace hoy con cada código la fórmula del cuerpo (toon y toon_soft): «prenda» (r y a ≥ 0,5), «boca» (g = 0 sin prenda:
#    mouth_color, casi negro) o «piel».
# 2) Con --capturas (con ventana): casco felino, máscara y bomber en anime y clásico, en pruebas/capturas/mz0/.
# 3) Con --capturas: ¿admite el renderizador arrays de uniform, transparencia sobre opaco y emisión? (píxel leído).
# Uso:
#   (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s medir_zonas.gd 2>&1 | grep -E 'MEDIDA|ZONAS|RESULTADO|ERROR')
#   (ulimit -v 8000000; timeout 300 godot [--rendering-method mobile] --path pruebas/godot -s medir_zonas.gd -- --capturas [--salida=<carpeta>])
# Es una medida: no tiene límites. Que detecta el fallo: con EXACT := -1.0 salen todos los códigos
# con «exacto=no».

const OUT_DIR := "pruebas/capturas/mz0"
const EXACT := 0.002  # un valor de 8 bits a menos de esto de 0 o de 1 cuenta como exacto
const SHOTS := [["claude_cascos_felinos_v2", "casco_felino_v2", 25.0, 4.0, Vector3(0, 1.62, 0), 0.8],
	["claude_mascaras", "mascara_gas", 25.0, 4.0, Vector3(0, 1.58, 0), 0.8],
	["claude_bomber", "bomber_verde", 25.0, 6.0, Vector3(0, 1.2, 0), 2.0]]
const CELL := Vector2i(480, 560)

var repo: String
var failures := 0
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var library = load(repo.path_join("godot/addons/creador/pack_library.gd")).new()
	for warning: String in library.scan(PackedStringArray([repo.path_join("godot/packs")])):
		print("AVISO ", warning)
	if "--capturas" in OS.get_cmdline_user_args():
		await _captures()
		await _renderer_checks()
	else:
		_measure_all(library)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _measure_all(library) -> void:
	var dark_pieces := 0
	var total := 0
	for card: Dictionary in library.pieces():
		var node: Node3D = library.load_piece(card["pack"], card["id"])
		if node == null:
			continue
		total += 1
		var codes := _codes(node)
		var parts: Array[String] = []
		var dark := false
		for code: int in codes:
			var entry: Dictionary = codes[code]
			var today := _today(entry)
			dark = dark or today == "boca"
			parts.append("%d%s:%d(%s%s)" % [code, _name(code), entry["n"], today, "" if entry["exact"] else ",exacto=no"])
		if dark:
			dark_pieces += 1
		print("ZONAS %s/%s: %s" % [card["pack"], card["id"], " ".join(parts) if not parts.is_empty() else "sin COLOR_0"])
		node.free()
	print("MEDIDA piezas=%d con_zona_boca=%d" % [total, dark_pieces])


## {código: {"n": vértices, "exact": bool, "a_min": float, "rgb": Color medio}} de todas las mallas de la pieza.
func _codes(node: Node) -> Dictionary:
	var codes := {}
	for mesh_node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mesh_node as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var colors: Variant = mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			if colors == null or (colors as PackedColorArray).is_empty():
				_add(codes, -1, Color.WHITE, (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
				continue
			for c: Color in colors:
				_add(codes, int(round(c.r)) + 2 * int(round(c.g)) + 4 * int(round(c.b)), c, 1)
	return codes


func _add(codes: Dictionary, code: int, c: Color, n: int) -> void:
	if not codes.has(code):
		codes[code] = {"n": 0, "exact": true, "a_min": 1.0, "r": round(c.r), "g": round(c.g)}
	var entry: Dictionary = codes[code]
	entry["n"] += n
	entry["a_min"] = minf(entry["a_min"], c.a)
	for v: float in [c.r, c.g, c.b, c.a]:
		if minf(absf(v), absf(1.0 - v)) > EXACT:
			entry["exact"] = false


## Lo que hace hoy la fórmula del cuerpo (toon.gdshader:30-32 y toon_soft.gdshader:192-209) con ese código.
func _today(entry: Dictionary) -> String:
	var garment := 1.0 if minf(entry["r"], entry["a_min"]) >= 0.5 else 0.0
	if garment > 0.5:
		return "prenda"
	return "boca" if entry["g"] < 0.5 else "piel"


func _name(code: int) -> String:
	return ["=000", "=r", "=g", "=rg", "=b", "=rb", "=gb", "=rgb"][code] if code >= 0 else "=sin_color"


# --- 2) capturas -------------------------------------------------------------------------------------------------

func _captures() -> void:
	var out := repo.path_join(OUT_DIR)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--salida="):  # MZ.2: otra carpeta, para no pisar las de MZ.0
			out = repo.path_join(arg.trim_prefix("--salida="))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	for shot: Array in SHOTS:
		if not view.set_piece(shot[0], shot[1], true):
			failures += 1
			print("  FALLO no se pone ", shot[1])
			continue
		for anime: bool in [true, false]:
			view.set_anime_style(anime)
			await _wait(6)
			var image: Image = await _capture(shot)
			var file := out.path_join("%s_%s_%s.png" % [shot[1], "anime" if anime else "clasico", RenderingServer.get_current_rendering_method()])
			image.save_png(file)
			print("GUARDADO ", file)
		view.set_piece(shot[0], shot[1], false)


func _capture(shot: Array) -> Image:
	var camera = view.camera
	camera.yaw = shot[2]
	camera.pitch = shot[3]
	camera.zoom = 1.0
	camera.goal_target = shot[4]
	camera.target = shot[4]
	camera.goal_distance = shot[5]
	camera.fit_distance = shot[5]
	camera.distance = shot[5]
	camera.snap()
	await _wait(12)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


# --- 3) renderizador ---------------------------------------------------------------------------------------------

func _renderer_checks() -> void:
	print("MEDIDA renderizador=%s" % RenderingServer.get_current_rendering_method())
	var port := SubViewport.new()
	port.size = Vector2i(64, 64)
	port.transparent_bg = false
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position = Vector3(0, 0, 5)
	port.add_child(camera)
	# Array de uniform: el color de la zona 3 de 8.
	var a := _quad(port, "shader_type spatial; render_mode unshaded; uniform vec3 colors[8];"
		+ " void fragment() { ALBEDO = colors[3]; }", 0.0)
	var colors := PackedVector3Array()
	colors.resize(8)
	colors[3] = Vector3(0, 1, 0)
	a.set_shader_parameter("colors", colors)
	await _wait(8)
	var p := port.get_texture().get_image().get_pixel(32, 32)
	print("MEDIDA uniform_array_verde=%.3f (1 = admite)" % p.g)
	a.get_meta("node").queue_free()
	# Transparente (alfa 0,5, azul) sobre opaco (rojo).
	var opaque := _quad(port, "shader_type spatial; render_mode unshaded; void fragment() { ALBEDO = vec3(1,0,0); }", 0.0)
	var glass := _quad(port, "shader_type spatial; render_mode unshaded, blend_mix, depth_draw_never; void fragment() {"
		+ " ALBEDO = vec3(0,0,1); ALPHA = 0.5; }", 0.5)
	await _wait(8)
	p = port.get_texture().get_image().get_pixel(32, 32)
	print("MEDIDA transparencia_rojo=%.3f azul=%.3f (los dos > 0,3 = mezcla)" % [p.r, p.b])
	opaque.get_meta("node").queue_free()
	glass.get_meta("node").queue_free()
	# Emisión sin luz ninguna.
	var glow := _quad(port, "shader_type spatial; void fragment() { ALBEDO = vec3(0); EMISSION = vec3(1,0.5,0); }", 0.0)
	await _wait(8)
	p = port.get_texture().get_image().get_pixel(32, 32)
	print("MEDIDA emision_rojo=%.3f (cerca de 1 = admite)" % p.r)
	glow.get_meta("node").queue_free()


func _quad(port: SubViewport, code: String, z: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.position.z = z
	quad.material_override = material
	port.add_child(quad)
	material.set_meta("node", quad)
	return material


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
