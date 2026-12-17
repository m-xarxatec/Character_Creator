extends SceneTree
# Paso M40b2 (ruta/pasos/M40b2_toon_malla_junta.md): con «Optimizado para juego» salen también el .tres (GameToon: shader
# de pieza incrustado, sin el atlas dentro) y la .tscn (SETUP con atlas = true).
# Con el programa entero (main.gd), sin ventana: camiseta y orbe.
# - Optimizado: .glb, .tres y .tscn; el .tres con zone_color, base_tex vacío, contorno sin mapas y < MAX_TRES bytes.
# - Con el .glb leído por GLTFDocument y SETUP (como en la .tscn): la malla junta lleva el .tres y base_tex (también la
#   del contorno) es la textura de color del material del .glb.
# - Sin la casilla: la .tscn sin «atlas» y el .tres del cuerpo de siempre (sin zone_color).
# - La malla junta lleva la máscara del ojo (UV2.x) del cuerpo; las colisiones de la física del pelo son las mismas que
#   en la exportación normal (se miden con el cuerpo, no con la malla junta).
# Uso:
#   (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_optimizado_toon.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')

const OUT_PLAIN := "user://prueba_toon_normal.glb"
const OUT_ON := "user://prueba_toon.glb"
const PHYSICS_TOL := 0.0005  # PROVISIONAL (M40b2): metros entre las colisiones normal y optimizada (antes, 14 mm)
const MAX_TRES := 100000  # PROVISIONAL (M40b2): bytes del .tres de la malla junta (el atlas de 2048 px no cabe)

var failures := 0
var repo: String
var exporter


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	exporter = load(repo.path_join("godot/addons/creador/glb_exporter.gd"))
	await _check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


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
	check("se pone la camiseta", view.set_piece("overscore", "os_tank_top", true))
	check("se pone el orbe", view.set_piece("claude_luces", "orbe", true))
	check("se pone el pelo largo", view.set_piece("quaternius", "hair_long", true))
	_check_physics(view)
	check("exportar normal", view.finish_export(_job(view, false), OUT_PLAIN) == OK)
	var plain_tres: ShaderMaterial = ResourceLoader.load(OUT_PLAIN.get_basename() + ".tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	check("normal: .tres del cuerpo", plain_tres != null and not plain_tres.shader.code.contains("zone_color"))
	check("normal: .tscn sin atlas", not _text(OUT_PLAIN, ".tscn").contains("\natlas = true"))
	check("exportar optimizado", view.finish_export(_job(view, true), OUT_ON) == OK)
	for extra in [".glb", ".tres", ".tscn"]:
		check("optimizado: sale " + extra, FileAccess.file_exists(OUT_ON.get_basename() + extra))
	_check_tres()
	var scene := _text(OUT_ON, ".tscn")
	check("optimizado: .tscn con atlas = true", scene.contains("\natlas = true"))
	_check_setup(_body_name(scene))
	main.free()


func _check_tres() -> void:
	var path := OUT_ON.get_basename() + ".tres"
	var size := FileAccess.get_file_as_bytes(path).size()
	print("  MEDIDA .tres optimizado: %d bytes" % size)
	check("optimizado: .tres sin el atlas dentro", size > 0 and size < MAX_TRES, str(size))
	var toon: ShaderMaterial = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check("optimizado: shader de pieza", toon != null and toon.shader.code.contains("zone_color"))
	check("optimizado: base_tex vacío", toon != null and toon.get_shader_parameter("base_tex") == null)
	var outline := toon.next_pass as ShaderMaterial if toon else null
	check("optimizado: con contorno", outline != null and outline.shader.code.contains("width_px"))
	check("optimizado: contorno sin mapas de piel", outline != null and outline.get_shader_parameter("skin_zones") == null
		and outline.get_shader_parameter("skin_regions") == null)
	check("optimizado: contorno teñido por el atlas (piel y prenda en blanco)", outline != null
		and outline.get_shader_parameter("skin_color") == Color.WHITE and outline.get_shader_parameter("garment_color") == Color.WHITE)


## El .glb leído como en un juego, con SETUP (el de ExportScene) y lo que dice la .tscn.
func _check_setup(body: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	check("leer el .glb", document.append_from_file(ProjectSettings.globalize_path(OUT_ON), state) == OK)
	var top := document.generate_scene(state)
	var player := AnimationPlayer.new()
	var setup := GDScript.new()
	setup.source_code = load(repo.path_join("godot/addons/creador/export_scene.gd")).SETUP
	setup.reload()
	player.set_script(setup)
	var toon: ShaderMaterial = ResourceLoader.load(OUT_ON.get_basename() + ".tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	player.set("material", toon)
	player.set("body", body)
	player.set("atlas", true)
	top.add_child(player)
	root.add_child(top)  # _ready de SETUP
	var mesh := top.find_child(body, true, false) as MeshInstance3D
	var source := mesh.mesh.surface_get_material(0) as BaseMaterial3D if mesh else null
	var atlas: Texture2D = source.albedo_texture if source else null
	check("SETUP: la malla junta lleva el .tres", mesh != null and mesh.material_override == toon)
	check("SETUP: base_tex = la textura del .glb", atlas != null and toon.get_shader_parameter("base_tex") == atlas)
	var uv2: Variant = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] if mesh else null
	var eye := 0
	for h: Vector2 in (uv2 if uv2 != null else PackedVector2Array()):
		eye += 1 if h.x > 0.5 else 0
	print("  MEDIDA vértices con máscara del ojo: %d" % eye)
	check("malla junta con la máscara del ojo (UV2.x)", eye > 0)
	check("SETUP: también en el contorno", atlas != null and (toon.next_pass as ShaderMaterial).get_shader_parameter("base_tex") == atlas)
	top.free()


## Las colisiones del pelo, medidas en la exportación normal y en la optimizada: las mismas.
func _check_physics(view) -> void:
	var shapes := []
	for game: bool in [false, true]:
		var ctx: Dictionary = view.finish_export_begin(_job(view, game))
		var simulator: SpringBoneSimulator3D = ctx["hair"]
		var list := []
		if simulator:
			for shape in simulator.get_children():
				list.append([shape.bone_name, shape.position_offset, shape.get("radius")])
			simulator.free()
		for other: SpringBoneSimulator3D in ctx["fisica"]:
			other.free()
		ctx["character"].free()
		shapes.append(list)
	var worst := 0.0
	var same: bool = not shapes[0].is_empty() and shapes[0].size() == shapes[1].size()
	for i in (shapes[0].size() if same else 0):
		same = same and shapes[0][i][0] == shapes[1][i][0]
		worst = maxf(worst, (shapes[0][i][1] as Vector3).distance_to(shapes[1][i][1]))
		if shapes[0][i][2] != null:
			worst = maxf(worst, absf(shapes[0][i][2] - shapes[1][i][2]))
	print("  MEDIDA física del pelo: %d colisiones; mayor diferencia %.5f m" % [shapes[0].size(), worst])
	check("física del pelo: las mismas colisiones que en la normal", same and worst < PHYSICS_TOL)


func _text(glb: String, extension: String) -> String:
	return FileAccess.get_file_as_string(glb.get_basename() + extension)


func _body_name(scene: String) -> String:
	var found := RegEx.create_from_string("\\nbody = \"([^\"]+)\"").search(scene)
	check("la .tscn nombra la malla", found != null)
	return found.get_string(1) if found else ""
