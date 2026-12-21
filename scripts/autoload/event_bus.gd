extends Node
## Señales globales para que los sistemas no dependan unos de otros.

signal herramienta_cambiada(indice: int, nombre: String)
signal mensaje(texto: String)
signal cultivo_cosechado(cultivo: CropData)
## Texto de lo que se puede hacer con E ahora mismo ("" = nada).
signal indicacion(texto: String)
## Alguien pide que el jugador duerma (cama, tecla de depuración...).
signal dormir_pedido(desmayo: bool)
