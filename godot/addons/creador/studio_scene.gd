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
## M54e (ficha ruta/pasos/M54e_referencia_fondo.md): imagen de referencia detrás del personaje, encajada entera.
##   var error := scene.load_reference("/ruta/dibujo.jpg")   # PNG o JPG; "" si fue bien, si no, el mensaje
##   scene.set_reference_opacity(0.4); scene.set_reference_in_photo(true); scene.clear_reference()
##   var capa := scene.reference_layer(Vector2i(800, 600))   # la imagen encajada, transparente alrededor
## M54f (ficha ruta/pasos/M54f_rejilla_perspectiva.md): rejilla de perspectiva (suelo a cuadros y horizonte).
##   scene.set_grid(true); scene.set_grid_cell(0.5); scene.set_grid_in_photo(false)
##   var y := StudioScene.horizon_y(camera, Vector2i(800, 600))   # px desde arriba; NAN en ortográfica
##   var capa := StudioScene.grid_layer(camera, Vector2i(800, 600), 0.5)   # transparente salvo las líneas

const ImageSource := preload("taller_assets/image_source.gd")  # M54e: límites de entrada del Taller
const ImageMask := preload("taller_assets/image_mask.gd")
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
const REFERENCE_OPACITY := 0.5  # M54e: la de partida
const BEHIND := 0.000001  # M54e: z de recorte casi en el plano lejano (Z invertida): detrás de todo lo que se dibuja
const JPG_SIGNATURE := [0xFF, 0xD8]
const GRID_CELL := 0.5  # M54f: metros por cuadro, el de partida
const MIN_CELL := 0.1
const MAX_CELL := 5.0
const GRID_REACH := 20.0  # M54f: metros del centro hasta el borde de la rejilla, en x y en z
const GRID_COLOR := Color(0.2, 0.5, 0.95, 0.85)
const HORIZON_COLOR := Color(0.95, 0.35, 0.2, 0.95)
const HORIZON_TURN := 0.3  # M54f: radianes a cada lado de la mirada: dos puntos de fuga para trazar el horizonte
const GRID_SHADER := "shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float cell = 0.5;
uniform float reach = 20.0;
uniform vec4 grid_color : source_color;
uniform vec4 horizon_color : source_color;
void vertex() { POSITION = vec4(VERTEX.xy, 0.5, 1.0); }
void fragment() {
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
	vec4 a = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);
	vec4 b = INV_PROJECTION_MATRIX * vec4(ndc, 0.5, 1.0);
	vec3 from = (INV_VIEW_MATRIX * vec4(a.xyz / a.w, 1.0)).xyz;
	vec3 ray = (INV_VIEW_MATRIX * vec4(b.xyz / b.w, 1.0)).xyz - from;
	bool perspective = PROJECTION_MATRIX[3][3] < 0.5;
	float horizon = perspective ? 1.0 - clamp(abs(ray.y) / max(fwidth(ray.y), 1e-7), 0.0, 1.0) : 0.0;
	float t = abs(ray.y) > 1e-7 ? -from.y / ray.y : -1.0;
	vec3 hit = from + ray * max(t, 0.0);
	vec2 g = hit.xz / cell;
	vec2 near_line = abs(fract(g - 0.5) - 0.5) / max(fwidth(g), vec2(1e-5));
	float line = (t > 0.0 && max(abs(hit.x), abs(hit.z)) <= reach) ? 1.0 - clamp(min(near_line.x, near_line.y), 0.0, 1.0) : 0.0;
	if (line <= 0.0 && horizon <= 0.0) { discard; }
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hit, 1.0);
	DEPTH = line > 0.0 ? clip.z / clip.w : %s;
	vec4 c = line > 0.0 ? grid_color : horizon_color;
	ALBEDO = c.rgb;
	ALPHA = c.a * max(line, horizon);
}
" % BEHIND
const REFERENCE_SHADER := "shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear, repeat_disable;
uniform float opacity = 0.5;
uniform float picture_aspect = 1.0;
void vertex() { POSITION = vec4(VERTEX.xy, %s, 1.0); }
void fragment() {
	float view_aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec2 uv = SCREEN_UV - 0.5;
	if (view_aspect > picture_aspect) { uv.x *= view_aspect / picture_aspect; } else { uv.y *= picture_aspect / view_aspect; }
	uv += 0.5;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec4 c = texture(picture, clamp(uv, 0.0, 1.0));
	ALBEDO = c.rgb;
	ALPHA = c.a * opacity * inside;
}
" % BEHIND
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
var reference := {"image": null, "opacity": REFERENCE_OPACITY, "in_photo": false}  # M54e
var reference_node: MeshInstance3D  # M54e: mientras está puesto
var grid := {"on": false, "cell": GRID_CELL, "in_photo": false}  # M54f
var grid_node: MeshInstance3D  # M54f: mientras está puesta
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


