extends SceneTree
# Paso F26 (ruta/pasos/F26_sombra_a_mano.md): la sombra de la piel elegida a mano, en Acabado → Piel → «Avanzado ▸».
# - Sin ventana: claves y valores de serie (0: la calculada, D48); el apartado está plegado y lleva la barra y el color;
#   llegan al material; guardar y leer los conserva; un preset viejo (sin ellos) abre con la calculada; el .tres los lleva.
# - Con ventana, además: un cuadrado de piel con la luz por detrás (todo en sombra, sin ambiente). Apagado, el píxel no
#   cambia al poner otro color y es la sombra calculada (shade_of, repetida aquí); encendido, es el color elegido.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_sombra_a_mano.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
#      (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_sombra_a_mano.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft.gdshader, «shade_pick * skin» → «0.0 * skin» (con ventana falla «encendido»);
# quitar "shade_color" de Preset.OPTIONAL_COLORS (fallan claves y «guardar y abrir»).

const SKIN := Color(0.96, 0.80, 0.70)
const PICKED := Color(0.20, 0.60, 0.90)  # un color raro: azul
const OTHER := Color(0.90, 0.10, 0.10)
const NEAR := 3.0 / 255.0  # PROVISIONAL (F26): diferencia máxima por canal entre el píxel y el color esperado

var failures := 0
var BodyMaterial: GDScript
var Preset: GDScript
var PresetFile: GDScript
var repo: String


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	BodyMaterial = load(repo.path_join("godot/addons/creador/body_material.gd"))
	Preset = load(repo.path_join("godot/addons/creador/preset.gd"))
	PresetFile = load(repo.path_join("godot/app/preset_file.gd"))
	_check_keys()
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga sin error", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		_check_panel(main.finish_panel, main.body_view)
		_check_saved(main.body_view)
		_check_export(main.body_view)
	main.free()
	if DisplayServer.get_name() != "headless":
		await _check_render()
	else:
		print("  (sin ventana: la medida del píxel en sombra se salta)")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	check("de serie, la sombra calculada (shade_pick 0, D48)", BodyMaterial.SKIN_START["shade_pick"] == 0.0
		and BodyMaterial.SOFT_DEFAULTS["shade_pick"] == 0.0 and BodyMaterial.SKIN["shade_pick"] == [0.0, 1.0])
	check("shade_color: color de serie, se guarda y se conserva al cambiar de estilo",
		BodyMaterial.EXTRA_COLORS["shade_color"] == BodyMaterial.SOFT_DEFAULTS["shade_color"]
		and "shade_color" in Preset.OPTIONAL_COLORS and "shade_color" in PresetFile.COLORS
		and "shade_color" in BodyMaterial.KEEP_ON_SWITCH)
	var code: String = BodyMaterial.SOFT_SHADER.code
	check("el shader anime tiene los dos uniforms", code.contains("uniform float shade_pick") and code.contains("uniform vec3 shade_color"))


