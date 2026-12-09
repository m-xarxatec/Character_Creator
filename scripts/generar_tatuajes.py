"""Paso PO.3a (ruta/pasos/PO3_tatuajes.md): genera la biblioteca de tatuajes de serie, diseños propios (CC0).

Uso (desde la raiz del repositorio; solo python3, sin numpy ni Blender):
    python3 scripts/generar_tatuajes.py godot/datos/tatuajes/serie
    python3 scripts/generar_tatuajes.py godot/datos/tatuajes/marcas marcas     # M23: cicatrices, lunares y marcas
Escribe un PNG RGBA de 512 x 512 por diseño (DESIGNS) y biblioteca.json. Mismo codigo, mismos bytes.
Cada diseño es una lista de figuras en un lienzo de -1 a 1 (y hacia arriba): trazos con grosor que cambia (punta
afilada), circulos, poligonos y «borrar» (huecos que dejan ver la piel). RGB: el color «a color»; A: la tinta
(en modo tinta solo cuenta A). Sin diseños reconocibles ni copiados: formas geometricas sencillas.
"""
import json
import math
import os
import struct
import sys
import zlib

SIZE = 512
INK = (0.08, 0.08, 0.10)
RED = (0.80, 0.10, 0.15)
GREEN = (0.16, 0.45, 0.22)
PINK = (0.90, 0.45, 0.62)
YELLOW = (0.95, 0.80, 0.25)
BLUE = (0.10, 0.27, 0.55)
PX = 2.0 / SIZE  # un pixel en unidades del lienzo


class Canvas:
    def __init__(self):
        self.rgb = [0.0] * (SIZE * SIZE * 3)
        self.a = [0.0] * (SIZE * SIZE)
        self.alpha = 1.0  # M23: opacidad de lo que se dibuja (capas suaves que se acumulan)

    def _box(self, x0, y0, x1, y1):
        """Pixeles (columnas, filas) que cubre la caja del lienzo, con un pixel de margen."""
        c0 = max(0, int((x0 + 1.0) / PX) - 1)
        c1 = min(SIZE - 1, int((x1 + 1.0) / PX) + 1)
        r0 = max(0, int((1.0 - y1) / PX) - 1)
        r1 = min(SIZE - 1, int((1.0 - y0) / PX) + 1)
        return c0, c1, r0, r1

    def _put(self, i, cover, color):
        cover *= self.alpha
        if cover <= 0.0:
            return
        if color is None:  # borrar
            self.a[i] *= 1.0 - cover
            return
        old = self.a[i]
        out = cover + old * (1.0 - cover)
        for k in range(3):
            self.rgb[3 * i + k] = (color[k] * cover + self.rgb[3 * i + k] * old * (1.0 - cover)) / out
        self.a[i] = out

    def shape(self, box, distance, color):
        """Rellena donde distance(x, y) < 0 (distancia con signo, en unidades), con borde suave de un pixel."""
        c0, c1, r0, r1 = self._box(*box)
        for row in range(r0, r1 + 1):
            y = 1.0 - (row + 0.5) * PX
            for col in range(c0, c1 + 1):
                x = (col + 0.5) * PX - 1.0
                cover = min(1.0, max(0.0, 0.5 - distance(x, y) / PX))
                self._put(row * SIZE + col, cover, color)

    def stroke(self, a, b, r0, r1, color):
        """Trazo de a a b con radio de r0 a r1."""
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        length2 = dx * dx + dy * dy or 1e-12
        reach = max(r0, r1)

        def distance(x, y):
            h = min(1.0, max(0.0, ((x - ax) * dx + (y - ay) * dy) / length2))
            return math.hypot(x - ax - dx * h, y - ay - dy * h) - (r0 + (r1 - r0) * h)

        box = (min(ax, bx) - reach, min(ay, by) - reach, max(ax, bx) + reach, max(ay, by) + reach)
        self.shape(box, distance, color)

    def path(self, points, r0, r1, color):
        """Trazos seguidos por los puntos, con el radio de r0 (primero) a r1 (ultimo)."""
        n = len(points) - 1
        for i in range(n):
            self.stroke(points[i], points[i + 1], r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n, color)

    def disc(self, center, radius, color):
        cx, cy = center
        self.shape((cx - radius, cy - radius, cx + radius, cy + radius),
                   lambda x, y: math.hypot(x - cx, y - cy) - radius, color)

    def polygon(self, points, color):
        xs = [p[0] for p in points]
        ys = [p[1] for p in points]
        edges = list(zip(points, points[1:] + points[:1]))

        def distance(x, y):
            inside = False
            best = 1e9
            for (ax, ay), (bx, by) in edges:
                if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
                    inside = not inside
                dx, dy = bx - ax, by - ay
                h = min(1.0, max(0.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy or 1e-12)))
                best = min(best, math.hypot(x - ax - dx * h, y - ay - dy * h))
            return -best if inside else best

        self.shape((min(xs), min(ys), max(xs), max(ys)), distance, color)

    def png(self):
        rows = bytearray()
        for row in range(SIZE):
            rows.append(0)
            for col in range(SIZE):
                i = row * SIZE + col
                a = self.a[i]
                rgb = self.rgb[3 * i:3 * i + 3] if a > 0.0 else [0.0, 0.0, 0.0]
                rows.extend(int(round(min(1.0, max(0.0, v)) * 255)) for v in rgb)
                rows.append(int(round(min(1.0, max(0.0, a)) * 255)))

        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

        header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(rows), 9))
                + chunk(b"IEND", b""))


