extends RefCounted
## F14: medidas de las espadas tipo del Taller. Solo valores de la receta (metros y escalas), sin lógica.
## Uso: SwordPresets.params("daga") devuelve los parámetros listos para la receta de espada.

const ORDER := ["daga", "corta", "larga", "mandoble", "hoja_rota"]
## «longitud_m» es el largo de la hoja; el total con mango y pomo es ~1,26 veces mayor.
## Medidas orientativas (no comprobadas con fuente): la daga real mide menos de 0,35 m de hoja, pero el
## mínimo actual de la receta es 0,5 m, y ese es su valor aquí.
const DATA := {
	"daga": {"nombre": "Daga", "parametros": {"longitud_m": 0.5, "ancho_hoja_m": 0.05, "grosor_m": 0.012,
		"escala_punta": 1.3, "escala_guarda": 0.8, "escala_mango": 0.8, "escala_pomo": 0.7}},
	"corta": {"nombre": "Espada corta", "parametros": {"longitud_m": 0.6, "ancho_hoja_m": 0.07, "grosor_m": 0.014,
		"escala_punta": 1.0, "escala_guarda": 0.9, "escala_mango": 0.9, "escala_pomo": 0.9}},
	"larga": {"nombre": "Espada larga", "parametros": {"longitud_m": 0.9, "ancho_hoja_m": 0.09, "grosor_m": 0.018,
		"escala_punta": 1.0, "escala_guarda": 1.1, "escala_mango": 1.0, "escala_pomo": 1.0}},
	"mandoble": {"nombre": "Mandoble", "parametros": {"longitud_m": 1.1, "ancho_hoja_m": 0.11, "grosor_m": 0.024,
		"escala_punta": 1.1, "escala_guarda": 1.4, "escala_mango": 1.2, "escala_pomo": 1.3}},
	## Una larga partida a media hoja, con la punta roma (no es un borde roto de verdad).
	"hoja_rota": {"nombre": "Hoja rota", "parametros": {"longitud_m": 0.55, "ancho_hoja_m": 0.08, "grosor_m": 0.018,
		"escala_punta": 0.5, "escala_guarda": 1.1, "escala_mango": 1.0, "escala_pomo": 1.0}},
}


static func params(id: String) -> Dictionary:
	return DATA[id].parametros.duplicate()


static func label(id: String) -> String:
	return DATA[id].nombre
