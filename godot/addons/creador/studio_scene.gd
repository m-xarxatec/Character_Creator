extends RefCounted
## M53 (ruta/pasos/M53_escena_estudio.md): la escena del estudio, versión básica. Sin interfaz.
## Objetos de apoyo (primitivas de Godot), fondo (transparente, liso o degradado) y efectos de foto (niebla, desenfoque,
## viñeteado). Viven solo en la sesión: no van al .gmolde ni a la exportación.
## Uso:
##   var scene := StudioScene.new()
##   scene.attach(viewport, environment, world_environment)   # nodos bajo «escena_estudio»; guarda lo que cambiará
##   var i := scene.add_prop("cubo")              # índice, o -1 si ya hay MAX_PROPS (claves de SHAPES)
##   scene.set_prop(i, "size", 0.8)               # "size" (m), "color", "position" (Vector3, en el suelo), "turn" (grados)
##   scene.set_background("degradado", Color.SKY_BLUE, Color.WHITE)   # clave de BACKGROUNDS; abajo solo en degradado
##   scene.set_effect("niebla", true); scene.set_focus(3.0)           # claves de EFFECTS; enfoque en metros
##   scene.remove_prop(i); scene.detach()        # detach quita los nodos, devuelve el Environment y guarda los datos

const SHAPES := {"cubo": "Cubo", "cilindro": "Cilindro", "esfera": "Esfera", "suelo": "Suelo"}
const BACKGROUNDS := {"transparente": "Transparente", "liso": "Liso", "degradado": "Degradado"}
const EFFECTS := {"niebla": "Niebla", "desenfoque": "Desenfoque", "vineteado": "Viñeteado"}
const MAX_PROPS := 8  # primitivas sin sombras: coste bajo también en Mobile
const START_SIZE := {"cubo": 0.5, "cilindro": 0.5, "esfera": 0.5, "suelo": 4.0}  # metros
const LIFT := {"cubo": 0.5, "cilindro": 0.5, "esfera": 0.5, "suelo": 0.0}  # × tamaño: así apoyan en el suelo
const PROP_COLOR := Color(0.7, 0.7, 0.72)
const FOG_DENSITY := 0.08  # exponencial: ~21 % de niebla a 3 m (la cámara del estudio)
const FOG_COLOR := Color(0.82, 0.85, 0.9)
const FOCUS_MARGIN := 0.8  # metros nítidos delante y detrás del punto enfocado
const DOF_TRANSITION := 1.5  # metros en los que pasa de nítido a borroso
const DOF_AMOUNT := 0.12
const VIGNETTE := 0.65  # oscuridad máxima en las esquinas (0-1)
const SKY_SHADER := "shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 bottom_color : source_color;
void sky() { COLOR = mix(top_color, bottom_color, SCREEN_UV.y); }
"
const VIGNETTE_SHADER := "shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float strength = 0.65;
void vertex() { POSITION = vec4(VERTEX.xy, 0.5, 1.0); }
void fragment() { ALBEDO = vec3(0.0); ALPHA = strength * smoothstep(0.45, 1.0, length(SCREEN_UV - 0.5) * 1.41421); }
"

var props: Array[Dictionary] = []  # {"shape", "size", "color", "position", "turn"}
var background := {"mode": "transparente", "top": Color(0.55, 0.7, 0.9), "bottom": Color(0.95, 0.93, 0.88)}
var effects := {"niebla": false, "desenfoque": false, "vineteado": false}
var focus := 3.0  # metros de la cámara al punto enfocado
var nodes: Array[MeshInstance3D] = []
var holder: Node3D
var vignette: MeshInstance3D
var attributes: CameraAttributesPractical  # el desenfoque, mientras está puesto
var _viewport: SubViewport
var _environment: Environment
var _world: WorldEnvironment
var _was := {}  # lo que había antes de attach


## Índice del objeto nuevo (junto al personaje, alternando lados), o -1 si ya hay MAX_PROPS.
func add_prop(shape: String) -> int:
	if props.size() >= MAX_PROPS or not SHAPES.has(shape):
		return -1
	var n := props.size()
	var at := Vector3.ZERO if shape == "suelo" else Vector3((0.8 + 0.6 * floorf(n / 2.0)) * (1 if n % 2 == 0 else -1), 0.0, 0.3)
	props.append({"shape": shape, "size": START_SIZE[shape], "color": PROP_COLOR, "position": at, "turn": 0.0})
	if holder != null:
		nodes.append(_make(props[n]))
	return n


func remove_prop(i: int) -> void:
	if i < 0 or i >= props.size():
		return
	props.remove_at(i)
	if i < nodes.size():
		nodes[i].free()
		nodes.remove_at(i)


## key: "size" (metros, > 0), "color", "position" (Vector3, la base en el suelo) o "turn" (grados alrededor de Y).
func set_prop(i: int, key: String, value: Variant) -> void:
	if i < 0 or i >= props.size() or not props[i].has(key) or key == "shape":
		return
	props[i][key] = maxf(value, 0.01) if key == "size" else value
	if i < nodes.size():
		_place(nodes[i], props[i])


## mode: clave de BACKGROUNDS. «liso» usa top; «degradado», top arriba y bottom abajo.
func set_background(mode: String, top: Color, bottom: Color) -> void:
	if not BACKGROUNDS.has(mode):
		return
	background = {"mode": mode, "top": top, "bottom": bottom}
	if _environment != null:
		_apply_background()


