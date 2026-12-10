"""Paso MP.0: escribe el mapa del cuerpo de una pieza (archivo .mapa, versión 1; ruta/pasos/mp_mapa_cuerpo.md §5.1).

Uso (desde un generador):  sha = mapa.write_map(ruta, posiciones, si, pesos, alturas, minimos, 0.0005, 0.0002)
Recibe los índices de la piel soldada (los si de los generadores) y escribe en el mapa los del .glb del cuerpo: la
conversión (_first, la misma soldadura que generar_sudadera.py) va aquí para que no se pueda olvidar. La huella se
calcula con las posiciones del cuerpo leídas de godot/datos/humana/cuerpo.glb.
"""
import hashlib, struct, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parents[1] / "claude_gorra"))
import glb
import uv_atlas  # M27c

ROOT = Path(__file__).resolve().parents[2]
MAGIC, VERSION, MAX_ANCHORS = b"GMMP", 1, 8
_body = glb.mesh_data(*glb.read(ROOT / "godot/datos/humana/cuerpo.glb"), targets=False)["POSITION"].astype(np.float64)
# soldadura por posición, como generar_sudadera.py: _first[i] = primer vértice del .glb del vértice soldado i
_first = np.unique(np.round(_body / 1e-6).astype(np.int64), axis=0, return_index=True)[1]


def write_map(path, piece_pos, skin_ids, w, alturas=None, minimos=None, umbral_previo=0.0, umbral_final=0.0):
    """Escribe el .mapa y devuelve su sha256. piece_pos: (n, 3); skin_ids (piel soldada) y w: (n, k), cada fila de w
    suma 1. Si el .glb de esas posiciones repite vértices (uv_atlas, M27c), el mapa los repite igual."""
    skin_ids, w = np.asarray(skin_ids), np.asarray(w, np.float64)
    src = uv_atlas.split_of(piece_pos)
    if src is not None:
        piece_pos, skin_ids, w = np.asarray(piece_pos)[src], skin_ids[src], w[src]
        alturas, minimos = (None if x is None else np.asarray(x)[src] for x in (alturas, minimos))
    n, k = skin_ids.shape
    assert 1 <= k <= MAX_ANCHORS and w.shape == (n, k) and skin_ids.min() >= 0 and skin_ids.max() < len(_first)
    ids = _first[skin_ids].astype(np.int32)
    assert (w >= 0).all() and np.allclose(w.sum(1), 1, atol=1e-4)
    p = np.asarray(piece_pos, np.float32).astype(np.float64)          # la pieza, como queda en el .glb
    print_d = np.linalg.norm(p - (_body[ids] * w[..., None]).sum(1), axis=1)
    flags = (alturas is not None) | ((minimos is not None) << 1)
    head = MAGIC + struct.pack("<HHIIIffff", VERSION, k, n, len(_body), flags, umbral_previo, umbral_final,
                               print_d.mean(), print_d.max())
    data = head + ids.tobytes() + w.astype("<f4").tobytes()
    for extra in (alturas, minimos):
        if extra is not None:
            data += np.asarray(extra, "<f4").reshape(n).tobytes()
    Path(path).write_bytes(data)
    return hashlib.sha256(data).hexdigest()