def arc(center, radius, start, end, steps=24):
    """Puntos de un arco (grados, de start a end)."""
    cx, cy = center
    return [(cx + radius * math.cos(math.radians(start + (end - start) * i / steps)),
             cy + radius * math.sin(math.radians(start + (end - start) * i / steps))) for i in range(steps + 1)]


def bezier(p0, p1, p2, p3, steps=24):
    out = []
    for i in range(steps + 1):
        t = i / steps
        u = 1.0 - t
        out.append(tuple(u ** 3 * p0[k] + 3 * u * u * t * p1[k] + 3 * u * t * t * p2[k] + t ** 3 * p3[k] for k in range(2)))
    return out


def ellipse(center, rx, ry, angle, steps=32):
    cx, cy = center
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    return [(cx + rx * math.cos(2 * math.pi * i / steps) * c - ry * math.sin(2 * math.pi * i / steps) * s,
             cy + rx * math.cos(2 * math.pi * i / steps) * s + ry * math.sin(2 * math.pi * i / steps) * c)
            for i in range(steps)]


def mirrored(points):
    return [(-x, y) for x, y in points]


def star(canvas):
    tips = [(0.9 * math.cos(math.radians(90 + 72 * i)), 0.9 * math.sin(math.radians(90 + 72 * i))) for i in range(5)]
    inner = [(0.36 * math.cos(math.radians(126 + 72 * i)), 0.36 * math.sin(math.radians(126 + 72 * i))) for i in range(5)]
    for i in range(5):  # la mitad de cada punta, rellena
        canvas.polygon([(0.0, 0.0), tips[i], inner[i]], INK)
    outline = []
    for i in range(5):
        outline += [tips[i], inner[i]]
    canvas.path(outline + outline[:1], 0.03, 0.03, INK)
    for i in range(5):
        canvas.stroke((0.0, 0.0), tips[i], 0.018, 0.018, INK)
        canvas.stroke((0.0, 0.0), inner[i], 0.018, 0.018, INK)


def heart(canvas):
    points = []
    for i in range(72):
        t = 2 * math.pi * i / 72
        points.append((0.055 * 16 * math.sin(t) ** 3,
                       0.055 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) + 0.08))
    canvas.polygon(points, RED)
    canvas.path(arc((-0.38, 0.36), 0.2, 110, 200, 12), 0.035, 0.01, None)  # brillo: hueco curvo


def anchor(canvas):
    canvas.path(arc((0.0, 0.74), 0.12, 0, 360, 32), 0.045, 0.045, INK)
    canvas.stroke((0.0, 0.62), (0.0, -0.72), 0.06, 0.06, INK)
    canvas.stroke((-0.36, 0.42), (0.36, 0.42), 0.055, 0.055, INK)
    bottom = arc((0.0, -0.12), 0.62, 200, 340, 28)
    canvas.path(bottom, 0.06, 0.06, INK)
    for side in (-1.0, 1.0):
        x, y = bottom[0] if side < 0 else bottom[-1]
        canvas.polygon([(x - 0.13 * side, y - 0.02), (x + 0.07 * side, y + 0.22), (x + 0.11 * side, y - 0.06)], INK)