## M54e: lee un PNG o JPG (con los límites del Taller) y lo pone de referencia. "" si fue bien; si no, el mensaje.
func load_reference(path: String) -> String:
	if not path.get_extension().to_lower() in ["png", "jpg", "jpeg"]:
		return "Solo se admiten imágenes PNG o JPG."
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "No se pudo abrir el archivo."
	var length := file.get_length()
	if length > ImageSource.MAX_FILE_BYTES:
		return "El archivo pesa %d MB y el máximo es %d MB. Elige una imagen más ligera." % [
			ceili(float(length) / ImageSource.MEGABYTE), ImageSource.MAX_FILE_BYTES / ImageSource.MEGABYTE]
	var bytes := file.get_buffer(length)
	var image := Image.new()
	if bytes.size() >= 2 and bytes[0] == JPG_SIGNATURE[0] and bytes[1] == JPG_SIGNATURE[1]:
		var size := _jpg_size(bytes)
		if size.x <= 0 or size.y <= 0:
			return "El JPG está dañado o no se pudo leer."
		if maxi(size.x, size.y) > ImageMask.MAX_SOURCE_SIDE:
			return "La imagen mide %d × %d px: el máximo es %d px por lado." % [size.x, size.y, ImageMask.MAX_SOURCE_SIDE]
		if image.load_jpg_from_buffer(bytes) != OK or image.is_empty():
			return "El JPG está dañado o no se pudo leer."
	else:
		var problem: String = ImageSource._header_error(bytes)
		if problem != "":
			return "El archivo no es una imagen PNG o JPG válida." if problem == "El archivo no es un PNG válido." else problem
		if image.load_png_from_buffer(bytes) != OK or image.is_empty():
			return "El PNG está dañado o no se pudo leer."
	reference["image"] = image
	if holder != null:
		_put_reference()
	return ""


func set_reference_opacity(value: float) -> void:
	reference["opacity"] = clampf(value, 0.0, 1.0)
	if reference_node != null:
		(reference_node.mesh.material as ShaderMaterial).set_shader_parameter("opacity", reference["opacity"])


## Si sale en la foto (y en las capas). StudioView la oculta mientras dibuja si no.
func set_reference_in_photo(on: bool) -> void:
	reference["in_photo"] = on


func clear_reference() -> void:
	reference["image"] = null
	if reference_node != null:
		reference_node.free()
		reference_node = null


## La referencia encajada entera y centrada en size px (como en la vista), transparente alrededor; sin la opacidad.
func reference_layer(size: Vector2i) -> Image:
	var layer := Image.create_empty(maxi(size.x, 1), maxi(size.y, 1), false, Image.FORMAT_RGBA8)
	var image: Image = reference["image"]
	if image == null:
		return layer
	var factor := minf(float(layer.get_width()) / image.get_width(), float(layer.get_height()) / image.get_height())
	var fitted: Image = image.duplicate()
	fitted.convert(Image.FORMAT_RGBA8)
	fitted.resize(maxi(roundi(image.get_width() * factor), 1), maxi(roundi(image.get_height() * factor), 1),
		Image.INTERPOLATE_LANCZOS)
	layer.blit_rect(fitted, Rect2i(Vector2i.ZERO, fitted.get_size()), (layer.get_size() - fitted.get_size()) / 2)
	return layer


## M54f: pone o quita la rejilla de la vista.
func set_grid(on: bool) -> void:
	grid["on"] = on
	if grid_node != null:
		grid_node.free()
		grid_node = null
	if on and holder != null:
		_put_grid()


## M54f: metros por cuadro, entre MIN_CELL y MAX_CELL.
func set_grid_cell(meters: float) -> void:
	grid["cell"] = clampf(meters, MIN_CELL, MAX_CELL)
	if grid_node != null:
		(grid_node.mesh.material as ShaderMaterial).set_shader_parameter("cell", grid["cell"])


