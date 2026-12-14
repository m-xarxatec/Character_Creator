extends SceneTree
# M68 (ruta/pasos/M68_dientes_colmillos.md): pack claude_dientes (los colmillos se quitaron, usuario 2026-12-14). Sin
# ventana; las formas, en CPU (cuerpo y piezas con los mismos pesos; las correcciones a*b, el producto). 1) «Dientes»
# carga, sigue al cuerpo, 100 % Head (arriba) / Jaw (abajo), sin ajustes. 2) Labios: cada forma de la pieza a 1 y
# labios grandes (con boca_anime): 0 cruces con la piel de la boca salvo junto a la línea donde se tocan los labios
# (±1,5 mm; la de reposo y donde un labio toca o atraviesa al otro); boca cerrada: dientes tapados. Se miden también (sin
# fallar) labios grandes con cada expresión. 3) aa: los dientes de abajo bajan con la mandíbula. 4) Estilo: anime →
# dientes_anime.glb; clásico y semirrealista → dientes.glb, sin perder el color; los dos cumplen el 2.
# Uso: (ulimit -v 4000000; timeout 900 godot --headless --path pruebas/godot -s probar_dientes.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en body_view sin _restyle_pieces → «estilo».

const PieceAdjust := preload("res://../../godot/addons/creador/piece_adjust.gd")
const TEETH := "claude_dientes/dientes"
const LINE_Y := 1.4862  # la línea de los labios (ficha §3): solo para recortar la zona
const NEAR := 0.0015  # la línea de los labios ±1,5 mm (ficha §6)
const TOUCH := 0.001  # PROVISIONAL: dos labios se tocan si sus superficies quedan a ≤ 1 mm
const JAW_SHARE := 0.8  # ficha §6.4
const BIG := {"lip_upper_incr": 1.0, "lip_lower_incr": 1.0, "boca_anime": 1.0}
const CELL := 0.003
const SLIP := 0.00001  # 0,01 mm: aparta el rayo de las aristas del plano x = 0 (cuerpo simétrico)

var failures := 0
var body := {}  # base, offsets {forma: PackedVector3Array}, tris (boca), face (para los rayos), upper/lower (labios), seam


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	view.set_style_name("anime")
	_read_body(view)
	_check_pieces(view)
	var meshes := _piece_meshes(view)
	_check_style(view)
	_check_lips(meshes)
	_check_jaw(view, meshes)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


# ---------------- 1. Piezas ----------------

func _check_pieces(view) -> void:
	var card: Dictionary = view.library.piece(TEETH.get_base_dir(), TEETH.get_file())
	var ok: bool = view.set_piece(TEETH.get_base_dir(), TEETH.get_file(), true) and view.pieces.has(TEETH)
	check(TEETH + ": carga y sigue al cuerpo", ok and card.get("sigue_al_cuerpo", false))
	if not ok:
		return
	var bones := _bones(view.pieces[TEETH], view.species.skeleton)
	check(TEETH + ": cada vértice, 100 % a Head/Jaw", not bones.is_empty() and bones.all(func(b): return b in ["Head", "Jaw"]),
		str(_count(bones)))
	check(TEETH + ": sin ajustes", PieceAdjust.sliders_of(card).is_empty())
	check("dientes: arriba y abajo", _count(_bones(view.pieces.get(TEETH), view.species.skeleton)).size() == 2)


## El hueso de cada vértice (el de peso 1; "" si reparte el peso).
func _bones(mesh: MeshInstance3D, skeleton: Skeleton3D) -> Array:
	var found := []
	if mesh == null:
		return found
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var per := bones.size() / count
	for i in count:
		var name := ""
		for k in per:
			if weights[i * per + k] > 0.999:
				var bind: int = bones[i * per + k]
				var bone := mesh.skin.get_bind_bone(bind)
				name = skeleton.get_bone_name(bone) if bone >= 0 else String(mesh.skin.get_bind_name(bind))
		found.append(name)
	return found


func _count(names: Array) -> Dictionary:
	var counts := {}
	for name in names:
		counts[name] = counts.get(name, 0) + 1
	return counts


# ---------------- 4. Estilo ----------------

