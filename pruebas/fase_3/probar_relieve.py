# SPDX-License-Identifier: GPL-3.0-or-later
"""Pasos M69a y M69e: relieve.png (R = surco muscular, G = surco natural, B = oscuridad natural) y las zonas de
regiones.png (G = musculo, B = surco).

Uso: (ulimit -v 4000000; timeout 120 blender -b -P pruebas/fase_3/probar_relieve.py 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Lee los mapas ya generados (blender/generar_relieve.py) y comprueba: 1024 x 1024 y A = 255; sha256 en el
manifiesto; cada una de las 8 zonas de musculo con pixeles y relieve; cada uno de los 6 surcos con pixeles marcados; en
el abdomen, a cada lado de la linea media, la mediana de las lineas verticales de UV cruza al menos 3 bandas (los cortes); fuera de
la piel (region 0) R = G = 0.
M69e: B > 0,8 en el centro de la raja (zona de surco 2); B = 0 fuera de los gluteos (zona de musculo 6) y B <= DARK_OUT
fuera de la zona de surco de las nalgas.
Rotura: en generar_relieve.muscle_zones, el corte pecho/abdomen en Chest + 0,10 (como estaba) -> falla «3 cortes».
"""
import hashlib
import json
import os
import struct
import zlib

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FOLDER = os.path.join(ROOT, "godot", "datos", "humana")
STEP = 25
MUSCLES = ["pecho", "abdomen", "espalda", "hombros", "brazos", "gluteos", "muslos", "gemelos"]
FOLDS = ["pecho", "nalgas", "axilas", "ingles", "ombligo", "clavicula"]
MIN_ZONE = 10000  # PROVISIONAL: pixeles de cada zona de musculo (medido el minimo: 30371, hombros)
MIN_RELIEF = 0.05  # PROVISIONAL: fraccion de la zona con R > 0,1 (medido el minimo: 0,14, gemelos)
MIN_FOLD = 100  # PROVISIONAL: pixeles de cada surco con G > 0,5 (medido el minimo: 216, ombligo)
BAND_LEVEL = 0.3  # PROVISIONAL: R desde el que un pixel cuenta como corte
MIN_BANDS = 3
BAND_REACH = (10, 40)  # pixeles a cada lado de la linea media donde se buscan las lineas verticales
MIN_DARK = 200  # PROVISIONAL: pixeles de la raja con B > 0,8 en la zona de las nalgas (medido 522)
DARK_OUT = 0.1  # PROVISIONAL: B maximo fuera de la zona de surco de las nalgas (medido 0,086)
failures = []


def check(name, condition, detail=""):
    print(("  bien  " if condition else "  FALLO ") + name, detail)
    if not condition:
        failures.append(name)


def read_png(path):
    """PNG RGBA de 8 bits sin filtro (como los escribe generar_zonas_piel.write_png)."""
    data = open(path, "rb").read()
    at, chunks = 8, b""
    while at < len(data):
        length = struct.unpack(">I", data[at:at + 4])[0]
        kind = data[at + 4:at + 8]
        if kind == b"IHDR":
            width, height = struct.unpack(">II", data[at + 8:at + 16])
        elif kind == b"IDAT":
            chunks += data[at + 8:at + 8 + length]
        at += 12 + length
    rows = np.frombuffer(zlib.decompress(chunks), np.uint8).reshape(height, width * 4 + 1)
    check("%s sin filtro PNG" % os.path.basename(path), (rows[:, 0] == 0).all())
    return rows[:, 1:].reshape(height, width, 4)


def bands(line):
    on = line > BAND_LEVEL
    return int((on[1:] & ~on[:-1]).sum() + on[0])


def main():
    relief = read_png(os.path.join(FOLDER, "relieve.png"))
    regions = read_png(os.path.join(FOLDER, "regiones.png"))
    check("relieve.png de 1024 x 1024", relief.shape == (1024, 1024, 4), str(relief.shape))
    check("relieve.png: A = 255", (relief[..., 3] == 255).all())
    manifest = json.load(open(os.path.join(FOLDER, "manifiesto.json"), encoding="utf-8"))["files"]
    for name in ("relieve.png", "regiones.png"):
        sha = hashlib.sha256(open(os.path.join(FOLDER, name), "rb").read()).hexdigest()
        check("sha256 de %s en el manifiesto" % name, manifest.get(name, {}).get("sha256") == sha)
    check("regiones.png: G y B, multiplos de 25 en su rango",
        set(np.unique(regions[..., 1])) <= {k * STEP for k in range(len(MUSCLES) + 1)}
        and set(np.unique(regions[..., 2])) <= {k * STEP for k in range(len(FOLDS) + 1)})
    r = relief[..., 0] / 255.0
    g = relief[..., 1] / 255.0
    for k, name in enumerate(MUSCLES, 1):
        zone = regions[..., 1] == k * STEP
        share = (r[zone] > 0.1).mean() if zone.any() else 0.0
        print("  MEDIDA musculo %s: %d pixeles, R > 0,1 en %.2f" % (name, zone.sum(), share))
        check("zona de musculo %s con pixeles y relieve" % name, zone.sum() >= MIN_ZONE and share >= MIN_RELIEF)
    for k, name in enumerate(FOLDS, 1):
        marked = ((regions[..., 2] == k * STEP) & (g > 0.5)).sum()
        print("  MEDIDA surco %s: %d pixeles con G > 0,5" % (name, marked))
        check("surco %s marcado" % name, marked >= MIN_FOLD)
    abs_zone = regions[..., 1] == MUSCLES.index("abdomen") * STEP + STEP
    middle = int(round(np.nonzero(abs_zone)[1].mean()))  # la linea alba: el abdomen es simetrico en las UV
    print("  MEDIDA abdomen: R medio en la columna central %.2f, a 30 pixeles %.2f y %.2f" % tuple(
        r[abs_zone[:, c], c].mean() for c in (middle, middle - 30, middle + 30)))
    for side, sign in (("izquierda", -1), ("derecha", 1)):
        counts = [bands(r[abs_zone[:, middle + sign * d], middle + sign * d]) for d in range(*BAND_REACH)]
        print("  MEDIDA abdomen, %s de la columna %d: bandas por linea vertical %s" % (side, middle, counts))
        check("3 cortes del abdomen (%s)" % side, np.median(counts) >= MIN_BANDS, "mediana %.0f" % np.median(counts))
    outside = regions[..., 0] == 0
    check("fuera de la piel R = G = 0", (relief[..., 0][outside] == 0).all() and (relief[..., 1][outside] == 0).all())
    b = relief[..., 2] / 255.0
    cleft = regions[..., 2] == (FOLDS.index("nalgas") + 1) * STEP
    glutes = regions[..., 1] == (MUSCLES.index("gluteos") + 1) * STEP
    print("  MEDIDA raja: %d pixeles con B > 0,8 en su zona; B max fuera de su zona %.3f; pixeles con B > 0 fuera de los "
        "gluteos %d" % (((b > 0.8) & cleft).sum(), b[~cleft].max(), ((b > 0) & ~glutes).sum()))
    check("M69e: B > 0,8 en el centro de la raja", ((b > 0.8) & cleft).sum() >= MIN_DARK)
    check("M69e: B = 0 fuera de los gluteos y casi 0 fuera de la zona de las nalgas", (b[~glutes] == 0).all() and b[~cleft].max() <= DARK_OUT)


main()
print("RESULTADO", "FALLO (%d): %s" % (len(failures), ", ".join(failures)) if failures else "TODO BIEN")
