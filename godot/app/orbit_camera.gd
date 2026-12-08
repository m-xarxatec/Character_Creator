extends Camera3D
# Paso 4.2: cámara que gira alrededor del maniquí. Arrastrar con el botón izquierdo la gira; la rueda acerca y aleja.
# Giro y zoom también por código (rotate_by, zoom_by) para las pruebas sin ventana.
# Paso P.3: frame(caja, aspecto) encuadra el personaje entero; la cámara llega poco a poco (snap() de golpe). El zoom de
# la rueda es relativo a ese encuadre.
# Paso P.8a: Ctrl + arrastrar desplaza la cámara en el plano de la pantalla (pan, aparte de target: el encuadre no lo
# borra); Inicio la vuelve a centrar.
# Paso IU.9: con instant («Reducir animaciones»), frame() llega de golpe.
# Paso F13: vistas rápidas (look_view, teclas 1-4), zoom hacia el ratón (zoom_toward), doble clic para centrar
# (center_on) y espejo de la vista (mirrored: solo cambia cómo se lee el ratón; la imagen la voltea body_view.gd).
# Paso F38: modo presentación (spinning, tecla P): la cámara gira sola, despacio; arrastrar para girar lo apaga.
# Paso IU.10a: rotated avisa de cada giro (no del zoom ni del desplazamiento): la vista oculta su pista.
# M13: max_distance (el estudio la sube para los teleobjetivos) y, en ortográfica, size = lo que se ve a la distancia
#   del punto mirado (se ve igual de grande que en perspectiva y la rueda sigue acercando).

const MIN_PITCH := -10.0  # grados: un poco por debajo de la cintura, sin darse la vuelta
const MAX_PITCH := 60.0
const MIN_DISTANCE := 1.0  # metros
const MAX_DISTANCE := 8.0
const DEGREES_PER_PIXEL := 0.4
const ZOOM_STEP := 1.1  # cada paso de rueda multiplica o divide la distancia
const FRAME_MARGIN := 1.15  # aire alrededor del personaje
const EASE := 8.0  # rapidez del movimiento hacia el encuadre nuevo (1/s)
const MAX_PAN := 1.5  # metros: lo más lejos que se puede desplazar el punto mirado
const VIEW_PITCH := 5.0  # grados: casi a la altura del personaje, para comparar proporciones
const SPIN_SPEED := 18.0  # grados por segundo: una vuelta cada 20 s (modo presentación)
const VIEW_EASE := 12.0  # rapidez del giro hacia la vista rápida (1/s)
## Paso F13: vista → [yaw, tecla, tecla del teclado numérico]. El personaje mira a +Z: yaw 0 = la cámara de frente.
## «perfil» alterna el lado si ya se está en él.
const VIEWS := {
	"frente": [0.0, KEY_1, KEY_KP_1],
	"tres_cuartos": [45.0, KEY_2, KEY_KP_2],
	"perfil": [90.0, KEY_3, KEY_KP_3],
	"espalda": [180.0, KEY_4, KEY_KP_4],
}

var target := Vector3(0, 1.0, 0)  # a media altura del cuerpo
var yaw := 0.0  # grados; 0 = de frente (el personaje mira a +Z)
var pitch := 10.0
var distance := 3.2
var zoom := 1.0  # 1 = encuadrado; la rueda lo cambia
var fit_distance := 3.2  # la del encuadre que se ve ahora (va hacia goal_distance)
var goal_target := target
var goal_distance := 3.2
var pan := Vector3.ZERO  # paso P.8a: desplazamiento del punto mirado
var instant := false  # paso IU.9: «Reducir animaciones»
var max_distance := MAX_DISTANCE  # M13

var spinning := false:  # paso F38: modo presentación
	set(on):
		if on != spinning:
			spinning = on
			spin_changed.emit(on)
var goal_yaw := NAN  # paso F13: hacia dónde gira la vista rápida (NAN = ninguna en curso)
var goal_pitch := 0.0
var pick_point := Callable()  # paso F13: (posición en la vista) → punto del cuerpo bajo ella, o Vector3.INF
var mirrored := false:  # paso F13: espejo de la vista
	set(on):
		if on != mirrored:
			mirrored = on
			mirror_changed.emit(on)

signal rotated  # paso IU.10a
signal mirror_changed(on: bool)  # paso F13
signal spin_changed(on: bool)  # paso F38


