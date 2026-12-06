# F3 — Archivos .uid

> Ficha del 2026-12-06 (nivel: simple). Solo comprobación y, si hiciera falta, `.gitignore`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** guardar en git los `.uid` de assets y del programa, e ignorar los de muestra, temporales y referencias.

**Hecho cuando:** `git status --porcelain --untracked-files=all | grep '\.uid$'` no muestra nada sin decidir.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

`.gitignore` (solo si hay `.uid` que ignorar). No se borra nada.

## 4. Resultado

Los 232 `.uid` que hay ya están en git (commits anteriores); ninguno queda sin seguimiento. No hizo falta tocar `.gitignore`.
