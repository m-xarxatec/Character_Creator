# Interfaz B — documento de trabajo

Diseño aprobado: D81, «Propuesta B · Minimalista». Este documento sustituye, para el agente, a `inventario_interfaz_B.md`, `IB_interfaz_b.md`, `GUIA_INTERFAZ_B.md` y al lienzo HTML.

## 0. Antes de empezar

- Aplicar `GameMolde_SH4b_SH6b.zip` siguiendo su `INTEGRAR.md` (tres parches, un commit cada uno). Añade «Color de la línea», «Línea en la cara», «Luz en la cara», «Sombra en la cara» y «Brillo del pelo», que ya están colocados en el reparto de este documento.
- Todo el código nuevo va en `godot/app/`. `addons/creador/` no se toca.
- Leer solo: este documento, `tema/theme_builder.gd`, `tema/tokens.gd` y los archivos que nombre cada paso.
- Cada paso: propuesta → OK → código → pruebas (cada prueba nueva con su control negativo: romper, ver `FALLO`, deshacer) → informe. No pasar al siguiente sin OK. Ningún límite de prueba se cambia sin aprobación.
- Ante una duda de aspecto, preguntar.

## 1. Reglas fijas

1. La vista 3D ocupa toda la ventana; todo flota encima sin tapar al personaje entero (pies incluidos), también a 1280×720.
2. Cada función vive en **un solo sitio**. Nada se quita. Si un control del inventario falta o sale dos veces, es un fallo.
3. Las secciones del panel empiezan **siempre cerradas** al cambiar de herramienta, de parte o al volver a desplegar el panel. El panel no guarda estado abierto. Única excepción: resultados de «Buscar».
4. Nombre a la vista ≤ 12 caracteres (≤ 16 en la barra). Nombre largo, insignia de tipo (Forma, Proporción, Por crear) y extremos («Más bajo / Más alto») van en la ayuda.
5. Colores: `casilla_color.gd` + `rueda_color.gd`. Nunca `ColorPickerButton`.
6. PC y Android iguales. En Android la etiqueta sale con pulsación larga; Taller y exportar `.glb` se ocultan según `platform.gd`.
7. Colores de la maqueta → usar el token equivalente de `tokens.gd` (`acento_suave`, `acento_texto`, `acento_linea`…). Los tokens y componentes de `GUIA_INTERFAZ.md` §3–§4 siguen valiendo; sus §1–§2 quedan sustituidas.

## 2. Medidas

| Pieza | Medidas y comportamiento |
| --- | --- |
| Arriba izq. | ☰ (40×40) + nombre del archivo, con • si hay cambios sin guardar |
| Arriba der. | Deshacer, Rehacer, **Exportar** (botón principal). Nada más arriba |
| Barra izquierda | 56 px de ancho, botones 44×44, a 16 px del borde, centrada en vertical. Alto máx. = vista − 144 px. `ScrollContainer` vertical sin barra visible; ▴/▾ cuando hay más (cada pulsación 180 px); rueda y dedo desplazan. Botón activo: `acento_suave` + `acento_texto`. Separador entre grupos |
| Etiqueta de la barra | Propia (no tooltip de Godot: el scroll la recorta), en la capa superior, a la derecha del botón: nombre en negrita, ayuda, atajo. Fondo claro. Sale con ratón, con Tab y con pulsación larga. Nunca se sale de la ventana |
| Panel derecho | 300 px, a 16 px del borde y 72 px de arriba, alto según contenido (máx. vista − 144 px). Cabecera: título, ↺ «Restablecer esta parte», 🔍 «Buscar en todo», — «Plegar». Chips de partes (pasan a 2.ª línea si no caben). Secciones con desplazamiento. Plegado = pastilla «Herramienta · Parte ▾» |
| Sección plegable | Cabecera 36 px: ▸/▾, título, número de ajustes |
| Fila de deslizador | 30 px: nombre 84 px, barra rellena desde el neutro con marca del neutro, número editable. Doble clic en el nombre = neutro. ↺ solo al pasar el ratón. Con Simetría, izq./der. en una sola fila |
| Fila de color | Nombre, código hex, casilla redonda 26 px con el color elegido; anillo `acento_linea` mientras su rueda está abierta |
| Opciones de 2–5 valores | Chips. Más de 5: lista desplegable |
| Menús (☰, Azar, Simetría, Ver) | Junto a su botón, nunca fuera de la ventana. Esc o clic fuera los cierran. Los de tipo menú no cambian la herramienta activa |
| Rueda de color | 300 px, en la capa superior, junto a su casilla sin taparla ni salirse de la ventana |
| Pastilla de abajo | Frente, ¾, Perfil, Espalda, Cara · Espejo, Girar · «Animación ▾» · ▶ Probar huesos |
| Abajo izq. | «1,75 m · 7,2 cabezas · N triángulos · Medidas e informe ▸» |
| Capa | `mouse_filter = IGNORE` en todo lo vacío (no robar el arrastre de cámara) |

## 3. HTML de la interfaz elegida

Extraído del lienzo. Lenguaje de plantilla: `{{x}}` = valor, `<sc-if>` = condicional, `<sc-for>` = bucle. Es la referencia visual y de contenido; en Godot se reproduce con nodos.

### 3.1 Ventana (1440×900; a 1280×720 es la misma con la barra desplazable)

