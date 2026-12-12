extends SceneTree
# F113 (ruta/pasos/F113_uv_al_recortar.md): las UV no se descolocan cuando se rehace la malla (el mapa de zonas, M61b3,
# se lee por ellas). Recortar (M15): cada vértice está sobre un triángulo de la malla entera, con la UV de ese punto y
# el color de uno de sus vértices. Alargar (M71b): toda UV cae en un triángulo UV de la malla entera. Cadenas del pelo:
# las UV del .glb, vértice a vértice. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 400 godot --headless --path pruebas/godot -s probar_uv_recorte.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en GarmentLength._add_new, la UV del vértice nuevo sin interpolar (values[a]) -> falla
# «recortar: UV sobre su triángulo».

const TRIM := {"base/tights": {"manga": 0.5, "pernera": 0.5}, "claude_vestido_mangas/vestido_mangas": {"manga": 0.5}}
const EXTEND := {"claude_vestido_mangas_2/vestido_mangas_2": {"falda": 2.0}, "claude_cargo/cargo_futurista": {"pernera": 2.0}}
const UV_TOL := 0.00001  # PROVISIONAL (F113)
const POS_TOL := 0.00001  # metros: el vértice está sobre el triángulo
const BARY_TOL := 0.0001
const COLOR_TOL := 0.0001
const CELL := 0.02  # metros (posiciones) o unidades de UV de la rejilla

var failures := 0
var checks := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	for key: String in TRIM:
		_check_trim(view, key)
	for key: String in EXTEND:
		_check_extend(view, key)
	_check_hair(view)
	main.free()
	check("todas las comprobaciones", checks == 7, str(checks))  # un error de script no da «TODO BIEN»
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Pone la pieza con esos largos. [malla entera, malla de ahora] o [] si no se pudo.
func _put(view, key: String, lengths: Dictionary) -> Array:
	if not view.set_piece(key.get_base_dir(), key.get_file(), true):
		return []
	for kind: String in lengths:
		view.set_piece_length(key, kind, lengths[kind])
	var full: ArrayMesh = view.piece_lengths.get(key, {}).get("entera")
	var now: ArrayMesh = view.pieces[key].mesh
	return [] if full == null or now == full else [full, now]


