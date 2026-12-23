extends PanelContainer
## Panel de opciones (pantalla completa y volumen). Lo usan el menú de inicio y el de pausa.

signal cerrado

var _completa: CheckButton
var _volumen: HSlider
var _valor: Label


func _ready() -> void:
	theme = TemaUI.tema()
	custom_minimum_size = Vector2(420, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	v.add_child(TemaUI.etiqueta("Opciones", 26, TemaUI.DORADO))
	_completa = CheckButton.new()
	_completa.text = "Pantalla completa (F11)"
	_completa.toggled.connect(Opciones.cambiar_pantalla_completa)
	v.add_child(_completa)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	v.add_child(fila)
	fila.add_child(TemaUI.etiqueta("Volumen"))
	_volumen = HSlider.new()
	_volumen.min_value = 0
	_volumen.max_value = 100
	_volumen.step = 5
	_volumen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volumen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volumen.value_changed.connect(func(x: float):
		Opciones.cambiar_volumen(x / 100.0)
		_valor.text = "%d %%" % x)
	fila.add_child(_volumen)
	_valor = TemaUI.etiqueta("", 18)
	_valor.custom_minimum_size = Vector2(56, 0)
	fila.add_child(_valor)
	v.add_child(TemaUI.etiqueta("(El juego todavía no tiene sonido.)", 13, Color(1, 1, 1, 0.5)))
	v.add_child(TemaUI.boton("Volver", func(): cerrado.emit(), 0))
	Opciones.cambiadas.connect(_refrescar)
	visibility_changed.connect(func(): if visible: _refrescar())
	_refrescar()


func _refrescar() -> void:
	_completa.set_pressed_no_signal(Opciones.pantalla_completa)
	_volumen.set_value_no_signal(roundf(Opciones.volumen * 100.0))
	_valor.text = "%d %%" % roundi(Opciones.volumen * 100.0)


func enfocar() -> void:
	_completa.grab_focus()
