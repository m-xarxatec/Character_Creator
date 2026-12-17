extends SceneTree
# Paso M40 (ruta/pasos/M40_exportar_optimizado.md): exportar optimizado para juego (game_merge.gd).
# Con el programa entero (main.gd), sin ventana: pelo, camiseta, cuernos (rígidos, 2 mallas), body con zonas y hacha
# (rígida, 3 zonas). Con la casilla: 1 malla, 1 superficie, 1 material, 2 texturas (MASK; color y, por el hacha
# metálica, metal/rugosidad de M40b1); mismos huesos y anclajes;
# formas VRM presentes y a 0 (la del cuerpo, igual); pesos válidos y en su hueso; posiciones y color por vértice iguales;
# el atlas da en cada vértice el color de su parte por separado; con .tres y .tscn (M40b2, aprobado 2026-12-17). Sin la casilla, el .glb es el de
# siempre (la ruta con game = false da el mismo archivo que export_glb; comprobado además contra un .glb de antes del
# cambio, ficha §5). Mide el .glb y las mallas antes/después.
# Uso:
#   (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_exportar_juego.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo (hechos y deshechos el 2026-12-09): en GameMerge._part, huesos sin renumerar -> «en el mismo
# hueso» (1593); color liso 40 px fuera de su baldosa -> «color liso» (56/2161); UV de la baldosa desplazadas 1/4 ->
# «con textura» (0,834); en GlbExporter.finish, game encendido por defecto -> «color liso» (0/0).

const PIECES := [["quaternius", "hair_long"], ["overscore", "os_tank_top"], ["base", "cuernos"],
	["claude_bodysuit_arnes", "bodysuit_arnes"], ["claude_objetos", "hacha"]]
const OUT_OFF := "user://prueba_juego_apagado.glb"
const OUT_PLAIN := "user://prueba_juego_normal.glb"
const OUT_ON := "user://prueba_juego.glb"
const VRM := ["happy", "angry", "sad", "surprised", "blinkLeft", "blinkRight", "aa", "ih", "ou", "ee", "oh"]
const STRIDE := 7  # uno de cada STRIDE vértices
const BYTE := 1.5 / 255.0  # el redondeo a 8 bits (y medio más)
const FLAT_TOL := BYTE  # color liso: el mismo (8 bits)
const VERTEX_TOL := 0.06  # PROVISIONAL (M40): diferencia admitida en un vértice con textura (la baldosa va escalada)
const VERTEX_SHARE := 0.85  # PROVISIONAL (M40): parte mínima de vértices con textura que coinciden (medida en la ficha)
const SHAPE_TOL := 0.00001  # PROVISIONAL (M40): metros; desplazamiento de una forma del cuerpo (medido en la ficha)
const WEIGHT_TOL := 0.001  # PROVISIONAL (M40): suma de los pesos (medida en la ficha)

var failures := 0
var repo: String
var exporter
var merge


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	exporter = load(repo.path_join("godot/addons/creador/glb_exporter.gd"))
	merge = load(repo.path_join("godot/addons/creador/game_merge.gd"))
	_check_tint()
	await _check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_tint() -> void:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var color := Color(0.8, 0.4, 0.2, 0.5)
	merge.tint(image, color)
	var pixel := image.get_pixel(1, 1)
	check("tinte: blanco por un color da ese color (y su alfa)", absf(pixel.r - color.r) < BYTE and absf(pixel.g - color.g) < BYTE
		and absf(pixel.b - color.b) < BYTE and absf(pixel.a - color.a) < BYTE, str(pixel))


func _job(view, game: bool) -> Dictionary:
	var job: Dictionary = view.start_export(true, false, false, false, game)
	exporter.compute_bake(job)
	exporter.after_bake(job)
	exporter.compute(job)
	return job