func _check_panel(panel, view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	view.set_anime_style(true)
	panel.refresh()
	var slider: HSlider = panel.skin_sliders.get("shade_pick")
	var button: ColorPickerButton = panel.pick_buttons.get("shade_color")
	check("«Avanzado ▸» está en la sección Piel y empieza plegado", panel.advanced_button.get_parent() == panel.skin_box
		and panel.advanced_button.text == "Avanzado ▸" and not panel.advanced_box.visible)
	check("dentro, la barra «Sombra elegida» y su color", slider != null and button != null
		and panel.advanced_box.is_ancestor_of(slider) and panel.advanced_box.is_ancestor_of(button) and slider.value == 0.0)
	panel.advanced_button.button_pressed = true
	check("se abre", panel.advanced_box.visible and panel.advanced_button.text == "Avanzado ▾")
	slider.value = 1.0
	button.color = PICKED
	button.color_changed.emit(PICKED)
	var material := mesh.material_override as ShaderMaterial
	check("la barra y el color llegan al material", material.get_shader_parameter("shade_pick") == 1.0
		and (material.get_shader_parameter("shade_color") as Color).is_equal_approx(PICKED))
	panel.reset()
	check("Restablecer acabado vuelve a la calculada", material.get_shader_parameter("shade_pick") == 0.0
		and slider.value == 0.0 and BodyMaterial.get_color(mesh, "shade_color") == BodyMaterial.EXTRA_COLORS["shade_color"])


func _check_saved(view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	view.set_anime_style(true)
	BodyMaterial.set_skin(mesh, "shade_pick", 1.0)
	BodyMaterial.set_color(mesh, "shade_color", PICKED)
	var text: String = PresetFile.to_text("prueba", view, {})
	var data: Dictionary = JSON.parse_string(text)
	BodyMaterial.set_skin(mesh, "shade_pick", 0.0)
	BodyMaterial.set_color(mesh, "shade_color", OTHER)
	var loaded: Dictionary = Preset.from_text(text, view.SPECIES, view.species.sliders)
	Preset.apply_look(mesh, loaded)
	check("guardar y abrir conserva la sombra elegida", loaded["error"] == "" and data["piel"]["shade_pick"] == 1.0
		and BodyMaterial.get_skin(mesh)["shade_pick"] == 1.0
		and BodyMaterial.get_color(mesh, "shade_color").is_equal_approx(PICKED), loaded["error"])
	data["piel"].erase("shade_pick")
	data["colores"].erase("shade_color")
	var old: Dictionary = Preset.from_dict(data, view.SPECIES, view.species.sliders)
	Preset.apply_look(mesh, old)
	check("un preset viejo (sin los dos) abre con la sombra calculada", old["error"] == ""
		and BodyMaterial.get_skin(mesh)["shade_pick"] == 0.0
		and BodyMaterial.get_color(mesh, "shade_color") == BodyMaterial.EXTRA_COLORS["shade_color"], old["error"])


func _check_export(view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	BodyMaterial.set_skin(mesh, "shade_pick", 1.0)
	BodyMaterial.set_color(mesh, "shade_color", PICKED)
	var copy: ShaderMaterial = BodyMaterial.standalone(mesh)
	var path := "user://probar_sombra_a_mano.tres"
	var saved := ResourceSaver.save(copy, path)
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	check("el .tres lleva la sombra elegida", saved == OK and copy.get_shader_parameter("shade_pick") == 1.0
		and (copy.get_shader_parameter("shade_color") as Color).is_equal_approx(PICKED)
		and text.contains("shader_parameter/shade_pick = 1.0") and text.contains("shader_parameter/shade_color"))
	BodyMaterial.set_skin(mesh, "shade_pick", 0.0)


## Con ventana: el píxel del centro de un cuadrado de piel en sombra.
func _check_render() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.BLACK
	environment.ambient_light_energy = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(0, 180, 0)  # va hacia +Z: por detrás del cuadrado
	viewport.add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 2)
	viewport.add_child(camera)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	viewport.add_child(quad)
	var material: ShaderMaterial = BodyMaterial.apply(quad, false, true)
	BodyMaterial.set_garment_visible(quad, false)  # sin color por vértice, COLOR = 1: sería prenda
	BodyMaterial.set_color(quad, "skin_color", SKIN)
	material.set_shader_parameter("ground_weight", 0.0)
	var base := await _center(viewport)
	BodyMaterial.set_color(quad, "shade_color", PICKED)
	var off := await _center(viewport)
	BodyMaterial.set_skin(quad, "shade_pick", 1.0)
	var on := await _center(viewport)
	var computed := _shade_of(SKIN)
	check("apagado: poner otro color no cambia nada", base == off, "%s / %s" % [base, off])
	check("apagado: la sombra calculada", _gap(off, computed) <= NEAR, "%s, calculada %s" % [off, computed])
	check("encendido: el color elegido", _gap(on, PICKED) <= NEAR, "%s, elegido %s" % [on, PICKED])
	print("MEDIDA sombra: apagado a %.1f/255 de la calculada; encendido a %.1f/255 del elegido"
		% [_gap(off, computed) * 255.0, _gap(on, PICKED) * 255.0])
	viewport.free()


func _center(viewport: SubViewport) -> Color:
	for i in 4:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image.get_pixel(32, 32)


func _gap(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


## shade_of de toon_soft.gdshader con sus constantes, en sRGB (shade_strength 1; la piel clara no pasa por floor_dark).
func _shade_of(color: Color) -> Color:
	var hsv := _rgb_to_hsv(Vector3(color.r, color.g, color.b))
	var to_red := fposmod(0.5 - hsv.x, 1.0) - 0.5
	var turn := clampf(to_red, -5.0 / 360.0, 5.0 / 360.0) * minf(hsv.y * 4.0, 1.0)
	var value := lerpf(0.92, 0.78, smoothstep(0.2, 0.8, hsv.z))
	var saturation := lerpf(1.08, 1.35, smoothstep(0.75, 0.92, hsv.z))
	var shaded := Vector3(fposmod(hsv.x + turn, 1.0), minf(hsv.y * saturation, 1.0), maxf(minf(hsv.z * value, hsv.z - 6.0 / 255.0), 0.0))
	var rgb := _hsv_to_rgb(shaded)
	return Color(rgb.x, rgb.y, rgb.z)


func _rgb_to_hsv(c: Vector3) -> Vector3:
	var k := Vector4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0)
	var p := Vector4(c.y, c.z, k.x, k.y) if c.y >= c.z else Vector4(c.z, c.y, k.w, k.z)  # step(c.b, c.g)
	var q := Vector4(c.x, p.y, p.z, p.x) if c.x >= p.x else Vector4(p.x, p.y, p.w, c.x)  # step(p.x, c.r)
	var d := q.x - minf(q.w, q.y)
	return Vector3(absf(q.z + (q.w - q.y) / (6.0 * d + 1e-5)), d / (q.x + 1e-5), q.x)


func _hsv_to_rgb(c: Vector3) -> Vector3:
	var out := Vector3()
	for i in 3:
		var p := absf(fposmod(c.x + [1.0, 2.0 / 3.0, 1.0 / 3.0][i], 1.0) * 6.0 - 3.0)
		out[i] = c.z * lerpf(1.0, clampf(p - 1.0, 0.0, 1.0), c.y)
	return out
