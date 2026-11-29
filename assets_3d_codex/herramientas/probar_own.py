"""Paso MP.2: generar_bikini.write distingue own=None (sin mapa, todas las formas en el .glb) de own=() (con mapa y sin
formas propias) y de una lista (con mapa y solo esas formas). Escribe una pieza pequeña en una carpeta temporal.
Uso:  ~/.venvs/gamemolde_assets/bin/python herramientas/probar_own.py 2>&1 | grep -E 'FALLO|RESULTADO'
Que detecta el fallo: en write, «if own:» en vez de «if own is not None:» -> falla «own=(): escribe el mapa».
"""
import hashlib, sys, tempfile
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_bikini"))
sys.path.insert(0, str(HERE.parent / "claude_gorra"))
import generar_bikini as bk
import glb

fails = 0


def check(ok, what):
    global fails
    print(("  bien  " if ok else "  FALLO ") + what)
    fails += 0 if ok else 1


def piece():
    """Un parche de la piel del pecho (vértices soldados de delante), 2,5 mm por fuera, con sus propios triángulos."""
    keep = np.where((bk.P0[:, 1] > 1.1) & (bk.P0[:, 1] < 1.3) & (np.abs(bk.P0[:, 0]) < 0.1) & (bk.P0[:, 2] > 0.05))[0]
    keep = keep[: len(keep) - len(keep) % 3]
    v = bk.P0[keep] + bk.SKIN_N[keep] * 0.0025
    f = np.arange(len(keep)).reshape(-1, 3)
    return v, f, np.zeros((len(v), 4)), keep[:, None], np.ones((len(v), 1)), np.full(len(v), 0.0025)


def shapes(path):
    doc, buf = glb.read(path)
    return glb.mesh_data(doc, buf)["targets"]


v, f, zc, si, sw, hgt = piece()
with tempfile.TemporaryDirectory() as tmp:
    for label, own in [("own=None", None), ("own=()", ()), ("own=('gender_incr',)", ("gender_incr",))]:
        out = Path(tmp) / label
        out.mkdir()
        bk.OUT = out
        _, targets, mapa = bk.write(v, f, zc, si, sw, hgt, "parche", None, own)
        got = shapes(out / "parche.glb")
        has_map = (out / "parche.mapa").exists()
        if own is None:
            check(not has_map and len(got) == len(targets) > 0, "%s: sin mapa y todas las formas (%d)" % (label, len(got)))
            check(mapa is None, "%s: write devuelve mapa = None" % label)
        else:
            check(has_map, "%s: escribe el mapa" % label)
            check(mapa is not None and mapa[0] == "parche.mapa"
                  and mapa[1] == hashlib.sha256((out / "parche.mapa").read_bytes()).hexdigest(),
                  "%s: write devuelve (archivo, sha256) del mapa" % label)
            check(sorted(got) == sorted(n for n in own if n in targets), "%s: en el .glb solo %s" % (label, list(own)))
print("RESULTADO: TODO BIEN" if fails == 0 else "RESULTADO: %d FALLOS" % fails)
