extends SceneTree
# Paso 13.3h-a: textura base de las piezas en toon, toon_soft y outline (uniform base_tex, blanco por defecto) y
# BodyMaterial.set_base_texture / get_base_texture. Sin textura nada cambia: el único uso es multiplicar el color por
# base_tex (blanco = × 1) y ningún parámetro más se pone ni se mueve. Sin ventana: compila los shaders, pero no dibuja
# (los píxeles de textura × color quedan para la parte con ventana de la ficha). No escribe nada.
# Uso: prlimit --as=4096000000 timeout 120 godot --headless --path pruebas/godot -s probar_textura_pieza.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR'
# Que detecta el fallo: quitar «base_tex» de OUTLINE_SYNC -> falla «el contorno lleva la textura»; quitar el factor en
# toon.gdshader -> falla «toon: el color × base_tex»; hint_default_black en toon_soft -> falla «toon_soft: base_tex blanco por
# defecto»; que set_base_texture ignore null -> falla «null la quita».
# Paso 13.3h-c: el .glb lleva la textura de cada parte (albedo_texture), su color y sus UV. Escribe en user://textura_pieza
# y user://packs/propia_* (los borra) y deja pruebas/capturas/13.3h/con_textura.glb. Sin textura, el .glb es igual byte a
# byte a pruebas/capturas/13.3h/antes/plano.glb, que se saca con «-- --guardar-referencia» sobre el código de antes.
# Que detecta el fallo: en GlbExporter._color_pieces, no asignar albedo_texture -> falla «el .glb sale con la textura».
# M60a (13.3h-b, ficha ruta/pasos/M60_recortes_texturas_piezas.md): al poner la pieza importada, la vista lleva su
# textura (BodyMaterial.get_base_texture) con los mismos píxeles y mipmaps, y las UV con la escala y el desplazamiento del
# material horneados; el .tres (solo el cuerpo) no cambia. Con ventana, una lámina roja|azul se dibuja roja a la
# izquierda y azul a la derecha. Que detecta el fallo: no llamar a set_base_texture en body_view._set_accessory ->
# fallan «la vista lleva la textura» y los píxeles; no hornear uv1_scale en PieceImport._append -> falla «UV con escala».
# M60b (misma ficha): recorte. Una lámina roja|azul con la roja de alfa 0: la vista la recorta (con ventana), deja ver a
# través (SkinCull.see_through), el .glb la lleva con alphaMode MASK y alphaCutoff 0,5 y el .tres con el recorte del
# contorno; el .tres sin textura es el de antes salvo esa línea. Deja pruebas/capturas/13.3h/recorte.glb.
# Que detecta el fallo: quitar el discard de PieceShader.PICK -> fallan su texto y el píxel recortado; no poner
# ALPHA_SCISSOR en GlbExporter._color_pieces -> falla «MASK»; no mirar base_tex en SkinCull.see_through -> falla «deja ver».

const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const StudioView := preload("res://../../godot/app/studio_view.gd")
const PieceImport := preload("res://../../godot/addons/creador/piece_import.gd")
const PieceShader := preload("res://../../godot/addons/creador/piece_shader.gd")  # M60b
const DIR := "user://textura_pieza"
const USER_PACKS := "user://packs"
const REFERENCE := "res://../capturas/13.3h/antes/plano.glb"
const TEXTURED := "res://../capturas/13.3h/con_textura.glb"
const CUT_GLB := "res://../capturas/13.3h/recorte.glb"  # M60b: para mirarlo en Blender
const GLB_TEXEL_MAX := 1.0 / 255.0  # PROVISIONAL (13.3h-c): píxel y color releídos del .glb
const UV_MAX := 1e-5  # PROVISIONAL (13.3h-c): UV releídas del .glb
const BIG := 2048  # px de lado de la textura cuyo tiempo de exportar se mide
## Daga de tres partes: mango y hoja con textura (si la lleva), pomo liso.
const PARTS := [Color(0.4, 0.2, 0.1), Color(0.8, 0.8, 0.85), Color(0.9, 0.8, 0.3)]
const PATTERNS := [Vector2i(8, 4), Vector2i(16, 16)]  # tamaño de la textura del mango y de la hoja
const DECLARATION := "uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;"
const FACTOR := "mix(skin_color, garment_color, garment) * texture(base_tex, UV).rgb"
## MZ.1: en la pieza (PieceShader), el color sale de su zona, con el mismo factor de la textura.
const PIECE_FACTOR := "zone_color[zone_id] * texture(base_tex, UV).rgb"
## La línea entera donde se usa, en cada shader.
const USE_LINES := {
	"toon": "vec3 color = " + FACTOR + ";",
	"toon_soft": "vec3 color = " + FACTOR + ";",
	"outline": "vec3 hsv = rgb_to_hsv(to_srgb(clamp(" + FACTOR + ", 0.0, 1.0)));"}
