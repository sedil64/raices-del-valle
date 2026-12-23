extends Node
## Señales globales para que los sistemas no dependan unos de otros.

signal mensaje(texto: String)
signal cultivo_cosechado(cultivo: CropData)
## Texto de lo que se puede hacer con E ahora mismo ("" = nada).
signal indicacion(texto: String)
## Alguien pide que el jugador duerma (cama, tecla de depuración...).
signal dormir_pedido(desmayo: bool)
## Se abre o cierra un menú que para el juego (mochila, tienda...).
signal menu_cambiado(abierto: bool)
## Un puesto pide abrir la ventana de tienda con su catálogo (ids de ItemData).
signal tienda_abierta(titulo: String, catalogo: Array[StringName])
## Alguien habla o se lee algo: abre la caja de diálogo con una o más páginas.
signal dialogo_pedido(quien: String, paginas: Array[String])
