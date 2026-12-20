extends SceneTree
# Paso D8 (ruta/pasos/D8_contorno_ropa_pegada.md): contorno en el borde de la ropa pegada, en la vista del editor (4 tomas:
# torso de lado, cadera, brazo y cuerpo), con la prenda base pintada y con el leotardo (prenda ceñida; con máscara de piel desde F122).
# - «piel en la línea» (anime): píxeles de línea con tinte de piel (azul < 2 × rojo) junto a la prenda y sin piel cerca.
#   La línea de la prenda base no mezcla piel y prenda (step, como el relleno). F122 (ruta/pasos/F122_piel_silueta_leotardo.md):
#   en el leotardo, con su máscara de piel oculta, la línea del cuerpo apenas asoma en su silueta (17 px sin ella).
# - «borde sin línea»: píxeles de prenda que tocan piel sin línea entre las dos (la línea del dobladillo a trozos).
#   El contorno de la pieza se adelanta como la pieza (depth_pull): con él, menos de la mitad que con el contorno sin
#   adelantar (el de antes de D8, poniéndolo a 0 en la prueba). Solo en anime: el semirrealista no lleva contorno.
# - El depth_pull del contorno es el de la pieza, al ponerla y tras cambiar de estilo.
# Con ventana.
# Uso: (ulimit -v 8000000; timeout 600 godot --path pruebas/godot -s probar_contorno_ropa_pegada.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en outline.gdshader, quitar el step de `garment` -> falla «piel en la línea, prenda base»
# (4 -> 507); quitar la línea `view.xyz -= … depth_pull` -> falla «borde sin línea»; en body_view.gd, volver a poner
# depth_pull solo en el material (sin BodyMaterial.set_depth_pull) -> falla «el contorno se adelanta como la pieza».
# F122: quitar «oculta» de claude_leotardos/pack.json -> falla «piel en la línea, leotardo» (9 -> 17).

const CELL := Vector2i(420, 560)
const SKIN := Color(0.96, 0.80, 0.70)
const BLUE := Color(0.10, 0.18, 0.55)
const PIECE := ["claude_leotardos", "leotardo_negro"]
## [nombre, yaw, pitch, objetivo (null: el codo izquierdo), distancia m]
const SHOTS := [["torso_lado", 90.0, 0.0, Vector3(0, 1.25, 0), 0.7], ["cadera_34", 35.0, 0.0, Vector3(0.08, 0.95, 0), 0.7],
	["brazo", 10.0, 0.0, null, 0.6], ["cuerpo", 30.0, 0.0, Vector3(0, 1.1, 0), 1.6]]
const SKIN_IN_LINE := 10  # PROVISIONAL (D8): píxeles de «piel en la línea» de la prenda base en las 4 tomas (medido: 4)
const SKIN_IN_LINE_LEOTARD := 12  # PROVISIONAL (F122): lo mismo en el leotardo, con su máscara (medido: 9; sin ella, 17)
const HEM_RATIO := 0.5  # PROVISIONAL (D8): «borde sin línea» con adelanto / sin él, como mucho (medido: 0,19 y 0,23)