const TINT := Color(0.2, 0.6, 0.4)
const CUT := "if (texture(base_tex, UV).a < 0.5) { discard; }"  # M60b: el recorte (en la pieza y en el contorno)
const UV_SCALE := Vector2(2.0, 0.5)  # M60a: KHR_texture_transform de la hoja
const UV_OFFSET := Vector2(0.25, 0.5)
const VIEW_PIXEL_MIN := 0.9  # PROVISIONAL (M60a): canal del color de la textura en la lámina dibujada sin luces
const VIEW_PIXEL_MAX := 0.1  # PROVISIONAL (M60a): los otros canales
const UV_BAKED_MAX := 1e-4  # PROVISIONAL (M60a, medido 2,3e-5): Godot guarda en 16 bits al importar las UV fuera de 0..1
const SHOT := 64  # px de lado de la vista de la lámina

var failures := 0


## M60b: SkinCull por la misma ruta que la vista (body_view.gd se carga con ruta absoluta): si no, su PieceShader es
## otra copia con otra caché y no reconoce los shaders de pieza de la vista.
var SkinCull: GDScript = load(ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador/skin_cull.gd")
		.simplify_path())


func _initialize() -> void:
	_check_shader("toon", BodyMaterial.SHADER)
	_check_shader("toon_soft", BodyMaterial.SOFT_SHADER)
	_check_shader("outline", BodyMaterial.OUTLINE_SHADER)
	for soft: bool in [false, true]:
		var name := "pieza anime" if soft else "pieza clásica"
		var code := _code(BodyMaterial.piece_shader(soft))
		check(name + ": su shader compila y lleva la textura", _has_uniform(BodyMaterial.piece_shader(soft))
				and code.count(PIECE_FACTOR) == 1)
		for kind: Array in [[false, false], [true, false], [false, true]]:  # M60b: opaca, transparente y capas de pelaje
			check(name + ": recorte con el alfa de base_tex %s" % [kind], _code_of(PieceShader.compose(soft, kind[0], kind[1]))
					.split("\n").count(CUT) == 1)
		_check_untouched(soft, name + ", sin textura: ")
		_check_texture(soft, name + ": ")
	_check_without_material()
	await _check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


# --- Shaders ---

## El código sin comentarios ni espacios a los lados.
func _code(shader: Shader) -> String:
	var lines: Array[String] = []
	for line: String in shader.code.split("\n"):
		lines.append(line.get_slice("//", 0).strip_edges())
	return "\n".join(lines)


func _code_of(text: String) -> String:
	var shader := Shader.new()
	shader.code = text
	return _code(shader)


## Sin ventana, un shader que no compila no da ningún uniform.
func _has_uniform(shader: Shader) -> bool:
	return shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u["name"] == "base_tex")


## Con solo la declaración y un factor, sin textura (blanco, × 1,0) el color es el de antes.
func _check_shader(name: String, shader: Shader) -> void:
	var code := _code(shader)
	var lines := code.split("\n")
	check(name + ": compila y declara base_tex", _has_uniform(shader))
	check(name + ": base_tex blanco por defecto, color sRGB", lines.count(DECLARATION) == 1)
	check(name + ": el color × base_tex", lines.count(USE_LINES[name]) == 1)
	var cuts := 1 if name == "outline" else 0  # M60b: el contorno recorta con la textura de la pieza
	check(name + ": recorte con el alfa de base_tex (M60b)", lines.count(CUT) == cuts)
	check(name + ": base_tex no se usa en nada más", code.count("base_tex") == 2 + cuts, str(code.count("base_tex")))