```html
<div data-gmroot="1" style="position: relative; width: {{W}}px; height: {{H}}px; overflow: hidden; background: radial-gradient(ellipse 55% 70% at 50% 46%, #2B2640, #14121B); color: #F2F0FA; font-family: Nunito, system-ui, sans-serif; font-size: 13px">
<!-- VISTA 3D: personaje (isFig) -->
<!-- VISTA 3D: pieza del Taller (isTaller) -->
<!-- VISTA 3D: vista previa del material (isMat) -->
<div style="position: absolute; top: 16px; left: 16px; display: flex; align-items: center; gap: 10px">
<button sc-camel-on-click="{{openArchivo}}" aria-label="Menú" title="Archivo y ajustes" style="width: 40px; height: 40px; border-radius: 12px; background: rgba(30,27,41,.88); border: 1px solid #36314A; box-shadow: 0 6px 24px rgba(0,0,0,.35); color: #F2F0FA; display: grid; place-items: center; cursor: pointer"><svg width="20" height="20" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16"></path></svg></button>
<span style="font-size: 13px; font-weight: 700; color: #C3BED6">ana.gmolde <span style="color: #8F7DFF">•</span></span>
</div>
<div style="position: absolute; top: 16px; right: 16px; display: flex; align-items: center; gap: 6px; padding: 4px; border-radius: 14px; background: rgba(30,27,41,.88); border: 1px solid #36314A; box-shadow: 0 6px 24px rgba(0,0,0,.35)">
<button aria-label="Deshacer" title="Deshacer (Ctrl+Z)" class="gh" style="width: 34px; height: 34px; border: 0; border-radius: 10px; background: none; color: #C3BED6; display: grid; place-items: center; cursor: pointer"><svg width="20" height="20" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 14 4 9l5-5"></path><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"></path></svg></button>
<button aria-label="Rehacer" title="Rehacer (Ctrl+Y)" class="gh" style="width: 34px; height: 34px; border: 0; border-radius: 10px; background: none; color: #C3BED6; display: grid; place-items: center; cursor: pointer"><svg width="20" height="20" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m15 14 5-5-5-5"></path><path d="M20 9H9.5a5.5 5.5 0 0 0 0 11H13"></path></svg></button>
<button sc-camel-on-click="{{openExport}}" title="Exportar .glb (Ctrl+E)" style="height: 34px; padding: 0 14px; border: 0; border-radius: 10px; background: #6A55E0; color: #fff; font: inherit; font-weight: 800; cursor: pointer">Exportar</button>
</div>
<nav aria-label="Herramientas" sc-camel-on-mouse-enter="{{railCheck}}" style="position: absolute; top: 50%; left: 16px; transform: translateY(-50%); max-height: calc(100% - 144px); width: 56px; display: flex; flex-direction: column; border-radius: 16px; overflow: hidden; background: rgba(30,27,41,.88); border: 1px solid #36314A; box-shadow: 0 6px 24px rgba(0,0,0,.35)">
<sc-if value="{{railUp}}"><button sc-camel-on-click="{{scrollUp}}" aria-label="Ver herramientas de arriba" style="flex: none; height: 22px; border: 0; border-bottom: 1px solid #36314A; background: #262234; color: #C9C0FF; display: grid; place-items: center; cursor: pointer"><svg width="14" height="14" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 15 6-6 6 6"></path></svg></button></sc-if>
<div ref="{{railRef}}" sc-camel-on-scroll="{{railCheck}}" class="gr" style="flex: 1 1 auto; min-height: 0; overflow-y: auto; scrollbar-width: none; display: flex; flex-direction: column; gap: 4px; padding: 6px">
<sc-for list="{{rail}}" as="b">
<sc-if value="{{b.sep}}"><span style="flex: none; height: 1px; background: #36314A; margin: 4px 6px"></span></sc-if>
<sc-if value="{{b.btn}}"><button sc-camel-on-click="{{b.go}}" sc-camel-on-mouse-enter="{{b.hover}}" sc-camel-on-mouse-leave="{{unhover}}" sc-camel-on-focus="{{b.hover}}" sc-camel-on-blur="{{unhover}}" aria-label="{{b.label}}" aria-describedby="gm-tip" class="gh" style="flex: none; width: 44px; height: 44px; border: 0; border-radius: 12px; background: {{b.bg}}; color: {{b.fg}}; display: grid; place-items: center; cursor: pointer"><svg width="22" height="22" sc-camel-view-box="0 0 24 24" aria-hidden="true"><path d="{{b.d}}" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"></path><path d="{{b.fd}}" fill="currentColor"></path></svg></button></sc-if>
</sc-for>
</div>
<sc-if value="{{railDown}}"><button sc-camel-on-click="{{scrollDown}}" aria-label="Ver más herramientas" style="flex: none; height: 22px; border: 0; border-top: 1px solid #36314A; background: #262234; color: #C9C0FF; display: grid; place-items: center; cursor: pointer"><svg width="14" height="14" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 9 6 6 6-6"></path></svg></button></sc-if>
</nav>
<sc-if value="{{tipOn}}"><div id="gm-tip" role="tooltip" style="position: absolute; left: 82px; top: {{tipY}}; transform: translateY(-50%); z-index: 40; pointer-events: none; display: flex; align-items: center; gap: 10px; padding: 8px 12px; border-radius: 10px; background: #F2F0FA; color: #1E1B29; box-shadow: 0 6px 20px rgba(0,0,0,.45); white-space: nowrap"><span style="position: absolute; left: -5px; top: 50%; width: 10px; height: 10px; margin-top: -5px; background: #F2F0FA; transform: rotate(45deg)"></span><div style="display: flex; flex-direction: column; gap: 1px"><b style="font-size: 13px">{{tipLabel}}</b><span style="font-size: 12px; color: #4F4A66">{{tipDesc}}</span></div><span style="font-size: 12px; font-weight: 800; padding: 2px 7px; border-radius: 6px; background: #E3E0EC; color: #4F4A66">{{tipKey}}</span></div></sc-if>
<sc-if value="{{panelOpen}}">
<section aria-label="Ajustes" style="position: absolute; top: 72px; right: 16px; max-height: calc(100% - 144px); width: 300px; display: flex; flex-direction: column; border-radius: 16px; background: rgba(30,27,41,.94); border: 1px solid #36314A; box-shadow: 0 8px 32px rgba(0,0,0,.45)">
<div style="padding: 12px 12px 8px; display: flex; flex-direction: column; gap: 8px; border-bottom: 1px solid #36314A">
<div style="display: flex; align-items: center; gap: 6px"><h2 style="margin: 0; flex: 1; font-size: 16px; font-weight: 800">{{catLabel}}</h2>
<button aria-label="Restablecer esta parte" title="Restablecer esta parte" class="gh" style="width: 28px; height: 28px; border: 0; border-radius: 8px; background: none; color: #C3BED6; display: grid; place-items: center; cursor: pointer"><svg width="15" height="15" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M3 12a9 9 0 1 0 3-6.7L3 8"></path><path d="M3 3v5h5"></path></svg></button>
<button aria-label="Buscar" title="Buscar en todo" class="gh" style="width: 28px; height: 28px; border: 0; border-radius: 8px; background: none; color: #C3BED6; display: grid; place-items: center; cursor: pointer"><svg width="15" height="15" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="11" cy="11" r="7"></circle><path d="m20 20-3.5-3.5"></path></svg></button>
<button sc-camel-on-click="{{hidePanel}}" aria-label="Plegar el panel" title="Plegar el panel (Tab)" class="gh" style="width: 28px; height: 28px; border: 0; border-radius: 8px; background: none; color: #C3BED6; display: grid; place-items: center; cursor: pointer"><svg width="15" height="15" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M5 12h14"></path></svg></button></div>
<div style="display: flex; flex-wrap: wrap; gap: 4px"><sc-for list="{{subs}}" as="s"><button sc-camel-on-click="{{s.go}}" style="height: 26px; padding: 0 10px; border: 0; border-radius: 999px; background: {{s.bg}}; color: {{s.fg}}; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">{{s.label}}</button></sc-for></div>
</div>
<div class="gs" style="flex: 1 1 auto; min-height: 0; overflow: auto; padding: 4px 12px 12px">
<sc-for list="{{sections}}" as="sec">
<div style="border-bottom: 1px solid #2E2A3D">
<button sc-camel-on-click="{{sec.toggle}}" style="width: 100%; display: flex; align-items: center; gap: 8px; height: 36px; padding: 0 2px; border: 0; background: none; color: #F2F0FA; font: inherit; font-size: 13px; font-weight: 800; cursor: pointer; text-align: left"><span style="display: inline-block; width: 12px; color: #9C97B2; transform: rotate({{sec.rot}})">▸</span><span style="flex: 1">{{sec.title}}</span><span style="font-size: 12px; color: #9C97B2">{{sec.n}}</span></button>
<sc-if value="{{sec.open}}">
<div style="display: flex; flex-direction: column; gap: 2px; padding: 0 0 10px 20px">
<sc-for list="{{sec.rows}}" as="r">
<sc-if value="{{r.isS}}"><div title="{{r.tip}}" style="display: flex; align-items: center; gap: 8px; height: 30px"><span style="width: 84px; color: #C3BED6; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{{r.label}}</span><input type="range" min="0" max="100" value="{{r.v}}" sc-camel-on-change="{{r.set}}" aria-label="{{r.label}}" style="flex: 1; min-width: 0; accent-color: #6A55E0"><span style="width: 26px; text-align: right; font-size: 12px; font-weight: 800; font-variant-numeric: tabular-nums">{{r.v}}</span></div></sc-if>
<sc-if value="{{r.isC}}"><div style="display: flex; align-items: center; gap: 8px; height: 32px"><span style="width: 84px; color: #C3BED6; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{{r.label}}</span><span style="flex: 1; font-size: 12px; color: #9C97B2; font-weight: 700">{{r.hex}}</span><button sc-camel-on-click="{{r.pick}}" aria-label="Elegir color: {{r.label}}" style="width: 26px; height: 26px; border-radius: 50%; border: 2px solid #1E1B29; box-shadow: {{r.ring}}; background: {{r.hex}}; cursor: pointer; padding: 0"></button></div></sc-if>
<sc-if value="{{r.isK}}"><div style="display: flex; align-items: center; gap: 8px; min-height: 32px"><span style="width: 84px; color: #C3BED6">{{r.label}}</span><div style="flex: 1; display: flex; flex-wrap: wrap; gap: 4px"><sc-for list="{{r.opts}}" as="o"><button sc-camel-on-click="{{o.pick}}" style="height: 26px; padding: 0 9px; border: 1px solid {{o.bd}}; border-radius: 999px; background: {{o.bg}}; color: {{o.fg}}; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">{{o.label}}</button></sc-for></div></div></sc-if>
<sc-if value="{{r.isO}}"><div style="display: flex; align-items: center; gap: 8px; height: 32px"><span style="width: 84px; color: #C3BED6">{{r.label}}</span><button class="gh" style="flex: 1; height: 28px; padding: 0 10px; border: 1px solid #4A4462; border-radius: 8px; background: #262234; color: #F2F0FA; font: inherit; font-size: 12px; font-weight: 700; text-align: left; cursor: pointer">{{r.value}} ▾</button></div></sc-if>
<sc-if value="{{r.isA}}"><div style="display: flex; flex-wrap: wrap; gap: 6px; padding: 4px 0"><sc-for list="{{r.acts}}" as="x"><button class="gh" style="height: 28px; padding: 0 10px; border: 1px solid #4A4462; border-radius: 8px; background: #1E1B29; color: #F2F0FA; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">{{x.label}}</button></sc-for></div></sc-if>
<sc-if value="{{r.isG}}"><div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 6px; padding: 4px 0"><sc-for list="{{r.items}}" as="g"><button sc-camel-on-click="{{g.pick}}" title="{{g.label}}" style="height: 74px; padding: 6px 4px; border: 2px solid {{g.bd}}; border-radius: 10px; background: #262234; color: #F2F0FA; font: inherit; font-size: 12px; font-weight: 700; display: flex; flex-direction: column; align-items: center; justify-content: flex-end; gap: 4px; cursor: pointer"><svg width="26" height="30" sc-camel-view-box="0 0 24 28" fill="none" stroke="#9C97B2" stroke-width="1.8" aria-hidden="true"><circle cx="12" cy="7" r="4"></circle><path d="M5 26c0-7 3-11 7-11s7 4 7 11"></path></svg><span style="max-width: 100%; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{{g.label}}</span></button></sc-for><button style="height: 74px; border: 1px dashed #4A4462; border-radius: 10px; background: none; color: #C9C0FF; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">+ Importar</button></div></sc-if>
</sc-for>
</div>
</sc-if>
</div>
</sc-for>
</div>
</section>
</sc-if>
<sc-if value="{{panelClosed}}"><button sc-camel-on-click="{{showPanel}}" style="position: absolute; top: 72px; right: 16px; height: 36px; padding: 0 14px; border-radius: 12px; background: rgba(30,27,41,.88); border: 1px solid #36314A; box-shadow: 0 6px 24px rgba(0,0,0,.35); color: #F2F0FA; font: inherit; font-weight: 700; cursor: pointer">{{catLabel}} · {{subLabel}} ▾</button></sc-if>
<div style="position: absolute; bottom: 16px; left: 50%; transform: translateX(-50%); display: flex; align-items: center; gap: 2px; padding: 4px; border-radius: 999px; background: rgba(30,27,41,.88); border: 1px solid #36314A; box-shadow: 0 6px 24px rgba(0,0,0,.35); white-space: nowrap">
<sc-for list="{{views}}" as="v"><button sc-camel-on-click="{{v.go}}" style="height: 30px; padding: 0 11px; border: 0; border-radius: 999px; background: {{v.bg}}; color: {{v.fg}}; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">{{v.label}}</button></sc-for>
<span style="width: 1px; height: 18px; background: #4A4462; margin: 0 4px"></span>
<sc-for list="{{viewToggles}}" as="v"><button sc-camel-on-click="{{v.go}}" title="{{v.tip}}" style="height: 30px; padding: 0 11px; border: 0; border-radius: 999px; background: {{v.bg}}; color: {{v.fg}}; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">{{v.label}}</button></sc-for>
<span style="width: 1px; height: 18px; background: #4A4462; margin: 0 4px"></span>
<button class="gh" title="Sin animación, clips, Rango de movimiento o Más clips…" style="height: 30px; padding: 0 11px; border: 0; border-radius: 999px; background: none; color: #F2F0FA; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">Animación: ninguna ▾</button>
<button aria-label="Probar huesos" title="Probar huesos" style="width: 30px; height: 30px; border: 0; border-radius: 50%; background: #6A55E0; color: #fff; display: grid; place-items: center; cursor: pointer"><svg width="12" height="12" sc-camel-view-box="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M7 4v16l13-8z"></path></svg></button>
</div>
<button sc-camel-on-click="{{openInfo}}" style="position: absolute; bottom: 20px; left: 16px; height: 26px; padding: 0 10px; border: 0; border-radius: 999px; background: rgba(30,27,41,.7); color: #C3BED6; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">1,75 m · 7,2 cabezas · 26.756 triángulos · Medidas e informe ▸</button>
<sc-if value="{{anyPop}}"><div sc-camel-on-click="{{closeAll}}" style="position: absolute; inset: 0; z-index: 20"></div></sc-if>
<sc-if value="{{menuArchivo}}"><div role="menu" style="position: absolute; top: 64px; left: 16px; z-index: 30; width: 236px; padding: 6px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 12px; box-shadow: 0 12px 36px rgba(0,0,0,.55)"><sc-for list="{{archivo}}" as="m"><sc-if value="{{m.sep}}"><div style="height: 1px; background: #36314A; margin: 4px 6px"></div></sc-if><sc-if value="{{m.item}}"><button role="menuitem" class="gh" style="width: 100%; display: flex; height: 30px; align-items: center; padding: 0 10px; border: 0; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; font-weight: 600; cursor: pointer"><span style="flex: 1; text-align: left">{{m.label}}</span><span style="font-size: 12px; color: #9C97B2">{{m.key}}</span></button></sc-if></sc-for></div></sc-if>
<sc-if value="{{menuAzar}}"><div style="position: absolute; top: {{popY}}; left: 82px; z-index: 30; width: 280px; padding: 12px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 12px; box-shadow: 0 12px 36px rgba(0,0,0,.55); display: flex; flex-direction: column; gap: 10px">
<button style="height: 34px; border: 0; border-radius: 8px; background: #6A55E0; color: #fff; font: inherit; font-weight: 800; cursor: pointer">Nueva tirada</button>
<label style="display: flex; align-items: center; gap: 8px; color: #C3BED6">Atrevimiento<input type="range" sc-camel-default-value="90" style="flex: 1; accent-color: #6A55E0"></label>
<label style="display: flex; align-items: center; gap: 8px; color: #C3BED6">Exageración<input type="range" sc-camel-default-value="50" style="flex: 1; accent-color: #6A55E0"></label>
<div style="display: flex; gap: 6px"><input aria-label="Describir el personaje" placeholder="Describe: mujer alta con cuernos" style="flex: 1; min-width: 0; height: 32px; padding: 0 10px; border-radius: 8px; border: 1px solid #4A4462; background: #262234; color: #F2F0FA; font: inherit"><button style="height: 32px; padding: 0 10px; border: 1px solid #4A4462; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; font-weight: 700; cursor: pointer">Crear</button></div>
<div style="font-size: 12px; font-weight: 800; color: #9C97B2">Fijar (la tirada no las cambia)</div><div style="display: flex; flex-wrap: wrap; gap: 4px"><sc-for list="{{locks}}" as="l"><button sc-camel-on-click="{{l.go}}" style="height: 26px; padding: 0 9px; border: 1px solid {{l.bd}}; border-radius: 999px; background: {{l.bg}}; color: {{l.fg}}; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">{{l.label}}</button></sc-for></div>
</div></sc-if>
<sc-if value="{{menuVer}}"><div style="position: absolute; top: {{popY}}; left: 82px; z-index: 30; width: 220px; padding: 8px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 12px; box-shadow: 0 12px 36px rgba(0,0,0,.55); display: flex; flex-direction: column; gap: 2px">
<div style="font-size: 12px; font-weight: 800; color: #9C97B2; padding: 4px 8px">Ver en la vista</div><sc-for list="{{ver}}" as="o"><label class="gh" style="display: flex; align-items: center; gap: 8px; height: 30px; padding: 0 8px; border-radius: 8px; cursor: pointer"><input type="checkbox" sc-camel-default-checked="{{o.on}}" style="accent-color: #6A55E0"><span>{{o.label}}</span></label></sc-for>
<div style="height: 1px; background: #36314A; margin: 4px 6px"></div><button class="gh" style="height: 30px; padding: 0 8px; border: 0; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; text-align: left; cursor: pointer">Luz de vista previa…</button></div></sc-if>
<sc-if value="{{menuSim}}"><div style="position: absolute; top: {{popY}}; left: 82px; z-index: 30; width: 250px; padding: 8px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 12px; box-shadow: 0 12px 36px rgba(0,0,0,.55); display: flex; flex-direction: column; gap: 2px">
<label class="gh" style="display: flex; align-items: center; gap: 8px; height: 30px; padding: 0 8px; border-radius: 8px; cursor: pointer"><input type="checkbox" checked="{{simOn}}" sc-camel-on-change="{{toggleSim}}" style="accent-color: #6A55E0"><b>Simetría</b></label>
<label class="gh" title="Mover un lado mueve también el otro, sin igualarlos" style="display: flex; align-items: center; gap: 8px; height: 30px; padding: 0 8px; border-radius: 8px; cursor: pointer"><input type="checkbox" style="accent-color: #6A55E0">Mantener la diferencia</label>
<div style="height: 1px; background: #36314A; margin: 4px 6px"></div>
<div style="font-size: 12px; color: #9C97B2; padding: 2px 8px">Si los lados no son iguales:</div>
<div style="display: flex; gap: 6px; padding: 4px 8px"><button class="gh" style="flex: 1; height: 28px; border: 1px solid #4A4462; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">Igualar a izq.</button><button class="gh" style="flex: 1; height: 28px; border: 1px solid #4A4462; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; font-size: 12px; font-weight: 700; cursor: pointer">Igualar a der.</button></div>
</div></sc-if>
<sc-if value="{{menuExport}}"><div role="dialog" aria-label="Exportar personaje" style="position: absolute; top: 64px; right: 16px; z-index: 30; width: 320px; padding: 16px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 12px; box-shadow: 0 12px 36px rgba(0,0,0,.55); display: flex; flex-direction: column; gap: 10px">
<b style="font-size: 15px">Exportar personaje (.glb)</b>
<label style="display: flex; flex-direction: column; gap: 4px; font-size: 12px; font-weight: 700; color: #C3BED6">Archivo<input value="personaje.glb" aria-label="Nombre del archivo" style="height: 32px; padding: 0 10px; border-radius: 8px; border: 1px solid #4A4462; background: #262234; color: #F2F0FA; font: inherit"></label>
<sc-for list="{{expOpts}}" as="o"><label title="{{o.tip}}" style="display: flex; align-items: center; gap: 8px; cursor: pointer"><input type="checkbox" style="accent-color: #6A55E0">{{o.label}}</label></sc-for>
<div style="display: flex; justify-content: flex-end; gap: 8px; margin-top: 4px"><button sc-camel-on-click="{{closeAll}}" style="height: 32px; padding: 0 12px; border: 1px solid #4A4462; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; font-weight: 700; cursor: pointer">Cancelar</button><button style="height: 32px; padding: 0 14px; border: 0; border-radius: 8px; background: #6A55E0; color: #fff; font: inherit; font-weight: 800; cursor: pointer">Exportar</button></div>
</div></sc-if>
<sc-if value="{{menuInfo}}"><div style="position: absolute; bottom: 48px; left: 16px; z-index: 30; width: 300px; padding: 14px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 12px; box-shadow: 0 12px 36px rgba(0,0,0,.55); display: flex; flex-direction: column; gap: 8px">
<b>Medidas</b>
<div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 4px 12px; font-size: 12px; color: #C3BED6"><sc-for list="{{measures}}" as="m"><span>{{m.k}}: <b style="color: #F2F0FA">{{m.v}}</b></span></sc-for></div>
<div style="height: 1px; background: #36314A"></div>
<b>Informe de deformación</b>
<span style="font-size: 12px; color: #C3BED6; line-height: 1.4">Pulsa ▶ (Probar huesos) o elige una animación. Cada aviso trae un botón «Ir a la parte».</span>
</div></sc-if>
<sc-if value="{{wheelOpen}}"><div style="position: absolute; top: 64px; right: 332px; z-index: 30"><dc-import name="Rueda" target="{{wheelLabel}}" hex="{{wheelHex}}" on-change="{{onWheel}}" on-close="{{closeAll}}" hint-size="300px,456px"></dc-import></div></sc-if>
</div>
```

