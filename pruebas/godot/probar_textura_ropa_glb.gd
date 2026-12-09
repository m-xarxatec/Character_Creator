extends SceneTree
# Paso M27b (ruta/pasos/M27b_textura_ropa_glb.md): la textura de material (trama, rayado, escamas) horneada en el .glb.
# - Sin ventana: el horneado (pattern_bake.gd) da en cada píxel el tono de MaterialPattern.tone (cuadrados con UV
#   conocidas); zona sin textura en blanco; con dos superficies en el mismo píxel gana la de fuera; la costura no se
#   pinta; la textura propia se multiplica (alfa igual); sin UV o sin textura, nada.
# - Con el programa entero (main.gd): el body con arnés (con UV) con trama y rayado sale con la imagen en sus zonas y el
#   dibujo en las UV de sus vértices; el escudo redondo (sin UV) con textura sale sin imagen. Mide cuánto sube el .glb.
# - Con ventana (--ventana): el shader del editor (GPU) da los mismos números que MaterialPattern.tone (CPU).
# Uso:
#   (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_textura_ropa_glb.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
#   (ulimit -v 8000000; DISPLAY=:1 timeout 300 godot --path pruebas/godot -s probar_textura_ropa_glb.gd -- --ventana 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en PatternBake._to_image, sin linear_to_srgb -> fallan «cuadrado», «textura propia» y «vértices»;
# con ventana, MaterialPattern.DEPTH 0,6 -> 0,5 -> falla «GPU = CPU» (hechos y deshechos el 2026-12-09).

const SUIT := "claude_bodysuit_arnes/bodysuit_arnes"  # UV del cilindro sin solapes (zonas: 0 tela, 1 detalle, 2 cinta)
const SHIELD := "claude_escudos/escudo_redondo"
const OUT := "user://prueba_textura_ropa_glb.glb"
const BYTE := 1.5 / 255.0  # el redondeo a 8 bits (y medio más)
const VERTEX_TOL := 0.05  # PROVISIONAL (M27b): diferencia admitida en el vértice (el píxel está a <1 px de él)
const VERTEX_SHARE := 0.8  # PROVISIONAL (M27b): parte mínima de vértices que coinciden (medido: 0,868 con textura y 0,825 sin
# ella; los que no, están en un salto del rayado o bajo una cinta, que se queda el píxel)
const GPU_TOL := 0.01  # PROVISIONAL (M27b): diferencia admitida entre GPU y CPU en un píxel (medido: 0,0024 la mayor)
const GPU_SHARE := 0.97  # PROVISIONAL (M27b): parte mínima de píxeles que coinciden (medido: 1,0000)

var failures := 0
var repo: String
var bake
var pattern
var piece
var library


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	bake = load(repo.path_join("godot/addons/creador/pattern_bake.gd"))
	pattern = load(repo.path_join("godot/addons/creador/material_pattern.gd"))
	piece = load(repo.path_join("godot/addons/creador/piece_shader.gd"))
	library = load(repo.path_join("godot/addons/creador/material_library.gd"))
	_check_squares()
	_check_rules()
	if "--ventana" in OS.get_cmdline_user_args():
		await _check_gpu()
	else:
		await _check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _pattern(kinds: Dictionary, zones := false, cell := 0.02, strength := 1.0) -> Dictionary:
	var result := {"zones": zones, "kind": PackedFloat32Array(), "strength": PackedFloat32Array(), "cell": PackedFloat32Array()}
	for code in 8:
		result["kind"].append(kinds.get(code, 0))
		result["strength"].append(strength)
		result["cell"].append(cell)
	return result


## Cuadrado de lado 1 m: posición = origen + u·e1 + v·e2, UV de 0 a 1, una normal fija y un código de zona.
func _square(origin: Vector3, e1: Vector3, e2: Vector3, normal: Vector3, zone := Color.BLACK, uv_shift := Vector2.ZERO) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(uvs.map(func(uv: Vector2) -> Vector3: return origin + e1 * uv.x + e2 * uv.y))
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([normal, normal, normal, normal])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(uvs.map(func(uv: Vector2) -> Vector2: return uv * 0.999 + uv_shift))
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([zone, zone, zone, zone])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	return arrays


