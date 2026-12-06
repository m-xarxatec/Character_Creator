# F2 — Enlaces a archivos que no están en main

> Ficha del 2026-12-06 (nivel: simple). Solo documentación.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que los `.md` no apunten a archivos que no existen.

**Hecho cuando:** un script de solo lectura (comparado con `git ls-files`) no halla rotos fuera de `PLAN.md` y `REGISTRO.md` (historia), salvo salidas generadas e ignoradas por git (`pruebas/capturas/`, `build/`, `recursos_externos/`, `ruta/medidas/`).

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

Los `.md` con enlaces rotos. No se tocan `PLAN.md` (filas antiguas), `REGISTRO.md`, `referencias/` ni código.

## 4. Cómo se comprueba

Script de enlaces antes y después. Sin pruebas de código.