var repo: String
var view
var body_material
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(120, 90)
	await _run()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _run() -> void:
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	_style(true, true)
	var base := await _measure()
	print("MEDIDA prenda base anime: piel en la línea %d" % base.x)
	_check("piel en la línea, prenda base (anime)", base.x <= SKIN_IN_LINE, str(base.x))
	if not view.set_piece(PIECE[0], PIECE[1], true):
		_check("se pone el leotardo", false)
		return
	view.set_piece_color(PIECE[0].path_join(PIECE[1]), BLUE)
	var piece: MeshInstance3D = view.pieces[PIECE[0].path_join(PIECE[1])]
	for anime: bool in [true, false]:
		_style(anime, false)
		var name := "anime" if anime else "semirrealista"
		var material := piece.material_override as ShaderMaterial
		var line := material.get_meta("outline") as ShaderMaterial
		var pull: float = material.get_shader_parameter("depth_pull")
		_check("el contorno se adelanta como la pieza (%s)" % name, pull > 0.0
			and is_equal_approx(line.get_shader_parameter("depth_pull"), pull), "%s / %s" % [pull, line.get_shader_parameter("depth_pull")])
		if not anime:  # SH.10: el semirrealista no dibuja contorno: solo se mira el depth_pull
			continue
		var after := await _measure()
		line.set_shader_parameter("depth_pull", 0.0)  # el contorno de antes de D8
		var before := await _measure()
		line.set_shader_parameter("depth_pull", pull)
		print("MEDIDA leotardo %s: borde sin línea %d (sin adelanto en el contorno: %d)" % [name, after.y, before.y])
		print("MEDIDA leotardo anime: piel en la línea %d (sin adelanto en el contorno: %d)" % [after.x, before.x])
		_check("piel en la línea, leotardo (anime)", after.x <= SKIN_IN_LINE_LEOTARD, str(after.x))
		_check("borde sin línea, leotardo (%s)" % name, after.y <= before.y * HEM_RATIO, "%d / %d" % [after.y, before.y])


## Estilo, colores de piel y prenda base, y si se ve la prenda base.
func _style(anime: bool, garment: bool) -> void:
	view.set_anime_style(anime)
	body_material.set_color(view.species.mesh, "skin_color", SKIN)
	body_material.set_color(view.species.mesh, "garment_color", BLUE)
	body_material.set_garment_visible(view.species.mesh, garment)


## (piel en la línea, borde sin línea) sumados en las tomas.
func _measure() -> Vector2i:
	var total := Vector2i.ZERO
	for shot: Array in SHOTS:
		total += _count(await _capture(shot))
	return total


## Clases: 0 fondo, 1 piel, 2 prenda, 3 línea con tinte de piel (o mezcla), 4 línea de prenda.
func _count(image: Image) -> Vector2i:
	var kinds := PackedByteArray()
	kinds.resize(CELL.x * CELL.y)
	for y in CELL.y:
		for x in CELL.x:
			kinds[y * CELL.x + x] = _kind(image.get_pixel(x, y))
	var counts := Vector2i.ZERO
	for y in range(2, CELL.y - 2):
		for x in range(2, CELL.x - 2):
			var kind := kinds[y * CELL.x + x]
			if kind == 3 and _near(kinds, x, y, 2, 1) and not _near(kinds, x, y, 1, 2):
				counts.x += 1
			elif kind == 2 and _near(kinds, x, y, 1, 1, false):
				counts.y += 1
	return counts


func _kind(color: Color) -> int:
	if color.a < 0.5:
		return 0
	var value := maxf(color.r, maxf(color.g, color.b))
	if color.b > color.r:
		if value > 0.32:  # la prenda en sombra ronda 0,45; su línea, 0,2
			return 2
		return 4 if color.b >= 2.0 * color.r else 3
	return 1 if value > 0.6 else 3


## Si hay un píxel de esa clase a como mucho `reach` píxeles (cuadrado; sin diagonales con diagonal = false).
func _near(kinds: PackedByteArray, x: int, y: int, kind: int, reach: int, diagonal := true) -> bool:
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if (diagonal or dx == 0 or dy == 0) and kinds[(y + dy) * CELL.x + x + dx] == kind:
				return true
	return false


func _capture(shot: Array) -> Image:
	var camera = view.camera
	var target: Variant = shot[3]
	if target == null:
		var skeleton: Skeleton3D = view.species.skeleton
		target = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("LeftLowerArm")).origin
	camera.yaw = shot[1]
	camera.pitch = shot[2]
	camera.zoom = 1.0
	camera.goal_target = target
	camera.target = target
	camera.goal_distance = shot[4]
	camera.fit_distance = shot[4]
	camera.distance = shot[4]
	camera.snap()
	await _wait(12)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _check(what: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("  FALLO ", what, " ", detail)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
