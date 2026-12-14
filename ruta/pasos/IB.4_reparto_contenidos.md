# IB.4 — Reparto de contenidos (interface)

> Ficha del 2026-12-13 (nivel: fuerte). **Hecha el 2026-12-14** (falta revisión visual, al final de la tarea). Rama `interfaz-b`. Guía: `diseno/maqueta_v3.md` §3.2, §4.1–§4.3 y §5 Paso 4. Bloques a–e seguidos, sin OK entre bloques (lo pidió el usuario).

## 1. Objetivo y «Hecho cuando»

Cada panel de siempre da su contenido con `sections() -> [[clave, título, Control], …]`. La clave es `herramienta/Parte/id` de `herramientas.gd`. `main.gd` lo recoge en el almacén y el panel de la derecha lo enseña por secciones. Los controles son los mismos, con sus señales y su Deshacer. Sin `sections()` (las pruebas que crean un panel suelto), cada panel se ve como antes.

- **a. Cuerpo**: `slider_panel` da una sección por zona (`Tools.ZONE_SECTIONS`), y Base (Alisado) va en Global › Malla. La Plantilla es la galería (`main._main_sections`). La Piel sale de `finish_panel` (color, rubor, pecas, pecas por zona, tatuajes, piercings, mojada, avanzado).
- **b. Cara**:
  - Forma, Nariz, Orejas y Boca › Forma: zonas de `slider_panel`.
  - Ojos: la zona Ojos y `eyes_panel` (Editar con chips Ambos/Izq./Der., Iris, Pupila, Brillos + Humedad).
  - Labios, Cejas y Maquillaje: de `finish_panel`.
  - Gestos: la lista de expresiones de `body_actions`.
- **c. Pelo, Ropa, Extras**: `pieces_panel`. La lista va en Peinado/Prendas/Piezas. Lo de cada pieza puesta va en su sección: «Colores ▸» → Color, «Largo ▸» → Largo, «Zonas ▸» → Material, «Ajustar ▸» y «Colocar» → Colocar. «Importar pieza…» → Importar. Pelo › Brillo sale de `finish_panel`.
- **d. Estilo y Pose**: Estilo es lo que queda de `finish_panel` (sombreado, luz, línea, color por zona, brillos). Pose es `studio_panel`, repartido por sus subtítulos.
- **e. Taller y Materiales**:
  - `workshop_page`: Crear con los modos; Espada y Desde imagen, partidos por sus subtítulos; Biblioteca. El visor queda entre la barra y el panel, con la pastilla Frente/¾/Perfil.
  - `material_editor`: ya no abre su diálogo; es la herramienta Materiales.
- ↺ del panel: zonas al neutro, `eyes_panel.reset()`, `finish_panel.reset()`, `reset_sword/reset_image` y `material_editor.restore()`.
- Nombres cortos de §3.2 en las filas; el nombre largo, en la ayuda de la etiqueta.

## 2. Archivos

Modificar:
- `seccion_plegable.gd`: `gather` y `split`.
- `herramientas.gd`: `ZONE_SECTIONS` y `zone_part`; Gestos sin «boca»; Materiales › Biblioteca = `lista`, `acciones`.
- Paneles con su `sections()`: `slider_panel.gd`, `finish_panel.gd`, `eyes_panel.gd` (más `reset` y `choose_eye`), `pieces_panel.gd` (más `close_place`), `studio_panel.gd`, `taller_assets/workshop_page.gd`, `material_editor.gd`.
- `main.gd`: recoge las secciones, Plantilla y Gestos, Materiales como herramienta, el Taller sigue a su parte, y ↺.
- `slider_row.gd` y `tema/theme_builder.gd`: número sin ancho mínimo de 4 letras.
- Pruebas adaptadas a las secciones: `probar_piezas` («Colocar» en Extras › Colocar), `probar_acabado`, `probar_panel` (un panel suelto sin `sections()`), `probar_piercings_panel`, `probar_tono_medio`, `probar_sombra_a_mano`, `probar_ventana` (el Taller vuelve a su modo), `probar_zonas` (Género = Cuerpo › Global › Plantilla), `probar_zonas_panel`, `probar_inicio`, `probar_movimiento` (sin fundido de las zonas) y `probar_piezas_limpias`. Referencia `pruebas/capturas/15.2/arbol_pc.txt` regenerada (+3 secciones de Global).

## 3. Prueba

Pruebas de los paneles tocados y `--autoprueba` (ver `PLAN.md`). El inventario completo (cada control una vez) es IB.5.

## 4. Desviaciones anotadas

- Cara › Gestos › Boca: las vocales están en la misma lista que los gestos (una sola `OptionButton`), en Gestos › Cara.
- Materiales › Biblioteca: una sola lista (de serie y tuyos, estos con «·») en vez de «De serie» y «Míos». La vista previa sigue en su sección (220 px), no en la vista grande.
- Pelo › Color: el color base sigue en la casilla de la fila del peinado; en Color va «Colores ▸» (segundo color, modo…).
- Pose: el mensaje de estado va en Foto › Guardar. Efectos de foto en Escena › Fondo.
- En estilo clásico, las filas de piel de anime se ocultan; su sección puede quedar vacía.
- Sin arreglar, porque no son de la interfaz: `probar_ajuste_piezas` (3 piezas con física de D6: al deshacer, el estado vuelve pero la malla es otra) y `probar_poses_estudio` (carga `res://addons/…`, que no existe en `pruebas/godot`; el archivo no se ha tocado).
- Sin `tattoo_panel.gd`, `piercing_panel.gd` ni `zone_picker.gd` modificados: van enteros dentro de las secciones o del menú Azar.
