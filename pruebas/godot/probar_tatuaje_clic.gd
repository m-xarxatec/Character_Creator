extends SceneTree
# Paso D1c (ruta/pasos/D1c_tatuaje_con_clic.md): colocar un tatuaje con un clic en el cuerpo. Sin ventana.
# - Núcleo (TattooPaint.place_at): el vértice (que mira hacia fuera) más cercano al ancla de cada zona da esa zona con
#   x, y ≈ 0; uno a 5 cm a la derecha y 3 cm arriba del ancla de la espalda da x ≈ 0,05, y ≈ 0,03; la planta del pie no
#   es de ninguna zona.
# - Con pose y Altura cambiadas, un clic (rayo desde la cámara) sobre el ancla del antebrazo da la misma zona.
# - Panel: «Colocar con clic» + clic en la vista (eventos del ratón) mueve el tatuaje elegido en un paso de Deshacer,
#   no emite zone_touched y apaga el modo; un clic fuera de zona no cambia nada y avisa; sin tatuajes, añade uno.
#   Cambiar de herramienta (interfaz B) apaga el modo.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_tatuaje_clic.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en tattoo_paint.gd place_at, «y = d.dot(frame["r"])» en vez de «u» → «a 5 cm a la derecha y
# 3 cm arriba»; sin stop_placing en main.select_tool → «cambiar de herramienta apaga».

