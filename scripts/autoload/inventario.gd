extends Node
## Mochila del jugador. La primera fila (9 casillas) es la barra rápida (teclas 1-9).
## Cada casilla es null o {"id": StringName, "cantidad": int}.

signal cambiado
signal seleccion_cambiada(indice: int)

const RUTA_ITEMS := "res://resources/items/"
const COLUMNAS := 9
const CAPACIDAD_INICIAL := 18

var casillas: Array = []
var seleccionada := 0
var _items: Dictionary = {}  # id -> ItemData


func _ready() -> void:
	_cargar_items()
	nueva_partida()


func nueva_partida() -> void:
	casillas.clear()
	casillas.resize(CAPACIDAD_INICIAL)
	agregar(&"azada", 1)
	agregar(&"regadera", 1)
	agregar(&"semillas_nabo_lunar", 15)
	seleccionar(0)
	cambiado.emit()


# --- Consultas ------------------------------------------------------------

func item(id: StringName) -> ItemData:
	return _items.get(id)


func item_en(indice: int) -> ItemData:
	var c = casillas[indice] if indice >= 0 and indice < casillas.size() else null
	return item(c.id) if c else null


func cantidad_en(indice: int) -> int:
	var c = casillas[indice]
	return c.cantidad if c else 0


func item_seleccionado() -> ItemData:
	return item_en(seleccionada)


func contar(id: StringName) -> int:
	var total := 0
	for c in casillas:
		if c and c.id == id:
			total += c.cantidad
	return total


## Cuántos de este objeto caben todavía en la mochila.
func espacio_para(id: StringName) -> int:
	var it := item(id)
	if it == null:
		return 0
	var libre := 0
	for c in casillas:
		if c == null:
			libre += it.max_pila
		elif c.id == id:
			libre += it.max_pila - c.cantidad
	return libre


# --- Cambios --------------------------------------------------------------

## Añade objetos (primero apila en casillas existentes). Devuelve los que NO cupieron.
func agregar(id: StringName, cantidad: int) -> int:
	var it := item(id)
	if it == null:
		push_error("Objeto desconocido: %s" % id)
		return cantidad
	for c in casillas:
		if cantidad <= 0:
			break
		if c and c.id == id and c.cantidad < it.max_pila:
			var n := mini(cantidad, it.max_pila - c.cantidad)
			c.cantidad += n
			cantidad -= n
	for i in casillas.size():
		if cantidad <= 0:
			break
		if casillas[i] == null:
			var n := mini(cantidad, it.max_pila)
			casillas[i] = {"id": id, "cantidad": n}
			cantidad -= n
	cambiado.emit()
	return cantidad


## Quita objetos de una casilla. Devuelve cuántos se quitaron.
func quitar_de(indice: int, cantidad := 1) -> int:
	var c = casillas[indice]
	if c == null:
		return 0
	var n := mini(cantidad, c.cantidad)
	c.cantidad -= n
	if c.cantidad <= 0:
		casillas[indice] = null
	cambiado.emit()
	if indice == seleccionada:
		seleccion_cambiada.emit(seleccionada)  # puede haber cambiado lo que tiene en la mano
	return n


## Intercambia dos casillas (o junta la pila si son del mismo objeto).
func mover(desde: int, hacia: int) -> void:
	if desde == hacia:
		return
	var a = casillas[desde]
	var b = casillas[hacia]
	if a and b and a.id == b.id:
		var maximo := item(a.id).max_pila
		var n := mini(a.cantidad, maximo - b.cantidad)
		b.cantidad += n
		a.cantidad -= n
		if a.cantidad <= 0:
			casillas[desde] = null
	else:
		casillas[desde] = b
		casillas[hacia] = a
	cambiado.emit()
	if seleccionada == desde or seleccionada == hacia:
		seleccion_cambiada.emit(seleccionada)


func seleccionar(indice: int) -> void:
	seleccionada = clampi(indice, 0, COLUMNAS - 1)
	seleccion_cambiada.emit(seleccionada)


# --- Guardado -------------------------------------------------------------

func guardar_estado() -> Dictionary:
	var lista := []
	for c in casillas:
		lista.append({"id": String(c.id), "cantidad": c.cantidad} if c else null)
	return {"casillas": lista, "seleccionada": seleccionada}


func cargar_estado(d: Dictionary) -> void:
	var lista: Array = d.get("casillas", [])
	casillas.clear()
	casillas.resize(maxi(lista.size(), CAPACIDAD_INICIAL))
	for i in lista.size():
		var c = lista[i]
		if c is Dictionary and item(StringName(c.id)):
			casillas[i] = {"id": StringName(c.id), "cantidad": int(c.cantidad)}
	cambiado.emit()
	seleccionar(int(d.get("seleccionada", 0)))


func _cargar_items() -> void:
	for archivo in ResourceLoader.list_directory(RUTA_ITEMS):
		if not archivo.ends_with(".tres"):
			continue
		var it := load(RUTA_ITEMS + archivo) as ItemData
		if it:
			_items[it.id] = it
