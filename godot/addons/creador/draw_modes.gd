extends RefCounted
# M13 (ficha ruta/pasos/M13_foto_estudio.md): modos de dibujo de un personaje horneado (el del estudio), sin interfaz.
# Cada malla guarda su material y su visibilidad; «normal» lo devuelve todo como estaba. Shaders spatial corrientes
# (sin texturas de pantalla): valen con Forward+ y con Mobile. Respetan hide_mask (la piel bajo la ropa no asoma).
# Uso:
#   var modes := DrawModes.new(character, body_mesh)   # body_mesh: la malla del cuerpo (pesos para las cajas)
#   modes.apply("silueta")                             # una clave de MODES; false si no existe
#   modes.set_depth(centro, radio)                     # profundidad: gris medio en el centro, ± radio en metros
#   modes.set_outline_scale(2.0)                       # contorno × escala (foto a 2×); 1 = como en la vista
#   modes.apply("normal")                              # todo como estaba

const BodyMaterial := preload("body_material.gd")
const PieceShader := preload("piece_shader.gd")

const MODES := {"normal": "Normal (estilo)", "silueta": "Silueta", "contorno": "Contorno", "plano": "Color plano",
	"facetado": "Facetado", "cajas": "Maniquí de cajas", "normales": "Normales", "profundidad": "Profundidad",
	"pixel": "Pixel art"}  # M32: el estilo, pixelado por la vista y la foto (StudioPhoto.pixelate); no toca lo exportado
const KEEP_STYLE := ["normal", "pixel"]  # M32: modos que dejan los materiales del estilo
const INK := Color(0.08, 0.08, 0.1)  # silueta y línea del contorno
const BOX_MIN_VERTICES := 12  # un hueso con menos vértices propios no lleva caja
## Huesos con caja; los demás (hombros, dedos, mandíbula, ojos) van a la caja de su antepasado más cercano.
const BOX_BONES := ["Head", "Neck", "UpperChest", "Chest", "Spine", "Hips",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes", "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]

const HEAD := """shader_type spatial;
render_mode %s;
uniform sampler2D hide_mask : hint_default_transparent, filter_nearest, repeat_disable;
vec3 to_linear(vec3 c) {  // el valor que se quiere ver en el PNG (sRGB) → lineal: la salida lo vuelve a pasar a sRGB
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
"""
const BODIES := {
	"silueta": ["unshaded", "uniform vec3 ink : source_color = vec3(0.08, 0.08, 0.1);", "ALBEDO = ink;"],
	"papel": ["unshaded", "", "ALBEDO = vec3(1.0);"],
	"arcilla": ["specular_disabled", "uniform vec3 clay : source_color = vec3(0.72);",
		"""vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));  // normal plana: la de la cara
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ALBEDO = clay;
	ROUGHNESS = 1.0;
	EMISSION = clay * 0.3;  // relleno: la cara sin luz queda gris, no negra"""],
	"normales": ["unshaded", "", "ALBEDO = to_linear(normalize(NORMAL) * 0.5 + 0.5);"],
	"profundidad": ["unshaded", "uniform vec3 center = vec3(0.0, 1.0, 0.0);\nuniform float radius = 1.0;",
		"""float ahead = (VERTEX.z - (VIEW_MATRIX * vec4(center, 1.0)).z) / radius;  // > 0: más cerca que el centro
	ALBEDO = to_linear(vec3(clamp(0.5 + 0.5 * ahead, 0.0, 1.0)));"""],
}
const SHADER_OF := {"silueta": "silueta", "contorno": "papel", "facetado": "arcilla", "normales": "normales",
	"profundidad": "profundidad"}

static var _shaders := {}

