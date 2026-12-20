# SH.11 — Huecos libres en el shader de las piezas

> Ficha del 2026-12-20 (nivel: medio). El código está escrito y probado: `ruta/codigo/sh10_luz/SH.11.patch`. Colocarlo es nivel simple.

## 1. Objetivo y «Hecho cuando»

Un shader de Godot admite 32 `varying`. El de las piezas declara 17 y Godot usa el resto: con uno más, deja de compilar y la ropa sale sin material. Se juntan los números sueltos para que queden 8 libres. **El aspecto no cambia.**

Hecho cuando: `probar_materiales` (también con `--ventana`) da TODO BIEN y el editor abre sin `SHADER ERROR`.

## 2. Nivel de modelo

Simple: aplicar y probar. Si sale `SHADER ERROR`, pasar a un modelo fuerte.

## 3. Contexto mínimo

- `godot/addons/creador/toon_soft.gdshader`, las que empiezan por `varying` (búscalas con `grep`; los `varying` del bloque común).
- `godot/addons/creador/piece_shader.gd`, constante `UNIFORMS`.

## 4. Archivos

Se cambian `toon_soft.gdshader`, `eye_layers.gdshader` y `eye_line.gdshader` (el mismo trozo en los tres), `piece_shader.gd` y `probar_materiales.gd`. No se toca nada más.

## 5. Diseño

Cada `varying float` ocupa un sitio entero, igual que un `vec4`. Los siete del bloque común pasan a dos `vec4` (`pack_a`, `pack_b`) y cuatro de las piezas, a otro (`pack_c`). Un `#define` conserva cada nombre (`#define gloss_mask pack_a.x`): el resto del código no cambia.

## 6. Prueba

- `probar_materiales.gd`, sin ventana y con `-- --ventana`: cuenta los `varying` del shader de pieza (`MAX_VARYINGS` 12, PROVISIONAL; medido: 9).
- Abrir el editor, poner una prenda y mirar la consola: ningún `SHADER ERROR`. Sin ventana, Godot no compila los shaders: ese error solo se ve así.

Que detecta el fallo: añadir cuatro `varying float` en `UNIFORMS` → «al shader de pieza le quedan huecos de varying».

## 7. Trampas conocidas

- Un comentario o un nombre propio que se llame igual que uno de los `#define` se sustituye también. No uses esos nombres para otra cosa.

## 8. Juicio visual

Nada cambia. No hay nada que mirar.

## 9. Documentos

Solo el listado y `PLAN.md`.

## 10. Si te atascas

Si el shader no compila, deshaz el parche y dilo con la línea del error.
