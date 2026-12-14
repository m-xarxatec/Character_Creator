# SPDX-License-Identifier: GPL-3.0-or-later
"""Paso D23a: cara_sombra.png (R = umbral con luz desde la derecha, G = desde la izquierda; ficha D23 §6).

Uso: (ulimit -v 4000000; timeout 300 blender -b -P pruebas/fase_3/probar_cara_sombra.py 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
Comprueba: 1024 x 1024, B = 0, A = 255; sha256 en el manifiesto y .import «keep»; las constantes del elipsoide iguales a
las de style_normals.gd; el mapa guardado = el que sale del generador ahora; sin saltos (la sombra de la nariz que usa el
mapa, con el angulo creciendo, nunca vuelve a la luz en ningun pixel); R y G simetricos (R de un punto = G de su espejo);
de frente nada en sombra en la cara (peso de cara >= FACE, sin la bolsa de los ojos); de lado (90 grados) el lado lejano en sombra; el triangulo de la nariz presente
(pixeles junto a la nariz con umbral < 0,7 donde el elipsoide aun da luz) y de una sola pieza a 30, 45 y 60 grados.
Rotura: en generar_cara_sombra.shadow_steps, sin no_jumps -> falla «sin saltos».
"""
import hashlib
import json
import os
import re
import struct
import sys
import zlib

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FOLDER = os.path.join(ROOT, "godot", "datos", "humana")
sys.path.insert(0, os.path.join(ROOT, "blender"))
import generar_cara_sombra as g  # noqa: E402

FACE = 0.5  # peso de cara (piel.png A < 0,5) desde el que se mira la cara: en el borde manda la luz de siempre
MAX_MIRROR = 0.01  # PROVISIONAL: error medio |R - G del espejo| en la cara (medido 0,0036)
MIN_FRONT = 0.03  # PROVISIONAL: umbral minimo en la cara (de frente, con borde 0,02, todo con luz; medido 0,067)
MIN_FAR = 0.95  # PROVISIONAL: parte del lado lejano (|x| > FAR_X) en sombra con la luz de lado (medido 1,000)
FAR_X = 0.03  # m
NOSE_REACH = 0.03  # m: «junto a la nariz»
MIN_NOSE = 300  # PROVISIONAL: pixeles junto a la nariz, en el lado lejano, con umbral < 0,7 y elipsoide >= 0,7 (medido 594)
MAX_ISLANDS = 1  # PROVISIONAL: piezas de la sombra de la nariz (sin el elipsoide) a 30, 45 y 60 grados (medido 1)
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
        if data[at + 4:at + 8] == b"IHDR":
            width, height = struct.unpack(">II", data[at + 8:at + 16])
        elif data[at + 4:at + 8] == b"IDAT":
            chunks += data[at + 8:at + 8 + length]
        at += 12 + length
    rows = np.frombuffer(zlib.decompress(chunks), np.uint8).reshape(height, width * 4 + 1)
    return rows[:, 1:].reshape(height, width, 4)


def constants():
    text = open(os.path.join(ROOT, "godot", "addons", "creador", "style_normals.gd"), encoding="utf-8").read()
    depth = float(re.search(r"const FACE_DEPTH := ([\d.]+)", text).group(1))
    temple = float(re.search(r"static var temple_blend := ([\d.]+)", text).group(1))
    bones = tuple(re.findall(r'"(\w+)"', re.search(r"const HEAD_BONES := \[(.*)\]", text).group(1)))
    check("elipsoide = StyleNormals (FACE_DEPTH, temple_blend, HEAD_BONES)",
        (depth, temple, bones) == (g.FACE_DEPTH, g.TEMPLE_BLEND, g.HEAD_BONES), str((depth, temple, bones)))


def islands(mask):
    """Piezas conexas (4 vecinos) de una mascara pequena."""
    big = mask.size
    label = np.where(mask, np.arange(mask.size).reshape(mask.shape), big)
    while True:
        new = label.copy()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            new = np.minimum(new, g.shift(label, dy, dx, big))
        new = np.where(mask, new, big)
        if (new == label).all():
            return len(np.unique(label[mask]))
        label = new


