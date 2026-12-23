class_name Cartel
extends Interactuable
## Algo que se puede leer o examinar: muestra un texto en la caja de diálogo.

@export var titulo := ""
@export_multiline var paginas: Array[String] = []
## Dibuja un tablón de madera. Si no, el modelo lo pone la escena (la fuente, por ejemplo).
@export var con_tablon := true


func _ready() -> void:
	super()
	if not con_tablon:
		return
	var madera := Color(0.42, 0.28, 0.17)
	var c := Piezas.cuerpo(self, Piezas.forma_caja(Vector3(1.5, 1.5, 0.25)), Vector3.ZERO, Vector3(0, 0.75, 0))
	for x in [-0.65, 0.65]:
		Piezas.caja(c, Vector3(0.12, 1.6, 0.12), Vector3(x, 0.8, 0), madera)
	Piezas.caja(c, Vector3(1.5, 0.85, 0.08), Vector3(0, 1.05, 0), madera.lightened(0.2))
	Piezas.caja(c, Vector3(1.7, 0.1, 0.4), Vector3(0, 1.6, 0), madera.darkened(0.2))
	for p in [Vector3(-0.4, 1.1, 0.05), Vector3(0.05, 1.0, 0.05), Vector3(0.45, 1.15, 0.05)]:
		Piezas.caja(c, Vector3(0.34, 0.42, 0.02), p, Color(0.95, 0.91, 0.8), Vector3(0, 0, p.x * 0.15))


func interactuar(quien: Node) -> void:
	EventBus.dialogo_pedido.emit(titulo, paginas)
	super(quien)
