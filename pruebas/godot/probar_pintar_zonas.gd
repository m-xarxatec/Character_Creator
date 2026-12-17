extends SceneTree
# M61c1 y M61c2 (ruta/pasos/M61c_pintar_zonas.md): las cuentas de pintar zonas (ZonePaint) y el rayo a una pieza
# (PieceRay). Un cuadrado con UV conocidas: from_vertices da sus zonas, uv_at sus UV, stamp un círculo exacto y stroke
# una línea sin huecos. Con el programa (main.gd): el rayo de frente al casco felino y al vestido 4 toca la pieza y, en
# el mapa de partida, la zona bajo el punto es la del triángulo tocado. MEDIDA: ms del rayo y del mapa de partida.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pintar_zonas.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en ZonePaint.stamp, usar radius + 1 -> «stamp: a más de 10 px…».

const ZonePaint := preload("res://../../godot/addons/creador/zone_paint.gd")
const ZoneExport := preload("res://../../godot/addons/creador/zone_export.gd")
const PieceRay := preload("res://../../godot/app/piece_ray.gd")
const PIECES := [["claude_cascos_felinos_v2", "casco_felino_v2"], ["claude_vestido_mangas_4", "vestido_mangas_4"]]
const RAY_MS := 50  # PROVISIONAL: un punto del trazo sobre la pieza más grande

var failures := 0
var checks := 0


func _initialize() -> void:
	_check_square()
	_check_stamp()
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	for entry: Array in PIECES:
		_check_ray(main.body_view, entry[0], entry[1])
	main.free()
	print("RESULTADO: ", "TODO BIEN (%d comprobaciones)" % checks if failures == 0 and checks == 13 else "%d FALLOS (%d comprobaciones)" % [failures, checks])
	quit(1 if failures else 0)


## Cuadrado de dos triángulos: el de abajo a la izquierda, zona 5; el otro, zona 2.
func _square() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0),
		Vector3(1, 1, 0), Vector3(0, 1, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0),
		Vector2(0, 0)])
	var five := Color(1, 0, 1)
	var two := Color(0, 1, 0)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([five, five, five, two, two, two])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 3, 4, 5])
	return arrays


func _check_square() -> void:
	var map := ZonePaint.from_vertices([_square()], Vector2i(64, 64))
	check("from_vertices: R8 de 64 × 64", map.get_format() == Image.FORMAT_R8 and map.get_width() == 64)
	check("from_vertices: abajo a la izquierda, la 5; arriba a la derecha, la 2",
		map.get_pixel(5, 58).r8 == 5 and map.get_pixel(58, 5).r8 == 2, "%d %d" % [map.get_pixel(5, 58).r8, map.get_pixel(58, 5).r8])
	var square := _square()
	var points: PackedVector3Array = square[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = square[Mesh.ARRAY_TEX_UV]
	var uv := ZonePaint.uv_at(points[0], points[1], points[2], uvs[0], uvs[1], uvs[2], Vector3(0.25, 0.5, 0))
	check("uv_at: (0,25, 0,5) da (0,25, 0,5) a ≤ 0,5 px de 1024", uv.distance_to(Vector2(0.25, 0.5)) * 1024.0 <= 0.5, str(uv))


func _check_stamp() -> void:
	var map := Image.create_empty(128, 128, false, Image.FORMAT_R8)
	ZonePaint.stamp(map, Vector2(0.5, 0.5), 10.0, 12)
	var inside := true
	var outside := true
	for y in 128:
		for x in 128:
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(64, 64))
			if distance <= 10.0 and map.get_pixel(x, y).r8 != 12:
				inside = false
			if distance > 10.0 and map.get_pixel(x, y).r8 != 0:
				outside = false
	check("stamp: a ≤ 10 px, la zona 12", inside)
	check("stamp: a más de 10 px, sin cambiar", outside)
	map.fill(Color8(0, 0, 0))
	ZonePaint.stroke(map, Vector2(0.1, 0.5), Vector2(0.9, 0.5), 3.0, 7)
	var gaps := 0
	for x in range(int(0.1 * 128), int(0.9 * 128)):
		gaps += 1 if map.get_pixel(x, 64).r8 != 7 else 0
	check("stroke: la línea, sin huecos", gaps == 0, "%d huecos" % gaps)


func _check_ray(view, pack: String, piece: String) -> void:
	var key := pack + "/" + piece
	check("%s: se pone" % piece, view.set_piece(pack, piece, true))
	var meshes: Array = view.meshes_of(key)
	var ray := PieceRay.new()
	ray.refresh(meshes, view.species.skeleton)
	var box: AABB = meshes[0].global_transform * meshes[0].get_aabb()
	var from := box.get_center() + Vector3(0, 0, 3)
	var start := Time.get_ticks_usec()
	var touched: bool = ray.hit(from, Vector3(0, 0, -1))
	var hit_ms := (Time.get_ticks_usec() - start) / 1000.0
	print("  MEDIDA %s: refresh %d ms, un punto %.1f ms (límite %d)" % [piece, ray.refresh_ms, hit_ms, RAY_MS])
	check("%s: el rayo toca la pieza por delante" % piece, touched and ray.hit_world.z > box.get_center().z,
		"%s %s" % [ray.hit_world, box])
	var arrays_list := [meshes[0].mesh.surface_get_arrays(0)]
	start = Time.get_ticks_msec()
	var map := ZonePaint.from_vertices(arrays_list, Vector2i(1024, 1024))
	print("  MEDIDA %s: mapa de partida 1024² en %d ms" % [piece, Time.get_ticks_msec() - start])
	var codes := ZoneExport.codes(arrays_list[0])
	var nearest := _nearest_code(ray, codes)
	check("%s: en el mapa, bajo el punto, la zona del triángulo tocado (%d)" % [piece, nearest],
		ZoneExport.zone_at(map, ray.hit_uv) == nearest, "mapa %d" % ZoneExport.zone_at(map, ray.hit_uv))
	if piece == PIECES[-1][1]:
		check("%s: un punto en ≤ %d ms" % [piece, RAY_MS], hit_ms <= RAY_MS, "%.1f ms" % hit_ms)
	view.set_piece(pack, piece, false)


## Zona del primer vértice del triángulo tocado (la que usa from_vertices).
func _nearest_code(ray, codes: PackedByteArray) -> int:
	var indices: PackedInt32Array = ray.parts[ray.hit_part]["indices"]
	return codes[indices[ray.hit_triangle]]


func check(what: String, ok: bool, detail := "") -> void:
	checks += 1
	if not ok:
		failures += 1
		print("  FALLO: ", what, ("  (" + detail + ")") if detail else "")
