extends SceneTree
# M66 (ruta/pasos/M66_armas_cc0.md): las armas CC0 de Quaternius y KayKit (packs quaternius_armas y kaykit_armas,
# hechos con scripts/exportar_armas_cc0.py), con el programa entero (main.gd). Sin ventana.
# - Los packs se leen sin avisos, CC0, con todas sus armas e ids que no están en otro pack.
# - Cada arma se pone en su agarre de serie, con sus zonas (COLOR_0 = «zonas» de pack.json), de un tamaño razonable en
#   metros y con el agarre (origen) dentro de su caja; cada pack pesa como mucho lo medido.
# - En el .glb exportado, cada arma con una superficie por zona.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_armas_cc0.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en scripts/exportar_armas_cc0.py, QU_SCALE = 1.0 -> «tamaño en metros»; quitar una zona de
# una pieza en pack.json (y su sha256 igual) -> «zonas».
# M66b (ficha §M66b): cada arma, sola en su mano y con su postura («postura» de pack.json, por el grosor del mango), no
# sale por la piel de la mano más que el hacha de referencia (claude_objetos; los escudos, con «asa», más que el escudo
# de claude_escudos), y con una postura propia la mano la rodea (dedos que tocan el arma). Medida: la franja del mango (|y| < BAND en la pieza) se parte en celdas (alto SLICE ×
# ángulo SECTOR alrededor del eje +Y); en cada celda con piel de la mano, la piel de más afuera (la que se ve) dentro del
# arma (rayo con número de vueltas, con todas las mallas y superficies) = el arma sale por la piel ahí.
# Que detecta el fallo: en HandGrip.posture_of, sin mirar «postura» (todas en «puno») -> 14 FALLOS: «no sale por la piel»
# en las 6 de KayKit y en 7 de Quaternius, y «la mano la rodea» en la bomba; además, la prueba lo mira sola con la espada
# de KayKit («control»).
# F117 (ruta/pasos/F117_puno_fino.md): la flecha de Quaternius (mango de 4,6 mm) con «puno_fino» la rodea; control: con
# «puno» no (dedos a 4–9 mm). Que detecta el fallo: sin «postura» la flecha no se mira con «la mano la rodea»; el control
# mira que «puno» no basta.

const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const HandGrip := preload("res://../../godot/addons/creador/hand_grip.gd")
const CharacterBox := preload("res://../../godot/app/character_box.gd")
const ZoneExport := preload("res://../../godot/addons/creador/zone_export.gd")
const PACKS := {"quaternius_armas": 24, "kaykit_armas": 6}
const MIN_M := 0.15  # M66 (aprobado por el usuario el 2026-12-14): lado mayor de un arma; medido 0,21 m (bomba de KayKit)
const MAX_M := 2.2  # M66 (aprobado por el usuario el 2026-12-14): medido 1,94 m (lanza de Quaternius)
const MAX_BYTES := {"quaternius_armas": 2127412, "kaykit_armas": 256268}  # M66 (aprobado por el usuario el 2026-12-14): medida real 2026-12-14
const OUT := "user://prueba_armas_cc0.glb"
const AXE := "claude_objetos/hacha"
const SHIELD := "claude_escudos/escudo_redondo"
const OUT_MAX := 11  # M66b (aprobado por el usuario el 2026-12-14): celdas con la piel de fuera dentro del arma; medido 11 con el hacha de referencia
# (las armas: hasta 11 con «puno», arco_maligno; hasta 8 con las posturas nuevas, blaster de KayKit)
const OUT_MAX_ASA := 30  # M66b (aprobado por el usuario el 2026-12-14): lo mismo con «asa» (escudos); medido 30 con el escudo de referencia (los de
# Quaternius: hasta 18)
const TOUCH_MM := 3.0  # M66b (aprobado por el usuario el 2026-12-14): un dedo toca el arma; medido: el tercer dedo más cerca, hasta 2,5 mm (arco_madera_2)
const TOUCHING := 3  # M66b (aprobado por el usuario el 2026-12-14): dedos (de 4) que tocan con su «postura»; medido: 3 (el meñique queda fuera del
# mango en la guadaña, el arco de madera 2, el blaster y la bomba)
const BAND := 0.05  # m: medio alto de la franja del mango que se mira (la mano mide unos 9 cm de ancho)
const SLICE := 0.006  # m: alto de una celda
const SECTOR := PI / 12.0  # ángulo de una celda

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check_packs(view.library)
	await _check_grips(view)
	for pack_id: String in PACKS:
		if view.library.packs.has(pack_id):
			for card: Dictionary in view.library.packs[pack_id]["datos"]["piezas"]:
				_check_piece(view, pack_id, card)
	_check_glb(view)
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_packs(library) -> void:
	for pack_id: String in PACKS:
		var pack: Dictionary = library.packs.get(pack_id, {})
		var cards: Array = pack.get("datos", {}).get("piezas", [])
		check("%s: se lee con sus %d armas, CC0" % [pack_id, PACKS[pack_id]], cards.size() == PACKS[pack_id]
			and pack["datos"]["licencia"] == "CC0-1.0", str(cards.size()))
		var clash := []
		for other: String in library.packs:
			for card: Dictionary in library.packs[other]["datos"]["piezas"]:
				if other != pack_id and cards.any(func(mine: Dictionary) -> bool: return mine["id"] == card["id"]):
					clash.append("%s/%s" % [other, card["id"]])
		check("%s: ids que no están en otro pack" % pack_id, clash.is_empty(), str(clash))
		var total := 0
		for file: String in DirAccess.get_files_at(pack.get("carpeta", "")):
			if file.get_extension() == "glb":
				total += FileAccess.get_file_as_bytes(pack["carpeta"].path_join(file)).size()
		print("  MEDIDA %s: %d bytes" % [pack_id, total])
		check("%s: pesa como mucho lo medido" % pack_id, total > 0 and total <= MAX_BYTES[pack_id], str(total))