def rose(canvas):
    stem = bezier((0.02, -0.1), (0.12, -0.4), (-0.12, -0.6), (0.04, -0.92), 20)
    canvas.path(stem, 0.04, 0.025, GREEN)
    for center, angle, flip in (((-0.3, -0.42), 25, -1.0), ((0.3, -0.58), -30, 1.0)):
        canvas.polygon(ellipse(center, 0.22, 0.09, angle), GREEN)
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        canvas.stroke((center[0] - 0.18 * c, center[1] - 0.18 * s), (center[0] + 0.18 * c, center[1] + 0.18 * s),
                      0.012, 0.004, None)
    canvas.polygon(ellipse((0.0, 0.3), 0.5, 0.44, 0, 48), RED)
    spiral = [(0.0 + (0.03 + 0.4 * i / 60) * math.cos(0.42 * i), 0.32 + (0.03 + 0.36 * i / 60) * math.sin(0.42 * i))
              for i in range(61)]
    canvas.path(spiral, 0.012, 0.022, None)
    for start in (200, 330):
        canvas.path(arc((0.0, 0.1), 0.42, start, start + 55, 10), 0.02, 0.008, None)


def tribal(canvas):
    canvas.polygon([(0.0, 0.32), (0.12, 0.0), (0.0, -0.32), (-0.12, 0.0)], INK)
    for side in (-1.0, 1.0):
        main = bezier((0.08, -0.12), (0.5, -0.5), (0.95, 0.0), (0.62, 0.55), 28)
        hook = bezier((0.16, 0.12), (0.4, 0.42), (0.36, 0.72), (0.12, 0.8), 20)
        low = bezier((0.12, -0.3), (0.3, -0.62), (0.62, -0.72), (0.86, -0.5), 20)
        for curve, r0 in ((main, 0.1), (hook, 0.075), (low, 0.06)):
            canvas.path(curve if side > 0 else mirrored(curve), r0, 0.0, INK)


LETTERS = {  # trazos de cada letra en una caja de 0 a 1 (x) y de 0 a 1 (y), con arcos como listas de puntos
    "L": [[(0.0, 1.0), (0.0, 0.0), (0.8, 0.0)]],
    "I": [[(0.4, 1.0), (0.4, 0.0)], [(0.1, 1.0), (0.7, 1.0)], [(0.1, 0.0), (0.7, 0.0)]],
    "B": [[(0.0, 0.0), (0.0, 1.0)], [(0.0, 1.0), (0.45, 1.0)] + arc((0.45, 0.76), 0.24, 90, -90, 10) + [(0.0, 0.52)],
          [(0.0, 0.52), (0.5, 0.52)] + arc((0.5, 0.26), 0.26, 90, -90, 10) + [(0.0, 0.0)]],
    "R": [[(0.0, 0.0), (0.0, 1.0)], [(0.0, 1.0), (0.45, 1.0)] + arc((0.45, 0.74), 0.26, 90, -90, 10) + [(0.0, 0.48)],
          [(0.35, 0.48), (0.8, 0.0)]],
    "E": [[(0.8, 1.0), (0.0, 1.0), (0.0, 0.0), (0.8, 0.0)], [(0.0, 0.5), (0.6, 0.5)]],
}


def letters(canvas):
    word = "LIBRE"
    width, height, gap = 0.26, 0.46, 0.1
    left = -(len(word) * width + (len(word) - 1) * gap) / 2.0
    for n, letter in enumerate(word):
        x0 = left + n * (width + gap)
        for line in LETTERS[letter]:
            canvas.path([(x0 + x * width, -0.12 + y * height) for x, y in line], 0.035, 0.035, INK)
    canvas.path(bezier((-0.85, -0.3), (-0.3, -0.48), (0.3, -0.18), (0.85, -0.36), 24), 0.025, 0.0, INK)


def vine(canvas):
    stem = [(-0.9 + 1.8 * i / 48, 0.16 * math.sin(math.pi * 1.5 * (-0.9 + 1.8 * i / 48))) for i in range(49)]
    canvas.path(stem, 0.03, 0.015, GREEN)
    for i, x in enumerate((-0.7, -0.38, -0.06, 0.26, 0.58)):
        y = 0.16 * math.sin(math.pi * 1.5 * x)
        up = 1.0 if i % 2 == 0 else -1.0
        canvas.polygon(ellipse((x + 0.06, y + 0.13 * up), 0.12, 0.05, 50 * up), GREEN)
    for x in (-0.55, 0.1, 0.75):
        y = 0.16 * math.sin(math.pi * 1.5 * x) + 0.02
        for k in range(5):
            angle = math.radians(90 + 72 * k)
            canvas.disc((x + 0.09 * math.cos(angle), y + 0.09 * math.sin(angle)), 0.065, PINK)
        canvas.disc((x, y), 0.045, YELLOW)


