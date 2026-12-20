extends SceneTree
# F16: presets de luz de la vista (preview_light.gd; selector: Ajustes > «Luz de vista previa»). Solo la vista.
# - Cada preset (estudio, héroe, día, atardecer, mazmorra, noche, neón, vela) pone en las luces y el ambiente sus valores.
#   SH.15: también el contraluz del otro lado (reflejado, con su parte de la intensidad).
# - SH.15: al cambiar de estilo, la luz que le va (semirrealista → héroe; anime → estudio) si la vista llevaba la del estilo
#   de antes; la que eligió el usuario no se toca; nada de eso se guarda en ajustes.
# - Volver a «estudio» deja las luces como al principio.
# - El personaje (valores, textos del .gmolde, material de la malla) no cambia con la luz.
# - Se ve: brillo medio estimado (SIN imagen: el modo sin ventana no dibuja) = media, sobre los vértices del cuerpo que
#   miran a la cámara, de energía·luminancia·max(0, n·a_la_luz) de las dos luces + el ambiente. No es 0 en ninguno.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_presets_luz.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en BodyView.set_preview_light, quitar «light.light_color = …» -> fallan los presets;
# en main.gd/set_light no restaurar (o en PRESETS["estudio"] cambiar un valor) -> falla «estudio restaura».
const MIN_BRIGHT := 0.05  # PROVISIONAL: brillo medio estimado mínimo de la parte que mira a la cámara
const IDS := ["estudio", "heroe", "dia", "atardecer", "mazmorra", "noche", "neon", "vela"]

var failures := 0


func _initialize() -> void:
	var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var Main: GDScript = load(godot_dir.path_join("app/main.gd"))
	var Settings: GDScript = load(godot_dir.path_join("app/settings_file.gd"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	var main: Control = Main.new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var Light: GDScript = Settings.PreviewLight
	var start := _lights(view)
	var text0: String = main.body_actions.autosave_text()
	var values0: Dictionary = view.values.duplicate(true)
	var material0 = _material(view)
	var normals := _front_normals(view)
	check("hay normales de cara a la cámara", normals.size() > 100, str(normals.size()))
	for id in IDS:
		main.set_light(Light.preset(id))
		var p: Dictionary = Light.preset(id)
		check("%s: luces y ambiente con sus valores" % id, view.light.light_color.is_equal_approx(p["color"])
			and is_equal_approx(view.light.light_energy, p["intensidad"])
			and view.light.rotation_degrees.is_equal_approx(Light.rotation(p["giro"], p["altura"]))
			and is_equal_approx(view.back_light.light_energy, p["contraluz"])
			and view.back_light.light_color.is_equal_approx(p["contraluz_color"])
			and is_equal_approx(view.back_light_2.light_energy, p["contraluz"] * p["contraluz_doble"])
			and view.back_light_2.visible == (p["contraluz"] * p["contraluz_doble"] > 0.0)
			and is_equal_approx(view.back_light_2.basis.z.x, -view.back_light.basis.z.x)
			and is_equal_approx(view.back_light_2.basis.z.z, view.back_light.basis.z.z)
			and is_equal_approx(view.environment.ambient_light_energy, p["relleno"])
			and view.environment.ambient_light_color.is_equal_approx(p["relleno_color"]))
		check("%s: se guarda en ajustes y se reconoce" % id, Light.match_preset(Settings.get_preview_light()) == id)
		check("%s: el personaje no cambia" % id, main.body_actions.autosave_text() == text0
			and view.values == values0 and _material(view) == material0)
		var bright := _brightness(view, normals)
		print("  MEDIDA %s: brillo medio estimado %.3f" % [id, bright])
		check("%s: el personaje se ve (brillo ≥ %.2f)" % [id, MIN_BRIGHT], bright >= MIN_BRIGHT, "%.3f" % bright)
	main.set_light(Light.preset("neon"))
	main.set_light(Light.preset("estudio"))
	check("volver a «estudio» restaura todo como al principio", _lights(view) == start, "%s vs %s" % [_lights(view), start])
	check("y el .gmolde sigue igual", main.body_actions.autosave_text() == text0)
	var chosen: Dictionary = Settings.get_preview_light()  # SH.15
	view.set_style_name("semirrealista")
	check("semirrealista: pasa de «estudio» a «héroe»", Light.match_preset(main.preview_light) == "heroe" and view.back_light_2.visible)
	check("y los ajustes guardados no cambian", Settings.get_preview_light() == chosen)
	check("la oclusión, solo con el motor de PC", view.environment.ssao_enabled
		== (RenderingServer.get_current_rendering_method() == "forward_plus"))
	view.set_style_name("anime")
	check("de vuelta al anime: «estudio» y sin oclusión", _lights(view) == start and not view.environment.ssao_enabled)
	main.set_light(Light.preset("dia"))
	view.set_style_name("semirrealista")
	check("si el usuario eligió otra, no se toca", Light.match_preset(main.preview_light) == "dia")
	view.set_style_name("anime")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	main.queue_free()
	await process_frame
	print("RESULTADO: %s" % ("TODO BIEN" if failures == 0 else "%d FALLOS" % failures))
	quit(1 if failures else 0)


func _lights(view) -> Array:
	return [view.light.rotation_degrees, view.light.light_energy, view.light.light_color, view.back_light.visible, view.back_light_2.visible,
		view.back_light.rotation_degrees, view.back_light.light_energy, view.back_light.light_color,
		view.environment.ambient_light_energy, view.environment.ambient_light_color]


func _material(view) -> Material:
	var mesh: MeshInstance3D = view.species.mesh
	return mesh.get_active_material(0)


func _front_normals(view) -> PackedVector3Array:
	var arrays: Array = (view.species.mesh as MeshInstance3D).mesh.surface_get_arrays(0)
	var out := PackedVector3Array()
	for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		if n.z > 0.2:
			out.append(n)
	return out


func _brightness(view, normals: PackedVector3Array) -> float:
	var sum := 0.0
	var env: Environment = view.environment
	var ambient := env.ambient_light_energy * _lum(env.ambient_light_color)
	for n in normals:
		var s := ambient
		for l: DirectionalLight3D in [view.light, view.back_light, view.back_light_2]:
			if l.visible:
				s += l.light_energy * _lum(l.light_color) * maxf(0.0, n.dot(l.transform.basis.z))
		sum += s
	return sum / normals.size()


func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func check(label: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
	print("  %s %s%s" % ["ok   " if ok else "FALLO", label, "" if ok or detail == "" else " (%s)" % detail])
