# F34 — Reservas viejas del revisor

> Ficha del 2026-12-07 (nivel: medio). Es una COMPROBACIÓN: no se arregla nada. Solo una prueba nueva y documentos; no se toca `godot/`, el exportador ni ningún límite.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** ver si siguen tres reservas del revisor del cierre de la Fase 3.
**Hecho cuando:** cada reserva tiene su medida de antes y de ahora, y hay una prueba reproducible.

## 2. Archivos

- Nuevo: `pruebas/godot/probar_reservas_revisor.gd`. Tocados: listado, `PLAN.md`, `revision-visual.md`.

## 3. Dónde se apuntaron

`REGISTRO.md`, fila «cierre de la Fase 3» (2026-11-14): «dedos en el muslo al sentarse (5.10)», «762 caras de la cabeza con la normal contraria (solo luz)», «`TANGENT` en el `.glb`». Medida de antes de las manos: `PLAN.md` fila 5.10: cruce de cápsulas en «Sentarse» 73 mm (neutro) y 117 mm (todo a 1). Del 762 y del TANGENT no hay método ni cifra más allá de la frase (el `HISTORIAL.md` citado ya no existe).

## 4. Método

Uso: `(ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_reservas_revisor.gd [-- --control] 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`

1. **Normales:** neutro exportado con `GlbExporter` (pose T) y leído de nuevo. Caras con los 3 vértices de la cabeza (peso de `Head` > 0,5): normal geométrica (signo calibrado con el resto del cuerpo) frente a la suma de las normales de vértice (las de elipsoide del estilo). Se separan la bolsa de la boca (verde del color por vértice < 0,2) y, del resto, ojos (< 3,5 cm de un hueso de ojo) y labios.
2. **TANGENT:** JSON del `.glb`: ¿algún primitivo lo lleva?, bytes (accesor × 16).
3. **Sentarse:** clip «sentarse» a la mitad, con `PoseRetarget.limits` = tabla de F22 o vacía. Penetración = mayor distancia con signo negativa de un vértice de mano o dedos (hueso de mayor peso) al vértice más cercano del muslo, con su normal exterior calculada de la malla en pose (aproximación a nivel de vértice, no a triángulo). Además, el «cruce» de cápsulas del 5.10 (`MeshChecks`) entre mano/dedos y pierna. Cuerpos: neutro y todo a 1, variantes T (la que se exporta) y A.
   Cuidado: `capture()` guarda la pose actual del personaje; hay que dejarlo en reposo antes (si no, las medidas salen contaminadas).

## 5. Resultado (Godot 4.7.2, Linux)

| Reserva | Antes | Ahora | Estado |
| --- | --- | --- | --- |
| 762 caras de cabeza al revés | 762 (solo luz) | 782 en la bolsa de la boca (zona interior legítima) + 880 fuera: 700 en cuencas de ojos, 18 labios, 162 sueltas (de 8.090 caras de cabeza) | SIGUE. Lo medido es solo la luz (normal de vértice frente a orden de caras) en interiores; no es piel visible. No se ve fallo. |
| `TANGENT` en el `.glb` | sí lleva | sí lleva: 232.272 bytes, 15,1 % de 1.534.064 | SIGUE. Ninguna regla de CLAUDE.md lo prohíbe (la del 3.6.1 y 3.16, «sin tangentes», es del horneado propio, no del `.glb`). Es peso, no un fallo. |
| Dedos en el muslo al sentarse | cruce 73 / 117 mm (neutro / todo a 1) | T con límites: penetración 58,2 / 70,5 mm (cruce 74,5 / 148,2); T sin límites: 51,5 / 102,7 mm (cruce 64,8 / 150,2); A: 0 | SIGUE (CAMBIÓ algo: el cruce 117 → 150 mm sin límites). Fallo real: los límites de F22 no lo arreglan. Tarea F53. |

## 6. Prueba

Límites `# PROVISIONAL` iguales a la medida (880 / 782 caras, 232.272 bytes de TANGENT, 1.540.000 bytes de `.glb`, 70,5 y 102,7 mm). Control negativo con `-- --control`: invertir a propósito las caras de la cabeza sube el contador a 6.428, y la penetración medida es > 0. Además, con tres límites bajados a mano la prueba da 3 FALLOS.