# --- Material ---

func _piece(soft: bool) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = QuadMesh.new()
	BodyMaterial.apply(mesh, true, soft)
	return mesh


func _outline(mesh: MeshInstance3D) -> ShaderMaterial:
	return (mesh.material_override as ShaderMaterial).get_meta("outline")


## Todos los parámetros del material y de su contorno, según los uniform de cada shader.
func _parameters(mesh: MeshInstance3D) -> Dictionary:
	var values := {}
	for material: ShaderMaterial in [mesh.material_override, _outline(mesh)]:
		var prefix := "contorno/" if material == _outline(mesh) else ""
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			values[prefix + uniform["name"]] = material.get_shader_parameter(uniform["name"])
	return values


## Una pieza sin textura lleva los parámetros de antes del paso: los del estilo, depth_pull y base_tex sin poner.
func _check_untouched(soft: bool, label: String) -> void:
	var mesh := _piece(soft)
	var defaults: Dictionary = BodyMaterial.SOFT_DEFAULTS if soft else BodyMaterial.DEFAULTS
	check(label + "base_tex fuera de los valores por defecto", not defaults.has("base_tex")
			and not BodyMaterial.OUTLINE_DEFAULTS.has("base_tex"))
	var values := _parameters(mesh)
	check(label + "sin poner en el material ni en el contorno", values.has("base_tex") and values["base_tex"] == null
			and values.has("contorno/base_tex") and values["contorno/base_tex"] == null
			and BodyMaterial.get_base_texture(mesh) == null)
	var expected := defaults.duplicate()
	expected["depth_pull"] = BodyMaterial.PIECE_PULL
	var zone_colors := PackedColorArray()  # MZ.1–MZ.2: una sola zona, con el color de serie y la tela (todo a 0)
	zone_colors.resize(PieceShader.ZONES)  # F112: las zonas del shader (M61b1), no un número a mano
	zone_colors.fill(defaults["skin_color"])
	expected["has_zones"] = false
	expected["zone_color"] = zone_colors
	for name: String in ["zone_gloss", "zone_gloss_size", "zone_metal", "zone_rim", "zone_alpha", "zone_emission", "zone_soft",
			"zone_fur", "zone_fur_density", "zone_fur_layers", "zone_tex", "zone_tex_strength", "zone_tex_cell"]:  # MZ.7: pelaje, sin pelo; M27: sin textura (todo a 0)
		var zeros := PackedFloat32Array()
		zeros.resize(PieceShader.ZONES)
		expected[name] = zeros
	for name: String in BodyMaterial.OUTLINE_DEFAULTS:
		expected["contorno/" + name] = BodyMaterial.OUTLINE_DEFAULTS[name]
	expected["contorno/depth_pull"] = BodyMaterial.PIECE_PULL  # D8: el contorno se adelanta como la pieza
	var wrong: Array[String] = []
	for name: String in values:
		if values[name] != expected.get(name):
			wrong.append(name)
	check(label + "los demás parámetros, los de siempre", wrong.is_empty(), str(wrong))
	mesh.free()


func _carries(mesh: MeshInstance3D, texture: Texture2D) -> bool:
	return BodyMaterial.get_base_texture(mesh) == texture and _outline(mesh).get_shader_parameter("base_tex") == texture


