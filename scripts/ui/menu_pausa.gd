extends Control
## Menú de pausa (Esc): seguir, opciones, volver al menú de inicio o salir.
## Solo se abre si no hay otro menú o diálogo abierto (el reloj corriendo indica que no lo hay).
## La partida solo se guarda al dormir: al salir se avisa de que se pierde lo hecho hoy.

const MENU_INICIO := "res://scenes/menu_inicio.tscn"
const PanelOpciones := preload("res://scripts/ui/panel_opciones.gd")

var abierto := false

var _fondo: ColorRect
var _panel: PanelContainer
var _botones: VBoxContainer
var _seguir: Button
var _confirmar: VBoxContainer
var _confirmar_texto: Label
var _accion_pendiente: Callable
var _opciones: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = TemaUI.tema()
	_fondo = ColorRect.new()
	_fondo.color = Color(0, 0, 0, 0.45)
	_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	var caja := VBoxContainer.new()
	centro.add_child(caja)
	_panel = PanelContainer.new()
	caja.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	v.add_child(TemaUI.etiqueta("Pausa", 30, TemaUI.DORADO))
	_botones = VBoxContainer.new()
	_botones.add_theme_constant_override("separation", 10)
	v.add_child(_botones)
	_seguir = TemaUI.boton("Seguir jugando", cerrar)
	_botones.add_child(_seguir)
	_botones.add_child(TemaUI.boton("Opciones", _mostrar_opciones))
	_botones.add_child(TemaUI.boton("Volver al menú de inicio", _preguntar.bind(_ir_al_menu)))
	_botones.add_child(TemaUI.boton("Salir del juego", _preguntar.bind(func(): get_tree().quit())))
	_confirmar = VBoxContainer.new()
	_confirmar.add_theme_constant_override("separation", 12)
	v.add_child(_confirmar)
	_confirmar_texto = TemaUI.etiqueta("", 18)
	_confirmar.add_child(_confirmar_texto)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	_confirmar.add_child(fila)
	fila.add_child(TemaUI.boton("Sí, salir", func(): _accion_pendiente.call(), 150))
	var no := TemaUI.boton("No", _mostrar_botones, 110)
	no.name = "No"
	fila.add_child(no)
	_opciones = PanelOpciones.new()
	_opciones.cerrado.connect(func():
		_opciones.visible = false
		_panel.visible = true
		_mostrar_botones())
	caja.add_child(_opciones)
	visible = false


func _unhandled_input(evento: InputEvent) -> void:
	if not evento.is_action_pressed("ui_cancel"):
		return
	if abierto:
		get_viewport().set_input_as_handled()
		if _opciones.visible:
			_opciones.cerrado.emit()
		elif _confirmar.visible:
			_mostrar_botones()
		else:
			cerrar()
	elif not TimeManager.pausado:
		get_viewport().set_input_as_handled()
		abrir()


func abrir() -> void:
	abierto = true
	visible = true
	_panel.visible = true
	_opciones.visible = false
	_mostrar_botones()
	EventBus.menu_cambiado.emit(true)


func cerrar() -> void:
	abierto = false
	visible = false
	get_viewport().gui_release_focus()
	EventBus.menu_cambiado.emit(false)


func _mostrar_botones() -> void:
	_botones.visible = true
	_confirmar.visible = false
	_seguir.grab_focus.call_deferred()


func _mostrar_opciones() -> void:
	_panel.visible = false
	_opciones.visible = true
	_opciones.enfocar.call_deferred()


func _preguntar(accion: Callable) -> void:
	_accion_pendiente = accion
	_confirmar_texto.text = "La partida se guarda al dormir.\nSe perderá lo que hayas hecho hoy. ¿Salir?"
	_botones.visible = false
	_confirmar.visible = true
	(_confirmar.find_child("No", true, false) as Button).grab_focus.call_deferred()


func _ir_al_menu() -> void:
	TimeManager.pausado = true
	get_tree().change_scene_to_file(MENU_INICIO)
