extends SceneTree
# M39 (ruta/pasos/M39_luces_como_pieza.md): luces como pieza. Una pieza da luz si su «categoria» está en agarres.json
# «luces» (PieceLight): antorcha (omni que parpadea), linterna (foco) y orbe (omni fija).
# - La luz aparece al poner la pieza y desaparece al quitarla; sin pieza de luz (hacha) no hay ninguna.
# - Color, energía, alcance y ángulo son los de la tabla; la luz sale del «punto» (medido aparte, desde el hueso), y el
#   foco mira a «direccion». «Colocar» (set_place) la lleva con la pieza.
# - Parpadeo: la antorcha oscila dentro de su fracción y no baja a 0; el orbe no cambia.
# - Estudio: la luz también está en el personaje horneado (en el mismo sitio) y la del vivo se apaga.
# - .glb: sin piezas de luz sale igual (byte a byte) tras poner y quitar una antorcha; con antorcha puesta no se escribe
#   KHR_lights_punctual (hoy las luces no se exportan; el exportador de Godot sí sabría: ver la ficha).
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_luz_pieza.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en PieceLight.attach, cambiar «punto» (p. ej. sumar 0,1 a y) -> «sale del punto»; sin la línea
# «light.light_color = …» -> «color de la tabla»; sin quitar la luz al quitar la pieza (dejarla en otro padre) -> «desaparece».

const PieceLight := preload("res://../../godot/addons/creador/piece_light.gd")
const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const TORCH := "claude_luces/antorcha"
const LAMP := "claude_luces/linterna"
const ORB := "claude_luces/orbe"
const AXE := "claude_objetos/hacha"
const POINT_MM := 0.1  # PROVISIONAL (M39): distancia máxima entre la luz y el punto de la tabla (medido: ~0,0 mm, solo error de coma flotante)
const AIM_DEG := 0.1  # PROVISIONAL (M39): error máximo de la dirección del foco (medido: ~0,0°)
const OUT_A := "user://prueba_luz_a.glb"
const OUT_B := "user://prueba_luz_b.glb"
const OUT_C := "user://prueba_luz_c.glb"

var failures := 0


