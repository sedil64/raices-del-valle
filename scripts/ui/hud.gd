extends CanvasLayer
## HUD provisional: día, barra de herramientas, mensajes y ayuda de controles.

const RANURAS := ["1 Azada", "2 Semillas", "3 Regadera"]

var _dia: Label
var _herramienta: Label
var _mensaje: Label
var _ranuras: Array[Label] = []
var _tween_mensaje: Tween


func _ready() -> void:
	_dia = _label(Vector2(20, 16), 22)
	_herramienta = _label(Vector2(20, 48), 16)
	_mensaje = _label(Vector2(20, 640), 18)
	var ayuda := _label(Vector2(20, 80), 13)
	ayuda.modulate = Color(1, 1, 1, 0.75)
	ayuda.text = "WASD mover · Shift correr · Clic/J usar · E cosechar · 1-3 / rueda herramienta · Q/R girar cámara · N dormir (debug)"
	var barra := HBoxContainer.new()
	barra.position = Vector2(440, 670)
	barra.add_theme_constant_override("separation", 12)
	add_child(barra)
	for texto in RANURAS:
		var l := Label.new()
		l.text = "  %s  " % texto
		l.add_theme_font_size_override("font_size", 16)
		barra.add_child(l)
		_ranuras.append(l)
	EventBus.herramienta_cambiada.connect(_on_herramienta)
	EventBus.mensaje.connect(_on_mensaje)
	EventBus.cultivo_cosechado.connect(func(c: CropData): _on_mensaje("+1 %s (%d G)" % [c.nombre, c.precio_venta]))
	TimeManager.nuevo_dia.connect(func(_d: int): _actualizar_dia())
	_actualizar_dia()


func _actualizar_dia() -> void:
	_dia.text = "%s · Día %d" % [TimeManager.estacion(), TimeManager.dia_de_estacion()]


func _on_herramienta(indice: int, nombre: String) -> void:
	_herramienta.text = "En la mano: %s" % nombre
	for i in _ranuras.size():
		_ranuras[i].modulate = Color(1, 0.9, 0.4) if i == indice else Color(1, 1, 1, 0.6)


func _on_mensaje(texto: String) -> void:
	_mensaje.text = texto
	_mensaje.modulate.a = 1.0
	if _tween_mensaje:
		_tween_mensaje.kill()
	_tween_mensaje = create_tween()
	_tween_mensaje.tween_interval(1.8)
	_tween_mensaje.tween_property(_mensaje, "modulate:a", 0.0, 0.6)


func _label(pos: Vector2, tam: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l