## M54f: si sale en la foto. En las capas va siempre que esté puesta (su capa). StudioView la oculta si no.
func set_grid_in_photo(on: bool) -> void:
	grid["in_photo"] = on


## M54f: px desde arriba de la línea del horizonte en una imagen de size px vista por camera (a la mitad del ancho).
## NAN en ortográfica (no hay punto de fuga: las líneas del suelo salen paralelas) o si la cámara mira en vertical.
static func horizon_y(camera: Camera3D, size: Vector2i) -> float:
	var points := _horizon_points(camera, size)
	if points.is_empty():
		return NAN
	var middle := size.x / 2.0
	var a: Vector2 = points[0]
	var b: Vector2 = points[1]
	return a.y + (b.y - a.y) * (middle - a.x) / (b.x - a.x)


## M54f: la rejilla (cuadros de cell m hasta GRID_REACH, y el horizonte en perspectiva) como la ve camera en size px,
## sobre transparente y sin nada más.
static func grid_layer(camera: Camera3D, size: Vector2i, cell: float) -> Image:
	var layer := Image.create_empty(maxi(size.x, 1), maxi(size.y, 1), false, Image.FORMAT_RGBA8)
	var view := camera.global_transform.affine_inverse()
	var projection := _projection(camera, layer.get_size())
	cell = clampf(cell, MIN_CELL, MAX_CELL)
	var count := floori(GRID_REACH / cell)
	for i in range(-count, count + 1):
		for along_x: bool in [true, false]:
			var a := Vector3(-GRID_REACH, 0.0, i * cell) if along_x else Vector3(i * cell, 0.0, -GRID_REACH)
			var b := Vector3(GRID_REACH, 0.0, i * cell) if along_x else Vector3(i * cell, 0.0, GRID_REACH)
			var ends := _clip_near(view * a, view * b, camera.near)
			if not ends.is_empty():
				_line(layer, _to_pixel(projection, ends[0], layer.get_size()),
					_to_pixel(projection, ends[1], layer.get_size()), GRID_COLOR)
	var points := _horizon_points(camera, layer.get_size())
	if not points.is_empty():
		var a: Vector2 = points[0]
		var b: Vector2 = points[1]
		var slope := (b.y - a.y) / (b.x - a.x)
		_line(layer, Vector2(0.0, a.y - slope * a.x), Vector2(layer.get_width(), a.y + slope * (layer.get_width() - a.x)),
			HORIZON_COLOR)
	return layer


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
	if reference["image"] != null:
		_put_reference()
	if grid["on"]:
		_put_grid()
	_apply_background()
	_apply_effects()


func detach() -> void:
	if holder != null:
		holder.free()
	holder = null
	vignette = null
	reference_node = null
	grid_node = null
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


## M54e: el cuadrado de la referencia (a pantalla completa, detrás de todo: BEHIND), con su imagen y opacidad.
func _put_reference() -> void:
	if reference_node != null:
		reference_node.free()
	var image: Image = reference["image"]
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = REFERENCE_SHADER
	material.set_shader_parameter("picture", ImageTexture.create_from_image(image))
	material.set_shader_parameter("opacity", reference["opacity"])
	material.set_shader_parameter("picture_aspect", float(image.get_width()) / image.get_height())
	material.render_priority = Material.RENDER_PRIORITY_MIN  # lo transparente se dibuja encima
	quad.material = material
	reference_node = MeshInstance3D.new()
	reference_node.name = "referencia"
	reference_node.mesh = quad
	reference_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reference_node.extra_cull_margin = 16384.0  # nunca se descarta por estar fuera de la cámara
	holder.add_child(reference_node)


## M54f: el cuadrado de la rejilla (a pantalla completa; el shader escribe la profundidad del suelo).
func _put_grid() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = GRID_SHADER
	material.set_shader_parameter("cell", grid["cell"])
	material.set_shader_parameter("reach", GRID_REACH)
	material.set_shader_parameter("grid_color", GRID_COLOR)
	material.set_shader_parameter("horizon_color", HORIZON_COLOR)
	quad.material = material
	grid_node = MeshInstance3D.new()
	grid_node.name = "rejilla"
	grid_node.mesh = quad
	grid_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid_node.extra_cull_margin = 16384.0  # nunca se descarta por estar fuera de la cámara
	holder.add_child(grid_node)