### 3.2 Herramientas y contenido del panel

Estructura: `herramienta: [Título, [[Parte (chip), [[Sección, [filas]]]]]]`.
Filas: `s|Nombre|valor|ayuda` deslizador · `c|Nombre|color` casilla · `k|Nombre|op1,op2` chips · `o|Nombre|valor` desplegable · `a|acción1,acción2` botones · `g|item1,item2` rejilla de tarjetas (+ Importar).
`tools()`: `[id, nombre, ayuda, atajo, trazo del icono, relleno del icono]`; `'-'` = separador de grupo.

```js
  data() {
    return {
      cuerpo: ['Cuerpo', [
        ['Global', [['Plantilla', ['k|Base|Femenino,Masculino,Neutro']], ['Forma', ['s|Altura|50', 's|Complexión|0|De femenino a masculino', 's|Músculo|30', 's|Grasa|40']], ['Malla', ['s|Alisado|0|Suaviza toda la malla']]]],
        ['Cabeza', [['Cabeza', ['s|Tamaño|50', 's|Ancho|50', 's|Alto|50']], ['Cuello', ['s|Largo|50', 's|Grosor|50']]]],
        ['Torso', [['Hombros', ['s|Ancho|50', 's|Altura|50', 's|Músculo|50']], ['Tronco', ['s|Largo|50', 's|Ancho|50', 's|Forma en V|50', 's|Espalda|50|Espalda ancha', 's|Fondo|50']], ['Pecho', ['s|Volumen|50', 's|Firmeza|50', 's|Separación|50', 's|Altura|50']], ['Cintura', ['s|Ancho|50', 's|Altura|50']]]],
        ['Cadera', [['Caderas', ['s|Ancho|50', 's|Fondo|50|Profundidad de las caderas']], ['Glúteos', ['s|Volumen|50', 's|Altura|50', 's|Redondez|50']]]],
        ['Brazos', [['Brazos', ['s|Largo|50', 's|Grosor|50', 's|Músculo|50']], ['Manos', ['s|Tamaño|50', 's|Posición|50']], ['Dedos', ['s|Largo|50', 's|Grosor|50', 's|Separación|50', 's|Pulgar|50']]]],
        ['Piernas', [['Piernas', ['s|Largo|50', 's|Muslo|50', 's|Pantorrilla|50']], ['Pies', ['s|Tamaño|50', 's|Dedos|50', 's|Ancho|50', 's|Largo|50', 's|Tobillo|50']]]],
        ['Piel', [['Color', ['c|Piel|skin', 's|Brillo|40|Brillo de piel: satinado donde da la luz', 's|Calidez|50|Calidez del borde', 's|Translucidez|20', 'o|Material|Piel normal']], ['Rubor', ['s|Cantidad|40|Mejillas, nariz, orejas, hombros, codos, rodillas y nudillos', 'k|Color|Natural,Elegido', 'c|Elegido|blush']], ['Pecas', ['s|Cantidad|0', 's|Tamaño|30', 's|Densidad|50', 'k|Color|Natural,Elegido', 'c|Elegido|freck']], ['Pecas por zona', ['s|Cara|50', 's|Mejillas|50|Nariz y mejillas', 's|Cuello|50', 's|Hombros|50', 's|Pecho|50|Pecho y vientre', 's|Espalda|50', 's|Brazos|50', 's|Manos|50', 's|Piernas|50|Piernas y pies']], ['Tatuajes', ['o|Tatuaje|Tatuaje 1: Rosa', 'a|+ Añadir,Quitar', 'o|Diseño|Rosa', 'k|Tinta|Color,A color', 'c|Tinta|ink', 's|Ancho|30|De 2 a 40 cm', 's|Giro|50', 'k|Espejo|No,Sí|Otra copia en el otro lado', 'a|Volver a su sitio']], ['Piercings', ['o|Piercing|Piercing 1', 'a|+ Añadir,Quitar', 'o|Tipo|Aro', 'o|Punto|Oreja izq.', 'c|Metal|metal', 's|Tamaño|50', 's|Grosor|30|De 0,5 a 4 mm', 's|Giro|50', 'k|Espejo|No,Sí']], ['Mojada', ['k|Tipo|Sudor,Mojada', 's|Cantidad|0']], ['Avanzado', ['k|Sombra|Calculada,Elegida', 'c|Sombra|shade']]]]
      ]],
      cara: ['Cara', [
        ['Forma', [['Cara', ['s|Cuenca plana|0', 's|Boca anime|0', 's|Mandíbula|0|Mandíbula anime', 's|Mentón|0|Mentón anime', 's|Nariz anime|0']], ['Mandíbula', ['s|Ancho|50', 's|Alto|50', 's|Mentón|50|Mentón saliente']]]],
        ['Ojos', [['Forma', ['s|Tamaño|50', 's|Separación|50', 's|Altura|50', 's|Alto|50', 's|Inclinación|50']], ['Editar', ['k|Ojos|Ambos,Izq.,Der.']], ['Iris', ['c|Color|iris', 'c|2.º color|iris2', 's|Cantidad|0|Cuánto se ve el segundo color', 'o|Cómo|Anillo', 's|Rayas|0', 's|Tamaño|50']], ['Pupila', ['o|Forma|Redonda', 's|Tamaño|60|Contraída o dilatada']], ['Brillos', ['o|Estilo|Puntos', 's|Cantidad|70', 's|Tamaño|30', 's|Humedad|0']]]],
        ['Nariz', [['Nariz', ['s|Ancho|50', 's|Largo|50', 's|Fondo|50', 's|Altura|50']]]],
        ['Boca', [['Forma', ['s|Ancho|50', 's|Alto|50', 's|Altura|50', 's|Labio sup.|50|Labio superior', 's|Labio inf.|50|Labio inferior']], ['Labios', ['s|Color|50|Color de labios, sacado del de la piel', 'k|Tono|Natural,Elegido', 'c|Elegido|lips', 's|Brillo|30', 'o|Reparto|Natural']]]],
        ['Orejas', [['Orejas', ['s|Tamaño|50', 's|Forma|50', 's|Despegadas|50', 's|Altura|50', 's|Inclinación|50', 's|Elfo|0']]]],
        ['Cejas', [['Cejas', ['c|Color|brow', 's|Altura|50|Hasta 3 mm', 's|Grosor|50', 's|Largo|50']]]],
        ['Maquillaje', [['Sombra de ojos', ['s|Cantidad|0', 's|Bajo el ojo|0', 's|Rabillo|0', 's|Difuminado|50', 'c|Color|shadow']], ['Delineado', ['s|Arriba|25', 's|Abajo|0', 's|Rabillo|0', 's|Subida|50', 'c|Color|liner']], ['Cara', ['s|Base|0', 's|Tono base|50', 's|Contorno|0', 'o|Forma|Natural', 's|Iluminador|0', 'o|Forma ilum.|Pómulos', 'k|Iluminador|Natural,Elegido', 'c|Elegido|glow', 'o|Forma rubor|Natural']], ['Pintura', ['o|Diseño|Ninguno', 's|Variante|0', 's|Intensidad|100', 's|Grosor|50', 's|Difuminado|0', 'k|Lado|Ambos,Izq.,Der.', 'c|Color|paint']]]],
        ['Gestos', [['Cara', ['k|Gesto|Neutro,Alegría,Enfado,Tristeza,Sorpresa,Guiño izq.,Guiño der.,Parpadeo']], ['Boca', ['k|Vocal|—,A,E,I,O,U']]]]
      ]],
      pelo: ['Pelo', [
        ['Peinado', [['Peinados', ['g|Melena,Casquete,Flequillo']]]],
        ['Color', [['Color', ['c|Base|hair', 'k|Mezcla|Uno,Puntas,Degradado,Mechas', 'c|2.º color|hair2', 's|Dónde|50|Dónde va el segundo color', 's|Suavidad|50']]]],
        ['Brillo', [['Brillo', ['s|Brillo|40|Anillo de brillo donde da la luz']]]],
        ['Material', [['Material', ['o|Zona|Pelo', 'o|Material|Pelo anime', 'a|Abrir en Materiales']]]]
      ]],
      ropa: ['Ropa', [
        ['Prendas', [['Puestas', ['g|Malla,Bomber verde,Shorts,Top negro,Botas']]]],
        ['Largo', [['Largo', ['s|Largo|50|Manga, pernera o falda', 'k|Dobladillo|No,Sí']]]],
        ['Material', [['Zona', ['o|Zona|Tela', 'o|Material|Tela mate', 'c|Color|cloth', 'a|Abrir en Materiales']]]]
      ]],
      extras: ['Extras', [
        ['Piezas', [['Puestas', ['g|Cuernos,Halo,Casco felino,Alas']]]],
        ['Colocar', [['Sitio', ['o|Hueso|Cabeza', 'o|Lado|Delante', 's|Altura|50', 's|Tamaño|50', 'k|Mover|Mover,Girar,Escalar', 'a|Volver a su sitio']]]],
        ['Material', [['Material', ['c|Color|acc', 'o|Zona|Casco', 'o|Material|Metal', 'a|Abrir en Materiales']]]],
        ['Importar', [['Importar', ['a|Importar pieza .glb…']]]]
      ]],
      estilo: ['Estilo', [
        ['Sombreado', [['Sombreado', ['k|Estilo|Anime,Clásico', 's|Suavidad|20', 's|Tono medio|30', 's|Ancho medio|30|Ancho del tono medio']], ['Luz', ['s|Relleno|30|Relleno cálido', 's|Luz cara|30|Luz en la cara', 's|Sombra cara|0|Sombra en la cara']]]],
        ['Contorno', [['Línea', ['s|Grosor|25', 's|En la cara|60', 's|Tinte|0|0: línea negra; 1: del color de cada zona']], ['Color por zona', ['c|Cuerpo|lnBody', 'c|Cara|lnFace', 'c|Manos|lnHands', 'c|Pelo|lnHair', 'c|Ropa|lnCloth']]]],
        ['Brillos', [['Brillos', ['s|Borde|15|Brillo de borde', 's|Ancho|30', 's|Contraluz|0', 's|Nítido|0|Contraluz nítido', 's|Cara|0|Brillos de cara']]]]
      ]],
      pose: ['Pose', [
        ['Poses', [['Biblioteca', ['g|Reposo,Pose T,En jarra,Saludo']], ['Pose', ['a|Pose de reposo,Copiar la pose', 'o|Guardar|Nombre de la pose…']], ['Mezcla', ['o|Pose A|Reposo', 'o|Pose B|Saludo', 's|Mezcla|0']]]],
        ['Huesos', [['Hueso', ['o|Hueso|Cabeza', 's|Eje X|50', 's|Eje Y|50', 's|Eje Z|50', 'a|Restablecer hueso']], ['Espejo', ['a|Completo,Izq. → der.,Der. → izq.']], ['Bloquear', ['k|Partes|Cabeza,Brazos,Manos,Piernas']]]],
        ['Manos', [['Izquierda', ['k|Gesto|—,Puño,Abierta,Señalar,Paz']], ['Derecha', ['k|Gesto|—,Puño,Abierta,Señalar,Paz']]]],
        ['Escena', [['Elementos', ['o|Elemento|Personaje: Ana', 'a|+ Objeto,+ Personaje…,Quitar', 'o|Objeto|Esfera', 's|Tamaño|50']], ['Fondo', ['o|Fondo|Degradado', 's|Opacidad|100', 's|Cuadro (m)|50', 'a|Imagen de referencia…']], ['Cámara', ['k|Vista|Perspectiva,Ortográfica', 's|Lente|50', 'k|Rejilla|No,Sí', 'k|En la foto|No,Sí']]]],
        ['Luces', [['Luces', ['o|Modo|Estudio', 'o|Animación|Quieta', 'o|Luz|Luz 1', 'a|+ Añadir luz,Quitar luz', 'c|Color|light', 'k|Mover|Fija,Arrastrando']]]],
        ['Foto', [['Imagen', ['o|Dibujo|Normal', 'o|Tamaño|2× la vista', 'o|Formato|PNG']], ['Guardar', ['a|Imagen,Capas PNG,Capas .ora,Hoja de giro,Hoja de expresiones,Giro animado']]]]
      ]],
      taller: ['Taller de piezas', [
        ['Crear', [['Nueva', ['g|Espada,Desde imagen']]]],
        ['Espada', [['Modelo', ['o|Modelo|Elegir modelo…']], ['Hoja', ['s|Largo|60', 's|Ancho|20', 's|Grosor|10']], ['Proporción', ['s|Punta|50', 's|Guarda|50', 's|Mango|50', 's|Pomo|50', 's|Base pomo|50']], ['Forma', ['s|Lados|30', 'o|Pivote|Mango']], ['Colores', ['c|Hoja|blade', 'c|Guarda|guard', 'c|Mango|grip']]]],
        ['Desde imagen', [['Imagen', ['a|Elegir PNG…', 'k|Derechos|No,Sí|Tengo derecho a usar esta imagen']], ['Forma', ['s|Altura|50', 's|Grosor|20', 's|Simplificar|30', 'k|Reflejar|X,Y', 'k|Fondo|Normal,Invertir|Usar como pieza lo que ahora es fondo']], ['Color', ['k|Textura|No,Sí|Usar el dibujo como textura', 'c|Pieza|piece', 'c|Zona 1|z1', 'c|Zona 2|z2']]]],
        ['Biblioteca', [['Guardadas', ['g|Espada corta,Halo']], ['Pieza', ['a|Generar,Guardar…,Equipar,Exportar,Duplicar,Eliminar,Volver al inicio']]]]
      ]],
      materiales: ['Materiales', [
        ['Biblioteca', [['De serie', ['g|Tela mate,Cuero,Metal,Cristal,Látex,Neón']], ['Míos', ['g|Metal (mío)']], ['Acciones', ['a|Duplicar,Volver al de serie,Importar…']]]],
        ['Editar', [['Principal', ['c|Color|mat', 's|Brillo|50|Tamaño del brillo', 's|Fuerza|50|Fuerza del brillo', 's|Transparencia|0']], ['Más', ['s|Metal|0', 's|Borde|10|Borde de luz', 's|Emisión|0', 's|Suavidad|50']], ['Pelaje', ['s|Capas|0', 's|Largo|50', 's|Densidad|50']], ['Textura', ['o|Textura|Ninguna', 's|Fuerza|50', 's|Tamaño|50']], ['Vista previa', ['o|Forma|Esfera']]]]
      ]]
    };
  }
  tools() {
    const C = (cx, cy, r) => `M${cx + r} ${cy}a${r} ${r} 0 1 1-${2 * r} 0a${r} ${r} 0 1 1 ${2 * r} 0`;
    return [
      ['cuerpo', 'Cuerpo', 'Forma, proporciones y piel', 'Alt+1', C(12, 5, 2.6) + 'M8 21l1.5-7L7 9.5h10L14.5 14 16 21', ''],
      ['cara', 'Cara', 'Forma, ojos, nariz, boca, orejas, maquillaje y gestos', 'Alt+2', C(12, 12, 8.5) + 'M9.5 15.5c1.4 1 3.6 1 5 0', C(9, 11, 1) + C(15, 11, 1)],
      ['pelo', 'Pelo', 'Peinado, color, brillo y material', 'Alt+3', 'M5 14c0-5 3-9 7-9s7 4 7 9M5 14c0 3 1 5 2 6M19 14c0 3-1 5-2 6M8 9c2 1 6 1 8-1', ''],
      ['ropa', 'Ropa', 'Prendas, largo y material', 'Alt+4', 'M8 4 4 7l2 4 2-1v10h8V10l2 1 2-4-4-3c-.5 1.5-2 2.5-4 2.5S8.5 5.5 8 4z', ''],
      ['extras', 'Extras', 'Accesorios: colocar, material e importar', 'Alt+5', 'M12 3l2.4 5 5.6.8-4 3.9.9 5.5L12 15.6 7.1 18.2l.9-5.5-4-3.9 5.6-.8z', ''],
      ['estilo', 'Estilo', 'Sombreado, contorno y brillos', 'Alt+6', C(12, 12, 8.5), 'M12 3.5a8.5 8.5 0 0 0 0 17z'],
      ['pose', 'Pose', 'Poses, huesos, manos, escena, luces y foto', 'Alt+7', C(12, 4.5, 2.2) + 'M12 7.5v7M12 9l5-4M12 9l-5 2M12 14.5l-3 6M12 14.5l3 6', ''],
      '-',
      ['taller', 'Taller de piezas', 'Crea piezas propias: espadas, desde imagen…', 'Alt+8', 'M12 3l8 4.5v9L12 21l-8-4.5v-9zM12 12l8-4.5M12 12 4 7.5M12 12v9', ''],
      ['materiales', 'Materiales', 'Biblioteca y editor de materiales', 'Alt+9', C(12, 12, 8.5) + 'M3.5 12c3 2.2 14 2.2 17 0', C(9, 8, 1.6)],
      '-',
      ['azar', 'Azar', 'Tirada, atrevimiento, describir y fijar', 'Alt+R', 'M7 3h10a4 4 0 0 1 4 4v10a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4V7a4 4 0 0 1 4-4z', C(8.5, 8.5, 1.2) + C(15.5, 8.5, 1.2) + C(8.5, 15.5, 1.2) + C(15.5, 15.5, 1.2)],
      ['sim', 'Simetría', 'Dos lados a la vez, mantener la diferencia, igualar', 'Alt+X', 'M12 3v18M8 7 4 12l4 5M16 7l4 5-4 5', ''],
      ['ver', 'Ver', 'Prenda base, límites, zonas, rejilla y luz', 'Alt+V', 'M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z' + C(12, 12, 3), '']
    ];
  }
```

