extends Node
## Reloj del juego: horas (6:00 a 2:00), días y estaciones.
## 1 hora de juego = SEGUNDOS_REALES_POR_HORA segundos reales; el reloj avanza de 10 en 10 minutos.

signal minuto_cambiado(minutos: int)  # cada 10 minutos de juego
signal nuevo_dia(dia: int)
signal hora_limite  # a las 2:00: el jugador se desmaya

const DIAS_POR_ESTACION := 28
const ESTACIONES := ["Primavera", "Verano", "Otoño", "Invierno"]
const HORA_DESPERTAR := 6
const HORA_LIMITE := 26  # las 2:00 del día siguiente
const HORA_AVISO := 24  # medianoche: aviso de que es tarde
const SEGUNDOS_REALES_POR_HORA := 45.0
const PASO_MINUTOS := 10

var dia_total := 1
## Minutos desde las 0:00 del día de juego. Pasa de 1440 después de medianoche.
var minutos := HORA_DESPERTAR * 60
## Si está en pausa no corre el reloj (menús, diálogos, transición de dormir).
var pausado := false

var _acumulado := 0.0
var _limite_emitido := false


func _process(delta: float) -> void:
	if pausado:
		return
	_acumulado += delta * 60.0 / SEGUNDOS_REALES_POR_HORA
	while _acumulado >= PASO_MINUTOS:
		_acumulado -= PASO_MINUTOS
		avanzar_minutos(PASO_MINUTOS)


func avanzar_minutos(m: int) -> void:
	minutos += m
	minuto_cambiado.emit(minutos)
	if minutos >= HORA_LIMITE * 60 and not _limite_emitido:
		_limite_emitido = true
		hora_limite.emit()


## Hora con decimales y sin saltos (para la iluminación).
func horas_continuas() -> float:
	return (minutos + _acumulado) / 60.0


func texto_hora() -> String:
	@warning_ignore("integer_division")
	var h := (minutos / 60) % 24
	return "%02d:%02d" % [h, minutos % 60]


func dia_de_estacion() -> int:
	return (dia_total - 1) % DIAS_POR_ESTACION + 1


func estacion() -> String:
	@warning_ignore("integer_division")
	return ESTACIONES[((dia_total - 1) / DIAS_POR_ESTACION) % ESTACIONES.size()]


## Pasa al día siguiente a las 6:00. Quien duerme al jugador es GestorDia; esto solo mueve el reloj.
func dormir() -> void:
	dia_total += 1
	minutos = HORA_DESPERTAR * 60
	_acumulado = 0.0
	_limite_emitido = false
	nuevo_dia.emit(dia_total)
	minuto_cambiado.emit(minutos)


func guardar_estado() -> Dictionary:
	return {"dia_total": dia_total}


func cargar_estado(d: Dictionary) -> void:
	dia_total = int(d.get("dia_total", 1))
	minutos = HORA_DESPERTAR * 60
	_acumulado = 0.0
	_limite_emitido = false
	minuto_cambiado.emit(minutos)
