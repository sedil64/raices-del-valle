extends Node
## Estado del jugador que no depende de la escena: energía y oro.

signal energia_cambiada(actual: float, maxima: float)
signal oro_cambiado(oro: int)

const ENERGIA_INICIAL := 100.0
## Fracción con la que despiertas si te desmayaste.
const RECUPERACION_DESMAYO := 0.5

var energia_max := ENERGIA_INICIAL
var energia := ENERGIA_INICIAL
var oro := 300


func agotado() -> bool:
	return energia <= 0.0


## Gasta energía. Devuelve false si ya estabas agotado (y no gasta).
func gastar(cantidad: float) -> bool:
	if agotado():
		return false
	energia = maxf(energia - cantidad, 0.0)
	energia_cambiada.emit(energia, energia_max)
	return true


func recuperar(fraccion := 1.0) -> void:
	energia = energia_max * fraccion
	energia_cambiada.emit(energia, energia_max)


func cambiar_oro(delta: int) -> void:
	oro = maxi(oro + delta, 0)
	oro_cambiado.emit(oro)


func guardar_estado() -> Dictionary:
	return {"energia": energia, "energia_max": energia_max, "oro": oro}


func cargar_estado(d: Dictionary) -> void:
	energia_max = float(d.get("energia_max", ENERGIA_INICIAL))
	energia = float(d.get("energia", energia_max))
	oro = int(d.get("oro", 300))
	energia_cambiada.emit(energia, energia_max)
	oro_cambiado.emit(oro)
