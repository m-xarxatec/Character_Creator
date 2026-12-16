extends SceneTree
# M39b (ruta/pasos/M39b_luces_en_glb.md): las luces de las piezas (antorcha, linterna y orbe) salen en el .glb.
# - Sin piezas de luz: el .glb sale igual byte a byte tras poner y quitar una antorcha.
# - Con las tres (antorcha en la mano derecha, linterna en la izquierda, orbe en la cabeza, un hueso que no es anclaje):
#   KHR_lights_punctual en extensionsUsed, una luz por pieza, hija del nodo de su anclaje o de su hueso, con el color
#   (lineal, como lo escribe Godot), la intensidad (= energía de la tabla, aunque la luz del editor esté a media
#   oscilación), el alcance y el cono del foco. En un anclaje, en su sitio (sitio de la pieza × «punto») y el foco
#   mirando a su «direccion»; en la cabeza, a la distancia de su hueso que toca.
# - Volver a importar el .glb en Godot da tres Light3D con esos datos. Con «Optimizado para juego» (M40), también.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_luces_glb.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: sin «PieceLight.hang(…)» en GlbExporter.after_bake -> «KHR_lights_punctual» y todo lo demás;
# en PieceLight.read, «light.light_energy» en vez de la energía base -> «intensidad».

const PieceLight := preload("res://../../godot/addons/creador/piece_light.gd")
const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const TORCH := "claude_luces/antorcha"
const LAMP := "claude_luces/linterna"
const ORB := "claude_luces/orbe"
const OUT_A := "user://prueba_luces_glb_a.glb"
const OUT_B := "user://prueba_luces_glb_b.glb"
const OUT_C := "user://prueba_luces_glb_c.glb"
const OUT_D := "user://prueba_luces_glb_d.glb"
const POINT_MM := 0.1  # PROVISIONAL: luz al sitio que toca, en un anclaje
const ANGLE_DEG := 0.1  # PROVISIONAL: dirección del foco
const ORB_HEAD := Transform3D(Basis(), Vector3(0.0, 0.3, 0.05))  # el orbe, sobre la cabeza

var failures := 0