func _ready() -> void:
	fov = 35.0
	_place()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if event.ctrl_pressed:
			pan_by(event.relative)
		else:
			rotate_by(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed:
		_on_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_toward(-1, _body_point(event.position))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_toward(1, _body_point(event.position))
		elif event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			center_on(_body_point(event.position, false))


func _on_key(keycode: Key) -> void:
	if keycode == KEY_HOME:
		recenter()
	elif keycode == KEY_M:
		mirrored = not mirrored
	elif keycode == KEY_P:
		spinning = not spinning
	else:
		for id: String in VIEWS:
			if keycode == VIEWS[id][1] or keycode == VIEWS[id][2]:
				look_view(id)


func _process(delta: float) -> void:
	_ease_view(delta)
	if spinning and is_nan(goal_yaw):
		yaw = fposmod(yaw + SPIN_SPEED * delta, 360.0)
		_place()
	if target.is_equal_approx(goal_target) and is_equal_approx(fit_distance, goal_distance):
		return
	var t := 1.0 - exp(-EASE * delta)
	target = target.lerp(goal_target, t)
	fit_distance = lerpf(fit_distance, goal_distance, t)
	if target.distance_to(goal_target) < 0.0005 and absf(fit_distance - goal_distance) < 0.0005:
		snap()
	else:
		_update_distance()


## Encuadra la caja (el personaje en la pose de ahora). aspect = ancho / alto de la vista.
func frame(box: AABB, aspect: float) -> void:
	var half := tan(deg_to_rad(fov) / 2.0)
	var radius := maxf(box.size.x, box.size.z) / 2.0
	var fit := maxf(box.size.y / 2.0 / half, radius / (half * maxf(aspect, 0.1)))
	goal_target = box.get_center()
	goal_distance = fit * FRAME_MARGIN + radius / 2.0
	if instant:
		snap()


## Llega al encuadre de golpe.
func snap() -> void:
	target = goal_target
	fit_distance = goal_distance
	_update_distance()


func _update_distance() -> void:
	distance = clampf(fit_distance * zoom, MIN_DISTANCE, max_distance)
	_place()


## pixels: lo que se ha arrastrado el ratón (x gira alrededor, y sube o baja).
func rotate_by(pixels: Vector2) -> void:
	spinning = false
	goal_yaw = NAN
	pixels = _screen(pixels)
	yaw = fposmod(yaw - pixels.x * DEGREES_PER_PIXEL, 360.0)
	pitch = clampf(pitch + pixels.y * DEGREES_PER_PIXEL, MIN_PITCH, MAX_PITCH)
	_place()
	rotated.emit()


## pixels: lo que se ha arrastrado el ratón con Ctrl. Lo que hay bajo el ratón lo sigue; la cámara no gira.
func pan_by(pixels: Vector2) -> void:
	pixels = _screen(pixels)
	var height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var meters := 2.0 * distance * tan(deg_to_rad(fov) / 2.0) / height
	pan = (pan + (-pixels.x * basis.x + pixels.y * basis.y) * meters).limit_length(MAX_PAN)
	_place()


## Quita el desplazamiento (tecla Inicio).
func recenter() -> void:
	pan = Vector3.ZERO
	_place()


## steps > 0 aleja, < 0 acerca.
func zoom_by(steps: float) -> void:
	zoom = clampf(zoom * pow(ZOOM_STEP, steps), MIN_DISTANCE / fit_distance, max_distance / fit_distance)
	_update_distance()


## Paso F13: yaw de una vista rápida y, si ya se está en «perfil», el del otro lado.
func view_yaw(id: String) -> float:
	var yaw_of_view: float = VIEWS[id][0]
	if id == "perfil" and absf(angle_difference(deg_to_rad(yaw), deg_to_rad(yaw_of_view))) < deg_to_rad(1.0):
		return 270.0
	return yaw_of_view


## Paso F13: lleva la cámara a una vista rápida (quita el desplazamiento); suave, o de golpe con «Reducir animaciones».
func look_view(id: String) -> void:
	goal_yaw = view_yaw(id)
	goal_pitch = VIEW_PITCH
	pan = Vector3.ZERO
	if instant:
		yaw = goal_yaw
		pitch = goal_pitch
		goal_yaw = NAN
	_place()
	rotated.emit()


func _ease_view(delta: float) -> void:
	if is_nan(goal_yaw):
		return
	var t := 1.0 - exp(-VIEW_EASE * delta)
	var turn := rad_to_deg(angle_difference(deg_to_rad(yaw), deg_to_rad(goal_yaw)))
	yaw = fposmod(yaw + turn * t, 360.0)
	pitch = lerpf(pitch, goal_pitch, t)
	if absf(turn) < 0.1 and absf(pitch - goal_pitch) < 0.1:
		yaw = goal_yaw
		pitch = goal_pitch
		goal_yaw = NAN
	_place()


## Paso F13: zoom hacia un punto del mundo: la cámara se acerca a él en línea recta, así que sigue bajo el cursor.
## point = Vector3.INF: sin punto, es el zoom de siempre hacia el centro.
func zoom_toward(steps: float, point: Vector3) -> void:
	var before := distance
	var was := position
	zoom_by(steps)
	if not point.is_finite() or is_zero_approx(before):
		return
	var moved := point + (was - point) * (distance / before)  # nueva posición de la cámara
	pan = (moved - (was - target - pan).normalized() * distance - target).limit_length(MAX_PAN)
	_place()


## Paso F13: pone el centro de órbita en ese punto del mundo; sin punto (vacío) vuelve a centrar en el personaje.
func center_on(point: Vector3) -> void:
	if point.is_finite():
		pan = (point - target).limit_length(MAX_PAN)
		_place()
	else:
		recenter()


## Punto del cuerpo bajo una posición de la vista (coordenadas de pantalla); si no toca el cuerpo y plane, el del plano
## que pasa por el centro de órbita, de cara a la cámara (el zoom lo usa; el doble clic no). Vector3.INF si no hay.
func _body_point(at: Vector2, plane := true) -> Vector3:
	if mirrored:
		at.x = get_viewport().get_visible_rect().size.x - at.x
	var from := project_ray_origin(at)
	var direction := project_ray_normal(at)
	var hit: Vector3 = pick_point.call(from, direction) if pick_point.is_valid() else Vector3.INF
	if hit.is_finite() or not plane:
		return hit
	var cut: Variant = Plane(-basis.z, target + pan).intersects_ray(from, direction)
	return cut if cut != null else Vector3.INF


## El ratón o los píxeles que se leen en pantalla: con espejo, la izquierda es la derecha.
func _screen(pixels: Vector2) -> Vector2:
	return Vector2(-pixels.x, pixels.y) if mirrored else pixels


func _place() -> void:
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	position = target + pan + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * distance
	look_at(target + pan)
	if projection == PROJECTION_ORTHOGONAL:  # M13
		size = 2.0 * distance * tan(deg_to_rad(fov) / 2.0)