Menús, exportar, medidas y Ver (de la misma maqueta):

```js
archivo: ['Nuevo… Ctrl+N','Abrir… Ctrl+O','Guardar Ctrl+S','Guardar como…','Ejemplos ▸', '—',
          'Copiar código','Pegar código','Exportar en lote…', '—',
          'Ajustes…','Tema claro/oscuro','Atajos F1','Licencias']
ver:     ['Prenda base' (on),'Límites de giro' (on),'Mostrar las zonas','Rejilla en el suelo',
          'Elegir parte tocando el cuerpo' (on), '—', 'Luz de vista previa…']
azar:    ['Nueva tirada', Atrevimiento (90), Exageración (50), Describir + 'Crear',
          'Fijar (la tirada no las cambia)': Global, Cabeza, Torso, Cadera, Brazos, Piernas, Cara]
sim:     ['Simetría', 'Mantener la diferencia' (ayuda: mover un lado mueve el otro sin igualarlos),
          'Si los lados no son iguales:' 'Igualar a izq.', 'Igualar a der.']
export:  'Exportar personaje (.glb)': Archivo [personaje.glb],
          Para Blender (Huesos sin los ejes del perfil y solo el .glb),
          Optimizado para juego (Una malla, un material y un atlas),
          Zonas de daño (Una forma de choque por zona),
          Borrar la piel tapada (Quita la piel que tapa la ropa ceñida, nunca cara ni manos),
          Cancelar / Exportar
medidas: Altura, Cabezas, Envergadura, Pierna, Hombros, Cintura, Volumen, Huesos (+ triángulos)
          + 'Informe de deformación' con «Ir a la parte» en cada aviso
vistas:  Frente, ¾, Perfil, Espalda, Cara · Espejo (solo para mirar) · Girar (la cámara gira sola)
animación: Sin animación, clips, Rango de movimiento, Más clips…
```