def mirror_error(image, data):
    """R en cada vertice de cara frente a G en el vertice espejo (x -> -x, el mas cercano)."""
    mesh = data["mesh"]
    points, uv = mesh["POSITION"], mesh["TEXCOORD_0"]
    face = np.nonzero(data["face"] > 0.99)[0]
    at = np.clip(np.round(uv[face] * g.gz.SIZE - 0.5).astype(int), 0, g.gz.SIZE - 1)
    mirrored = points[face] * np.array([-1.0, 1.0, 1.0])
    pair = np.array([face[np.argmin(np.linalg.norm(points[face] - m, axis=1))] for m in mirrored])
    near = np.linalg.norm(points[pair] - mirrored, axis=1) < 0.0005
    r = image[at[near, 1], at[near, 0], 0] / 255.0
    pair_at = np.clip(np.round(uv[pair[near]] * g.gz.SIZE - 0.5).astype(int), 0, g.gz.SIZE - 1)
    other = image[pair_at[:, 1], pair_at[:, 0], 1] / 255.0
    return np.abs(r - other), near.mean()


def main():
    image = read_png(os.path.join(FOLDER, g.FILE))
    check("1024 x 1024, B = 0, A = 255", image.shape == (1024, 1024, 4) and (image[..., 2] == 0).all()
        and (image[..., 3] == 255).all())
    manifest = json.load(open(os.path.join(FOLDER, "manifiesto.json"), encoding="utf-8"))["files"]
    sha = hashlib.sha256(open(os.path.join(FOLDER, g.FILE), "rb").read()).hexdigest()
    check("sha256 en el manifiesto", manifest.get(g.FILE, {}).get("sha256") == sha)
    imported = os.path.join(FOLDER, g.FILE + ".import")
    check(".import keep", os.path.exists(imported) and 'importer="keep"' in open(imported).read())
    constants()
    rgba, data = g.build(FOLDER)
    check("el mapa guardado es el del generador", (rgba == image).all(), "pixeles distintos %d" % (rgba != image).any(2).sum())
    position = data["position"]
    local = position @ data["axes"]
    core = (data["weight"] >= FACE) & ~data["in_pocket"]
    for name, side in g.SIDES.items():
        channel = image[..., "RG".index(name)] / 255.0
        raw, valid, box = g.raw_steps(data, side)
        steps = g.shadow_steps(data, side)[0]
        back = lambda s: int((np.diff(s.astype(np.int8), axis=0) < 0).any(0).sum())  # noqa: E731
        print("  MEDIDA %s: pixeles que vuelven a la luz: real %d, simplificada %d, en el mapa %d" % (
            name, back(raw), back(g.simplify(raw, valid)), back(steps)))
        check("sin saltos (%s)" % name, back(steps) == 0)
        print("  MEDIDA %s: umbral minimo en la cara %.3f" % (name, channel[core].min()))
        check("de frente, cara con luz (%s)" % name, channel[core].min() >= MIN_FRONT)
        far = core & (-side * local[..., 0] > FAR_X)
        share = (channel[far] < 0.98).mean()
        print("  MEDIDA %s: lado lejano en sombra de lado %.3f" % (name, share))
        check("de lado, lado lejano en sombra (%s)" % name, share >= MIN_FAR)
        normal = g.ellipsoid_normal(position.reshape(-1, 3), data["center"], data["radii"])
        ellipsoid = g.ellipsoid_threshold(normal, data["axes"], side).reshape(channel.shape)
        beside = core & (np.linalg.norm(position - data["marks"]["nariz"], axis=2) < NOSE_REACH) & \
            (-side * local[..., 0] > 0.0)
        nose = beside & (channel < 0.7) & (ellipsoid >= 0.7)
        size = (position[nose].max(0) - position[nose].min(0)) * 1000 if nose.any() else np.zeros(3)
        print("  MEDIDA %s: triangulo de la nariz %d pixeles, %.0f x %.0f mm (ancho x alto)" % (name, nose.sum(), *size[:2]))
        check("triangulo de la nariz (%s)" % name, nose.sum() >= MIN_NOSE)
        for degrees in (30, 45, 60):
            only = (channel[box] < degrees / 90.0) & (ellipsoid[box] >= degrees / 90.0) & core[box] & valid
            pieces = islands(only)
            print("  MEDIDA %s: a %d grados, sombra de la nariz %d pixeles en %d piezas" % (name, degrees, only.sum(), pieces))
            check("nariz de una pieza a %d grados (%s)" % (degrees, name), pieces <= MAX_ISLANDS)
    error, matched = mirror_error(image, data)
    print("  MEDIDA simetria: error medio %.4f, p95 %.4f, maximo %.3f (vertices con espejo %.2f)" % (
        error.mean(), np.percentile(error, 95), error.max(), matched))
    check("R y G simetricos", error.mean() <= MAX_MIRROR)


main()
print("RESULTADO", "FALLO (%d): %s" % (len(failures), ", ".join(failures)) if failures else "TODO BIEN")
