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
godot --headless --fixed-fps 60 --path . -s tests/test_pueblo.gd   # pruebas: viajes, horarios, diálogos
godot --path . -- nueva pos=200,4 hora=10 zoom=30   # ver el pueblo (está en x=200); hablar=Olaya abre un diálogo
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
scripts/world/pueblo/ Pueblo de Ilwen: decorado, casas (CasaPueblo) y vecinos (Vecino)
scenes/zonas/      una escena por zona (pueblo.tscn)
resources/npcs/    un .tres por vecino: aspecto, horario y frases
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

## Exportar (Windows y Linux)

Necesitas Godot 4.7 en el PATH con sus plantillas de exportación instaladas (Editor → Gestionar plantillas de exportación).

```bash
tools/exportar.sh          # versión final
tools/exportar.sh debug    # versión de pruebas: con consola, tecla N para dormir y argumentos de depuración
```

Deja los ejecutables en `exports/linux/` y `exports/windows/`, y un `.zip` de cada uno en `exports/` (la carpeta no se sube al repo). Cada ejecutable lleva el juego dentro: basta con descomprimir el zip y ejecutarlo. También se puede exportar desde el editor: Proyecto → Exportar.

- Las partidas (3 ranuras, `partida_1.json` a `partida_3.json`) y las opciones (`opciones.cfg`) se guardan en `~/.local/share/godot/app_userdata/Raíces del Valle/` (Linux) o `%APPDATA%\Godot\app_userdata\Raíces del Valle\` (Windows). Es la misma carpeta que usa el editor.
- La versión del juego está en `project.godot` (`config/version`). Al cambiarla, actualiza también la de Windows en `export_presets.cfg`.
- F11 activa y desactiva la pantalla completa. Esc abre la pausa.
- Para probar la granja sin pasar por el menú: `godot --path . res://scenes/main.tscn` (carga la ranura 1; con `-- nueva` empieza de cero).