func _encode(tone: float) -> float:
	return Color(tone, 0, 0).linear_to_srgb().r


## Cada píxel (uno de cada 5) = el tono de su centro, codificado en sRGB.
func _check_squares() -> void:
	var normal := Vector3(1, 2, 3).normalized()
	for kind in [1, 2, 3]:
		var arrays := _square(Vector3(0.1, 0.2, 0.3), Vector3(1, 0, 0), Vector3(0, 0.6, 0.8), normal)
		var image: Image = bake.bake(arrays, _pattern({0: kind}))
		var worst := 0.0
		var size: int = bake.SIZE
		for y in range(0, size - 2, 5):
			for x in range(0, size - 2, 5):
				var uv := Vector2(x + 0.5, y + 0.5) / size / 0.999
				var pos := Vector3(0.1, 0.2, 0.3) + Vector3(1, 0, 0) * uv.x + Vector3(0, 0.6, 0.8) * uv.y
				var expected := _encode(pattern.tone(kind, pos, normal, 0.02, 1.0))
				worst = maxf(worst, absf(image.get_pixel(x, y).r - expected))
		print("  MEDIDA cuadrado %d: diferencia mayor %.4f" % [kind, worst])
		check("cuadrado con la textura %d: cada píxel, el tono de su centro" % kind, image != null and worst < BYTE, "%.4f" % worst)


func _check_rules() -> void:
	var front := _square(Vector3(-0.5, 0, 0.3), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3.BACK, Color(1, 0, 0))
	var inner := _square(Vector3(-0.5, 0, 0.1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3.BACK)
	var back := _square(Vector3(-0.5, 0, -0.3), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3.FORWARD, Color(1, 0, 0))
	back[Mesh.ARRAY_TEX_UV] = PackedVector2Array(Array(back[Mesh.ARRAY_TEX_UV]).map(func(uv: Vector2) -> Vector2: return uv * 0.01))
	front = _join(front, back)  # con la de atrás, el eje queda en z = 0: fuera a 0,3 m y dentro a 0,1 m
	var plain: Image = bake.bake(_join(front, inner), _pattern({1: 1}, true))  # fuera, zona 1 con trama; dentro, zona 0 sin nada
	var center := Vector2i(bake.SIZE / 2, bake.SIZE / 2)
	check("dos superficies en el mismo píxel: gana la de fuera", plain != null and plain.get_pixel(center.x, center.y).r < 0.99)
	var swapped: Image = bake.bake(_join(inner, front), _pattern({1: 1}, true))
	check("... aunque vaya antes en la malla", swapped != null and swapped.get_data() == plain.get_data())
	var outer_plain: Image = bake.bake(_join(front, inner), _pattern({0: 1}, true))
	check("zona de fuera sin textura: blanco (y sin ningún dibujo, sin imagen)", outer_plain == null)
	var seam := _square(Vector3.ZERO, Vector3(0.1, 0, 0), Vector3(0, 0.05, 0), Vector3.BACK)
	seam[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.9, 0.4), Vector2(0.1, 0.4), Vector2(0.1, 0.45), Vector2(0.9, 0.45)])
	for corner: Vector2 in [Vector2(0, 0), Vector2(0, 0.6), Vector2(0.6, 0.6)]:  # tres cuadrados normales, sin costura
		var normal := _square(Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3.BACK)
		normal[Mesh.ARRAY_TEX_UV] = PackedVector2Array(Array(normal[Mesh.ARRAY_TEX_UV]).map(func(uv: Vector2) -> Vector2: return uv * 0.3 + corner))
		seam = _join(seam, normal)
	var crossed: Image = bake.bake(seam, _pattern({0: 1}))
	check("un triángulo que cruza la costura no se pinta", crossed != null
		and crossed.get_pixel(bake.SIZE / 2, int(bake.SIZE * 0.425)) == Color.WHITE)
	var no_uv := _square(Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3.BACK)
	no_uv[Mesh.ARRAY_TEX_UV] = null
	check("sin UV: sin imagen (y no falla)", bake.bake(no_uv, _pattern({0: 1})) == null)
	var base := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	base.fill(Color(0.8, 0.4, 0.2, 0.5))
	var source := base.get_pixel(0, 0).srgb_to_linear()
	var tinted: Image = bake.bake(_square(Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3.BACK), _pattern({0: 3}, false, 0.3), base)
	var worst := 0.0
	var alpha_ok := tinted != null
	if tinted != null:
		for y in 8:
			for x in 8:
				var pos := Vector3((x + 0.5) / 8.0 / 0.999, (y + 0.5) / 8.0 / 0.999, 0)
				var tone: float = pattern.tone(3, pos, Vector3.BACK, 0.3, 1.0)
				var got := tinted.get_pixel(x, y)
				for k in 3:
					worst = maxf(worst, absf(got[k] - _encode(source[k] * tone)))
				alpha_ok = alpha_ok and absf(got.a - 0.5) < BYTE
	check("con textura propia: su color × el tono, el alfa igual", tinted != null and worst < BYTE * 2 and alpha_ok, "%.4f" % worst)
	var material := ShaderMaterial.new()
	material.shader = piece.get_shader(true)
	piece.init_zones(material, Color.WHITE, true)
	check("sin textura activa: read da {}", bake.read(material).is_empty())
	piece.set_zone(material, 4, Color.WHITE, library.to_shader({"textura": 2.0, "textura_fuerza": 0.5, "textura_tamano": 0.3}))
	var read: Dictionary = bake.read(material)
	check("con textura en una zona: read da sus valores", not read.is_empty() and read["kind"][4] == 2.0 and read["zones"])


