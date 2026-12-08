"""F68: los generadores escriben «largos» (vía zonas_pack.ficha) igual que los pack.json de hoy.

Uso:  ~/.venvs/gamemolde_assets/bin/python probar_largos_packs.py   (sin Blender ni Godot; lee godot/packs)
Por pieza de los packs claude_*: la ficha sin «largos» pasada por zonas_pack.ficha recupera los mismos «largos», en la
posición 1 (tras «id»); sin «largos» en el pack.json y fuera de la tabla, no sale; y la tabla no tiene ids de más.
Que detecta el fallo: cambiar un valor de LARGOS (p. ej. "pernera" -> "falda") -> «largos distintos».
"""
import copy, json, sys
from pathlib import Path
import largos_prendas, zonas_pack

PACKS = zonas_pack.GODOT / "packs"
failures = 0


def check(ok, msg):
    global failures
    if not ok:
        failures += 1
        print("FALLO:", msg)


seen = set()
for pack_file in sorted(PACKS.glob("claude_*/pack.json")):
    for card in json.loads(pack_file.read_text(encoding="utf-8"))["piezas"]:
        name = pack_file.parent.name + "/" + card["id"]
        want = card.get("largos")
        raw = {k: v for k, v in copy.deepcopy(card).items() if k != "largos"}
        out = zonas_pack.ficha(raw, pack_file.parent, None)
        check(out.get("largos") == want, "largos distintos en %s: %s != %s" % (name, out.get("largos"), want))
        if want is not None:
            seen.add(card["id"])
            check(list(out).index("largos") == 1, "«largos» no va tras «id» en " + name)
extra = set(largos_prendas.LARGOS) - seen
check(not extra, "ids de la tabla sin prenda con largos en los pack.json: %s" % sorted(extra))
print("prendas con largos:", len(seen))
print("RESULTADO:", "FALLO" if failures else "OK")
sys.exit(1 if failures else 0)
