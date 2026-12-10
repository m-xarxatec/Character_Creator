"""Paso M27c: UV sin solapes en los write_glb (claude_gorra/uv_atlas.py; ficha ruta/pasos/M27c_uv_sin_solapes.md).
- Cada pieza con UV de los packs claude_*: MEDIDA antes (sus UV, módulo 1, como PatternBake) y después (uv_atlas.atlas
  con su malla) del solape (% de píxeles pintados por dos triángulos o más; sin contar triángulos repetidos en el mismo
  sitio), de las costuras (triángulos que PatternBake no pinta) y de los vértices.
- Cada uno de los 9 write_glb con dos tubos de doble pared (forro y cara de fuera, como dos zapatos), en una carpeta
  temporal: sin solapes ni costuras, y cada vértice repetido con los huesos, pesos, color y formas de su posición.
- generar_bikini.write con own=() (tr.write_glb y mapa.write_map): el .mapa tiene los vértices del .glb.
No escribe nada fuera de la carpeta temporal.
Uso:  ~/.venvs/gamemolde_assets/bin/python herramientas/probar_uv_atlas.py 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA'
Tarda ~2,5 min. Que detecta el fallo: en uv_atlas._charts, que la isla no mire si se pisa («if False:» en vez de
«if cells & used:») -> falla «packs: solape»; en mapa.py, sin repetir los vértices («if False:» en vez de «if src is
not None:») -> falla «el .mapa tiene los vértices del .glb».
"""
import glob, struct, sys, tempfile
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MODULES = [("claude_orejas", "generar_orejas"), ("claude_tentaculos", "generar_tentaculos"),
           ("claude_sudadera", "generar_sudadera"), ("claude_gorra", "generar_gorra"), ("claude_falda", "generar_falda"),
           ("claude_casco", "generar_casco"), ("claude_traje", "generar_traje"), ("claude_vestido", "generar_vestido"),
           ("claude_coraza", "generar_coraza"), ("claude_bikini", "generar_bikini")]
for d, _ in MODULES:
    sys.path.insert(0, str(HERE.parent / d))
import glb
import uv_atlas

RES = 512             # píxeles de lado para medir el solape
STRETCH = 10.0        # como PatternBake.STRETCH: más estirado que 10 veces la mediana = costura
MAX_OVERLAP = 0.2     # PROVISIONAL (M27c): % de píxeles con solape después (medido: máx. 0,09 %, mascara_gas)
fails = 0


def check(ok, what):
    global fails
    print(("  bien  " if ok else "  FALLO ") + what)
    fails += 0 if ok else 1


