extends RefCounted
## Paso M34 (ruta/pasos/M34_vida_en_la_vista.md): vida en la vista del editor. Un parpadeo cada pocos segundos (con azar,
## a veces doble) y micro-movimientos de los ojos. Solo calcula valores: no toca el personaje ni el .glb. Sin interfaz.
## Uso:
##   var life := EyeLife.new()
##   life.step(delta)                       # avanza el tiempo; life.blink (0–1) y life.eye (grados, x = giro, y = alto)
##   EyeLife.apply_blink(mesh, life.blink)  # pone blinkLeft y blinkRight (y sus correcciones «*») en una malla
##   EyeLife.nudge(skeleton, life.eye)      # suma ese giro pequeño a los huesos de los ojos (tras EyeGaze.aim)

const ShapeWeights := preload("shape_weights.gd")
const EyeGaze := preload("eye_gaze.gd")

const BLINK_EVERY := Vector2(2.5, 6.0)  # PROVISIONAL: segundos entre parpadeos (mínimo, máximo)
const BLINK_TIME := 0.18  # PROVISIONAL: segundos que dura cerrar y abrir
const DOUBLE_CHANCE := 0.15  # PROVISIONAL: probabilidad de un segundo parpadeo seguido
const SACCADE_MAX := 1.5  # PROVISIONAL: grados que se aparta el ojo de su sitio, como mucho
const SACCADE_EVERY := Vector2(0.5, 2.0)  # PROVISIONAL: segundos entre micro-movimientos
const SACCADE_SPEED := 120.0  # PROVISIONAL: grados por segundo (son bruscos)
const SIDES := ["blinkLeft", "blinkRight"]

var blink := 0.0  # 0 abierto, 1 cerrado
var eye := Vector2.ZERO  # grados
var _rng := RandomNumberGenerator.new()
var _to_blink := 0.0
var _blink_t := -1.0  # -1 = sin parpadear; si no, segundos desde que empezó
var _to_saccade := 0.0
var _target := Vector2.ZERO


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	_to_blink = _rng.randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	_to_saccade = _rng.randf_range(SACCADE_EVERY.x, SACCADE_EVERY.y)


func step(delta: float) -> void:
	_to_blink -= delta
	if _blink_t < 0.0 and _to_blink <= 0.0:
		_blink_t = 0.0
	if _blink_t >= 0.0:
		_blink_t += delta
		blink = sin(PI * clampf(_blink_t / BLINK_TIME, 0.0, 1.0))
		if _blink_t >= BLINK_TIME:
			_blink_t = -1.0
			blink = 0.0
			_to_blink = 0.05 if _rng.randf() < DOUBLE_CHANCE else _rng.randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	_to_saccade -= delta
	if _to_saccade <= 0.0:
		_to_saccade = _rng.randf_range(SACCADE_EVERY.x, SACCADE_EVERY.y)
		_target = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * SACCADE_MAX
	eye = eye.move_toward(_target, SACCADE_SPEED * delta)


## Todo quieto y abierto (al apagarlo o al cambiar de personaje).
func reset() -> void:
	blink = 0.0
	eye = Vector2.ZERO
	_target = Vector2.ZERO
	_blink_t = -1.0


## Pone el cierre en blinkLeft y blinkRight de la malla, y en sus correcciones (expr_blinkLeft*…, producto de sus partes).
static func apply_blink(mesh: MeshInstance3D, amount: float) -> void:
	var index := {}
	for i in mesh.mesh.get_blend_shape_count():
		index[String(mesh.mesh.get_blend_shape_name(i))] = i
	for side: String in SIDES:
		if index.has(ShapeWeights.EXPRESSION_PREFIX + side):
			mesh.set_blend_shape_value(index[ShapeWeights.EXPRESSION_PREFIX + side], amount)
	for name: String in index:
		var parts := name.split("*")
		if parts.size() < 2 or not SIDES.any(func(s: String) -> bool: return ShapeWeights.EXPRESSION_PREFIX + s in parts):
			continue
		var product := 1.0
		for part in parts:
			product *= mesh.get_blend_shape_value(index[part]) if index.has(part) else 0.0
		mesh.set_blend_shape_value(index[name], product)


## Suma al giro de cada hueso de ojo un giro pequeño (grados: x a un lado, y arriba), en el espacio de su padre.
static func nudge(skeleton: Skeleton3D, degrees: Vector2) -> void:
	var turn := Quaternion(Vector3.UP, deg_to_rad(degrees.x)) * Quaternion(Vector3.RIGHT, deg_to_rad(-degrees.y))
	for bone_name: String in EyeGaze.BONES.values():
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0:
			skeleton.set_bone_pose_rotation(bone, turn * skeleton.get_bone_pose_rotation(bone))
