class_name EyeTexture
extends RefCounted
## Paso AC.6b: hornea en CPU las capas del ojo (eye_layers.gdshader) y sus líneas (eye_line.gdshader) en texturas, para
## el .glb, que no lleva shaders. Como garment_texture.gd: sin tarjeta gráfica, vale en un hilo y con --headless.
##
## Uso (lo hace glb_exporter.gd):
##   var values := EyeTexture.eye_values(ojo)                 # hilo principal: uniforms del editor + los de serie
##   var baked := EyeTexture.bake_eye(uvs, heights, indices, values)   # {"image", "uv"}: textura y UV de 0 a 1
##   var line := EyeTexture.bake_line(uvs, EyeTexture.line_values(linea))
##   F67: o por partes, repartiendo filas: line_plan → line_rows(plan, desde, hasta) → line_image(plan, trozos).
## COPIA de las cuentas de los dos shaders (mismos nombres): si cambia un shader, cambiar aquí también. probar_glb.gd
## compara los valores de serie y las constantes con el texto de los shaders. La luz no se hornea: el .glb la recibe.
## M2 (ruta/pasos/M2_ojos_exportados.md): también el estilo de OV.2 de cada ojo (pupila, segundo color, rayas, brillos,
## humedad) y la sombra del párpado; los números sueltos de pupil_cover, shine_shape, etc. van copiados tal cual
## (no son const del shader: probar_glb no los vigila; los vigila probar_ojo_exportado.gd por su efecto).
## Los colores se mezclan en lineal, como en el shader, y la imagen se guarda en sRGB.

const EYE_SIZE := 256  # píxeles del cuadrado de cada ojo
const LINE_WIDTH := 1024  # píxeles a lo largo de cada línea; el alto sale con píxeles casi cuadrados
const MARGIN := 0.04  # parte del lado que sobra alrededor del ojo
const PADDING := 4  # píxeles que el blanco se alarga fuera de la bolsa, para que el filtrado no meta otro color

## Valores de serie de los uniforms (los mismos que en los shaders).
const EYE_DEFAULTS := {"white_color": Color(0.92, 0.91, 0.94), "white_shadow": Color(0.78, 0.76, 0.90),
	"white_shadow_from": 0.62, "iris_color": Color(0.55, 0.08, 0.10), "iris_size": 1.0, "iris_center": Vector2(0.0, 0.0),
	"iris_axes": Vector2(0.0061, 0.010), "low_b": 0.007, "y_bottom": -0.007, "y_line": 0.006, "shine_side": 1.0,
	"shine_color": Color(0.98, 0.99, 1.0),
	# M2 (OV.2 y OV.1): estilo de cada ojo y sombra del párpado. No se hornean iris_depth, iris_flat, gaze ni shine_follow
	# (dependen de la vista o de la luz): los brillos salen fijos, como con shine_follow = 0.
	"iris_color2": Color(0.95, 0.75, 0.25), "iris_mix": 0.0, "iris_mode": 0, "iris_lines": 0.0, "pupil_size": 1.0,
	"pupil_shape": 0, "shine_style": 0, "shine_count": 2.0, "shine_size": 1.0, "tear": 0.0, "lid_shade": 0.0}
const WING_HALF := 0.03  # M42: la de eye_line.gdshader
const LINE_DEFAULTS := {"mode": 0, "arc_length": 0.0374, "line_color": Color(0.18, 0.07, 0.08), "liner_thickness": 1.0,  # M4
	"liner_lower": 1.0, "liner_wing": 0.0, "liner_wing_lift": 0.0,  # M42
	"w_inner": 0.00015,
	"w_peak": 0.0030, "u_peak": 0.80, "inward": 0.85, "fade_u": 0.22, "tail_end": 1.05, "corner": 0.30,
	"lash_u": Vector3(0.94, 0.99, 1.035), "lash_length": Vector3(0.0008, 0.0011, 0.0008), "lash_width": 0.0005,
	"lash_tilt": 0.9, "crease_offset": 0.0022, "crease_width": 0.00016, "crease_alpha": 0.22,
	"crease_span": Vector2(0.25, 0.85), "lower_color": Color(0.04, 0.03, 0.04), "lower_peak": 0.0010,
	"lower_u_peak": 0.76, "lower_start": 0.12, "lower_end": 0.30,
	"brow_color": Color(0.25, 0.16, 0.12), "brow_height": 0.0075, "brow_arch": 0.0015, "brow_tilt": 0.0,  # AC.6c: ceja
	"brow_width": 0.0014, "brow_inner_w": 0.85, "brow_outer_w": 0.15, "brow_start": 0.1774, "brow_end": 0.7815,
	"brow_lift": 0.0, "brow_thickness": 1.0, "brow_size": 1.0}
