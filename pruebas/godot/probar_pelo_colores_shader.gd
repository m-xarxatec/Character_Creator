extends SceneTree
# M22 (ruta/pasos/M22_pelo_colores.md): el shader de pieza pinta el pelo de varios colores como dice HairColors.amount.
# Un cuadrado con UV2.x de 0 (izquierda) a 1 (derecha), material de pieza (anime y clásico) sin luz, color rojo y
# segundo color azul: en «puntas» la izquierda sale roja y la derecha azul; en «un color», las dos rojas.
# NECESITA VENTANA (compila y dibuja el shader).
# Uso: (ulimit -v 8000000; DISPLAY=:1 timeout 120 godot --path pruebas/godot -s probar_pelo_colores_shader.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en PieceShader.PICK, sin la línea de la mezcla M22 -> falla «puntas: la derecha, del segundo color».

const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")
const HairColors := preload("res://../../godot/addons/creador/hair_colors.gd")
const SIZE := 64
const PIXEL_TOL := 0.05  # PROVISIONAL (M22): diferencia por canal del píxel con el color puro (8 bits y filtrado)

var failures := 0


func _initialize() -> void:
	if RenderingServer.get_rendering_device() == null and DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.position = Vector3(0, 0, 2)
	viewport.add_child(camera)
	var quad := MeshInstance3D.new()
	quad.mesh = _quad()
	viewport.add_child(quad)
	for soft: bool in [true, false]:
		var material := ShaderMaterial.new()
		material.shader = PieceShader.get_shader(soft)
		PieceShader.init_zones(material, Color.RED)
		material.set_shader_parameter("unlit", true)
		quad.material_override = material
		var style := "anime" if soft else "clásico"
		HairColors.set_settings(quad, {"modo": "puntas", "color": Color.BLUE, "donde": 0.5, "suavidad": 0.0})
		var sides := await _sides(viewport)
		print("  MEDIDA %s, puntas: izquierda %s, derecha %s" % [style, sides[0], sides[1]])
		check(style + ", puntas: la izquierda, del color de la pieza", _near(sides[0], Color.RED))
		check(style + ", puntas: la derecha, del segundo color", _near(sides[1], Color.BLUE))
		HairColors.set_settings(quad, {"modo": "liso", "color": Color.BLUE, "donde": 0.5, "suavidad": 0.0})
		sides = await _sides(viewport)
		check(style + ", un color: las dos del color de la pieza", _near(sides[0], Color.RED) and _near(sides[1], Color.RED))
	viewport.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Cuadrado de 2 × 2 m mirando a +Z, con UV2.x de 0 (izquierda) a 1 (derecha).
func _quad() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 0.5), Vector2(0, 0.5)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Los píxeles a un 20 % de cada lado, a media altura.
func _sides(viewport: SubViewport) -> Array:
	for i in 4:
		await process_frame
	var image := viewport.get_texture().get_image()
	return [image.get_pixel(SIZE / 5, SIZE / 2), image.get_pixel(SIZE * 4 / 5, SIZE / 2)]


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < PIXEL_TOL and absf(a.g - b.g) < PIXEL_TOL and absf(a.b - b.b) < PIXEL_TOL
