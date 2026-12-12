extends SceneTree
# Paso M70b (ruta/pasos/M70b_contorno_por_personaje.md): los colores de contorno elegidos (M70) son de cada personaje
# (meta del material de su cuerpo), no del programa. En el estudio se trae un personaje con la cara roja (proyecto en
# user://prueba_m70b/): el principal, sin colores elegidos, sigue con los del estilo; el traído lleva los suyos; y lo
# que se elija después en el principal no llega al traído. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 200 godot --headless --path pruebas/godot -s probar_contorno_personaje.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en body_view.gd, sync_lines, volver a llamar a sync_line_colors solo si hay colores elegidos
# -> falla «el principal conserva su contorno».

const RED := Color(1.0, 0.0, 0.0)
const BLUE := Color(0.0, 0.0, 1.0)

var failures := 0
var checks := 0


func _initialize() -> void:
	var app := ProjectSettings.globalize_path("res://").path_join("../../godot/app").simplify_path()
	var BodyMaterial = load(app.path_join("../addons/creador/body_material.gd"))
	var PresetFile = load(app.path_join("preset_file.gd"))
	var main: Control = load(app.path_join("main.gd")).new()
	root.add_child(main)
	await process_frame
	var view: SubViewportContainer = main.body_view
	var mesh: MeshInstance3D = view.species.mesh
	var outline: ShaderMaterial = (mesh.material_override as ShaderMaterial).get_meta("outline")
	BodyMaterial.set_line_colors(mesh, {})
	view.sync_lines()
	var style_face: Color = outline.get_shader_parameter("face_color")
	check("de partida, el principal sin colores elegidos", BodyMaterial.line_colors_of(mesh).is_empty())

	# Un proyecto con el mismo estilo que el principal y la cara roja.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/proyecto_v1.gmolde"))
	var preset: Dictionary = PresetFile.to_dict("amiga", view, view.values)
	preset["contorno"] = {"cara": [RED.r, RED.g, RED.b]}
	data["personajes"][0]["preset"] = preset
	data["personajes"][0]["piezas"] = []
	DirAccess.make_dir_recursive_absolute("user://prueba_m70b")
	var path := ProjectSettings.globalize_path("user://prueba_m70b/amiga.gmolde")
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data, "\t"))

	var panel = main.studio_panel
	var studio = panel.studio
	check("entra en el estudio", studio.enter(view) == OK)
	panel._on_entered(OK)
	var error: String = await panel.add_character(path)
	check("trae el personaje", error == "" and studio.cast.entries.size() == 1, error)
	if studio.cast.entries.size() == 1:
		var guest: MeshInstance3D = studio.cast.entries[0]["node"].find_children("*", "MeshInstance3D", true, false)[0]
		var guest_line: ShaderMaterial = (guest.material_override as ShaderMaterial).get_meta("outline")
		check("el principal conserva su contorno (cara del estilo)",
			(outline.get_shader_parameter("face_color") as Color).is_equal_approx(style_face)
			and BodyMaterial.line_colors_of(mesh).is_empty(), str(outline.get_shader_parameter("face_color")))
		check("el traído lleva su cara roja", (guest_line.get_shader_parameter("face_color") as Color).is_equal_approx(RED),
			str(guest_line.get_shader_parameter("face_color")))
		BodyMaterial.set_line_colors(mesh, {"cuerpo": BLUE})
		view.sync_line_colors()
		check("lo elegido en el principal llega a él", (outline.get_shader_parameter("outline_color") as Color).is_equal_approx(BLUE))
		check("y no al traído", not (guest_line.get_shader_parameter("outline_color") as Color).is_equal_approx(BLUE)
			and (guest_line.get_shader_parameter("face_color") as Color).is_equal_approx(RED))
	studio.leave()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_m70b"))
	main.free()
	check("todas las comprobaciones", checks == 7, str(checks))  # un error de script no da «TODO BIEN»
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