const TattooPaint := preload("res://../../godot/addons/creador/tattoo_paint.gd")
const TattooLibrary := preload("res://../../godot/addons/creador/tattoo_library.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const TOL := 0.01  # D1c (aprobado por el usuario el 2026-12-14, medido 9,6 mm): metros entre el sitio del clic y el esperado
const ZONE := "antebrazo_l"
const FLAT := "espalda_alta"  # plana: un punto a unos cm del ancla por su plano sigue sobre la piel (el antebrazo es redondo)

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view: SubViewportContainer = main.body_view
	var mesh: MeshInstance3D = view.species.mesh
	var library := TattooLibrary.shared()
	var base := TattooPaint.base_of(mesh)
	_check_core(base, library["zonas"])
	var panel = main.finish_panel.tattoos
	check("hay sección Tatuajes", panel != null)
	if panel != null:
		await _check_panel(main, view, panel, base, library["zonas"])
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## El vértice más cercano a point (con facing, solo los que miran hacia ahí, como los que ve un clic desde fuera:
## en ojos y boca el más cercano es el de dentro, del párpado o de la bolsa).
static func _nearest(base: Dictionary, point: Vector3, facing := Vector3.ZERO) -> int:
	var best := -1
	var points: PackedVector3Array = base["p"]
	var normals: PackedVector3Array = base["n"]
	for i in points.size():
		if facing != Vector3.ZERO and normals[i].dot(facing) < TattooPaint.FADE[1]:
			continue
		if best < 0 or points[i].distance_squared_to(point) < points[best].distance_squared_to(point):
			best = i
	return best


func _check_core(base: Dictionary, zones: Dictionary) -> void:
	var wrong: Array[String] = []
	var worst := 0.0
	for zone_id: String in zones:
		var frame := TattooPaint.anchor(base, zones, zone_id)
		if frame.is_empty():
			wrong.append(zone_id + " (sin ancla)")
			continue
		var place := TattooPaint.place_at(base, zones, _nearest(base, frame["c"], frame["n"]))
		var off := Vector2(place.get("x", 1.0), place.get("y", 1.0)).length()
		worst = maxf(worst, off)
		if place.get("zona", "") != zone_id or off > TOL:
			wrong.append("%s→%s" % [zone_id, place.get("zona", "{}")])
	print("MEDIDA ancla de cada zona: el más lejos a %.4f m" % worst)
	check("cada zona: su ancla da esa zona y x, y ≈ 0 (%d zonas)" % zones.size(), wrong.is_empty(), str(wrong))
	var frame := TattooPaint.anchor(base, zones, FLAT)
	var aside := TattooPaint.place_at(base, zones, _nearest(base, frame["c"] + frame["r"] * 0.05 + frame["u"] * 0.03, frame["n"]))
	print("MEDIDA a 5 cm a la derecha y 3 cm arriba: x %.4f, y %.4f" % [aside.get("x", 0.0), aside.get("y", 0.0)])
	check("a 5 cm a la derecha y 3 cm arriba (espalda): x ≈ 0,05, y ≈ 0,03", aside.get("zona", "") == FLAT
		and absf(aside["x"] - 0.05) <= TOL and absf(aside["y"] - 0.03) <= TOL, str(aside))
	var sole := 0
	var points: PackedVector3Array = base["p"]
	for i in points.size():
		if points[i].y < points[sole].y:
			sole = i
	check("la planta del pie no es de ninguna zona", TattooPaint.place_at(base, zones, sole).is_empty(),
		str(TattooPaint.place_at(base, zones, sole)))
	check("un vértice que no existe: {}", TattooPaint.place_at(base, zones, -1).is_empty())


## El punto de la pantalla donde se ve ahora (pose y formas) el vértice dado.
static func _screen_of(view: SubViewportContainer, vertex: int) -> Vector2:
	view._refresh_ray()
	var ray = view.zone_ray
	var world: Vector3 = ray.to_world * ray.placed[ray.slot[vertex]]
	return view.camera.unproject_position(world)


func _click(view: SubViewportContainer, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		view._gui_input(event)


func _check_panel(main: Control, view: SubViewportContainer, panel, base: Dictionary, zones: Dictionary) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var editor = main.editor
	var touched := [0]
	view.zone_touched.connect(func(_zone: String) -> void: touched[0] += 1)
	# Sin tatuajes: el clic añade uno.
	BodyMaterial.set_tattoos(mesh, [])
	panel.refresh()
	var anchor_vertex := _nearest(base, TattooPaint.anchor(base, zones, ZONE)["c"])
	panel.place_button.toggled.emit(true)
	check("el botón enciende el modo", panel.is_placing())
	_click(view, _screen_of(view, anchor_vertex))
	var list: Array = BodyMaterial.get_tattoos(mesh)
	check("sin tatuajes, el clic añade uno en esa zona", list.size() == 1 and list[0]["zona"] == ZONE, str(list))
	check("y apaga el modo", not panel.is_placing() and not panel.place_button.button_pressed)
	check("con el modo, el clic no salta a otra parte (zone_touched)", touched[0] == 0)
	# Interfaz B: el panel vive oculto; cambiar de herramienta apaga el modo (main.select_tool).
	panel.place_button.toggled.emit(true)
	main.select_tool("materiales")
	check("cambiar de herramienta apaga «Colocar con clic»", not panel.is_placing() and not view.skin_click.is_valid())
	main.select_tool("cuerpo")
	# Pose y Altura cambiadas: el clic sobre el ancla posada sigue dando su zona y su sitio.
	var values: Dictionary = view.values.duplicate()
	values["height"] = 0.8
	view.set_values(values)
	var skeleton: Skeleton3D = view.species.skeleton
	var arm := skeleton.find_bone("LeftLowerArm")
	skeleton.set_bone_pose_rotation(arm, skeleton.get_bone_pose_rotation(arm) * Quaternion(Vector3.UP, 0.5))
	await process_frame
	list = BodyMaterial.get_tattoos(mesh)
	list[0]["zona"] = "pecho"
	BodyMaterial.set_tattoos(mesh, list)
	panel.refresh()
	var steps: int = editor._undo.size()
	panel.place_button.toggled.emit(true)
	_click(view, _screen_of(view, anchor_vertex))
	list = BodyMaterial.get_tattoos(mesh)
	var off := Vector2(list[0]["x"], list[0]["y"]).length()
	print("MEDIDA clic con pose y Altura: a %.4f m del ancla" % off)
	check("con pose y Altura: misma zona, x, y ≈ 0", list[0]["zona"] == ZONE and off <= TOL, str(list[0]))
	check("un clic = un paso de Deshacer", editor._undo.size() == steps + 1)
	editor.undo()
	check("Deshacer lo devuelve", BodyMaterial.get_tattoos(mesh)[0]["zona"] == "pecho")
	# Fuera de toda zona: nada cambia y avisa.
	var before: Array = BodyMaterial.get_tattoos(mesh)
	panel.place_button.toggled.emit(true)
	panel.on_skin_click(-1)
	check("fuera del cuerpo: nada cambia y avisa", BodyMaterial.get_tattoos(mesh) == before and panel.place_note.visible
		and panel.place_note.text == panel.NO_ZONE and not panel.is_placing())
	# Esc cancela.
	panel.place_button.toggled.emit(true)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	panel._unhandled_key_input(esc)
	check("Esc cancela el modo", not panel.is_placing())