## Constantes de eye_layers.gdshader.
const SHADER_CONSTANTS := {"IRIS_TOP_DARK": 0.12, "IRIS_DARK_FROM": 0.42, "IRIS_LIGHT_GAIN": 1.7, "IRIS_LIGHT_MIX": 0.10,
	"IRIS_MOON": 0.55, "PUPIL_SIZE": Vector2(0.26, 0.24), "PUPIL_SOFT": 0.45, "PUPIL_SHADE": 0.35,
	"SHINE_MAIN": Vector3(0.40, 0.70, 0.12), "SHINE_DOT": Vector3(-0.32, 0.18, 0.06)}


## Uniforms de un ojo del editor (blanco en su material, iris y brillos en su next_pass); los no puestos, de serie.
static func eye_values(eye: MeshInstance3D) -> Dictionary:
	var values := EYE_DEFAULTS.duplicate()
	var material := eye.material_override as ShaderMaterial
	while material != null:
		_read(material, values)
		material = material.next_pass as ShaderMaterial
	return values


## Uniforms de una línea del editor (mode y arc_length los pone EyeMesh.line_material).
static func line_values(line: MeshInstance3D) -> Dictionary:
	var values := LINE_DEFAULTS.duplicate()
	_read(line.material_override as ShaderMaterial, values)
	return values


static func _read(material: ShaderMaterial, values: Dictionary) -> void:
	if material == null:
		return
	for key: String in values:
		var value: Variant = material.get_shader_parameter(key)
		if value != null:
			values[key] = value


## Ojo: {"image": RGB8 de EYE_SIZE², "uv": UV de 0 a 1}. uvs, en metros (TEX_UV de EyeMesh); heights, la altura entre
## párpados de cada vértice (TEX_UV2.x).
static func bake_eye(uvs: PackedVector2Array, heights: PackedFloat32Array, indices: PackedInt32Array,
		values: Dictionary, size: int = EYE_SIZE) -> Dictionary:
	var low := uvs[0]
	var high := uvs[0]
	for p in uvs:
		low = low.min(p)
		high = high.max(p)
	var center := (low + high) / 2.0
	var side := maxf(high.x - low.x, high.y - low.y) * (1.0 + 2.0 * MARGIN)
	var out := PackedVector2Array()
	for p in uvs:
		out.append(Vector2((p.x - center.x) / side + 0.5, 0.5 - (p.y - center.y) / side))
	var field := _height_field(out, heights, indices, size)
	var pixel := side / size
	var v := _linear_values(values)
	var iris := Iris.new(v)
	var white_a: Color = v["white_color"]
	var white_b: Color = v["white_shadow"]
	var shadow_from: float = v["white_shadow_from"]
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for y in size:
		var py := center.y - ((y + 0.5) / size - 0.5) * side
		for x in size:
			var p := Vector2(center.x + ((x + 0.5) / size - 0.5) * side, py)
			var height := maxf(field[y * size + x], 0.0)
			var color := white_a.lerp(white_b, Iris.smooth(shadow_from, 1.0, height))
			if iris.near(p, pixel):
				var layer := iris.color(p, pixel)
				color = color.lerp(layer, layer.a)
			color = iris.lids(color, height)
			color = color.linear_to_srgb()
			var i := (y * size + x) * 3
			data[i] = clampi(roundi(color.r * 255.0), 0, 255)
			data[i + 1] = clampi(roundi(color.g * 255.0), 0, 255)
			data[i + 2] = clampi(roundi(color.b * 255.0), 0, 255)
	return {"image": Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data), "uv": out}