### 3.3 Rueda de color

```html
<div sc-camel-tab-index="0" sc-camel-on-key-down="{{onKey}}" style="width: 300px; box-sizing: border-box; padding: 14px 16px 16px; background: #1E1B29; border: 1px solid #4A4462; border-radius: 16px; box-shadow: 0 12px 36px rgba(0,0,0,.55); color: #F2F0FA; font-family: Nunito, system-ui, sans-serif; display: flex; flex-direction: column; gap: 12px; outline: none">
<div style="display: flex; align-items: center; gap: 8px">
<span style="width: 10px; height: 10px; border-radius: 50%; background: {{hex}}; box-shadow: 0 0 0 1px #4A4462"></span>
<b style="font-size: 14px; flex: 1; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">Color · {{target}}</b>
<button aria-label="Cerrar" title="Cerrar (Esc)" sc-camel-on-click="{{close}}" style="width: 32px; height: 32px; border: 0; border-radius: 8px; background: #262234; color: #F2F0FA; display: grid; place-items: center; cursor: pointer"><svg width="16" height="16" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"></path></svg></button>
</div>
<div style="display: flex; justify-content: center">
<div sc-camel-on-pointer-down="{{down}}" sc-camel-on-pointer-move="{{move}}" sc-camel-on-pointer-up="{{up}}" role="slider" aria-label="Tono y saturación" aria-valuetext="{{hex}}" style="position: relative; width: 190px; height: 190px; border-radius: 50%; cursor: crosshair; touch-action: none; background: radial-gradient(closest-side, #ffffff, rgba(255,255,255,0)), conic-gradient(#ff0000, #ffff00, #00ff00, #00ffff, #0000ff, #ff00ff, #ff0000); box-shadow: 0 0 0 1px #4A4462">
<div style="position: absolute; inset: 0; border-radius: 50%; background: #000; opacity: {{dark}}; pointer-events: none"></div>
<span style="position: absolute; left: {{hx}}; top: {{hy}}; width: 18px; height: 18px; margin: -9px 0 0 -9px; border-radius: 50%; border: 2px solid #fff; background: {{hex}}; box-shadow: 0 0 0 1px rgba(0,0,0,.6), 0 2px 6px rgba(0,0,0,.5); pointer-events: none"></span>
</div>
</div>
<label style="display: flex; flex-direction: column; gap: 6px; font-size: 12px; font-weight: 700; color: #C3BED6">Brillo
<input class="gm-val" type="range" min="0" max="100" value="{{vPct}}" sc-camel-on-change="{{onV}}" style="background: linear-gradient(to right, #000000, {{pure}})">
</label>
<div style="display: flex; align-items: center; gap: 10px">
<div title="Antes / ahora" style="display: flex; width: 56px; height: 30px; border-radius: 8px; overflow: hidden; box-shadow: 0 0 0 1px #4A4462"><span style="flex: 1; background: {{orig}}"></span><span style="flex: 1; background: {{hex}}"></span></div>
<label style="flex: 1; display: flex; align-items: center; gap: 6px; height: 32px; padding: 0 10px; border-radius: 8px; background: #262234; border: 1px solid #4A4462; font-size: 13px; color: #9C97B2">#<input aria-label="Código del color" value="{{hexText}}" sc-camel-on-change="{{onHex}}" sc-camel-max-length="7" style="width: 100%; border: 0; background: none; outline: none; color: #F2F0FA; font: inherit; font-weight: 700; text-transform: uppercase"></label>
<button aria-label="Cuentagotas" title="Cuentagotas: toma un color de la vista" style="width: 32px; height: 32px; border: 1px solid #4A4462; border-radius: 8px; background: #262234; color: #C3BED6; display: grid; place-items: center; cursor: pointer"><svg width="16" height="16" sc-camel-view-box="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m14 7 3 3"></path><path d="M5 19l1-4 8.5-8.5a2.1 2.1 0 0 1 3 3L9 18z"></path><path d="m15 4 5 5"></path></svg></button>
</div>
<div style="display: flex; flex-wrap: wrap; gap: 8px">
<sc-for list="{{swatches}}" as="s"><button aria-label="{{s.c}}" title="{{s.c}}" sc-camel-on-click="{{s.pick}}" style="width: 22px; height: 22px; border-radius: 50%; border: 2px solid #1E1B29; box-shadow: 0 0 0 1px #4A4462; background: {{s.c}}; cursor: pointer; padding: 0"></button></sc-for>
</div>
<div style="display: flex; align-items: center; gap: 8px">
<button sc-camel-on-click="{{reset}}" style="height: 32px; padding: 0 12px; border: 1px solid #4A4462; border-radius: 8px; background: none; color: #F2F0FA; font: inherit; font-size: 13px; font-weight: 700; cursor: pointer">Volver al anterior</button>
<span style="flex: 1"></span>
<button sc-camel-on-click="{{close}}" style="height: 32px; padding: 0 16px; border: 0; border-radius: 8px; background: #6A55E0; color: #fff; font: inherit; font-size: 13px; font-weight: 800; cursor: pointer">Listo</button>
</div>
<div style="font-size: 12px; color: #9C97B2; text-align: center">Esc o un clic fuera también la cierran</div>
</div>
```

