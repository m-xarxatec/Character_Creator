extends SceneTree
## Reproduce (o no) el cuelgue de GLTFDocument al leer un glTF con BoneAttachment3D y sin malla.
## Uso: (ulimit -v 4000000; timeout 60 godot --headless --path pruebas/reproducir_cuelgue_gltf -s reproducir.gd [-- con_malla])
## Imprime cada paso; el último «PASO» impreso dice dónde se queda. Sale 124 con timeout si se cuelga.

func _build(with_mesh: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Root"
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	root.add_child(sk)
	sk.add_bone("Hips")
	sk.add_bone("Hand")
	sk.set_bone_parent(1, 0)
	sk.set_bone_rest(1, Transform3D(Basis(), Vector3(0, 1, 0)))
	var att := BoneAttachment3D.new()
	att.name = "Anclaje"
	att.bone_name = "Hand"
	sk.add_child(att)
	var empty := Node3D.new()
	empty.name = "socket"
	att.add_child(empty)
	if with_mesh:
		var mi := MeshInstance3D.new()
		mi.name = "Malla"
		mi.mesh = BoxMesh.new()
		sk.add_child(mi)
	_own(root, root)
	return root

func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_own(c, owner_node)

func _run(with_mesh: bool) -> void:
	var path := "user://cuelgue_%s.gltf" % ("con_malla" if with_mesh else "sin_malla")
	print("PASO 1: construir escena (malla: %s)" % with_mesh)
	var scene := _build(with_mesh)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	print("PASO 2: append_from_scene")
	print("  -> ", error_string(doc.append_from_scene(scene, st)))
	print("PASO 3: write_to_filesystem ", path)
	print("  -> ", error_string(doc.write_to_filesystem(st, path)))
	scene.free()
	var doc2 := GLTFDocument.new()
	var st2 := GLTFState.new()
	print("PASO 4: append_from_file")
	print("  -> ", error_string(doc2.append_from_file(path, st2)))
	print("PASO 5: generate_scene")
	var out := doc2.generate_scene(st2)
	print("  -> ", out)
	if out:
		out.free()
	print("PASO 6: fin sin cuelgue")

func _initialize() -> void:
	_run("con_malla" in OS.get_cmdline_user_args())
	quit()
