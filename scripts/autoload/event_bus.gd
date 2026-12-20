extends Node
## Señales globales para que los sistemas no dependan unos de otros.

signal herramienta_cambiada(indice: int, nombre: String)
signal mensaje(texto: String)
signal cultivo_cosechado(cultivo: CropData)
