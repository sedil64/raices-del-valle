extends Control
## Barra rápida (abajo, siempre visible) y mochila (Tab / I). En la mochila: clic en una casilla para
## cogerla y clic en otra para moverla o intercambiarla. Mientras está abierta el tiempo se para.

const TAM := 64
const COLOR_FONDO := Color(0.16, 0.12, 0.09, 0.85)
const COLOR_BORDE := Color("8a6a3e")
const COLOR_SELECCION := Color("ffd76a")
const COLOR_COGIDA := Color("7fd0ff")

var abierta := false

var _barra: HBoxContainer
var _nombre_mano: Label
var _ranuras_barra: Array[Panel] = []
var _mochila: PanelContainer
var _rejilla: GridContainer
var _ranuras_mochila: Array[Panel] = []
var _detalle_nombre: Label
var _detalle_texto: Label
var _cogida := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crear_barra()
	_crear_mochila()
	Inventario.cambiado.connect(_refrescar)
	Inventario.seleccion_cambiada.connect(func(_i: int): _refrescar())
	_refrescar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("mochila"):
		# No abrirla encima de otro menú (pausa, diálogo...) ni mientras duerme.
		if not abierta and TimeManager.pausado:
			return
		get_viewport().set_input_as_handled()
		_alternar()
	elif abierta and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_alternar()


func _alternar() -> void:
	abierta = not abierta
	_mochila.visible = abierta
	_cogida = -1
	EventBus.menu_cambiado.emit(abierta)
	_refrescar()


# --- Construcción ---------------------------------------------------------

func _crear_barra() -> void:
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caja.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caja.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caja.offset_bottom = -12
	caja.alignment = BoxContainer.ALIGNMENT_END
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caja)
	_nombre_mano = _etiqueta(16)
	_nombre_mano.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(_nombre_mano)
	_barra = HBoxContainer.new()
	_barra.add_theme_constant_override("separation", 4)
	caja.add_child(_barra)
	for i in Inventario.COLUMNAS:
		var r := _crear_ranura(i, true)
		_barra.add_child(r)
		_ranuras_barra.append(r)


func _crear_mochila() -> void:
	_mochila = PanelContainer.new()
	_mochila.set_anchors_preset(Control.PRESET_CENTER)
	_mochila.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mochila.grow_vertical = Control.GROW_DIRECTION_BOTH
	_mochila.offset_top = -60
	_mochila.add_theme_stylebox_override("panel", _estilo(COLOR_FONDO, COLOR_BORDE, 3, 18))
	_mochila.visible = false
	add_child(_mochila)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_mochila.add_child(v)
	var titulo := _etiqueta(22)
	titulo.text = "Mochila"
	v.add_child(titulo)
	_rejilla = GridContainer.new()
	_rejilla.columns = Inventario.COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 4)
	_rejilla.add_theme_constant_override("v_separation", 4)
	v.add_child(_rejilla)
	for i in Inventario.casillas.size():
		var r := _crear_ranura(i, false)
		_rejilla.add_child(r)
		_ranuras_mochila.append(r)
	v.add_child(HSeparator.new())
	_detalle_nombre = _etiqueta(18)
	v.add_child(_detalle_nombre)
	_detalle_texto = _etiqueta(14)
	_detalle_texto.autowrap_mode = TextServer.AUTOWRAP_WORD
	_detalle_texto.custom_minimum_size = Vector2(0, 40)
	_detalle_texto.modulate = Color(1, 1, 1, 0.85)
	v.add_child(_detalle_texto)
	var ayuda := _etiqueta(12)
	ayuda.text = "Clic: coger / soltar · La primera fila es la barra rápida (1-9) · Tab o Esc: cerrar"
	ayuda.modulate = Color(1, 1, 1, 0.6)
	v.add_child(ayuda)


func _crear_ranura(indice: int, de_barra: bool) -> Panel:
	var r := Panel.new()
	r.custom_minimum_size = Vector2(TAM, TAM)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	var icono := TextureRect.new()
	icono.name = "Icono"
	icono.set_anchors_preset(Control.PRESET_FULL_RECT)
	icono.offset_left = 4
	icono.offset_top = 4
	icono.offset_right = -4
	icono.offset_bottom = -4
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(icono)
	var cantidad := _etiqueta(14)
	cantidad.name = "Cantidad"
	cantidad.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cantidad.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cantidad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cantidad.offset_right = -4
	cantidad.offset_bottom = -1
	r.add_child(cantidad)
	if de_barra and indice < 9:
		var tecla := _etiqueta(11)
		tecla.text = str(indice + 1)
		tecla.position = Vector2(4, 1)
		tecla.modulate = Color(1, 1, 1, 0.6)
		r.add_child(tecla)
	r.gui_input.connect(_on_ranura_input.bind(indice, de_barra))
	r.mouse_entered.connect(func(): _mostrar_detalle(indice))
	return r


# --- Interacción ----------------------------------------------------------

func _on_ranura_input(evento: InputEvent, indice: int, de_barra: bool) -> void:
	if not (evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if not abierta:
		if de_barra:
			Inventario.seleccionar(indice)
		return
	if _cogida < 0:
		if Inventario.item_en(indice):
			_cogida = indice
	else:
		Inventario.mover(_cogida, indice)
		_cogida = -1
	_mostrar_detalle(indice)
	_refrescar()


func _mostrar_detalle(indice: int) -> void:
	if not abierta:
		return
	var it := Inventario.item_en(indice)
	_detalle_nombre.text = it.nombre if it else ""
	_detalle_texto.text = it.descripcion if it else ""


func _refrescar() -> void:
	for i in _ranuras_barra.size():
		_pintar_ranura(_ranuras_barra[i], i, i == Inventario.seleccionada)
	for i in _ranuras_mochila.size():
		_pintar_ranura(_ranuras_mochila[i], i, i == Inventario.seleccionada and i < Inventario.COLUMNAS)
	var it := Inventario.item_seleccionado()
	_nombre_mano.text = it.nombre if it else ""


func _pintar_ranura(r: Panel, indice: int, seleccionada: bool) -> void:
	var it := Inventario.item_en(indice)
	(r.get_node("Icono") as TextureRect).texture = it.icono if it else null
	var n := Inventario.cantidad_en(indice)
	(r.get_node("Cantidad") as Label).text = str(n) if n > 1 else ""
	var borde := COLOR_BORDE
	var grosor := 2
	if indice == _cogida and abierta:
		borde = COLOR_COGIDA
		grosor = 3
	elif seleccionada:
		borde = COLOR_SELECCION
		grosor = 3
	r.add_theme_stylebox_override("panel", _estilo(Color(0.25, 0.19, 0.13, 0.85), borde, grosor, 0))


# --- Utilidades -----------------------------------------------------------

func _estilo(fondo: Color, borde: Color, grosor: int, margen: int) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = fondo
	e.border_color = borde
	e.set_border_width_all(grosor)
	e.set_corner_radius_all(6)
	if margen > 0:
		e.set_content_margin_all(margen)
	return e


func _etiqueta(tam: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
