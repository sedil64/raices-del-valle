extends Control
## Caja de diálogo: quién habla y su texto, página a página. E / Enter / clic pasan de página y
## Esc la cierra. Mientras está abierta el tiempo se para.

const LETRAS_POR_SEGUNDO := 55.0

var abierto := false

var _panel: PanelContainer
var _nombre: Label
var _texto: Label
var _pie: Label
var _paginas: Array[String] = []
var _pagina := 0
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = TemaUI.tema()
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -120
	_panel.offset_bottom = -120
	_panel.custom_minimum_size = Vector2(720, 150)
	_panel.visible = false
	add_child(_panel)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_nombre = TemaUI.etiqueta("", 20, TemaUI.DORADO)
	v.add_child(_nombre)
	_texto = TemaUI.etiqueta("", 19)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_texto)
	_pie = TemaUI.etiqueta("", 13)
	_pie.modulate.a = 0.7
	_pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_pie)
	EventBus.dialogo_pedido.connect(abrir)


func _unhandled_input(evento: InputEvent) -> void:
	if not abierto:
		return
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()
	elif evento.is_action_pressed("interactuar") or evento.is_action_pressed("ui_accept") or evento.is_action_pressed("usar"):
		get_viewport().set_input_as_handled()
		avanzar()


func abrir(quien: String, paginas: Array[String]) -> void:
	if abierto or paginas.is_empty():
		return
	abierto = true
	_paginas = paginas
	_pagina = 0
	_nombre.text = quien
	_panel.visible = true
	EventBus.menu_cambiado.emit(true)
	_mostrar_pagina()


## Si el texto aún se está escribiendo, lo completa; si no, pasa de página o cierra.
func avanzar() -> void:
	if _tween and _tween.is_running():
		_tween.kill()
		_texto.visible_ratio = 1.0
	elif _pagina + 1 < _paginas.size():
		_pagina += 1
		_mostrar_pagina()
	else:
		cerrar()


func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	_panel.visible = false
	if _tween:
		_tween.kill()
	EventBus.menu_cambiado.emit(false)


func _mostrar_pagina() -> void:
	_texto.text = _paginas[_pagina]
	_pie.text = "E: seguir" if _pagina + 1 < _paginas.size() else "E: cerrar"
	_texto.visible_ratio = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_texto, "visible_ratio", 1.0, _texto.text.length() / LETRAS_POR_SEGUNDO)