func _check_style(view) -> void:
	var mesh: MeshInstance3D = view.pieces.get(TEETH)
	if mesh == null:
		return
	var color: Variant = (mesh.material_override as ShaderMaterial).get_shader_parameter("garment_color")
	var zones: Dictionary = view.piece_zones.get(TEETH, {}).duplicate(true)
	var counts := {}
	for style: String in ["anime", "clasico", "semirrealista", "anime"]:
		view.set_style_name(style)
		mesh = view.pieces.get(TEETH)
		var file := "dientes_anime.glb" if style == "anime" else "dientes.glb"
		var count: int = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() if mesh != null else 0
		counts[style] = count
		check("estilo %s: «Dientes» es %s" % [style, file], mesh != null and String(mesh.get_meta("archivo", "")).ends_with("/" + file),
			"%s, %d vértices" % [mesh.get_meta("archivo", "") if mesh != null else "", count])
		check("estilo %s: conserva el color y las zonas" % style, mesh != null and view.piece_zones.get(TEETH, {}) == zones
			and (mesh.material_override as ShaderMaterial).get_shader_parameter("garment_color") == color)
	check("estilo: la malla cambia (lisa en anime, dientes separados en los demás)", counts["anime"] > 0
		and counts["anime"] < counts["clasico"] and counts["clasico"] == counts["semirrealista"], str(counts))


# ---------------- 2. Labios ----------------

## Las piezas que se prueban: {nombre: {base, offsets, tris}}: los dientes de cada estilo.
func _piece_meshes(view) -> Dictionary:
	var found := {}
	for style: String in ["anime", "clasico"]:
		view.set_style_name(style)
		var mesh: MeshInstance3D = view.pieces.get(TEETH)
		found["dientes (%s)" % style] = _arrays(mesh.mesh) if mesh != null else {}
	view.set_style_name("anime")
	return found


## {base, offsets {forma: desplazamientos}, tris}.
func _arrays(mesh: ArrayMesh) -> Dictionary:
	var arrays: Array = mesh.surface_get_arrays(0)
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shapes := mesh.surface_get_blend_shape_arrays(0)
	var offsets := {}
	for s in shapes.size():
		var points: PackedVector3Array = shapes[s][Mesh.ARRAY_VERTEX]
		var delta := PackedVector3Array()
		delta.resize(base.size())
		for i in base.size():
			delta[i] = points[i] - base[i] if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else points[i]
		offsets[String(mesh.get_blend_shape_name(s))] = delta
	var tris: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if tris.is_empty():
		tris = PackedInt32Array(range(base.size()))
	return {"base": base, "offsets": offsets, "tris": tris}


func _read_body(view) -> void:
	var mesh: ArrayMesh = view.species.mesh.mesh
	body = _arrays(mesh)
	var base: PackedVector3Array = body["base"]
	var jaw := _jaw_weights(view.species.mesh, view.species.skeleton, base.size())
	var tris: PackedInt32Array = body["tris"]
	var mouth := PackedInt32Array()
	var face := PackedInt32Array()
	var upper := PackedInt32Array()
	var lower := PackedInt32Array()
	for t in range(0, tris.size(), 3):
		var ids := [tris[t], tris[t + 1], tris[t + 2]]
		var region := ids.all(func(i): return absf(base[i].x) < 0.06 and base[i].y > 1.42 and base[i].y < 1.56 and base[i].z > 0.03)
		if region:
			mouth.append_array(ids)
		if ids.all(func(i): return base[i].z > 0.0 and absf(base[i].x) < 0.12 and base[i].y > 1.3):
			face.append_array(ids)
		if ids.all(func(i): return absf(base[i].x) < 0.04 and absf(base[i].y - LINE_Y) < 0.008 and base[i].z > 0.125):
			if ids.all(func(i): return jaw[i] < 0.3):
				upper.append_array(ids)
			elif ids.all(func(i): return jaw[i] > 0.5):
				lower.append_array(ids)
	body["mouth"] = mouth
	body["face"] = face
	body["upper"] = upper
	body["lower"] = lower
	body["jaw"] = jaw
	body["seam"] = _seam(base, jaw)