func _check_piece(view, pack_id: String, card: Dictionary) -> void:
	var key := "%s/%s" % [pack_id, card["id"]]
	var bone: String = card["anclaje"]["hueso"]
	check(key + ": rígida, sale en Accesorios", RigidPiece.is_rigid(card))
	var put: bool = view.set_piece(pack_id, card["id"], true)
	var holder: BoneAttachment3D = view.accessories.get(key)
	check(key + ": se pone en " + bone, put and holder != null and holder.bone_name == bone)
	if holder == null:
		return
	var meshes := RigidPiece.meshes(holder)
	var codes := []
	for code in ZoneExport.codes(meshes[0].mesh.surface_get_arrays(0)) if meshes.size() == 1 else []:
		if not codes.has(code):
			codes.append(code)
	codes.sort()
	var zones: Array = view.piece_zones.get(key, {}).keys()
	zones.sort()
	check(key + ": zonas (COLOR_0 = pack.json, de 2 a 8)", codes == zones and zones.size() >= 2 and zones.size() <= 8,
		"%s %s" % [codes, zones])
	var box: AABB = meshes[0].mesh.get_aabb() if meshes.size() == 1 else AABB()
	var longest := box.get_longest_axis_size()
	check(key + ": tamaño en metros", longest >= MIN_M and longest <= MAX_M, "%.2f m" % longest)
	check(key + ": el agarre (origen) dentro del arma", box.grow(0.01).has_point(Vector3.ZERO), str(box))


## El .glb con todas puestas: cada arma, una superficie por zona.
func _check_glb(view) -> void:
	check("se exporta con todas las armas", view.export_glb(OUT) == OK)
	var bytes := FileAccess.get_file_as_bytes(OUT)
	if bytes.size() < 20:
		return
	var gltf: Dictionary = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())
	var names := {}
	for material: Dictionary in gltf.get("materials", []):
		names[material.get("name", "")] = true
	var missing := []
	for pack_id: String in PACKS:
		for card: Dictionary in view.library.packs.get(pack_id, {}).get("datos", {}).get("piezas", []):
			for zone: Dictionary in card.get("zonas", []):
				var name := "%s_m0_zona%d" % [card["id"], view.library.zone_code(zone["codigo"])]
				if not names.has(name):
					missing.append(name)
	check(".glb: cada arma, una superficie por zona", missing.is_empty(), str(missing))