func _check_texture(soft: bool, label: String) -> void:
	var mesh := _piece(soft)
	var plain := _parameters(mesh)
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.9, 0.1, 0.1))
	var texture := ImageTexture.create_from_image(image)
	BodyMaterial.set_base_texture(mesh, texture)
	check(label + "ida y vuelta", BodyMaterial.get_base_texture(mesh) == texture)
	check(label + "el contorno lleva la textura", _outline(mesh).get_shader_parameter("base_tex") == texture)
	var changed := _parameters(mesh).keys().filter(func(k: String) -> bool: return _parameters(mesh)[k] != plain[k])
	check(label + "solo cambia base_tex", changed == ["base_tex", "contorno/base_tex"], str(changed))
	BodyMaterial.set_color(mesh, "skin_color", TINT)
	check(label + "el color elegido tiñe y no quita la textura", BodyMaterial.get_color(mesh, "skin_color") == TINT
			and _outline(mesh).get_shader_parameter("skin_color") == TINT and _carries(mesh, texture))
	BodyMaterial.set_style(mesh, not soft, true)
	check(label + "sobrevive al cambiar de estilo", BodyMaterial.is_soft(mesh) != soft and _carries(mesh, texture))
	BodyMaterial.set_style(mesh, soft, true)
	check(label + "y al volver", BodyMaterial.is_soft(mesh) == soft and _carries(mesh, texture))
	BodyMaterial.set_base_texture(mesh, null)
	check(label + "null la quita del material y del contorno", _carries(mesh, null))
	BodyMaterial.set_color(mesh, "skin_color", plain["skin_color"])
	var left := _parameters(mesh).keys().filter(func(k: String) -> bool: return _parameters(mesh)[k] != plain[k])
	# set_style pone los parámetros propios del contorno (grosor, zonas...): solo cuenta del contorno su textura
	left = left.filter(func(k: String) -> bool: return not k.begins_with("contorno/") or k == "contorno/base_tex")
	check(label + "quitada, queda como sin textura", left.is_empty(), str(left))
	BodyMaterial.set_base_texture(mesh, texture)
	var copy := MeshInstance3D.new()
	copy.material_override = StudioView._copy(mesh.material_override)
	check(label + "la copia del Estudio la lleva", copy.material_override != mesh.material_override
			and _outline(copy) != _outline(mesh) and _carries(copy, texture))
	check(label + "la copia para el juego (cuerpo) no la lleva",
			BodyMaterial.standalone(mesh).get_shader_parameter("base_tex") == null)
	copy.free()
	mesh.free()


func _check_without_material() -> void:
	var mesh := MeshInstance3D.new()
	var no_material := BodyMaterial.get_base_texture(mesh) == null
	mesh.material_override = StandardMaterial3D.new()
	check("get_base_texture sin ShaderMaterial: null", no_material and BodyMaterial.get_base_texture(mesh) == null)
	mesh.free()


# --- 13.3h-c: exportar ---

func _check_export() -> void:
	var view = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/body_view.gd").simplify_path()).new()
	root.add_child(view)
	await process_frame
	check("13.3h-c: la vista carga", view.error == "", view.error)
	var had_packs := DirAccess.dir_exists_absolute(USER_PACKS)
	DirAccess.make_dir_recursive_absolute(DIR)
	if view.error == "":
		_check_plain(view)
		_check_textured(view)
		await _check_view_pixels(view)
		await _check_cut(view)
	view.free()
	_remove_tree(DIR)
	if not had_packs:
		DirAccess.remove_absolute(USER_PACKS)
	check("13.3h-c: lo escrito, borrado", not DirAccess.dir_exists_absolute(DIR))


