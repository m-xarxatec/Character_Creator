extends RefCounted
## M52 (ruta/pasos/M52_luces_estudio.md): luces de color del estudio, hasta MAX_LIGHTS, con animación. Sin interfaz.
## Viven solo en la sesión: no van al .gmolde ni a la exportación.
## Uso:
##   var lights := StudioLights.new()
##   lights.attach(viewport)                  # crea las OmniLight3D bajo un nodo «luces_estudio»
##   var i := lights.add()                    # índice de la nueva, o -1 si ya hay MAX_LIGHTS
##   lights.set_color(i, Color.RED); lights.set_mode(i, "orbita")   # una clave de MODES
##   lights.drag(i, camera.basis.x, camera.basis.y, Vector2(30, -10), 0.01)   # arrastre en el plano de la cámara
##   lights.step(seconds)                     # cada frame: posición y energía; mismo tiempo, mismo resultado
##   lights.remove(i); lights.detach()        # detach quita los nodos y guarda los datos (entries)

const MAX_LIGHTS := 4  # Mobile admite 8 omni por malla; sin sombras, el coste es bajo
const MODES := {"ninguna": "Ninguna", "orbita": "Órbita", "parpadeo": "Parpadeo", "pulso": "Pulso"}
const ENERGY := 1.5
const RANGE := 6.0  # metros
const ORBIT_SPEED := 0.8  # radianes por segundo, alrededor del eje vertical del personaje
const FLICKER := 0.35  # fracción, con la onda de las luces de pieza (M39)
const PULSE_SPEED := 2.5  # radianes por segundo
const PULSE_LOW := 0.2  # el pulso va de PULSE_LOW a 1 × ENERGY
const STARTS := [Vector3(1.2, 1.6, 1.2), Vector3(-1.2, 1.6, 1.2), Vector3(0.0, 2.2, -1.2), Vector3(0.0, 0.4, 1.5)]
const COLORS := [Color(1.0, 0.45, 0.3), Color(0.3, 0.6, 1.0), Color(0.5, 1.0, 0.5), Color(1.0, 0.85, 0.3)]

var entries: Array[Dictionary] = []  # {"color", "position", "mode"}
var nodes: Array[OmniLight3D] = []
var holder: Node3D


## Índice de la luz nueva (color y sitio de STARTS/COLORS según el número), o -1 si ya hay MAX_LIGHTS.
func add() -> int:
	if entries.size() >= MAX_LIGHTS:
		return -1
	var n := entries.size()
	entries.append({"color": COLORS[n], "position": STARTS[n], "mode": "ninguna"})
	if holder != null:
		nodes.append(_make(entries[n]))
	return n


func remove(i: int) -> void:
	if i < 0 or i >= entries.size():
		return
	entries.remove_at(i)
	if i < nodes.size():
		nodes[i].free()
		nodes.remove_at(i)


func set_color(i: int, color: Color) -> void:
	entries[i]["color"] = color
	if i < nodes.size():
		nodes[i].light_color = color


func set_mode(i: int, mode: String) -> void:
	if MODES.has(mode):
		entries[i]["mode"] = mode


func move(i: int, position: Vector3) -> void:
	entries[i]["position"] = position
	if i < nodes.size():
		nodes[i].position = position


## Mueve la luz en el plano de la cámara: right y up son sus ejes; pixels, lo arrastrado (y hacia abajo).
func drag(i: int, right: Vector3, up: Vector3, pixels: Vector2, meters_per_pixel: float) -> void:
	move(i, entries[i]["position"] + (right * pixels.x - up * pixels.y) * meters_per_pixel)


## Lo que vale la luz en ese momento: {"position", "energy"}. Determinista.
static func pose_at(entry: Dictionary, seconds: float) -> Dictionary:
	var at: Vector3 = entry["position"]
	var energy := ENERGY
	match entry["mode"]:
		"orbita":
			at = at.rotated(Vector3.UP, seconds * ORBIT_SPEED)
		"parpadeo":
			energy *= 1.0 + FLICKER * (0.6 * sin(seconds * 9.0) + 0.4 * sin(seconds * 23.0 + 1.3))
		"pulso":
			energy *= lerpf(PULSE_LOW, 1.0, 0.5 + 0.5 * sin(seconds * PULSE_SPEED))
	return {"position": at, "energy": energy}


func step(seconds: float) -> void:
	for i in mini(entries.size(), nodes.size()):
		var now := pose_at(entries[i], seconds)
		nodes[i].position = now["position"]
		nodes[i].light_energy = now["energy"]


func attach(parent: Node) -> void:
	detach()
	holder = Node3D.new()
	holder.name = "luces_estudio"
	parent.add_child(holder)
	for entry: Dictionary in entries:
		nodes.append(_make(entry))


func detach() -> void:
	if holder != null:
		holder.free()
	holder = null
	nodes.clear()


func _make(entry: Dictionary) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = entry["color"]
	light.light_energy = ENERGY
	light.omni_range = RANGE
	light.shadow_enabled = false
	light.light_specular = 0.0  # SH.12: luz de acento: no tiñe lo que no alcanza (toon_soft, main_light)
	light.position = entry["position"]
	holder.add_child(light)
	return light