## M66b: cada arma sola en su mano, con su postura: no sale por la piel más que su referencia; con «postura», la mano
## la rodea.
func _check_grips(view) -> void:
	var box = CharacterBox.new(view.species.mesh, PackedInt32Array(range(view.species.mesh.mesh.surface_get_array_len(0))))
	for reference: Array in [[AXE, OUT_MAX], [SHIELD, OUT_MAX_ASA]]:
		var grip: Dictionary = await _grip(view, box, reference[0])
		print("  MEDIDA M66b %s: %d celdas fuera, dedos a %s mm" % [reference[0], grip["fuera"], grip["dedos"]])
		check(reference[0] + ": referencia, no sale por la piel (≤ %d)" % reference[1], grip["fuera"] <= reference[1])
	for pack_id: String in PACKS:
		for card: Dictionary in view.library.packs.get(pack_id, {}).get("datos", {}).get("piezas", []):
			var key := "%s/%s" % [pack_id, card["id"]]
			var grip: Dictionary = await _grip(view, box, key)
			print("  MEDIDA M66b %s (%s): %d celdas fuera, dedos a %s mm" % [key, HandGrip.posture_of(card), grip["fuera"],
				grip["dedos"]])
			var most := OUT_MAX_ASA if HandGrip.posture_of(card) == "asa" else OUT_MAX
			check(key + ": no sale por la piel de la mano (≤ %d)" % most, grip["fuera"] <= most, str(grip["fuera"]))
			if card.has("postura"):
				var touching: int = grip["dedos"].filter(func(mm: float) -> bool: return mm <= TOUCH_MM).size()
				check(key + ": la mano la rodea (%d dedos a ≤ %.0f mm)" % [TOUCHING, TOUCH_MM], touching >= TOUCHING,
					str(grip["dedos"]))
	var fist: Dictionary = await _grip(view, box, "kaykit_armas/espada_kaykit", "puno")
	check("control: la espada de KayKit en «puno» sale por la piel (> %d)" % OUT_MAX, fist["fuera"] > OUT_MAX,
		str(fist["fuera"]))
	var thin: Dictionary = await _grip(view, box, "quaternius_armas/flecha", "puno")
	check("control F117: la flecha en «puno» no la rodea (< %d dedos a ≤ %.0f mm)" % [TOUCHING, TOUCH_MM],
		thin["dedos"].filter(func(mm: float) -> bool: return mm <= TOUCH_MM).size() < TOUCHING, str(thin["dedos"]))


## Pone la pieza sola (con su postura o con forced y su sitio) y mide: {"fuera": celdas, "dedos": [mm por dedo]}.
func _grip(view, box, key: String, forced := "") -> Dictionary:
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	await process_frame
	var holder: BoneAttachment3D = view.accessories[key]
	var side := "Right" if holder.bone_name == "socket_hand_r" else "Left"
	if forced != "":  # control: otra postura, con su sitio en la mano
		HandGrip.apply(view.species.skeleton, {side: forced})
		RigidPiece.set_place(holder, holder.bone_name, RigidPiece.grip_place(holder.bone_name, 1.0, {"postura": forced}))
	var result := _measure(view.species, box, holder, side)
	view.set_piece(key.get_base_dir(), key.get_file(), false)
	await process_frame
	return result


