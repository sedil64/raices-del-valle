extends Node
## Germen del TimeManager. En el M0 solo cuenta días; en el M1 llevará horas, estaciones y clima.

signal nuevo_dia(dia: int)

const DIAS_POR_ESTACION := 28
const ESTACIONES := ["Primavera", "Verano", "Otoño", "Invierno"]

var dia_total := 1


func dia_de_estacion() -> int:
	return (dia_total - 1) % DIAS_POR_ESTACION + 1


func estacion() -> String:
	return ESTACIONES[((dia_total - 1) / DIAS_POR_ESTACION) % ESTACIONES.size()]


func dormir() -> void:
	dia_total += 1
	nuevo_dia.emit(dia_total)