func set_effect(effect: String, on: bool) -> void:
	if not effects.has(effect):
		return
	effects[effect] = on
	if _environment != null:
		_apply_effects()


## Metros de la cámara al punto enfocado (el desenfoque deja nítido FOCUS_MARGIN delante y detrás).
func set_focus(meters: float) -> void:
	focus = maxf(meters, 0.1)
	if attributes != null:
		attributes.dof_blur_far_distance = focus + FOCUS_MARGIN
		attributes.dof_blur_near_distance = maxf(focus - FOCUS_MARGIN, 0.05)


func attach(viewport: SubViewport, environment: Environment, world: WorldEnvironment) -> void:
	detach()
	_viewport = viewport
	_environment = environment
	_world = world
	_was = {"transparent": viewport.transparent_bg, "attributes": world.camera_attributes}
	for property: String in ["background_mode", "background_color", "sky", "reflected_light_source", "fog_enabled",
			"fog_mode", "fog_density", "fog_light_color", "fog_sky_affect"]:
		_was[property] = environment.get(property)
	holder = Node3D.new()
	holder.name = "escena_estudio"
	viewport.add_child(holder)
	for entry: Dictionary in props:
		nodes.append(_make(entry))
	_apply_background()
	_apply_effects()


func detach() -> void:
	if holder != null:
		holder.free()
	holder = null
	vignette = null
	nodes.clear()
	if _environment == null:
		return
	for property: String in _was:
		if property not in ["transparent", "attributes"]:
			_environment.set(property, _was[property])
	_viewport.transparent_bg = _was["transparent"]
	_world.camera_attributes = _was["attributes"]
	attributes = null
	_environment = null
	_viewport = null
	_world = null


func _apply_background() -> void:
	var mode: String = background["mode"]
	_viewport.transparent_bg = _was["transparent"] if mode == "transparente" else false
	_environment.sky = _was["sky"]
	_environment.reflected_light_source = _was["reflected_light_source"]
	match mode:
		"transparente":
			_environment.background_mode = _was["background_mode"]
			_environment.background_color = _was["background_color"]
		"liso":
			_environment.background_mode = Environment.BG_COLOR
			_environment.background_color = background["top"]
		"degradado":
			var material := ShaderMaterial.new()
			material.shader = Shader.new()
			material.shader.code = SKY_SHADER
			material.set_shader_parameter("top_color", background["top"])
			material.set_shader_parameter("bottom_color", background["bottom"])
			var sky := Sky.new()
			sky.sky_material = material
			_environment.sky = sky
			_environment.background_mode = Environment.BG_SKY
	if mode != "transparente":  # el fondo no se refleja: el personaje se ve igual con cualquier fondo
		_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED


func _apply_effects() -> void:
	_environment.fog_enabled = effects["niebla"] or _was["fog_enabled"]
	if effects["niebla"]:
		_environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		_environment.fog_density = FOG_DENSITY
		_environment.fog_light_color = FOG_COLOR
		_environment.fog_sky_affect = 0.0  # el fondo se queda como se eligió
	else:
		for property: String in ["fog_mode", "fog_density", "fog_light_color", "fog_sky_affect"]:
			_environment.set(property, _was[property])
	attributes = null
	_world.camera_attributes = _was["attributes"]
	if effects["desenfoque"]:
		attributes = CameraAttributesPractical.new()
		attributes.dof_blur_far_enabled = true
		attributes.dof_blur_near_enabled = true
		attributes.dof_blur_far_transition = DOF_TRANSITION
		attributes.dof_blur_near_transition = DOF_TRANSITION
		attributes.dof_blur_amount = DOF_AMOUNT
		_world.camera_attributes = attributes
		set_focus(focus)
	if effects["vineteado"] != (vignette != null):
		if vignette != null:
			vignette.free()
			vignette = null
		else:
			vignette = _make_vignette()


func _make(entry: Dictionary) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	match entry["shape"]:
		"cubo":
			mesh = BoxMesh.new()
		"cilindro":
			mesh = CylinderMesh.new()
			mesh.top_radius = 0.5
			mesh.bottom_radius = 0.5
			mesh.height = 1.0
		"esfera":
			mesh = SphereMesh.new()
			mesh.radius = 0.5
			mesh.height = 1.0
		_:
			mesh = PlaneMesh.new()
			mesh.size = Vector2.ONE
	var material := StandardMaterial3D.new()
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)
	_place(node, entry)
	return node


func _place(node: MeshInstance3D, entry: Dictionary) -> void:
	var size: float = entry["size"]
	node.scale = Vector3.ONE * size
	node.rotation_degrees = Vector3(0.0, entry["turn"], 0.0)
	node.position = entry["position"] + Vector3.UP * size * LIFT[entry["shape"]]
	(node.mesh.material as StandardMaterial3D).albedo_color = entry["color"]


## Un cuadrado a pantalla completa (el shader pone sus esquinas en las de la pantalla) que oscurece los bordes.
func _make_vignette() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = VIGNETTE_SHADER
	material.set_shader_parameter("strength", VIGNETTE)
	material.render_priority = Material.RENDER_PRIORITY_MAX  # encima de todo lo transparente
	quad.material = material
	var node := MeshInstance3D.new()
	node.name = "vineteado"
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 16384.0  # nunca se descarta por estar fuera de la cámara
	holder.add_child(node)
	return node