## Altura entre párpados en cada píxel (interpolada en los triángulos), alargada PADDING píxeles; -1 fuera.
static func _height_field(uvs: PackedVector2Array, heights: PackedFloat32Array, indices: PackedInt32Array,
		size: int) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize(size * size)
	field.fill(-1.0)
	for t in range(0, indices.size(), 3):
		var a := uvs[indices[t]] * size
		var b := uvs[indices[t + 1]] * size
		var c := uvs[indices[t + 2]] * size
		var area := (b - a).cross(c - a)
		if absf(area) < 1e-12:
			continue
		var box_low := a.min(b).min(c).floor()
		var box_high := a.max(b).max(c).ceil()
		for y in range(maxi(0, int(box_low.y)), mini(size, int(box_high.y) + 1)):
			for x in range(maxi(0, int(box_low.x)), mini(size, int(box_high.x) + 1)):
				var p := Vector2(x + 0.5, y + 0.5)
				var wa := (b - p).cross(c - p) / area
				var wb := (c - p).cross(a - p) / area
				var wc := 1.0 - wa - wb
				if wa >= -1e-6 and wb >= -1e-6 and wc >= -1e-6:
					field[y * size + x] = wa * heights[indices[t]] + wb * heights[indices[t + 1]] + wc * heights[indices[t + 2]]
	for step in PADDING:
		var next := field.duplicate()
		for i in field.size():
			if field[i] >= 0.0:
				continue
			for j: int in [i - 1 if i % size > 0 else -1, i + 1 if i % size < size - 1 else -1, i - size, i + size]:
				if j >= 0 and j < field.size() and field[j] >= 0.0:
					next[i] = field[j]
					break
		field = next
	return field


## Los colores de los uniforms (sRGB) en lineal, como los lee el shader (source_color).
static func _linear_values(values: Dictionary) -> Dictionary:
	var out := values.duplicate()
	for key: String in out:
		if out[key] is Color:
			out[key] = (out[key] as Color).srgb_to_linear()
	return out


