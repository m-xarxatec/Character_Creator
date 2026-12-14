extends SceneTree
# M53 (ruta/pasos/M53_escena_estudio.md): la escena del estudio, versión básica (StudioScene, StudioCast y la sección
# «Escena» del panel).
# - Núcleo: objetos (añadir, quitar, máximo, tamaño, color, sitio, giro), fondo (transparente, liso, degradado), cada
#   efecto enciende lo suyo (niebla, desenfoque, viñeteado) y detach lo devuelve todo como estaba.
# - Estudio: traer un personaje de pruebas/godot/datos/proyecto_v1.gmolde, con el pelo «base/hair» en vez de su coleta
#   (que ya no existe), en user://prueba_m53/ (con su piel y su pelo, con la pose del
#   principal), el vivo vuelve igual (preset, valores y piezas), máximo (Android simulado), colocar, quitar, y al salir
#   no queda nada en la vista; al volver, los objetos siguen y los personajes no.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_escena_estudio.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en StudioCast.add, quitar «_restore(view, before)» -> «el vivo vuelve igual».
# D2c: el traído lleva un aro en el septum y el vivo una bolita en el labio. Que detecta el fallo: en StudioCast._put,
# quitar «view.set_piercings» -> «el traído lleva sus piercings».

const StudioScene := preload("res://../../godot/addons/creador/studio_scene.gd")
const TOL := 0.0001  # PROVISIONAL (M53): metros, grados o color que se toman como «igual» (medido: 0, solo coma flotante)
const POSE_TOL := 0.01  # PROVISIONAL (M53): diferencia (1 − |q·q'|) entre la pose copiada y la del principal (medido: ver MEDIDA)

var failures := 0


func _initialize() -> void:
	_check_core()
	await _check_studio()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


static func _app(file: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../godot/app").path_join(file).simplify_path()


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_core() -> void:
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	root.add_child(viewport)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var before := _environment_state(environment, viewport, world)
	var scene := StudioScene.new()
	scene.attach(viewport, environment, world)
	for i in StudioScene.MAX_PROPS:
		scene.add_prop(StudioScene.SHAPES.keys()[i % StudioScene.SHAPES.size()])
	check("hasta MAX_PROPS objetos", scene.nodes.size() == StudioScene.MAX_PROPS, str(scene.nodes.size()))
	check("no pasa del máximo", scene.add_prop("cubo") == -1 and scene.nodes.size() == StudioScene.MAX_PROPS)
	check("forma desconocida: nada", scene.add_prop("silla") == -1)
	scene.remove_prop(1)
	check("quitar uno deja uno menos", scene.props.size() == StudioScene.MAX_PROPS - 1
		and scene.holder.get_child_count() == StudioScene.MAX_PROPS - 1)
	scene.set_prop(0, "size", 0.8)
	scene.set_prop(0, "color", Color(0.9, 0.1, 0.1))
	scene.set_prop(0, "position", Vector3(1.0, 0.0, -2.0))
	scene.set_prop(0, "turn", 45.0)
	var node: MeshInstance3D = scene.nodes[0]
	check("tamaño, sitio (apoyado en el suelo) y giro llegan al objeto", node.scale.is_equal_approx(Vector3.ONE * 0.8)
		and node.position.distance_to(Vector3(1.0, 0.4, -2.0)) < TOL and absf(node.rotation_degrees.y - 45.0) < TOL,
		"%s %s" % [node.position, node.rotation_degrees])
	check("el color llega al material", (node.mesh.material as StandardMaterial3D).albedo_color.is_equal_approx(Color(0.9, 0.1, 0.1)))
	scene.set_background("liso", Color.ORANGE, Color.BLACK)
	check("fondo liso: color y vista opaca", environment.background_mode == Environment.BG_COLOR
		and environment.background_color == Color.ORANGE and not viewport.transparent_bg)
	scene.set_background("degradado", Color.RED, Color.BLUE)
	var sky_material := environment.sky.sky_material as ShaderMaterial if environment.sky != null else null
	check("fondo degradado: cielo con los dos colores", environment.background_mode == Environment.BG_SKY
		and sky_material != null and sky_material.get_shader_parameter("top_color") == Color.RED
		and sky_material.get_shader_parameter("bottom_color") == Color.BLUE and not viewport.transparent_bg)
	scene.set_background("transparente", Color.RED, Color.BLUE)
	check("fondo transparente: como antes", _environment_state(environment, viewport, world) == before)
	scene.set_background("degradado", Color.RED, Color.BLUE)
	scene.set_effect("niebla", true)
	check("niebla: enciende la niebla", environment.fog_enabled and environment.fog_mode == Environment.FOG_MODE_EXPONENTIAL
		and is_equal_approx(environment.fog_density, StudioScene.FOG_DENSITY))
	scene.set_effect("niebla", false)
	check("niebla apagada: apagada", not environment.fog_enabled)
	scene.set_effect("desenfoque", true)
	scene.set_focus(3.0)
	var dof := world.camera_attributes as CameraAttributesPractical
	check("desenfoque: cerca y lejos alrededor del enfoque", dof != null and dof.dof_blur_far_enabled
		and dof.dof_blur_near_enabled and is_equal_approx(dof.dof_blur_far_distance, 3.0 + StudioScene.FOCUS_MARGIN)
		and is_equal_approx(dof.dof_blur_near_distance, 3.0 - StudioScene.FOCUS_MARGIN))
	scene.set_effect("desenfoque", false)
	check("desenfoque apagado: sin atributos", world.camera_attributes == null)
	scene.set_effect("vineteado", true)
	check("viñeteado: hay cuadrado a pantalla completa", scene.holder.get_node_or_null("vineteado") != null)
	scene.set_effect("vineteado", false)
	check("viñeteado apagado: se va", scene.holder.get_node_or_null("vineteado") == null)
	for effect: String in StudioScene.EFFECTS:
		scene.set_effect(effect, true)
	scene.detach()
	check("detach: sin nodos y el Environment como antes", viewport.get_node_or_null("escena_estudio") == null
		and _environment_state(environment, viewport, world) == before)
	check("detach guarda los datos", scene.props.size() == StudioScene.MAX_PROPS - 1 and scene.effects["niebla"]
		and scene.background["mode"] == "degradado")
	scene.attach(viewport, environment, world)
	check("attach otra vez: vuelve todo", scene.nodes.size() == StudioScene.MAX_PROPS - 1 and environment.fog_enabled
		and world.camera_attributes != null and scene.holder.get_node_or_null("vineteado") != null
		and environment.background_mode == Environment.BG_SKY)
	scene.detach()
	viewport.free()


## proyecto_v1.gmolde con el pelo del pack base (su coleta ya no está en ningún pack).
static func _project_with_hair() -> String:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/proyecto_v1.gmolde"))
	data["personajes"][0]["piezas"][0]["pack"] = "base"
	data["personajes"][0]["piezas"][0]["pieza"] = "hair"
	data["personajes"][0]["preset"]["piercings"] = [{"tipo": "aro", "punto": "septum"}]  # D2c
	DirAccess.make_dir_recursive_absolute("user://prueba_m53")
	var path := ProjectSettings.globalize_path("user://prueba_m53/amiga.gmolde")
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data, "\t"))
	return path


