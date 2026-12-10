extends SceneTree
# M52 (ruta/pasos/M52_luces_estudio.md): luces de color del estudio (StudioLights y la sección «Luces» del panel).
# - Añadir y quitar; no pasa de MAX_LIGHTS; el color llega a la luz.
# - Arrastre simulado: la luz se mueve en el plano de la cámara (derecha → +x de la cámara, abajo → −y) y nada más.
# - Animación, siempre igual para el mismo tiempo: órbita mueve la posición (misma altura y radio) y no la energía;
#   parpadeo y pulso cambian la energía y no la posición; «ninguna» no cambia nada.
# - Estudio: las luces aparecen al entrar, se van al salir y vuelven al entrar otra vez (solo en la sesión).
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_luces_estudio.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en StudioLights.pose_at, quitar la línea del «pulso» -> «pulso cambia la energía».

const StudioLights := preload("res://../../godot/addons/creador/studio_lights.gd")
const TOL := 0.0001  # PROVISIONAL (M52): metros o energía de diferencia que se toman como «igual» (medido: 0, solo coma flotante)
const MOVED_MIN := 0.01  # PROVISIONAL (M52): lo mínimo que debe cambiar algo animado en 0,5 s (medido: ver MEDIDA)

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
	var parent := Node3D.new()
	root.add_child(parent)
	var lights := StudioLights.new()
	lights.attach(parent)
	for i in StudioLights.MAX_LIGHTS:
		lights.add()
	check("hasta MAX_LIGHTS luces", lights.nodes.size() == StudioLights.MAX_LIGHTS, str(lights.nodes.size()))
	check("no pasa del máximo", lights.add() == -1 and lights.nodes.size() == StudioLights.MAX_LIGHTS)
	lights.remove(1)
	check("quitar una deja una menos", lights.entries.size() == StudioLights.MAX_LIGHTS - 1
		and lights.holder.get_child_count() == StudioLights.MAX_LIGHTS - 1)
	lights.set_color(0, Color(0.1, 0.2, 0.9))
	check("el color llega a la luz", lights.nodes[0].light_color.is_equal_approx(Color(0.1, 0.2, 0.9)))
	var before: Vector3 = lights.nodes[0].position
	var right := Vector3(0, 0, -1)
	var up := Vector3(0, 1, 0)
	lights.drag(0, right, up, Vector2(20, 10), 0.01)
	var want := before + right * 0.2 - up * 0.1
	check("arrastre: se mueve en el plano de la cámara", lights.nodes[0].position.distance_to(want) < TOL,
		str(lights.nodes[0].position))
	_check_mode(lights, "ninguna", false, false)
	_check_mode(lights, "orbita", true, false)
	_check_mode(lights, "parpadeo", false, true)
	_check_mode(lights, "pulso", false, true)
	lights.detach()
	check("detach quita las luces y guarda los datos", not is_instance_valid(parent.get_node_or_null("luces_estudio"))
		and lights.entries.size() == StudioLights.MAX_LIGHTS - 1)
	parent.free()


## Luz 0 con ese modo: qué cambia entre 0,3 s y 0,8 s, y que el mismo tiempo da lo mismo.
func _check_mode(lights: StudioLights, mode: String, moves: bool, dims: bool) -> void:
	lights.set_mode(0, mode)
	lights.step(0.3)
	var a: Vector3 = lights.nodes[0].position
	var ea: float = lights.nodes[0].light_energy
	lights.step(0.8)
	var b: Vector3 = lights.nodes[0].position
	var eb: float = lights.nodes[0].light_energy
	lights.step(0.3)
	check(mode + ": mismo tiempo, mismo resultado", lights.nodes[0].position.distance_to(a) < TOL
		and absf(lights.nodes[0].light_energy - ea) < TOL)
	print("MEDIDA %s: posición %.4f m, energía %.4f" % [mode, a.distance_to(b), absf(ea - eb)])
	check(mode + (" mueve la posición" if moves else " no mueve la posición"), (a.distance_to(b) > MOVED_MIN) == moves)
	check(mode + (" cambia la energía" if dims else " no cambia la energía"), (absf(ea - eb) > MOVED_MIN) == dims)
	if moves:
		var base: Vector3 = lights.entries[0]["position"]
		check(mode + ": misma altura y radio", absf(b.y - base.y) < TOL
			and absf(Vector2(b.x, b.z).length() - Vector2(base.x, base.z).length()) < TOL)
	if dims:
		check(mode + ": la energía no baja a 0", eb > 0.0 and ea > 0.0)


func _check_studio() -> void:
	var main: Control = load(_app("main.gd")).new()
	root.add_child(main)
	await process_frame
	var panel = main.studio_panel
	check("hay panel del estudio", panel != null)
	if panel == null:
		main.free()
		return
	var studio = panel.studio
	check("entra en el estudio", studio.enter(main.body_view) == OK)
	for i in StudioLights.MAX_LIGHTS + 1:
		panel.add_light()
	var holder: Node = main.body_view.viewport.get_node_or_null("luces_estudio")
	check("panel: las luces están en la vista, con el máximo", holder != null
		and holder.get_child_count() == StudioLights.MAX_LIGHTS and panel.light_list.item_count == StudioLights.MAX_LIGHTS)
	panel.light_list.select(2)
	panel.set_light_color(Color.RED)
	panel.set_light_mode("pulso")
	check("panel: color y animación en la luz elegida", studio.lights.nodes[2].light_color == Color.RED
		and studio.lights.entries[2]["mode"] == "pulso")
	var before: Vector3 = studio.lights.nodes[2].position
	panel.drag_light(Vector2(40, 0))
	var moved: Vector3 = studio.lights.nodes[2].position - before
	var camera: Camera3D = main.body_view.viewport.get_camera_3d()
	check("panel: arrastrar a la derecha la mueve hacia la derecha de la cámara",
		moved.length() > MOVED_MIN and moved.normalized().dot(camera.global_basis.x * (-1.0 if main.body_view.camera.mirrored else 1.0)) > 0.99,
		str(moved))
	panel.remove_light()
	check("panel: quitar", studio.lights.nodes.size() == StudioLights.MAX_LIGHTS - 1 and panel.light_list.item_count == StudioLights.MAX_LIGHTS - 1)
	studio.leave()
	check("al salir se van", main.body_view.viewport.get_node_or_null("luces_estudio") == null)
	check("entra otra vez", studio.enter(main.body_view) == OK)
	holder = main.body_view.viewport.get_node_or_null("luces_estudio")
	check("al volver, vuelven las mismas", holder != null and holder.get_child_count() == StudioLights.MAX_LIGHTS - 1)
	studio.leave()
	main.free()