```js
  toHsv(hex) {
    const n = parseInt((hex || '#F2C7AD').slice(1), 16);
    const r = ((n >> 16) & 255) / 255, g = ((n >> 8) & 255) / 255, b = (n & 255) / 255;
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn;
    let h = 0;
    if (d) h = mx === r ? ((g - b) / d) % 6 : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return { h: (h * 60 + 360) % 360, s: mx ? d / mx : 0, v: mx };
  }
  toHex(h, s, v) {
    const f = (k) => { const x = (k + h / 60) % 6; return v - v * s * Math.max(0, Math.min(x, 4 - x, 1)); };
    return '#' + [f(5), f(3), f(1)].map((c) => Math.round(c * 255).toString(16).padStart(2, '0')).join('').toUpperCase();
  }
// Disco: tono = ángulo (rojo arriba, sentido horario), saturación = radio. Brillo = barra aparte.
// Colores rápidos: #F2C7AD #D9A07E #A8714F #6B4430 #2E1F1A #9AA7C7 #7A4BD6 #E2477A + recientes.
// Cuentagotas: toma el píxel de la vista 3D bajo el ratón.
```

## 4. Dónde va cada cosa

### 4.1 Lo que sale de la ventana actual

| Ahora | En B |
| --- | --- |
| Nuevo… (pantalla de inicio: Femenino, Masculino, Neutro, Aleatorio, Recientes, Abrir…, «Mostrar al arrancar») | ☰ › Nuevo… (la misma pantalla) |
| Abrir…, Guardar…, Ejemplos | ☰ › Abrir…, Guardar, Guardar como…, Ejemplos ▸ |
| Más ▾: Copiar código, Pegar código, Exportar en lote… | ☰ |
| Más ▾: Materiales | Barra › Materiales |
| Más ▾: Licencias, Ajustes, Comandos, sol/luna | ☰ › Licencias, Ajustes…, Atajos (F1), Tema claro/oscuro |
| Deshacer, Rehacer | Arriba der. |
| Exportar .glb | Arriba der. › diálogo de exportar |
| Pestaña «Taller de Assets» | Barra › Taller de piezas |
| Pestaña «Estudio» | Barra › Pose |
| Barra de estado (informe, altura, cabezas, envergadura, pierna, hombros, cintura, volumen, triángulos, huesos) | Abajo izq. › «Medidas e informe ▸» |
| Informe de deformación bajo la vista | «Medidas e informe ▸» |
| Vistas, Espejo, Girar | Pastilla de abajo (+ vista Cara) |
| Probar huesos, lista de animaciones | Pastilla de abajo: «Animación ▾» y ▶ |
| Expresiones y vocales | Cara › Gestos |
| Casillas «Límites» y «Prenda base» | Ver › Límites de giro, Prenda base |
| Mostrar u ocultar las zonas | Ver › Mostrar las zonas |
| Pestaña Género | Cuerpo › Global › Plantilla |
| Silueta y lista de 14 zonas | Chips de partes + clic en el cuerpo (Ver › Elegir parte tocando el cuerpo) |
| «Fijar» en cada zona | Azar › Fijar |
| Atrevimiento, Repetir tirada, Exageración, Describir + Aplicar | Azar |
| Botón «<» de plegar | — del panel |
| Aviso de simetría (`symmetry_dialog.gd`) | Menú Simetría |
| Restablecer ojos / Restablecer acabado | ↺ del panel |
| `material_editor.gd` (diálogo) | Herramienta Materiales; la vista muestra la forma de vista previa |

