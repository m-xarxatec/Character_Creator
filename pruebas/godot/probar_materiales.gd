extends SceneTree
# Paso MZ.1: biblioteca de materiales (MaterialLibrary) y shader de pieza con zonas (PieceShader).
# - Biblioteca: los 13 de serie (D20b: «Fantasma» al final, aprobado por el usuario el 2026-12-16); parámetros que faltan, por defecto; fuera de rango, recortados; desconocidos, con aviso;
#   duplicar, cambiar (uno de serie se copia), renombrar y borrar los propios (en una carpeta de prueba de user://).
# - Shader: todos los reemplazos entran en los dos estilos (anime y clásico), opaco y transparente.
# - Con ventana (--ventana): la zona sale del color por vértice (r + 2g + 4b) y, con has_zones = false, todo es la 0.
# - MZ.7: pelaje: el peluche lleva capas; sync_fur pone N capas entre el material y el contorno (y las quita con tela);
#   con ventana, una capa a media altura dibuja parte del pelo y nada en una zona sin pelo.
#   Que detecta el fallo: en PieceShader.FUR_PICK, quitar «|| fur_hash(…) < shell_t» -> «capa a media altura».
# Uso:
#   (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_materiales.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
#   (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_materiales.gd -- --ventana 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PieceShader.PICK, `int zone_id = 0;` -> falla «el shader lleva la zona del color» y, con
# ventana, «zona 1: su color».

const MAX_VARYINGS := 12  # SH.11, aprobado el 2026-12-20 (medido: 9): los que declara el shader de pieza; con 18 ya no compila (Godot usa los demás de los 32)
const TEST_DIR := "user://prueba_materiales"
const NAMES := ["tela", "satinado", "cuero", "metal", "plastico", "latex", "gasa", "cristal", "neon", "peluche", "porcelana", "piedra", "fantasma"]

var repo: String
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	_check_library()
	_check_compose()
	_check_fur_chain()
	if "--ventana" in OS.get_cmdline_user_args():
		await _check_fur_render()
		await _check_render()
		await _check_editor()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _library():
	var library = load(repo.path_join("godot/addons/creador/material_library.gd")).new()
	library.builtin_path = repo.path_join("godot/addons/creador/materiales.json")
	library.user_dir = TEST_DIR
	return library


func _check_library() -> void:
	_clean()
	var library = _library()
	var warnings: Array = library.load_all()
	_check(warnings.is_empty(), "los de serie se leen sin avisos", str(warnings))
	_check(library.ids() == NAMES, "los 13 de serie, en orden (D61)", str(library.ids()))
	var tela: Dictionary = library.values("tela")
	_check(tela.keys().size() == 14 and tela["metal"] == 0.0 and tela["capas"] == 0.0 and tela["color"] is Color, "tela: los 14 parámetros por defecto (MZ.7: con los del pelaje, a 0; M27: y los de la textura)", str(tela))
	_check(library.values("metal")["metal"] == 0.9, "metal: su valor")
	_check(library.values("no_existe") == tela, "un id desconocido da la tela")
	var complete: Dictionary = library.complete({"metal": 3.0, "nuevo": 1.0, "color": [1, 0, 0]})
	_check(complete["metal"] == 1.0 and not complete.has("nuevo") and complete["color"] == Color(1, 0, 0) and complete["borde"] == 0.0,
		"complete: recorta, ignora lo desconocido y rellena", str(complete))
	# Un material propio de una «versión futura»: campo y parámetro desconocidos, con aviso, y se lee igual.
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var file := FileAccess.open(TEST_DIR.path_join("futuro.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"formato": "gamemolde-materiales", "version": 2, "otro": 1,
		"materiales": [{"id": "futuro", "nombre": "Futuro", "de": "metal", "valores": {"metal": 0.5, "escamas": 1.0}}]}))
	file.close()
	warnings = library.load_all()
	_check(warnings.size() == 2 and library.has("futuro") and library.values("futuro")["metal"] == 0.5,
		"un archivo de una versión futura se lee, con avisos", str(warnings))
	var copy: String = library.set_values("metal", {"metal": 0.2})
	_check(copy != "metal" and library.is_own(copy) and library.values("metal")["metal"] == 0.9 and library.values(copy)["metal"] == 0.2,
		"cambiar uno de serie crea una copia propia «(mío)»", copy)
	_check(library.material_name(copy) == "Metal (mío)" and FileAccess.file_exists(TEST_DIR.path_join(copy + ".json")),
		"la copia se llama «Metal (mío)» y se guarda")
	_check(library.rename_own(copy, "Mi plata"), "renombrar uno propio")
	var again = _library()
	again.load_all()
	_check(again.has(copy) and again.material_name(copy) == "Mi plata" and again.values(copy)["metal"] == 0.2,
		"al volver a leer, el propio sigue igual")
	_check(again.delete_own(copy) == "metal" and not again.has(copy) and not FileAccess.file_exists(TEST_DIR.path_join(copy + ".json")),
		"borrar uno propio: vuelve el de serie del que salía")
	_check(again.delete_own("metal") == "", "uno de serie no se borra")
	var shader_values: Dictionary = library.to_shader(library.values("cristal"))
	_check(shader_values["zone_alpha"] == 0.85 and library.is_transparent(library.values("cristal"))
		and not library.is_transparent(library.values("tela")), "to_shader y transparencia del cristal", str(shader_values))
	_clean()