func _initialize() -> void:
	var main: Control = load(_app("main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("carga la especie", view.error == "", view.error)
	if failures == 0:
		_check_no_lights(view)
		if await _put_all(view):
			_check_glb(view, OUT_C, false)
			_check_glb(view, OUT_D, true)
			_check_reimport(view)
	main.free()
	for path: String in [OUT_A, OUT_B, OUT_C, OUT_D]:
		for extra: String in [".glb", ".tres", ".tscn"]:
			DirAccess.remove_absolute(path.get_basename() + extra)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit()


static func _app(file: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../godot/app").path_join(file).simplify_path()


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


static func _table(key: String) -> Dictionary:
	return (PieceLight.GRIPS as JSON).data["luces"]["categorias"][key.get_file()]


func _check_no_lights(view) -> void:
	check("exporta sin piezas", view.export_glb(OUT_A) == OK)
	view.set_piece(TORCH.get_base_dir(), TORCH.get_file(), true)
	view.set_piece(TORCH.get_base_dir(), TORCH.get_file(), false)
	check("exporta tras poner y quitar la antorcha", view.export_glb(OUT_B) == OK)
	var a := FileAccess.get_file_as_bytes(OUT_A)
	var b := FileAccess.get_file_as_bytes(OUT_B)
	check("sin piezas de luz: igual byte a byte", not a.is_empty() and a == b, "%d / %d bytes" % [a.size(), b.size()])
	check("sin piezas de luz: sin KHR_lights_punctual", not _json(OUT_A).get("extensionsUsed", []).has("KHR_lights_punctual"))


## Antorcha en la mano derecha, linterna en la izquierda y orbe en la cabeza. La antorcha, a media oscilación.
func _put_all(view) -> bool:
	for key: String in [TORCH, LAMP, ORB]:
		if not view.set_piece(key.get_base_dir(), key.get_file(), true):
			check("se pone " + key, false)
			return false
	RigidPiece.set_place(view.accessories[LAMP], "socket_hand_l", RigidPiece.grip_place("socket_hand_l"))
	RigidPiece.set_place(view.accessories[ORB], "Head", ORB_HEAD)
	await process_frame
	var torch: Light3D = view.accessories[TORCH].get_meta("light")
	torch.light_energy = 0.1  # como si estuviera parpadeando: el .glb lleva la de la tabla
	check("se ponen las tres piezas de luz", true)
	return true


func _check_glb(view, path: String, game: bool) -> void:
	var tag := "juego: " if game else ""
	var job: Dictionary = view.start_export(true, false, false, false, game)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	check(tag + "exporta con las tres", view.finish_export(job, path) == OK)
	var gltf := _json(path)
	check(tag + "KHR_lights_punctual en extensionsUsed", gltf.get("extensionsUsed", []).has("KHR_lights_punctual"))
	var lights: Array = gltf.get("extensions", {}).get("KHR_lights_punctual", {}).get("lights", [])
	check(tag + "tres luces", lights.size() == 3, str(lights.size()))
	var nodes: Array = gltf.get("nodes", [])
	var parent := {}
	for i in nodes.size():
		for child: Variant in nodes[i].get("children", []):
			parent[int(child)] = i
	var found := {}
	for i in nodes.size():
		var ext: Dictionary = nodes[i].get("extensions", {}).get("KHR_lights_punctual", {})
		if ext.has("light"):
			found[nodes[i]["name"]] = {"node": nodes[i], "light": lights[int(ext["light"])] if int(ext["light"]) < lights.size() else {},
				"parent": nodes[parent[i]]["name"] if parent.has(i) else ""}
	check(tag + "una luz por pieza", found.size() == 3, str(found.keys()))
	var want_parent := {TORCH: "socket_hand_r", LAMP: "socket_hand_l", ORB: "Head"}
	for key: String in [TORCH, LAMP, ORB]:
		var name: String = RigidPiece.meshes(view.accessories[key])[0].name + "_luz"
		if not found.has(name):
			check(tag + key + ": su luz en el .glb", false, name)
			continue
		_check_light(view, key, found[name], want_parent[key], tag)


func _check_light(view, key: String, entry: Dictionary, want_parent: String, tag: String) -> void:
	var t := _table(key)
	var light: Dictionary = entry["light"]
	check(tag + key + ": hija de " + want_parent, entry["parent"] == want_parent, entry["parent"])
	check(tag + key + ": tipo", light.get("type") == ("spot" if t["tipo"] == "spot" else "point"), str(light.get("type")))
	var c: Array = t["color"]
	var linear := Color(c[0], c[1], c[2]).srgb_to_linear()
	var got: Array = light.get("color", [1.0, 1.0, 1.0])
	check(tag + key + ": color (lineal)", Color(got[0], got[1], got[2]).is_equal_approx(linear), str(got))
	check(tag + key + ": intensidad = energía de la tabla", is_equal_approx(light.get("intensity", -1.0), t["energia"]),
		str(light.get("intensity")))
	check(tag + key + ": alcance", is_equal_approx(light.get("range", -1.0), t["alcance"]), str(light.get("range")))
	if t["tipo"] == "spot":
		var outer: float = light.get("spot", {}).get("outerConeAngle", -1.0)
		check(tag + key + ": cono del foco", absf(outer - deg_to_rad(t["angulo"])) < 1e-5, str(outer))
	var node: Dictionary = entry["node"]
	var tr: Array = node.get("translation", [0.0, 0.0, 0.0])
	var at := Vector3(tr[0], tr[1], tr[2])
	var holder: BoneAttachment3D = view.accessories[key]
	var p: Array = t["punto"]
	var want: Vector3 = RigidPiece.get_place(holder) * Vector3(p[0], p[1], p[2])
	if want_parent.begins_with("socket_"):
		var off := (at - want).length() * 1000.0
		print("  MEDIDA M39b: %s%s, luz al sitio de la pieza × punto: %.4f mm" % [tag, key, off])
		check(tag + key + ": en su sitio (≤ %.1f mm)" % POINT_MM, off <= POINT_MM, "%.4f mm" % off)
	else:  # un hueso del perfil: sale con otros ejes; la distancia al hueso no cambia
		var off := absf(at.length() - want.length()) * 1000.0
		print("  MEDIDA M39b: %s%s, distancia al hueso: %.4f mm" % [tag, key, off])
		check(tag + key + ": a su distancia del hueso (≤ %.1f mm)" % POINT_MM, off <= POINT_MM, "%.4f mm" % off)
	if t["tipo"] == "spot":
		var r: Array = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
		var forward := -(Basis(Quaternion(r[0], r[1], r[2], r[3])).z)
		var d: Array = t["direccion"]
		var aim := (RigidPiece.get_place(holder).basis * Vector3(d[0], d[1], d[2])).normalized()
		var angle := rad_to_deg(forward.angle_to(aim))
		print("  MEDIDA M39b: %s%s, dirección del foco: %.4f°" % [tag, key, angle])
		check(tag + key + ": el foco mira a su dirección (≤ %.1f°)" % ANGLE_DEG, angle <= ANGLE_DEG, "%.4f°" % angle)


## Volver a importar el .glb: tres Light3D con los datos de la tabla.
func _check_reimport(view) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	check("vuelve a importar el .glb", document.append_from_file(OUT_C, state) == OK)
	var scene := document.generate_scene(state)
	if scene == null:
		check("genera la escena", false)
		return
	var lights := {}
	for light: Light3D in scene.find_children("*", "Light3D", true, false):
		lights[String(light.name)] = light
	check("al importar: tres Light3D", lights.size() == 3, str(lights.keys()))
	for key: String in [TORCH, LAMP, ORB]:
		var t := _table(key)
		var light: Light3D = lights.get(RigidPiece.meshes(view.accessories[key])[0].name + "_luz")
		if light == null:
			check("al importar: " + key, false)
			continue
		var c: Array = t["color"]
		var range_m: float = light.spot_range if light is SpotLight3D else (light as OmniLight3D).omni_range
		check("al importar: %s con su tipo, color, energía y alcance" % key,
			(light is SpotLight3D) == (t["tipo"] == "spot") and light.light_color.is_equal_approx(Color(c[0], c[1], c[2]))
			and is_equal_approx(light.light_energy, t["energia"]) and is_equal_approx(range_m, t["alcance"]),
			"%s %s %.3f %.3f" % [light.get_class(), light.light_color, light.light_energy, range_m])
		if light is SpotLight3D:
			check("al importar: %s con su ángulo" % key, absf(light.spot_angle - t["angulo"]) < 0.01, str(light.spot_angle))
	scene.free()


## El JSON de un .glb (cabecera de 12 bytes y el primer trozo, que es el JSON).
static func _json(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 20:
		return {}
	var size := bytes.decode_u32(12)
	var parsed: Variant = JSON.parse_string(bytes.slice(20, 20 + size).get_string_from_utf8())
	return parsed if parsed is Dictionary else {}