def wave(canvas):
    for n, y in enumerate((0.25, 0.0, -0.25)):
        line = [(-0.85 + 1.7 * i / 40, y + 0.1 * math.sin(math.pi * 2.0 * i / 40 + n)) for i in range(41)]
        canvas.path(line, 0.045, 0.01, BLUE)
    curl = [(-0.55 + (0.3 - 0.27 * i / 40) * math.cos(math.radians(-90 + 9.5 * i)),
             0.55 + (0.3 - 0.27 * i / 40) * math.sin(math.radians(-90 + 9.5 * i))) for i in range(41)]
    canvas.path([(-0.85, 0.25)] + curl, 0.06, 0.01, BLUE)


# ---- M23: cicatrices, lunares y marcas. Solo cuenta el alfa: el color sale del tono de la piel (tono, rojo) ----

def taper(canvas, points, rmax, floor=0.0):
    """Trazo con punta afilada en los dos extremos (corte, cicatriz): radio rmax en el medio."""
    n = len(points) - 1
    for i in range(n):
        r0 = max(floor, rmax * math.sin(math.pi * i / n))
        r1 = max(floor, rmax * math.sin(math.pi * (i + 1) / n))
        canvas.stroke(points[i], points[i + 1], r0, r1, INK)


def blob(center, radius, seed, lobes=5, wobble=0.25):
    """Contorno irregular y redondeado (mancha), siempre el mismo para el mismo seed."""
    cx, cy = center
    points = []
    for i in range(40):
        t = 2 * math.pi * i / 40
        r = radius * (1.0 + wobble * math.sin(lobes * t + seed) + 0.5 * wobble * math.sin((lobes + 2) * t + 2.3 * seed))
        points.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return points


def soft(canvas, points, rmin, rmax, alpha, layers=6):
    """Trazo difuso: capas de poca opacidad cada vez mas anchas (se acumulan al centro)."""
    old = canvas.alpha
    canvas.alpha = alpha
    for k in range(layers):
        taper(canvas, points, rmin + (rmax - rmin) * k / (layers - 1))
    canvas.alpha = old


def cut_straight(canvas):
    taper(canvas, bezier((-0.9, -0.3), (-0.3, -0.05), (0.3, 0.1), (0.9, 0.3), 20), 0.075)


def cut_cross(canvas):
    taper(canvas, bezier((-0.85, -0.5), (-0.3, -0.1), (0.3, 0.1), (0.85, 0.5), 20), 0.07)
    taper(canvas, bezier((-0.45, 0.8), (-0.1, 0.3), (0.1, -0.3), (0.45, -0.8), 20), 0.065)


def scratch_three(canvas):
    for dx, dy, length in ((-0.5, 0.0, 0.9), (0.0, 0.0, 1.0), (0.5, 0.0, 0.85)):
        taper(canvas, bezier((dx - 0.25, length), (dx + 0.1, 0.3), (dx - 0.1, -0.3), (dx + 0.15, -length), 20), 0.06)


def burn(canvas):
    canvas.alpha = 0.55
    canvas.polygon(blob((0.0, 0.0), 0.8, 1.0, 5, 0.22), INK)
    canvas.alpha = 0.6
    canvas.polygon(blob((0.1, -0.05), 0.5, 3.0, 4, 0.25), INK)
    canvas.alpha = 1.0
    for x, y, r in ((-0.15, 0.15, 0.07), (0.25, -0.2, 0.05), (-0.25, -0.25, 0.045)):
        canvas.disc((x, y), r, None)


def stitches(canvas):
    line = bezier((-0.9, -0.1), (-0.3, 0.1), (0.3, -0.1), (0.9, 0.1), 24)
    taper(canvas, line, 0.045, 0.02)
    for i in range(1, 8):
        x, y = line[int(24 * i / 8)]
        canvas.stroke((x - 0.04, y - 0.3), (x + 0.04, y + 0.3), 0.03, 0.03, INK)


def scar_eye(canvas):
    line = bezier((0.15, 0.95), (-0.1, 0.4), (0.1, -0.4), (-0.15, -0.95), 24)
    taper(canvas, line, 0.07)
    for i in (5, 9, 14, 19):
        x, y = line[i]
        canvas.stroke((x - 0.22, y - 0.03), (x + 0.22, y + 0.03), 0.025, 0.025, INK)


