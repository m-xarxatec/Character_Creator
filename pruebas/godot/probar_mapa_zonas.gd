extends SceneTree
# Paso M61b1 (ruta/pasos/M61b_mas_zonas.md §6): el shader de pieza lee la zona de un mapa (R8, id por píxel) si la pieza
# lo tiene; sin mapa, del color por vértice, como antes. Un cuadrado de frente (cámara ortogonal, unlit: cada píxel con
# su color exacto) con zonas por vértice 0 (mitad izquierda) y 5 (derecha), y un mapa con 20, 9 y 31 en franjas de u.
# Comprueba por píxel: sin mapa, las zonas 0 y 5; con mapa, las 20, 9 y 31 (por píxel: 20 y 9 caen en la misma mitad);
# la 9 de cristal, transparente; sin mapa otra vez, las de vértice; el mapa sigue tras cambiar de estilo y está en el
# contorno y en la pasada del cristal.
# Uso: (ulimit -v 8000000; DISPLAY=:1 timeout 120 godot --path pruebas/godot -s probar_mapa_zonas.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PieceShader.UNIFORMS, zone_of sin mirar el mapa («has_zone_map && false») -> «con mapa: …».

const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const COLORS := {0: Color(1, 0, 0), 5: Color(0, 1, 0), 20: Color(0, 0, 1), 9: Color(1, 1, 0), 31: Color(1, 0, 1)}
const SPOTS := {"izquierda": -0.75, "centro": -0.25, "derecha": 0.5}  # x del cuadrado; u = (x + 1) / 2

var failures := 0
var camera: Camera3D


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("  FALLO necesita ventana (DISPLAY=:1)")
		print("RESULTADO: 1 FALLOS")
		quit(1)
		return
	RenderingServer.set_default_clear_color(Color.BLACK)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	camera.position = Vector3(0, 0, 3)
	root.add_child(camera)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad()
	root.add_child(mesh)
	var material := BodyMaterial.apply(mesh, true, true)
	PieceShader.init_zones(material, Color.WHITE, true)
	for zone: int in COLORS:
		PieceShader.set_mesh_zone(mesh, zone, COLORS[zone], {"zone_alpha": 0.85} if zone == 9 else {})
	BodyMaterial.set_unlit(mesh, true)
	check("32 zonas en el shader", PieceShader.ZONES == 32 and PieceShader.compose(true).contains("zone_color[32]"))

	var seen := await _colors()
	check("sin mapa: zonas por vértice 0 y 5", _near(seen["izquierda"], COLORS[0]) and _near(seen["centro"], COLORS[0])
		and _near(seen["derecha"], COLORS[5]), str(seen))

	PieceShader.set_zone_map(mesh, ImageTexture.create_from_image(_map()))
	seen = await _colors()
	check("con mapa: zonas 20 y 31 por píxel", _near(seen["izquierda"], COLORS[20]) and _near(seen["derecha"], COLORS[31]),
		str(seen))
	var glass: Color = seen["centro"]
	check("con mapa: la zona 9 (cristal) transparente", glass.r > 0.05 and glass.r < 0.7 and glass.b < 0.1, str(glass))
	var outline := material.get_meta("outline") as ShaderMaterial
	var pass_glass := PieceShader.glass_of(mesh)
	check("el mapa, en el contorno y en el cristal", outline.get_shader_parameter("has_zone_map") == true
		and outline.get_shader_parameter("zone_map") != null and pass_glass != null
		and pass_glass.get_shader_parameter("has_zone_map") == true and pass_glass.get_shader_parameter("zone_map") != null)
	check("el contorno no se dibuja en la zona 9", (int(outline.get_shader_parameter("glass_zones")) >> 9) & 1 == 1)

	BodyMaterial.set_style(mesh, false, true)
	BodyMaterial.set_unlit(mesh, true)
	seen = await _colors()
	check("tras cambiar de estilo, el mapa sigue", material.get_shader_parameter("has_zone_map") == true
		and _near(seen["izquierda"], COLORS[20]) and _near(seen["derecha"], COLORS[31]), str(seen))

	PieceShader.set_zone_map(mesh, null)
	seen = await _colors()
	check("sin mapa otra vez: zonas por vértice", _near(seen["izquierda"], COLORS[0]) and _near(seen["derecha"], COLORS[5])
		and outline.get_shader_parameter("has_zone_map") == false, str(seen))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Dos cuadrados (x de -1 a 0 y de 0 a 1): color por vértice de la zona 0 a la izquierda y de la 5 a la derecha.
func _quad() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	for half: Array in [[-1.0, Color(0, 0, 0)], [0.0, Color(1, 0, 1)]]:
		for corner: Vector2 in [Vector2(0, -1), Vector2(1, 1), Vector2(1, -1), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:  # horario: de frente
			vertices.append(Vector3(half[0] + corner.x, corner.y, 0))
			colors.append(half[1])
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for v in vertices:
		uvs.append(Vector2((v.x + 1.0) / 2.0, (1.0 - v.y) / 2.0))
		normals.append(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Mapa 64×64 (R8): u < 0,25 → 20; u < 0,5 → 9; el resto → 31.
func _map() -> Image:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_R8)
	for x in 64:
		var zone := 20 if x < 16 else (9 if x < 32 else 31)
		for y in 64:
			image.set_pixel(x, y, Color(zone / 255.0, 0, 0))
	return image


## Color de la pantalla en cada punto de SPOTS (tras dibujar).
func _colors() -> Dictionary:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var out := {}
	for name: String in SPOTS:
		var at := camera.unproject_position(Vector3(SPOTS[name], 0.0, 0.0))
		out[name] = image.get_pixelv(Vector2i(at))
	return out


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.1 and absf(a.g - b.g) < 0.1 and absf(a.b - b.b) < 0.1
