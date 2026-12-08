# F61 — Bolsa de la boca que cruza el labio con la cara anime

> Ficha del 2026-12-08 (nivel: medio). Fila F61 del listado. Escrita tras leer `cara_anime.py` (`mouth_bag`,
> `_harmonic`, `deform`, EyeFit), `probar_mandibula.py`, `probar_boca.py` y la cabecera de `probar_expresiones_m5.py`.
> Decidido por el coordinador (2026-12-08): F61 solo la boca; los cruces del ojo son F62; los de la nariz, F65.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la cara anime del neutro, sumada a otro cuerpo (como en Godot), no cruce la bolsa de la boca.
**Hecho cuando:** con la cara anime (y con cada forma de cara) en el neutro y en 5 cuerpos (60 años, fuerte, baja,
alto, delgada), 0 triángulos cruzados en reposo en la zona de la boca; la piel que se ve no cambia (solo la bolsa).

## 2. Medido antes de diseñar

- Cruces en reposo, cabeza entera (MEDIDA de `probar_mandibula.py`): mayor 6, baja 44, alto 24, fuerte 0, delgada 0.
  De ellos, en la boca (por debajo de 1,52 m del neutro) solo 6, en baja; el resto es del ojo (`cuenca_plana`, F62).
- Los 6 de baja: dos pliegues de la bolsa justo detrás de la raja de los labios (vértices 518/519/534 del borde y
  535/536/552/553 de la bolsa), a ~1 mm. La bolsa sigue a su borde con media de vecinos **sin pesos**: el vértice 535,
  a 1,2 mm del borde 518, se mueve 1,1 mm distinto que él; en baja eso basta para cruzar.
- Probado: suavizar la bolsa en el espacio (radio 1 a 8 mm) empeora (4 a 22 cruces: se despega del borde). Media de
  vecinos pesada por 1/largo de la arista: 0 cruces en la boca en los 5 cuerpos, también con `nariz_anime`.

## 3. Archivos

- Tocado: `blender/cara_anime.py` (`_harmonic` con pesos opcionales; `mouth_bag` los usa).
- Regenerados: `godot/datos/humana/` con `exportar_datos.py` (`cuerpo.glb`: formas de cara y expresiones en la bolsa).
- Prueba: `pruebas/fase_3/probar_mandibula.py` (comprobación nueva; sus límites no cambian).
- Documentos: listado (F61, F62, F65 nueva), `PLAN.md`, `revision-visual.md`, esta ficha.
- No se tocan: EyeFit/`cuenca_plana` y la bolsa del ojo (su `_harmonic` sigue sin pesos), presets, huesos, pesos,
  otros deslizadores, formato, malla base.

## 4. Diseño

1. `_harmonic(free, adj, points=None)`: con `points`, cada vecino pesa 1/largo de la arista (sin, como antes).
2. `mouth_bag` pasa `points` (el neutro). Motivo: lo cercano se mueve casi igual, así un pliegue fino de la bolsa no
   atraviesa al de al lado cuando el cuerpo cambia un poco.

## 5. Prueba (`probar_mandibula.py`)

- Nueva: «boca: 0 cruces en reposo» con la cara anime en el neutro y en los 5 cuerpos (y con cada forma de cara en
  el neutro), contando los triángulos de la boca (algún vértice en la zona `mouth`). Sin límite nuevo: se exige 0.
- Control negativo: `mouth_bag` sin `points` → FALLO en baja.
- Además: `probar_boca.py -- <copia de humana de antes>` (solo cambia la bolsa), `probar_expresiones_m5.py`,
  `probar_ojos_extremos.py`.

## 6. Trampas

- `exportar_datos.py` tarda unos 13 min: `timeout 1800`.
- `_harmonic` también lo usan los ojos: sin `points` debe dar lo mismo que antes.

## 7. Juicio visual

Con la boca abierta (Rango de movimiento › Mandíbula: abrir) en cuerpos bajos: el interior oscuro, sin piel que asome.
Lo juzga el responsable.
