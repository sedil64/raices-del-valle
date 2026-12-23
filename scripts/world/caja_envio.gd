class_name CajaEnvio
extends Interactuable
## Caja de envío: con E metes toda la pila que tienes en la mano. Al dormir se vende lo que haya
## dentro y el oro llega por la mañana. Con la mano vacía, E saca lo último que metiste.

## Lo que hay dentro, en orden de llegada: [{"id": StringName, "cantidad": int}, ...]
var contenido: Array = []


func _ready() -> void:
	super()
	add_to_group("guardable")
	_construir()


func texto_actual() -> String:
	var it := Inventario.item_seleccionado()
	if it and it.se_puede_vender():
		return "Meter %s en la caja (%d G c/u)" % [it.nombre, it.precio_venta]
	if it == null and not contenido.is_empty():
		return "Sacar %s de la caja" % Inventario.item(contenido.back().id).nombre
	if contenido.is_empty():
		return "Caja de envío (vacía)"
	return "Caja de envío: %d G para mañana" % valor()


func interactuar(quien: Node) -> void:
	var it := Inventario.item_seleccionado()
	if it and it.se_puede_vender():
		meter(Inventario.seleccionada)
	elif it == null and not contenido.is_empty():
		sacar_ultimo()
	elif it:
		EventBus.mensaje.emit("%s no se puede vender." % it.nombre)
	else:
		EventBus.mensaje.emit("Sostén lo que quieras vender y pulsa E.")
	super(quien)


## Mete en la caja toda la pila de una casilla de la mochila. Devuelve cuántos metió.
func meter(indice: int) -> int:
	var it := Inventario.item_en(indice)
	if it == null or not it.se_puede_vender():
		return 0
	var n := Inventario.quitar_de(indice, Inventario.cantidad_en(indice))
	if not contenido.is_empty() and contenido.back().id == it.id:
		contenido.back().cantidad += n
	else:
		contenido.append({"id": it.id, "cantidad": n})
	EventBus.mensaje.emit("%d × %s a la caja (+%d G mañana)" % [n, it.nombre, n * it.precio_venta])
	return n


## Devuelve a la mochila lo último que se metió (lo que quepa).
func sacar_ultimo() -> void:
	if contenido.is_empty():
		return
	var e: Dictionary = contenido.back()
	var sobran := Inventario.agregar(e.id, e.cantidad)
	if sobran > 0:
		EventBus.mensaje.emit("La mochila está llena.")
	if sobran == e.cantidad:
		return
	if sobran > 0:
		e.cantidad = sobran
	else:
		contenido.pop_back()


func valor() -> int:
	var total := 0
	for e in contenido:
		var it := Inventario.item(e.id)
		if it:
			total += it.precio_venta * e.cantidad
	return total


## Vende todo lo que hay dentro, paga y vacía la caja. Devuelve el total en oro.
func liquidar() -> int:
	var total := valor()
	contenido.clear()
	if total > 0:
		EstadoJugador.cambiar_oro(total)
	return total


func guardar_estado() -> Dictionary:
	var lista := []
	for e in contenido:
		lista.append({"id": String(e.id), "cantidad": e.cantidad})
	return {"contenido": lista}


func cargar_estado(d: Dictionary) -> void:
	contenido.clear()
	for e in d.get("contenido", []):
		if e is Dictionary and Inventario.item(StringName(e.id)):
			contenido.append({"id": StringName(e.id), "cantidad": int(e.cantidad)})


# --- Modelo ---------------------------------------------------------------------

func _construir() -> void:
	var cuerpo := Piezas.cuerpo(self, Piezas.forma_caja(Vector3(1.16, 0.9, 0.76)), Vector3.ZERO, Vector3(0, 0.45, 0))
	cuerpo.add_child(preload("res://assets/entorno/caja_envio.glb").instantiate())
