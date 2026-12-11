extends SceneTree
# Paso M61b2 (ruta/pasos/M61b_mas_zonas.md §M61b2): una pieza con mapa de zonas sale en el .glb con las zonas opacas
# horneadas en texturas (superficie «<pieza>_mapa») y cada zona de cristal en su superficie BLEND («<pieza>_zonaN»).
# Con el programa entero (main.gd), el casco felino con un mapa hecho aquí (franjas de u: 20 neón con trama, 9 cristal,
# 31 metal). Se exporta y se relee el .glb: dos superficies, los mismos triángulos, sin color por vértice, el cristal solo
# en su franja; en las texturas, el color, la trama, el metal y la emisión de cada franja. Con una textura con alfa
# (M60c), la opaca recortada (MASK 0,5) y el cristal BLEND. Sin mapa otra vez, una superficie por zona (como antes).
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_exportar_mapa_zonas.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en GlbExporter.after_bake, quitar la llamada a ZoneMapBake.split -> «dos superficies…»; en
# PatternBake._tones, no mirar el mapa -> «la trama, en la zona 20…». Con «-- --guardar» deja el .glb con mapa (para verlo).

const PACK := "claude_cascos_felinos_v2"
const PIECE := "casco_felino_v2"
const OUT := "user://prueba_exportar_mapa_zonas.glb"
const SIZE := 256  # lado del mapa
const STRIPES := {20: 0.0, 9: 1.0 / 3.0, 31: 2.0 / 3.0}  # código → u donde empieza su franja
const COLORS := {20: Color(0.9, 0.3, 0.1), 9: Color(0.6, 0.8, 1.0), 31: Color(0.2, 0.5, 0.3)}
const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")
const ZoneExport := preload("res://../../godot/addons/creador/zone_export.gd")
const MaterialLibrary := preload("res://../../godot/addons/creador/material_library.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var key := PACK + "/" + PIECE
	check("el casco se pone", view.set_piece(PACK, PIECE, true))
	var mesh: MeshInstance3D = view.meshes_of(key)[0]
	var neon: Dictionary = view.materials.values("neon")
	neon.merge({"textura": 1.0, "textura_fuerza": 0.8, "textura_tamano": 0.02}, true)
	var values := {20: neon, 9: view.materials.values("cristal"), 31: view.materials.values("metal")}
	for code: int in values:
		PieceShader.set_mesh_zone(mesh, code, COLORS[code], MaterialLibrary.to_shader(view.materials.complete(values[code])))
	PieceShader.set_zone_map(mesh, ImageTexture.create_from_image(_map()))
	var triangles: int = (mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var start := Time.get_ticks_msec()
	check("se exporta", view.export_glb(OUT) == OK)
	print("  MEDIDA exportar con el casco con mapa: %d ms" % (Time.get_ticks_msec() - start))
	var label := _label()
	if "--guardar" in OS.get_cmdline_user_args():
		DirAccess.copy_absolute(OUT, OUT.get_basename() + "_guardado.glb")
	_check_surfaces(label, triangles)
	_check_images(label, values)
	_check_cut(mesh, view, label)
	PieceShader.set_zone_map(mesh, null)
	check("sin mapa: se exporta", view.export_glb(OUT) == OK)
	var names: Array = _file()["json"].get("materials", []).map(func(m: Dictionary) -> String: return m.get("name", ""))
	check("sin mapa: una superficie por zona, como antes", not names.has(label + "_mapa") and names.has(label + "_zona0"), str(names))
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## El mapa: tres franjas de u (R8, id = rojo × 255).
func _map() -> Image:
	var map := Image.create(SIZE, SIZE, false, Image.FORMAT_R8)
	for x in SIZE:
		var code := _stripe((x + 0.5) / SIZE)
		map.fill_rect(Rect2i(x, 0, 1, SIZE), Color8(code, 0, 0))
	return map


func _stripe(u: float) -> int:
	var result := 20
	for code: int in STRIPES:
		if u >= STRIPES[code]:
			result = code
	return result


## El nombre de los materiales del casco en el archivo (el de su superficie opaca sin «_mapa»).
func _label() -> String:
	for material: Dictionary in _file()["json"].get("materials", []):
		if String(material.get("name", "")).ends_with("_mapa"):
			return String(material["name"]).trim_suffix("_mapa")
	return "?"


## Superficies, triángulos y franja del cristal, en el .glb leído con GLTFDocument.
func _check_surfaces(label: String, triangles: int) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(OUT, state) != OK:
		check("el .glb se vuelve a leer", false)
		return
	var scene := document.generate_scene(state)
	root.add_child(scene)
	var helmet: MeshInstance3D = null
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for surface in found.mesh.get_surface_count():
			if found.mesh.surface_get_material(surface).resource_name == label + "_mapa":
				helmet = found
	var names := []
	if helmet != null:
		for surface in helmet.mesh.get_surface_count():
			names.append(helmet.mesh.surface_get_material(surface).resource_name)
	check("dos superficies: las zonas opacas y el cristal", names == [label + "_mapa", label + "_zona9"], str(names))
	if names.size() != 2:
		scene.free()
		return
	var total := 0
	var colored := false
	var misplaced := [0, 0]  # [cristal fuera de su franja, opaco dentro de la del cristal]
	var map := _map()
	for surface in 2:
		var arrays := helmet.mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		total += indices.size() / 3
		colored = colored or arrays[Mesh.ARRAY_COLOR] != null
		for t in range(0, indices.size(), 3):
			var glass := ZoneExport.zone_at(map, (uvs[indices[t]] + uvs[indices[t + 1]] + uvs[indices[t + 2]]) / 3.0) == 9
			if glass != (surface == 1):
				misplaced[surface] += 1
		print("  MEDIDA triángulos de la superficie %d: %d" % [surface, indices.size() / 3])
	check("los mismos triángulos que en el editor", total == triangles, "%d de %d" % [total, triangles])
	check("sin color por vértice", not colored)
	check("cada triángulo, en la superficie de la zona del centro de sus UV", misplaced == [0, 0], str(misplaced))
	check("el cristal, transparente (BLEND)", _material(_file(), label + "_zona9").get("alphaMode") == "BLEND")
	scene.free()


## Las texturas horneadas de la superficie opaca, por franja.
func _check_images(label: String, values: Dictionary) -> void:
	var file := _file()
	var opaque: Dictionary = _material(file, label + "_mapa")
	var pbr: Dictionary = opaque.get("pbrMetallicRoughness", {})
	var albedo := _image(file, pbr.get("baseColorTexture", {}))
	var orm := _image(file, pbr.get("metallicRoughnessTexture", {}))
	var glow := _image(file, opaque.get("emissiveTexture", {}))
	check("color, ORM y emisión en texturas", albedo != null and orm != null and glow != null)
	if albedo == null or orm == null or glow == null:
		return
	var y := albedo.get_height() / 2
	var metal_x := int(0.85 * albedo.get_width())
	check("color de la 31 (metal), el de su zona", albedo.get_pixel(metal_x, y).is_equal_approx(_rounded(COLORS[31])),
		str([albedo.get_pixel(metal_x, y), COLORS[31]]))
	var darker := 0
	for x in int(albedo.get_width() / 3.0):
		for row in albedo.get_height():
			if albedo.get_pixel(x, row).r < COLORS[20].r - 0.02:
				darker += 1
	print("  MEDIDA píxeles con trama en la franja 20: %d" % darker)
	check("la trama, en la zona 20 del mapa (no en la del vértice)", darker > 0)
	var metal: float = MaterialLibrary.to_shader(values[31])["zone_metal"]
	check("metal de la 31 en el azul del ORM", absi(orm.get_pixel(metal_x, y).b8 - roundi(metal * 255.0)) <= 1,
		str([orm.get_pixel(metal_x, y).b8, metal]))
	check("la 20 (neón) sin metal", orm.get_pixel(int(0.15 * orm.get_width()), y).b8 <= roundi(MaterialLibrary.to_shader(values[20])["zone_metal"] * 255.0) + 1)
	var lit := glow.get_pixel(int(0.15 * glow.get_width()), y)
	check("emisión: la 20 con su color, la 31 apagada", lit.is_equal_approx(_rounded(COLORS[20]))
		and glow.get_pixel(metal_x, y) == Color.BLACK, str([lit, glow.get_pixel(metal_x, y)]))
	var strength: float = opaque.get("extensions", {}).get("KHR_materials_emissive_strength", {}).get("emissiveStrength", 1.0)
	var emission: float = MaterialLibrary.to_shader(values[20])["zone_emission"]
	check("la emisión más fuerte, en emissiveStrength", is_equal_approx(snappedf(strength, 0.001), snappedf(emission, 0.001)),
		str([strength, emission]))


## M60c: con una textura con alfa, la superficie opaca recortada (MASK 0,5) y el cristal mezclado (BLEND).
func _check_cut(mesh: MeshInstance3D, view, label: String) -> void:
	var image := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 1))
	image.set_pixel(0, 0, Color(1, 1, 1, 0))
	BodyMaterial.set_base_texture(mesh, ImageTexture.create_from_image(image))
	check("M60c: se exporta con la textura con alfa", view.export_glb(OUT) == OK)
	var file := _file()
	var opaque := _material(file, label + "_mapa")
	var glass := _material(file, label + "_zona9")
	check("M60c: la superficie opaca, recortada (MASK, 0,5)", opaque.get("alphaMode") == "MASK" and opaque.get("alphaCutoff") == 0.5,
		str([opaque.get("alphaMode"), opaque.get("alphaCutoff")]))
	check("M60c: el cristal, mezclado (BLEND)", glass.get("alphaMode") == "BLEND", str(glass.get("alphaMode")))
	BodyMaterial.set_base_texture(mesh, null)


