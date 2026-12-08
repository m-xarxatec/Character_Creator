extends SceneTree
# Paso F67 (ruta/pasos/F67_ojos_en_paralelo.md): las texturas de los ojos y líneas de GlbExporter.compute (en tareas
# repartidas, sin repetir las líneas iguales) son idénticas byte a byte a EyeTexture.bake_eye/bake_line en serie, también
# con una línea distinta en un lado; y compute tarda menos que los ojos en serie. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path godot -s "$PWD/pruebas/godot/probar_ojos_paralelo.gd" < /dev/null 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en EyeTexture.line_image, juntar los trozos al revés -> fallan las líneas; en GlbExporter._twin,
# no comparar los valores -> falla «linea_r» del caso distinto.

const GlbExporter := preload("res://addons/creador/glb_exporter.gd")
const EyeTexture := preload("res://addons/creador/eye_texture.gd")
const MAX_RATIO := 0.6  # PROVISIONAL (F67): compute del estudio frente a los ojos en serie (medido 0,43: 640 de 1480 ms)
## Como probar_estudio: una prenda, un peinado con cadenas y un accesorio.
const WORN := {"base/tights": Color(0.1, 0.6, 0.3), "makehuman/bob02": Color(0.7, 0.3, 0.1),
	"base/cuernos": Color(0.2, 0.3, 0.8)}

var failures := 0


func _initialize() -> void:
	var view: SubViewportContainer = load("res://app/body_view.gd").new()
	root.add_child(view)
	await process_frame
	check("carga la especie", view.error == "", view.error)
	if failures == 0:
		for key: String in WORN:
			view.set_piece(key.get_base_dir(), key.get_file(), true)
			view.set_piece_color(key, WORN[key])
		_check_case(view, false)
		_check_case(view, true)
	view.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Un horneado como el del estudio; con other_line, la línea de arriba derecha con otro color (no es la gemela).
func _check_case(view, other_line: bool) -> void:
	var job: Dictionary = view.start_export()
	job.erase("paint")  # como StudioView._start_job
	job["garment_visible"] = false
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	var eyes: Array = job["eyes"]
	if other_line:
		for entry: Dictionary in eyes:
			if entry["name"] == "linea_r":
				entry["values"] = (entry["values"] as Dictionary).duplicate()
				entry["values"]["line_color"] = Color(0.6, 0.1, 0.5)
	var inputs := eyes.map(func(entry: Dictionary) -> Array: return (entry["arrays"] as Array).duplicate())
	var start := Time.get_ticks_usec()
	GlbExporter.compute(job)
	var parallel_ms := (Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	var serial := []
	for i in eyes.size():
		serial.append(_serial(eyes[i], inputs[i]))
	var serial_ms := (Time.get_ticks_usec() - start) / 1000.0
	var tag := "una línea distinta" if other_line else "de serie"
	for i in eyes.size():
		var entry: Dictionary = eyes[i]
		var image: Image = entry["image"]
		var expected: Image = serial[i]["image"]
		var same: bool = image != null and image.get_size() == expected.get_size() \
			and image.get_format() == expected.get_format() and image.get_data() == expected.get_data() \
			and entry["arrays"][Mesh.ARRAY_TEX_UV] == serial[i]["uv"]
		check("%s (%s): textura y UV iguales que en serie" % [entry["name"], tag], same)
	var images := eyes.map(func(entry: Dictionary) -> Image: return entry["image"])
	check("%s: cada malla con su propia imagen" % tag, images.all(func(image: Image) -> bool:
		return images.count(image) == 1))
	print("  MEDIDA F67 (%s): compute %d ms; ojos y líneas en serie %d ms (%.2f)" % [tag, parallel_ms, serial_ms,
		parallel_ms / serial_ms])
	if not other_line:
		check("compute tarda ≤ %.1f × los ojos en serie" % MAX_RATIO, parallel_ms <= serial_ms * MAX_RATIO,
			"%.2f" % (parallel_ms / serial_ms))
	job["character"].free()


func _serial(entry: Dictionary, arrays: Array) -> Dictionary:
	if not entry["is_eye"]:
		return EyeTexture.bake_line(arrays[Mesh.ARRAY_TEX_UV], entry["values"])
	var heights := PackedFloat32Array()
	for h: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
		heights.append(h.x)
	return EyeTexture.bake_eye(arrays[Mesh.ARRAY_TEX_UV], heights, arrays[Mesh.ARRAY_INDEX], entry["values"])