func _check_compose() -> void:
	var piece = load(repo.path_join("godot/addons/creador/piece_shader.gd"))
	for soft: bool in [true, false]:
		for transparent: bool in [false, true]:
			var code: String = piece.compose(soft, transparent)
			var label := "%s %s" % ["anime" if soft else "clásico", "transparente" if transparent else "opaco"]
			_check(code.contains("int zone_id = zone_of(COLOR, UV);") and code.contains("(rim_strength + z_rim)")
				and code.contains("z_bands") and code.contains("zone_emission[zone_id]") and code.contains("+ z_soft")
				and code.contains("void vertex()"), "%s: el shader lleva la zona del color y los parámetros" % label)
			_check(code.contains("ALPHA = 1.0 - zone_alpha[zone_id]") == transparent and code.contains("blend_mix") == transparent,
				"%s: transparencia solo en la copia transparente" % label)
	var used := RegEx.create_from_string("(?m)^varying ").search_all(piece.compose(true)).size()  # SH.11
	_check(used <= MAX_VARYINGS, "SH.11: al shader de pieza le quedan huecos de varying", "%d de %d" % [used, MAX_VARYINGS])


## MZ.7: el peluche lleva pelo; sync_fur pone las capas entre el material y el contorno, y las quita.
func _check_fur_chain() -> void:
	var piece = load(repo.path_join("godot/addons/creador/piece_shader.gd"))
	var library = _library()
	library.load_all()
	var fur: Dictionary = library.to_shader(library.values("peluche"))
	_check(fur["zone_fur"] > 0.0 and fur["zone_fur_layers"] == 8.0 and library.to_shader(library.values("tela"))["zone_fur"] == 0.0,
		"MZ.7: el peluche lleva pelo (8 capas); la tela, no", str(fur))
	for soft: bool in [true, false]:
		var code: String = piece.compose(soft, false, true)
		_check(code.contains("fur_hash(floor(fur_pos * zone_fur_density[zone_id])) < shell_t") and code.contains("VERTEX += NORMAL * zone_fur"),
			"MZ.7: %s: la capa de pelo recorta con el ruido y sale por la normal" % ("anime" if soft else "clásico"))
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad(Color(0, 0, 0, 1))
	var material := ShaderMaterial.new()
	material.shader = piece.get_shader(true)
	var outline := ShaderMaterial.new()
	material.set_meta("outline", outline)
	mesh.material_override = material
	piece.init_zones(material, Color.WHITE)
	piece.set_mesh_zone(mesh, 0, Color.WHITE, fur)
	var shells: Array = material.get_meta("fur", [])
	var chain: Array = []
	var next: Material = material.next_pass
	while next != null:
		chain.append(next)
		next = next.next_pass
	_check(shells.size() == 8 and chain == shells + [outline] and is_equal_approx(shells[3].get_shader_parameter("shell_t"), 0.5),
		"MZ.7: 8 capas entre el material y el contorno, de 1/8 a 1", "%d capas, cadena %d" % [shells.size(), chain.size()])
	piece.set_mesh_zone(mesh, 0, Color.WHITE, library.to_shader(library.values("tela")))
	_check(not material.has_meta("fur") and material.next_pass == outline, "MZ.7: con tela, sin capas")
	mesh.free()


## MZ.7 (con ventana): una capa a media altura dibuja parte del pelo; en una zona sin pelo, nada.
func _check_fur_render() -> void:
	var piece = load(repo.path_join("godot/addons/creador/piece_shader.gd"))
	var port := SubViewport.new()
	port.size = Vector2i(64, 64)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	port.transparent_bg = true
	root.add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.2
	camera.position.z = 3.0
	port.add_child(camera)
	var shell := ShaderMaterial.new()
	shell.shader = piece.get_shader(true, false, true)
	piece.init_zones(shell, Color(0, 1, 0))
	shell.set_shader_parameter("unlit", true)
	shell.set_shader_parameter("shell_t", 0.5)
	var values := {"zone_fur": 0.01, "zone_fur_density": 150.0}
	piece.set_zone(shell, 0, Color(0, 1, 0), values)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad(Color(0, 0, 0, 1))
	mesh.material_override = shell
	port.add_child(mesh)
	for i in 10:
		await process_frame
	var drawn := _covered(port.get_texture().get_image())
	_check(drawn > 0.25 and drawn < 0.75, "MZ.7: una capa a media altura dibuja parte del pelo", "%.2f" % drawn)
	piece.set_zone(shell, 0, Color(0, 1, 0), {})
	for i in 6:
		await process_frame
	drawn = _covered(port.get_texture().get_image())
	_check(drawn == 0.0, "MZ.7: en una zona sin pelo, la capa no dibuja nada", "%.2f" % drawn)
	port.queue_free()