## Peso de Jaw de cada vértice del cuerpo.
func _jaw_weights(mesh: MeshInstance3D, skeleton: Skeleton3D, count: int) -> PackedFloat32Array:
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var jaw_bone := skeleton.find_bone("Jaw")
	var is_jaw := {}
	for bind in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(bind)
		is_jaw[bind] = (bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(bind))) == jaw_bone
	var per := bones.size() / count
	var result := PackedFloat32Array()
	result.resize(count)
	for i in count:
		for k in per:
			if is_jaw[bones[i * per + k]]:
				result[i] += weights[i * per + k]
	return result


## La línea de los labios en reposo: vértices de un labio con un vértice del otro a ≤ 2 mm.
func _seam(base: PackedVector3Array, jaw: PackedFloat32Array) -> PackedInt32Array:
	var up := []
	var lo := []
	for i in base.size():
		if absf(base[i].x) < 0.04 and base[i].y > 1.475 and base[i].y < 1.497 and base[i].z > 0.125:
			if jaw[i] < 0.3:
				up.append(i)
			elif jaw[i] > 0.5:
				lo.append(i)
	var seam := PackedInt32Array()
	for a: int in up:
		for b: int in lo:
			if base[a].distance_to(base[b]) <= 0.002:
				if not seam.has(a):
					seam.append(a)
				if not seam.has(b):
					seam.append(b)
	return seam


func _deform(data: Dictionary, weights: Dictionary) -> PackedVector3Array:
	var points: PackedVector3Array = data["base"].duplicate()
	for name: String in data["offsets"]:
		var w := 1.0
		for part in name.split("*"):
			w *= weights.get(part, 0.0)
		if w == 0.0:
			continue
		var delta: PackedVector3Array = data["offsets"][name]
		for i in points.size():
			points[i] += delta[i] * w
	return points


func _cases(meshes: Dictionary) -> Array:
	var names := {}
	for data: Dictionary in meshes.values():
		for name: String in data.get("offsets", {}):
			if not "*" in name and body["offsets"].has(name):
				names[name] = true
	var cases := [["neutro", {}]]
	for name: String in names:
		cases.append([name, {name: 1.0}])
	cases.append(["labios grandes", BIG])
	for name: String in names:
		if name.begins_with("expr_"):
			var w := BIG.duplicate()
			w[name] = 1.0
			cases.append(["labios grandes + " + name, w])
	return cases


## Los casos de la ficha (§1.4: cada forma, labios grandes) fallan con un cruce; los de más (labios grandes con cada
## expresión) se miden (MEDIDA) y se dicen en el informe.
func _check_lips(meshes: Dictionary) -> void:
	var worst := {}  # pieza → [cruces, caso] (casos de la ficha)
	var extra := {}  # pieza → [cruces, caso] (los de más)
	var hidden_ok := {}
	var cases := _cases(meshes)
	for case: Array in cases:
		var skin := _deform(body, case[1])
		var line := _line(skin)
		var grid := _tri_grid(skin, body["mouth"], CELL)
		var closed: bool = not "expr_" in case[0]
		for name: String in meshes:
			var data: Dictionary = meshes[name]
			if data.is_empty():
				continue
			var points := _deform(data, case[1])
			var bad := _crossings(points, data["tris"], skin, grid, line)
			var table := worst if not "+" in case[0] else extra
			if bad > table.get(name, [-1])[0]:
				table[name] = [bad, case[0]]
			if bad > 0:
				print("  MEDIDA %s, %s: %d cruces%s" % [name, case[0], bad, "" if table == worst else " (caso de más)"])
			if closed:
				var seen := _visible(points, skin)
				hidden_ok[name] = maxi(hidden_ok.get(name, 0), seen)
				if seen > 0:
					print("  MEDIDA %s, %s: %d vértices a la vista" % [name, case[0], seen])
	for name: String in meshes:
		if meshes[name].is_empty():
			check(name + ": se lee", false)
			continue
		if worst.has(name):
			print("  MEDIDA %s: lo peor de la ficha %d cruces (%s)" % [name, worst[name][0], worst[name][1]])
			check("%s: ningún cruce con los labios (casos de la ficha)" % name, worst[name][0] == 0)
		if extra.has(name):
			print("  MEDIDA %s: lo peor de los casos de más %d cruces (%s)" % [name, extra[name][0], extra[name][1]])
		check("%s: tapados con la boca cerrada (0 vértices a la vista)" % name, hidden_ok.get(name, 1) == 0, str(hidden_ok.get(name)))