## El color como sale en 8 bits.
func _rounded(color: Color) -> Color:
	return Color8(color.r8, color.g8, color.b8)


## {"json", "bin"} del .glb.
func _file() -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var length := bytes.decode_u32(12)
	var json: Dictionary = JSON.parse_string(bytes.slice(20, 20 + length).get_string_from_utf8())
	var bin_start := 20 + length
	return {"json": json, "bin": bytes.slice(bin_start + 8, bin_start + 8 + bytes.decode_u32(bin_start))}


func _material(file: Dictionary, name: String) -> Dictionary:
	for material: Dictionary in file["json"].get("materials", []):
		if material.get("name", "") == name:
			return material
	return {}


## La imagen (PNG) de una textura del archivo; null si no la hay.
func _image(file: Dictionary, info: Dictionary) -> Image:
	if not info.has("index"):
		return null
	var json: Dictionary = file["json"]
	var source: Dictionary = json["images"][int(json["textures"][int(info["index"])]["source"])]
	var view: Dictionary = json["bufferViews"][int(source["bufferView"])]
	var offset := int(view.get("byteOffset", 0))
	var image := Image.new()
	if image.load_png_from_buffer((file["bin"] as PackedByteArray).slice(offset, offset + int(view["byteLength"]))) != OK:
		return null
	return image
