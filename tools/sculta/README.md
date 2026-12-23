# Modelos de Sculta

Cada `.sculta` es el código de un modelo del entorno o de los cultivos. La primera línea dice a qué `.glb` se exporta.

Se usan en lugar de Blender porque Blender estaba ligado a los cuelgues del portátil.

## Regenerar un modelo
Con el servidor MCP de Sculta (desde Claude Code):
1. `tx reset` para vaciar la escena.
2. `eval` con el contenido del archivo, `scene=true` y `out=["assets/entorno/<nombre>.glb"]` (o `assets/cultivos/`).
3. Comprobar que el `.glb` no pesa 0 bytes (pasó una vez tras reiniciar la sesión) y abrir Godot para que lo reimporte.

## Convenciones
- Sculta usa Z arriba y metros. El frente del modelo mira a **-y**, que en Godot es **+z** (hacia la cámara).
- El origen está en el suelo. Para la valla, el poste está en el origen y los travesaños llegan hasta x = 1.
- Un material por pieza con nombre en español. Godot busca algunos por nombre:
  - `tierra.glb`: FarmGrid sustituye su material por el de tierra seca o regada.

## Dónde se usan
- `assets/entorno/`: `scripts/world/decorado.gd` dibuja árboles, rocas, arbustos y valla con MultiMesh. La caja de envío y el puesto los cargan sus propios scripts.
- `assets/cultivos/`: `FarmGrid`. El cultivo maduro se busca por id (`<id>.glb`); si no existe, usa `planta_joven` con una esfera del `color_fruto`.
- `casa.glb` no se usa: la casa de la granja es `assets/edificios/casa_inicial.glb`.
