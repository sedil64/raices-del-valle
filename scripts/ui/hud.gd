extends CanvasLayer
## HUD provisional: reloj, energía, oro, herramientas, mensajes, indicaciones, preguntas sí/no
## y fundido a negro para dormir.

signal respondido(si: bool)

var _dia: Label
var _hora: Label
var _oro: Label
var _mensaje: Label
var _indicacion: Label
var _energia: ProgressBar
var _tween_mensaje: Tween
var _dialogo: PanelContainer
var _dialogo_texto: Label
var _fundido: ColorRect
var _titulo: Label


func _ready() -> void:
	_dia = _label(Vector2(20, 16), 22)
	_hora = _label(Vector2(20, 46), 20)
	_oro = _label(Vector2(20, 74), 16)
	_mensaje = _label(Vector2.ZERO, 18)
	_anclar(_mensaje, Control.PRESET_BOTTOM_LEFT, Vector2(20, -160))
	_indicacion = _label(Vector2.ZERO, 18)
	_anclar(_indicacion, Control.PRESET_CENTER_BOTTOM, Vector2(0, -200))
	_indicacion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ayuda := _label(Vector2(20, 100), 13)
	ayuda.modulate = Color(1, 1, 1, 0.7)
	ayuda.text = "WASD mover · Shift correr · Clic/J usar · E interactuar · 1-9 / rueda objeto · Tab mochila · Q/R cámara · F11 pantalla completa · Esc pausa"
	if OS.is_debug_build():
		ayuda.text += " · N dormir (debug)"
	_crear_energia()
	# La pausa va antes que la mochila y la tienda: así Esc les llega primero a ellas cuando están abiertas.
	# Va en su propia capa para dibujarse encima de todo el HUD.
	var capa_pausa := CanvasLayer.new()
	capa_pausa.name = "CapaPausa"
	capa_pausa.layer = layer + 1
	add_child(capa_pausa)
	var pausa: Control = preload("res://scripts/ui/menu_pausa.gd").new()
	pausa.name = "MenuPausa"
	capa_pausa.add_child(pausa)
	var inventario_ui: Control = preload("res://scripts/ui/inventario_ui.gd").new()
	inventario_ui.name = "InventarioUI"
	add_child(inventario_ui)
	# Después de la mochila para recibir antes las teclas (Esc/Tab) cuando está abierta.
	var tienda_ui: Control = preload("res://scripts/ui/tienda_ui.gd").new()
	tienda_ui.name = "TiendaUI"
	add_child(tienda_ui)
	var dialogo_ui: Control = preload("res://scripts/ui/dialogo_ui.gd").new()
	dialogo_ui.name = "DialogoUI"
	add_child(dialogo_ui)
	_crear_dialogo()
	_crear_fundido()

	EventBus.mensaje.connect(mostrar_mensaje)
	EventBus.indicacion.connect(func(t: String): _indicacion.text = t)
	EventBus.cultivo_cosechado.connect(func(c: CropData): mostrar_mensaje("+1 %s (%d G)" % [c.nombre, c.precio_venta]))
	TimeManager.nuevo_dia.connect(func(_d: int): _actualizar_dia())
	SaveManager.partida_cargada.connect(_actualizar_dia)
	TimeManager.minuto_cambiado.connect(_on_minuto)
	EstadoJugador.energia_cambiada.connect(_on_energia)
	EstadoJugador.oro_cambiado.connect(func(o: int): _oro.text = "%d G" % o)
	_actualizar_dia()
	_on_minuto(TimeManager.minutos)
	_on_energia(EstadoJugador.energia, EstadoJugador.energia_max)
	_oro.text = "%d G" % EstadoJugador.oro


func _unhandled_input(evento: InputEvent) -> void:
	if not _dialogo.visible:
		return
	if evento.is_action_pressed("interactuar") or evento.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_responder(true)
	elif evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_responder(false)


# --- API ------------------------------------------------------------------

func mostrar_mensaje(texto: String) -> void:
	_mensaje.text = texto
	_mensaje.modulate.a = 1.0
	if _tween_mensaje:
		_tween_mensaje.kill()
	_tween_mensaje = create_tween()
	_tween_mensaje.tween_interval(2.4)
	_tween_mensaje.tween_property(_mensaje, "modulate:a", 0.0, 0.6)


