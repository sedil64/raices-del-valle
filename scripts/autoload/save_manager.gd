extends Node
## Guarda y carga la partida en JSON. Se guarda al dormir. Hay NUM_RANURAS ranuras
## (user://partida_<n>.json); `ranura` es la de la partida en curso.
## Además del reloj y el jugador, guarda cada nodo del grupo "guardable", que debe tener
## guardar_estado() -> Dictionary y cargar_estado(d: Dictionary). La clave es el nombre del nodo.

signal partida_guardada
signal partida_cargada

const VERSION := 1
const NUM_RANURAS := 3

var ranura := 1
var ruta := "user://partida_1.json"
## Si es true, la próxima vez que se abra la granja empieza una partida nueva en vez de cargar.
var empezar_nueva := false


func _ready() -> void:
	# Antes había una sola partida (partida.json): pasa a ser la ranura 1.
	if FileAccess.file_exists("user://partida.json") and not FileAccess.file_exists(ruta_de(1)):
		DirAccess.rename_absolute(ProjectSettings.globalize_path("user://partida.json"), ProjectSettings.globalize_path(ruta_de(1)))


func ruta_de(n: int) -> String:
	return "user://partida_%d.json" % n


func usar_ranura(n: int) -> void:
	ranura = clampi(n, 1, NUM_RANURAS)
	ruta = ruta_de(ranura)


## Resumen de una ranura para el menú: {} si está vacía; si no, {dia_total, oro, fecha, modificado}.
func info_ranura(n: int) -> Dictionary:
	var r := ruta_de(n)
	if not FileAccess.file_exists(r):
		return {}
	var datos = JSON.parse_string(FileAccess.get_file_as_string(r))
	if typeof(datos) != TYPE_DICTIONARY:
		return {"danada": true, "modificado": FileAccess.get_modified_time(r)}
	return {
		"dia_total": int(datos.get("tiempo", {}).get("dia_total", 1)),
		"oro": int(datos.get("jugador", {}).get("oro", 0)),
		"fecha": String(datos.get("fecha", "")),
		"modificado": FileAccess.get_modified_time(r),
	}


## La ranura guardada más recientemente (0 si no hay ninguna).
func ultima_ranura() -> int:
	var mejor := 0
	var mejor_t := -1
	for n in range(1, NUM_RANURAS + 1):
		var info := info_ranura(n)
		if not info.is_empty() and not info.has("danada") and int(info.modificado) > mejor_t:
			mejor = n
			mejor_t = int(info.modificado)
	return mejor


## Deja el reloj, el jugador y la mochila como al empezar una partida nueva.
func reiniciar_estado() -> void:
	TimeManager.cargar_estado({})
	EstadoJugador.cargar_estado({})
	EstadoJugador.recuperar()
	Inventario.nueva_partida()


func existe() -> bool:
	return FileAccess.file_exists(ruta)


func guardar() -> bool:
	var datos := {
		"version": VERSION,
		"fecha": Time.get_datetime_string_from_system(),
		"tiempo": TimeManager.guardar_estado(),
		"jugador": EstadoJugador.guardar_estado(),
		"inventario": Inventario.guardar_estado(),
		"nodos": {},
	}
	for n in get_tree().get_nodes_in_group("guardable"):
		datos.nodos[String(n.name)] = n.guardar_estado()
	# Se escribe en un temporal y luego se renombra: si el juego se cierra a mitad, no se pierde la partida.
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("No se pudo guardar: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(datos, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta))
	if err != OK:
		push_error("No se pudo guardar: %s" % error_string(err))
		return false
	partida_guardada.emit()
	return true


func cargar() -> bool:
	if not existe():
		return false
	var datos = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if typeof(datos) != TYPE_DICTIONARY:
		push_error("Partida dañada: %s" % ruta)
		return false
	if int(datos.get("version", 0)) > VERSION:
		push_error("La partida es de una versión más nueva del juego.")
		return false
	TimeManager.cargar_estado(datos.get("tiempo", {}))
	EstadoJugador.cargar_estado(datos.get("jugador", {}))
	if datos.has("inventario"):
		Inventario.cargar_estado(datos.inventario)
	var nodos: Dictionary = datos.get("nodos", {})
	for n in get_tree().get_nodes_in_group("guardable"):
		if nodos.has(String(n.name)):
			n.cargar_estado(nodos[String(n.name)])
	partida_cargada.emit()
	return true


func borrar() -> void:
	if existe():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))


func borrar_ranura(n: int) -> void:
	if FileAccess.file_exists(ruta_de(n)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta_de(n)))
