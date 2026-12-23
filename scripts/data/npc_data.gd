class_name NPCData
extends Resource
## Ficha de un vecino: aspecto, horario y lo que dice.

@export var nombre := ""
@export var oficio := ""
@export var apariencia: AparienciaPersonaje
@export var escala := 1.0
## Hora de inicio -> nombre del Marker3D (en Puntos, dentro del pueblo) donde está desde esa hora.
## Los puntos que empiezan por "Puerta" son su casa: al llegar, entra y deja de verse.
@export var horario: Dictionary[int, String] = {}
## Lo primero que dice en cada sitio: nombre del Marker3D -> frase.
@export var frases_lugar: Dictionary[String, String] = {}
## Conversación general; se van turnando.
@export var frases: Array[String] = []


## Dónde le toca estar a una hora (6 a 26). Antes de la primera entrada sigue en la última.
func lugar_a_las(hora: float) -> String:
	var mejor := -1
	var ultima := -1
	for h in horario:
		ultima = maxi(ultima, h)
		if h <= hora:
			mejor = maxi(mejor, h)
	return horario.get(mejor if mejor >= 0 else ultima, "")