func _check_trim(view, key: String) -> void:
	var meshes := _put(view, key, TRIM[key])
	if meshes.is_empty():
		check("recortar %s: se recorta" % key, false)
		check("recortar %s: UV sobre su triángulo" % key, false)
		return
	var full: Array = meshes[0].surface_get_arrays(0)
	var now: Array = meshes[1].surface_get_arrays(0)
	var points: PackedVector3Array = full[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = full[Mesh.ARRAY_INDEX]
	var grid := _grid3(points, index)
	var bad_uv := 0
	var bad_color := 0
	var colors: Variant = now[Mesh.ARRAY_COLOR]
	for v in now[Mesh.ARRAY_VERTEX].size():
		var found := _on_triangle(now[Mesh.ARRAY_VERTEX][v], now[Mesh.ARRAY_TEX_UV][v],
			colors[v] if colors != null else Color(), colors != null, full, grid)
		bad_uv += 0 if found[0] else 1
		bad_color += 0 if found[1] else 1
	check("recortar %s: se recorta" % key, now[Mesh.ARRAY_INDEX].size() < index.size(),
		"%d → %d triángulos" % [index.size() / 3, now[Mesh.ARRAY_INDEX].size() / 3])
	check("recortar %s: UV sobre su triángulo, y el color de uno de sus vértices" % key, bad_uv == 0 and bad_color == 0,
		"%d de %d vértices con UV mal, %d con color mal" % [bad_uv, now[Mesh.ARRAY_VERTEX].size(), bad_color])
	view.set_piece(key.get_base_dir(), key.get_file(), false)


func _check_extend(view, key: String) -> void:
	var meshes := _put(view, key, EXTEND[key])
	if meshes.is_empty():
		check("alargar %s: UV dentro de la prenda" % key, false, "no se alarga")
		return
	var full: Array = meshes[0].surface_get_arrays(0)
	var uvs: PackedVector2Array = full[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = full[Mesh.ARRAY_INDEX]
	var grid := _grid2(uvs, index)
	var now: PackedVector2Array = meshes[1].surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var bad := 0
	for uv in now:
		bad += 0 if _in_uv_triangle(uv, uvs, index, grid) else 1
	check("alargar %s: UV dentro de la prenda" % key, bad == 0 and now.size() > uvs.size(),
		"%d de %d vértices fuera (entera: %d)" % [bad, now.size(), uvs.size()])
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## El primer peinado que lleva cadenas: sus UV, las del .glb.
func _check_hair(view) -> void:
	for card: Dictionary in view.library.pieces("pelo", view.SPECIES):
		var key := String(card["pack"]).path_join(card["id"])
		if not view.set_piece(card["pack"], card["id"], true):
			continue
		if not view.hair_physics.has(key):
			view.set_piece(card["pack"], card["id"], false)
			continue
		var node: Node3D = view.library.load_piece(card["pack"], card["id"])
		var source: Array = node.find_children("*", "MeshInstance3D", true, false)
		var before: PackedVector2Array = source[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] if source.size() == 1 \
			else PackedVector2Array()
		node.free()
		var after: PackedVector2Array = view.pieces[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var moved := 0
		for v in mini(before.size(), after.size()):
			moved += 0 if before[v].distance_to(after[v]) <= UV_TOL else 1
		check("cadenas del pelo (%s): las UV del .glb" % key, before.size() == after.size() and before.size() > 0
			and moved == 0, "%d / %d vértices; %d movidas" % [before.size(), after.size(), moved])
		view.set_piece(card["pack"], card["id"], false)
		return
	check("cadenas del pelo: hay un peinado con cadenas", false)


## Rejilla de posiciones: celda → triángulos (índice del primer vértice) cuya caja la toca.
func _grid3(points: PackedVector3Array, index: PackedInt32Array) -> Dictionary:
	var grid := {}
	for t in range(0, index.size(), 3):
		var box := AABB(points[index[t]], Vector3.ZERO).expand(points[index[t + 1]]).expand(points[index[t + 2]])
		var low := Vector3i((box.position / CELL).floor())
		var high := Vector3i((box.end / CELL).floor())
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				for z in range(low.z, high.z + 1):
					grid.get_or_add(Vector3i(x, y, z), []).append(t)
	return grid


func _grid2(uvs: PackedVector2Array, index: PackedInt32Array) -> Dictionary:
	var grid := {}
	for t in range(0, index.size(), 3):
		var box := Rect2(uvs[index[t]], Vector2.ZERO).expand(uvs[index[t + 1]]).expand(uvs[index[t + 2]])
		var low := Vector2i((box.position / CELL).floor())
		var high := Vector2i((box.end / CELL).floor())
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				grid.get_or_add(Vector2i(x, y), []).append(t)
	return grid


## [UV bien, color bien]: hay un triángulo de la malla entera bajo el punto con esa UV (y el color de un vértice suyo).
func _on_triangle(p: Vector3, uv: Vector2, color: Color, has_color: bool, full: Array, grid: Dictionary) -> Array:
	var points: PackedVector3Array = full[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = full[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = full[Mesh.ARRAY_INDEX]
	var colors: Variant = full[Mesh.ARRAY_COLOR]
	var color_ok := not has_color
	var uv_ok := false
	for t: int in grid.get(Vector3i((p / CELL).floor()), []):
		var a := index[t]
		var b := index[t + 1]
		var c := index[t + 2]
		var w := _bary3(p, points[a], points[b], points[c])
		if w == Vector3.INF:
			continue
		if (uvs[a] * w.x + uvs[b] * w.y + uvs[c] * w.z).distance_to(uv) <= UV_TOL:
			uv_ok = true
			if has_color and colors != null:
				color_ok = color_ok or [a, b, c].any(func(k: int) -> bool: return _same_color(colors[k], color))
	return [uv_ok, color_ok]


## Pesos del punto en el triángulo (Vector3.INF si no está sobre él).
func _bary3(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var d00 := v0.dot(v0)
	var d01 := v0.dot(v1)
	var d11 := v1.dot(v1)
	var denom := d00 * d11 - d01 * d01
	if denom <= 1e-20:
		return Vector3.INF
	var y := (d11 * v2.dot(v0) - d01 * v2.dot(v1)) / denom
	var z := (d00 * v2.dot(v1) - d01 * v2.dot(v0)) / denom
	var x := 1.0 - y - z
	if minf(x, minf(y, z)) < -BARY_TOL or (a * x + b * y + c * z).distance_to(p) > POS_TOL:
		return Vector3.INF
	return Vector3(x, y, z)


func _in_uv_triangle(uv: Vector2, uvs: PackedVector2Array, index: PackedInt32Array, grid: Dictionary) -> bool:
	for t: int in grid.get(Vector2i((uv / CELL).floor()), []):
		var a := uvs[index[t]]
		var v0 := uvs[index[t + 1]] - a
		var v1 := uvs[index[t + 2]] - a
		var v2 := uv - a
		var denom := v0.cross(v1)
		if absf(denom) > 1e-14:
			var y := v2.cross(v1) / denom
			var z := v0.cross(v2) / denom
			if minf(1.0 - y - z, minf(y, z)) >= -BARY_TOL:
				return true
		# Triángulos UV finos o en línea: los pesos pierden precisión; vale un punto a menos de UV_TOL de un lado.
		var b := a + v0
		var c := a + v1
		for side: Array in [[a, b], [b, c], [c, a]]:
			if Geometry2D.get_closest_point_to_segment(uv, side[0], side[1]).distance_to(uv) <= UV_TOL:
				return true
	return false


func _same_color(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= COLOR_TOL and absf(a.g - b.g) <= COLOR_TOL and absf(a.b - b.b) <= COLOR_TOL