## Pregunta sí/no. Uso: `var si: bool = await hud.preguntar("¿Dormir?")`
func preguntar(texto: String) -> bool:
	_dialogo_texto.text = texto + "\n\n[E / Enter] Sí      [Esc] No"
	_dialogo.visible = true
	var si: bool = await respondido
	return si


## Fundido a negro (alfa 1) o de vuelta (alfa 0). Se puede esperar con await.
func fundido(alfa: float, duracion := 0.8) -> void:
	_fundido.visible = true
	var t := create_tween()
	t.tween_property(_fundido, "color:a", alfa, duracion)
	await t.finished
	_fundido.visible = alfa > 0.0
	if alfa == 0.0:
		_titulo.text = ""


func mostrar_titulo(texto: String) -> void:
	_titulo.text = texto


# --- Interno --------------------------------------------------------------

func _responder(si: bool) -> void:
	_dialogo.visible = false
	respondido.emit(si)


func _actualizar_dia() -> void:
	_dia.text = "%s · Día %d" % [TimeManager.estacion(), TimeManager.dia_de_estacion()]


func _on_minuto(m: int) -> void:
	_hora.text = TimeManager.texto_hora()
	# A partir de medianoche el reloj se pone rojo: hay que irse a dormir.
	_hora.modulate = Color(1, 0.55, 0.45) if m >= TimeManager.HORA_AVISO * 60 else Color.WHITE
	if m == TimeManager.HORA_AVISO * 60:
		mostrar_mensaje("Es medianoche... deberías irte a dormir.")


func _on_energia(actual: float, maxima: float) -> void:
	_energia.max_value = maxima
	_energia.value = actual
	var f := actual / maxima
	var estilo := _energia.get_theme_stylebox("fill") as StyleBoxFlat
	estilo.bg_color = Color("6fcf5a") if f > 0.4 else (Color("e8c547") if f > 0.15 else Color("e05a4a"))


func _crear_energia() -> void:
	var caja := VBoxContainer.new()
	add_child(caja)
	_anclar(caja, Control.PRESET_BOTTOM_RIGHT, Vector2(-74, -30))
	_energia = ProgressBar.new()
	_energia.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	_energia.show_percentage = false
	_energia.custom_minimum_size = Vector2(26, 200)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.45)
	fondo.set_corner_radius_all(6)
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = Color("6fcf5a")
	relleno.set_corner_radius_all(6)
	_energia.add_theme_stylebox_override("background", fondo)
	_energia.add_theme_stylebox_override("fill", relleno)
	caja.add_child(_energia)
	var l := Label.new()
	l.text = "E"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	caja.add_child(l)


func _crear_dialogo() -> void:
	_dialogo = PanelContainer.new()
	_dialogo.custom_minimum_size = Vector2(400, 0)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.12, 0.1, 0.08, 0.9)
	estilo.border_color = Color("d9c79a")
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	estilo.set_content_margin_all(18)
	_dialogo.add_theme_stylebox_override("panel", estilo)
	_dialogo_texto = Label.new()
	_dialogo_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogo_texto.add_theme_font_size_override("font_size", 18)
	_dialogo.add_child(_dialogo_texto)
	_dialogo.visible = false
	add_child(_dialogo)
	_anclar(_dialogo, Control.PRESET_CENTER, Vector2.ZERO)


func _crear_fundido() -> void:
	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 0)
	_fundido.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundido.visible = false
	add_child(_fundido)
	_titulo = Label.new()
	_titulo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_titulo.add_theme_font_size_override("font_size", 34)
	_fundido.add_child(_titulo)


## Ancla un control a un borde o esquina para que no se descoloque con otras proporciones de pantalla.
## `desplazamiento` mueve el control desde ese punto de anclaje.
func _anclar(c: Control, preset: Control.LayoutPreset, desplazamiento: Vector2) -> void:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	match preset:
		Control.PRESET_BOTTOM_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_BOTTOM_LEFT:
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_BOTTOM:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.offset_left += desplazamiento.x
	c.offset_right += desplazamiento.x
	c.offset_top += desplazamiento.y
	c.offset_bottom += desplazamiento.y


func _label(pos: Vector2, tam: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l
