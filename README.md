# Raíces del Valle

Juego de granja y vida tranquila con fantasía de espíritus. 3D low-poly, Godot 4.7, PC primero.

- Diseño: [`docs/GDD.md`](docs/GDD.md)
- Pendientes y decisiones: [`docs/PENDIENTES.md`](docs/PENDIENTES.md)
- Personajes: [`docs/PIPELINE_PERSONAJES.md`](docs/PIPELINE_PERSONAJES.md)

## Ejecutar
```
godot --path .            # jugar
godot --path . -- demo    # parcela sembrada en todas las etapas (para revisar los visuales)
godot --headless --path . -s tests/test_granja.gd   # prueba del ciclo de cultivo
godot --path . res://scenes/debug/galeria_personajes.tscn -- anim=swing   # galería de personajes
blender -b --python tools/blender/build_personajes.py -- assets/personajes  # regenerar personajes
```

## Controles (M0)
WASD mover · Shift correr · Clic izq. o J usar herramienta · E o clic der. cosechar · 1–3 o rueda cambiar herramienta · Q/R girar cámara · N pasar al día siguiente (temporal, hasta el M1)

## Estructura
```
scenes/            escenas (.tscn)
scripts/autoload/  Controles, EventBus, TimeManager
scripts/farm/      FarmGrid (cuadrícula de cultivo)
scripts/data/      Resources de datos (CropData, ...)
resources/crops/   un .tres por cultivo
tests/             pruebas sin ventana
scripts/personajes/ AparienciaPersonaje y PersonajeModular
assets/personajes/ cuerpos, pelo, ropa y accesorios (.glb generados)
tools/blender/     generadores de modelos
docs/              GDD, pendientes y pipelines
```
