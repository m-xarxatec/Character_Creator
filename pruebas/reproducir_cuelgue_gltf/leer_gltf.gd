extends SceneTree
## Lee un glTF dado tras «--» (ruta relativa al proyecto). Uso: godot --headless --path . -s leer_gltf.gd -- nodos_sin_piel.gltf
func _initialize() -> void:
	var p: String = OS.get_cmdline_user_args()[0]
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	print("PASO A: append_from_file ", p, " -> ", error_string(d.append_from_file(ProjectSettings.globalize_path("res://" + p), s)))
	print("PASO B: generate_scene")
	var n := d.generate_scene(s)
	print("  -> ", n)
	print("PASO C: fin sin cuelgue")
	quit()