## Iris, pupila y brillos de un ojo: iris_layer() y shine_layer() de eye_layers.gdshader, con los uniforms ya leídos.
## fwidth() es aquí lo que cambia la medida en un píxel de la textura.
class Iris:
	var color_iris: Color
	var bright: Color
	var moon_color: Color
	var shine_color: Color
	var center: Vector2
	var axes: Vector2
	var low: float
	var bottom: float
	var waist: float
	var top_b: float
	var y_bottom: float
	var y_line: float
	var big_at: Vector2
	var big_r: float
	var dot_at: Vector2
	var dot_r: float
	var color2: Color  # M2: estilo de OV.2
	var mix2: float
	var mode2: int
	var lines: float
	var pupil_size: float
	var pupil_shape: int
	var shine_style: int
	var shine_count: float
	var shine_size: float
	var tear: float
	var lid_shade: float
	var k := SHADER_CONSTANTS

	func _init(v: Dictionary) -> void:
		color_iris = v["iris_color"]
		shine_color = v["shine_color"]
		axes = v["iris_axes"] * v["iris_size"]
		center = v["iris_center"]
		low = v["low_b"] * v["iris_size"]
		bottom = center.y - axes.y
		waist = bottom + low
		top_b = maxf(center.y + axes.y - waist, 0.0001)
		y_bottom = v["y_bottom"]
		y_line = v["y_line"]
		bright = min1(color_iris * k["IRIS_LIGHT_GAIN"] + gray(k["IRIS_LIGHT_MIX"]))
		moon_color = min1(bright * 1.2 + gray(0.06))
		var a := axes.x
		var span := y_line - y_bottom
		var main: Vector3 = k["SHINE_MAIN"]
		var dot: Vector3 = k["SHINE_DOT"]
		big_at = Vector2(center.x + v["shine_side"] * main.x * a, y_bottom + main.y * span)
		big_r = main.z * a
		dot_at = Vector2(center.x + v["shine_side"] * dot.x * a, y_bottom + dot.y * span)
		dot_r = dot.z * a
		color2 = v["iris_color2"]
		mix2 = v["iris_mix"]
		mode2 = v["iris_mode"]
		lines = v["iris_lines"]
		pupil_size = v["pupil_size"]
		pupil_shape = v["pupil_shape"]
		shine_style = v["shine_style"]
		shine_count = v["shine_count"]
		shine_size = v["shine_size"]
		tear = v["tear"]
		lid_shade = v["lid_shade"]

	## Dentro del recuadro del iris (fuera, su alfa es 0).
	func near(p: Vector2, pixel: float) -> bool:
		return absf(p.x - center.x) <= axes.x + 2.0 * pixel and p.y >= bottom - 2.0 * pixel \
			and p.y <= center.y + axes.y + 2.0 * pixel

	## Color lineal con la cobertura en el alfa.
	func color(p: Vector2, pixel: float) -> Color:
		var b := low if p.y < waist else top_b
		var q := Vector2((p.x - center.x) / axes.x, (p.y - waist) / b)
		var r := q.length()
		var aa := maxf(pixel * (absf(q.x) / axes.x + absf(q.y) / b) / maxf(r, 1e-6), 0.0001)
		var s := (p.y - y_bottom) / (y_line - y_bottom)
		var t := clampf((p.y - bottom) / (2.0 * axes.y), 0.0, 1.0)
		var c := bright.lerp(color_iris, smooth(0.08, 0.55, t))
		var moon_in := 1.0 - smooth(0.80, 0.94, ((q - Vector2(0.0, 0.32)) / Vector2(0.92, 1.0)).length())
		var moon := (1.0 - smooth(0.86, 0.97, r)) * (1.0 - moon_in) * smooth(0.05, -0.45, q.y)
		c = c.lerp(moon_color, moon * k["IRIS_MOON"])
		var second := smooth(0.55, 0.92, r) if mode2 == 0 else 1.0 - smooth(0.0, 0.75, t)  # M2: OV.2
		c = c.lerp(color2 * lerpf(1.0, 0.7, smooth(0.08, 0.55, t)), second * mix2)
		var rays := smooth(0.55, 1.0, 0.5 + 0.5 * cos(atan2(q.y, q.x) * lines)) * smooth(0.32, 0.55, r) \
			* (1.0 - smooth(0.82, 0.95, r))
		c = c.lerp(c * 0.55, rays * 0.6 * (1.0 if lines >= 0.5 else 0.0))
		c = c.lerp(color_iris * k["PUPIL_SHADE"], pupil_cover(p, pixel))
		c = c.lerp(color_iris * k["IRIS_TOP_DARK"], smooth(k["IRIS_DARK_FROM"], 0.98, s))
		c = c.lerp(color_iris * 0.30, smooth(0.88, 1.0, r) * 0.7)
		c = c.lerp(shine_color, shine_spots(p, pixel))
		c.a = 1.0 - smooth(1.0 - aa, 1.0 + aa, r)
		return c

	## M2: sombra del párpado (OV.1) y humedad (OV.2), que solo dependen de la altura entre párpados (UV2.x).
	func lids(c: Color, height: float) -> Color:
		c = c * lerpf(1.0, 1.0 - lid_shade, smooth(0.5, 1.0, height))
		return c.lerp(shine_color, tear * 0.85 * (1.0 - smooth(0.0, 0.16, height)))

	## M2: pupil_cover() del shader en p; fwidth(d), por diferencias en un píxel.
	func pupil_cover(p: Vector2, pixel: float) -> float:
		var scale: Vector2 = axes * k["PUPIL_SIZE"] * pupil_size
		var q := (p - center) / scale
		if pupil_shape == 0:
			return 1.0 - smooth(1.0 - k["PUPIL_SOFT"], 1.0, q.length())
		var d := _pupil_d(q)
		var fw := absf(_pupil_d((p + Vector2(pixel, 0.0) - center) / scale) - d) \
			+ absf(_pupil_d((p + Vector2(0.0, pixel) - center) / scale) - d)
		var aa := maxf(fw, 0.001)
		return 1.0 - smooth(1.0 - 0.12 - aa, 1.0, d)

	func _pupil_d(q: Vector2) -> float:
		if pupil_shape == 1:  # de gato: rendija vertical
			return (q * Vector2(3.2, 0.85)).length()
		if pupil_shape == 2:  # estrella de 5 puntas
			return q.length() / lerpf(0.55, 1.15, pow(absf(cos(2.5 * atan2(q.x, q.y))), 3.0))
		var h := q * 1.15 + Vector2(0.0, 0.15)  # corazón, con la punta abajo
		return Vector2(h.x, h.y - sqrt(absf(h.x)) * 0.75).length() / 0.9

	## M2: shine_spots() del shader con los brillos fijos (shine_layer): el grande con su estilo, el punto y otro más.
	func shine_spots(p: Vector2, pixel: float) -> float:
		var big := _shine_shape(p, big_at, big_r * shine_size, pixel) if shine_count >= 0.5 else 0.0
		var small := _disc(p, dot_at, dot_r * shine_size, pixel) if shine_count >= 1.5 else 0.0
		var third := _disc(p, big_at.lerp(dot_at, 0.5) + Vector2(0.35 * axes.x, 0.0), 0.04 * axes.x * shine_size, pixel) \
			if shine_count >= 2.5 else 0.0
		return maxf(maxf(big, small), third)

	## shine_shape() del shader: 0 punto, 1 ventana de 4 cristales, 2 estrella de 4 puntas. fwidth(d.x) = pixel / radius.
	func _shine_shape(p: Vector2, at: Vector2, radius: float, pixel: float) -> float:
		if shine_style == 0:
			return _disc(p, at, radius, pixel)
		var d := (p - at).abs() / radius
		var aa := maxf(pixel / radius, 0.001)
		if shine_style == 1:
			var box := (1.0 - smooth(1.1 - aa, 1.1 + aa, d.x)) * (1.0 - smooth(0.85 - aa, 0.85 + aa, d.y))
			var cross := maxf(1.0 - smooth(0.12 - aa, 0.12 + aa, d.x), 1.0 - smooth(0.12 - aa, 0.12 + aa, d.y))
			return box * (1.0 - cross)
		return 1.0 - smooth(1.0 - aa * 2.0, 1.0 + aa * 2.0, sqrt(d.x) + sqrt(d.y))

	static func _disc(p: Vector2, at: Vector2, radius: float, pixel: float) -> float:
		var offset := p - at
		var d := offset.length()
		var aa := maxf(pixel * (absf(offset.x) + absf(offset.y)) / maxf(d, 1e-9), 0.000001)
		return 1.0 - smooth(radius - aa, radius + aa, d)

	## smoothstep de GLSL, también con e0 > e1 (el de GDScript no da lo mismo en ese caso).
	static func smooth(e0: float, e1: float, x: float) -> float:
		var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
		return t * t * (3.0 - 2.0 * t)

	static func min1(c: Color) -> Color:
		return Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0))

	static func gray(value: float) -> Color:
		return Color(value, value, value, 0.0)


