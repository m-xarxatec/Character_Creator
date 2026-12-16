class_name CharacterUpdater
extends RefCounted
## update_character: lo único que cambia el personaje del editor. Aplica siempre, en este orden:
## formas → reajuste del esqueleto → largo y grosor de hueso (D14) → escala de Proporción → pose base → pies al suelo (D14b).
##
## Uso:
##   var updater := CharacterUpdater.new(species)           # justo después de cargar la especie (guarda el reposo original)
##   var rejected := updater.update(values, false)          # values: Forma y Proporción juntos, como en el preset
##   updater.update(values, true)                           # la misma, con la pose T (false = pose A, el reposo)
## Es una función de estado completo: lo que falta en values vale neutro y el resultado no depende de las llamadas
## anteriores (llamarla dos veces seguidas, o venir de otro cuerpo o de la pose T, da lo mismo).
## Devuelve las claves que no aplicó, en una lista: desconocidas o con un valor no válido (NaN, infinito).
## El reajuste pisa la posición y el giro de la pose (no la escala): por eso la pose base va después de él.
## La pose T lee la escala de la pose: por eso la pose base va después de la escala y no depende de la llamada anterior.
## Paso AB.4: las piezas de pieces (BodyPiece.attach) reciben después los pesos de forma y las bind poses del cuerpo.
## Paso 9.7.2: expressions = {nombre VRM: valor} (happy, angry, sad, surprised, blink, blinkLeft, blinkRight), encima de
## la cara; lo que falta vale 0. Las piezas (ojos, cejas) las copian con el resto de formas. Lo no válido va a la lista.
## D14: LimbBones va tras el reajuste (parte de sus reposos y binds recién hechos). D14b: FootGround, al final, apoya el
## punto más bajo del cuerpo en y = 0 como el .glb (mueve la pose de Root; el horneado parte del reposo y no lo ve).

const Proportions := preload("proportions.gd")
const BodyPiece := preload("body_piece.gd")
const ShapeWeights := preload("shape_weights.gd")
const SkeletonRefit := preload("skeleton_refit.gd")
const TPose := preload("t_pose.gd")
const LimbBones := preload("limb_bones.gd")  # D14
const FootGround := preload("foot_ground.gd")  # D14b

var species  # SpeciesData
var base: Dictionary
var pieces: Array[MeshInstance3D] = []  # paso AB.4: piezas que siguen al cuerpo


func _init(loaded_species) -> void:
	species = loaded_species
	base = SkeletonRefit.capture_base(species.skeleton)


func update(values: Dictionary, pose_t: bool, expressions := {}) -> Array[String]:
	var shape_values: Dictionary = ShapeWeights.neutral_values(species.sliders)
	var scale_values: Dictionary = Proportions.neutral_values(species.sliders)
	var rejected: Array[String] = []
	for key: String in values:
		var target: Dictionary = shape_values if shape_values.has(key) else scale_values
		var is_number: bool = typeof(values[key]) == TYPE_FLOAT or typeof(values[key]) == TYPE_INT
		if not is_number or not ShapeWeights.set_value(target, key, values[key], false):
			rejected.append(key)
	var neutrals: Dictionary = ShapeWeights.neutral_values(species.sliders)
	var names := ShapeWeights.shape_names(species.mesh.mesh)
	var faces := ShapeWeights.expression_weights(expressions, names, rejected)  # paso 9.7.2
	var weights: Dictionary = ShapeWeights.weights(shape_values, names, neutrals, faces)
	ShapeWeights.apply(species.mesh, weights)
	SkeletonRefit.apply(species.skeleton, species.mesh.skin, species.joints, weights, base)
	LimbBones.apply(species.skeleton, species.mesh.skin, LimbBones.factors(scale_values, species.sliders))
	Proportions.apply(species.skeleton, Proportions.scales(scale_values, species.sliders))
	if pose_t:
		TPose.apply(species.skeleton)
	FootGround.apply(species.mesh, species.skeleton)
	for piece in pieces:
		BodyPiece.follow(piece, species.mesh)
	return rejected