## M54f: la proyección de camera para una imagen de size px (como Camera3D.get_camera_projection a ese tamaño).
static func _projection(camera: Camera3D, size: Vector2i) -> Projection:
	var aspect := float(size.x) / maxi(size.y, 1)
	var flip := camera.keep_aspect == Camera3D.KEEP_WIDTH
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return Projection.create_orthogonal_aspect(camera.size, aspect, camera.near, camera.far, flip)
	return Projection.create_perspective(camera.fov, aspect, camera.near, camera.far, flip)


## M54f: px de un punto (w = 1) o una dirección (w = 0) en espacio de cámara.
static func _to_pixel(projection: Projection, point: Vector3, size: Vector2i, w := 1.0) -> Vector2:
	var clip: Vector4 = projection * Vector4(point.x, point.y, point.z, w)
	return Vector2((clip.x / clip.w + 1.0) / 2.0 * size.x, (1.0 - clip.y / clip.w) / 2.0 * size.y)


## M54f: los dos puntos de fuga (px) de direcciones horizontales a HORIZON_TURN de la mirada; vacío si no hay horizonte.
static func _horizon_points(camera: Camera3D, size: Vector2i) -> Array:
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return []
	var look := -camera.global_basis.z
	look.y = 0.0
	if look.length() < 1e-4:
		return []
	var view_basis := camera.global_basis.inverse()
	var projection := _projection(camera, size)
	var points := []
	for turn: float in [-HORIZON_TURN, HORIZON_TURN]:
		var away: Vector3 = view_basis * look.normalized().rotated(Vector3.UP, turn)
		if away.z >= 0.0:
			return []
		points.append(_to_pixel(projection, away, size, 0.0))
	return points if absf(points[1].x - points[0].x) > 1e-3 else []


## M54f: el tramo a-b (espacio de cámara) delante del plano cercano; vacío si queda detrás entero.
static func _clip_near(a: Vector3, b: Vector3, near: float) -> Array:
	var limit := -near
	if a.z > limit and b.z > limit:
		return []
	if a.z > limit:
		a = a.lerp(b, (limit - a.z) / (b.z - a.z))
	elif b.z > limit:
		b = b.lerp(a, (limit - b.z) / (a.z - b.z))
	return [a, b]


## M54f: una línea de 1 px de a a b (px), solo la parte dentro de la imagen.
static func _line(image: Image, a: Vector2, b: Vector2, color: Color) -> void:
	var box := Rect2(Vector2.ZERO, Vector2(image.get_size()) - Vector2.ONE)
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for k in 2:  # Liang-Barsky: recorta a la imagen antes de recorrer
		for side: Array in [[-d[k], a[k] - box.position[k]], [d[k], box.end[k] - a[k]]]:
			var p: float = side[0]
			var q: float = side[1]
			if absf(p) < 1e-9:
				if q < 0.0:
					return
			elif p < 0.0:
				t0 = maxf(t0, q / p)
			else:
				t1 = minf(t1, q / p)
	if t0 > t1:
		return
	var from := a + d * t0
	var to := a + d * t1
	var steps := maxi(ceili(maxf(absf(to.x - from.x), absf(to.y - from.y))), 1)
	for s in steps + 1:
		var at := from.lerp(to, float(s) / steps).round()
		image.set_pixel(int(at.x), int(at.y), color)


## M54e: ancho y alto de un JPG desde su marcador SOF (sin decodificarlo); (-1, -1) si no se encuentra.
static func _jpg_size(bytes: PackedByteArray) -> Vector2i:
	var at := 2
	while at + 9 < bytes.size():
		if bytes[at] != 0xFF:
			return Vector2i(-1, -1)
		var marker := bytes[at + 1]
		if marker == 0xFF or marker == 0x01 or (marker >= 0xD0 and marker <= 0xD8):  # relleno o sin longitud
			at += 1 if marker == 0xFF else 2
			continue
		if marker >= 0xC0 and marker <= 0xCF and not marker in [0xC4, 0xC8, 0xCC]:
			return Vector2i(bytes[at + 7] << 8 | bytes[at + 8], bytes[at + 5] << 8 | bytes[at + 6])
		at += 2 + (bytes[at + 2] << 8 | bytes[at + 3])
	return Vector2i(-1, -1)