## Línea: {"image": RGBA8 (color de la línea y su alfa), "uv": UV de 0 a 1}. uvs: (u, fila en metros), de EyeMesh.
static func bake_line(uvs: PackedVector2Array, values: Dictionary, width: int = LINE_WIDTH) -> Dictionary:
	var plan := line_plan(uvs, values, width)
	return {"image": line_image(plan, [line_rows(plan, 0, plan["height"])]), "uv": plan["uv"]}


## F67: bake_line en tres partes, para repartir las filas entre hilos. line_plan: lo que no depende de la fila (UV,
## alto, color y las columnas). line_rows: los bytes de las filas [from, to); solo lee el plan. line_image: junta los
## trozos en orden (dan la misma imagen que de una vez).
static func line_plan(uvs: PackedVector2Array, values: Dictionary, width: int = LINE_WIDTH) -> Dictionary:
	var low := uvs[0]
	var high := uvs[0]
	for p in uvs:
		low = low.min(p)
		high = high.max(p)
	var span := (high - low).max(Vector2(1e-6, 1e-6))
	var height := maxi(4, ceili(span.y / (values["arc_length"] * span.x / width)))
	var out := PackedVector2Array()
	for p in uvs:
		out.append(Vector2((p.x - low.x) / span.x, (high.y - p.y) / span.y))
	var color: Color = values["lower_color"] if values["mode"] == 2 else values["brow_color"] if values["mode"] == 3 \
		else values["line_color"]
	var step := Vector2(span.x / width, span.y / height)
	var columns := []
	for x in width:
		columns.append(_line_column(low.x + (x + 0.5) * step.x, step, values))
	return {"uv": out, "width": width, "height": height, "top": high.y, "step": step, "columns": columns,
		"rgb": PackedByteArray([color.r8, color.g8, color.b8])}