func _join(a: Array, b: Array) -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		result[kind] = a[kind] + b[kind]
	var shifted := PackedInt32Array()
	for i: int in b[Mesh.ARRAY_INDEX]:
		shifted.append(i + (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	result[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX] + shifted
	return result


## El programa entero: body (con UV) y escudo (sin UV), con y sin textura.
func _check_export() -> void:
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("el body se pone", view.set_piece(SUIT.get_base_dir(), SUIT.get_file(), true))
	check("el escudo se pone", view.set_piece(SHIELD.get_base_dir(), SHIELD.get_file(), true))
	var start := Time.get_ticks_msec()
	check("se exporta sin textura", view.export_glb(OUT) == OK)
	var plain_ms := Time.get_ticks_msec() - start
	var plain_size := FileAccess.get_file_as_bytes(OUT).size()
	var weave: Dictionary = view.materials.to_shader(view.materials.complete({"textura": 1.0, "textura_fuerza": 1.0, "textura_tamano": 1.0}))
	var brushed: Dictionary = view.materials.to_shader(view.materials.complete({"textura": 2.0, "textura_fuerza": 1.0, "textura_tamano": 1.0, "metal": 0.9}))
	var suit_mesh: MeshInstance3D = view.meshes_of(SUIT)[0]
	piece.set_mesh_zone(suit_mesh, 0, view.get_zone_color(SUIT, 0), weave)
	piece.set_mesh_zone(suit_mesh, 2, view.get_zone_color(SUIT, 2), brushed)
	for mesh: MeshInstance3D in view.meshes_of(SHIELD):
		piece.set_mesh_zone(mesh, 0, Color.GRAY, brushed)
	start = Time.get_ticks_msec()
	check("se exporta con textura", view.export_glb(OUT) == OK)
	var textured_size := FileAccess.get_file_as_bytes(OUT).size()
	print("  MEDIDA exportar: %d ms sin textura, %d ms con ella; .glb %d → %d bytes (+%d KB)" % [plain_ms, Time.get_ticks_msec() - start,
		plain_size, textured_size, (textured_size - plain_size) / 1024])
	_check_file(view)
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")


func _check_file(view) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(OUT, state) != OK:
		check("el .glb se vuelve a leer", false)
		return
	var scene := document.generate_scene(state)
	root.add_child(scene)
	var suit: MeshInstance3D = null
	var shield_textured := false
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var name := String(mesh.name).to_lower()
		if name.contains("bodysuit_arnes"):
			suit = mesh
		elif name.contains("escudo"):
			for surface in mesh.mesh.get_surface_count():
				shield_textured = shield_textured or (mesh.mesh.surface_get_material(surface) as BaseMaterial3D).albedo_texture != null
	check("el escudo (sin UV) sale sin imagen", not shield_textured)
	check("el body está en el .glb", suit != null)
	if suit == null:
		return
	var textures := {}
	for surface in suit.mesh.get_surface_count():
		var material := suit.mesh.surface_get_material(surface) as BaseMaterial3D
		if material.albedo_texture != null:
			textures[material.albedo_texture] = true
	check("todas las zonas del body con la imagen", textures.size() >= 1 and range(suit.mesh.get_surface_count()).all(
		func(s: int) -> bool: return (suit.mesh.surface_get_material(s) as BaseMaterial3D).albedo_texture != null), str(textures.size()))
	print("  MEDIDA imágenes en el .glb: %d; texturas del body al leerlo: %d" % [state.get_images().size(), textures.size()])
	if textures.is_empty():
		return
	var image: Image = (textures.keys()[0] as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	_check_vertices(view, suit, image)


## En cada vértice del body: el píxel de su UV = el tono de su zona en su posición.
func _check_vertices(view, suit: MeshInstance3D, image: Image) -> void:
	var cell: float = library.TEX_CELL_MAX
	var good := 0
	var total := 0
	var flat_good := 0
	var flat_total := 0
	for surface in suit.mesh.get_surface_count():
		var code := int(suit.mesh.surface_get_material(surface).resource_name.get_slice("_zona", 1))
		var kind: int = {0: 1, 2: 2}.get(code, 0)
		var arrays := suit.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in range(0, vertices.size(), 3):
			var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
			var x := posmod(int(floor(uv.x * image.get_width())), image.get_width())
			var y := posmod(int(floor(uv.y * image.get_height())), image.get_height())
			var expected := _encode(pattern.tone(kind, vertices[i], arrays[Mesh.ARRAY_NORMAL][i], cell, 1.0))
			var ok := absf(image.get_pixel(x, y).r - expected) < VERTEX_TOL
			if kind > 0:
				total += 1
				good += int(ok)
			else:
				flat_total += 1
				flat_good += int(ok)
	var share := float(good) / maxi(total, 1)
	var flat_share := float(flat_good) / maxi(flat_total, 1)
	print("  MEDIDA vértices con textura que coinciden: %.3f de %d; sin textura, en blanco: %.3f de %d" % [share, total, flat_share, flat_total])
	check("el dibujo en las UV de los vértices (trama y rayado)", total > 0 and share >= VERTEX_SHARE, "%.3f" % share)
	check("las zonas sin textura, en blanco", flat_total > 0 and flat_share >= VERTEX_SHARE, "%.3f" % flat_share)


## Con ventana: el cuadrado unlit blanco de M27; cada píxel de la pantalla = el tono de la CPU en su punto.
func _check_gpu() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(64, 64)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.2
	camera.position.z = 3.0
	port.add_child(camera)
	var material := ShaderMaterial.new()
	material.shader = piece.get_shader(true)
	piece.init_zones(material, Color.WHITE)
	material.set_shader_parameter("unlit", true)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad()
	mesh.material_override = material
	port.add_child(mesh)
	for kind in [0, 1, 2, 3]:
		var values: Dictionary = library.to_shader({"textura": float(kind), "textura_fuerza": 1.0, "textura_tamano": 0.1})
		piece.set_zone(material, 0, Color.WHITE, values)
		for i in 6:
			await process_frame
		var image := port.get_texture().get_image()
		var good := 0
		var worst := 0.0
		for y in 64:
			for x in 64:
				var pos := Vector3(-0.1 + (x + 0.5) * 0.2 / 64.0, 0.1 - (y + 0.5) * 0.2 / 64.0, 0.0)
				var expected := _encode(pattern.tone(kind, pos, Vector3.BACK, values["zone_tex_cell"], 1.0))
				var difference := absf(image.get_pixel(x, y).r - expected)
				worst = maxf(worst, difference)
				good += int(difference < GPU_TOL)
		var share := good / 4096.0
		print("  MEDIDA GPU = CPU, textura %d: %.4f de los píxeles; diferencia mayor %.4f" % [kind, share, worst])
		check("GPU = CPU con la textura %d" % kind, share >= GPU_SHARE, "%.4f" % share)
	port.queue_free()


func _quad() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