static func _environment_state(environment: Environment, viewport: SubViewport, world: WorldEnvironment) -> Array:
	return [environment.background_mode, environment.background_color, environment.sky, environment.fog_enabled,
		environment.fog_density, environment.fog_mode, environment.fog_light_color, environment.fog_sky_affect,
		environment.reflected_light_source, viewport.transparent_bg, world.camera_attributes]


## El estado del vivo que tiene que volver igual: preset (texto), valores y piezas.
static func _live_state(view: SubViewportContainer) -> Array:
	var preset_file: GDScript = load(_app("preset_file.gd"))
	var project_io: GDScript = load(_app("project_io.gd"))
	return [preset_file.to_text("", view, view.values), view.values.duplicate(), project_io.undo_state(view)]


func _check_studio() -> void:
	var main: Control = load(_app("main.gd")).new()
	root.add_child(main)
	await process_frame
	var panel = main.studio_panel
	var view: SubViewportContainer = main.body_view
	check("hay panel del estudio", panel != null)
	if panel == null:
		main.free()
		return
	var studio = panel.studio
	var world_pose: GDScript = load(ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador/world_pose.gd").simplify_path())
	check("entra en el estudio", studio.enter(view) == OK)
	panel._on_entered(OK)
	world_pose.turn(studio.skeleton, studio.skeleton.find_bone("LeftUpperArm"), Vector3.FORWARD, 0.6)
	view.set_piercings([{"tipo": "bolita", "punto": "labio"}])  # D2c: el vivo, con uno distinto del traído
	var live := _live_state(view)
	var live_piercings: int = view.piercing_meshes.size()
	var editor_values: Dictionary = main.editor.values.duplicate()
	var project := _project_with_hair()
	var started := Time.get_ticks_msec()
	var error: String = await panel.add_character(project)
	print("MEDIDA traer un personaje: %d ms" % (Time.get_ticks_msec() - started))
	check("trae el personaje", error == "" and studio.cast.entries.size() == 1, error)
	if studio.cast.entries.is_empty():
		main.free()
		return
	var entry: Dictionary = studio.cast.entries[0]
	check("el vivo vuelve igual (preset, valores y piezas)", _live_state(view) == live)
	check("el vivo vuelve con sus piercings (D2c)", view.piercing_meshes.size() == live_piercings and live_piercings == 1
		and view.piercings[0]["punto"] == "labio", str(view.piercing_meshes.size()))
	var pierced: Array = (entry["node"] as Node).find_children("piercing_*", "MeshInstance3D", true, false)
	check("el traído lleva sus piercings (D2c)", pierced.size() == 1 and String(pierced[0].name).contains("aro"),
		str(pierced.map(func(m: Node) -> String: return m.name)))
	check("el editor no cambia", main.editor.values == editor_values)
	var body: MeshInstance3D = entry["node"].find_children("*", "MeshInstance3D", true, false)[0]
	var skin: Color = (body.material_override as ShaderMaterial).get_shader_parameter("skin_color")
	check("el traído lleva la piel del proyecto", skin.is_equal_approx(Color(0.8, 0.62, 0.5)), str(skin))
	check("el traído lleva su pelo (banda del pelo)", entry["hair"].size() == 1, str(entry["hair"].size()))
	check("está en la vista, a un lado", view.viewport.get_node_or_null("personajes_estudio") != null
		and absf(entry["node"].position.x) > 0.5)
	var arm: String = "LeftUpperArm"
	var mine: Quaternion = world_pose.all_deltas(studio.skeleton)[arm]
	var copied: Quaternion = world_pose.all_deltas(entry["skeleton"])[arm]
	var gap := 1.0 - absf(mine.dot(copied))
	print("MEDIDA pose copiada: %.6f" % gap)
	check("lleva la pose del principal", gap < POSE_TOL and mine.get_angle() > 0.3)
	var platform: GDScript = load(_app("platform.gd"))
	platform.simulated = "android"
	error = await panel.add_character(project)
	check("android: como mucho 1 personaje más", error != "" and studio.cast.entries.size() == 1, error)
	panel.set_effect("desenfoque", true)
	check("android: sin desenfoque", not studio.scene.effects["desenfoque"])
	platform.simulated = ""
	panel.item_list.select(0)
	panel.place_item(1.5, -0.5, 30.0)
	check("colocar y girar el personaje", entry["node"].position.distance_to(Vector3(1.5, 0.0, -0.5)) < TOL
		and absf(entry["node"].rotation_degrees.y - 30.0) < TOL)
	for i in StudioScene.MAX_PROPS + 1:
		panel.add_prop("cubo")
	check("panel: objetos con el máximo", studio.scene.nodes.size() == StudioScene.MAX_PROPS
		and panel.item_list.item_count == 1 + StudioScene.MAX_PROPS)
	panel.set_background("liso")
	panel.set_effect("niebla", true)
	panel.set_effect("desenfoque", true)
	panel.set_effect("vineteado", true)
	check("panel: fondo y efectos en la vista", not view.viewport.transparent_bg and view.environment.fog_enabled
		and studio.scene.attributes != null and studio.scene.vignette != null)
	panel._process(0.016)
	check("panel: enfoca al principal", absf(studio.scene.focus - view.viewport.get_camera_3d().global_position.distance_to(
		studio.skeleton.global_transform * studio.skeleton.get_bone_global_pose(studio.skeleton.find_bone("Hips")).origin)) < TOL)
	panel.item_list.select(0)
	panel.remove_item()
	check("panel: quitar el personaje", studio.cast.entries.is_empty()
		and panel.item_list.item_count == StudioScene.MAX_PROPS)
	await panel.add_character(project)
	studio.leave()
	var world: WorldEnvironment = view.viewport.find_children("*", "WorldEnvironment", false, false)[0]
	check("al salir no queda nada", view.viewport.get_node_or_null("escena_estudio") == null
		and view.viewport.get_node_or_null("personajes_estudio") == null and studio.cast.entries.is_empty()
		and view.viewport.transparent_bg and not view.environment.fog_enabled and world.camera_attributes == null)
	check("al salir, el vivo igual y a la vista", _live_state(view) == live and view.species.scene.visible)
	check("entra otra vez", studio.enter(view) == OK)
	panel._on_entered(OK)
	var holder: Node = view.viewport.get_node_or_null("escena_estudio")
	check("al volver, los objetos y el fondo siguen; los personajes no", holder != null
		and studio.scene.nodes.size() == StudioScene.MAX_PROPS and not view.viewport.transparent_bg
		and panel.item_list.item_count == StudioScene.MAX_PROPS)
	studio.leave()
	main.free()
