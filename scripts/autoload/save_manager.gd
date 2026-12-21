extends Node
## Guarda y carga la partida en JSON. Se guarda al dormir.
## Además del reloj y el jugador, guarda cada nodo del grupo "guardable", que debe tener
## guardar_estado() -> Dictionary y cargar_estado(d: Dictionary). La clave es el nombre del nodo.

signal partida_guardada
signal partida_cargada

const VERSION := 1

var ruta := "user://partida.json"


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
