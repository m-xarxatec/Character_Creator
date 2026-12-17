#!/bin/bash
# Batería de pruebas de GameMolde: lanza una detrás de otra, con sus argumentos y su límite de tiempo.
# Uso: pruebas/bateria.sh <carpeta de logs> [filtro]
#   Guarda <carpeta>/<prueba>.log por prueba y <carpeta>/RESUMEN.txt (OK / FALLO / TIEMPO por prueba).
#   [filtro]: solo las pruebas cuya ruta contiene ese texto (p. ej. "fase_2" o "probar_glb").
# Descubre pruebas/fase_*/probar_*.py (Blender, 600 s) y pruebas/godot/probar_*.gd (Godot sin ventana).
# Godot: tiempo = el «timeout N» del Uso de su cabecera (si no, 120 s; 300 s con ventana). Las de la lista CON_VENTANA
# van con DISPLAY=:1 y 8 GB; las que en su cabecera dicen «--path godot» se lanzan así (usan res:// del programa).
# Excepciones (argumentos y tiempo propios) en las funciones args_godot y limite_blender.
# Se genera solo (si falta): cara_anime.json.
# Antes de las pruebas de glb/normales hacen falta las salidas de probar_exportar.gd y probar_normales_cara.gd.
# probar_retarget va por pruebas/fase_5/probar_overwrite_axis.sh y usa los .glb de probar_exportar y probar_ejes_perfil.
# También con ventana, al final: probar_cara_anime y probar_animacion (copia al_azar.glb de probar_exportar como _anim.glb).
# Pasa si acaba con código 0 y no sale «FALLO» ni «SCRIPT ERROR» («RESULTADO: 0 FALLOS» sí pasa).
# Repaso 2026-12-11: de las 47 que no pasaban por cómo se lanzaban, 46 pasan así; probar_luces también, tras arreglar la prueba (capturaba antes de que la vista se colocara).
# Medidas (2026-12-10): probar_formas_propias 246 s (OK); probar_exportar_datos 1086 s (límite propio de 1500 s).
# F111 (2026-12-12): aquí probar_exportar_datos va con --rapida: 387 s; la larga (sin argumento) se pasa a mano.
raiz=$(cd "$(dirname "$0")/.." && pwd)
logs=${1:?uso: pruebas/bateria.sh <carpeta de logs> [filtro]}
filtro=${2:-}
mkdir -p "$logs" && logs=$(cd "$logs" && pwd)
cd "$raiz" || exit 1
: > "$logs/RESUMEN.txt"

# Pruebas de Godot con argumentos propios: imprime "tiempo|ventana(0/1)|argumentos" (vacío = por defecto)
args_godot() {
  case "$1" in
    probar_glb) echo "120|0|-- $raiz/pruebas/fase_3/salida/t" ;;
    probar_normales_leidas) echo "120|0|-- ../fase_3/salida/normales/cara.glb" ;;
    # Con ventana, más que el timeout de su cabecera (medido 2026-12-11): 308 s, 316 s y 128 s
    probar_maquillaje_cara|probar_materiales_piel) echo "600|1|" ;;
    probar_pelo_ventana) echo "300|1|" ;;
  esac
}
# Pruebas de Godot con ventana (DISPLAY=:1, 8 GB): sin ventana fallan («necesita ventana», «Parameter "t" is null») o se cuelgan
CON_VENTANA=" probar_base_ojo probar_brillo_translucidez probar_capas_estudio probar_capas_ora probar_cara_x7
 probar_contorno_color probar_contorno_ropa_pegada probar_contorno_zona probar_estilo probar_estudio_pestana probar_formatos_vineta probar_foto_estudio probar_giro_animado
 probar_hoja_expresiones probar_hombro_natural probar_iris probar_legibilidad probar_linea probar_linea_ojo probar_luces
 probar_mapa_zonas probar_pintar_zonas_programa probar_maquillaje_cara probar_materiales_piel probar_normales_cara probar_pecas_maquillaje probar_pelo_colores_shader
 probar_pelo probar_pelo_ventana probar_piel probar_piel_mojada probar_piel_transparente_vista probar_pintura_cara probar_prenda_exportada probar_prenda
 probar_referencia_estudio probar_rejilla_estudio probar_semirrealista_pixel probar_tatuajes probar_tela_oscura
 probar_toon_soft probar_valores_estilo probar_variante_t "
# Pruebas de Godot sin ventana que necesitan 8 GB (con 4 GB se quedan sin memoria; F124, 2026-12-16)
MUCHA_MEMORIA=" probar_fisica_faldas "
# Tiempo de una prueba de Godot: el «timeout N» de su cabecera (Uso), o 120 s (300 s con ventana)
tiempo_godot() { local t; t=$(sed -n '1,25{/^#/p}' "$1" | grep -oE 'timeout [0-9]+' | head -1 | cut -d' ' -f2); echo "${t:-$2}"; }
limite_blender() { case "$1" in */probar_exportar_datos.py) echo 1500 ;; *) echo 600 ;; esac; }
# F111: probar_exportar_datos, la versión rápida (la larga se pasa a mano)
args_blender() { case "$1" in */probar_exportar_datos.py) echo "-- --rapida" ;; esac; }