def _hits(t):
    """Píxeles (índice plano) cuyo centro está dentro de cada triángulo t (n, 3, 2), en píxeles."""
    lo = np.floor(t.min(1)).astype(np.int64)
    span = int(np.ceil(t.max(1) - lo).max()) + 1
    oy, ox = np.mgrid[0:span, 0:span]
    out = []
    step = max(1, 2_000_000 // span ** 2)
    for c in range(0, len(t), step):
        a, b, e, l = t[c:c + step, 0], t[c:c + step, 1], t[c:c + step, 2], lo[c:c + step]
        x =l[:, 0, None, None] + ox + 0.5
        y = l[:, 1, None, None] + oy + 0.5
        area = ((b[:, 0] - a[:, 0]) * (e[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (e[:, 0] - a[:, 0]))[:, None, None]
        wa = ((b[:, 0, None, None] - x) * (e[:, 1, None, None] - y) - (b[:, 1, None, None] - y) * (e[:, 0, None, None] - x)) / area
        wb = ((e[:, 0, None, None] - x) * (a[:, 1, None, None] - y) - (e[:, 1, None, None] - y) * (a[:, 0, None, None] - x)) / area
        inside = (wa > 0) & (wb > 0) & (1 - wa - wb > 0)
        out.append((np.floor(y[inside]).astype(np.int64) % RES) * RES + np.floor(x[inside]).astype(np.int64) % RES)
    return np.concatenate(out) if out else np.zeros(0, np.int64)


def overlap(uv, pos, tris):
    """(% de píxeles con solape, costuras). Sin las costuras ni los triángulos repetidos en el mismo sitio; UV módulo 1."""
    weld = np.unique(np.round(pos / 1e-6).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    tris = tris[np.sort(np.unique(np.sort(weld[tris], 1), axis=0, return_index=True)[1])]
    most = np.zeros(len(tris))
    for k in range(3):
        i, j = tris[:, k], tris[:, (k + 1) % 3]
        most = np.maximum(most, np.linalg.norm(uv[i] - uv[j], axis=1) / np.maximum(np.linalg.norm(pos[i] - pos[j], axis=1), 1e-6))  # lados de < 1 µm: redondeo
    seam = most > STRETCH * np.median(most)
    t = uv[tris[~seam]].astype(np.float64) * RES
    t -= np.floor(t.min(1, keepdims=True) / RES) * RES
    area = np.abs((t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 1, 1] - t[:, 0, 1]) * (t[:, 2, 0] - t[:, 0, 0]))
    t = t[area > 1e-12]
    size = np.ceil(t.max(1) - t.min(1)).max(1)
    count = np.zeros(RES * RES, np.int64)
    for low, high in [(0, 4), (4, 16), (16, 64), (64, 1e9)]:
        part = t[(size >= low) & (size < high)]
        if len(part):
            count += np.bincount(_hits(part), minlength=RES * RES)
    return 100.0 * (count > 1).sum() / max((count > 0).sum(), 1), int(seam.sum())


def check_packs():
    worst, growth, olds = 0.0, [], []
    for path in sorted(glob.glob(str(ROOT / "godot/packs/claude_*/*.glb"))):
        d = glb.mesh_data(*glb.read(path), targets=False)
        if "TEXCOORD_0" not in d:
            continue
        pos, tris = d["POSITION"].astype(np.float64), d["indices"].reshape(-1, 3).astype(np.int64)
        before, seams_before = overlap(d["TEXCOORD_0"], pos, tris)
        src, new_tris, uv = uv_atlas.atlas(pos, tris)
        after, seams_after = overlap(uv, pos[src], new_tris)
        name = Path(path).stem
        print("MEDIDA uv %s: solape %.1f %% (%d costuras) -> %.2f %% (%d), vértices %d -> %d (+%.0f %%)" % (
            name, before, seams_before, after, seams_after, len(pos), len(src), 100.0 * (len(src) / len(pos) - 1)))
        ok = after <= MAX_OVERLAP and seams_after == 0 and uv.min() >= 0 and uv.max() <= 1 \
            and np.array_equal(src[new_tris], tris)
        if not ok:
            check(False, "%s: solape %.2f %% <= %.2f, sin costuras, UV en [0, 1] y triángulos en su sitio" % (
                name, after, MAX_OVERLAP))
        worst = max(worst, after)
        olds.append(before)
        growth.append(len(src) / len(pos) - 1)
    print("MEDIDA uv packs: %d piezas, solape antes %.0f %% de media, después máx. %.2f %%; vértices +%.0f %% de media "
          "(máx. +%.0f %%)" % (len(growth), np.mean(olds), worst, 100 * np.mean(growth), 100 * np.max(growth)))
    check(len(growth) > 50 and worst <= MAX_OVERLAP, "packs: solape <= %.2f %% y sin costuras en las %d piezas con UV" % (
        MAX_OVERLAP, len(growth)))


def tubes():
    """Dos tubos de doble pared (fuera y forro a 5 mm, unidos arriba y abajo) en x = ±0,1."""
    pos, tris = [], []
    a = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    for cx in (-0.1, 0.1):
        rings = []
        for r, y in [(0.05, 0.05), (0.05, 0.15), (0.05, 0.25), (0.045, 0.25), (0.045, 0.15), (0.045, 0.05)]:
            rings.append(len(pos) + np.arange(24))
            pos += list(np.stack([cx + r * np.sin(a), np.full(24, y), r * np.cos(a)], 1))
        rings.append(rings[0])
        for r0, r1 in zip(rings[:-1], rings[1:]):
            for i in range(24):
                j = (i + 1) % 24
                tris += [(r0[i], r0[j], r1[j]), (r0[i], r1[j], r1[i])]
    pos, tris = np.array(pos), np.array(tris)
    fn = np.cross(pos[tris[:, 1]] - pos[tris[:, 0]], pos[tris[:, 2]] - pos[tris[:, 0]])
    nrm = np.zeros_like(pos)
    for k in range(3):
        np.add.at(nrm, tris[:, k], fn)
    return pos, nrm / np.linalg.norm(nrm, axis=1, keepdims=True), tris


def check_writers(tmp):
    pos, nrm, tris = tubes()
    shape = {"forma": (pos * 0.01).astype(np.float32)}
    colors = np.stack([(pos[:, 0] > 0), np.zeros(len(pos)), np.zeros(len(pos)), np.ones(len(pos))], 1).astype(np.float32)
    w0 = 0.2 + pos[:, 1]
    weights = np.stack([w0, 1 - w0, np.zeros(len(pos)), np.zeros(len(pos))], 1)
    mods = {m: __import__(m) for _, m in MODULES[:-1]}
    jb = np.tile([mods["generar_sudadera"].JN.index(n) for n in ("Hips", "Spine", "Chest", "Neck")], (len(pos), 1))
    jt = np.tile([mods["generar_traje"].RIG_JN.index(n) for n in ("Hips", "Spine", "Chest", "Neck")], (len(pos), 1))
    old = np.stack([np.arctan2(pos[:, 0], pos[:, 2]) / (2 * np.pi) + 0.5, pos[:, 1]], 1)
    print("MEDIDA uv tubos: solape con las UV de cilindro %.0f %%" % overlap(old, pos, tris)[0])
    for m, call in [
            ("generar_orejas", lambda w, p: w(p, pos, nrm, tris, dict(shape), "t")),
            ("generar_tentaculos", lambda w, p: w(p, pos, nrm, tris, dict(shape), "t")),
            ("generar_sudadera", lambda w, p: w(p, pos, nrm, tris, jb, weights.copy(), dict(shape), "t")),
            ("generar_gorra", lambda w, p: w(p, pos, nrm, tris, dict(shape), "t")),
            ("generar_falda", lambda w, p: w(p, pos, nrm, tris, "t", "Hips", dict(shape))),
            ("generar_casco", lambda w, p: w(p, pos, nrm, tris, dict(shape), "t")),
            ("generar_traje", lambda w, p: w(p, pos, nrm, tris, jt, weights.copy(), dict(shape), "t", colors)),
            ("generar_vestido", lambda w, p: w(p, pos, nrm, tris, jb, weights.copy(), dict(shape), "t", colors)),
            ("generar_coraza", lambda w, p: w(p, pos, nrm, tris, jb, weights.copy(), dict(shape), "t", colors))]:
        path = Path(tmp) / (m + ".glb")
        call(mods[m].write_glb, path)
        d = glb.mesh_data(*glb.read(path))
        p, t, uv = d["POSITION"].astype(np.float64), d["indices"].reshape(-1, 3).astype(np.int64), d["TEXCOORD_0"]
        solape, seams = overlap(uv, p, t)
        check(solape == 0 and seams == 0 and len(p) > len(pos), "%s: solape %.2f %%, %d costuras, %d -> %d vértices" % (
            m, solape, seams, len(pos), len(p)))
        same = all(len(d[k]) == len(p) for k in d if k not in ("indices", "targets")) \
            and np.allclose(d["targets"]["forma"], p * 0.01, atol=1e-6) \
            and np.allclose(np.sort(np.round(p[t], 6).reshape(-1, 9), 0), np.sort(np.round(pos[tris], 6).reshape(-1, 9), 0))
        if "COLOR_0" in d:
            same &= np.array_equal(d["COLOR_0"][:, 0] > 0.5, p[:, 0] > 0)
        if m not in ("generar_orejas", "generar_tentaculos", "generar_gorra", "generar_falda", "generar_casco"):
            same &= np.allclose(d["WEIGHTS_0"][:, 0], 0.2 + p[:, 1], atol=1e-5)
            weld = np.unique(np.round(p / 1e-6).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
            first = np.unique(weld, return_index=True)[1][weld]
            same &= np.array_equal(d["JOINTS_0"], d["JOINTS_0"][first])
        check(bool(same), "%s: triángulos en su sitio; huesos, pesos, color y forma de cada vértice, los de su posición" % m)


def check_map(tmp):
    import generar_bikini as bk
    keep = np.where((bk.P0[:, 1] > 1.1) & (bk.P0[:, 1] < 1.3) & (bk.P0[:, 2] > -0.02))[0]   # delante y costados
    f = bk.F0[np.isin(bk.F0, keep).all(1)]
    keep = np.unique(f)
    f = np.searchsorted(keep, f)
    v = bk.P0[keep] + bk.SKIN_N[keep] * 0.0025
    bk.OUT = Path(tmp)
    bk.write(v, f, np.zeros((len(v), 4)), keep[:, None], np.ones((len(v), 1)), np.full(len(v), 0.0025), "parche", None, ())
    n_glb = len(glb.mesh_data(*glb.read(Path(tmp) / "parche.glb"), targets=False)["POSITION"])
    n_map = struct.unpack_from("<HHI", (Path(tmp) / "parche.mapa").read_bytes(), 4)[2]
    check(n_glb > len(v) and n_map == n_glb, "el .mapa tiene los vértices del .glb (%d piel -> %d .glb, %d .mapa)" % (
        len(v), n_glb, n_map))


check_packs()
with tempfile.TemporaryDirectory() as tmp:
    check_writers(tmp)
    check_map(tmp)
print("RESULTADO: TODO BIEN" if fails == 0 else "RESULTADO: %d FALLOS" % fails)
