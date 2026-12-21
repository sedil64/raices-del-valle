# Pipeline de personajes

Personajes **modulares y generados por código**, a partir del generador de aldeanos de Sky Explorer. Son chibi, poligonales y **sin texturas**. El mismo sistema sirve para el protagonista y para los NPCs.

## Regenerar los modelos
```
blender -b --python tools/blender/build_personajes.py -- assets/personajes            # todo
blender -b --python tools/blender/build_personajes.py -- assets/personajes pelo_mono  # solo una pieza
```
Después basta con abrir Godot (o `godot --headless --path . --import`) para que reimporte.

## Qué se genera

| Carpeta | Archivos | Notas |
|---|---|---|
| `base/` | `cuerpo_a.glb`, `cuerpo_b.glb` | Cuerpo con ropa básica (camisa, pantalón y zapatos), esqueleto y animaciones. Unos 3.200 triángulos |
| `pelo/` | `corto`, `despeinado`, `coleta`, `mono`, `melena`, `trenzas` | Valen para los dos cuerpos |
| `accesorios/` | `sombrero_paja`, `panuelo`, `gafas`, `flor` | Valen para los dos cuerpos |
| `ropa/` | `peto_*`, `chaleco_*`, `vestido_*` | Prendas que van encima, una versión por cuerpo (`_a`, `_b`) |

**Esqueleto común:** `legs` (raíz), `leg.L`/`leg.R`, `body`, `head`, `arm.L`/`arm.R` y `hand.L`/`hand.R`. Las manos sirven para colgar herramientas y armas.

**Animaciones:** `idle`, `walk` y `run` (en bucle); `swing` (azada, hacha, pico o ataque vertical), `water`, `plant`, `slash` (ataque horizontal), `hurt` y `wave`.

## Cómo funciona la personalización
- **Zonas de color.** Cada pieza usa un material fijo (`Palette`, con el color en el vértice) o una zona: `Piel`, `Pelo`, `Ojos`, `Ropa1`, `Ropa2` o `Calzado`. En las zonas el vértice lleva solo un gris de sombreado, y Godot lo multiplica por el color elegido. Así cada zona acepta cualquier color sin generar nada nuevo.
- **Las cejas usan la zona `Pelo`**, así que cambian con el color del pelo. El peto y el chaleco usan `Ropa2` (como el pantalón) y el vestido usa `Ropa1` (como la camisa).
- **Piezas rígidas.** Todo está pesado al 100 % a un solo hueso. Cada pieza suelta es un `.glb` con un objeto por hueso, que se llama como el hueso. En Godot se cuelga con `BoneAttachment3D`, sin tener que compartir el skin.
- La cabeza, el cuello y los hombros están **en el mismo sitio en los dos cuerpos**. Por eso el pelo y los accesorios valen para ambos.

## En Godot
- `AparienciaPersonaje` (Resource) guarda el cuerpo, los colores, el peinado, la ropa y los accesorios. Incluye `aleatoria()` para generar NPCs o hacer pruebas.
- `PersonajeModular` (Node3D, también funciona en el editor) monta el personaje y ofrece `reproducir(anim)` para los bucles y `hacer(anim)` para las acciones de una vez. `ocupado()` indica si hay una acción en curso.
- El protagonista está en `resources/personajes/protagonista.tres` y se usa en `scenes/player.tscn`.
- Para revisar combinaciones: `godot --path . res://scenes/debug/galeria_personajes.tscn -- anim=swing semilla=5`

## Añadir una pieza nueva
1. Escribir la función en `build_personajes.py` (por ejemplo `pelo_afro(k)`) y añadirla a `PEINADOS`, `ACCESORIOS` o `ROPAS`.
2. Usar `Z("Pelo", tono)` y las demás zonas para lo que se pueda personalizar, y `hexc("...")` para los colores fijos.
3. Añadir su id a la lista correspondiente de `AparienciaPersonaje`.
4. Regenerar la pieza y revisarla en la galería.

## Objetos en la mano e iconos
`tools/blender/build_objetos.py` crea cada objeto con el mismo Kit. Saca un `.glb` en `assets/objetos/`, que es una pieza "hand.R" y se cuelga de la mano con `PersonajeModular.sostener()`, y un icono de 128 px en `assets/iconos/`. Cada objeto se modela con el agarre en el origen y el mango hacia delante. Para añadir uno: la función en `OBJETOS`, regenerar y crear su `resources/items/<id>.tres`.

## Personajes especiales
La forastera, los Numen y los enemigos pueden tener un modelo propio (a mano o con Tripo). Si se usa Tripo: exportar sin texturas JPEG y pasar a la paleta de colores.
