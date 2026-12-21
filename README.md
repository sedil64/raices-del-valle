# Raíces del Valle

Juego de granja y vida tranquila con fantasía de espíritus. 3D low-poly, Godot 4.7, PC primero.

- Diseño: [`docs/GDD.md`](docs/GDD.md)
- Pendientes y decisiones: [`docs/PENDIENTES.md`](docs/PENDIENTES.md)
- Personajes: [`docs/PIPELINE_PERSONAJES.md`](docs/PIPELINE_PERSONAJES.md)

## Ejecutar
```
godot --path .            # jugar
godot --path . -- nueva   # empezar partida nueva (ignora la guardada)
godot --path . -- demo hora=18   # parcela sembrada en todas las etapas, a la hora que digas
godot --headless --path . -s tests/test_granja.gd   # pruebas: cultivo, reloj, energía, guardado y desmayo
godot --path . res://scenes/debug/galeria_personajes.tscn -- anim=swing   # galería de personajes
blender -b --python tools/blender/build_personajes.py -- assets/personajes  # regenerar personajes
blender -b --python tools/blender/build_objetos.py -- assets                # regenerar objetos e iconos
godot --path . -- nueva zoom=5 sel=0 accion=swing   # depuración: cámara, objeto en mano, animación (también: mochila, hora=18)
```

## Controles
WASD mover · Shift correr · Clic izq. o J usar el objeto seleccionado · E o clic der. interactuar (cosechar, puerta de casa = dormir) · 1–9 o rueda elegir objeto · Tab o I mochila · Q/R girar cámara · N dormir (depuración)

## Partida guardada
Se guarda **al dormir** en `user://partida.json` (en Linux: `~/.local/share/godot/app_userdata/Raíces del Valle/`) y se carga sola al abrir el juego.

## Estructura
```
scenes/            escenas (.tscn)
scripts/autoload/  Controles, EventBus, TimeManager, EstadoJugador, Inventario, SaveManager
scripts/world/     escena principal, GestorDia, DiaNoche, Interactuable
scripts/farm/      FarmGrid (cuadrícula de cultivo)
scripts/data/      Resources de datos (CropData, ...)
scripts/items/     ItemData
resources/crops/   un .tres por cultivo
resources/items/   un .tres por objeto (el nombre del archivo = id)
assets/objetos/    objetos para la mano (.glb)   ·   assets/iconos/  iconos (.png)
tests/             pruebas sin ventana
scripts/personajes/ AparienciaPersonaje y PersonajeModular
assets/personajes/ cuerpos, pelo, ropa y accesorios (.glb generados)
tools/blender/     generadores de modelos
docs/              GDD, pendientes y pipelines
```