# La maqueta cara_anime.json la leen probar_formas_cara.py y probar_cara_anime.gd: se genera antes (6 s)
if [ ! -f pruebas/fase_3/salida/cara_anime/cara_anime.json ]; then
  (ulimit -v 4000000; timeout 300 blender -b -P blender/cara_anime.py -- pruebas/fase_3/salida/cara_anime/cara_anime.json > "$logs/_preparar_cara_anime.log" 2>&1)
fi

total=0; malas=0
anotar() {  # nombre código segundos
  local estado=OK
  if [ "$2" = 124 ]; then estado=TIEMPO
  elif [ "$2" != 0 ] || grep -E 'FALLO|SCRIPT ERROR' "$logs/$1.log" | grep -qv 'RESULTADO: 0 FALLOS'; then estado=FALLO; fi
  [ "$estado" != OK ] && malas=$((malas+1))
  total=$((total+1))
  printf '%-7s %-45s %4ss\n' "$estado" "$1" "$3" >> "$logs/RESUMEN.txt"
}
correr() {  # nombre tiempo comando...
  local n=$1 t=$2; shift 2
  local ini=$(date +%s)
  (ulimit -v ${MEM:-4000000}; timeout "$t" "$@" > "$logs/$n.log" 2>&1); local rc=$?
  anotar "$n" $rc $(( $(date +%s) - ini ))
}

for f in pruebas/fase_*/probar_*.py; do
  [[ -n $filtro && $f != *$filtro* ]] && continue
  [[ $f == */probar_glb_en_blender.py ]] && continue  # F124: lee los .glb de las de Godot: va después de ellas
  # shellcheck disable=SC2046
  correr "blender_$(basename "$(dirname "$f")")_$(basename "$f" .py)" "$(limite_blender "$f")" blender -b -P "$f" $(args_blender "$f")
done
for f in pruebas/godot/probar_*.gd; do
  [[ -n $filtro && $f != *$filtro* ]] && continue
  n=$(basename "$f" .gd)
  [ "$n" = probar_importado ] && continue   # lo lanza probar_importador.sh
  [ "$n" = probar_cara_anime ] && continue  # necesita ventana: va en la parte con ventana, al final
  [ "$n" = probar_animacion ] && continue   # necesita ventana y un .glb: va en la parte con ventana, al final
  if [ "$n" = probar_retarget ]; then       # sola no encuentra t_con.glb (inf°): la lanza su .sh, tras exportar y ejes_perfil
    correr probar_retarget 1300 sh pruebas/fase_5/probar_overwrite_axis.sh; continue
  fi
  IFS='|' read -r t v a < <(args_godot "$n")
  if [[ " ${CON_VENTANA//$'\n'/ } " == *" $n "* ]]; then
    MEM=8000000 DISPLAY=:1 correr "$n" "${t:-$(tiempo_godot "$f" 300)}" godot --path pruebas/godot -s "$n.gd"
  elif sed -n '1,25{/^#/p}' "$f" | grep -q -- '--path godot'; then  # usan res:// del programa: su cabecera dice --path godot
    correr "$n" "${t:-$(tiempo_godot "$f" 120)}" godot --headless --path godot -s "$raiz/$f"
  else
    m=4000000; [[ $MUCHA_MEMORIA == *" $n "* ]] && m=8000000
    # shellcheck disable=SC2086
    MEM=$m correr "$n" "${t:-$(tiempo_godot "$f" 120)}" godot --headless --path pruebas/godot -s "$n.gd" $a
  fi
done
if [[ -z $filtro || pruebas/fase_3/probar_glb_en_blender.py == *$filtro* ]]; then  # F124: tras probar_exportar y probar_prenda_exportada
  correr blender_fase_3_probar_glb_en_blender 600 blender -b -P pruebas/fase_3/probar_glb_en_blender.py
fi
# Pruebas con ventana (DISPLAY=:1, 8 GB): el driver reserva ~3,5 GB. Miran «free -m» antes si hay otra prueba larga.
if [[ -z $filtro || probar_cara_anime == *$filtro* ]]; then
  MEM=8000000 DISPLAY=:1 correr probar_cara_anime 600 godot --path pruebas/godot -s probar_cara_anime.gd
fi
if [[ -z $filtro || probar_animacion == *$filtro* ]]; then
  # Su .glb sale de probar_exportar.gd (corre antes, arriba). Se copia a pruebas/godot, se importa y se borra al acabar.
  cp pruebas/fase_3/salida/t/al_azar.glb pruebas/godot/_anim.glb 2>/dev/null
  (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot --import > "$logs/_importar_animacion.log" 2>&1)
  MEM=8000000 DISPLAY=:1 correr probar_animacion 120 godot --path pruebas/godot -s probar_animacion.gd -- _anim.glb _anim
  rm -f pruebas/godot/_anim*  # el .glb y lo que el importador extrae (texturas)
fi
if [[ -z $filtro || probar_importador == *$filtro* ]]; then
  correr probar_importador 400 sh pruebas/fase_3/probar_importador.sh
fi
echo "TOTAL $total pruebas, $malas sin pasar" >> "$logs/RESUMEN.txt"
cat "$logs/RESUMEN.txt"