static func line_rows(plan: Dictionary, from: int, to: int) -> PackedByteArray:
	var width: int = plan["width"]
	var top: float = plan["top"]
	var step: Vector2 = plan["step"]
	var columns: Array = plan["columns"]
	var rgb: PackedByteArray = plan["rgb"]
	var data := PackedByteArray()
	data.resize(width * (to - from) * 4)
	for x in width:
		var column: PackedFloat32Array = columns[x]
		for y in range(from, to):
			var i := ((y - from) * width + x) * 4
			data[i] = rgb[0]
			data[i + 1] = rgb[1]
			data[i + 2] = rgb[2]
			data[i + 3] = clampi(roundi(_line_alpha(top - (y + 0.5) * step.y, step.y, column) * 255.0), 0, 255)
	return data


static func line_image(plan: Dictionary, chunks: Array) -> Image:
	var data := PackedByteArray()
	for chunk: PackedByteArray in chunks:
		data.append_array(chunk)
	return Image.create_from_data(plan["width"], plan["height"], false, Image.FORMAT_RGBA8, data)


## Lo que solo depende de u en fragment() de eye_line.gdshader (modos 0 a 3): [banda baja, banda alta, factor] y, en la línea de
## arriba, por cada pestaña [base, largo, lo que se aparta en u (m), medio ancho, aa], y al final la inclinación.
static func _line_column(u: float, step: Vector2, v: Dictionary) -> PackedFloat32Array:
	if v["mode"] == 0:
		var w := _line_width(u, v)
		var out := PackedFloat32Array([-v["inward"] * w, (1.0 - v["inward"]) * w * v["liner_thickness"],  # M4: delineado
			Iris.smooth(v["fade_u"] * 0.3, v["fade_u"], u)])
		var aa := maxf(step.x * v["arc_length"] + step.y * v["lash_tilt"], 0.0000001)
		for i in 3:
			var at: float = v["lash_u"][i]
			out.append_array(PackedFloat32Array([(1.0 - v["inward"]) * _line_width(at, v) * 0.5, v["lash_length"][i],
				(u - at) * v["arc_length"], v["lash_width"] * 0.5, aa]))
		out.append(v["lash_tilt"])
		if v["liner_wing"] > 0.0:  # M42: wing() de eye_line.gdshader (depende de la fila: se acaba en _line_alpha)
			out.append_array(_wing_column(u, step, v))
		return out
	if v["mode"] == 3:  # AC.6c: brow_t, brow_center y brow_w; los extremos, suavizados en u
		var half_len: float = 0.5 * (v["brow_end"] - v["brow_start"]) * v["brow_size"]
		var t: float = (u - 0.5 * (v["brow_start"] + v["brow_end"]) + half_len) / (2.0 * half_len)
		var center: float = v["brow_height"] + v["brow_lift"] + v["brow_arch"] * 4.0 * t * (1.0 - t) \
			+ v["brow_tilt"] * (t - 0.5)
		var half_w: float = 0.5 * v["brow_width"] * v["brow_thickness"] * lerpf(v["brow_inner_w"], 1.0, Iris.smooth(0.0, 0.35, t)) \
			* lerpf(1.0, v["brow_outer_w"], Iris.smooth(0.55, 1.0, t))
		return PackedFloat32Array([center - half_w, center + half_w, _band(t, 0.0, 1.0, step.x / (2.0 * half_len))])
	if v["mode"] == 2:
		var w := _lower_width(u, v)
		return PackedFloat32Array([-0.5 * w, 0.5 * w * v["liner_lower"], Iris.smooth(v["lower_start"], v["lower_start"] + 0.08, u)])  # M42
	var half_c: float = v["crease_width"] * 0.5
	var span: Vector2 = v["crease_span"]
	return PackedFloat32Array([v["crease_offset"] - half_c, v["crease_offset"] + half_c,
		v["crease_alpha"] * Iris.smooth(span.x - 0.1, span.x, u) * (1.0 - Iris.smooth(span.y, span.y + 0.1, u))])