func _check_export() -> void:
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	for piece: Array in PIECES:
		check("se pone " + piece[1], view.set_piece(piece[0], piece[1], true))
	check("exportar normal", view.export_glb(OUT_PLAIN) == OK)
	check("exportar con la casilla apagada", view.finish_export(_job(view, false), OUT_OFF) == OK)
	var plain := _comparable(OUT_PLAIN)
	check("apagada: el mismo .glb que siempre", not plain.is_empty() and plain == _comparable(OUT_OFF))
	for extra in [".tres", ".tscn"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT_ON.get_basename() + extra))
	var start := Time.get_ticks_msec()
	check("exportar optimizado", view.finish_export(_job(view, true), OUT_ON) == OK)
	print("  MEDIDA exportar optimizado: %d ms" % (Time.get_ticks_msec() - start))
	check("optimizado: con .tres y .tscn (M40b2)", FileAccess.file_exists(OUT_ON.get_basename() + ".tres")
		and FileAccess.file_exists(OUT_ON.get_basename() + ".tscn"))
	_check_files()
	var parts: Node3D = exporter.finish(_job(view, false))
	var job_on := _job(view, true)
	start = Time.get_ticks_msec()
	var joined: Node3D = exporter.finish(job_on)
	print("  MEDIDA finish con la malla junta: %d ms" % (Time.get_ticks_msec() - start))
	_check_merged(parts, joined)
	parts.free()
	joined.free()
	main.free()


## Lo que dice el .glb: mallas, superficies (llamadas de dibujo), materiales, texturas, formas y tamaño.
func _check_files() -> void:
	var off := _json(OUT_OFF)
	var on := _json(OUT_ON)
	var count := func(gltf: Dictionary, key: String) -> int: return (gltf.get(key, []) as Array).size()
	var primitives := func(gltf: Dictionary) -> int:
		return gltf["meshes"].reduce(func(total: int, m: Dictionary) -> int: return total + m["primitives"].size(), 0)
	print("  MEDIDA .glb: %d → %d bytes; mallas %d → %d; superficies (llamadas de dibujo) %d → %d; materiales %d → %d; texturas %d → %d" % [
		FileAccess.get_file_as_bytes(OUT_OFF).size(), FileAccess.get_file_as_bytes(OUT_ON).size(),
		count.call(off, "meshes"), count.call(on, "meshes"), primitives.call(off), primitives.call(on),
		count.call(off, "materials"), count.call(on, "materials"), count.call(off, "textures"), count.call(on, "textures")])
	check("1 malla, 1 superficie, 1 material, 2 texturas (color y metal/rugosidad, M40b1), 1 piel", count.call(on, "meshes") == 1
		and primitives.call(on) == 1 and count.call(on, "materials") == 1 and count.call(on, "textures") == 2
		and count.call(on, "images") == 2 and count.call(on, "skins") == 1
		and on["materials"][0].get("pbrMetallicRoughness", {}).has("metallicRoughnessTexture"))
	check("material con recorte (MASK)", on["materials"][0].get("alphaMode", "") == "MASK")
	var mesh: Dictionary = on["meshes"][0]
	var names: Array = mesh.get("extras", {}).get("targetNames", [])
	check("formas VRM en el archivo", VRM.all(func(n: String) -> bool: return names.has(n)), str(names))
	check("formas a 0 en el archivo", (mesh.get("weights", []) as Array).all(func(w: float) -> bool: return w == 0.0))
	var nodes: Array = on["nodes"].map(func(n: Dictionary) -> String: return n.get("name", ""))
	check("los 4 anclajes en el archivo", ["socket_hand_r", "socket_hand_l", "socket_back", "socket_hip"].all(
		func(s: String) -> bool: return nodes.has(s)))


## El .glb para comparar dos exportaciones de la misma sesión: Godot numera un nodo por sesión
## («_PhysicalBoneSimulator3D_N», también antes de M40); ese número se quita y el resto va byte a byte.
func _comparable(path: String) -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 20:
		return PackedByteArray()
	var length := bytes.decode_u32(12)
	var text := RegEx.create_from_string("_PhysicalBoneSimulator3D_\\d+").sub(bytes.slice(20, 20 + length).get_string_from_utf8(),
		"_PhysicalBoneSimulator3D", true)
	return text.to_utf8_buffer() + bytes.slice(20 + length)


func _json(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 20:
		return {}
	return JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())