## Parte de los píxeles dibujados (no transparentes).
func _covered(image: Image) -> float:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				count += 1
	return float(count) / (image.get_width() * image.get_height())


func _check_render() -> void:
	var piece = load(repo.path_join("godot/addons/creador/piece_shader.gd"))
	var port := SubViewport.new()
	port.size = Vector2i(16, 16)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position.z = 3.0
	port.add_child(camera)
	var material := ShaderMaterial.new()
	material.shader = piece.get_shader(true)
	material.set_shader_parameter("unlit", true)
	material.set_shader_parameter("has_zones", true)
	piece.set_zone(material, 0, Color(1, 0, 0), {})
	piece.set_zone(material, 1, Color(0, 1, 0), {})
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad(Color(1, 0, 0, 1))  # código 1
	mesh.material_override = material
	port.add_child(mesh)
	for i in 10:
		await process_frame
	var pixel := port.get_texture().get_image().get_pixel(8, 8)
	_check(pixel.g > 0.9 and pixel.r < 0.1, "zona 1: su color (verde)", str(pixel))
	material.set_shader_parameter("has_zones", false)
	for i in 6:
		await process_frame
	pixel = port.get_texture().get_image().get_pixel(8, 8)
	_check(pixel.r > 0.9 and pixel.g < 0.1, "sin zonas: todo es la zona 0 (rojo)", str(pixel))
	material.set_shader_parameter("has_zones", true)
	for variant: Array in [[false, false], [true, true], [false, true]]:
		material.shader = piece.get_shader(variant[0], variant[1])
		piece.set_zone(material, 1, Color(0, 1, 0), {"zone_alpha": 0.5 if variant[1] else 0.0})
		for i in 6:
			await process_frame
		pixel = port.get_texture().get_image().get_pixel(8, 8)
		var mixed := variant[1] as bool  # la transparente, mezclada con el fondo gris
		_check(pixel.g > 0.9 and pixel.r < 0.1 if not mixed else pixel.g > pixel.r + 0.3 and pixel.r > 0.05, "zona 1 en %s %s" % ["anime" if variant[0] else "clásico",
			"transparente" if variant[1] else "opaco"], str(pixel))
	# MZ.2: la pasada opaca no dibuja una zona transparente, y la transparente no dibuja una opaca.
	material.shader = piece.get_shader(true, false)
	piece.set_zone(material, 1, Color(0, 1, 0), {"zone_alpha": 0.5})
	for i in 6:
		await process_frame
	pixel = port.get_texture().get_image().get_pixel(8, 8)
	_check(absf(pixel.g - pixel.r) < 0.05, "MZ.2: la pasada opaca descarta la zona transparente (se ve el fondo)", str(pixel))
	material.shader = piece.get_shader(true, true)
	piece.set_zone(material, 1, Color(0, 1, 0), {"zone_alpha": 0.0})
	for i in 6:
		await process_frame
	pixel = port.get_texture().get_image().get_pixel(8, 8)
	_check(absf(pixel.g - pixel.r) < 0.05, "MZ.2: la pasada transparente descarta la zona opaca (se ve el fondo)", str(pixel))


## El editor (godot/app/material_editor.gd): guardar uno de serie crea una copia propia; «Volver al de serie».
func _check_editor() -> void:
	_clean()
	var library = _library()
	library.load_all()
	var editor = load(repo.path_join("godot/app/material_editor.gd")).new()
	root.add_child(editor)
	editor.setup(library, null)
	editor.open()
	await process_frame
	_check(editor.list.item_count == 13 and editor.current == "tela", "editor: los 13 de serie, con la tela elegida")  # aprobado por el usuario 2026-12-16 (D20b: 13 de serie)
	editor.select("metal")
	editor.controls["metal"].value = 0.3
	_check(is_equal_approx(editor.working["metal"], 0.3), "editor: la barra cambia el valor que se edita")
	var saved: String = editor.save()
	_check(saved != "metal" and library.is_own(saved) and editor.list.item_count == 14 and library.values("metal")["metal"] == 0.9,  # aprobado por el usuario 2026-12-16 (D20b: 13 de serie + la copia)
		"editor: guardar el metal crea «Metal (mío)» y el de serie no cambia", saved)
	editor.restore()
	_check(editor.working["metal"] == 0.9 and is_equal_approx(editor.controls["metal"].value, 0.9), "editor: volver al de serie")
	editor.shape_option.select(0)
	for i in 4:
		await process_frame
	editor.queue_free()
	_clean()


func _quad(color: Color) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([color, color, color, color])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(TEST_DIR):
		return
	for file: String in DirAccess.get_files_at(TEST_DIR):
		DirAccess.remove_absolute(TEST_DIR.path_join(file))


func _check(ok: bool, text: String, detail := "") -> bool:
	print(("  bien  " if ok else "  FALLO ") + text + ("" if ok else " " + detail))
	if not ok:
		failures += 1
	return ok
