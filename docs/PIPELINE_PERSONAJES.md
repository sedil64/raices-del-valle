# Pipeline de personajes (propuesta)

Objetivo: **2 cuerpos base** (masculino y femenino) que sirvan para el protagonista **y para los NPCs**. La variedad sale de piezas intercambiables y colores, no de modelos nuevos.

## Por qué no basta un modelo de Tripo tal cual
Tripo entrega **una sola malla fusionada con la textura pintada encima**: el pelo, la ropa y la piel son el mismo objeto, y el color está "horneado" en una imagen (a menudo JPEG, el mismo problema que tuvimos en ZERUQ). Con eso no se puede cambiar el peinado ni el color del pelo. Por eso Tripo se usa como **punto de partida** y en Blender se prepara para la personalización.

## Pasos

1. **Concepto.** Una imagen de referencia chibi (unas 3 cabezas de alto) para cada cuerpo, con el mismo estilo, en **pose A**, **sin pelo** (cabeza lisa) y con ropa base ajustada y simple.
2. **Tripo** (de imagen a 3D, con la opción low-poly si está disponible). Se generan 2 modelos:
   - `base_masc` y `base_fem`
   - Por separado, más adelante: peinados, sombreros y accesorios (cada uno en su propia generación).
3. **Blender, limpieza:**
   - Reducir a unos 5–8 mil triángulos por cuerpo.
   - **Quitar la textura** y pasar a **materiales por zona con colores planos**: `Piel`, `Ojos`, `Pelo`, `Ropa_Principal`, `Ropa_Secundaria`, `Calzado`.
   - Separar la ropa base en una malla aparte si se puede, para cambiarla después.
4. **Rig común.** Los dos cuerpos usan **el mismo esqueleto humanoide** (mismos nombres de hueso). En Godot se usa `SkeletonProfileHumanoid` para que **todas las animaciones sirvan para todos**: idle, caminar, correr, usar herramienta, atacar, esquivar y recibir daño (desde Mixamo, que es gratis, o animadas a mano).
5. **Piezas intercambiables** (cada una es un `.glb` aparte):
   - **Pelo:** se pesa al hueso de la cabeza. Meta del MVP: 6 peinados.
   - **Ropa:** se pesa al mismo esqueleto. Meta del MVP: 3 conjuntos.
   - **Accesorios** (sombrero, gafas, bolso, flor en el pelo): sin rig, se cuelgan con `BoneAttachment3D`.
6. **Godot.** Un recurso `AparienciaPersonaje` guarda las elecciones (cuerpo, tono de piel, peinado, color de pelo, ojos, ropa y accesorios). El script `aplicar_apariencia()`:
   - instancia el cuerpo base,
   - coloca las piezas elegidas,
   - cambia los colores por material (`surface_material_override`) o con un shader de recoloreo.
7. **NPCs.** Cada NPC es una `AparienciaPersonaje` más su propio `.tres`. El herrero, la tendera y el resto reutilizan los mismos cuerpos con otro pelo, ropa y colores. Solo los personajes especiales (la forastera y los Numen) tienen un modelo propio.

## Formato de los archivos
- Exportar `.glb` **sin texturas** (solo materiales con color). Si hiciera falta textura, en PNG y nunca en JPEG.
- Carpetas: `assets/personajes/base/`, `assets/personajes/pelo/`, `assets/personajes/ropa/` y `assets/personajes/accesorios/`.

## Mientras tanto
El prototipo usa una cápsula en el nodo `Player/Modelo`. Cuando llegue el cuerpo base, se cambia ese nodo y el código no se toca.