def mole(canvas):
    canvas.disc((0.0, 0.0), 0.92, INK)


def moles(canvas):
    for x, y, r in ((-0.55, 0.45, 0.2), (0.1, 0.65, 0.13), (0.55, 0.2, 0.17), (-0.15, -0.2, 0.1), (0.2, -0.6, 0.22)):
        canvas.disc((x, y), r, INK)


def beauty_mark(canvas):
    canvas.disc((0.0, 0.0), 0.92, INK)
    canvas.disc((-0.28, 0.3), 0.18, None)  # brillo de anime


def birthmark(canvas):
    canvas.alpha = 0.6
    canvas.polygon(blob((0.0, 0.0), 0.75, 0.7, 3, 0.35), INK)
    canvas.alpha = 0.3
    canvas.polygon(blob((0.05, 0.0), 0.9, 1.9, 4, 0.2), INK)


def pale_patches(canvas):
    for x, y, r, seed in ((-0.4, 0.35, 0.5, 0.3), (0.5, 0.45, 0.28, 2.1), (0.4, -0.35, 0.4, 4.0), (-0.45, -0.6, 0.22, 5.2),
                          (0.05, 0.0, 0.2, 1.3)):
        canvas.polygon(blob((x, y), r, seed, 4, 0.3), INK)


def eye_bag(canvas):
    soft(canvas, arc((0.0, 0.7), 0.95, 215, 325, 20), 0.03, 0.2, 0.22)


def expression_lines(canvas):
    soft(canvas, bezier((0.55, 0.9), (0.05, 0.4), (0.0, -0.3), (0.35, -0.9), 24), 0.02, 0.1, 0.3, 5)
    soft(canvas, bezier((0.8, 0.5), (0.4, 0.1), (0.4, -0.3), (0.7, -0.6), 20), 0.01, 0.05, 0.25, 4)


def tribal_mark(canvas):
    for y, length in ((0.55, 0.9), (0.0, 0.75), (-0.55, 0.6)):
        canvas.polygon([(-length, y - 0.28), (length, y + 0.1), (length, y + 0.26), (-length, y - 0.1)], INK)


def scar_nose(canvas):
    line = bezier((-0.9, 0.55), (-0.3, 0.25), (0.3, -0.25), (0.9, -0.55), 22)
    taper(canvas, line, 0.065)
    for i in (6, 11, 16):
        x, y = line[i]
        canvas.stroke((x - 0.12, y - 0.2), (x + 0.12, y + 0.2), 0.022, 0.022, INK)


def scar_long(canvas):
    line = [(-0.95 + 1.9 * i / 40, 0.12 * math.sin(math.pi * 2.0 * i / 40)) for i in range(41)]
    taper(canvas, line, 0.05, 0.015)
    for i in range(3, 38, 5):
        x, y = line[i]
        canvas.disc((x, y + 0.2), 0.03, INK)
        canvas.disc((x, y - 0.2), 0.03, INK)


def scar_radial(canvas):
    canvas.disc((0.0, 0.0), 0.12, INK)
    for k, length in enumerate((0.9, 0.55, 0.8, 0.5, 0.95, 0.6, 0.75)):
        angle = math.radians(25 + 360 * k / 7)
        taper(canvas, [(0.1 * math.cos(angle), 0.1 * math.sin(angle)), (length * math.cos(angle), length * math.sin(angle))],
              0.05)


# id, nombre, dibujo, datos de la biblioteca: tono (+ aclara, - oscurece, respecto a la piel), rojo (0 a 1) y los
# valores con que sale al elegirlo (inicial: zona, x e y en metros, giro, tamano en metros, opacidad, espejo).
# Zonas de la cara (zonas.json): ojo, mejilla, puente y boca; +x es la izquierda del personaje.
def _first(zone, x, y, size, turn=0, mirror=False, opacity=1.0):
    return {"zona": zone, "x": x, "y": y, "giro": turn, "tamano": size, "espejo": mirror, "opacidad": opacity}


