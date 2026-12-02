"""Paso MZ.3: cada pieza de los packs claude_* lleva «zonas», y son justo los códigos que tiene su .glb.

Uso:  ~/.venvs/gamemolde_assets/bin/python probar_zonas_packs.py [carpeta de packs]   (por defecto, godot/packs)
Por pieza: de 1 a 8 zonas, códigos 0/1 sin repetir, los mismos que el COLOR_0 del .glb (sin COLOR_0, solo la 0),
material de materiales.json, nombre y color [r, g, b]; la zona 0, del color de la pieza.
Que detecta el fallo: en zonas_pack.ficha, quitar el filtro de códigos (todas las de ZONES) -> «códigos del .glb».
"""
import json, sys
from pathlib import Path
import zonas_pack

PACKS = Path(sys.argv[1]) if len(sys.argv) > 1 else zonas_pack.GODOT / "packs"
MATERIALS = {m["id"] for m in json.loads((zonas_pack.GODOT / "addons/creador/materiales.json").read_text())["materiales"]}
failures = 0


def check(ok, text):
    global failures
    if not ok:
        failures += 1
        print("  FALLO " + text)
    return ok


pieces = 0
for pack_file in sorted(PACKS.glob("claude_*/pack.json")):
    for card in json.loads(pack_file.read_text(encoding="utf-8"))["piezas"]:
        pieces += 1
        label = "%s/%s" % (pack_file.parent.name, card["id"])
        zones = card.get("zonas")
        if not check(isinstance(zones, list) and 1 <= len(zones) <= 8, label + ": de 1 a 8 zonas"):
            continue
        codes = [tuple(z["codigo"]) for z in zones]
        real = zonas_pack.glb_codes(pack_file.parent / card["archivo"]) or {(0, 0, 0)}
        check(len(set(codes)) == len(codes) and set(codes) == real, "%s: códigos del .glb %s, en «zonas» %s" % (label, sorted(real), codes))
        for z in zones:
            check(z["material"] in MATERIALS, "%s: material %s" % (label, z["material"]))
            check(bool(z["nombre"]) and len(z["color"]) == 3, "%s: nombre y color de %s" % (label, z["codigo"]))
        check(zones[0]["codigo"] == [0, 0, 0] and zones[0]["color"] == card["color"], label + ": la zona 0, primero y con el color de la pieza")
print("MEDIDA %d piezas, %d con más de una zona" % (pieces, sum(
    len(c.get("zonas", [])) > 1 for p in PACKS.glob("claude_*/pack.json") for c in json.loads(p.read_text())["piezas"])))
print("RESULTADO: " + ("TODO BIEN" if failures == 0 else "%d FALLOS" % failures))
sys.exit(1 if failures else 0)