func _initialize() -> void:
	var main: Control = load(_app("main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("carga la especie", view.error == "", view.error)
	if failures == 0:
		await _check_view(view)
		_check_glb(view)
		await _check_studio(view)
	main.free()
	for path: String in [OUT_A, OUT_B, OUT_C]:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


static func _app(file: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../godot/app").path_join(file).simplify_path()


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


static func _lights(view) -> Array:
	return view.find_children("*", "Light3D", true, false).filter(func(l: Node) -> bool: return l.is_in_group(PieceLight.GROUP))


## Dónde debe estar la luz según la tabla, calculado desde el hueso (no desde la propia luz).
static func _expected(view, key: String, entry: Dictionary) -> Vector3:
	var holder: BoneAttachment3D = view.accessories[key]
	var skeleton: Skeleton3D = view.species.skeleton
	var p: Array = entry["punto"]
	var bone := skeleton.get_bone_global_pose(skeleton.find_bone(holder.bone_name))
	return skeleton.global_transform * bone * RigidPiece.get_place(holder) * Vector3(p[0], p[1], p[2])


func _put(view, id: String) -> bool:
	var ok: bool = view.set_piece(id.get_base_dir(), id.get_file(), true)
	await process_frame
	return ok


func _drop(view, id: String) -> void:
	view.set_piece(id.get_base_dir(), id.get_file(), false)
	await process_frame


func _check_view(view) -> void:
	check("sin piezas, ninguna luz de pieza", _lights(view).is_empty())
	check("se pone el hacha", await _put(view, AXE))
	check("hacha: no da luz", _lights(view).is_empty())
	await _drop(view, AXE)
	var table: Dictionary = (PieceLight.GRIPS as JSON).data["luces"]["categorias"]
	# antorcha
	check("se pone la antorcha", await _put(view, TORCH))
	var found := _lights(view)
	check("antorcha: una luz", found.size() == 1, str(found.size()))
	if found.size() != 1:
		return
	var light: Light3D = found[0]
	var t: Dictionary = table["antorcha"]
	check("antorcha: es una OmniLight3D", light is OmniLight3D)
	var c: Array = t["color"]
	check("antorcha: color de la tabla", light.light_color.is_equal_approx(Color(c[0], c[1], c[2])), str(light.light_color))
	check("antorcha: alcance de la tabla", is_equal_approx((light as OmniLight3D).omni_range, t["alcance"]))
	check("antorcha: energía base de la tabla", is_equal_approx(light.get_meta("base_energy"), t["energia"]))
	var off := (light.global_position - _expected(view, TORCH, t)).length() * 1000.0
	print("  MEDIDA M39: antorcha, luz al punto de la tabla: %.4f mm" % off)
	check("antorcha: sale del punto (≤ %.1f mm)" % POINT_MM, off <= POINT_MM, "%.4f mm" % off)
	var low := INF
	var high := -INF
	for k in 120:
		await process_frame
		low = minf(low, light.light_energy)
		high = maxf(high, light.light_energy)
	print("  MEDIDA M39: antorcha, energía entre %.3f y %.3f (base %.2f, parpadeo %.2f)" % [low, high, t["energia"], t["parpadeo"]])
	check("antorcha: parpadea", high - low > 0.05 * t["energia"], "%.3f..%.3f" % [low, high])
	check("antorcha: dentro de su fracción y sin apagarse", low >= t["energia"] * (1.0 - t["parpadeo"]) - 0.001 and low > 0.0
		and high <= t["energia"] * (1.0 + t["parpadeo"]) + 0.001)
	# «Colocar» a la otra mano: la luz va con la pieza
	var holder: BoneAttachment3D = view.accessories[TORCH]
	RigidPiece.set_place(holder, "socket_hand_l", RigidPiece.grip_place("socket_hand_l"))
	await process_frame
	var moved := (light.global_position - _expected(view, TORCH, t)).length() * 1000.0
	check("antorcha: con «Colocar» la luz va con la pieza", moved <= POINT_MM, "%.4f mm" % moved)
	await _drop(view, TORCH)
	check("antorcha: la luz desaparece al quitarla", _lights(view).is_empty() and not is_instance_valid(light))
	# linterna
	check("se pone la linterna", await _put(view, LAMP))
	found = _lights(view)
	check("linterna: una luz", found.size() == 1, str(found.size()))
	if found.size() == 1:
		var spot := found[0] as SpotLight3D
		t = table["linterna"]
		check("linterna: es una SpotLight3D", spot != null)
		if spot != null:
			check("linterna: ángulo, alcance y energía de la tabla", is_equal_approx(spot.spot_angle, t["angulo"])
				and is_equal_approx(spot.spot_range, t["alcance"]) and is_equal_approx(spot.light_energy, t["energia"]))
			var d: Array = t["direccion"]
			var holder_l: BoneAttachment3D = view.accessories[LAMP]
			var skeleton: Skeleton3D = view.species.skeleton
			var frame := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(holder_l.bone_name)) \
				* RigidPiece.get_place(holder_l)
			var want := (frame.basis * Vector3(d[0], d[1], d[2])).normalized()
			var got := -spot.global_transform.basis.z.normalized()
			var deg := rad_to_deg(want.angle_to(got))
			print("  MEDIDA M39: linterna, error de la dirección: %.4f°" % deg)
			check("linterna: mira a su dirección (≤ %.1f°)" % AIM_DEG, deg <= AIM_DEG, "%.4f°" % deg)
			var at := (spot.global_position - _expected(view, LAMP, t)).length() * 1000.0
			check("linterna: sale del punto", at <= POINT_MM, "%.4f mm" % at)
	await _drop(view, LAMP)
	check("linterna: desaparece al quitarla", _lights(view).is_empty())
	# orbe
	check("se pone el orbe", await _put(view, ORB))
	found = _lights(view)
	check("orbe: una luz omni fija", found.size() == 1 and found[0] is OmniLight3D and found[0].get_meta("flicker") == 0.0)
	if found.size() == 1:
		var before: float = found[0].light_energy
		for k in 30:
			await process_frame
		check("orbe: la energía no cambia", found[0].light_energy == before and is_equal_approx(before, table["orbe"]["energia"]))
		check("orbe: color de la tabla", found[0].light_color.is_equal_approx(Color(table["orbe"]["color"][0],
			table["orbe"]["color"][1], table["orbe"]["color"][2])))
	await _drop(view, ORB)
	check("orbe: desaparece al quitarlo", _lights(view).is_empty())


func _check_glb(view) -> void:
	check("exporta sin piezas de luz", view.export_glb(OUT_A) == OK)
	view.set_piece(TORCH.get_base_dir(), TORCH.get_file(), true)
	view.set_piece(TORCH.get_base_dir(), TORCH.get_file(), false)
	check("exporta tras poner y quitar la antorcha", view.export_glb(OUT_B) == OK)
	var a := FileAccess.get_file_as_bytes(OUT_A)
	var b := FileAccess.get_file_as_bytes(OUT_B)
	check(".glb sin piezas de luz: igual byte a byte", not a.is_empty() and a == b, "%d / %d bytes" % [a.size(), b.size()])
	view.set_piece(TORCH.get_base_dir(), TORCH.get_file(), true)
	check("exporta con la antorcha puesta", view.export_glb(OUT_C) == OK)
	var c := FileAccess.get_file_as_bytes(OUT_C).get_string_from_ascii()
	check("con antorcha: el .glb no lleva luces (KHR_lights_punctual)", not c.is_empty() and c.find("KHR_lights_punctual") < 0)
	view.set_piece(TORCH.get_base_dir(), TORCH.get_file(), false)


func _check_studio(view) -> void:
	check("se pone el hacha (sin luz) antes que la antorcha: el estudio no debe fallar con ella", await _put(view, AXE))
	check("se pone la antorcha para el estudio", await _put(view, TORCH))
	var studio = load(_app("studio_view.gd")).new()
	check("entra en el estudio", studio.enter(view) == OK)
	if studio.character == null:
		return
	var inside: Array = studio.character.find_children("*", "Light3D", true, false)
	check("estudio: una luz en el personaje horneado", inside.size() == 1, str(inside.size()))
	if inside.size() == 1:
		var t: Dictionary = (PieceLight.GRIPS as JSON).data["luces"]["categorias"]["antorcha"]
		var light: Light3D = inside[0]
		var want := _studio_expected(view, studio, t)
		var off := (light.global_position - want).length() * 1000.0
		print("  MEDIDA M39: estudio, luz al punto de la tabla: %.4f mm" % off)
		check("estudio: sale del punto (≤ %.1f mm)" % POINT_MM, off <= POINT_MM, "%.4f mm" % off)
		var live := _lights(view).filter(func(l: Light3D) -> bool: return not studio.character.is_ancestor_of(l))
		check("estudio: la luz del vivo está apagada (oculta)", live.size() == 1 and not live[0].is_visible_in_tree())
	studio.leave()
	check("estudio: al salir, la luz horneada se va y vuelve la del vivo", _lights(view).size() == 1
		and _lights(view)[0].is_visible_in_tree())
	await _drop(view, TORCH)
	await _drop(view, AXE)


## El punto de la tabla en el personaje horneado, desde el nodo de su anclaje y el sitio de la pieza.
func _studio_expected(view, studio, entry: Dictionary) -> Vector3:
	var holder: BoneAttachment3D = view.accessories[TORCH]
	var node: Node3D = studio.skeleton.get_node(holder.bone_name + "_attachment/" + holder.bone_name)
	var p: Array = entry["punto"]
	return node.global_transform * RigidPiece.get_place(holder) * Vector3(p[0], p[1], p[2])
