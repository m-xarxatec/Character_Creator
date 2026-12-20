extends SceneTree
# SH.12 (ruta/pasos/SH.12_luces_de_acento.md): luces que no tiñen lo que no alcanzan. El «Specular» de cada luz dice cuánto
# manda su sombra: 1 (de serie), luz principal; 0, luz de acento (contraluz, luces del estudio y de las piezas).
# - Sin ventana: las luces de acento del editor llevan Specular 0 y la principal 1; el bloque común de los tres shaders es
#   el mismo; en las piezas, el metal y el brillo entran antes de quitar la sombra de las de acento.
# - Con ventana (--ventana), sobre una esfera: una luz roja fuerte por detrás no cambia lo de delante si es de acento, y sí
#   si no lo es (control negativo); donde da, sí se ve; con Specular 1, una luz sola da lo mismo que antes de SH.12.
# Uso:
#   (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_luz_acento.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
#   (ulimit -v 8000000; timeout 120 godot [--rendering-method mobile] --path pruebas/godot -s probar_luz_acento.gd -- --ventana 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft.gdshader, quitar la línea «tone *= mix(clamp(…» -> «de acento, detrás»; en
# BodyView._add_back_light, quitar «light_specular = 0.0» -> «contraluz de la vista».

const SIZE := 48
const SKIN := Color(0.72, 0.50, 0.36)  # piel media
const SAME := 1  # /255: «no cambia» (medido: 0)
const CHANGES := 12  # /255: lo mínimo que se nota una luz que sí da (medido: ver MEDIDA)
const RED := Color(1.0, 0.1, 0.1)

var repo: String
var body_material: GDScript
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	_check_code()
	await _check_lights()
	if "--ventana" in OS.get_cmdline_user_args():
		print("MEDIDA renderizador: ", RenderingServer.get_current_rendering_method())
		await _check_pixels()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check(ok: bool, text: String, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + text, " ", detail)
	if not ok:
		failures += 1


func _common(file: String) -> String:
	var code := FileAccess.get_file_as_string(repo.path_join("godot/addons/creador").path_join(file))
	var start := code.find("// ==== Común")
	var end := code.find("// ==== Fin del común")
	return code.substr(start, end - start) if start >= 0 and end > start else ""


func _check_code() -> void:
	var common := _common("toon_soft.gdshader")
	_check(common.contains("void light()") and common.contains("SPECULAR_AMOUNT"), "toon_soft lee el Specular de la luz")
	for file: String in ["eye_layers.gdshader", "eye_line.gdshader"]:
		_check(_common(file) == common, "%s: el bloque común, idéntico al de toon_soft" % file)
	var piece: String = load(repo.path_join("godot/addons/creador/piece_shader.gd")).compose(true)
	var metal := piece.find("tone = mix(tone, full * vec3(z_bands)")
	_check(metal > 0 and metal < piece.find("tone *= mix(clamp("), "piezas: el metal y el brillo, antes de quitar la sombra de las de acento")


## Las luces del editor, sin dibujar nada.
func _check_lights() -> void:
	var view = load(repo.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	_check(view.light.light_specular == 1.0, "luz principal de la vista: Specular 1")
	_check(view.back_light.light_specular == 0.0, "contraluz de la vista: de acento")
	var lights = load(repo.path_join("godot/addons/creador/studio_lights.gd")).new()
	lights.attach(view.viewport)
	lights.add()
	_check(lights.nodes[0].light_specular == 0.0, "luz de color del estudio: de acento")
	lights.detach()
	var PieceLight: GDScript = load(repo.path_join("godot/addons/creador/piece_light.gd"))
	var mesh := Node3D.new()
	root.add_child(mesh)
	var torch: Light3D = PieceLight.attach(mesh, {"categoria": "antorcha"})
	_check(torch != null and torch.light_specular == 0.0, "luz de una pieza (antorcha): de acento")
	if torch != null:
		var copy: Light3D = PieceLight.make(PieceLight.read(torch), "copia")
		_check(copy.light_specular == 0.0, "y la del personaje horneado (estudio), también")
		copy.free()
	mesh.free()
	view.free()


# --- Con ventana: una esfera y sus luces ---

func _check_pixels() -> void:
	var main := _dir(1.0, 0.0, Color.WHITE, 1.0)
	var front: Color = await _pixel([main])
	for id: String in ["direccional", "omni"]:
		var behind := _dir(3.0, 180.0, RED, 0.0) if id == "direccional" else _omni(Vector3(0, 0, -1.5), 6.0, 0.0)
		var accent: Color = await _pixel([main, behind])
		_compare(accent, front, SAME, true, "%s roja de acento, detrás: lo de delante no cambia" % id)
		var strong := behind.duplicate()
		strong["specular"] = 1.0
		var floods: Color = await _pixel([main, strong])
		_compare(floods, front, CHANGES, false, "%s roja con Specular 1 (control negativo): lo tiñe" % id)
	var blue := _dir(3.0, 0.0, Color(0.1, 0.3, 1.0), 0.0)
	var lit: Color = await _pixel([main, blue])
	_compare(lit, front, CHANGES, false, "una de acento donde sí da: se ve")
	var only: Color = await _pixel([_dir(1.0, 180.0, RED, 0.0)])
	_check(only.r8 <= SAME and only.g8 <= SAME and only.b8 <= SAME, "una de acento sola: donde no llega, nada", str(only))
	var shade: Color = await _pixel([_dir(1.0, 180.0, Color.WHITE, 1.0)])
	_check(shade.get_luminance() > 0.1, "la principal sola: donde no llega, su color de sombra", str(shade))


func _compare(a: Color, b: Color, limit: int, equal: bool, text: String) -> void:
	var difference := maxi(absi(a.r8 - b.r8), maxi(absi(a.g8 - b.g8), absi(a.b8 - b.b8)))
	print("MEDIDA %s: %d/255" % [text, difference])
	_check(difference <= limit if equal else difference >= limit, text, "%d/255" % difference)


func _dir(energy: float, turn: float, color: Color, specular: float) -> Dictionary:
	return {"type": "dir", "energy": energy, "turn": turn, "color": color, "specular": specular}


func _omni(at: Vector3, energy: float, specular: float) -> Dictionary:
	return {"type": "omni", "energy": energy, "at": at, "color": RED, "specular": specular}


## El píxel central de una esfera con el material del cuerpo (params: uniform distintos) y esas luces, en ese orden.
func _pixel(lights: Array, params := {}) -> Color:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 4)
	camera.fov = 30.0
	viewport.add_child(camera)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_energy = 0.0
	viewport.add_child(world)
	for data: Dictionary in lights:
		viewport.add_child(_light(data))
	var sphere := MeshInstance3D.new()
	sphere.mesh = SphereMesh.new()
	body_material.apply(sphere, false, true)
	body_material.set_color(sphere, "skin_color", SKIN)
	body_material.set_garment_visible(sphere, false)
	body_material.set_outline_width(sphere, 0.0)
	for name: String in params:
		(sphere.material_override as ShaderMaterial).set_shader_parameter(name, params[name])
	viewport.add_child(sphere)
	for i in 4:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	await process_frame
	return image.get_pixel(SIZE / 2, SIZE / 2)


func _light(data: Dictionary) -> Light3D:
	var light: Light3D
	if data["type"] == "omni":
		light = OmniLight3D.new()
		light.position = data["at"]
		light.omni_range = 6.0
	else:
		light = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(0, data["turn"], 0)
	light.light_color = data["color"]
	light.light_energy = data["energy"]
	light.light_specular = data["specular"]
	return light