## Celdas de la franja del mango cuya piel de más afuera (de esa mano) está dentro del arma, y lo más cerca que llega
## cada dedo (falanges intermedia y distal) a ella (0 = dentro).
func _measure(species, box, holder: BoneAttachment3D, side: String) -> Dictionary:
	var body: MeshInstance3D = species.mesh
	var placed: PackedVector3Array = box.points(body, species.skeleton)
	var tris := PackedVector3Array()
	var meshes := RigidPiece.meshes(holder)
	for instance: MeshInstance3D in meshes:
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array(range(vertices.size()))
			for i in order:
				tris.append(instance.global_transform * vertices[i])
	var piece := meshes[0].global_transform.orthonormalized()
	var ray := (piece.basis.x + piece.basis.y * 0.0123 + piece.basis.z * 0.0071).normalized()  # cruza el mango
	var ray_space := Basis(ray, ray.cross(piece.basis.z).normalized(), ray.cross(ray.cross(piece.basis.z)).normalized()).inverse()
	var grid := {}  # celda de 5 mm en el plano que cruza el rayo -> triángulos
	for t in range(0, tris.size(), 3):
		var a := ray_space * tris[t]
		var b := ray_space * tris[t + 1]
		var c := ray_space * tris[t + 2]
		for gy in range(floori(minf(a.y, minf(b.y, c.y)) / 0.005), floori(maxf(a.y, maxf(b.y, c.y)) / 0.005) + 1):
			for gz in range(floori(minf(a.z, minf(b.z, c.z)) / 0.005), floori(maxf(a.z, maxf(b.z, c.z)) / 0.005) + 1):
				grid[Vector2i(gy, gz)] = grid.get(Vector2i(gy, gz), PackedInt32Array()) + PackedInt32Array([t])
	var names := []
	for bind in body.skin.get_bind_count():
		names.append(species.skeleton.get_bone_name(body.skin.get_bind_bone(bind)) if body.skin.get_bind_bone(bind) >= 0
			else String(body.skin.get_bind_name(bind)))
	var hand: Array = HandGrip.bones(side) + [side + "Hand"]
	var outer := {}  # celda -> [radio, dentro]
	var near := [INF, INF, INF, INF]
	for s in placed.size():
		var main := 4 * s
		for k in range(4 * s + 1, 4 * s + 4):
			main = k if box.weights[k] > box.weights[main] else main
		var bone: String = names[box.bones[main]]
		var finger := -1
		for f in HandGrip.FINGERS.size():
			finger = f if bone.begins_with(side + HandGrip.FINGERS[f]) and not bone.ends_with("Proximal") else finger
		var point := body.global_transform * placed[s]
		var at := piece.affine_inverse() * point
		if not hand.has(bone) or (absf(at.y) >= BAND and finger < 0):
			continue
		var turns := 0
		var cross := ray_space * point
		for t: int in grid.get(Vector2i(floori(cross.y / 0.005), floori(cross.z / 0.005)), PackedInt32Array()):
			if Geometry3D.ray_intersects_triangle(point, ray, tris[t], tris[t + 1], tris[t + 2]) != null:
				turns += 1 if (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t]).dot(ray) > 0.0 else -1
		if absf(at.y) < BAND:
			var cell := Vector2i(floori(at.y / SLICE), posmod(floori(atan2(at.z, at.x) / SECTOR), roundi(TAU / SECTOR)))
			if Vector2(at.x, at.z).length() > outer.get(cell, [-1.0])[0]:
				outer[cell] = [Vector2(at.x, at.z).length(), turns != 0]
		if finger >= 0:
			near[finger] = 0.0 if turns != 0 else minf(near[finger], _to_triangles(point, tris, near[finger]))
	return {"fuera": outer.values().filter(func(cell: Array) -> bool: return cell[1]).size(),
		"dedos": near.map(func(m: float) -> float: return snappedf(m * 1000.0, 0.1))}


## Distancia del punto a los triángulos (solo si baja de best).
static func _to_triangles(point: Vector3, tris: PackedVector3Array, best: float) -> float:
	for t in range(0, tris.size(), 3):
		var normal := (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t])
		var plane := Plane(normal.normalized(), tris[t])
		if normal.length_squared() < 1e-14 or absf(plane.distance_to(point)) >= best:
			continue
		if _in_triangle(plane.project(point), tris, t, normal):
			best = absf(plane.distance_to(point))
			continue
		for e in 3:
			best = minf(best, point.distance_to(Geometry3D.get_closest_point_to_segment(point, tris[t + e], tris[t + (e + 1) % 3])))
	return best


static func _in_triangle(p: Vector3, tris: PackedVector3Array, t: int, normal: Vector3) -> bool:
	for e in 3:
		if (tris[t + (e + 1) % 3] - tris[t + e]).cross(p - tris[t + e]).dot(normal) < 0.0:
			return false
	return true