Desde Estilo se mueven: piel, rubor, pecas, tatuajes, piercings, piel mojada, material de piel y sombra avanzada → Cuerpo › Piel; labios, cejas, maquillaje y pintura facial → Cara; brillo del pelo → Pelo › Brillo. Desplegables de `pieces_panel.gd`: «Colores ▸» → Color, «Largo ▸» → Largo, «Zonas ▸» (+ «Editar») → Material, «Ajustar ▸» → Colocar. «Ojos iguales» + lado → chips Ambos/Izq./Der. Humedad: una sola fila, en Ojos › Brillos.

### 4.2 Origen de cada parte (mecanismo `sections()`)

Cada panel actual sigue creando sus controles con las mismas señales y el mismo Deshacer, y expone `func sections() -> Array` → `[[id, título, Control], …]`. `herramientas.gd` dice qué ids van en cada parte.

| Herramienta › Parte | Sale de |
| --- | --- |
| Cuerpo › Global…Piernas | `slider_panel.gd` (zonas de `deslizadores.csv`; Global incluye Base/Alisado y la Plantilla de la pestaña Género) |
| Cuerpo › Piel | `finish_panel.gd` (color, rubor, pecas, pecas por zona, mojada, material de piel, avanzado) + `tattoo_panel.gd` + `piercing_panel.gd` |
| Cara › Forma, Nariz, Orejas | `slider_panel.gd` (zonas Cara, Mandíbula, Nariz, Orejas) |
| Cara › Ojos | zona Ojos + `eyes_panel.gd` |
| Cara › Boca | zona Boca + labios de `finish_panel.gd` |
| Cara › Cejas, Maquillaje | `finish_panel.gd` |
| Cara › Gestos | expresiones y vocales de `body_actions.gd` |
| Pelo, Ropa, Extras | `pieces_panel.gd` (+ brillo del pelo de `finish_panel.gd`). Prenda base va en Ver |
| Estilo | lo que queda de `finish_panel.gd` |
| Pose | `studio_panel.gd` |
| Taller de piezas | `taller_assets/workshop_page.gd` |
| Materiales | `material_editor.gd` |

### 4.3 Detalles que la maqueta no enseña y se conservan

- Taller › Biblioteca › Guardar…: nombre, autor, licencia CC0, «Guardar como pieza nueva». Avisa de cambios sin guardar al salir del Taller. La vista del Taller usa la pastilla (Frente, ¾, Perfil).
- Tatuajes: «A color», Ancho 2–40 cm y la colocación actual. Piercings: Grosor 0,5–4 mm.
- Pelo › Peinado y Ropa › Prendas: tarjeta = poner o quitar; nombre completo de la prenda en la ayuda.
- **Ajustes (☰ › Ajustes…)**: General (Tema, Tamaño de la interfaz, Reducir animaciones). Vista 3D (Luz de vista previa: modos; Luz principal: giro, altura, intensidad, color; Contraluz: intensidad, giro, color; Relleno: intensidad, color; Ambiente: resplandor; Rejilla en el suelo; Elegir zona tocando el cuerpo; Mirada: cámara, ratón, al frente; Parpadeo y ojos con vida). «Ver › Luz de vista previa…» abre esta página.
- Se mantienen: avisos al cerrar (Guardar… / Salir sin guardar / Cancelar), recuperar lo no guardado, el • del archivo, buscar un ajuste en todo, restablecer una parte, doble clic en el cuerpo para centrar, Inicio para recentrar, mensajes de error y guardado, todos los atajos, `--autoprueba`, escala de interfaz.
- No se añaden (no existen en el programa): Pelo › Largo y Volumen, Ropa › Holgura, Extras › Fondo y Giro como deslizadores.

### 4.4 Atajos

Alt+1 Cuerpo · Alt+2 Cara · Alt+3 Pelo · Alt+4 Ropa · Alt+5 Extras · Alt+6 Estilo · Alt+7 Pose · Alt+8 Taller de piezas · Alt+9 Materiales · Alt+R Azar · Alt+X Simetría · Alt+V Ver. Teclas 1–4 siguen siendo vistas. Ctrl+N/O/S, Ctrl+Z/Y, Ctrl+E (exportar), F1 (atajos), Tab (plegar panel). Comprobar choques y añadirlos en `commands_dialog.gd`.

## 5. Pasos

### Paso 1 — Casilla y rueda de color

- Crear: `godot/app/rueda_color.gd` (`extends PanelContainer`), `godot/app/casilla_color.gd` (`extends Button`), `pruebas/godot/probar_rueda_color.gd`.
- Modificar: `tema/theme_builder.gd` (≈ línea 150: el cuadro de color del `ColorPickerButton` queda en 0 px; que mida ≥ 18 px) y cada archivo de `grep -rn "ColorPickerButton.new" godot/app`.
- `CasillaColor`: misma API que `ColorPickerButton` usada hoy (propiedad `color`, señales `color_changed(color)` y `popup_closed()`); la sustitución es una línea por panel y Deshacer no cambia.
- `RuedaColor` (§3.3): en la capa superior de la ventana principal (no dentro de diálogos: los popups embebidos no se cierran con clic fuera). Emite `color_changed` en vivo y `closed`. Se cierra con ✕, «Listo», Esc, clic fuera, y al abrir Ajustes o Exportar.
- Prueba: color → HSV → color con error < 1/255; (ángulo, radio) del disco da el color esperado; Esc, ✕ y clic fuera cierran; la casilla toma el color; a 1280×720 la rueda queda dentro; cuadro ≥ 18 px. Control negativo: volver al margen viejo del tema.
- Capturas a 1280×720, 1440×900 y 1920×1080, tema claro y oscuro.

### Paso 2 — Registro de herramientas, barra y panel

