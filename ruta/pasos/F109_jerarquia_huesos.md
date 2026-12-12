# F109 — `probar_exportar` vigila la jerarquía de huesos

> Ficha del 2026-12-12 (nivel: simple).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_exportar` falle si un hueso del `.glb` cuelga de otro padre que el de `SkeletonProfileHumanoid`.
**Hecho cuando:** TODO BIEN con el código de hoy y FALLO con `LeftHand` colgada de `LeftUpperArm` (control de F102).

## 2. Por qué no lo veía

`Compare.bone_errors` compara el `.glb` leído con el esqueleto horneado en memoria: si el horneado ya sale con el padre
mal, los dos coinciden y la prueba sigue en verde. Hace falta compararlo con el perfil, no con la memoria.

## 3. Archivos

- `pruebas/godot/probar_exportar.gd`, en `_compare`: una comprobación más sobre el esqueleto leído del `.glb`, con
  `CharacterChecks._profile_bones` (el núcleo ya la tiene: cada hueso del perfil y con su padre, saltando los que el
  personaje no tiene). Reutilizarla evita una segunda copia de la regla. Se carga como los demás scripts del núcleo.
- **No se tocan:** el núcleo, ningún límite.

## 4. Pruebas

`probar_exportar` TODO BIEN (6 cuerpos: neutro y al azar, en pose T, A y para Blender).
Control negativo (deshecho a mano): en `CharacterBaker._skeleton`, colgar `LeftHand` de `LeftUpperArm` -> salta
«cada hueso con el padre del perfil humanoide» y nombra `LeftHand`.

## Estado

Hecho el 2026-12-12 con el OK del usuario. Con el control negativo solo salta la comprobación nueva (6 FALLOS, uno por
cuerpo, todos con `LeftHand`): las demás seguían en verde, como en F102.
