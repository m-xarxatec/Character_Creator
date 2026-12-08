extends SceneTree
# M19 (ruta/pasos/M19_visor_transparente.md): el cristal de un casco, con el programa entero (main.gd). Sin ventana.
# - Editor: el visor del astronauta («Cristal») va en la pasada transparente (blend_mix), cadena material → cristal →
#   contorno, y el contorno lleva su zona en glass_zones (sin contorno en el cristal); con «Tela», nada de eso. En el
#   casco felino, solo la zona 1.
# - .glb: la zona del visor escrita con alphaMode BLEND y alfa 1 − transparencia; GLTFDocument la relee transparente
#   (Godot 4.7 lee BLEND como TRANSPARENCY_ALPHA_DEPTH_PRE_PASS).
# - Borrar la piel tapada (con base/tights): el visor no cuenta como tapadera (cull_skip) y las medias sí.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_visor_transparente.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PieceShader.sync_glass, sin la copia al contorno -> «contorno: el visor en glass_zones»; en
# ZoneExport.material, sin TRANSPARENCY_ALPHA -> «.glb: BLEND».

const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")
const VISOR := "claude_cascos/casco_astronauta_visor"
const FELINE := "claude_cascos_felinos_v2/casco_felino_v2"
const TIGHTS := "base/tights"
const OUT := "user://prueba_visor_transparente.glb"

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("el visor se pone", view.set_piece(VISOR.get_base_dir(), VISOR.get_file(), true))
	var mesh: MeshInstance3D = view.meshes_of(VISOR)[0]
	_check_editor(view, mesh)
	check("el casco felino se pone", view.set_piece(FELINE.get_base_dir(), FELINE.get_file(), true))
	var feline := (view.meshes_of(FELINE)[0] as MeshInstance3D).material_override as ShaderMaterial
	var mask: Variant = (feline.get_meta("outline") as ShaderMaterial).get_shader_parameter("glass_zones")
	check("casco felino: solo la zona 1 sin contorno", mask == 2, str(mask))
	view.set_piece(FELINE.get_base_dir(), FELINE.get_file(), false)
	_check_glb(view, mesh)
	_check_cull(view, mesh)
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_editor(view, mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	var glass := PieceShader.glass_of(mesh)
	var outline := material.get_meta("outline") as ShaderMaterial
	check("editor: pasada transparente (blend_mix)", glass != null and glass.shader.code.contains("blend_mix"))
	check("editor: material → cristal → contorno", material.next_pass == glass and glass != null and glass.next_pass == outline)
	check("contorno: el visor en glass_zones", outline.get_shader_parameter("glass_zones") == 1
		and outline.get_shader_parameter("has_zones") == true, str(outline.get_shader_parameter("glass_zones")))
	check("contorno: el shader descarta las zonas de glass_zones",
		outline.shader.code.contains("if (((glass_zones >> zone_id) & 1) != 0) { discard; }"))
	view.set_zone_material(VISOR, 0, "tela")
	check("con «Tela»: sin pasada transparente y con contorno", PieceShader.glass_of(mesh) == null
		and outline.get_shader_parameter("glass_zones") == 0 and material.next_pass == outline)
	view.set_zone_material(VISOR, 0, "cristal")
	check("otra vez «Cristal»: sin contorno en el visor", PieceShader.glass_of(mesh) != null
		and outline.get_shader_parameter("glass_zones") == 1)


## El .glb: la zona del visor con BLEND y alfa, escrita y releída.
func _check_glb(view, mesh: MeshInstance3D) -> void:
	check("se exporta", view.export_glb(OUT) == OK)
	var alpha: float = 1.0 - float(view.materials.values("cristal")["transparencia"])
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var gltf: Dictionary = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())
	var written := {}
	for material: Dictionary in gltf.get("materials", []):
		if String(material.get("name", "")).begins_with(String(mesh.name).to_lower() + "_zona"):
			written = material
	var factor: Array = written.get("pbrMetallicRoughness", {}).get("baseColorFactor", [])
	check(".glb: BLEND", written.get("alphaMode") == "BLEND", str(written.get("alphaMode")))
	check(".glb: alfa = 1 − transparencia", factor.size() == 4 and absf(factor[3] - alpha) < 0.01, str(factor))
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	check(".glb: se relee", document.append_from_file(OUT, state) == OK)
	var reread: BaseMaterial3D = null
	for material: Material in state.get_materials():
		if material.resource_name == written.get("name", "-"):
			reread = material as BaseMaterial3D
	check(".glb: releído transparente con su alfa", reread != null and reread.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA,
		BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
		and absf(reread.albedo_color.a - alpha) < 0.01, str([reread.transparency, reread.albedo_color] if reread else null))


## Borrar la piel tapada: el visor (cristal) no tapa; las medias, sí.
func _check_cull(view, mesh: MeshInstance3D) -> void:
	check("poner %s" % TIGHTS, view.set_piece(TIGHTS.get_base_dir(), TIGHTS.get_file(), true))
	var job: Dictionary = view.start_export(false, false, true)
	var skip: Array = job.get("cull_skip", [])
	var tights: MeshInstance3D = view.meshes_of(TIGHTS)[0]
	check("piel tapada: el visor no tapa y las medias sí", job.has("cull") and skip.has(mesh.name)
		and not skip.has(tights.name), str(skip))