## Cuerpo con base/tights, base/halo y la daga sin textura: el .glb, igual byte a byte que antes del paso.
func _check_plain(view) -> void:
	var id := _save_dagger(false)
	view.rescan_packs()
	var path := DIR.path_join("plano.glb")
	var ok: bool = id != "" and view.set_piece("base", "tights", true) and view.set_piece("base", "halo", true) \
			and view.set_piece(id, id, true) and view.export_glb(path) == OK
	check("13.3h-c: sin textura: se exporta", ok)
	var reference := ProjectSettings.globalize_path(REFERENCE)
	var tres := path.get_basename() + ".tres"
	var reference_tres := reference.get_basename() + ".tres"
	if ok and OS.get_cmdline_user_args().has("--guardar-referencia"):
		DirAccess.make_dir_recursive_absolute(reference.get_base_dir())
		DirAccess.copy_absolute(path, reference)
		var cut := _line_with(BodyMaterial.OUTLINE_SHADER.code, CUT) + "\n"  # F112: sin la línea del recorte, como se compara
		FileAccess.open(reference_tres, FileAccess.WRITE).store_string(FileAccess.get_file_as_string(tres).replace(cut, ""))
		print("  AVISO referencia guardada en ", reference)
	var found := FileAccess.file_exists(reference)
	if found:
		check("13.3h-c: sin textura: el .glb, mismo sha256 que antes del paso", ok
				and FileAccess.get_sha256(path) == FileAccess.get_sha256(reference))
	if DisplayServer.get_name() == "headless":  # el .tres sin ventana no sale igual que con ella (la referencia es con ventana)
		print("  AVISO M60a: sin ventana no se compara el .tres")
	elif FileAccess.file_exists(reference_tres):  # M60a: el .tres (material del cuerpo) tampoco cambia
		var text := FileAccess.get_file_as_string(tres)  # M60b: salvo la línea del recorte (lleva el código del contorno)
		var cut_line := _line_with(BodyMaterial.OUTLINE_SHADER.code, CUT) + "\n"
		check("M60a: sin textura: el .tres, mismo sha256 que antes del paso (sin la línea del recorte, M60b)", ok
				and text.count(cut_line) == 1 and text.replace(cut_line, "").sha256_text() == FileAccess.get_sha256(reference_tres))
	else:  # la referencia es del código de antes de 13.3h-c: sin ella no hay con qué comparar, se avisa y no se inventa
		print("  AVISO falta la referencia (sin comprobar el sha256): generar con -- --guardar-referencia sobre el código de antes de 13.3h-c")
	var scene := _read(path) if ok else null
	if scene != null:
		var textured := 0
		for mesh: MeshInstance3D in scene.find_children(id + "*", "MeshInstance3D", true, false):
			if (mesh.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture != null:
				textured += 1
		check("13.3h-c: sin textura: la daga sale sin textura", textured == 0, str(textured))
		scene.free()
	for key: Array in [["base", "tights"], ["base", "halo"], [id, id]]:
		view.set_piece(key[0], key[1], false)
	_remove_tree(USER_PACKS.path_join(id))


func _check_textured(view) -> void:
	var id := _save_dagger(true)
	view.rescan_packs()
	if id == "" or not view.set_piece(id, id, true):
		check("13.3h-c: se pone la daga con textura", false)
		return
	var meshes: Array = view.meshes_of(id.path_join(id))
	_check_view_textures(meshes)
	check("M60b: la daga con textura opaca no deja ver a través", not SkinCull.see_through(meshes[0]))
	var path := DIR.path_join("con_textura.glb")
	var scene := _read(path) if view.export_glb(path) == OK else null
	check("13.3h-c: con textura: se exporta y se lee", scene != null)
	if scene != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEXTURED).get_base_dir())
		DirAccess.copy_absolute(path, ProjectSettings.globalize_path(TEXTURED))
		for k: int in PARTS.size():
			_check_part(scene.find_child("%s_m%d" % [id, k], true, false) as MeshInstance3D, meshes[k], k)
		scene.free()
	var studio = StudioView.new()
	var baked: MeshInstance3D = studio.character.find_child(meshes[0].name, true, false) \
			if studio.enter(view) == OK else null
	check("13.3h-c: Estudio: el horneado conserva base_tex", baked != null
			and BodyMaterial.get_base_texture(baked) == BodyMaterial.get_base_texture(meshes[0]))
	if baked != null:
		studio.leave()
	_measure_big(view, meshes[0])
	view.set_piece(id, id, false)
	_remove_tree(USER_PACKS.path_join(id))