var character: Node3D
var body: MeshInstance3D
var skeleton: Skeleton3D
var mode := "normal"
var meshes: Array[MeshInstance3D] = []  # las del personaje (sin las cajas)
var boxes: Array[BoneAttachment3D] = []  # el maniquí, al pedirlo por primera vez
var depth_center := Vector3(0.0, 1.0, 0.0)
var depth_radius := 1.0
var _saved := {}  # malla → {material, visible, next_pass, unlit}
var _outlines: Array[ShaderMaterial] = []  # los contornos del modo «contorno» (para la escala)
var _outline_scale := 1.0


func _init(baked: Node3D, body_mesh: MeshInstance3D) -> void:
	character = baked
	body = body_mesh
	skeleton = baked.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in baked.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mesh)


func apply(new_mode: String) -> bool:
	if not MODES.has(new_mode):
		return false
	_restore()
	mode = new_mode
	if mode in KEEP_STYLE:
		return true
	for mesh: MeshInstance3D in meshes:
		var material := mesh.material_override as ShaderMaterial
		_saved[mesh] = {"material": mesh.material_override, "visible": mesh.visible,
			"next_pass": material.next_pass if material != null else null}
		if mode == "plano":
			_set_plain(mesh)
		elif mode == "cajas":
			mesh.visible = false
		else:
			mesh.material_override = _material_for(mesh, material)
	if mode == "cajas":
		if boxes.is_empty():
			_build_boxes()
		for box: BoneAttachment3D in boxes:
			box.visible = true
	return true


func set_depth(center: Vector3, radius: float) -> void:
	depth_center = center
	depth_radius = maxf(radius, 0.01)
	if mode == "profundidad":
		for mesh: MeshInstance3D in _saved:
			_set_depth_of(mesh.material_override)


## El grosor del contorno (en píxeles de la imagen) × scale: la foto a 2× lo dobla para que se vea igual.
func set_outline_scale(scale: float) -> void:
	for outline: ShaderMaterial in _all_outlines():
		var base := _width(outline)
		outline.set_meta("width_base", base)
		outline.set_shader_parameter("width_px", base * scale)
		if is_equal_approx(scale, 1.0):
			outline.remove_meta("width_base")
	_outline_scale = scale


func _restore() -> void:
	for mesh: MeshInstance3D in _saved:
		var saved: Dictionary = _saved[mesh]
		if saved.has("unlit"):
			BodyMaterial.set_unlit(mesh, saved["unlit"])
		mesh.material_override = saved["material"]
		mesh.visible = saved["visible"]
		if saved["material"] is ShaderMaterial:
			saved["material"].next_pass = saved["next_pass"]
	_saved.clear()
	_outlines.clear()
	for box: BoneAttachment3D in boxes:
		box.visible = false
	mode = "normal"


