extends SceneTree
# M11 (ficha ruta/pasos/M11_estudio_poses.md): la pestaña Estudio en la ventana (main.gd + studio_panel.gd).
# Las pestañas de antes, en su sitio; Estudio al final; entrar y salir (vivo, «Tocar zonas», botones de la barra);
# girar un hueso con los deslizadores mueve la pose y respeta su rango; tocar elige hueso; guardar → reposo → abrir da
# la misma pose; formato de la pose (versión, datos rotos, nombre); el PNG tiene fondo transparente. Con ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --path pruebas/godot -s probar_estudio_pestana.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en JointLimits.set_own_degrees, no recortar (compose(angles, …)) -> falla «respeta el límite»;
# en PoseFile.build, "huesos": {} -> falla «abrir da la misma pose»; en StudioView.save_png, poner
# view.viewport.transparent_bg = false -> falla «esquinas transparentes».

const OLD_PAGES := ["Cuerpo", "Cara y ojos", "Pelo", "Ropa", "Accesorios", "Estilo"]
const OLD_BAR := OLD_PAGES + ["Taller de Assets"]
const JOINT_MAX := 0.0001  # PROVISIONAL (M11): metros entre articulaciones de la misma pose (como probar_estudio)
const MOVED_MIN := 0.05  # PROVISIONAL (M11): metros que se mueve la mano al doblar el codo 90°
const DEG_TOL := 0.05  # PROVISIONAL (M11): grados entre lo pedido y lo leído en un hueso
const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (F46: ~1,3 s)
const POSE_NAME := "prueba_m11"
const PNG := "user://m11/estudio.png"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()


func _initialize() -> void:
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	var PoseFile: GDScript = load(godot_dir.path_join("addons/creador/pose_file.gd"))
	_check_tabs(main)
	main.body_view.set_touch_zones(true)
	var bar: TabBar = main.top_bar.tab_bar
	bar.current_tab = OLD_BAR.size()
	var frames := 0
	while not main.studio_panel.is_open() and frames < ENTER_FRAMES:
		await process_frame
		frames += 1
	print("  MEDIDA M11: entrar en el estudio: %d fotogramas" % frames)
	_check_entered(main)
	if main.studio_panel.is_open():
		for f in 3:  # la cámara encuadra
			await process_frame
		_check_turn(main.studio_panel)
		_check_pick(main.studio_panel)
		_check_pose_file(main.studio_panel, PoseFile)
		await _check_png(main.studio_panel)
	_check_format(PoseFile)
	bar.current_tab = 0
	_check_left(main)
	bar.current_tab = OLD_BAR.size() - 1
	check("el Taller sigue en su sitio", main.workshop_page.visible and not main.character_page.visible)
	bar.current_tab = 0
	DirAccess.remove_absolute(PoseFile.path_for(POSE_NAME))
	DirAccess.remove_absolute(PNG)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_tabs(main) -> void:
	var pages: Array = []
	for i in main.tabs.get_tab_count():
		pages.append(main.tabs.get_tab_title(i))
	check("las páginas de antes, en su sitio, y Estudio al final", pages == OLD_PAGES + ["Estudio"], str(pages))
	var bar: TabBar = main.top_bar.tab_bar
	var titles: Array = []
	for i in bar.get_tab_count():
		titles.append(bar.get_tab_title(i))
	check("arriba, las de antes en su sitio y Estudio tras el Taller", titles == OLD_BAR + ["Estudio"], str(titles))


func _check_entered(main) -> void:
	var studio = main.studio_panel.studio
	check("entrar pone el horneado en la vista", studio.character != null and studio.character.is_visible_in_tree())
	check("el vivo, oculto", not main.body_view.species.scene.visible)
	check("la página es la del estudio", main.tabs.get_current_tab_control().get_child(0) == main.studio_panel
		and main.studio_panel.is_visible_in_tree())
	check("en el estudio no se tocan zonas", not main.body_view.touch_zones)
	check("sin «Probar huesos» ni animaciones (mueven el vivo)", not main.body_actions.bones_button.visible
		and not main.body_actions.animation_list.visible)


