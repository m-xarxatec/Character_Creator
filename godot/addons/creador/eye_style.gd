extends RefCounted
## Paso OV.2 (ruta/pasos/po_piel_y_ojos.md §B.2): estilo de cada ojo (iris, pupila, brillos y humedad), en los uniforms
## de eye_layers.gdshader del blanco y del iris (su next_pass) de ojo_l y ojo_r. Sin interfaz. Los de serie (DEFAULTS)
## dejan el ojo como antes de OV.2. F63: se guarda en el preset ("ojos", con style/apply_style) y así en el .gmolde.
## Uso:
##   EyeStyle.set_value(eyes, "l", "pupil_shape", 1)   # "l", "r" o "" (los dos)
##   var value = EyeStyle.get_value(eyes, "l", "iris_color")
##   EyeStyle.reset(eyes)
##   var both := EyeStyle.style(eyes)       # {"l": {clave: valor…}, "r": {…}} (F63: lo que guarda el preset)
##   EyeStyle.apply_style(eyes, both)       # lo que falte, el de serie

const SIDES := ["l", "r"]
## Números: [mín, máx, paso]. Las listas (CHOICES) y los colores van aparte. M7: el iris, hasta ×1,6 (antes 1,3).
const RANGES := {"iris_size": [0.7, 1.6, 0.01], "iris_mix": [0.0, 1.0, 0.01], "iris_lines": [0.0, 24.0, 1.0],
	"pupil_size": [0.4, 1.8, 0.01], "shine_count": [0.0, 3.0, 1.0], "shine_size": [0.5, 2.0, 0.01], "tear": [0.0, 1.0, 0.01]}
const CHOICES := {"iris_mode": ["Anillo", "Degradado"], "pupil_shape": ["Redonda", "De gato", "Estrella", "Corazón"],
	"shine_style": ["Puntos", "Ventana", "Estrella"]}
const COLORS := ["iris_color", "iris_color2"]
## Los de serie: los del shader (el ojo de antes de OV.2).
const DEFAULTS := {"iris_color": Color(0.55, 0.08, 0.10), "iris_color2": Color(0.95, 0.75, 0.25), "iris_mix": 0.0,
	"iris_mode": 0, "iris_lines": 0.0, "iris_size": 1.0, "pupil_size": 1.0, "pupil_shape": 0, "shine_style": 0,
	"shine_count": 2.0, "shine_size": 1.0, "tear": 0.0}


## Pone un valor en un ojo ("l", "r") o en los dos (""), recortado a su rango. false si la clave no existe.
static func set_value(eyes: Array, side: String, key: String, value: Variant) -> bool:
	if not DEFAULTS.has(key):
		return false
	var cleaned: Variant = clean(key, value)
	for material: ShaderMaterial in _materials(eyes, side):
		material.set_shader_parameter(key, cleaned)
	return true


## El valor de un ojo ("l" o "r"); el de serie si no lo tiene puesto.
static func get_value(eyes: Array, side: String, key: String) -> Variant:
	for material: ShaderMaterial in _materials(eyes, side):
		var value: Variant = material.get_shader_parameter(key)
		return value if value != null else DEFAULTS[key]
	return DEFAULTS.get(key)


## Todos los valores de un ojo.
static func values(eyes: Array, side: String) -> Dictionary:
	var out := {}
	for key: String in DEFAULTS:
		out[key] = get_value(eyes, side, key)
	return out


## Los dos ojos, a los de serie.
static func reset(eyes: Array) -> void:
	for key: String in DEFAULTS:
		set_value(eyes, "", key, DEFAULTS[key])


## F63: los dos ojos, como los guarda el preset.
static func style(eyes: Array) -> Dictionary:
	return {"l": values(eyes, "l"), "r": values(eyes, "r")}


## F63: pone los dos ojos como `both` (lo que dé Preset: completo); la clave o el lado que falte, el de serie.
static func apply_style(eyes: Array, both: Dictionary) -> void:
	for side: String in SIDES:
		var source: Dictionary = both.get(side, {})
		for key: String in DEFAULTS:
			set_value(eyes, side, key, source.get(key, DEFAULTS[key]))


## El valor recortado a su rango (los colores que no son Color y las listas, a lo válido).
static func clean(key: String, value: Variant) -> Variant:
	if COLORS.has(key):
		return value if value is Color else DEFAULTS[key]
	if CHOICES.has(key):
		return clampi(int(value), 0, CHOICES[key].size() - 1)
	var limits: Array = RANGES[key]
	return clampf(snappedf(float(value), limits[2]), limits[0], limits[1])


## El blanco y el iris de los ojos de ese lado ("": los dos).
static func _materials(eyes: Array, side: String) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mesh: MeshInstance3D in eyes:
		var name := String(mesh.name)
		if not name.begins_with("ojo_") or (side != "" and name != "ojo_" + side) or mesh.material_override == null:
			continue
		out.append(mesh.material_override as ShaderMaterial)
		if mesh.material_override.next_pass != null:
			out.append(mesh.material_override.next_pass as ShaderMaterial)
	return out
