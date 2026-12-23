extends Node
## Registra el mapa de controles al arrancar (teclado, ratón y mando).
## Así el mapa vive en un solo sitio y no hace falta editarlo a mano en project.godot.

func _enter_tree() -> void:
	_accion("mover_arriba", [_tecla(KEY_W), _tecla(KEY_UP), _eje(JOY_AXIS_LEFT_Y, -1.0)])
	_accion("mover_abajo", [_tecla(KEY_S), _tecla(KEY_DOWN), _eje(JOY_AXIS_LEFT_Y, 1.0)])
	_accion("mover_izquierda", [_tecla(KEY_A), _tecla(KEY_LEFT), _eje(JOY_AXIS_LEFT_X, -1.0)])
	_accion("mover_derecha", [_tecla(KEY_D), _tecla(KEY_RIGHT), _eje(JOY_AXIS_LEFT_X, 1.0)])
	_accion("usar", [_raton(MOUSE_BUTTON_LEFT), _tecla(KEY_J), _boton(JOY_BUTTON_X)])
	_accion("interactuar", [_tecla(KEY_E), _raton(MOUSE_BUTTON_RIGHT), _boton(JOY_BUTTON_A)])
	_accion("correr", [_tecla(KEY_SHIFT), _boton(JOY_BUTTON_LEFT_STICK)])
	_accion("mochila", [_tecla(KEY_TAB), _tecla(KEY_I), _boton(JOY_BUTTON_Y)])
	_accion("girar_cam_izq", [_tecla(KEY_Q)])
	_accion("girar_cam_der", [_tecla(KEY_R)])
	_accion("herramienta_sig", [_raton(MOUSE_BUTTON_WHEEL_DOWN), _boton(JOY_BUTTON_RIGHT_SHOULDER)])
	_accion("herramienta_ant", [_raton(MOUSE_BUTTON_WHEEL_UP), _boton(JOY_BUTTON_LEFT_SHOULDER)])
	for i in range(1, 10):
		_accion("herramienta_%d" % i, [_tecla(KEY_0 + i)])
	_accion("pantalla_completa", [_tecla(KEY_F11)])
	# Atajo de pruebas: dormir sin ir a casa. No existe en la versión exportada (release).
	if OS.is_debug_build():
		_accion("dormir_debug", [_tecla(KEY_N)])


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pantalla_completa"):
		Opciones.cambiar_pantalla_completa(not Opciones.pantalla_completa)
		get_viewport().set_input_as_handled()


func _accion(nombre: StringName, eventos: Array) -> void:
	if InputMap.has_action(nombre):
		return
	InputMap.add_action(nombre, 0.3)
	for e in eventos:
		InputMap.action_add_event(nombre, e)


func _tecla(codigo: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = codigo
	return e


func _raton(boton: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = boton
	return e


func _boton(boton: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = boton
	return e


func _eje(eje: JoyAxis, valor: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = eje
	e.axis_value = valor
	return e