func _check_turn(panel) -> void:
	var studio = panel.studio
	var skeleton: Skeleton3D = studio.skeleton
	var elbow := skeleton.find_bone("LeftLowerArm")
	var hand := skeleton.find_bone("LeftHand")
	panel.select_bone(elbow)
	check("elegir el codo pone su rango en los deslizadores", panel.sliders[1].min_value == -145.0
		and panel.sliders[1].max_value == 0.0, "%s..%s" % [panel.sliders[1].min_value, panel.sliders[1].max_value])
	var before: Vector3 = studio._posed_heads()[hand]
	var hand_local := skeleton.get_bone_pose_rotation(hand)
	panel.sliders[1].value = -90.0  # como el usuario: el deslizador gira el hueso
	var moved: float = before.distance_to(studio._posed_heads()[hand])
	print("  MEDIDA M11: la mano se mueve %.3f m al doblar el codo 90°" % moved)
	check("doblar el codo mueve la mano", moved >= MOVED_MIN, "%.3f m" % moved)
	var got: Vector3 = studio.own_degrees(elbow)
	check("el codo queda en lo pedido", got.distance_to(Vector3(0, -90, 0)) <= DEG_TOL, str(got))
	check("la mano le sigue (su giro local no cambia)", skeleton.get_bone_pose_rotation(hand).is_equal_approx(hand_local))
	var limit: Dictionary = studio.bone_limit(elbow)
	for wanted: Vector3 in [Vector3(0, -200, 0), Vector3(0, 40, 0), Vector3(120, -30, 50)]:
		panel.turn_to(wanted)
		got = studio.own_degrees(elbow)
		var inside := true
		for i in 3:
			var bounds: Array = limit["xyz"[i]]
			inside = inside and got[i] >= bounds[0] - DEG_TOL and got[i] <= bounds[1] + DEG_TOL
		check("respeta el límite del codo con %s" % wanted, inside, str(got))
	var JointLimits: GDScript = load(godot_dir.path_join("addons/creador/joint_limits.gd"))
	var worst := 0.0
	var samples := 0
	for bone_name: String in ["LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightLowerLeg", "Head", "Spine", "Hips"]:
		var row: Dictionary = JointLimits.dial_limit(studio.view.joint_limits, bone_name, true)
		for k in 20:
			var angles := Vector3()
			for i in 3:
				var bounds: Array = row["xyz"[i]]
				angles[i] = lerpf(bounds[0], bounds[1], fmod(0.37 * (k + 1) * (i + 2), 1.0)) * 0.9
			var axis: Vector3 = JointLimits.AXES[row["giro"]]
			if (angles - axis * angles.dot(axis)).length() >= JointLimits.MAX_SWING:
				continue  # fuera del dominio de compose (balanceo hasta MAX_SWING): solo en la cadera, sin fila
			samples += 1
			worst = maxf(worst, JointLimits.degrees(JointLimits.compose(angles, row), row).distance_to(angles))
	print("  MEDIDA M11: compose → degrees, peor diferencia %.5f° en %d giros" % [worst, samples])
	check("compose es lo contrario de degrees", worst <= DEG_TOL and samples >= 120, "%.5f°, %d giros" % [worst, samples])
	panel.turn_to(Vector3(0, -90, 0))


func _check_pick(panel) -> void:
	var studio = panel.studio
	var elbow: int = studio.skeleton.find_bone("LeftLowerArm")
	var ends: PackedVector2Array = studio.segments()[elbow]
	var picked: int = studio.pick_bone((ends[0] + ends[1]) / 2.0)
	check("tocar el antebrazo izquierdo lo elige", picked == elbow, studio.skeleton.get_bone_name(picked) if picked >= 0 else "-1")
	check("tocar lejos de todo no elige nada", studio.pick_bone(Vector2(2, 2)) == -1)


