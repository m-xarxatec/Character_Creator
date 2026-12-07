extends SceneTree
# Paso M2 (ruta/pasos/M2_ojos_exportados.md): el estilo de cada ojo (OV.2) sale horneado en la textura del .glb.
# Exporta con el editor real, con valores distintos en cada ojo, relee el .glb y muestrea la textura de ojo_l y ojo_r:
# color del iris y del segundo color donde tocan, pupila oscura con su ancho (la de gato, más alta que ancha) y el brillo
# grande claro donde cae (y no en el ojo con 0 brillos). La posición del iris sale de la caja de UV de la malla.
# Sin ventana. Salida (ignorada por git): pruebas/godot/salida/ojo_exportado/ojos.glb
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_ojo_exportado.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en EyeTexture.Iris.color, quitar la línea de la pupila (pupil_cover) -> «pupila oscura»; quitar la
# del segundo color -> «segundo color».

const EyeStyle := preload("res://../../godot/addons/creador/eye_style.gd")
const EyeTexture := preload("res://../../godot/addons/creador/eye_texture.gd")
const OUTPUT := "res://salida/ojo_exportado/ojos.glb"
const STYLE := {
	"l": {"iris_color": Color(0.15, 0.35, 0.95), "iris_color2": Color(0.95, 0.85, 0.10), "iris_mix": 1.0, "pupil_shape": 1,
		"shine_count": 3.0, "shine_size": 1.5},
	"r": {"iris_color": Color(0.10, 0.80, 0.20), "iris_mix": 0.0, "pupil_shape": 0, "pupil_size": 1.5, "shine_count": 0.0},
}
const HUE_MAX := 15.0  # PROVISIONAL: grados entre el tono muestreado y el elegido
const PUPIL_DARK := 0.75  # PROVISIONAL: la pupila, como mucho este brillo del iris de al lado
const PUPIL_WIDTH_ERROR := 0.25  # PROVISIONAL: ancho de la pupila redonda frente al esperado
const CAT_RATIO := 2.0  # PROVISIONAL: alto / ancho de la pupila de gato, como poco
const SHINE_MIN := 0.85  # PROVISIONAL: canal mínimo del brillo grande
const NO_SHINE_MAX := 0.6  # PROVISIONAL: canal mínimo en ese punto sin brillos

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	for side: String in STYLE:
		for key: String in STYLE[side]:
			EyeStyle.set_value(view.eyes, side, key, STYLE[side][key])
	var editor := {}
	for eye: MeshInstance3D in view.eyes:
		if String(eye.name).begins_with("ojo_"):
			editor[String(eye.name)] = {"values": EyeTexture.eye_values(eye),
				"uv": eye.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]}
	var path := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	check("exporta", view.export_glb(path) == OK)
	main.free()
	print("MEDIDA .glb: %d bytes" % FileAccess.get_file_as_bytes(path).size())
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	check("relee el .glb", doc.append_from_file(path, state) == OK)
	var scene := doc.generate_scene(state)
	for side: String in ["l", "r"]:
		var node := scene.find_child("ojo_" + side, true, false) as MeshInstance3D
		check("ojo_%s: está" % side, node != null and editor.has("ojo_" + side))
		if node != null and editor.has("ojo_" + side):
			_check_eye(side, node, editor["ojo_" + side])
	scene.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(0 if failures == 0 else 1)