- Crear: `godot/app/herramientas.gd`, `godot/app/barra_herramientas.gd`, `godot/app/panel_herramienta.gd`, `godot/app/seccion_plegable.gd`, iconos en `tema/iconos/` (Tabler Icons, MIT, licencia ya en `licencia_tabler.txt`; si un nombre o licencia no se puede comprobar, preguntar), `pruebas/godot/probar_barra_herramientas.gd`, `pruebas/godot/probar_panel_herramienta.gd`.
- Modificar: `commands_dialog.gd` (atajos §4.4), `slider_row.gd` (fila compacta de §2, misma API pública), `CREDITOS.md` si entra un icono de otra fuente.
- `herramientas.gd` es la única lista:

```gdscript
const TOOLS := [
  {"id": "cuerpo", "nombre": "Cuerpo", "ayuda": "Forma, proporciones y piel", "atajo": "Alt+1",
   "icono": "cuerpo", "grupo": "personaje", "tipo": "panel",
   "partes": [["Global", ["plantilla", "forma", "malla"]], ["Cabeza", ["cabeza", "cuello"]], ...],
   "plataformas": ["pc", "android"]},
  ...
]
# grupo: personaje | crear | vista   ·   tipo: panel | menu | interruptor
# orden: Cuerpo, Cara, Pelo, Ropa, Extras, Estilo, Pose · Taller de piezas, Materiales · Azar, Simetría, Ver
# nombres, ayudas y partes: los de §3.2
```

- Barra y panel según §2. Regla de secciones cerradas según §1.3.
- Prueba barra: cada entrada tiene nombre, ayuda, icono que carga y su panel o menú; atajos únicos; a 1440×900 sin flechas; a 1280×720 sale ▾ y al desplazar ▴; con 6 entradas falsas más no pasa del alto máximo; la etiqueta queda dentro. Control negativo: quitar el alto máximo.
- Prueba panel: abrir dos secciones y cambiar de parte → todas cerradas; volver → cerradas; plegar y desplegar → cerradas; fila ≤ 32 px; buscar «tobillo» lleva a Piernas › Pies › Tobillo. Control negativo: guardar el estado abierto.
- Comprobar el estado de los botones después del refresco periódico (`FILE_REFRESH`).

### Paso 3 — Ventana a pantalla completa, menús y exportar

- Crear: `godot/app/capa_vista.gd`, `godot/app/menus_b.gd`, `pruebas/godot/probar_menus_b.gd`.
- Modificar: `main.gd`, `status_bar.gd`, `view_bar.gd`, `body_actions.gd` (diálogo de exportar), `report_section.gd`, `symmetry_dialog.gd` (su lógica pasa al menú); pruebas `probar_ventana.gd`, `probar_barra_superior.gd`, `capturar_ventana.gd`.
- En `main.gd` quitar: `TabContainer` y barra superior de dos filas, panel izquierdo de zonas, informe bajo la vista, barra de estado como fila. La vista ocupa toda la ventana; `capa_vista.gd` pone encima lo de §2 y §3.1.
- Menús (§3.2): cada opción llama **a la misma función que hoy**. Azar › Fijar usa los candados de `RandomRoll`.
- Taller: la vista muestra la pieza; el `BodyEditor` y su historial se conservan (mismo objeto, comprobar identidad); avisos de cambios sin guardar.
- Pose: al entrar se hornea; al salir vuelve el personaje vivo.
- Escala de interfaz al 125 %: el panel no tapa la barra. Si a 1280×720 se tocan, presentar captura y dos alternativas (panel 280 px o barra 48 px).
- Pruebas: ventana a 1280×720 con el personaje entero visible y ninguna capa encima (comparar rectángulos), control negativo: pastilla de 150 px de alto; `probar_menus_b.gd`: cada opción llama a su función, control negativo: desconectar «Exportar en lote…».
- Adaptar las ≈ 50 pruebas que buscan nodos por pestaña (`grep -lE 'top_bar|zone_picker|tabs\.|finish_panel|eyes_panel|piece_panels|studio_panel|slider_panel|status_bar|ColorPickerButton' pruebas/godot/*.gd`).
- Capturas como en el paso 1 + barra desplazada a 1280×720, cada menú y la etiqueta de un botón. Pasar el revisor visual.

### Paso 4 — Reparto de contenidos

Un OK por bloque, en este orden: **a** Cuerpo · **b** Cara · **c** Pelo, Ropa, Extras · **d** Estilo y Pose · **e** Taller y Materiales.

- Modificar: `slider_panel.gd`, `finish_panel.gd`, `eyes_panel.gd`, `pieces_panel.gd`, `studio_panel.gd`, `taller_assets/workshop_page.gd`, `material_editor.gd`, `tattoo_panel.gd`, `piercing_panel.gd`, `zone_picker.gd` y sus pruebas.
- Cada panel expone `sections()` (§4.2). Contenido, nombres cortos y ayudas: §3.2 y §4. Una sección vive en una sola parte.
- `material_editor.gd` deja de ser diálogo.
- Si un control no encaja en ninguna parte o encaja en dos: parar y preguntar con la fila de §4. Si un panel no puede exponer `sections()` sin cambiar su lógica: proponer el cambio mínimo antes.
- Tras cada bloque: Deshacer y señales siguen funcionando; `--autoprueba` en verde.

### Paso 5 — Prueba de inventario, cierre y limpieza

- Crear: `pruebas/godot/datos/inventario_b.json` (filas de §3.2 + §4 como `[herramienta, parte, sección, texto del control]`) y `pruebas/godot/probar_inventario_b.gd`: recorre todas las herramientas, partes y secciones y comprueba que cada control aparece **exactamente una vez**. Control negativo: quitar «Tobillo» o duplicar «Prenda base».
- Capturas finales (estado inicial, cada herramienta, una sección abierta, rueda abierta, barra desplazada a 1280×720, cada menú, etiqueta de un botón) en 1280×720, 1440×900, 1920×1080, claro y oscuro. Entregar solo la ruta y estas preguntas: ¿Se ve el personaje entero? ¿Se entiende cada icono con su etiqueta? ¿La rueda se lee bien? ¿Algo se solapa?
- Proponer borrar (solo con OK): `zone_picker.gd` y `zone_silhouette.gd` si nada los usa, `top_bar.gd`, `diseno/maqueta-v2.html`, §1–§2 de `diseno/GUIA_INTERFAZ.md`.
- Marcar I2–I9 en el listado, D81 como hecha en `ruta/DECISIONES.md`, fila nueva en el registro de `PLAN.md`.

Comandos:

```sh
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_rueda_color.gd)
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_barra_herramientas.gd)
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_panel_herramienta.gd)
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_menus_b.gd)
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_inventario_b.gd)
(ulimit -v 4000000; timeout 120 godot --headless --path godot -- --autoprueba)
```

---

## Orden final

**Cuando la tarea de la interfaz esté terminada** (paso 5 cerrado y capturas aprobadas), crear `diseno/GUIA_CRECER_INTERFAZ.md`: la guía para integrar las funcionalidades y herramientas que se sigan creando. Debe reflejar el código real que quedó (nombres de archivos, funciones y claves de `herramientas.gd`) y contener como mínimo:

1. **Dónde va algo nuevo** (una sola respuesta):

| Lo nuevo… | Va en… |
| --- | --- |
| cambia una parte del personaje | una sección de la herramienta y parte que cambia; si la parte no existe, una parte nueva en esa herramienta |
| crea algo nuevo (piezas, materiales, texturas…) | una herramienta del grupo Crear |
| solo cambia lo que se ve (guías, luces de vista, rejillas) | menú Ver |
| trabaja con archivos o la aplicación | menú ☰ o diálogo de Exportar |
| genera o cambia al azar | menú Azar |
| es una forma nueva de mirar (vista, cámara) | pastilla de abajo |

   Prohibido: botón suelto arriba, pestaña, panel flotante nuevo, segundo sitio para lo mismo. Si no encaja, preguntar antes de proponer.

2. **Herramienta nueva:** entrada en `herramientas.gd` (`id`, `nombre` ≤ 16, `ayuda` una línea, `atajo` libre y añadido a `commands_dialog.gd`, `icono`, `grupo`, `tipo`, `partes`, `plataformas`); icono Tabler (otra fuente: licencia limpia + `CREDITOS.md`); su panel expone `sections()` y no crea ventanas ni menús propios; la barra no se toca. Más de 9 herramientas en personaje+crear: las nuevas sin Alt+número. Más de 8 partes: dividir en dos herramientas.
3. **Característica nueva:** en una sección existente si encaja; si no, sección nueva de título corto. Máx. ≈ 8 controles por sección. Nombres ≤ 12. Deslizador = `slider_row.gd`; color = `casilla_color.gd`; 2–5 opciones = chips; más = desplegable. Empieza cerrada sin código extra. Solo PC o solo Android: marcarlo en `plataformas`.
4. **Al terminar siempre:** filas nuevas en el inventario y en `inventario_b.json`; pasar `probar_inventario_b.gd` y `probar_barra_herramientas.gd`; capturas a 1280×720 con la herramienta abierta y una sección desplegada; si se quitó algo, quitarlo también del inventario con OK. Cada cambio con su ficha (regla 10 de `CLAUDE.md`).
