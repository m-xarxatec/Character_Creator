# IB.3 — Ventana a pantalla completa, menús y exportar (interface)

> Ficha del 2026-12-13 (nivel: fuerte). **Hecha el 2026-12-13** (falta revisión visual, al final de la tarea). Rama `interfaz-b`. Guía: `diseno/maqueta_v3.md` §2, §3.1, §3.2, §4.1, §4.3, §4.4 y §5 Paso 3.

## 1. Objetivo y «Hecho cuando»

La ventana de la interfaz B: la vista 3D ocupa toda la ventana y encima va la capa (barra, panel, menús, pastilla). Los paneles de siempre siguen existiendo en un almacén oculto; su reparto en secciones es IB.4.

Hecho cuando:
- `main.gd` sin `TabContainer`, sin barra superior de dos filas, sin el panel de zonas a la izquierda, sin el informe bajo la vista y sin la barra de estado en fila. La vista y el Taller ocupan el mismo sitio (se ve uno u otro).
- `capa_vista.gd`: ☰ y el nombre del archivo (con • si hay cambios) arriba a la izquierda; Deshacer, Rehacer y Exportar (principal) arriba a la derecha; la barra; el panel; la pastilla de abajo (Frente, ¾, Perfil, Espalda, **Cara**, Espejo, Girar · Animación ▾ · ▶ Probar huesos); «1,75 m · 7,2 cabezas · N triángulos · Medidas e informe ▸» abajo a la izquierda. Lo vacío deja pasar el ratón a la vista.
- `menus_b.gd`: un menú abierto a la vez, junto a su botón y dentro de la ventana; Esc o un clic fuera lo cierran.
  - ☰: Nuevo…, Abrir…, Guardar, Guardar como…, Ejemplos ▸, Copiar código, Pegar código, Exportar en lote… (solo PC), Ajustes…, Tema claro/oscuro, Atajos (F1), Licencias. Cada opción llama a la **misma función que antes**.
  - Azar: Nueva tirada, Repetir, Atrevimiento, Exageración, Describir y «Fijar» con un chip por parte, que usa los candados de `RandomRoll` (los controles son los de `zone_picker.gd`, movidos).
  - Simetría: los interruptores de `slider_panel.gd`; con los lados distintos se queda activa sin igualar y el menú dice en qué difieren, con «Igualar a izq./der.» (antes, `symmetry_dialog.gd`; queda como respaldo si nadie pregunta).
  - Ver: Prenda base, Límites de giro, Mostrar las zonas, Rejilla en el suelo, Elegir parte tocando el cuerpo, Luz de vista previa… (abre Ajustes en su página).
  - «Medidas e informe ▸»: la barra de estado (en columna) y el informe de deformación.
- Taller: la vista muestra la pieza y el `BodyEditor` es el mismo objeto (Deshacer se conserva). Pose: al entrar se hornea y al salir vuelve el personaje vivo.
- Clic en el cuerpo e «Ir a la parte» del informe llevan a la herramienta y la parte de la zona (`Tools.ZONE_PARTS`).
- Atajos de §4.4: Alt+1…9, Alt+R/X/V, Tab (pliega el panel, salvo escribiendo), Ctrl+N/O/S/E, Ctrl+Z/Y, F1.

## 2. Archivos

Crear: `godot/app/capa_vista.gd`, `godot/app/menus_b.gd`, `pruebas/godot/probar_menus_b.gd`.

Modificar:
- `main.gd` (reescrito).
- `herramientas.gd`: `ZONE_PARTS` y `LOCK_PARTS`.
- `panel_herramienta.gd`: señal `part_shown`; el icono de plegar es `menos`.
- `slider_panel.gd`: `ask_sides`, para que pregunte el menú.
- `settings_dialog.gd`: `tabs` y `show_page`.
- `body_view.gd`: `highlight_zones` y `look_face`.
- `status_bar.gd`: en columna, con `summary()`.
- `tema/theme_builder.gd`: variaciones de la capa, la rueda y la fila (nada de estilos a mano fuera de `tema/`), y el icono `menos.svg`.
- `capa_vista`, `barra_herramientas`, `seccion_plegable`, `rueda_color`, `casilla_color`, `slider_row` y `panel_herramienta` usan esas variaciones.

Pruebas adaptadas (la pestaña pasa a ser la herramienta, y «Más ▾» o el sol/luna pasan a ☰):
- Estudio: `probar_capas_estudio`, `probar_capas_ora`, `probar_foto_estudio`, `probar_formatos_vineta`, `probar_giro_animado`, `probar_hoja_expresiones`, `probar_referencia_estudio`, `probar_rejilla_estudio`, `probar_semirrealista_pixel`, `probar_estudio_pestana`.
- Ventana y menús: `probar_presets_espada`, `probar_ajustes`, `probar_comandos`, `probar_tema` (cuenta también las variaciones de LineEdit), `probar_ejemplos`, `probar_zonas` (plegado = «—» y pastilla; la silueta se mide en el almacén), `probar_exportar_lote`, `probar_plataforma`, `probar_camara`, `probar_barra_superior`, `probar_estilo_ojo`, `probar_ventana`.
- Capturas: `capturar_ventana`, `revisar_interfaz` (recorre herramientas, partes y menús).
- `probar_plataforma`: el árbol de referencia `pruebas/capturas/15.2/arbol_pc.txt` se ha vuelto a guardar con `--guardar-referencia`, porque los botones cambian a propósito.

## 3. Prueba

`probar_menus_b.gd`:
- A 1280×720, el personaje (sus vértices proyectados) se ve entero y ninguna capa lo tapa.
- Cada opción de ☰ abre su diálogo o hace lo suyo, y cierra el menú.
- Azar: los controles, Fijar Piernas fija Piernas y Pies, y la tirada no los cambia.
- Simetría: el aviso va en el menú, sin diálogo, e «Igualar a izq.» funciona.
- Ver: rejilla, tocar, zonas teñidas, y Luz… abre en «Luz».
- Atajos: Alt+3, Alt+R, Tab y Ctrl+S.

Controles negativos:
- «Exportar en lote…» sin acción → 1 FALLO.
- Pastilla de 150 px → 1 FALLO («ninguna capa tapa»).

## 4. Desviaciones anotadas

- `capturar_rueda_color.gd` todavía usa la pestaña Estilo: se adapta en IB.4 (la casilla de piel pasa a Cuerpo › Piel).
- `probar_piezas.gd` se adapta en IB.4c (Colocar pasa a Extras › Colocar).