## Una parte releída: su color, y con textura, la textura (tamaño y píxeles) y las UV de la vista.
func _check_part(part: MeshInstance3D, live: MeshInstance3D, k: int) -> void:
	var material := part.mesh.surface_get_material(0) as BaseMaterial3D if part != null else null
	if material == null:
		check("13.3h-c: parte %d en el .glb con material" % k, false)
		return
	var color_gap := _gap(material.albedo_color, PARTS[k])
	check("13.3h-c: parte %d con su color" % k, color_gap <= GLB_TEXEL_MAX, "%.5f" % color_gap)
	if k >= PATTERNS.size():
		check("13.3h-c: parte %d (lisa) sin textura" % k, material.albedo_texture == null)
		return
	check("13.3h-c: parte %d: el .glb sale con la textura" % k, material.albedo_texture != null)
	check("M60b: parte %d: textura opaca, sin recorte" % k, material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	if material.albedo_texture == null:
		return
	var image := material.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	var source := _pattern(k)
	var texel := INF
	if image.get_size() == source.get_size():
		texel = 0.0
		for y: int in source.get_height():
			for x: int in source.get_width():
				texel = maxf(texel, _gap(image.get_pixel(x, y), source.get_pixel(x, y)))
	print("  MEDIDA 13.3h-c: parte %d, píxel %.5f" % [k, texel])
	check("13.3h-c: parte %d: textura del mismo tamaño y píxeles" % k, texel <= GLB_TEXEL_MAX, str(image.get_size()))
	var uv: PackedVector2Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var wanted: PackedVector2Array = live.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var uv_gap := INF
	if uv.size() == wanted.size() and not uv.is_empty():
		uv_gap = 0.0
		for v: int in uv.size():
			uv_gap = maxf(uv_gap, maxf(absf(uv[v].x - wanted[v].x), absf(uv[v].y - wanted[v].y)))
	print("  MEDIDA 13.3h-c: parte %d, UV %.7f" % [k, uv_gap])
	check("13.3h-c: parte %d: sus UV" % k, uv_gap <= UV_MAX, "%d de %d" % [uv.size(), wanted.size()])


## M60a: al ponerla, cada parte con textura la lleva en la vista (mismos píxeles, con mipmaps); la lisa, ninguna.
func _check_view_textures(meshes: Array) -> void:
	for k: int in PARTS.size():
		var texture: Texture2D = BodyMaterial.get_base_texture(meshes[k])
		if k >= PATTERNS.size():
			check("M60a: parte %d (lisa) sin textura en la vista" % k, texture == null)
			continue
		check("M60a: parte %d: la vista lleva la textura" % k, texture != null)
		if texture == null:
			continue
		var image := texture.get_image()
		var source := _pattern(k)
		var texel := INF
		if image.get_size() == source.get_size() and not image.is_compressed():
			texel = 0.0
			for y: int in source.get_height():
				for x: int in source.get_width():
					texel = maxf(texel, _gap(image.get_pixel(x, y), source.get_pixel(x, y)))
		check("M60a: parte %d: mismos píxeles y con mipmaps" % k, texel <= GLB_TEXEL_MAX and image.has_mipmaps(), "%.5f" % texel)
	var box := _uv_box(BoxMesh.new().get_mesh_arrays()[Mesh.ARRAY_TEX_UV])  # la hoja es una BoxMesh
	var live := _uv_box(meshes[1].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV])
	var wanted := [box[0] * UV_SCALE + UV_OFFSET, box[1] * UV_SCALE + UV_OFFSET]
	var gap := 0.0
	for i: int in 2:
		var d: Vector2 = (live[i] - wanted[i]).abs()
		gap = maxf(gap, maxf(d.x, d.y))
	print("  MEDIDA M60a: UV horneadas, %.7f" % gap)
	check("M60a: UV con escala y desplazamiento horneados", gap <= UV_BAKED_MAX, "%s %s" % [live, wanted])


## [mínimo, máximo] de unas UV.
func _uv_box(uv: PackedVector2Array) -> Array:
	var low := Vector2(INF, INF)
	var high := -low
	for point: Vector2 in uv:
		low = low.min(point)
		high = high.max(point)
	return [low, high]


## M60a (con ventana): una lámina importada con textura roja|azul se dibuja, sin luces, roja a la izquierda y azul a la
## derecha. Sin ventana no se dibuja: se avisa.
func _check_view_pixels(view) -> void:
	if DisplayServer.get_name() == "headless":
		print("  AVISO M60a: sin ventana no se miran los píxeles de la vista")
		return
	var saved := _put_sheet(view, _sheet(false))
	var id: String = saved["pack"]
	if saved["error"] != "" or not view.set_piece(id, id, true):
		check("M60a: se pone la lámina", false, saved["error"])
		return
	var shot: Image = await _shot(view.meshes_of(id.path_join(id))[0])
	var left := shot.get_pixel(SHOT / 4, SHOT / 2)
	var right := shot.get_pixel(SHOT * 3 / 4, SHOT / 2)
	print("  MEDIDA M60a: lámina, izquierda %s, derecha %s" % [left, right])
	check("M60a: la vista dibuja la textura (roja a la izquierda)", left.r >= VIEW_PIXEL_MIN
			and maxf(left.g, left.b) <= VIEW_PIXEL_MAX, str(left))
	check("M60a: la vista dibuja la textura (azul a la derecha)", right.b >= VIEW_PIXEL_MIN
			and maxf(right.r, right.g) <= VIEW_PIXEL_MAX, str(right))
	view.set_piece(id, id, false)
	_remove_tree(USER_PACKS.path_join(id))