func _check_pose_file(panel, PoseFile: GDScript) -> void:
	var studio = panel.studio
	var posed: PackedVector3Array = studio._posed_heads()
	check("guardar la pose", panel.save_pose("Prueba M11") == OK and FileAccess.file_exists(PoseFile.path_for(POSE_NAME)),
		PoseFile.path_for("Prueba M11"))
	check("aparece en la lista de poses", POSE_NAME in PoseFile.list())
	panel.reset_pose()
	check("«Pose de reposo» vuelve a la pose T", _gap(posed, studio._posed_heads()) > MOVED_MIN)
	check("abrir la pose", panel.open_pose(POSE_NAME) == OK)
	var gap := _gap(posed, studio._posed_heads())
	print("  MEDIDA M11: guardar → reposo → abrir: %.7f m" % gap)
	check("abrir da la misma pose", gap <= JOINT_MAX, "%.7f m" % gap)


func _check_format(PoseFile: GDScript) -> void:
	var text := FileAccess.get_file_as_string(PoseFile.path_for(POSE_NAME))
	var pose: Dictionary = PoseFile.from_text(text)
	check("el archivo dice su formato y su versión", pose.get("formato") == "gamemolde-pose" and pose.get("version") == 1
		and pose.get("especie") == "humana" and not pose.get("huesos", {}).is_empty(), text.left(80))
	var data: Dictionary = JSON.parse_string(text)
	data["version"] = 2
	check("una versión más nueva no se abre", PoseFile.from_text(JSON.stringify(data)).is_empty())
	data["version"] = 1
	data["huesos"] = {"Head": [0, 0, 0]}
	check("unos huesos rotos no se abren", PoseFile.from_text(JSON.stringify(data)).is_empty())
	data["huesos"] = {}
	check("la pose T (sin huesos) sí se abre", not PoseFile.from_text(JSON.stringify(data)).is_empty())
	check("nombre de archivo seguro", PoseFile.safe_name("Saludo Ñu/../x") == "saludo__u_.._x".replace(".", "_")
		and PoseFile.safe_name("  ") == "", PoseFile.safe_name("Saludo Ñu/../x"))


func _check_png(panel) -> void:
	var studio = panel.studio
	var error: Error = await studio.save_png(PNG)
	var image := Image.load_from_file(ProjectSettings.globalize_path(PNG)) if error == OK else null
	check("guardar la imagen", image != null, error_string(error))
	if image == null:
		return
	var w := image.get_width() - 1
	var h := image.get_height() - 1
	var corners := [image.get_pixel(0, 0).a, image.get_pixel(w, 0).a, image.get_pixel(0, h).a, image.get_pixel(w, h).a]
	check("esquinas transparentes", corners.max() == 0.0, str(corners))
	var chest: Vector2 = studio.view.camera.unproject_position(studio._posed_heads()[studio.skeleton.find_bone("Chest")])
	var alpha := image.get_pixelv(chest.round()).a
	print("  MEDIDA M11: imagen %dx%d, alfa en el pecho %.3f" % [w + 1, h + 1, alpha])
	check("el personaje, opaco", alpha == 1.0, "%.3f" % alpha)


func _check_left(main) -> void:
	var studio = main.studio_panel.studio
	check("volver a Cuerpo saca del estudio", studio.character == null and main.body_view.species.scene.visible)
	check("vuelve «Tocar zonas» como estaba", main.body_view.touch_zones)
	check("vuelven «Probar huesos» y las animaciones", main.body_actions.bones_button.visible
		and main.body_actions.animation_list.visible)
	check("la pose se queda para la próxima vez", not studio.pose["huesos"].is_empty())


## La mayor distancia entre dos listas de articulaciones.
func _gap(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst
