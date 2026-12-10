extends SceneTree
# M36 (ruta/pasos/M36_zonas_de_dano.md): zonas de daño al exportar (DamageZones, casilla «Zonas de daño»). Sin ventana.
# Apagada: el .glb sale igual que si se quitan las zonas del encendido (solo añaden nodos). Encendida: una forma por
# zona, colgada del hueso de su tabla, con su tipo; dentro, el centro y casi todos los vértices de la zona (cada vértice
# es de la zona de su hueso con más peso, calculado aquí aparte). Con Altura al máximo crecen todas y la cabeza sube.
# Releída con GLTFDocument: AnimatableBody3D con su CollisionShape3D bajo el BoneAttachment3D del hueso, y el JSON con
# OMI_physics_body.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_zonas_dano.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/zonas_dano/ (sin.glb, con.glb, quitadas.glb y alta.glb).
# Que detecta el fallo: en DamageZones._points_by_bone, `weights[k] < weights[best]` (el hueso con menos peso) ->
# «dentro de su forma»; en DamageZones._fit, shape.size = Vector3.ONE * 0.1 en la caja -> «dentro de su forma» (manos y pies).

const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const DamageZones := preload("res://../../godot/addons/creador/damage_zones.gd")
const INSIDE_MIN := 0.75  # PROVISIONAL (M36): fracción mínima de vértices de la zona dentro (medido: peor 76,5 %, cadera)
const EPS := 0.0005  # metros: tolerancia del «dentro» (redondeos de float)
const SHAPES := {"caja": "BoxShape3D", "esfera": "SphereShape3D", "capsula": "CapsuleShape3D"}

var failures := 0
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/zonas_dano").simplify_path()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(out_dir.path_join("quitadas.glb"))  # F83: si no, queda la de otra exportación
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_export(view, false, "sin.glb")
	var normal := _export(view, true, "con.glb")
	check("apagada, igual byte a byte que encendida sin las zonas", _bytes("sin.glb") == _bytes("quitadas.glb")
		and not _bytes("sin.glb").is_empty())
	check("encendida, el .glb cambia", _bytes("con.glb") != _bytes("sin.glb"))
	_check_read_back("con.glb")
	var values: Dictionary = view.values.duplicate()
	values["height"] = 1.0
	view.set_values(values)
	var tall := _export(view, true, "alta.glb")
	_check_growth(normal, tall)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _bytes(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(out_dir.path_join(file))


## Exporta como el diálogo (sin hilo) y escribe el .glb. Con damage, comprueba las zonas, escribe además quitadas.glb
## (sin ellas) la primera vez, y devuelve id → {tamaño, centro} (centro global en reposo).
func _export(view, damage: bool, file: String) -> Dictionary:
	var job: Dictionary = view.start_export(false, false, false, damage)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var arrays: Array = job["arrays"]
	var character := GlbExporter.finish(job)
	var sizes := _check_zones(character, arrays) if damage else {}
	if damage and not FileAccess.file_exists(out_dir.path_join("quitadas.glb")):
		var copy := character.duplicate() as Node3D
		for holder: Node in copy.find_children("zona_*_attachment", "BoneAttachment3D", true, false):
			holder.free()
		check("exportar quitadas.glb", GlbExporter.write(copy, null, out_dir.path_join("quitadas.glb")) == OK)
	check("exportar %s" % file, GlbExporter.write(character, null, out_dir.path_join(file)) == OK)
	return sizes


func _check_zones(character: Node3D, arrays: Array) -> Dictionary:
	var skeleton := character.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var points := _points_by_bone(skeleton, (skeleton.get_child(0) as MeshInstance3D).skin, arrays)
	var holders := character.find_children("zona_*_attachment", "BoneAttachment3D", true, false)
	check("una forma por zona", holders.size() == DamageZones.zones().size(), "%d" % holders.size())
	var out := {}
	for zone: Dictionary in DamageZones.zones():
		var holder := skeleton.find_child("zona_%s_attachment" % zone["id"], false, false) as BoneAttachment3D
		var body := holder.get_node_or_null("zona_" + zone["id"]) as AnimatableBody3D if holder else null
		var node := body.get_node_or_null("zona_%s_forma" % zone["id"]) as CollisionShape3D if body else null
		if node == null or node.shape == null:
			check("zona %s: nodos" % zone["id"], false)
			continue
		check("zona %s: hija de %s, %s" % [zone["id"], zone["bone"], zone["shape"]], holder.bone_name == zone["bone"]
			and node.shape.get_class() == SHAPES[zone["shape"]], "%s %s" % [holder.bone_name, node.shape.get_class()])
		var to_shape := (skeleton.get_bone_global_rest(skeleton.find_bone(zone["bone"])) * node.transform).affine_inverse()
		var zone_points := []
		for name: String in zone["bones"]:
			zone_points.append_array(points.get(skeleton.find_bone(name), []))
		var center := Vector3.ZERO
		var inside := 0
		for p: Vector3 in zone_points:
			center += p / zone_points.size()
			inside += 1 if _inside(node.shape, to_shape * p) else 0
		var fraction := float(inside) / zone_points.size()
		print("  MEDIDA %s: %d vértices, %.1f %% dentro, %s" % [zone["id"], zone_points.size(), 100.0 * fraction,
			_describe(node.shape)])
		check("zona %s: dentro de su forma el centro y ≥ %d %% de sus vértices" % [zone["id"], INSIDE_MIN * 100],
			_inside(node.shape, to_shape * center) and fraction >= INSIDE_MIN, "%.3f" % fraction)
		out[zone["id"]] = {"size": _size(node.shape), "center": to_shape.affine_inverse().origin}
	return out


## Hueso → puntos del esqueleto en reposo de los vértices donde ese hueso tiene más peso (aparte de DamageZones).
func _points_by_bone(skeleton: Skeleton3D, skin: Skin, arrays: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / vertices.size()
	var out := {}
	for v in vertices.size():
		var top := -1.0
		var bind := 0
		for k in per:
			if weights[v * per + k] > top:
				top = weights[v * per + k]
				bind = bones[v * per + k]
		var bone := skin.get_bind_bone(bind)
		if not out.has(bone):
			out[bone] = []
		out[bone].append(skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(bind) * vertices[v])
	return out


func _inside(shape: Shape3D, p: Vector3) -> bool:
	if shape is BoxShape3D:
		var half: Vector3 = (shape as BoxShape3D).size / 2.0 + Vector3.ONE * EPS
		return absf(p.x) <= half.x and absf(p.y) <= half.y and absf(p.z) <= half.z
	if shape is SphereShape3D:
		return p.length() <= (shape as SphereShape3D).radius + EPS
	var capsule := shape as CapsuleShape3D
	var reach := maxf(capsule.height / 2.0 - capsule.radius, 0.0)
	return p.distance_to(Vector3(0.0, clampf(p.y, -reach, reach), 0.0)) <= capsule.radius + EPS


## Un número que crece con la forma: lado mayor de la caja, radio de la esfera o alto de la cápsula.
func _size(shape: Shape3D) -> float:
	if shape is BoxShape3D:
		var size: Vector3 = (shape as BoxShape3D).size
		return maxf(size.x, maxf(size.y, size.z))
	if shape is SphereShape3D:
		return (shape as SphereShape3D).radius
	return (shape as CapsuleShape3D).height


func _describe(shape: Shape3D) -> String:
	if shape is BoxShape3D:
		var size: Vector3 = (shape as BoxShape3D).size
		return "caja %.3f × %.3f × %.3f m" % [size.x, size.y, size.z]
	if shape is SphereShape3D:
		return "esfera r %.3f m" % (shape as SphereShape3D).radius
	return "cápsula r %.3f m, alto %.3f m" % [(shape as CapsuleShape3D).radius, (shape as CapsuleShape3D).height]


func _check_growth(normal: Dictionary, tall: Dictionary) -> void:
	var grown := 0
	for id: String in normal:
		if tall.has(id) and tall[id]["size"] > normal[id]["size"]:
			grown += 1
	print("  MEDIDA Altura 0,5 → 1: cabeza r %.3f → %.3f m, a %.3f → %.3f m del suelo; torso alto %.3f → %.3f m" % [
		normal["cabeza"]["size"], tall["cabeza"]["size"], normal["cabeza"]["center"].y, tall["cabeza"]["center"].y,
		normal["torso"]["size"], tall["torso"]["size"]])
	check("crece con la Altura: todas las formas", grown == normal.size(), "%d de %d" % [grown, normal.size()])
	check("crece con la Altura: la cabeza sube", tall["cabeza"]["center"].y > normal["cabeza"]["center"].y + 0.05)


## Releído con GLTFDocument (lo mismo que hace el importador de Godot): cuerpos con su forma bajo el hueso correcto.
func _check_read_back(file: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	check("releer %s" % file, document.append_from_file(out_dir.path_join(file), state) == OK)
	check("el JSON lleva OMI_physics_body y OMI_physics_shape", "OMI_physics_body" in state.json.get("extensionsUsed", [])
		and "OMI_physics_shape" in state.json.get("extensionsUsed", []))
	var scene := document.generate_scene(state)
	var good := 0
	for zone: Dictionary in DamageZones.zones():
		var body := scene.find_child("zona_" + zone["id"], true, false)
		var holder := body.get_parent() as BoneAttachment3D if body else null
		var shapes := body.find_children("*", "CollisionShape3D", false, false) if body else []
		if body is AnimatableBody3D and holder != null and holder.bone_name == zone["bone"] and shapes.size() == 1 \
				and shapes[0].shape != null and shapes[0].shape.get_class() == SHAPES[zone["shape"]]:
			good += 1
		else:
			print("    %s: %s bajo %s, %d formas" % [zone["id"], body.get_class() if body else "nada",
				holder.bone_name if holder else "-", shapes.size()])
	check("releído: cada zona, cuerpo con su forma bajo su hueso", good == DamageZones.zones().size(),
		"%d de %d" % [good, DamageZones.zones().size()])
	scene.free()
