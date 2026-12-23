extends Control
## Ventana de tienda: lista de objetos con su precio y botones para comprar 1 o 5.
## Se abre con EventBus.tienda_abierta y se cierra con Esc (o el botón). Mientras está abierta
## el tiempo se para y el jugador no se mueve.

const COLOR_FONDO := Color(0.16, 0.12, 0.09, 0.92)
const COLOR_BORDE := Color("8a6a3e")
const COLOR_FILA := Color(0.25, 0.19, 0.13, 0.85)
const COLOR_ORO := Color("ffd76a")

var abierta := false

var _panel: PanelContainer
var _titulo: Label
var _oro: Label
var _lista: VBoxContainer
var _catalogo: Array[StringName] = []
var _botones: Array = []  # [{"boton": Button, "id": StringName, "cantidad": int}]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crear_panel()
	EventBus.tienda_abierta.connect(abrir)
	EstadoJugador.oro_cambiado.connect(func(_o: int): _refrescar())
	Inventario.cambiado.connect(_refrescar)


func _unhandled_input(evento: InputEvent) -> void:
	if not abierta:
		return
	# Mientras la tienda está abierta, la mochila no se abre encima.
	if evento.is_action_pressed("ui_cancel") or evento.is_action_pressed("mochila"):
		get_viewport().set_input_as_handled()
		cerrar()


func abrir(titulo: String, catalogo: Array[StringName]) -> void:
	if abierta:
		return
	abierta = true
	_catalogo = catalogo
	_titulo.text = titulo
	_crear_filas()
	_panel.visible = true
	EventBus.menu_cambiado.emit(true)
	_refrescar()
	if not _botones.is_empty():
		(_botones[0].boton as Button).grab_focus.call_deferred()


func cerrar() -> void:
	if not abierta:
		return
	abierta = false
	_panel.visible = false
	get_viewport().gui_release_focus()
	EventBus.menu_cambiado.emit(false)


# --- Interno --------------------------------------------------------------

func _comprar(id: StringName, cantidad: int) -> void:
	var error := Tienda.comprar(id, cantidad)
	var it := Inventario.item(id)
	if error == "":
		EventBus.mensaje.emit("Compraste %d × %s (-%d G)" % [cantidad, it.nombre, it.precio_compra * cantidad])
	else:
		EventBus.mensaje.emit(error)


func _refrescar() -> void:
	if not abierta:
		return
	_oro.text = "%d G" % EstadoJugador.oro
	for b in _botones:
		var it := Inventario.item(b.id)
		var cabe: bool = Inventario.espacio_para(b.id) >= b.cantidad
		var alcanza: bool = EstadoJugador.oro >= it.precio_compra * b.cantidad
		(b.boton as Button).disabled = not (cabe and alcanza)


func _crear_panel() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = -40
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.add_theme_stylebox_override("panel", _estilo(COLOR_FONDO, COLOR_BORDE, 3, 18))
	_panel.visible = false
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var cabecera := HBoxContainer.new()
	v.add_child(cabecera)
	_titulo = _etiqueta(22)
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(_titulo)
	_oro = _etiqueta(20)
	_oro.add_theme_color_override("font_color", COLOR_ORO)
	cabecera.add_child(_oro)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 6)
	v.add_child(_lista)
	var pie := HBoxContainer.new()
	v.add_child(pie)
	var ayuda := _etiqueta(12)
	ayuda.text = "Lo que cosechas se vende en la caja de envío, junto a casa · Esc: salir"
	ayuda.modulate = Color(1, 1, 1, 0.6)
	ayuda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(ayuda)
	var salir := Button.new()
	salir.text = "Salir"
	salir.pressed.connect(cerrar)
	pie.add_child(salir)


func _crear_filas() -> void:
	for hijo in _lista.get_children():
		hijo.queue_free()
	_botones.clear()
	for id in _catalogo:
		var it := Inventario.item(id)
		if it == null or it.precio_compra <= 0:
			continue
		var fila := PanelContainer.new()
		fila.add_theme_stylebox_override("panel", _estilo(COLOR_FILA, COLOR_BORDE, 2, 8))
		_lista.add_child(fila)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		fila.add_child(h)
		var icono := TextureRect.new()
		icono.texture = it.icono
		icono.custom_minimum_size = Vector2(52, 52)
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(icono)
		var textos := VBoxContainer.new()
		textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		textos.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(textos)
		var nombre := _etiqueta(17)
		nombre.text = it.nombre
		textos.add_child(nombre)
		var desc := _etiqueta(12)
		desc.text = it.descripcion
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.custom_minimum_size = Vector2(260, 0)
		desc.modulate = Color(1, 1, 1, 0.8)
		textos.add_child(desc)
		var precio := _etiqueta(17)
		precio.text = "%d G" % it.precio_compra
		precio.add_theme_color_override("font_color", COLOR_ORO)
		precio.custom_minimum_size = Vector2(60, 0)
		precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(precio)
		for cantidad in [1, 5]:
			var b := Button.new()
			b.text = "Comprar" if cantidad == 1 else "×5"
			b.custom_minimum_size = Vector2(84 if cantidad == 1 else 48, 0)
			b.pressed.connect(_comprar.bind(id, cantidad))
			h.add_child(b)
			_botones.append({"boton": b, "id": id, "cantidad": cantidad})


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
