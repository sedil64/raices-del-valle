class_name Tienda
extends Interactuable
## Puesto de venta. Con E abre la ventana de tienda (TiendaUI) si está abierto a esa hora.
## Provisional hasta el pueblo del M3: ahí lo atenderá la tendera.

@export var titulo := "Puesto de semillas"
@export var catalogo: Array[StringName] = [&"semillas_nabo_lunar", &"semillas_zanahoria_sol", &"semillas_fresa_rocio"]
@export var hora_apertura := 9
@export var hora_cierre := 18


func _ready() -> void:
	super()
	_construir()


func esta_abierta() -> bool:
	var h := TimeManager.minutos / 60.0
	return h >= hora_apertura and h < hora_cierre


func texto_actual() -> String:
	return texto if esta_abierta() else "%s (cerrado)" % titulo


func interactuar(quien: Node) -> void:
	if not esta_abierta():
		EventBus.mensaje.emit("Está cerrado. Abre de %d:00 a %d:00." % [hora_apertura, hora_cierre])
		return
	EventBus.tienda_abierta.emit(titulo, catalogo)
	super(quien)


## Compra `cantidad` unidades de un objeto. Devuelve "" si se compró o el motivo si no.
static func comprar(id: StringName, cantidad := 1) -> String:
	var it := Inventario.item(id)
	if it == null or it.precio_compra <= 0 or cantidad <= 0:
		return "Eso no está a la venta."
	if EstadoJugador.oro < it.precio_compra * cantidad:
		return "No tienes suficiente oro."
	if Inventario.espacio_para(id) < cantidad:
		return "No cabe en la mochila."
	EstadoJugador.cambiar_oro(-it.precio_compra * cantidad)
	Inventario.agregar(id, cantidad)
	return ""


# --- Modelo ---------------------------------------------------------------------

func _construir() -> void:
	# El mostrador y las cajas de fruta de los lados.
	var cuerpo := Piezas.cuerpo(self, Piezas.forma_caja(Vector3(3.2, 1.0, 0.8)), Vector3.ZERO, Vector3(0, 0.5, 0))
	cuerpo.add_child(preload("res://assets/entorno/puesto.glb").instantiate())
	var cartel := Label3D.new()
	cartel.text = "Semillas"
	cartel.font_size = 64
	cartel.outline_size = 0
	cartel.pixel_size = 0.0036
	cartel.position = Vector3(0, 0.56, 0.39)
	cartel.modulate = Color(0.33, 0.2, 0.11)
	cuerpo.add_child(cartel)
