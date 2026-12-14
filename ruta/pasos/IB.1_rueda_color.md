# IB.1 — Casilla y rueda de color (interface)

> Ficha del 2026-12-13 (nivel: medio). **Hecha el 2026-12-13** (falta revisión visual). Rama `interfaz-b`. Guía: `diseno/maqueta_v3.md` §1.5, §2 (Fila de color, Rueda de color), §3.3 y §5 Paso 1. Sin el parche SH4b/SH6b.

## 1. Objetivo y «Hecho cuando»

Cambiar todos los `ColorPickerButton` del programa por una casilla redonda propia que abre una rueda de color propia (la de §3.3).

Hecho cuando:
- No queda ningún `ColorPickerButton.new` en `godot/app` (`grep` vacío) ni ningún `is ColorPickerButton`.
- `CasillaColor` (`extends Button`) tiene la misma API que se usa hoy: propiedad `color`, `edit_alpha` (se acepta y no hace nada), señales `color_changed(color)`, `popup_closed()` y `pressed`. La sustitución es una línea por sitio; Deshacer (F75, M72) no cambia.
- La casilla es redonda, de 26 px, con el color elegido; mientras su rueda está abierta lleva un anillo `acento_linea`.
- `RuedaColor` (`extends PanelContainer`, 300 px) según §3.3: disco de tono (ángulo, rojo arriba, sentido horario) y saturación (radio), barra Brillo, antes/ahora, código hex editable, cuentagotas (píxel de la vista bajo el ratón), colores rápidos (los 8 de §3.3 + recientes), «Volver al anterior» y «Listo». Emite `color_changed` en vivo y `closed`.
- Una sola rueda abierta a la vez, en la capa superior de la ventana de la casilla (la principal, o el diálogo si la casilla está dentro de uno), nunca como popup. Junto a la casilla, sin taparla y sin salirse de la ventana.
- Se cierra con ✕, «Listo», Esc, clic fuera, y al abrir Ajustes o Exportar. Al cerrarse, la casilla emite `popup_closed`.

## 2. Archivos

Crear: `godot/app/rueda_color.gd`, `godot/app/casilla_color.gd`, `pruebas/godot/probar_rueda_color.gd`.

Modificar:
- `godot/app/tema/theme_builder.gd` (≈ línea 150): el estilo del `ColorPickerButton` deja de hacer falta; la casilla toma el suyo, variación «CasillaColor» (cuadro ≥ 18 px).
- `godot/app/tema/tokens.gd`: `CASILLA_COLOR`, `MARGEN_CASILLA_COLOR` (sustituye a `MARGEN_COLOR`), `RUEDA`, `RUEDA_DISCO`, `RUEDA_MUESTRA`, `RUEDA_RAPIDOS`.
- Una línea por sitio: `eyes_panel.gd`, `pieces_panel.gd`, `material_editor.gd`, `tattoo_panel.gd`, `piercing_panel.gd`, `finish_panel.gd`, `settings_dialog.gd`, `studio_panel.gd`, `taller_assets/image_panel.gd`, `taller_assets/sword_panel.gd`; tipos y `is` en `ui_help.gd`, `eyes_panel.gd`, `material_editor.gd`.
- Cerrar la rueda al abrir Ajustes y Exportar: `main.gd` (`open_settings`) y `body_actions.gd` (`popup_file_dialog`).
- Pruebas que buscan `ColorPickerButton`: `probar_deshacer_acabado.gd`, `probar_deshacer_color_sitio.gd`, `probar_estilo_ojo.gd`, `probar_pelo_colores.gd`, `probar_piercings_panel.gd`, `probar_sombra_a_mano.gd`, `probar_tatuajes_panel.gd`, `probar_zonas_panel.gd` (solo el tipo que buscan).

`addons/creador/` no se toca.

## 3. Diseño

- Colores de la maqueta → tokens de `tokens.gd` (§1.7). Cálculo de color: `toHsv`/`toHex` de §3.3.
- Al pulsar, `CasillaColor` crea la rueda en un `CanvasLayer` alto de su `get_viewport()` (cierra antes la que hubiera, `RuedaColor.current`), con una capa transparente a pantalla completa detrás que recoge el clic fuera; al cerrarse se borra.
- Posición: a la izquierda de la casilla si cabe; si no, a la derecha; ajustada en vertical para quedar dentro de la ventana.
- Los recientes viven en memoria (no se guardan en disco).
- La casilla mide siempre 32 × 32 (fija su tamaño al entrar en el árbol); en las pruebas se busca por `has_method("swatch_size")`, porque `app/` cargado desde otro proyecto es otro script.

## 4. Prueba

`probar_rueda_color.gd` (sin ventana):
- color → HSV → color con error < 1/255 (varios colores, grises incluidos);
- (ángulo, radio) del disco da el color esperado (rojo arriba, verde a 120°, centro blanco);
- Esc, ✕, «Listo» y clic fuera cierran y emiten `popup_closed`; «Volver al anterior» devuelve el color;
- la casilla toma el color elegido y emite `color_changed`;
- a 1280×720, con la casilla en cada esquina, la rueda queda dentro de la ventana;
- cuadro de color ≥ 18 px.

Control negativo: volver al margen viejo del tema (cuadro de 0 px) y ver `FALLO`; deshacer.

Además, solo las pruebas de la lista de §2. Capturas con `pruebas/godot/capturar_rueda_color.gd` en `pruebas/capturas/interfaz/ib1/` a 1280×720, 1440×900 y 1920×1080, tema claro y oscuro.
