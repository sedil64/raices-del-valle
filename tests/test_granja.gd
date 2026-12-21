extends SceneTree
## Pruebas sin ventana: ciclo de cultivo, reloj, energía y guardado.
## Uso: godot --headless --path . -s tests/test_granja.gd
## (Variables sin tipo de clase: los scripts -s compilan antes que los autoloads.)

var main: Node
var _hecho := false
var codigo_salida := 0
var fallos := 0


func _initialize() -> void:
	var sm: Node = root.get_node("SaveManager")
	sm.ruta = "user://test_partida.json"  # nunca tocar la partida real
	sm.borrar()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


var _fase := 0
var _espera := 0.0
var _antes := {}


func _process(delta: float) -> bool:
	match _fase:
		0:
			_probar_cultivo()
			_probar_reloj()
			_probar_energia()
			_probar_guardado()
			_empezar_desmayo()
			_fase = 1
		1:
			# Esperar a que termine la secuencia de dormir (fundidos y pausa).
			_espera += delta
			var gestor = main.get_node("GestorDia")
			if not gestor._durmiendo or _espera > 10.0:
				_comprobar_desmayo()
				_fase = 2
		2:
			root.get_node("SaveManager").borrar()
			codigo_salida = fallos
			print("RESULTADO: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
			quit(codigo_salida)
			_fase = 3
	return false


func _empezar_desmayo() -> void:
	print("Desmayo (secuencia completa)")
	var tm: Node = root.get_node("TimeManager")
	var ej: Node = root.get_node("EstadoJugador")
	ej.cambiar_oro(1000 - ej.oro)
	ej.gastar(500.0)
	main.get_node("Player").global_position = Vector3(4, 0, 4)
	_antes = {"dia": tm.dia_total}
	tm.minutos = 26 * 60 - 10
	tm.pausado = false
	tm._limite_emitido = false
	tm.avanzar_minutos(10)  # llega a las 02:00 -> el GestorDia duerme al jugador


func _comprobar_desmayo() -> void:
	var tm: Node = root.get_node("TimeManager")
	var ej: Node = root.get_node("EstadoJugador")
	var jugador: Node3D = main.get_node("Player")
	var punto: Node3D = main.get_node("PuntoDespertar")
	_check(not main.get_node("GestorDia")._durmiendo, "la secuencia termina")
	_check(tm.dia_total == _antes.dia + 1 and tm.texto_hora() == "06:00", "despierta al día siguiente a las 06:00")
	_check(is_equal_approx(ej.energia, ej.energia_max * 0.5), "con la mitad de energía")
	_check(ej.oro == 900, "pierde el 10 %% del oro (1000 -> %d)" % ej.oro)
	_check(jugador.global_position.distance_to(punto.global_position) < 0.1, "aparece en casa")
	_check(not tm.pausado and not jugador.bloqueado, "el reloj y el jugador se desbloquean")
	_check(root.get_node("SaveManager").existe(), "guarda la partida al dormir")


func _probar_cultivo() -> void:
	print("Cultivo")
	var g = main.get_node("FarmGrid")
	var tm: Node = root.get_node("TimeManager")
	var c := Vector2i(0, 0)
	_check(g.usar_herramienta(Vector2i(20, 20), &"azada") != "", "no labra fuera de la zona")
	g.usar_herramienta(c, &"azada")
	_check(g.esta_labrada(c), "labra")
	g.usar_herramienta(c, &"semillas")
	var dias: int = g.semilla_actual.dias_hasta_madurar()
	tm.dormir()
	_check(g.celdas[c].etapa == 0, "sin regar no crece")
	for i in dias:
		g.usar_herramienta(c, &"regadera")
		tm.dormir()
	_check(g.esta_madura(c), "madura tras %d días regados" % dias)
	_check(g.interactuar(c).begins_with("Cosechaste"), "cosecha")
	_check(g.celdas[c].cultivo == null and g.esta_labrada(c), "queda labrada y vacía")


func _probar_reloj() -> void:
	print("Reloj")
	var tm: Node = root.get_node("TimeManager")
	tm.dormir()
	_check(tm.texto_hora() == "06:00", "al despertar son las 06:00")
	tm.avanzar_minutos(18 * 60 + 30)
	_check(tm.texto_hora() == "00:30", "pasada la medianoche marca 00:30")
	var avisos := [0]
	tm.hora_limite.connect(func(): avisos[0] += 1)
	tm.avanzar_minutos(90)
	tm.avanzar_minutos(10)
	_check(avisos[0] == 1, "a las 02:00 avisa una sola vez del desmayo")
	var dia_antes: int = tm.dia_total
	tm.dormir()
	_check(tm.dia_total == dia_antes + 1 and tm.minutos == 360, "dormir pasa al día siguiente a las 06:00")
	_check(tm.estacion() == "Primavera", "sigue siendo primavera")


func _probar_energia() -> void:
	print("Energía")
	var ej: Node = root.get_node("EstadoJugador")
	ej.recuperar()
	_check(ej.gastar(30.0) and is_equal_approx(ej.energia, 70.0), "gastar resta energía")
	ej.gastar(500.0)
	_check(ej.agotado() and ej.energia == 0.0, "no baja de 0")
	_check(not ej.gastar(1.0), "agotado no puede gastar")
	ej.recuperar(0.5)
	_check(is_equal_approx(ej.energia, 50.0), "desmayo: despierta con la mitad")


func _probar_guardado() -> void:
	print("Guardado")
	var g = main.get_node("FarmGrid")
	var tm: Node = root.get_node("TimeManager")
	var ej: Node = root.get_node("EstadoJugador")
	var sm: Node = root.get_node("SaveManager")
	var crop: Resource = g.semilla_actual
	g.usar_herramienta(Vector2i(2, 1), &"azada")
	g.usar_herramienta(Vector2i(2, 1), &"semillas")
	g.celdas[Vector2i(2, 1)].etapa = 2
	g.usar_herramienta(Vector2i(3, 1), &"azada")
	g.usar_herramienta(Vector2i(3, 1), &"regadera")
	ej.cambiar_oro(123 - ej.oro)
	var dia: int = tm.dia_total
	var n_celdas: int = g.celdas.size()
	_check(sm.guardar(), "guarda sin errores")
	# Estropear el estado y volver a cargar.
	tm.dormir()
	g.cargar_estado({})
	ej.cambiar_oro(999)
	_check(sm.cargar(), "carga sin errores")
	_check(tm.dia_total == dia, "recupera el día")
	_check(ej.oro == 123, "recupera el oro")
	_check(g.celdas.size() == n_celdas, "recupera las celdas labradas")
	var c: Dictionary = g.celdas.get(Vector2i(2, 1), {})
	_check(c.get("cultivo") == crop and c.get("etapa") == 2, "recupera el cultivo y su etapa")
	_check(g.celdas.get(Vector2i(3, 1), {}).get("regada") == true, "recupera la tierra regada")


func _check(cond: bool, nombre: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + nombre)
	if not cond:
		fallos += 1
