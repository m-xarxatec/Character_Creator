extends SceneTree
# M63 (ruta/pasos/M63_texturas_pelo_quaternius.md): los 5 peinados de Quaternius con su textura. Con el programa entero
# (main.gd): cada uno, puesto, lleva su textura (base_tex, la de pack.json) y sus UV; el color elegido cambia el tinte
# y la textura sigue; sigue tras pasar a semirrealista y volver; exportado (un color y dos colores, M22), el material del
# peinado lleva la textura y la malla sus UV. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_textura_pelo.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en body_view.set_piece, no poner la textura (BodyMaterial.set_base_texture) -> fallan «lleva
# su textura», «sigue con otro color», «sigue en semirrealista» y «el .glb lleva la textura».

const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const PACK := "quaternius"
const HAIRS := ["hair_buns", "hair_long", "hair_buzzed", "hair_buzzed_female", "hair_simple_parted"]
const EXPORTED := {"hair_long": "puntas", "hair_buzzed": "liso"}  # M22: dos colores y uno
const OUT := "user://prueba_textura_pelo.glb"
const CHOSEN := Color(0.8, 0.1, 0.1)
const SECOND := Color(0.1, 0.3, 0.9)
const COLOR_TOL := 0.01  # M63 (aprobado por el usuario el 2026-12-14): el color del material sale en float; margen de redondeo

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view if main != null else null
	check("el programa carga", view != null)
	for id: String in HAIRS if view != null else []:
		_check_hair(view, PACK.path_join(id))
	for id: String in EXPORTED if view != null else {}:
		_check_glb(view, PACK.path_join(id), EXPORTED[id])
	if main != null:
		main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## ¿La malla lleva la textura de su pack.json (mismo tamaño y mismos píxeles)?
func _has_texture(view, key: String, mesh: MeshInstance3D) -> bool:
	var texture := BodyMaterial.get_base_texture(mesh)
	var wanted: Image = view.library.texture(PACK, key.get_file())
	if texture == null or wanted == null:
		return false
	var image := texture.get_image()
	image.clear_mipmaps()
	return image.get_size() == wanted.get_size() and image.get_data() == wanted.get_data()


## El color que multiplica la textura en el shader: el de la zona 0 (PieceShader) o skin_color.
func _tint(mesh: MeshInstance3D) -> Color:
	var material := mesh.material_override as ShaderMaterial
	var zones: Variant = material.get_shader_parameter("zone_color")
	var value: Variant = zones[0] if zones != null and zones.size() > 0 else material.get_shader_parameter("skin_color")
	return Color(value.x, value.y, value.z) if value is Vector3 else value


## Puesto: textura, UV, el color elegido como tinte y la textura tras cambiar de estilo.
func _check_hair(view, key: String) -> void:
	var id := key.get_file()
	check(id + ": se pone", view.set_piece(PACK, id, true))
	var mesh: MeshInstance3D = view.hair.get(key)
	if mesh == null:
		check(id + ": está en el pelo de la vista", false)
		return
	check(id + ": lleva su textura", _has_texture(view, key, mesh))
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
	check(id + ": la malla puesta tiene sus UV", uv is PackedVector2Array
		and (uv as PackedVector2Array).size() == (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	view.set_piece_color(key, CHOSEN)
	var tint := _tint(mesh)
	check(id + ": el color elegido tiñe y la textura sigue", tint.is_equal_approx(CHOSEN) and _has_texture(view, key, mesh),
		str(tint))
	view.set_style_name("semirrealista")
	var other := _has_texture(view, key, mesh)
	view.set_style_name("anime")
	check(id + ": sigue en semirrealista y al volver a anime", other and _has_texture(view, key, mesh))
	var image := BodyMaterial.get_base_texture(mesh).get_image() if BodyMaterial.get_base_texture(mesh) != null else null
	if image != null:
		var total := 0.0
		var data := image.get_data()
		for i in range(0, 1024 * 1024 * 3, 3 * 97):  # una muestra: el tinte medio (lineal) que da la textura
			total += Color8(data[i], data[i], data[i]).srgb_to_linear().r
		print("  MEDIDA %s: textura %dx%d, tinte medio lineal %.3f" % [id, image.get_width(), image.get_height(),
			total / ceili(1024 * 1024 / 97.0)])


## Exportado: el material del peinado con la textura (y su color en «liso»), la malla con UV.
func _check_glb(view, key: String, mode: String) -> void:
	var label := "%s, %s" % [key.get_file(), mode]
	view.set_piece(PACK, key.get_file(), true)
	view.set_piece_color(key, CHOSEN)
	view.set_hair_colors(key, {"modo": mode, "color": SECOND, "donde": 0.5, "suavidad": 0.0})
	var name := String(view.hair[key].name).to_lower()
	var start := Time.get_ticks_msec()
	check(label + ": se exporta", view.export_glb(OUT) == OK)
	print("  MEDIDA %s: .glb %.2f MB en %d ms" % [label, FileAccess.get_file_as_bytes(OUT).size() / 1e6,
		Time.get_ticks_msec() - start])
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(OUT, state) != OK:
		check(label + ": el .glb se vuelve a leer", false)
		return
	var scene := document.generate_scene(state)
	var found := false
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null or not material.resource_name.begins_with(name):  # al releer, Godot le añade un número
				continue
			found = true
			var texture := material.albedo_texture
			check(label + ": el .glb lleva la textura en el material del peinado", texture != null
				and texture.get_width() == 1024 and texture.get_height() == 1024)
			var uv: Variant = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
			check(label + ": y la malla sus UV", uv is PackedVector2Array and not (uv as PackedVector2Array).is_empty())
			var color := material.albedo_color
			check(label + ": con el color elegido (liso) o en blanco con color por vértice (dos colores)",
				Color.WHITE == color if mode != "liso" else maxf(maxf(absf(color.r - CHOSEN.r), absf(color.g - CHOSEN.g)),
					absf(color.b - CHOSEN.b)) < COLOR_TOL, str(color))
	check(label + ": el peinado está en el .glb", found)
	scene.free()
