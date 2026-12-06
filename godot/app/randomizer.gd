extends RefCounted
# Paso PL.5: cuerpo al azar (botón «Aleatorio» de la galería y de «Nuevo personaje»). Desde el paso F6 el cálculo vive en
# el núcleo (random_roll.gd, con candados y atrevimiento); aquí queda la tirada simple, sin candados y a tope.
# Uso: editor.load_values(Randomizer.values(editor.values, species.sliders, rng))

const RandomRoll := preload("../addons/creador/random_roll.gd")
const LOW := RandomRoll.LOW
const HIGH := RandomRoll.HIGH
const KEEP_ZONES := RandomRoll.KEEP_ZONES
const KEEP := RandomRoll.KEEP


static func values(current: Dictionary, sliders: Array, rng: RandomNumberGenerator) -> Dictionary:
	return RandomRoll.values(current, sliders, rng)