func _check_merged(parts: Node3D, joined: Node3D) -> void:
	var skeleton := parts.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var skeleton_on := joined.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var meshes := skeleton.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	var meshes_on := skeleton_on.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	check("una malla en el esqueleto, la primera y con el nombre del cuerpo", meshes_on.size() == 1
		and skeleton_on.get_child(0) == meshes_on[0] and meshes_on[0].name == meshes[0].name)
	var same_bones := skeleton.get_bone_count() == skeleton_on.get_bone_count()
	for bone in skeleton.get_bone_count():
		same_bones = same_bones and skeleton.get_bone_name(bone) == skeleton_on.get_bone_name(bone) \
			and skeleton.get_bone_rest(bone).is_equal_approx(skeleton_on.get_bone_rest(bone))
	check("mismos huesos y reposo", same_bones, "%d huesos" % skeleton_on.get_bone_count())
	var sockets := skeleton.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("socket_"))
	check("mismos anclajes", sockets.size() == 4 and sockets.all(func(n: Node3D) -> bool:
		var other := skeleton_on.get_node_or_null(NodePath(n.name)) as Node3D
		return other != null and other.transform.is_equal_approx(n.transform)))
	var merged := meshes_on[0] as MeshInstance3D
	print("  MEDIDA mallas %d → 1; superficies %d → %d" % [meshes.size(),
		meshes.reduce(func(t: int, m: MeshInstance3D) -> int: return t + m.mesh.get_surface_count(), 0), merged.mesh.get_surface_count()])
	check("1 superficie", merged.mesh.get_surface_count() == 1)
	var material := merged.mesh.surface_get_material(0) as BaseMaterial3D
	var atlas: Image = material.albedo_texture.get_image() if material != null and material.albedo_texture != null else null
	check("atlas de 2048", atlas != null and atlas.get_size() == Vector2i(2048, 2048))
	var uv: PackedVector2Array = meshes[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var uv_on: PackedVector2Array = merged.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	print("  MEDIDA atlas: %s; el cuerpo, a %.2f de su textura" % [atlas.get_size() if atlas else Vector2i.ZERO,
		(uv_on[1] - uv_on[0]).length() / maxf((uv[1] - uv[0]).length(), 0.000001)])
	_check_shapes(meshes[0], merged)
	_check_vertices(meshes, merged, atlas)


## Formas VRM presentes y a 0; la del cuerpo, con el mismo desplazamiento en los vértices del cuerpo.
func _check_shapes(body: MeshInstance3D, merged: MeshInstance3D) -> void:
	var names := []
	for k in merged.mesh.get_blend_shape_count():
		names.append(String(merged.mesh.get_blend_shape_name(k)))
	check("formas VRM en la malla junta", VRM.all(func(n: String) -> bool: return names.has(n)), str(names))
	check("formas a 0", range(names.size()).all(func(k: int) -> bool: return merged.get_blend_shape_value(k) == 0.0))
	var base: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var base_on: PackedVector3Array = merged.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst := 0.0
	for k in body.mesh.get_blend_shape_count():
		var name: StringName = body.mesh.get_blend_shape_name(k)
		var shape: PackedVector3Array = body.mesh.surface_get_blend_shape_arrays(0)[k][Mesh.ARRAY_VERTEX]
		var shape_on: PackedVector3Array = merged.mesh.surface_get_blend_shape_arrays(0)[names.find(String(name))][Mesh.ARRAY_VERTEX]
		for v in range(0, base.size(), STRIDE):
			worst = maxf(worst, ((shape[v] - base[v]) - (shape_on[v] - base_on[v])).length())
	print("  MEDIDA forma del cuerpo: diferencia mayor %.7f m" % worst)
	check("las formas del cuerpo mueven lo mismo", worst < SHAPE_TOL, "%.7f" % worst)


## Posición, color por vértice, pesos (en el mismo hueso) y color del atlas de cada vértice muestreado.
func _check_vertices(meshes: Array, merged: MeshInstance3D, atlas: Image) -> void:
	var on := merged.mesh.surface_get_arrays(0)
	var first := 0
	var stats := {"position": 0, "color": 0, "weights": 0, "bone": 0, "flat": 0, "flat_n": 0, "tex": 0, "tex_n": 0, "worst_sum": 0.0}
	for mesh: MeshInstance3D in meshes:
		for s in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(s)
			var material := mesh.mesh.surface_get_material(s) as BaseMaterial3D
			var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			_check_surface(arrays, material, mesh.skin, merged.skin, on, first, atlas, stats)
			first += count * (2 if material.cull_mode == BaseMaterial3D.CULL_DISABLED else 1)
	check("tantos vértices como las partes (más las de dos caras)", first == (on[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
		"%d / %d" % [first, (on[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()])
	check("posiciones iguales", stats["position"] == 0, "%d distintas" % stats["position"])
	check("color por vértice: el mismo RGB", stats["color"] == 0, "%d distintos" % stats["color"])
	print("  MEDIDA pesos: suma con la mayor diferencia de 1: %.6f" % stats["worst_sum"])
	check("pesos: 4 por vértice y suman 1", stats["weights"] == 0, "%d mal" % stats["weights"])
	check("cada peso, en el mismo hueso", stats["bone"] == 0, "%d en otro hueso" % stats["bone"])
	check("color liso: el del atlas", stats["flat"] == stats["flat_n"] and stats["flat_n"] > 0, "%d / %d" % [stats["flat"], stats["flat_n"]])
	var share: float = float(stats["tex"]) / maxi(1, stats["tex_n"])
	print("  MEDIDA vértices con textura que coinciden con el atlas: %.3f (%d)" % [share, stats["tex_n"]])
	check("con textura: el color del atlas", share >= VERTEX_SHARE and stats["tex_n"] > 0, "%.3f" % share)


func _check_surface(arrays: Array, material: BaseMaterial3D, skin: Skin, skin_on: Skin, on: Array, first: int, atlas: Image,
		stats: Dictionary) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: Variant = arrays[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var texture: Image = material.albedo_texture.get_image() if material.albedo_texture != null and uv != null else null
	if texture != null and texture.is_compressed():
		texture.decompress()
	var transparent := material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	for v in range(0, vertices.size(), STRIDE):
		var w := first + v
		if not (on[Mesh.ARRAY_VERTEX][w] as Vector3).is_equal_approx(vertices[v]):
			stats["position"] += 1
		var c: Color = colors[v] if colors != null else Color.WHITE
		var c_on: Color = on[Mesh.ARRAY_COLOR][w]
		if not Color(c, 0).is_equal_approx(Color(c_on, 0)):
			stats["color"] += 1
		var total := 0.0
		for k in 4:
			var weight: float = on[Mesh.ARRAY_WEIGHTS][4 * w + k]
			total += weight
			if weight > 0.0 and skin_on.get_bind_bone(on[Mesh.ARRAY_BONES][4 * w + k]) != skin.get_bind_bone(bones[4 * v + k]):
				stats["bone"] += 1
			if absf(weight - weights[4 * v + k]) > 0.0:
				stats["weights"] += 1
		stats["worst_sum"] = maxf(stats["worst_sum"], absf(total - 1.0))
		if absf(total - 1.0) > WEIGHT_TOL:
			stats["weights"] += 1
		var expected := _expected(material, texture, uv[v] if uv != null else Vector2.ZERO, transparent)
		var uv_on: Vector2 = on[Mesh.ARRAY_TEX_UV][w]
		var got := atlas.get_pixelv(Vector2i((uv_on * Vector2(atlas.get_size())).floor()).clamp(Vector2i.ZERO, atlas.get_size() - Vector2i.ONE))
		var ok := _close(expected, got, FLAT_TOL if texture == null else VERTEX_TOL, transparent)
		stats["flat" if texture == null else "tex"] += 1 if ok else 0
		stats["flat_n" if texture == null else "tex_n"] += 1


## Lo que se ve de la parte por separado: color del material por la textura (en lineal), el píxel más cercano.
func _expected(material: BaseMaterial3D, texture: Image, uv: Vector2, transparent: bool) -> Color:
	var color := material.albedo_color
	if texture == null:
		return color if transparent else Color(color, 1.0)
	var size := texture.get_size()
	var pixel := texture.get_pixel(clampi(floori(fposmod(uv.x, 1.0) * size.x), 0, size.x - 1),
		clampi(floori(fposmod(uv.y, 1.0) * size.y), 0, size.y - 1))
	var mixed := (pixel.srgb_to_linear() * color.srgb_to_linear()).linear_to_srgb()
	return Color(mixed, pixel.a * color.a if transparent else 1.0)


## Iguales dentro de tol; en las transparentes, el RGB solo cuenta donde se ve (alfa ≥ 0,5), y el recorte, igual.
func _close(a: Color, b: Color, tol: float, transparent: bool) -> bool:
	if transparent and ((a.a >= 0.5) != (b.a >= 0.5)):
		return false
	if transparent and a.a < 0.5:
		return true
	return absf(a.r - b.r) <= tol and absf(a.g - b.g) <= tol and absf(a.b - b.b) <= tol and absf(a.a - b.a) <= tol