## Alfa en la fila d (metros) de una columna (_line_column).
static func _line_alpha(d: float, fw: float, column: PackedFloat32Array) -> float:
	var alpha := 0.0 if column[2] == 0.0 else _band(d, column[0], column[1], fw) * column[2]
	if column.size() > 3:  # pestañas: lash() de eye_line.gdshader
		var tilt := column[18]
		for k in 3:
			var at := 3 + 5 * k
			var h := (d - column[at]) / column[at + 1]
			if h < 0.0 or h > 1.0:
				continue
			var along := column[at + 2] - tilt * (d - column[at])
			var half_w := column[at + 3] * (1.0 - h)
			alpha = maxf(alpha, 1.0 - Iris.smooth(half_w - column[at + 4], half_w + column[at + 4], absf(along)))
	if column.size() > 19:  # M42: rabillo, wing() de eye_line.gdshader: [u, largo, centro en la base, corrimiento, aa en u]
		var t := clampf(d / column[20], 0.0, 1.0)
		var center := column[21] - column[22] * t
		var half_w := WING_HALF * (1.0 - t)
		alpha = maxf(alpha, _band(column[19], center - half_w, center + half_w, column[23]) * _band(d, 0.0, column[20], fw))
	return alpha


## M42: lo del rabillo que no depende de la fila (ver _line_alpha).
static func _wing_column(u: float, step: Vector2, v: Dictionary) -> PackedFloat32Array:
	return PackedFloat32Array([u, v["liner_wing"], 1.0 - WING_HALF, v["liner_wing_lift"] * v["liner_wing"] / v["arc_length"],
		maxf(step.x, 0.0000001)])


static func _line_width(u: float, v: Dictionary) -> float:
	var w := lerpf(v["w_inner"], v["w_peak"], Iris.smooth(0.0, v["u_peak"], u))
	w *= 1.0 - (1.0 - v["corner"]) * Iris.smooth(v["u_peak"], 1.0, u)
	return w * (1.0 - Iris.smooth(1.0, v["tail_end"], u))


static func _lower_width(u: float, v: Dictionary) -> float:
	var w: float = v["lower_peak"] * Iris.smooth(v["lower_start"], v["lower_u_peak"], u)
	return w * (1.0 - (1.0 - v["lower_end"]) * Iris.smooth(v["lower_u_peak"], 1.0, u))


static func _band(d: float, low: float, high: float, fw: float) -> float:
	var aa := maxf(fw, 0.0000001)
	return Iris.smooth(low - aa, low + aa, d) * (1.0 - Iris.smooth(high - aa, high + aa, d))