## La línea donde se tocan los labios en el cuerpo deformado: la de reposo y las muestras de un labio a ≤ TOUCH del otro.
func _line(skin: PackedVector3Array) -> Dictionary:
	var points := PackedVector3Array()
	for i: int in body["seam"]:
		points.append(skin[i])
	var up := _samples(skin, body["upper"])
	var lo := _samples(skin, body["lower"])
	var cells := _point_grid(lo, TOUCH)
	var near_lo := {}
	for p: Vector3 in up:
		var hit := false
		for j: int in _near(cells, p, TOUCH):
			if lo[j].distance_to(p) <= TOUCH:
				hit = true
				near_lo[j] = true
		if hit:
			points.append(p)
	for j: int in near_lo:
		points.append(lo[j])
	return {"points": points, "grid": _point_grid(points, NEAR)}


func _samples(skin: PackedVector3Array, tris: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for t in range(0, tris.size(), 3):
		var a := skin[tris[t]]
		var b := skin[tris[t + 1]]
		var c := skin[tris[t + 2]]
		for i in 9:
			for j in 9 - i:
				out.append((a * i + b * j + c * (8 - i - j)) / 8.0)
	return out


func _key(p: Vector3, cell: float) -> Vector3i:
	return Vector3i(floori(p.x / cell), floori(p.y / cell), floori(p.z / cell))


func _point_grid(points: PackedVector3Array, cell: float) -> Dictionary:
	var grid := {"cell": cell}
	for i in points.size():
		var k := _key(points[i], cell)
		if not grid.has(k):
			grid[k] = []
		grid[k].append(i)
	return grid


func _near(grid: Dictionary, p: Vector3, radius: float) -> Array:
	var cell: float = grid["cell"]
	var lo := _key(p - Vector3.ONE * radius, cell)
	var hi := _key(p + Vector3.ONE * radius, cell)
	var out := []
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				out.append_array(grid.get(Vector3i(x, y, z), []))
	return out


## Rejilla de triángulos (por su caja): celda → índices (de 3 en 3) en tris.
func _tri_grid(points: PackedVector3Array, tris: PackedInt32Array, cell: float) -> Dictionary:
	var grid := {"cell": cell}
	for t in range(0, tris.size(), 3):
		var box := AABB(points[tris[t]], Vector3.ZERO).expand(points[tris[t + 1]]).expand(points[tris[t + 2]])
		var lo := _key(box.position, cell)
		var hi := _key(box.end, cell)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var k := Vector3i(x, y, z)
					if not grid.has(k):
						grid[k] = []
					grid[k].append(t)
	return grid


## Triángulos de la piel de la boca que cruza la pieza y no tocan la línea de los labios (±NEAR).
func _crossings(points: PackedVector3Array, tris: PackedInt32Array, skin: PackedVector3Array, grid: Dictionary, line: Dictionary) -> int:
	var mouth: PackedInt32Array = body["mouth"]
	var crossed := {}
	for t in range(0, tris.size(), 3):
		var a := points[tris[t]]
		var b := points[tris[t + 1]]
		var c := points[tris[t + 2]]
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
		var lo := _key(box.position, CELL)
		var hi := _key(box.end, CELL)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					for s: int in grid.get(Vector3i(x, y, z), []):
						if crossed.has(s):
							continue
						var p := skin[mouth[s]]
						var q := skin[mouth[s + 1]]
						var r := skin[mouth[s + 2]]
						if box.intersects(AABB(p, Vector3.ZERO).expand(q).expand(r)) and _tri_tri(a, b, c, p, q, r):
							crossed[s] = true
	var bad := 0
	for s: int in crossed:
		if not _touches_line(skin[mouth[s]], skin[mouth[s + 1]], skin[mouth[s + 2]], line):
			bad += 1
	return bad


func _tri_tri(a: Vector3, b: Vector3, c: Vector3, p: Vector3, q: Vector3, r: Vector3) -> bool:
	for edge in [[a, b], [b, c], [c, a]]:
		if _hits(edge[0], edge[1] - edge[0], p, q, r, true):
			return true
	for edge in [[p, q], [q, r], [r, p]]:
		if _hits(edge[0], edge[1] - edge[0], a, b, c, true):
			return true
	return false


## Möller–Trumbore: el rayo (o el segmento, de from a from + dir) toca el triángulo. Sin el épsilon fijo de Geometry3D,
## que toma por paralelos los triángulos de milímetros.
func _hits(from: Vector3, dir: Vector3, a: Vector3, b: Vector3, c: Vector3, segment: bool) -> bool:
	var e1 := b - a
	var e2 := c - a
	var h := dir.cross(e2)
	var det := e1.dot(h)
	if det == 0.0:
		return false
	var s := from - a
	var u := s.dot(h) / det
	if u < 0.0 or u > 1.0:
		return false
	var q := s.cross(e1)
	var v := dir.dot(q) / det
	if v < 0.0 or u + v > 1.0:
		return false
	var t := e2.dot(q) / det
	return t > 0.0 and (not segment or t <= 1.0)


func _touches_line(a: Vector3, b: Vector3, c: Vector3, line: Dictionary) -> bool:
	var center := (a + b + c) / 3.0
	var radius := maxf(maxf(center.distance_to(a), center.distance_to(b)), center.distance_to(c)) + NEAR
	var points: PackedVector3Array = line["points"]
	for i: int in _near(line["grid"], center, radius):
		if _tri_distance(points[i], a, b, c) <= NEAR:
			return true
	return false


func _tri_distance(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a).normalized()
	var h := (p - a).dot(n)
	var q := p - n * h
	if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
		return absf(h)
	return minf(minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)),
		p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c))), p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a)))