## M60b: la lámina con la mitad roja de alfa 0. Sin ventana, todo menos los píxeles.
func _check_cut(view) -> void:
	var saved := _put_sheet(view, _sheet(true))
	var id: String = saved["pack"]
	if saved["error"] != "" or not view.set_piece(id, id, true):
		check("M60b: se pone la lámina con alfa", false, saved["error"])
		return
	var live: MeshInstance3D = view.meshes_of(id.path_join(id))[0]
	var texture := BodyMaterial.get_base_texture(live)
	check("M60b: la vista lleva la textura con alfa", texture != null
			and texture.get_image().detect_alpha() != Image.ALPHA_NONE)
	check("M60b: la lámina con alfa deja ver a través (SkinCull)", SkinCull.see_through(live))
	var path := DIR.path_join("recorte.glb")
	var ok: bool = view.export_glb(path) == OK
	var masks := []
	if ok:
		DirAccess.copy_absolute(path, ProjectSettings.globalize_path(CUT_GLB))
		for material: Dictionary in _json(path).get("materials", []):
			if material.get("alphaMode") == "MASK":
				masks.append(material.get("alphaCutoff"))
	check("M60b: el .glb lleva la lámina con alphaMode MASK y alphaCutoff 0,5", ok and masks == [0.5], str(masks))
	check("M60b: el .tres lleva el recorte del contorno", ok
			and FileAccess.get_file_as_string(path.get_basename() + ".tres").count(CUT) == 1)
	if DisplayServer.get_name() == "headless":
		print("  AVISO M60b: sin ventana no se miran los píxeles del recorte")
	else:
		var shot: Image = await _shot(live)
		var left := shot.get_pixel(SHOT / 4, SHOT / 2)
		var right := shot.get_pixel(SHOT * 3 / 4, SHOT / 2)
		print("  MEDIDA M60b: lámina recortada, izquierda %s, derecha %s" % [left, right])
		check("M60b: la vista recorta donde el alfa es 0 (izquierda, fondo transparente)", left.a <= VIEW_PIXEL_MAX, str(left))
		check("M60b: y dibuja donde es 1 (azul a la derecha)", right.b >= VIEW_PIXEL_MIN and right.a >= VIEW_PIXEL_MIN
				and maxf(right.r, right.g) <= VIEW_PIXEL_MAX, str(right))
	view.set_piece(id, id, false)
	_remove_tree(USER_PACKS.path_join(id))


## Textura roja|azul de 4×2 (dos columnas de cada color: el filtro no las mezcla); cut (M60b): la roja, con alfa 0.
func _sheet(cut: bool) -> Image:
	var image := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	for y: int in 2:
		for x: int in 4:
			image.set_pixel(x, y, Color(1, 0, 0, 0.0 if cut else 1.0) if x < 2 else Color.BLUE)
	return image


## La lámina con esa textura, importada y guardada en user://packs: {"error", "pack"}.
func _put_sheet(view, image: Image) -> Dictionary:
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	var sheet := Node3D.new()
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.surface_set_material(0, material)
	sheet.add_child(quad)
	quad.owner = sheet
	var path := DIR.path_join("lamina.glb")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var written := document.append_from_scene(sheet, state) == OK and document.write_to_filesystem(state, path) == OK
	sheet.free()
	var r := PieceImport.read(path) if written else {"error": "no se escribe"}
	var saved := PieceImport.save(r["partes"], {"nombre": "Lámina", "autor": "", "origen": "", "especie": "humana",
		"hueso": "socket_hand_r"}, USER_PACKS) if r["error"] == "" else {"error": r["error"], "pack": ""}
	view.rescan_packs()
	return saved


