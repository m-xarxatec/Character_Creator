extends SceneTree
# M21: en qué se va la RAM al arrancar el editor. Solo mide (sin límites). Con ventana (sin ella no hay tarjeta).
# rss = la del sistema (/proc/self/status); heap y driver = RSS de [heap] y de /dev/nvidia* (/proc/self/smaps);
# estática = Performance.MEMORY_STATIC; vídeo, texturas y búferes = RENDER_*_MEM_USED.
# Uso: (export DISPLAY=:1; ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s medir_memoria.gd \
#        [-- --solo-programa] 2>&1 | grep MEDIDA)
#   --solo-programa: sin medir antes la especie y los packs por separado (el arranque tal cual).

var root_dir: String
var last_rss := 0.0


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	_report("inicio")
	if not "--solo-programa" in OS.get_cmdline_user_args():
		await _parts()
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(main)
	_report("main.gd añadido")
	for i in 60:
		await process_frame
		if i < 3 or i == 59:
			_report("fotograma %d" % (i + 1))
	quit()


## Especie y packs por separado, antes de abrir el programa.
func _parts() -> void:
	var species = load(root_dir.path_join("godot/addons/creador/species_data.gd")).new()
	species.load_folder(root_dir.path_join("godot/datos/humana"))
	_report("especie (cuerpo.glb y datos)")
	print("MEDIDA cuerpo: %d vértices, %d formas" % [species.mesh.mesh.surface_get_array_len(0),
		species.mesh.mesh.get_blend_shape_count()])
	root.add_child(species.scene)
	for i in 3:
		await process_frame
	_report("especie en el árbol (3 fotogramas)")
	species.scene.free()
	species = null
	for i in 3:
		await process_frame
	_report("especie liberada")
	var packs = load(root_dir.path_join("godot/addons/creador/pack_library.gd")).new()
	packs.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	_report("packs: scan")


func _report(step: String) -> void:
	var rss := _rss()
	var maps := _maps()
	print("MEDIDA %-34s rss %5.0f MB (%+4.0f)  heap %4.0f  driver %4.0f  estática %4.0f MB  objetos %6d" % [
		step, rss, rss - last_rss, maps[0], maps[1], Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6,
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	print("MEDIDA %-34s vídeo %4.0f MB  texturas %4.0f MB  búferes %4.0f MB" % ["",
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6])
	last_rss = rss


## [heap, driver]: RSS en MB de [heap] y de /dev/nvidia* (memoria del driver de la tarjeta).
static func _maps() -> Array[float]:
	var sums: Array[float] = [0.0, 0.0]
	var slot := -1
	var file := FileAccess.open("/proc/self/smaps", FileAccess.READ)
	while file and not file.eof_reached():
		var line := file.get_line()
		if line.begins_with("Rss:"):
			if slot >= 0:
				sums[slot] += line.split(":")[1].strip_edges().to_float() / 1024.0
		elif not line.ends_with(" kB") and line.split(" ", false).size() >= 5:  # cabecera de una zona
			slot = 0 if line.ends_with("[heap]") else (1 if line.contains("/dev/nvidia") else -1)
	return sums


static func _rss() -> float:
	var file := FileAccess.open("/proc/self/status", FileAccess.READ)  # su tamaño es 0: se lee por líneas
	while file and not file.eof_reached():
		var line := file.get_line()
		if line.begins_with("VmRSS:"):
			return line.split(":")[1].strip_edges().to_float() / 1024.0  # kB → MB
	return 0.0
