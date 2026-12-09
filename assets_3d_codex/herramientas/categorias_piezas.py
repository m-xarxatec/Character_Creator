"""M17: el campo «categoria» de las fichas de un pack.json (D76): da sus ajustes de tamaño y posición
(godot/addons/creador/categorias.json). Lo llama `zonas_pack.ficha`, como «largos» (F68): pone card["categoria"] justo
después de «ranura» y no toca las piezas que no están en la tabla. Un asset nuevo de una categoría: añadirlo aquí.
"""
CATEGORIAS = {
    "alas_demonio": "alas",
    "colas_kitsune": "cola",
    "cola_tiburon": "cola",
    "tentaculos_espalda": "tentaculos",
    "cuernos_muestra": "cuernos",
    "puas_muestra": "puas",
    "placas_muestra": "placas",
    "cristales_muestra": "cristales",
    "baston": "baston",  # M38: postura de mano (godot/addons/creador/agarres.json «manos»)
    "hacha": "hacha",
    "maza": "maza",
    "escudo_redondo": "escudo",
    "escudo_cometa": "escudo",
    "escudo_rectangular": "escudo",
    "antorcha": "antorcha",  # M39: luz y postura de mano (agarres.json «luces» y «manos»)
    "linterna": "linterna",
    "orbe": "orbe",
}


def poner(card):
    """Pone card["categoria"] (tras «ranura») si la pieza está en la tabla; devuelve la ficha."""
    card.pop("categoria", None)
    if card["id"] in CATEGORIAS:
        items = list(card.items())
        at = [k for k, _ in items].index("ranura") + 1 if "ranura" in card else 1
        items.insert(at, ("categoria", CATEGORIAS[card["id"]]))
        card.clear()
        card.update(items)
    return card