## La malla de la vista dibujada sin luces, de frente, con fondo transparente (SHOT px; con ventana).
func _shot(live: MeshInstance3D) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SHOT, SHOT)
	viewport.own_world_3d = true
	viewport.transparent_bg = true  # M60b: lo recortado queda con alfa 0
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.position = Vector3(0, 0, 2)
	viewport.add_child(camera)
	var copy := live.duplicate() as MeshInstance3D
	copy.material_override = live.material_override.duplicate(true)
	copy.transform = Transform3D.IDENTITY
	viewport.add_child(copy)
	BodyMaterial.set_unlit(copy, true)
	for i: int in 4:
		await process_frame
	var shot := viewport.get_texture().get_image()
	viewport.free()
	return shot


## Segundos de exportar con una textura de BIG px (solo medida).
func _measure_big(view, mesh: MeshInstance3D) -> void:
	var image := Image.create(BIG, BIG, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.5, 0.3, 0.7))
	image.generate_mipmaps()
	BodyMaterial.set_base_texture(mesh, ImageTexture.create_from_image(image))
	var start := Time.get_ticks_msec()
	var error: Error = view.export_glb(DIR.path_join("grande.glb"))
	print("  MEDIDA 13.3h-c: exportar con una textura de %d px: %.2f s" % [BIG, (Time.get_ticks_msec() - start) / 1000.0])
	check("13.3h-c: con una textura de %d px se exporta" % BIG, error == OK)


## Textura de prueba k: un degradado (cada píxel distinto), con mipmaps como las de la vista.
func _pattern(k: int) -> Image:
	var size: Vector2i = PATTERNS[k]
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			image.set_pixel(x, y, Color(float(x) / size.x, float(y) / size.y, 0.3 + 0.4 * k, 1.0))
	image.generate_mipmaps()
	return image


## La daga importada y guardada en user://packs: su id, o "" si falla. textured: mango y hoja con textura.
func _save_dagger(textured: bool) -> String:
	var dagger := Node3D.new()
	var sizes := [Vector3(0.03, 0.15, 0.03), Vector3(0.05, 0.3, 0.01), Vector3(0.04, 0.04, 0.04)]
	var centers := [Vector3.ZERO, Vector3(0, 0.25, 0), Vector3(0, -0.095, 0)]
	for k: int in PARTS.size():
		var material := StandardMaterial3D.new()
		material.albedo_color = PARTS[k]
		if textured and k < PATTERNS.size():
			material.albedo_texture = ImageTexture.create_from_image(_pattern(k))
		if textured and k == 1:  # M60a: la hoja, con KHR_texture_transform
			material.uv1_scale = Vector3(UV_SCALE.x, UV_SCALE.y, 1.0)
			material.uv1_offset = Vector3(UV_OFFSET.x, UV_OFFSET.y, 0.0)
		_add_box(dagger, sizes[k], centers[k], material)
	var path := DIR.path_join("daga.glb")
	for child: Node in dagger.get_children():
		child.owner = dagger
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var written := document.append_from_scene(dagger, state) == OK and document.write_to_filesystem(state, path) == OK
	dagger.free()
	var r := PieceImport.read(path) if written else {"error": "no se escribe"}
	var saved := PieceImport.save(r["partes"], {"nombre": "Daga", "autor": "", "origen": "", "especie": "humana",
		"hueso": "socket_hand_r"}, USER_PACKS) if r["error"] == "" else {"error": r["error"], "pack": ""}
	check("13.3h-c: daga %s guardada en user://packs" % ("con textura" if textured else "lisa"), saved["error"] == "",
			saved["error"])
	return saved["pack"]


## Caja con la geometría desplazada a center (el nodo queda en el origen).
func _add_box(parent: Node3D, size: Vector3, center: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for k: int in points.size():
		points[k] += center
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	parent.add_child(instance)


## M60b: el JSON de un .glb.
func _json(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var parsed: Variant = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8()) \
			if bytes.size() > 20 else null
	return parsed if parsed is Dictionary else {}


## M60b: la línea entera (con su sangría) del código que contiene text.
func _line_with(code: String, text: String) -> String:
	for line: String in code.split("\n"):
		if text in line:
			return line
	return ""


## El .glb releído como escena (quien llama la libera); null si no se lee.
func _read(path: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	return document.generate_scene(state) if document.append_from_file(path, state) == OK else null


func _gap(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


func _remove_tree(folder: String) -> void:
	for name: String in DirAccess.get_directories_at(folder):
		_remove_tree(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