MARCAS = [
    ("corte_recto", "Corte recto", cut_straight, {"tono": 0.28, "rojo": 0.35, "inicial": _first("mejilla_l", 0.0, 0.0, 0.05, 60)}),
    ("corte_cruz", "Corte en cruz", cut_cross, {"tono": 0.3, "rojo": 0.2, "inicial": _first("mejilla_r", 0.0, 0.005, 0.045)}),
    ("aranazo", "Arañazo de tres líneas", scratch_three, {"tono": 0.05, "rojo": 0.55, "inicial": _first("mejilla_l", 0.005, 0.0, 0.06, -20)}),
    ("quemadura", "Quemadura", burn, {"tono": -0.12, "rojo": 0.5, "inicial": _first("antebrazo_l", 0.0, 0.0, 0.08)}),
    ("sutura", "Puntos de sutura", stitches, {"tono": -0.4, "rojo": 0.1, "inicial": _first("antebrazo_l", 0.0, 0.0, 0.1, 80)}),
    ("cicatriz_ojo", "Cicatriz de ojo", scar_eye, {"tono": 0.3, "rojo": 0.15, "inicial": _first("ojo_l", 0.0, 0.01, 0.07)}),
    ("lunar", "Lunar", mole, {"tono": -0.55, "rojo": 0.1, "inicial": _first("mejilla_l", -0.01, 0.01, 0.007)}),
    ("lunares", "Grupo de lunares", moles, {"tono": -0.5, "rojo": 0.1, "inicial": _first("mejilla_r", 0.0, 0.005, 0.045)}),
    ("lunar_belleza", "Lunar de belleza", beauty_mark, {"tono": -0.6, "rojo": 0.0, "inicial": _first("boca", -0.02, -0.02, 0.009)}),
    ("marca_nacimiento", "Marca de nacimiento", birthmark, {"tono": -0.2, "rojo": 0.3, "inicial": _first("brazo_l", 0.0, 0.0, 0.07)}),
    ("manchas_claras", "Manchas claras", pale_patches, {"tono": 0.45, "rojo": 0.0, "inicial": _first("brazo_l", 0.0, 0.0, 0.12)}),
    ("ojeras", "Ojeras", eye_bag, {"tono": -0.28, "rojo": 0.0, "inicial": _first("ojo_l", 0.0, -0.016, 0.042, 0, True, 0.9)}),
    ("arrugas", "Arrugas de expresión", expression_lines, {"tono": -0.25, "rojo": 0.0, "inicial": _first("boca", 0.03, 0.012, 0.05, 0, True, 0.8)}),
    ("marca_tribal", "Marca tribal", tribal_mark, {"tono": -0.65, "rojo": 0.15, "inicial": _first("mejilla_l", 0.0, 0.0, 0.04, 10, True)}),
    ("cicatriz_nariz", "Cicatriz en el puente", scar_nose, {"tono": 0.3, "rojo": 0.2, "inicial": _first("puente", 0.0, 0.0, 0.04)}),
    ("cicatriz_larga", "Cicatriz larga", scar_long, {"tono": 0.28, "rojo": 0.2, "inicial": _first("pecho", 0.0, -0.02, 0.16, -25)}),
    ("cicatriz_radial", "Cicatriz radial", scar_radial, {"tono": 0.25, "rojo": 0.3, "inicial": _first("hombro_l", 0.0, 0.0, 0.05)}),
]

DESIGNS = [("estrella", "Estrella", star), ("corazon", "Corazón", heart), ("ancla", "Ancla", anchor),
           ("rosa", "Rosa", rose), ("tribal", "Tribal", tribal), ("letras", "Letras", letters),
           ("enredadera", "Enredadera", vine), ("ola", "Ola", wave)]


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit("Uso: python3 scripts/generar_tatuajes.py <carpeta de la biblioteca> [marcas]")
    folder = sys.argv[1]
    designs = [(d, n, f, {}) for d, n, f in DESIGNS]
    if len(sys.argv) == 3:
        if sys.argv[2] != "marcas":
            sys.exit("La biblioteca opcional es «marcas»")
        designs = MARCAS
    os.makedirs(folder, exist_ok=True)
    listed = []
    for design_id, name, draw, extra in designs:
        canvas = Canvas()
        draw(canvas)
        with open(os.path.join(folder, design_id + ".png"), "wb") as out:
            out.write(canvas.png())
        listed.append({"id": design_id, "nombre": name, "archivo": design_id + ".png", **extra})
        print("hecho", design_id)
    with open(os.path.join(folder, "biblioteca.json"), "w", encoding="utf-8") as out:
        json.dump({"disenos": listed}, out, ensure_ascii=False, indent="\t")
        out.write("\n")


if __name__ == "__main__":
    main()
