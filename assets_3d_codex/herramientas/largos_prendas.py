"""F68: el campo «largos» de las fichas de un pack.json (M15, D75): manga, pernera o falda, los que la prenda admite.

Lo llama `zonas_pack.ficha` (todos los generadores pasan por ahí): pone card["largos"] justo después de «id», como
estaba a mano, y no toca las prendas que no están en la tabla. La tabla es la de los pack.json de hoy.
base y makehuman (blender/exportar_*.py) quedan fuera: sus «largos» siguen a mano.
"""
LARGOS = {
    "bomber_verde": ["manga"],
    "cargo_futurista": ["pernera"],
    "cargo_tactico": ["pernera"],
    "chaqueta_cyber": ["manga"],
    "chaqueta_negra": ["manga"],
    "mallas_franja": ["pernera"],
    "chaqueta_tecno": ["manga"],
    "mallas_tecno": ["pernera"],
    "jersey_rosa": ["manga"],
    "leotardo_mangas": ["manga"],
    "mono_largo": ["manga", "pernera"],
    "sudadera_capucha": ["manga"],
    "traje_futurista": ["manga", "pernera"],
    "traje_plumas": ["manga", "pernera"],
    "mono_rosa": ["pernera"],
    "chaqueta_capucha": ["manga"],
    "vestido_mangas": ["manga", "falda"],
    "vestido_mangas_2": ["manga", "falda"],
    "vestido_mangas_3": ["manga"],
    "vestido_mangas_4": ["manga", "falda"],
}


def poner(card):
    """Pone card["largos"] (en la posición 1, tras «id») si la prenda está en la tabla; devuelve la ficha."""
    card.pop("largos", None)
    if card["id"] in LARGOS:
        items = list(card.items())
        items.insert(1, ("largos", list(LARGOS[card["id"]])))
        card.clear()
        card.update(items)
    return card