## Color plano: el material de la malla, sin luces ni contorno (unlit, como las pruebas de color).
func _set_plain(mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material != null and (material.has_meta("outline") or PieceShader.is_piece_shader(material.shader)):
		_saved[mesh]["unlit"] = material.get_shader_parameter("unlit") == true
		BodyMaterial.set_unlit(mesh, true)


func _material_for(mesh: MeshInstance3D, old: ShaderMaterial) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader(SHADER_OF[mode])
	if old != null and old.get_shader_parameter("hide_mask") != null:
		material.set_shader_parameter("hide_mask", old.get_shader_parameter("hide_mask"))
	if mode == "profundidad":
		_set_depth_of(material)
	if mode == "contorno" and old != null and old.has_meta("outline"):
		material.next_pass = _ink_outline(old.get_meta("outline"))
	return material


func _set_depth_of(material: ShaderMaterial) -> void:
	material.set_shader_parameter("center", depth_center)
	material.set_shader_parameter("radius", depth_radius)


## El contorno de la malla (grosor por zona de M9), en tinta y sin teñir.
func _ink_outline(outline: ShaderMaterial) -> ShaderMaterial:
	var copy := ShaderMaterial.new()
	copy.shader = outline.shader
	for uniform: Dictionary in outline.shader.get_shader_uniform_list():
		var value: Variant = outline.get_shader_parameter(uniform["name"])
		if value != null:
			copy.set_shader_parameter(uniform["name"], value)
	copy.set_shader_parameter("outline_tint", 0.0)
	for key: String in ["outline_color", "face_color", "hand_color"]:
		copy.set_shader_parameter(key, INK)
	copy.set_shader_parameter("width_px", _width(outline) * _outline_scale)
	_outlines.append(copy)
	return copy


## El grosor del contorno sin la escala de la foto (el del estilo).
static func _width(outline: ShaderMaterial) -> float:
	var width: Variant = outline.get_meta("width_base", outline.get_shader_parameter("width_px"))
	return width if width != null else RenderingServer.shader_get_parameter_default(outline.shader.get_rid(), "width_px")


## Los contornos de tinta (modo «contorno») y los del estilo de cada malla (meta «outline», se vean o no).
func _all_outlines() -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = _outlines.duplicate()
	for mesh: MeshInstance3D in meshes:
		var material := (_saved[mesh]["material"] if _saved.has(mesh) else mesh.material_override) as ShaderMaterial
		if material != null and material.has_meta("outline"):
			result.append(material.get_meta("outline"))
	return result


## Una caja por hueso de BOX_BONES: la AABB, en el espacio del hueso en reposo, de los vértices del cuerpo que más
## pesan en él (o en un hijo sin caja). Unida al hueso: sigue la pose.
func _build_boxes() -> void:
	var clay := ShaderMaterial.new()
	clay.shader = shader("arcilla")
	var extents := box_extents(body, skeleton)
	for bone: int in extents:
		var attach := BoneAttachment3D.new()
		attach.bone_name = skeleton.get_bone_name(bone)
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var aabb: AABB = extents[bone]
		mesh.size = aabb.size
		box.mesh = mesh
		box.position = aabb.get_center()
		box.material_override = clay
		attach.add_child(box)
		skeleton.add_child(attach)
		boxes.append(attach)


## hueso → AABB (espacio del hueso en reposo) de los vértices de la malla que más pesan en él o en un hijo sin caja.
static func box_extents(mesh: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var skin := mesh.skin
	var owner_of := PackedInt32Array()  # bind → hueso con caja (o -1)
	var bind_of := {}  # hueso con caja → su bind
	for bind in skin.get_bind_count():
		var name := skin.get_bind_name(bind)
		var bone := skeleton.find_bone(name) if name != "" else skin.get_bind_bone(bind)
		if bone >= 0 and skeleton.get_bone_name(bone) in BOX_BONES:
			bind_of[bone] = bind
		while bone >= 0 and not skeleton.get_bone_name(bone) in BOX_BONES:
			bone = skeleton.get_bone_parent(bone)
		owner_of.append(bone)
	var found := {}  # hueso → [AABB, vértices]
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		if bones.is_empty() or vertices.is_empty():
			continue
		var per := bones.size() / vertices.size()
		for v in vertices.size():
			var best := v * per
			for k in range(v * per + 1, v * per + per):
				if weights[k] > weights[best]:
					best = k
			var bone := owner_of[bones[best]]
			if bone < 0 or not bind_of.has(bone):
				continue
			var local := skin.get_bind_pose(bind_of[bone]) * vertices[v]
			if found.has(bone):
				found[bone][0] = (found[bone][0] as AABB).expand(local)
				found[bone][1] += 1
			else:
				found[bone] = [AABB(local, Vector3.ZERO), 1]
	var result := {}
	for bone: int in found:
		if found[bone][1] >= BOX_MIN_VERTICES:
			result[bone] = found[bone][0]
	return result


static func shader(key: String) -> Shader:
	if not _shaders.has(key):
		var parts: Array = BODIES[key]
		var made := Shader.new()
		made.code = HEAD % parts[0] + parts[1] + "\nvoid fragment() {\n\tif (texture(hide_mask, UV).a > 0.5) { discard; }\n\t" \
			+ parts[2] + "\n}\n"
		_shaders[key] = made
	return _shaders[key]
