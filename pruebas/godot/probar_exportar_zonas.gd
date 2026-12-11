extends SceneTree
# Paso MZ.5: el .glb lleva una superficie y un material glTF por zona. Con el programa entero (main.gd), el casco felino
# de serie (7 zonas, MZ.3) y tres zonas cambiadas: el visor en cristal, el neón en neón y el metal en metal.
# Se exporta, se vuelve a leer con GLTFDocument y se comprueba: una superficie por zona, los mismos triángulos, sin
# color por vértice, y metálico, rugosidad, alfa y emisión traducidos (zone_export.gd).
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_exportar_zonas.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en GlbExporter.after_bake, quitar la llamada a ZoneExport.split -> «una superficie por zona».
# M60c (ruta/pasos/M60_recortes_texturas_piezas.md): con una textura con alfa, las zonas opacas salen recortadas (MASK,
# 0,5) y el cristal sigue mezclado (BLEND). Detecta el fallo: quitar el recorte de ZoneExport.material.

const PACK := "claude_cascos_felinos_v2"
const PIECE := "casco_felino_v2"
const OUT := "user://prueba_exportar_zonas.glb"
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")  # M60c
const CHANGES := {1: "cristal", 2: "neon", 6: "metal"}  # código → material

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	var key := PACK + "/" + PIECE
	check("el casco se pone", view.set_piece(PACK, PIECE, true))
	for code: int in CHANGES:
		view.set_zone_material(key, code, CHANGES[code])
	var source: MeshInstance3D = view.meshes_of(key)[0]
	var triangles: int = (source.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var start := Time.get_ticks_msec()
	check("se exporta", view.export_glb(OUT) == OK)
	print("  MEDIDA exportar con el casco: %d ms" % (Time.get_ticks_msec() - start))
	var helmet := _read_helmet(view.zones_of(key).size())
	if helmet != null:
		_check_helmet(view, key, helmet, triangles)
	_check_cut(view, key)
	main.free()
	if not "--guardar" in OS.get_cmdline_user_args():
		DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## M60c: textura con alfa en el casco → zonas opacas con MASK 0,5 y el cristal con BLEND.
func _check_cut(view, key: String) -> void:
	var image := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 1))
	image.set_pixel(0, 0, Color(1, 1, 1, 0))
	BodyMaterial.set_base_texture(view.meshes_of(key)[0], ImageTexture.create_from_image(image))
	check("M60c: se exporta con la textura con alfa", view.export_glb(OUT) == OK)
	var modes := {}  # código → [alphaMode, alphaCutoff]
	for name: String in _written_materials():
		if name.contains("_zona"):
			var material: Dictionary = _written_materials()[name]
			modes[int(name.get_slice("_zona", 1))] = [material.get("alphaMode", "OPAQUE"), material.get("alphaCutoff")]
	var glass: Array = modes.get(1, [])
	modes.erase(1)
	check("M60c: las zonas opacas, recortadas (MASK, 0,5)", not modes.is_empty()
		and modes.values().all(func(m: Array) -> bool: return m == ["MASK", 0.5]), str(modes))
	check("M60c: el cristal, mezclado (BLEND)", not glass.is_empty() and glass[0] == "BLEND", str(glass))


## Los materiales tal como están escritos en el .glb (nombre → objeto JSON).
func _written_materials() -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var length := bytes.decode_u32(12)
	var gltf: Dictionary = JSON.parse_string(bytes.slice(20, 20 + length).get_string_from_utf8())
	var result := {}
	for material: Dictionary in gltf.get("materials", []):
		result[material.get("name", "")] = material
	return result


## La malla del casco en el .glb: la que tiene materiales «<nombre>_zonaN». null si no está.
func _read_helmet(zones: int) -> MeshInstance3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(OUT, state) != OK:
		check("el .glb se vuelve a leer", false)
		return null
	var scene := document.generate_scene(state)
	root.add_child(scene)
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var first := mesh.mesh.surface_get_material(0)
		if first != null and first.resource_name.contains("_zona"):
			check("una superficie por zona", mesh.mesh.get_surface_count() == zones, "%d de %d" % [mesh.mesh.get_surface_count(), zones])
			return mesh
	check("una superficie por zona", false, "ninguna malla con materiales por zona")
	return null


func _check_helmet(view, key: String, helmet: MeshInstance3D, triangles: int) -> void:
	var total := 0
	var colored := false
	var materials := {}  # código → BaseMaterial3D
	for surface in helmet.mesh.get_surface_count():
		var arrays := helmet.mesh.surface_get_arrays(surface)
		total += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		colored = colored or arrays[Mesh.ARRAY_COLOR] != null
		var material := helmet.mesh.surface_get_material(surface) as BaseMaterial3D
		materials[int(material.resource_name.get_slice("_zona", 1))] = material
	check("los mismos triángulos que en el editor", total == triangles, "%d de %d" % [total, triangles])
	check("sin color por vértice (glTF lo multiplicaría)", not colored)
	var glass: BaseMaterial3D = materials.get(1)
	var neon: BaseMaterial3D = materials.get(2)
	var metal: BaseMaterial3D = materials.get(6)
	var values: Dictionary = view.materials.values("cristal")
	check("cristal: con alfa = 1 − transparencia", glass != null and glass.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		and is_equal_approx(snappedf(glass.albedo_color.a, 0.01), snappedf(1.0 - values["transparencia"], 0.01)), str(glass.albedo_color if glass else null))
	var written := _written_materials()
	var neon_file: Dictionary = written.get(String(helmet.name).to_lower() + "_zona2", {})
	var base: Array = neon_file.get("pbrMetallicRoughness", {}).get("baseColorFactor", [])
	var emissive: Array = neon_file.get("emissiveFactor", [])
	check("neón: en el archivo, emisión = su color (lineal, como baseColorFactor)", neon != null and neon.emission_enabled
		and base.size() == 4 and emissive.size() == 3 and range(3).all(func(i: int) -> bool: return absf(emissive[i] - base[i]) < 0.01),
		str([base, emissive]))
	check("metal: metálico como el material", metal != null and is_equal_approx(snappedf(metal.metallic, 0.01),
		snappedf(view.materials.values("metal")["metal"], 0.01)), str(metal.metallic if metal else null))
	check("cada zona con su color", materials.keys().all(func(code: int) -> bool:
		var color: Color = materials[code].albedo_color
		return Color(color.r, color.g, color.b).is_equal_approx(view.get_zone_color(key, code))))
	var cloth: BaseMaterial3D = materials.get(0)
	var shiny: float = view.materials.values(view.get_zone_material(key, 0))["brillo_fuerza"]
	check("rugosidad: menos con más brillo", cloth != null and (cloth.roughness < 1.0) == (shiny > 0.0), str(cloth.roughness if cloth else null))