## Vértices de la pieza a la vista desde delante: el rayo hacia +Z no toca la piel de la cara.
func _visible(points: PackedVector3Array, skin: PackedVector3Array) -> int:
	var face: PackedInt32Array = body["face"]
	var grid := {}
	for t in range(0, face.size(), 3):
		var box := AABB(skin[face[t]], Vector3.ZERO).expand(skin[face[t + 1]]).expand(skin[face[t + 2]])
		for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
				var k := Vector2i(x, y)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(t)
	var seen := 0
	for point: Vector3 in points:
		var p := point + Vector3(SLIP, SLIP, 0.0)  # fuera de x = 0: el rayo por una arista compartida no da en ninguno (float32)
		var hit := false
		for t: int in grid.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
			if _hits(p, Vector3.BACK, skin[face[t]], skin[face[t + 1]], skin[face[t + 2]], false):
				hit = true
				break
		if not hit:
			seen += 1
	return seen


# ---------------- 3. Mandíbula ----------------

func _check_jaw(view, meshes: Dictionary) -> void:
	var lip := 0.0
	var count := 0
	var jaw: PackedFloat32Array = body["jaw"]
	var skin := _deform(body, {"expr_aa": 1.0})
	for i: int in body["seam"]:
		if jaw[i] > 0.5 and absf(body["base"][i].x) < 0.01:
			lip += skin[i].y - body["base"][i].y
			count += 1
	lip /= maxf(count, 1)
	for name: String in ["dientes (anime)", "dientes (clasico)"]:
		var data: Dictionary = meshes.get(name, {})
		if data.is_empty():
			continue
		var points := _deform(data, {"expr_aa": 1.0})
		var drop := 0.0
		var n := 0
		for i in points.size():
			if data["base"][i].y < LINE_Y - 0.001 and absf(data["base"][i].x) < 0.01:
				drop += points[i].y - data["base"][i].y
				n += 1
		drop /= maxf(n, 1)
		print("  MEDIDA %s, aa: los de abajo de delante bajan %.2f mm; el labio de abajo, %.2f mm" % [name, -drop * 1000, -lip * 1000])
		check("%s, aa: los de abajo bajan con la mandíbula (≥ %d %% del labio de abajo)" % [name, JAW_SHARE * 100], lip < 0.0
			and drop <= lip * JAW_SHARE)