func _check_eye(side: String, node: MeshInstance3D, editor: Dictionary) -> void:
	var material := node.mesh.surface_get_material(0) as BaseMaterial3D
	check("ojo_%s: textura embebida" % side, material != null and material.albedo_texture != null)
	if material == null or material.albedo_texture == null:
		return
	var image := material.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	var sampler := Sampler.new(image, editor["uv"], node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV])
	var v: Dictionary = editor["values"]
	var style: Dictionary = STYLE[side]
	var axes: Vector2 = v["iris_axes"] * v["iris_size"]
	var center: Vector2 = v["iris_center"]
	var waist: float = center.y - axes.y + v["low_b"] * v["iris_size"]
	# Color del iris (dentro, fuera de la pupila y del anillo) y del anillo exterior (segundo color, si lo hay).
	var inner := sampler.at(Vector2(center.x - 0.5 * axes.x, waist))
	_check_hue("ojo_%s: color del iris" % side, inner, style["iris_color"])
	var ring := sampler.at(Vector2(center.x + 0.92 * axes.x, waist))
	_check_hue("ojo_%s: segundo color en el anillo" % side if style["iris_mix"] > 0.0 else "ojo_%s: anillo sin segundo color" % side,
		ring, style["iris_color2"] if style["iris_mix"] > 0.0 else style["iris_color"])
	# Pupila: oscura en el centro; su ancho y su alto a media altura entre ella y el iris de al lado.
	var pupil := sampler.at(center)
	var beside := sampler.at(Vector2(center.x + 0.6 * axes.x, center.y))
	check("ojo_%s: pupila oscura" % side, pupil.v <= beside.v * PUPIL_DARK, "MEDIDA centro %.3f, iris %.3f" % [pupil.v, beside.v])
	var half := (pupil.v + beside.v) / 2.0
	var width := sampler.span(center, Vector2(1.0, 0.0), half)
	var height := sampler.span(center, Vector2(0.0, 1.0), half)
	print("MEDIDA ojo_%s: pupila %.2f × %.2f mm (%.1f px de ancho)" % [side, width * 1000.0, height * 1000.0, width / sampler.pixel])
	if style["pupil_shape"] == 1:
		check("ojo_%s: pupila de gato más alta que ancha" % side, height >= CAT_RATIO * width, "%.2f" % (height / maxf(width, 1e-9)))
	else:
		var size: float = style.get("pupil_size", 1.0)
		var expected: float = 2.0 * 0.775 * EyeTexture.SHADER_CONSTANTS["PUPIL_SIZE"].x * size * axes.x  # smoothstep(0,55; 1) = 0,5 en 0,775
		check("ojo_%s: ancho de la pupila" % side, absf(width - expected) <= PUPIL_WIDTH_ERROR * expected,
			"MEDIDA %.2f mm, esperado %.2f" % [width * 1000.0, expected * 1000.0])
	# Brillo grande (fijo, shine_layer): donde cae, claro; sin brillos, no.
	var main_shine: Vector3 = EyeTexture.SHADER_CONSTANTS["SHINE_MAIN"]
	var at := Vector2(center.x + v["shine_side"] * main_shine.x * axes.x, v["y_bottom"] + main_shine.y * (v["y_line"] - v["y_bottom"]))
	var shine := sampler.at(at)
	var lowest := minf(shine.r, minf(shine.g, shine.b))
	if style["shine_count"] >= 0.5:
		check("ojo_%s: brillo claro donde cae" % side, lowest >= SHINE_MIN, "MEDIDA %.3f" % lowest)
	else:
		check("ojo_%s: sin brillos, ese punto no es claro" % side, lowest <= NO_SHINE_MAX, "MEDIDA %.3f" % lowest)


func _check_hue(label: String, got: Color, wanted: Color) -> void:
	var gap := absf(got.h - wanted.h) * 360.0
	gap = minf(gap, 360.0 - gap)
	check(label, gap <= HUE_MAX and got.s >= 0.3, "MEDIDA tono a %.1f°, saturación %.2f" % [gap, got.s])


func check(label: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("  FALLO ", label, " ", detail)
	elif detail.begins_with("MEDIDA"):
		print("  ", detail, " (", label, ")")


## Lee la textura de un ojo en coordenadas del plano del ojo (metros, las TEX_UV del editor): el horneado es una escala
## y un desplazamiento (y hacia abajo en la imagen), que salen de las cajas de las UV del editor y del .glb.
class Sampler:
	var image: Image
	var low: Vector2
	var out_low: Vector2
	var out_high: Vector2
	var scale: float
	var pixel: float

	func _init(img: Image, meters: PackedVector2Array, uvs: PackedVector2Array) -> void:
		image = img
		low = meters[0]
		var high := meters[0]
		for p in meters:
			low = low.min(p)
			high = high.max(p)
		out_low = uvs[0]
		out_high = uvs[0]
		for p in uvs:
			out_low = out_low.min(p)
			out_high = out_high.max(p)
		scale = (out_high.x - out_low.x) / (high.x - low.x)
		pixel = 1.0 / (scale * image.get_width())

	func at(p: Vector2) -> Color:
		var u := out_low.x + (p.x - low.x) * scale
		var v := out_high.y - (p.y - low.y) * scale
		return image.get_pixel(clampi(int(u * image.get_width()), 0, image.get_width() - 1),
			clampi(int(v * image.get_height()), 0, image.get_height() - 1))

	## Largo (m) del tramo por start, en la dirección dir, con brillo por debajo de limit.
	func span(start: Vector2, dir: Vector2, limit: float) -> float:
		var total := 0.0
		for sign: float in [1.0, -1.0]:
			var n := 1
			while n < 400 and at(start + dir * sign * pixel * n).v < limit:
				n += 1
			total += (n - 0.5) * pixel
		return total
